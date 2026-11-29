-- Balıkçılık takibi.
--
-- Eski sürümden farkı: balık mı sandık mı olduğunu tahmin etmek yerine oyunun kendi
-- bilgisini kullanır:
--   * IsFishingLoot()            -> açılan loot penceresi balıkçılıktan mı?
--   * LOOT_OPENED isFromItem     -> loot bir kutudan/sandıktan mı açıldı?
-- Sayım sohbetteki "Ganimet aldın" satırlarından yapılır (çanta doluysa alınmayan sayılmaz).
-- Sandıklardan çıkan altın da (PLAYER_MONEY farkı) kayda geçer.
-- Oltayla çıkan sandık/kutu (Mithril Bound Trunk gibi, "sağ tıkla aç" yazanlar) balık değil
-- SANDIK sayılır. Sonra açıldığında ikinci kez sayılmaz; içinden çıkanlar sandık ganimetidir.
--
-- Hiçbir şey otomatik yapılmaz: olta atmaz, tıklamaz, loot toplamaz.
local F = Igigal
local Fi = {}
F.Fishing = Fi
local call, readable = F.call, F.readable
local L = F.L

local FISHING_SPELLS = {
  [7620] = true, [7731] = true, [7732] = true, [18248] = true, [33095] = true,
  [51294] = true, [88868] = true, [110410] = true, [131474] = true, [131476] = true, [131490] = true,
}
local AFTER_CLOSE = 5   -- loot penceresi kapandıktan sonra gelen satırları kaç saniye kabul et
local LEGACY_WINDOW = 6 -- loot penceresi hiç açılmadıysa: olta kanalı bittikten sonra kaç saniye
local CONTAINER_WINDOW = 15 * 60 -- son atıştan sonra bu sürede açılan kutular "sandık" sayılır
local HISTORY_MAX = 100

-- Çalışma zamanı (kaydedilmez)
local lastCastAt, lastCastNow, channelStopAt = nil, -1000, -1000
local lastActivity -- GetTime: son atış
local lootCtx      -- { src = "F"/"T"/nil, open = bool, at, closedAt }
local lastLootOpenAt = -1000
local lastMoney

-- Kayıt yapıları ---------------------------------------------------------------------------

local function newSession()
  return {
    startedAt = F.Clock(), elapsed = 0, running = false, paused = false,
    casts = 0, catches = 0, trunks = 0, money = { F = 0, T = 0 },
    items = {}, zones = {}, last = nil, rare = 0,
  }
end

local function newTotals()
  return { time = 0, casts = 0, catches = 0, trunks = 0, money = 0, items = {}, sessions = 0, since = F.Clock() }
end

function Fi:Session()
  local c = F.char
  if type(c.session) ~= "table" then c.session = newSession() end
  return c.session
end

function Fi:Totals()
  local c = F.char
  if type(c.totals) ~= "table" then c.totals = newTotals() end
  return c.totals
end

local function changed() F:Fire("FAL_FISH_UPDATED") end

-- Atış algılama -----------------------------------------------------------------------------

local fishingName
local function spellName(id)
  if type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function" then
    local info = call(C_Spell.GetSpellInfo, id)
    if type(info) == "table" then return readable(info.name) end
  end
  if type(GetSpellInfo) == "function" then return (call(GetSpellInfo, id)) end
end

local function isFishing(spellID)
  spellID = readable(spellID)
  if type(spellID) ~= "number" then return false end
  if FISHING_SPELLS[spellID] then return true end
  fishingName = fishingName or spellName(7620)
  local name = spellName(spellID)
  if type(name) ~= "string" then return false end
  if fishingName and name == fishingName then return true end
  local low = name:lower()
  return low:find("fishing", 1, true) ~= nil or low:find("balık", 1, true) ~= nil
end

-- Son atıştan beri balıkçılık oturumu aktif sayılır mı (sandık sınıflaması için)?
function Fi:Active()
  return lastCastNow and (F.Now() - lastCastNow) < CONTAINER_WINDOW
end

function Fi:OnCast()
  local now = F.Now()
  if now - lastCastNow < 1.5 then return end -- aynı atış iki olayla gelebilir
  lastCastNow, lastActivity = now, now
  lastCastAt = F.Clock()
  local s, t = self:Session(), self:Totals()
  s.casts = s.casts + 1
  t.casts = t.casts + 1
  if F.Get("autoStart") then
    if not s.running then s.running = true; s.paused = false end
    if s.autoPaused then s.paused, s.autoPaused = false, nil end
  end
  if F.Get("autoOpenFishing") and F.UI and not F.UI:IsShown() then F.UI:Show("fish") end
  changed()
end

local function onSpell(unit, _, spellID)
  if unit ~= "player" then return end
  if isFishing(spellID) then Fi:OnCast() end
end
F:On("UNIT_SPELLCAST_CHANNEL_START", onSpell)
F:On("UNIT_SPELLCAST_SUCCEEDED", onSpell)
F:On("UNIT_SPELLCAST_START", onSpell)
F:On("UNIT_SPELLCAST_CHANNEL_STOP", function(unit, _, spellID)
  if unit == "player" and isFishing(spellID) then channelStopAt = F.Now() end
end)

-- Sandık (açılabilir kutu) mu? ------------------------------------------------------------
-- Eşyanın açıklamasında oyunun "<Right Click to Open>" (ITEM_OPENABLE) veya "Locked" (LOCKED)
-- satırı varsa açılabilir kutudur. Bilgi gelmemişse isimden tahmin edilir.
local containerCache = {}
local scanTip
local NAME_HINTS = { "trunk", "chest", "crate", "strongbox", "lockbox", "coffer", "sandık", "kutu",
  "truhe", "kiste", "coffre", "caisse", "сундук", "ящик", "箱" }

local function tooltipLines(id)
  local out = {}
  if type(C_TooltipInfo) == "table" and type(C_TooltipInfo.GetItemByID) == "function" then
    local data = call(C_TooltipInfo.GetItemByID, id)
    if type(data) == "table" and type(data.lines) == "table" then
      for _, l in ipairs(data.lines) do
        local t = readable(l.leftText)
        if type(t) == "string" then out[#out + 1] = t end
      end
      return out
    end
  end
  if not scanTip then
    scanTip = CreateFrame("GameTooltip", "IgigalScanTooltip", UIParent, "GameTooltipTemplate")
  end
  scanTip:SetOwner(UIParent, "ANCHOR_NONE")
  if not pcall(scanTip.SetItemByID, scanTip, id) then return out end
  for i = 1, (scanTip:NumLines() or 0) do
    local fs = _G["IgigalScanTooltipTextLeft" .. i]
    local t = fs and readable(fs:GetText())
    if type(t) == "string" then out[#out + 1] = t end
  end
  scanTip:Hide()
  return out
end

function Fi.IsContainer(id)
  if not id then return false end
  if containerCache[id] ~= nil then return containerCache[id] end
  local lines = tooltipLines(id)
  if #lines > 0 then
    local open, locked = readable(ITEM_OPENABLE), readable(LOCKED)
    local yes = false
    for _, t in ipairs(lines) do
      if (open and t == open) or (locked and t == locked) then yes = true end
    end
    containerCache[id] = yes
    return yes
  end
  -- Açıklama henüz gelmedi: isimden tahmin (kaydedilmez, sonra tekrar bakılır).
  local name = F.ItemBasics(id)
  if type(name) == "string" then
    local low = F.Lower(name)
    for _, h in ipairs(NAME_HINTS) do
      if low:find(h, 1, true) then return true end
    end
  end
  return false
end

-- Eski kayıtlar: balık olarak sayılmış sandıkları sandığa taşı (bir kez, kayıt başına).
function Fi:FixTrunks(s)
  s = s or self:Session()
  local moved = false
  for key, e in pairs(s.items) do
    if e.src == "F" and Fi.IsContainer(e.id) then
      s.items[key] = nil
      local tkey = "T:" .. e.id
      local t = s.items[tkey]
      if t then t.qty = t.qty + e.qty else e.src = "T" s.items[tkey] = e end
      s.trunks = (s.trunks or 0) + e.qty
      s.pendingTrunks = (s.pendingTrunks or 0) + e.qty
      local tot = self:Totals()
      tot.trunks = (tot.trunks or 0) + e.qty
      moved = true
    end
  end
  return moved
end

-- Loot penceresi ---------------------------------------------------------------------------

local function sourceGUID()
  if type(GetLootSourceInfo) ~= "function" then return nil end
  local guid = call(GetLootSourceInfo, 1)
  return type(guid) == "string" and guid or nil
end

local function onLootOpened(_, isFromItem)
  local now = F.Now()
  -- LOOT_READY ve LOOT_OPENED ikisi de gelebilir; aynı pencereyi iki kez sayma.
  if lootCtx and lootCtx.open and now - lootCtx.at < 1 then return end
  local src
  if call(IsFishingLoot) then
    src = "F"
  else
    local guid = sourceGUID()
    local fromItem = readable(isFromItem) == true or (guid and guid:find("^Item%-") ~= nil)
    if fromItem and (Fi:Active() or F.Get("trackAllContainers")) then src = "T" end
  end
  lootCtx = { src = src, open = true, at = now }
  lastLootOpenAt = now
  if not src then return end
  local s, t = Fi:Session(), Fi:Totals()
  if src == "F" then
    s.catches, t.catches = s.catches + 1, t.catches + 1
    s.last = { at = F.Clock(), items = {} }
    local zone = call(GetRealZoneText) or call(GetZoneText)
    if type(zone) == "string" and zone ~= "" then
      s.zones[zone] = (s.zones[zone] or 0) + 1
    end
    lastActivity = now
  else
    if (s.pendingTrunks or 0) > 0 then
      s.pendingTrunks = s.pendingTrunks - 1 -- oltayla çıktığında zaten sayıldı
    else
      s.trunks, t.trunks = s.trunks + 1, t.trunks + 1
    end
  end
  changed()
end
F:On("LOOT_OPENED", onLootOpened)
F:On("LOOT_READY", onLootOpened)

F:On("LOOT_CLOSED", function()
  if lootCtx and lootCtx.open then
    lootCtx.open = false
    lootCtx.closedAt = F.Now()
  end
end)

-- Şu an gelen ganimetin kaynağı: "F", "T" veya nil.
local function currentSource()
  local now = F.Now()
  if lootCtx then
    if lootCtx.open or (lootCtx.closedAt and now - lootCtx.closedAt < AFTER_CLOSE) then
      return lootCtx.src
    end
  end
  -- Loot penceresi hiç açılmadan gelen satırlar (bazı ek/bonus ganimetler): olta kanalı az
  -- önce bittiyse ve o atıştan beri başka bir loot penceresi açılmadıysa balık say.
  if lastLootOpenAt < lastCastNow and now - channelStopAt < LEGACY_WINDOW then return "F" end
  return nil
end

-- Sohbet satırları --------------------------------------------------------------------------

-- "You receive loot: %sx%d." gibi bir oyun biçimini Lua desenine çevirir.
local function toPattern(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("%%%d%$", "%%")                  -- %1$s -> %s
  p = p:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")      -- büyü karakterleri
  p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p .. "$"
end

local selfPatterns
local function patterns()
  if selfPatterns then return selfPatterns end
  selfPatterns = {}
  local list = {
    { "LOOT_ITEM_SELF_MULTIPLE", "You receive loot: %sx%d.", true },
    { "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "You receive item: %sx%d.", true },
    { "LOOT_ITEM_CREATED_SELF_MULTIPLE", nil, true },
    { "LOOT_ITEM_SELF", "You receive loot: %s.", false },
    { "LOOT_ITEM_PUSHED_SELF", "You receive item: %s.", false },
  }
  for _, e in ipairs(list) do
    local fmt = readable(_G[e[1]]) or e[2]
    local pat = toPattern(fmt)
    if pat then selfPatterns[#selfPatterns + 1] = { pat = pat, multi = e[3] } end
  end
  return selfPatterns
end

-- Kendi aldığın eşya satırı ise: link, adet. Değilse nil.
function Fi.ParseSelfLoot(line)
  line = readable(line)
  if type(line) ~= "string" or not line:find("|Hitem:", 1, true) then return nil end
  for _, p in ipairs(patterns()) do
    local a, b = line:match(p.pat)
    if a then
      local qty = p.multi and tonumber(b) or 1
      local link = a:match("(|c%x+|Hitem:.-|h.-|h|r)") or a:match("(|Hitem:.-|h.-|h)") or a
      return link, qty or 1
    end
  end
end

local function playSound()
  if type(PlaySound) ~= "function" then return end
  local kit = SOUNDKIT and (SOUNDKIT.UI_EPICLOOT_TOAST or SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK)
  if kit then pcall(PlaySound, kit, "Master") end
end

function Fi:AddLoot(src, link, qty)
  local id = F.ItemID(link)
  if not id then return end
  local s, t = self:Session(), self:Totals()
  local key = src .. ":" .. id
  local e = s.items[key]
  local info = F.ItemInfo(link)
  local q = info and readable(info[3])
  if not e then
    e = { id = id, src = src, qty = 0, firstAt = F.Clock() }
    s.items[key] = e
  end
  e.link = link
  e.name = (info and readable(info[1])) or link:match("%[(.-)%]") or ("#" .. id)
  e.icon = F.ItemIcon(id) or e.icon
  e.q = type(q) == "number" and q or e.q
  e.qty = e.qty + qty
  e.updated = F.Clock()
  t.items[id] = (t.items[id] or 0) + qty
  if src == "F" then
    if not s.last then s.last = { at = F.Clock(), items = {} } end
    local found
    for _, l in ipairs(s.last.items) do
      if l.id == id then found = l end
    end
    if found then
      found.qty = found.qty + qty
    else
      table.insert(s.last.items, { id = id, link = link, name = e.name, icon = e.icon, q = e.q, qty = qty })
    end
    if type(e.q) == "number" and e.q >= 3 then
      s.rare = (s.rare or 0) + 1
      if F.Get("fishSound") then playSound() end
    end
  end
  changed()
end

F:On("CHAT_MSG_LOOT", function(line)
  local src = currentSource()
  if not src then return end
  local link, qty = Fi.ParseSelfLoot(line)
  if not link then return end
  -- Oltadan çıkan sandık/kutu: balık değil sandık.
  if src == "F" and Fi.IsContainer(F.ItemID(link)) then
    local s, t = Fi:Session(), Fi:Totals()
    s.trunks, t.trunks = (s.trunks or 0) + qty, (t.trunks or 0) + qty
    s.pendingTrunks = (s.pendingTrunks or 0) + qty
    src = "T"
  end
  Fi:AddLoot(src, link, qty)
end)

-- Para (sandıklardan / bazı balık loot'larından çıkan altın)
F:On("PLAYER_MONEY", function()
  local now = call(GetMoney)
  if type(now) ~= "number" then return end
  local before = lastMoney
  lastMoney = now
  if not before or now <= before then return end
  local src = lootCtx and (lootCtx.open or (lootCtx.closedAt and F.Now() - lootCtx.closedAt < 2)) and lootCtx.src
  if not src then return end
  local s, t = Fi:Session(), Fi:Totals()
  s.money[src] = (s.money[src] or 0) + (now - before)
  t.money = (t.money or 0) + (now - before)
  changed()
end)

-- Süre (timer) -----------------------------------------------------------------------------

local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, dt)
  if not F.char then return end
  local s = Fi:Session()
  if s.running and not s.paused then
    s.elapsed = s.elapsed + dt
    acc = acc + dt
    if acc >= 1 then
      acc = 0
      -- Uzun süre olta atılmadıysa (AFK) süreyi durdur ki saatlik kazanç bozulmasın.
      local idle = tonumber(F.Get("idleMinutes")) or 0
      if idle > 0 and lastActivity and F.Now() - lastActivity > idle * 60 then
        local wasted = math.max(0, F.Now() - lastActivity - 30)
        s.elapsed = math.max(0, s.elapsed - wasted)
        s.paused, s.autoPaused = true, true
        F.Print(L["%d dakikadır olta atılmadı, süre durduruldu. Olta atınca devam eder."]:format(idle))
      end
      F:Fire("FAL_FISH_TICK")
    end
  end
end)

function Fi:TogglePause()
  local s = self:Session()
  if not s.running then
    s.running, s.paused = true, false
  else
    s.paused = not s.paused
  end
  s.autoPaused = nil
  lastActivity = F.Now()
  changed()
end

function Fi:ResetTimer()
  local s = self:Session()
  s.elapsed, s.running, s.paused, s.autoPaused = 0, false, false, nil
  changed()
end

-- Değer hesabı -----------------------------------------------------------------------------

-- Bir kayıt için birim değer, toplam değer ve kaynak ("ah"/"vendor"/nil).
function Fi:EntryValue(e)
  local unit, kind = F.Price.Unit(e.id, e.link)
  if not unit then return nil, nil, nil end
  return unit, unit * e.qty, kind
end

-- Oturum özeti: her kaynak için adet, değer, fiyatsız adet + para.
function Fi:Summary(s)
  s = s or self:Session()
  if s == self:Session() then self:FixTrunks(s) end
  local out = {
    F = { qty = 0, value = 0, unknown = 0, money = s.money and s.money.F or 0 },
    T = { qty = 0, value = 0, unknown = 0, money = s.money and s.money.T or 0 },
  }
  for _, e in pairs(s.items) do
    local bucket = out[e.src] or out.F
    bucket.qty = bucket.qty + e.qty
    local _, total = self:EntryValue(e)
    if total then bucket.value = bucket.value + total else bucket.unknown = bucket.unknown + e.qty end
  end
  out.total = out.F.value + out.T.value + out.F.money + out.T.money
  local hours = (s.elapsed or 0) / 3600
  out.perHour = hours >= (1 / 120) and math.floor(out.total / hours) or nil -- en az 30 sn
  out.catchesPerHour = hours >= (1 / 120) and (s.catches or 0) / hours or nil
  return out
end

-- Liste: ayara göre sıralanmış ve filtrelenmiş kayıtlar.
function Fi:Entries()
  local s = self:Session()
  local list, filter = {}, F.Get("filterSrc")
  for _, e in pairs(s.items) do
    if not e.name or e.name:sub(1, 1) == "#" or not e.icon or not e.q then
      local name, _, q, icon = F.ItemBasics(e.id)
      if name then e.name = name end
      if icon then e.icon = icon end
      if type(q) == "number" then e.q = q end
    end
    if filter == "all" or e.src == filter then
      local unit, total, kind = self:EntryValue(e)
      e._unit, e._total, e._kind = unit, total, kind
      list[#list + 1] = e
    end
  end
  local mode = F.Get("sortMode")
  table.sort(list, function(a, b)
    if mode == "value" then
      local av, bv = a._total or -1, b._total or -1
      if av ~= bv then return av > bv end
    elseif mode == "qty" then
      if a.qty ~= b.qty then return a.qty > b.qty end
    elseif mode == "name" then
      if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
    end
    if (a.updated or 0) ~= (b.updated or 0) then return (a.updated or 0) > (b.updated or 0) end
    return a.id < b.id
  end)
  return list
end

-- Oturumu bitir / sıfırla -------------------------------------------------------------------

local function mainZone(s)
  local best, n = nil, 0
  for z, c in pairs(s.zones or {}) do
    if c > n then best, n = z, c end
  end
  return best
end

function Fi:EndSession(announce)
  local s = self:Session()
  if (s.catches or 0) == 0 and next(s.items) == nil then
    if announce then F.Print(L["kaydedilecek bir şey yok, oturum boş."]) end
    self:ResetSession()
    return
  end
  local sum = self:Summary(s)
  local top = {}
  for _, e in pairs(s.items) do
    local _, total = self:EntryValue(e)
    top[#top + 1] = { id = e.id, link = e.link, name = e.name, icon = e.icon, q = e.q, qty = e.qty, src = e.src, value = total }
  end
  table.sort(top, function(a, b) return (a.value or 0) > (b.value or 0) end)
  local h = F.char.history
  table.insert(h, 1, {
    startedAt = s.startedAt, endedAt = F.Clock(), elapsed = s.elapsed,
    casts = s.casts, catches = s.catches, trunks = s.trunks,
    money = (s.money.F or 0) + (s.money.T or 0),
    fishValue = sum.F.value, trunkValue = sum.T.value, total = sum.total, perHour = sum.perHour,
    zone = mainZone(s), items = top,
  })
  while #h > HISTORY_MAX do table.remove(h) end
  local t = self:Totals()
  t.time = (t.time or 0) + (s.elapsed or 0)
  t.sessions = (t.sessions or 0) + 1
  if announce then
    F.Print(L["oturum kaydedildi: %s, %d yakalama, değer %s"]:format(F.Duration(s.elapsed), s.catches, F.Money(sum.total, true)))
  end
  self:ResetSession()
end

function Fi:ResetSession()
  F.char.session = newSession()
  lastActivity = nil
  changed()
end

function Fi:DeleteHistory(index)
  if index then table.remove(F.char.history, index) else wipe(F.char.history) end
  changed()
end

-- Rapor ------------------------------------------------------------------------------------

local plainMoney = F.MoneyPlain

function Fi:ReportText()
  local s = self:Session()
  local sum = self:Summary(s)
  local text = L["Balık oturumu %s: %d atış, %d yakalama, %d sandık. Toplam değer: %s"]:format(
    F.Duration(s.elapsed), s.casts, s.catches, s.trunks, plainMoney(sum.total))
  if sum.perHour then text = text .. " (" .. L["%s/saat"]:format(plainMoney(sum.perHour)) .. ")" end
  return text
end

-- channel: "SELF" (sadece sana), "PARTY", "GUILD"... Sadece butona tıklayınca çağrılır.
function Fi:Report(channel)
  local text = self:ReportText()
  if channel == "SELF" or not channel then
    F.Print(text)
    return
  end
  if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" and call(C_ChatInfo.InChatMessagingLockdown) then
    F.Print(L["oyun şu an eklentilerin sohbete yazmasına izin vermiyor."])
    return
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if type(send) == "function" then pcall(send, F.ChatSafe(text), channel) end
end

-- Bölge değişimi / giriş -----------------------------------------------------------------------

local lastZone
local function checkZone()
  local zone = call(GetRealZoneText) or call(GetZoneText)
  if type(zone) ~= "string" or zone == "" then return end
  if lastZone and zone ~= lastZone and F.Get("resetOnZone") then
    local s = Fi:Session()
    if (s.catches or 0) > 0 then Fi:EndSession(true) end
  end
  lastZone = zone
end
F:On("ZONE_CHANGED_NEW_AREA", checkZone)
F:On("PLAYER_ENTERING_WORLD", function()
  lastMoney = call(GetMoney)
  checkZone()
end)

F:OnReady(function()
  local s = Fi:Session()
  Fi:Totals()
  -- /reload sonrası: süre çalışıyorduysa durdurma, ama boşta sayacı yeniden başlasın.
  if s.running and not s.paused then lastActivity = F.Now() end
end)

-- Ekrana henüz yüklenmemiş eşya bilgisi gelince listeyi yenile.
F:On("GET_ITEM_INFO_RECEIVED", function()
  if F.UI and F.UI:IsShown() then changed() end
end)
