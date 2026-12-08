-- Parıltı: bitki, maden, sandık, görev nesnesi, balık sürüsü ve ganimetli cesetlerin üstünde
-- parıltı. Yaklaştıkça yanar, uzaktayken söner.
--
-- Nasıl çalışır:
--   * Görev eşyaları: oyunun kendi loot parıltısı ("outlineModeShowLootEffectWhenDisabled").
--     Grafik ayarı değişince oyun bunu kapatır; Igigal girişte, grafik değişince ve savaş
--     bitince geri açar.
--   * Diğerleri: oyunun "etkileşim tuşu" (soft target) sistemi yakındaki tek bir nesneyi seçer
--     ("softinteract" birimi). Igigal o nesnenin türünü fare imlecinden (bitki = GatherHerbs,
--     maden = Mine ...) ve adından okur, isim plakasının yerine kendi parıltısını çizer.
--   * Oyun aynı anda sadece BİR nesne seçer ve ~15 metreden uzağı seçmez; bu oyunun sınırıdır.
--
-- GÜVENLİ: hiçbir şeye tıklamaz, toplamaz, hedef almaz. Sadece oyunun kendi görüntü ayarlarını
-- (CVar) değiştirir ve ekrana efekt çizer. Değiştirilen ayarların eski değeri saklanır; çıkışta,
-- modül kapatılınca veya "/parla geri" ile geri konur.
--
-- Fikirler: Forever Loot Sparkles (conoar, GPLv3), Forever Loot Sparkles: Herbs & Ores
-- (N3zr0k, GPLv3), Node Sight Sparkles, Sparkles, Simple Loot Sparkles. Kod Igigal'e yeniden
-- yazıldı.
local F = Igigal
local L = F.L
local SP = {}
F.Sparkles = SP
local call, readable = F.call, F.readable

local SOFT = "softinteract"
local POLL = 0.12

-- Kategoriler: ayar anahtarı, varsayılan renk, sıralama
SP.CATEGORIES = {
  { id = "herb", key = "spHerb", name = "Bitkiler ve çiçekler", color = { 0.35, 1, 0.35 } },
  { id = "ore", key = "spOre", name = "Maden damarları", color = { 1, 0.62, 0.25 } },
  { id = "chest", key = "spChest", name = "Sandıklar ve hazineler", color = { 1, 0.85, 0.2 } },
  { id = "locker", key = "spLocker", name = "Kilitli sandıklar (Rogue)", color = { 0.85, 0.5, 1 } },
  { id = "quest", key = "spQuest", name = "Görev nesneleri", color = { 1, 0.95, 0.45 } },
  { id = "corpse", key = "spCorpse", name = "Ganimeti kalan cesetler", color = { 1, 1, 1 } },
  { id = "skin", key = "spSkin", name = "Yüzülebilir cesetler", color = { 0.95, 0.75, 0.55 } },
  { id = "fish", key = "spFish", name = "Balık sürüleri", color = { 0.35, 0.8, 1 } },
  { id = "other", key = "spOther", name = "Diğer nesneler", color = { 0.8, 0.85, 1 } },
}
SP.BY_ID = {}
for _, c in ipairs(SP.CATEGORIES) do SP.BY_ID[c.id] = c end

SP.STYLES = {
  { id = "sparkle", name = "Pırıltı" },
  { id = "halo", name = "Hale" },
  { id = "pulse", name = "Nabız" },
  { id = "beacon", name = "Işık sütunu" },
  { id = "glow", name = "Işıma" },
  { id = "combo", name = "Hepsi bir arada" },
  { id = "none", name = "Yok (sadece işaret)" },
}

-- Ayarların varsayılanları. Modül kendi varsayılanlarını getirir; çekirdek (Igigal) eski bir
-- sürüm olsa bile seçenekler boş kalmaz.
SP.DEFAULTS = {
  spEnabled = true,
  spHerb = true, spOre = true, spChest = true, spLocker = true, spQuest = false,
  spCorpse = true, spSkin = false, spFish = true, spOther = false,
  spQuestItems = true, spOwnProf = true,
  spStyle = "sparkle", spMarker = "icon", spSize = 1.0, spBright = 1.0,
  spLabel = false, spSound = false, spHidePlate = true, spHideCombat = true,
  spSafeCast = "units", spArc = 2, spRange = 30,
}
for k, v in pairs(SP.DEFAULTS) do
  if F.DEFAULTS[k] == nil then F.DEFAULTS[k] = v end
end

-- Meslek gereken kategoriler (skill line ID ve adı)
local PROFESSION = {
  herb = { id = 182, names = { "herbalism", "kräuterkunde", "herboristerie", "травничество", "草药学", "bitki" } },
  ore = { id = 186, names = { "mining", "bergbau", "minage", "горное дело", "采矿", "madencilik" } },
  skin = { id = 393, names = { "skinning", "kürschnerei", "dépeçage", "снятие шкур", "剥皮", "yüzme" } },
}

-- Fare imleci -> kategori (dosya adında aranır; "Unable" = şu an kullanılamaz)
local CURSOR_KEYWORDS = {
  { "gatherherb", "herb" }, { "herb", "herb" },
  { "mine", "ore" },
  { "fish", "fish" },
  { "skin", "skin" },
  { "picklock", "locker" },
  { "quest", "quest" },
  { "lootall", "loot" }, { "pickup", "loot" }, { "interact", "loot" },
}
local CURSOR_FILES = { "GatherHerbs", "Mine", "Fishing", "Skin", "PickLock", "Quest", "QuestRepeatable", "QuestTurnIn", "LootAll", "Pickup", "Interact" }

-- Ada göre: sandık ve balık sürüsü (bütün dillerde küçük harfle aranır)
local CHEST_WORDS = { "chest", "coffer", "strongbox", "trunk", "cache", "lockbox", "treasure", "stash", "crate",
  "sandık", "hazine", "truhe", "kiste", "schatz", "coffre", "trésor", "malle", "сундук", "ларец", "клад", "箱", "宝" }
local LOCKER_WORDS = { "footlocker", "kassette", "cantine", "сундучок" }
local FISH_WORDS = { "school", "pool", "wreckage", "debris", "oil spill", "swarm", "sürü", "schwarm", "banc", "косяк", "鱼群", "漂浮" }
-- Rogue kilitli sandıkları (game object ID)
local LOCKER_IDS = { [179486] = true, [179487] = true, [179488] = true, [179490] = true, [179496] = true, [179498] = true, [405633] = true, [656157] = true }

-- Oyunun bu modülde değiştirdiği ayarlar
local QUEST_CVAR = "outlineModeShowLootEffectWhenDisabled"
local function softCVars()
  return {
    SoftTargetInteract = "3",          -- etkileşim hedefi her zaman açık
    SoftTargetIconGameObject = "1",    -- nesneler seçilebilsin
    SoftTargetInteractArc = tostring(tonumber(F.Get("spArc")) or 2),       -- 2 her yön, 1 önüm, 0 tam önüm
    SoftTargetInteractRange = tostring(tonumber(F.Get("spRange")) or 30), -- oyun yine de ~15 metrede keser
    SoftTargetInteractOnlyInRange = "0",
  }
end
local GATE = "SoftTargetNameplateInteract" -- seçili nesnenin isim plakası (parıltı ona asılır)

local function db() return F.db end
function SP.On(id) local c = SP.BY_ID[id] return c and F.Get(c.key) and true or false end
function SP.Enabled() return F.Get("spEnabled") and true or false end

local function anySoft()
  if not SP.Enabled() then return false end
  for _, c in ipairs(SP.CATEGORIES) do if F.Get(c.key) then return true end end
  return false
end

-- CVar yardımcıları ------------------------------------------------------------------------

local function getCVar(name)
  if C_CVar and C_CVar.GetCVar then
    local ok, v = pcall(C_CVar.GetCVar, name)
    if ok then return readable(v) end
  end
  if GetCVar then
    local ok, v = pcall(GetCVar, name)
    if ok then return readable(v) end
  end
end

-- Sadece değer değişiyorsa yazar (her yazma Blizzard'ın CVAR_UPDATE işleyicilerini çalıştırır)
local applying = false
local function setCVar(name, value)
  value = tostring(value)
  local cur = getCVar(name)
  if cur == nil or cur == value then return end
  applying = true
  if C_CVar and C_CVar.SetCVar then pcall(C_CVar.SetCVar, name, value) elseif SetCVar then pcall(SetCVar, name, value) end
  applying = false
end

-- NPC ile konuşurken açılan pencerelerde ayar yazılmaz (Auctionator gibi eklentiler bozulmasın)
local WINDOWS = { "AuctionFrame", "AuctionHouseFrame", "MerchantFrame", "MailFrame", "BankFrame", "GossipFrame", "QuestFrame",
  "TaxiFrame", "ClassTrainerFrame", "TradeFrame", "GuildRegistrarFrame", "PetStableFrame", "TabardFrame" }
local function windowOpen()
  for _, n in ipairs(WINDOWS) do
    local f = _G[n]
    if type(f) == "table" and f.IsShown then
      local ok, s = pcall(f.IsShown, f)
      if ok and s == true then return true end
    end
  end
  return false
end

local function canWrite() return not InCombatLockdown() and not windowOpen() end

-- Eski değerleri sakla (bir kez); geri koyarken sadece hâlâ bizim değerimizse geri koy
local function saved()
  db().spSaved = db().spSaved or {}
  return db().spSaved
end

local function remember(name)
  local s = saved()
  if s[name] == nil then s[name] = getCVar(name) or false end
end

local pendingApply = false
function SP.ApplyCVars()
  if not F.db then return end
  if not canWrite() then pendingApply = true return end
  pendingApply = false
  -- Görev eşyası parıltısı
  if SP.Enabled() and F.Get("spQuestItems") then
    remember(QUEST_CVAR)
    setCVar(QUEST_CVAR, "1")
  end
  -- Etkileşim hedefi
  if anySoft() then
    for name, v in pairs(softCVars()) do remember(name) setCVar(name, v) end
    remember(GATE)
  end
end

-- Kaydedilen değerleri geri koy. all = false iken sadece artık kullanılmayanlar.
function SP.RestoreCVars(all)
  if not F.db or not F.db.spSaved then return end
  if InCombatLockdown() then pendingApply = true return end
  local s = F.db.spSaved
  local keepQuest = not all and SP.Enabled() and F.Get("spQuestItems")
  local keepSoft = not all and anySoft()
  local soft = softCVars()
  for name, old in pairs(s) do
    local ours = (name == QUEST_CVAR and "1") or soft[name]
    local keep = (name == QUEST_CVAR and keepQuest) or (name ~= QUEST_CVAR and keepSoft)
    if not keep then
      local cur = getCVar(name)
      if old ~= false and cur ~= nil and (ours == nil or cur == ours or name == GATE) then setCVar(name, old) end
      s[name] = nil
    end
  end
  if next(s) == nil then F.db.spSaved = nil end
end

-- Meslek kontrolü ----------------------------------------------------------------------------

local profCache, profAt = nil, -100
local function hasProfession(cat)
  if not F.Get("spOwnProf") then return true end
  local p = PROFESSION[cat]
  if not p then return true end
  if not profCache or F.Now() - profAt > 30 then
    profCache, profAt = {}, F.Now()
    local found = false
    if GetProfessions and GetProfessionInfo then
      local list = { call(GetProfessions) }
      for i = 1, 6 do
        local idx = list[i]
        if idx then
          local name, _, _, _, _, _, line = call(GetProfessionInfo, idx)
          if line then profCache[line] = true found = true end
          if name then profCache[F.Lower(name)] = true found = true end
        end
      end
    end
    if GetNumSkillLines and GetSkillLineInfo then
      local n = call(GetNumSkillLines) or 0
      for i = 1, n do
        local name = call(GetSkillLineInfo, i)
        if name then profCache[F.Lower(name)] = true found = true end
      end
    end
    if not found then profCache = false end
  end
  if profCache == false then return true end -- bilinemiyor: göster
  if profCache[p.id] then return true end
  for _, n in ipairs(p.names) do
    for k in pairs(profCache) do
      if type(k) == "string" and k:find(n, 1, true) then return true end
    end
  end
  return false
end
F:On("SKILL_LINES_CHANGED", function() profCache = nil end)
F:On("TRADE_SKILL_LIST_UPDATE", function() profCache = nil end)

-- Sınıflandırma ------------------------------------------------------------------------------

local probe = UIParent:CreateTexture(nil, "BACKGROUND")
probe:Hide()
local cursorIDs = {}
if GetFileIDFromPath then
  for _, name in ipairs(CURSOR_FILES) do
    for _, pre in ipairs({ "", "Unable" }) do
      local path = "Interface\\Cursor\\" .. pre .. name
      local id = call(GetFileIDFromPath, path) or call(GetFileIDFromPath, path .. ".blp")
      if id then cursorIDs[id] = pre .. name end
    end
  end
end

-- Birimin imleç simgesinin adı (küçük harf) veya nil
local function cursorName(unit)
  if not SetUnitCursorTexture then return nil end
  local ok = pcall(SetUnitCursorTexture, probe, unit, nil, true)
  if not ok then return nil end
  local tex = readable(probe:GetTexture())
  local atlas = probe.GetAtlas and readable(probe:GetAtlas())
  local name = (type(tex) == "number" and cursorIDs[tex]) or (type(tex) == "string" and tex) or atlas
  return type(name) == "string" and name:lower() or nil
end
SP.CursorName = cursorName

local function fromCursor(cn)
  if not cn then return nil, false end
  local blocked = cn:find("unable", 1, true) ~= nil
  for _, e in ipairs(CURSOR_KEYWORDS) do
    if cn:find(e[1], 1, true) then return e[2], blocked end
  end
  return nil, blocked
end

local function hasWord(name, list)
  if not name then return false end
  name = F.Lower(name)
  for _, w in ipairs(list) do if name:find(w, 1, true) then return true end end
  return false
end

local function objectID(guid)
  if type(guid) ~= "string" then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "GameObject" then return tonumber(id) end
end

local questCache = {}
F:On("QUEST_LOG_UPDATE", function() wipe(questCache) end)
local function questRelated(unit, guid)
  if guid and questCache[guid] ~= nil then return questCache[guid] end
  local r = false
  if C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest then r = call(C_QuestLog.UnitIsRelatedToActiveQuest, unit) == true end
  if not r and C_TooltipInfo and C_TooltipInfo.GetUnit and Enum and Enum.TooltipDataLineType then
    local qt = Enum.TooltipDataLineType.QuestObjective
    local data = call(C_TooltipInfo.GetUnit, unit)
    if type(data) == "table" and type(data.lines) == "table" and qt then
      for _, line in ipairs(data.lines) do if line.type == qt then r = true break end end
    end
  end
  if guid then questCache[guid] = r end
  return r
end

-- Bir cesette alınabilecek ganimet var mı (az önce açılanlar birkaç saniye sayılmaz)
local looted = {}
F:On("LOOT_OPENED", function()
  local g = readable(UnitGUID(SOFT)) or readable(UnitGUID("target"))
  if g then looted[g] = math.huge end
end)
F:On("LOOT_CLOSED", function()
  for g, t in pairs(looted) do if t == math.huge then looted[g] = F.Now() end end
end)
local function hasLoot(guid)
  if not guid or not CanLootUnit then return false end
  local t = looted[guid]
  if t and (t == math.huge or F.Now() - t < 3) then return false end
  local ok, has, can = pcall(CanLootUnit, guid)
  if not ok then return false end
  has, can = readable(has), readable(can)
  return has == true and can ~= false
end

-- Seçili bir şey var mı? Dünya nesneleri (bitki, maden, sandık) için UnitExists her zaman
-- "yok" der; bu yüzden UnitIsGameObject da sorulur.
local function softExists(unit)
  unit = unit or SOFT
  return call(UnitExists, unit) == true or call(UnitIsGameObject, unit) == true
end
SP.Exists = softExists

-- Kategori, "şu an kullanılamaz" ve canlı birim mi
function SP.Classify(unit)
  unit = unit or SOFT
  if not softExists(unit) then return nil end
  local guid = readable(UnitGUID(unit))
  local name = readable(UnitName(unit))
  local cn = cursorName(unit)
  local cat, blocked = fromCursor(cn)
  if call(UnitIsGameObject, unit) == true then
    local id = objectID(guid)
    if (id and LOCKER_IDS[id]) or hasWord(name, LOCKER_WORDS) then return "locker", blocked, name end
    if cat == "herb" or cat == "ore" then return cat, blocked, name end
    if cat == "fish" or hasWord(name, FISH_WORDS) then return "fish", blocked, name end
    if cat == "locker" then return "chest", blocked, name end
    if cat == "quest" or questRelated(unit, guid) then return "quest", blocked, name end
    if hasWord(name, CHEST_WORDS) then return "chest", blocked, name end
    return "other", blocked, name
  end
  if call(UnitIsDead, unit) == true then
    if hasLoot(guid) then return "corpse", false, name end
    if cat == "skin" or cat == "herb" or cat == "ore" then return "skin", blocked, name end
    return nil, false, name
  end
  return nil, false, name, true -- canlı birim
end

-- İsim plakası bulma ---------------------------------------------------------------------------
-- WoW Forever'da isim plakası sadece NAME_PLATE_UNIT_ADDED ile gelen "nameplateN" adıyla bulunur.

local tokens = {}
F:On("NAME_PLATE_UNIT_ADDED", function(t) if t then tokens[t] = true end end)
F:On("NAME_PLATE_UNIT_REMOVED", function(t)
  if t then tokens[t] = nil end
  if SP.current and SP.current.token == t then SP.current.plate = nil end
end)

-- Seçili nesnenin isim plakası. Önce doğrudan "softinteract" sorulur; olmazsa görünen plakalar
-- taranır: aynı birim, aynı GUID ya da (plaka sadece seçili nesneye açıldığı için) bir dünya nesnesi.
local directWorks = false
local function plateOf(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
  local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, unit)
  if ok and p then
    if call(UnitIsGameObject, unit) == true then directWorks = true end
    return p, unit
  end
  local guid = readable(UnitGUID(unit))
  local isObject = call(UnitIsGameObject, unit) == true
  for t in pairs(tokens) do
    local same = call(UnitIsUnit, t, unit) == true or (guid and readable(UnitGUID(t)) == guid)
      or (isObject and not directWorks and call(UnitIsGameObject, t) == true)
    if same then
      local ok2, p2 = pcall(C_NamePlate.GetNamePlateForUnit, t)
      if ok2 and p2 then return p2, t end
    end
  end
end

-- Menzilde mi (bilinmiyorsa true)
local function inRange(unit)
  if not UnitIsInInteractRange then return true end
  local r = call(UnitIsInInteractRange, unit)
  return r ~= false
end

-- Parıltı plakanın altındaki can çubuğunu ve adı gizler (cesetlerde boş çubuk kalmasın)
local hidden = {}
local function hidePlate(plate)
  if not F.Get("spHidePlate") or not plate or hidden[plate] then return end
  local uf = plate.UnitFrame
  if uf and uf.SetAlpha and not (uf.IsForbidden and uf:IsForbidden()) then
    if pcall(uf.SetAlpha, uf, 0) then hidden[plate] = true end
  end
end
local function showPlates()
  for plate in pairs(hidden) do
    local uf = plate.UnitFrame
    if uf and uf.SetAlpha then pcall(uf.SetAlpha, uf, 1) end
    hidden[plate] = nil
  end
end

-- Çizim ----------------------------------------------------------------------------------------

local STAR = "Interface\\Cooldown\\star4"
local RING = "Interface\\Cooldown\\ping4"
local GLINTS = 9
local ARROW = "Interface\\AddOns\\Igigal_Sparkles\\Media\\Arrow" -- Igigal'in kendi oku (yukarı bakar, döndürülür)
local CHEVRON = "Interface\\AddOns\\Igigal_Sparkles\\Media\\Chevron"
local GLOW = "Interface\\AddOns\\Igigal_Sparkles\\Media\\Glow"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- Nesnenin tepesindeki işaretin simgesi
SP.ICONS = {
  herb = "Interface\\Icons\\INV_Misc_Herb_07", ore = "Interface\\Icons\\INV_Ore_Copper_01",
  chest = "Interface\\Icons\\INV_Box_02", locker = "Interface\\Icons\\INV_Misc_Bag_10",
  quest = "Interface\\GossipFrame\\AvailableQuestIcon", corpse = "Interface\\Icons\\INV_Misc_Bag_07",
  skin = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", fish = "Interface\\Icons\\INV_Misc_Fish_02",
  other = "Interface\\Icons\\INV_Misc_QuestionMark",
}

function SP.Color(cat)
  local c = SP.BY_ID[cat]
  local custom = F.db and F.db.spColors and F.db.spColors[cat]
  local col = custom or (c and c.color) or { 1, 1, 1 }
  return col[1], col[2], col[3]
end

-- Bir parıltı çizen çerçeve. Hem oyunda (plakaya bağlı) hem önizlemede kullanılır.
function SP.NewEffect(parent)
  local e = CreateFrame("Frame", nil, parent or UIParent)
  e:SetSize(120, 120)
  if not parent or parent == UIParent then e:SetFrameStrata("BACKGROUND") end
  e.glints = {}
  for i = 1, GLINTS do
    local t = e:CreateTexture(nil, "OVERLAY")
    t:SetTexture(STAR)
    t:SetBlendMode("ADD")
    t.phase = math.random() * 6.28
    t.speed = 2 + math.random() * 2.5
    e.glints[i] = t
  end
  e.halo = e:CreateTexture(nil, "ARTWORK")
  e.halo:SetTexture(RING)
  e.halo:SetBlendMode("ADD")
  e.halo:SetPoint("CENTER")
  e.pulse = e:CreateTexture(nil, "ARTWORK")
  e.pulse:SetTexture(RING)
  e.pulse:SetBlendMode("ADD")
  e.pulse:SetPoint("CENTER")
  e.beam = e:CreateTexture(nil, "BORDER")
  e.beam:SetTexture("Interface\\Buttons\\WHITE8X8")
  e.beam:SetBlendMode("ADD")
  e.beam:SetPoint("BOTTOM", e, "CENTER", 0, -6)
  e.glow = e:CreateTexture(nil, "BORDER")
  e.glow:SetTexture(GLOW)
  e.glow:SetBlendMode("ADD")
  e.glow:SetPoint("CENTER")
  -- Tepedeki işaret: türün simgesi, renkli hale ve aşağıyı gösteren ok; hafifçe sallanır.
  local m = CreateFrame("Frame", nil, e)
  m:SetSize(32, 32)
  m:SetFrameLevel(e:GetFrameLevel() + 2)
  m.ring = m:CreateTexture(nil, "BACKGROUND")
  m.ring:SetTexture(RING)
  m.ring:SetBlendMode("ADD")
  m.ring:SetPoint("CENTER")
  m.back = m:CreateTexture(nil, "BORDER")
  m.back:SetPoint("CENTER")
  m.back:SetColorTexture(0, 0, 0, 0.75)
  m.icon = m:CreateTexture(nil, "ARTWORK")
  m.icon:SetPoint("CENTER")
  m.arrow = m:CreateTexture(nil, "ARTWORK")
  m.arrow:SetTexture(ARROW)
  if m.arrow.SetRotation then m.arrow:SetRotation(math.pi) end
  m.arrow:SetPoint("TOP", m, "BOTTOM", 0, -1)
  pcall(m.back.SetMask, m.back, MASK)
  -- "İkili ok": nesnenin tepesinde aşağıya akan iki V
  m.chev = {}
  for i = 1, 2 do
    local c = m:CreateTexture(nil, "ARTWORK")
    c:SetTexture(CHEVRON)
    c:SetBlendMode("BLEND")
    m.chev[i] = c
  end
  e.marker = m
  e.label = e:CreateFontString(nil, "OVERLAY")
  e.label:SetFont(F.W and F.W.FONT or STANDARD_TEXT_FONT, 12, "OUTLINE")
  e.label:SetPoint("BOTTOM", e, "TOP", 0, 2)
  e.t, e.alpha = 0, 0
  e.cat, e.blocked = "herb", false
  e:Hide()

  local function place(t, r)
    local a = math.random() * 6.28
    local d = math.sqrt(math.random()) * r
    t:ClearAllPoints()
    t:SetPoint("CENTER", e, "CENTER", math.cos(a) * d, math.sin(a) * d * 0.55)
  end

  function e:Paint(cat, blocked, name)
    self.cat, self.blocked = cat, blocked
    local r, g, b = SP.Color(cat)
    if blocked then r, g, b = 0.6, 0.6, 0.62 end
    self.r, self.g, self.b = r, g, b
    self.label:SetText(F.Get("spLabel") and name or "")
    self.label:SetTextColor(r, g, b)
    -- İşaret
    local mk = F.Get("spMarker") or "icon"
    local m = self.marker
    local sz = (tonumber(F.Get("spSize")) or 1)
    m:SetShown(mk ~= "off")
    m:SetSize(30 * sz, 30 * sz)
    m.ring:SetSize(58 * sz, 58 * sz)
    m.ring:SetVertexColor(r, g, b)
    m.back:SetSize(30 * sz, 30 * sz)
    m.arrow:SetSize(26 * sz, 26 * sz)
    m.arrow:SetVertexColor(r, g, b)
    local withIcon = mk == "icon"
    local pointer = mk == "pointer"
    for i, c in ipairs(m.chev) do
      c:SetShown(pointer)
      c:SetSize(34 * sz, 34 * sz)
      c:SetVertexColor(r, g, b)
    end
    m.arrow:SetShown(mk == "icon" or mk == "arrow")
    m.icon:SetShown(withIcon)
    m.back:SetShown(withIcon)
    m.ring:SetShown(withIcon)
    if withIcon then
      local tex = SP.ICONS[cat] or SP.ICONS.other
      m.icon:SetTexture(tex)
      m.icon:SetSize(26 * sz, 26 * sz)
      if tex:find("Icons", 1, true) then
        m.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        pcall(m.icon.SetMask, m.icon, MASK)
      else
        m.icon:SetTexCoord(0, 1, 0, 1)
      end
      m.icon:SetDesaturated(blocked and true or false)
    end
    self.label:ClearAllPoints()
    if mk ~= "off" then
      self.label:SetPoint("BOTTOM", m, "TOP", 0, withIcon and 6 or -6)
    else
      self.label:SetPoint("BOTTOM", self, "TOP", 0, 2)
    end
    local style = F.Get("spStyle") or "sparkle"
    self.style = style
    local s = (tonumber(F.Get("spSize")) or 1)
    self.size = s
    local showGlints = style == "sparkle" or style == "combo"
    for _, t in ipairs(self.glints) do
      t:SetShown(showGlints)
      t:SetVertexColor(r, g, b)
      if not t.placed then place(t, 46 * s) t.placed = true end
    end
    self.halo:SetShown(style == "halo" or style == "combo")
    self.halo:SetSize(90 * s, 50 * s)
    self.halo:SetVertexColor(r, g, b)
    self.pulse:SetShown(style == "pulse" or style == "combo")
    self.pulse:SetVertexColor(r, g, b)
    self.glow:SetShown(style == "glow" or style == "combo")
    self.glow:SetVertexColor(r, g, b)
    self.beam:SetShown(style == "beacon" or style == "combo")
    self.beam:SetSize(10 * s, 140 * s)
    if self.beam.SetGradient and CreateColor then
      local ok = pcall(self.beam.SetGradient, self.beam, "VERTICAL", CreateColor(r, g, b, 0.85), CreateColor(r, g, b, 0))
      if not ok then self.beam:SetVertexColor(r, g, b, 0.5) end
    else
      self.beam:SetVertexColor(r, g, b, 0.5)
    end
  end

  e:SetScript("OnUpdate", function(self, el)
    self.t = self.t + el
    local target = self.wanted and 1 or 0
    self.alpha = self.alpha + (target - self.alpha) * math.min(1, el * 6)
    if self.alpha < 0.02 and not self.wanted then self:Hide() return end
    local bright = (tonumber(F.Get("spBright")) or 1) * (self.blocked and 0.55 or 1) * (self.far and 0.6 or 1)
    self:SetAlpha(math.min(1, self.alpha * bright))
    local s, t = self.size or 1, self.t
    if self.style == "sparkle" or self.style == "combo" then
      for _, g in ipairs(self.glints) do
        local w = math.sin(t * g.speed + g.phase)
        if w < -0.97 and not g.moved then place(g, 46 * s) g.moved = true elseif w > 0 then g.moved = false end
        local a = math.max(0, w)
        g:SetAlpha(0.12 + 0.88 * a)
        g:SetSize((14 + 22 * a) * s, (14 + 22 * a) * s)
      end
    end
    if self.style == "halo" or self.style == "combo" then
      if self.halo.SetRotation then self.halo:SetRotation(t * 1.4) end
      self.halo:SetAlpha(0.55 + 0.35 * math.sin(t * 3))
    end
    if self.style == "pulse" or self.style == "combo" then
      local p = (t * 0.9) % 1
      self.pulse:SetSize((30 + 90 * p) * s, (30 + 90 * p) * s)
      self.pulse:SetAlpha(1 - p)
    end
    if self.style == "beacon" or self.style == "combo" then
      self.beam:SetAlpha(0.6 + 0.4 * math.sin(t * 2.4))
    end
    if self.style == "glow" or self.style == "combo" then
      local w = 0.5 + 0.5 * math.sin(t * 2.2)
      self.glow:SetSize((70 + 16 * w) * s, (44 + 10 * w) * s)
      self.glow:SetAlpha(0.55 + 0.35 * w)
    end
    local m = self.marker
    if m:IsShown() then
      m:ClearAllPoints()
      m:SetPoint("BOTTOM", self, "CENTER", 0, (42 + 5 * math.sin(t * 3)) * s)
      if m.ring:IsShown() then m.ring:SetAlpha(0.45 + 0.3 * math.sin(t * 3)) end
      if m.chev[1]:IsShown() then
        -- iki V yukarıdan aşağıya akar, aşağıdaki daha parlak
        local p = (t * 1.2) % 1
        for i, c in ipairs(m.chev) do
          local q = (p + (i - 1) * 0.5) % 1
          c:ClearAllPoints()
          c:SetPoint("CENTER", m, "BOTTOM", 0, (18 - 22 * q) * s)
          c:SetAlpha(math.sin(math.pi * q))
        end
      end
    end
  end)

  function e:Run(on)
    self.wanted = on
    if on then self:Show() end
  end
  return e
end

-- Oyundaki parıltı -----------------------------------------------------------------------------

local fx
local lastGUID, lastSound = nil, 0
SP.current = nil

local function hideFx()
  if fx then
    fx:Run(false)
    if not fx.wanted and fx:GetParent() ~= UIParent then
      fx:Hide()
      fx:ClearAllPoints()
      fx:SetParent(UIParent)
    end
  end
  showPlates()
  SP.current = nil
end

-- Efekti isim plakasına bağla: plaka nesneyle birlikte hareket eder. Plakanın saydamlığı
-- etkilemez (can çubuğu gizlense de parıltı görünür).
local function attach(plate)
  fx = fx or SP.NewEffect(UIParent)
  fx:SetParent(plate)
  if fx.SetIgnoreParentAlpha then fx:SetIgnoreParentAlpha(true) end
  local ok, level = pcall(plate.GetFrameLevel, plate)
  level = ok and readable(level)
  if type(level) == "number" then fx:SetFrameLevel(level + 1) end
  fx:ClearAllPoints()
  fx:SetPoint("CENTER", plate, "CENTER", 0, -40 * (tonumber(F.Get("spSize")) or 1))
  for _, g in ipairs(fx.glints) do g.placed = false end
  fx.alpha = 0
end

-- Kendi kendine büyü (self-cast) koruması: etkileşim hedefi canlı bir birim seçince (oyuncu,
-- yanındaki NPC) hedefsiz atılan büyüler ona gidebilir. Savaşta ve (isteğe göre) canlı birim
-- seçilince etkileşim hedefi geçici kapatılır; birkaç metre yürüyünce geri açılır.
local paused, pausedAt, pausedX, pausedY = nil, 0, nil, nil
local function playerPos()
  if not UnitPosition then return nil end
  local y, x = call(UnitPosition, "player")
  if type(y) == "number" and type(x) == "number" then return x, y end
end

local function serviceNPC(unit)
  if call(UnitIsPlayer, unit) ~= false or call(UnitCanAttack, "player", unit) == true then return false end
  local cn = cursorName(unit)
  if not cn then return false end
  for _, w in ipairs({ "speak", "buy", "repair", "taxi", "trainer", "innkeeper", "mail", "directions", "quest", "interact", "bank", "auction" }) do
    if cn:find(w, 1, true) then return true end
  end
  return false
end

local function pause(reason)
  if paused or not canWrite() then return end
  local cur = getCVar("SoftTargetInteract")
  if not cur or cur == "0" then return end
  db().spPausedInteract = cur
  paused, pausedAt = reason, F.Now()
  pausedX, pausedY = playerPos()
  setCVar("SoftTargetInteract", "0")
  hideFx()
end

local function resume()
  if not paused or not canWrite() then return end
  paused = nil
  local old = db().spPausedInteract
  db().spPausedInteract = nil
  if old and getCVar("SoftTargetInteract") == "0" then setCVar("SoftTargetInteract", old) end
end

local function readyToResume()
  local x, y = playerPos()
  if x and pausedX then
    local dx, dy = x - pausedX, y - pausedY
    if dx * dx + dy * dy >= 25 then return true end
  end
  return F.Now() - pausedAt >= 3
end

local gate
local function setGate(open)
  if gate == open or not canWrite() then return end
  gate = open
  setCVar(GATE, open and "1" or "0")
end

function SP.Update()
  if not F.db then return end
  if paused == "unit" and readyToResume() then resume() end
  if not anySoft() or paused then hideFx() return end
  if InCombatLockdown() and F.Get("spHideCombat") then hideFx() return end
  if windowOpen() then return end -- NPC penceresi açıkken hiçbir şey yazılmaz
  if not softExists(SOFT) then hideFx() setGate(false) return end

  local cat, blocked, name, living = SP.Classify(SOFT)
  if living then
    setGate(false)
    hideFx()
    if F.Get("spSafeCast") == "units" and not serviceNPC(SOFT) then pause("unit") end
    return
  end
  if not cat or cat == "loot" or not SP.On(cat) or not hasProfession(cat) then
    setGate(false)
    hideFx()
    return
  end
  setGate(true)
  local plate, token = plateOf(SOFT)
  if not plate then hideFx() return end -- plaka az önce istendi; gelince (NAME_PLATE_UNIT_ADDED) çizilir
  local guid = readable(UnitGUID(SOFT))
  if not SP.current or SP.current.plate ~= plate or SP.current.guid ~= guid or SP.retarget then
    showPlates()
    attach(plate)
    SP.retarget = false
  end
  SP.current = { plate = plate, token = token, guid = guid, cat = cat, name = name }
  fx.far = not inRange(SOFT)
  fx:Paint(cat, blocked, name)
  fx:Run(true)
  hidePlate(plate)
  if F.Get("spSound") and guid and guid ~= lastGUID and (cat == "herb" or cat == "ore" or cat == "chest" or cat == "locker")
    and F.Now() - lastSound > 2 then
    lastSound = F.Now()
    pcall(PlaySound, SOUNDKIT and SOUNDKIT.MAP_PING or 3175, "Master")
  end
  lastGUID = guid
end

local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, el)
  acc = acc + el
  if acc < POLL then return end
  acc = 0
  local ok, err = pcall(SP.Update)
  if not ok then F.LogError("Sparkles", err) hideFx() end
end)

-- Olaylar ----------------------------------------------------------------------------------------

-- Seçili nesne değişince ve plaka gelince hemen çiz (beklemeden)
local function updateNow()
  local ok, err = pcall(SP.Update)
  if not ok then F.LogError("Sparkles", err) end
end
F:On("PLAYER_SOFT_INTERACT_CHANGED", function() SP.retarget = true updateNow() end)
F:On("NAME_PLATE_UNIT_ADDED", function() updateNow() end)
F:On("NAME_PLATE_UNIT_REMOVED", function(t)
  if fx and SP.current and SP.current.token == t then hideFx() end
end)

local graphics = { graphicsquality = true, raidgraphicsquality = true }
graphics[QUEST_CVAR:lower()] = true

F:OnReady(function()
  SP.ApplyCVars()
  F.After(5, SP.ApplyCVars) -- hesap ayarları geç gelebilir
end)

F:On("PLAYER_REGEN_DISABLED", function()
  -- Savaş başlarken (henüz kilit yokken) etkileşim hedefini durdur
  if anySoft() and F.Get("spSafeCast") ~= "off" then pause("combat") end
  hideFx()
end)

F:On("PLAYER_REGEN_ENABLED", function()
  if paused == "combat" then resume() end
  if pendingApply then SP.ApplyCVars() end
end)

F:On("CVAR_UPDATE", function(name)
  if applying or type(name) ~= "string" then return end
  if graphics[name:lower()] then F.After(1, SP.ApplyCVars) end
end)

F:On("FAL_SETTING", function(key)
  if type(key) ~= "string" or not key:match("^sp") then return end
  if key == "spColors" or key == "spStyle" or key == "spMarker" or key == "spSize" or key == "spLabel" or key == "spBright" then
    if fx then for _, g in ipairs(fx.glints) do g.placed = false end end
    return
  end
  SP.RestoreCVars(false)
  SP.ApplyCVars()
  if not anySoft() then setGate(false) hideFx() end
end)

-- Çıkışta oyunun ayarları eski hâline: eklenti silinse bile ayarlar değişik kalmaz. Girişte
-- yeniden açılır.
F:On("PLAYER_LOGOUT", function()
  if paused then
    local old = db().spPausedInteract
    if old then setCVar("SoftTargetInteract", old) end
    db().spPausedInteract = nil
  end
  showPlates()
  gate = nil
  SP.RestoreCVars(true)
end)

-- Bir önceki oturum çökmüş ve etkileşim hedefi duraklatılmış kaldıysa
F:OnReady(function()
  local old = F.db.spPausedInteract
  if old and getCVar("SoftTargetInteract") == "0" then setCVar("SoftTargetInteract", old) end
  F.db.spPausedInteract = nil
end)

-- Tanı: /parla test
function SP.Diagnose()
  local out = {}
  local function add(k, v) out[#out + 1] = k .. ": " .. tostring(v) end
  add("enabled", SP.Enabled())
  for _, n in ipairs({ QUEST_CVAR, "SoftTargetInteract", "SoftTargetIconGameObject", "SoftTargetInteractRange", "SoftTargetInteractArc", GATE }) do
    add(n, getCVar(n))
  end
  add("paused", paused or "-")
  local exists = softExists(SOFT)
  add("softinteract", exists and (readable(UnitName(SOFT)) or "?") or "-")
  add("unit / object", tostring(call(UnitExists, SOFT)) .. " / " .. tostring(call(UnitIsGameObject, SOFT)))
  local n = 0
  for _ in pairs(tokens) do n = n + 1 end
  add("nameplates", n)
  if exists then
    local cat, blocked, _, living = SP.Classify(SOFT)
    add("cursor", cursorName(SOFT) or "?")
    add("category", (cat or "-") .. (blocked and " (unable)" or "") .. (living and " (living)" or ""))
    add("wanted", cat and SP.On(cat) and hasProfession(cat))
    add("in range", inRange(SOFT))
    add("plate", plateOf(SOFT) and "yes" or "no")
  end
  add("drawing", SP.current and SP.current.cat or "-")
  return out
end
