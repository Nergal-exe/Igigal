-- Need / Greed zar takibi: bir eşyaya kim Need, kim Greed attı, kim pas geçti, kaç attı
-- ve kim kazandı. Zindan/raid boyunca geçmiş tutulur, kimin kaç eşya aldığı sayılır.
--
-- SADECE OKUR. Asla senin yerine zar atmaz, pas geçmez, loot toplamaz.
-- Bilgi kaynakları (hangisi varsa):
--   1) START_LOOT_ROLL        -> zar penceresi açıldı (eşya, süre)
--   2) C_LootHistory          -> oyunun kendi zar geçmişi (yeni ve klasik API ikisi de)
--   3) Sohbet loot satırları  -> "Need Roll - 54 for [x] by Ali" (yedek)
local F = Igigal
local R = {}
F.Rolls = R
local call, readable = F.call, F.readable
local L = F.L

R.NEED, R.GREED, R.DE, R.PASS, R.WAITING = "need", "greed", "de", "pass", "waiting"
local ORDER = { need = 1, greed = 2, de = 3, pass = 4, waiting = 5 }
R.ORDER = ORDER
R.drops = {}          -- şu an takip edilen eşyalar (eskiden yeniye)
local LOG_MAX = 400
local ARCHIVE_MAX = 20

local nextID = 0

local function number(v)
  v = readable(v)
  if type(v) == "number" then return v end
  if type(v) == "string" then return tonumber((v:gsub("[^%d]", ""))) end
end

-- Grup ---------------------------------------------------------------------------------------

local function units()
  local list = { "player" }
  local n = call(GetNumGroupMembers) or 0
  if call(IsInRaid) then
    for i = 1, n do list[#list + 1] = "raid" .. i end
  else
    for i = 1, math.max(0, n - 1) do list[#list + 1] = "party" .. i end
  end
  return list
end

function R.Roster()
  local out, seen = {}, {}
  for _, u in ipairs(units()) do
    local name = F.PlainName(call(UnitName, u))
    if name and not seen[name] then
      seen[name] = true
      local _, class = call(UnitClass, u)
      out[#out + 1] = { name = name, class = class, isSelf = call(UnitIsUnit, u, "player") or u == "player" }
    end
  end
  return out
end

local function classOf(name)
  for _, u in ipairs(units()) do
    if F.PlainName(call(UnitName, u)) == name then
      local _, class = call(UnitClass, u)
      return class
    end
  end
end

-- Kayıt (zindan / raid başına) ----------------------------------------------------------------

function R:Run()
  local c = F.char
  if type(c.rollRun) ~= "table" then
    c.rollRun = { startedAt = F.Clock(), name = nil, log = {}, wins = {} }
  end
  return c.rollRun
end

function R:NewRun(instance, name)
  local c = F.char
  local old = c.rollRun
  if type(old) == "table" and type(old.log) == "table" and #old.log > 0 then
    table.insert(c.rollArchive, 1, old)
    while #c.rollArchive > ARCHIVE_MAX do table.remove(c.rollArchive) end
  end
  c.rollRun = { instance = instance, name = name, startedAt = F.Clock(), log = {}, wins = {} }
  F:Fire("FAL_ROLLS_UPDATED")
end

local function checkInstance()
  if type(GetInstanceInfo) ~= "function" then return end
  local ok, name, kind, _, _, _, _, _, id = pcall(GetInstanceInfo)
  if not ok then return end
  name, kind, id = readable(name), readable(kind), readable(id)
  if kind == nil or kind == "none" or id == nil then return end
  local run = R:Run()
  if run.instance ~= id then
    R:NewRun(id, type(name) == "string" and name or nil)
  elseif type(name) == "string" then
    run.name = name
  end
end

local function recordWin(drop)
  if drop.demo or drop.counted or not drop.winner then return end
  local run = R:Run()
  drop.counted = true
  local list = run.wins[drop.winner.name]
  if type(list) ~= "table" then
    list = {}
    run.wins[drop.winner.name] = list
  end
  list[#list + 1] = drop.link or "?"
end

-- Bu kayıtta biri (bu eşya hariç) kaç eşya kazandı.
function R:WinsBefore(name, drop)
  local run = R:Run()
  local list = run.wins[name]
  local n = type(list) == "table" and #list or 0
  if drop and drop.counted and drop.winner and drop.winner.name == name then n = n - 1 end
  return math.max(0, n)
end

local function fillEntry(e, drop)
  e.link = drop.link or e.link
  e.id = drop.itemID or e.id
  e.icon = drop.icon or e.icon
  e.q = drop.quality or e.q
  e.boss = e.boss or drop.boss
  e.passed = drop.allPassed or nil
  local w = drop.winner
  e.wn, e.wc = w and w.name or nil, w and w.class or nil
  e.wme = w and (w.isSelf or w.name == F.MyName()) or nil
  local players = {}
  for _, p in ipairs(drop.players) do
    if p.kind ~= R.WAITING or p.winner then
      players[#players + 1] = { n = p.name, c = p.class, k = p.kind, r = p.roll, w = p.winner or nil, me = p.isSelf or nil }
    end
  end
  e.players = players
end

local function recordLog(drop)
  if drop.demo or not drop.done then return end
  local run = R:Run()
  local e = drop.logEntry
  if not e then
    e = { t = F.Clock() }
    drop.logEntry = e
    table.insert(run.log, e)
    while #run.log > LOG_MAX do table.remove(run.log, 1) end
  end
  fillEntry(e, drop)
  F:Fire("FAL_ROLLS_UPDATED")
end

local function changed() F:Fire("FAL_ROLLS_CHANGED") end

function R:CheckDone(drop)
  if not drop.done and (drop.winner or drop.allPassed) then
    drop.done = true
    drop.doneAt = F.Now()
  end
  if drop.winner then recordWin(drop) end
  if drop.done then recordLog(drop) end
end

-- Eşyalar ------------------------------------------------------------------------------------

local function itemFacts(drop)
  if not drop.link then return end
  local info = F.ItemInfo(drop.link)
  if info then
    drop.quality = drop.quality or readable(info[3])
    drop.icon = drop.icon or readable(info[10])
    drop.name = readable(info[1]) or drop.name
  end
  drop.icon = drop.icon or F.ItemIcon(drop.link)
  drop.name = drop.name or drop.link:match("%[(.-)%]")
end

function R:NewDrop(link)
  nextID = nextID + 1
  local drop = { id = nextID, link = link, itemID = F.ItemID(link), players = {}, born = F.Now() }
  drop.expireAt = drop.born + 300 -- 5 dakikada bitmeyen zar düşer
  itemFacts(drop)
  table.insert(self.drops, drop)
  return drop
end

-- En eski bitmemiş, bu eşyaya ait ve testi geçen kayıt.
local function findOpen(itemID, test)
  if not itemID then return nil end
  for _, d in ipairs(R.drops) do
    if not d.done and not d.demo and d.itemID == itemID and (not test or test(d)) then return d end
  end
end

-- İsimler farklı kaynaklardan farklı biçimde gelebilir (renk kodu, sunucu eki, büyük/küçük harf,
-- boşluk; sohbetteki "Sen" yerine gerçek isim). Karşılaştırma bu farkları yok sayar ki aynı kişi
-- listede iki kez görünmesin.
-- Aksanlı harfler (é, ö, ñ...) sade harfe: "Nérgal" ile "Nergal" aynı kişi.
local FOLD = {
  ["à"] = "a", ["á"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a", ["å"] = "a", ["æ"] = "ae", ["ç"] = "c",
  ["è"] = "e", ["é"] = "e", ["ê"] = "e", ["ë"] = "e", ["ì"] = "i", ["í"] = "i", ["î"] = "i", ["ï"] = "i", ["ı"] = "i",
  ["ð"] = "d", ["ñ"] = "n", ["ò"] = "o", ["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o", ["ø"] = "o",
  ["ù"] = "u", ["ú"] = "u", ["û"] = "u", ["ü"] = "u", ["ý"] = "y", ["ÿ"] = "y", ["ş"] = "s", ["ğ"] = "g", ["ß"] = "ss",
}
local function fold(s)
  for from, to in pairs(FOLD) do
    if s:find(from, 1, true) then s = s:gsub(from, to) end
  end
  return s
end

-- Tam isim anahtarı ve ilk kelime anahtarı. WoW Forever bazı yerlerde karakterin soyadını da
-- verir ("Nérgal Erra"), bazı yerlerde sadece adını ("Nérgal"); ikisi aynı kişidir.
local function nameKeys(name)
  local plain = F.PlainName(name) or name
  if type(plain) ~= "string" then return nil end
  local low = fold(F.Lower(plain))
  local first = low:match("^%s*(%S+)") or low
  local single = not low:match("%S%s+%S")
  return (low:gsub("%s+", "")), first, single
end

-- İki isim aynı kişi mi? Tam eşit, ya da biri tek kelime ve ilk kelimeleri aynı.
local function sameName(a, b)
  local ka, fa, sa = nameKeys(a)
  local kb, fb, sb = nameKeys(b)
  if not ka or not kb then return false end
  if ka == kb then return true end
  return fa == fb and (sa or sb)
end

local function findPlayer(drop, name, isSelf)
  local me = F.MyName()
  isSelf = isSelf or (me and sameName(name, me)) or name == L["Sen"]
  for _, p in ipairs(drop.players) do
    if sameName(p.name, name) or (isSelf and p.isSelf) then
      -- Yer tutucu "Sen" yerine gerçek isim geldiyse onu yaz.
      if p.name == L["Sen"] and name ~= L["Sen"] then p.name = name end
      return p
    end
  end
  local p = { name = name, kind = R.WAITING, class = classOf(name), isSelf = isSelf or (name == F.MyName()) or nil }
  table.insert(drop.players, p)
  return p
end

-- Need önce, sonra Greed, sonra DE; her biri zara göre. Bekleyenler ve pas geçenler ayrı.
function R.Sorted(drop)
  local rolled, waiting, passed = {}, {}, {}
  for _, p in ipairs(drop.players) do
    if p.kind == R.WAITING then
      waiting[#waiting + 1] = p
    elseif p.kind == R.PASS then
      passed[#passed + 1] = p
    else
      rolled[#rolled + 1] = p
    end
  end
  table.sort(rolled, function(a, b)
    if (a.winner == true) ~= (b.winner == true) then return a.winner == true end
    if ORDER[a.kind] ~= ORDER[b.kind] then return ORDER[a.kind] < ORDER[b.kind] end
    local ra, rb = a.roll or -1, b.roll or -1
    if ra ~= rb then return ra > rb end
    return (a.name or "") < (b.name or "")
  end)
  local byName = function(a, b) return (a.name or "") < (b.name or "") end
  table.sort(waiting, byName)
  table.sort(passed, byName)
  return rolled, waiting, passed
end

-- 1) Zar penceresi açıldı --------------------------------------------------------------------

function R:OnStartRoll(rollID, rollTime)
  rollID = readable(rollID)
  if not rollID then return end
  for _, d in ipairs(self.drops) do
    if d.rollID == rollID then return end
  end
  local link = call(GetLootRollItemLink, rollID)
  link = type(link) == "string" and link or nil
  local drop = findOpen(F.ItemID(link), function(d) return d.rollID == nil end) or self:NewDrop(link)
  drop.rollID = rollID
  local ms = readable(rollTime)
  if type(ms) ~= "number" or ms <= 0 then
    local left = call(GetLootRollTimeLeft, rollID)
    ms = (type(left) == "number" and left > 0) and left or 60000
  end
  drop.rollTime = ms / 1000
  drop.rollEnds = F.Now() + drop.rollTime
  if type(GetLootRollItemInfo) == "function" then
    local ok, icon, name, _, quality, bop = pcall(GetLootRollItemInfo, rollID)
    if ok then
      drop.icon = readable(icon) or drop.icon
      drop.name = readable(name) or drop.name
      local q = readable(quality)
      if type(q) == "number" then drop.quality = q end
      drop.bop = readable(bop) and true or false
    end
  end
  -- Gruptaki herkesi "bekliyor" olarak ekle: kimin henüz seçmediği görünsün.
  for _, m in ipairs(R.Roster()) do
    local p = findPlayer(drop, m.name, m.isSelf)
    p.class = p.class or m.class
  end
  self:BindHistory(drop)
  changed()
end

-- 2a) Yeni tip C_LootHistory (GetSortedInfoForDrop) -------------------------------------------

local function kindFromState(state)
  state = readable(state)
  local S = (Enum and Enum.EncounterLootDropRollState) or {}
  if state == (S.NeedMainSpec or 0) or state == (S.NeedOffSpec or 1) then return R.NEED end
  if state == (S.Transmog or 2) then return R.GREED end
  if state == (S.Greed or 3) then return R.GREED end
  if state == (S.Pass or 5) then return R.PASS end
  return R.WAITING
end

local function boundTo(enc, key)
  for _, d in ipairs(R.drops) do
    if d.enc == enc and d.key == key then return d end
  end
end

local bossNames = {}
local function bossName(enc)
  if enc == nil then return nil end
  if bossNames[enc] then return bossNames[enc] end
  local H = C_LootHistory
  local info = H and call(H.GetInfoForEncounter, enc)
  local name = type(info) == "table" and readable(info.encounterName)
  if type(name) == "string" and name ~= "" then
    bossNames[enc] = name
    return name
  end
end

local function applyModern(drop, info)
  local link = readable(info.itemHyperlink)
  if type(link) == "string" then
    drop.link = link
    drop.itemID = F.ItemID(link) or drop.itemID
    itemFacts(drop)
  end
  drop.boss = drop.boss or bossName(drop.enc)
  local list = readable(info.rollInfos)
  if type(list) == "table" then
    for _, r in ipairs(list) do
      local name = type(r) == "table" and F.PlainName(readable(r.playerName))
      if name then
        local p = findPlayer(drop, name, readable(r.isSelf) == true)
        local class = readable(r.playerClass)
        if type(class) == "string" then p.class = class end
        local kind = kindFromState(r.state)
        if kind ~= R.WAITING or p.kind == R.WAITING then p.kind = kind end
        p.roll = number(r.roll) or p.roll
        if readable(r.isWinner) == true then p.winner = true end
      end
    end
  end
  local w = readable(info.winner)
  local wname = type(w) == "table" and F.PlainName(readable(w.playerName))
  if wname then
    local p = findPlayer(drop, wname, readable(w.isSelf) == true)
    p.winner = true
    local class = readable(w.playerClass)
    if type(class) == "string" then p.class = class end
  end
  for _, p in ipairs(drop.players) do
    if p.winner then drop.winner = { name = p.name, class = p.class, isSelf = p.isSelf } end
  end
  if readable(info.allPassed) == true then drop.allPassed = true end
  R:CheckDone(drop)
end

local function modernFinished(info)
  return type(readable(info.winner)) == "table" or readable(info.allPassed) == true
end

local function modernDrops()
  local out, H = {}, C_LootHistory
  if not H or type(H.GetAllEncounterInfos) ~= "function" then return out end
  local encounters = call(H.GetAllEncounterInfos)
  if type(encounters) ~= "table" then return out end
  for _, e in ipairs(encounters) do
    local enc = type(e) == "table" and readable(e.encounterID)
    local drops = enc and call(H.GetSortedDropsForEncounter, enc)
    if type(drops) == "table" then
      for _, info in ipairs(drops) do
        if type(info) == "table" then out[#out + 1] = { enc = enc, info = info } end
      end
    end
  end
  return out
end

function R:BindHistory(drop)
  -- yeni tip
  for _, h in ipairs(modernDrops()) do
    local key = readable(h.info.lootListKey)
    if key and not boundTo(h.enc, key) and not modernFinished(h.info)
        and F.ItemID(readable(h.info.itemHyperlink)) == drop.itemID then
      drop.enc, drop.key = h.enc, key
      applyModern(drop, h.info)
      return true
    end
  end
  -- klasik tip: rollID ile eşleşir
  self:ScanClassic()
end

function R:OnModernDrop(enc, key)
  enc, key = readable(enc), readable(key)
  local H = C_LootHistory
  if not enc or not key or not H or type(H.GetSortedInfoForDrop) ~= "function" then return end
  local info = call(H.GetSortedInfoForDrop, enc, key)
  if type(info) ~= "table" then return end
  local drop = boundTo(enc, key)
  if not drop then
    local link = readable(info.itemHyperlink)
    drop = findOpen(F.ItemID(link), function(d) return d.enc == nil end)
    if not drop then
      if modernFinished(info) then return end -- eski bir eşya
      drop = self:NewDrop(type(link) == "string" and link or nil)
    end
    drop.enc, drop.key = enc, key
  end
  applyModern(drop, info)
  changed()
end

-- 2b) Klasik tip C_LootHistory (GetItem / GetPlayerInfo) ---------------------------------------

local CLASSIC_KIND = { [0] = R.PASS, [1] = R.NEED, [2] = R.GREED, [3] = R.DE }

function R:ScanClassic()
  local H = C_LootHistory
  if not H or type(H.GetItem) ~= "function" or type(H.GetNumItems) ~= "function" then return end
  local n = call(H.GetNumItems) or 0
  local any = false
  for i = 1, n do
    local rollID, link, numPlayers, isDone, winnerIdx = call(H.GetItem, i)
    if rollID then
      local drop
      for _, d in ipairs(self.drops) do
        if d.rollID == rollID then drop = d end
      end
      if drop and not drop.demo then
        if type(link) == "string" then drop.link = link; drop.itemID = F.ItemID(link) or drop.itemID end
        for p = 1, (numPlayers or 0) do
          local name, class, rollType, roll, isWinner = call(H.GetPlayerInfo, i, p)
          name = F.PlainName(name)
          if name then
            local pl = findPlayer(drop, name)
            if type(class) == "string" then pl.class = class end
            local kind = CLASSIC_KIND[rollType]
            if kind then pl.kind = kind end
            pl.roll = number(roll) or pl.roll
            if isWinner then pl.winner = true end
          end
        end
        for _, pl in ipairs(drop.players) do
          if pl.winner then drop.winner = { name = pl.name, class = pl.class, isSelf = pl.isSelf } end
        end
        if isDone and not drop.winner then
          local allPass = true
          for _, pl in ipairs(drop.players) do
            if pl.kind ~= R.PASS and pl.kind ~= R.WAITING then allPass = false end
          end
          if allPass and not winnerIdx then drop.allPassed = true end
        end
        self:CheckDone(drop)
        any = true
      end
    end
  end
  if any then changed() end
end

-- 3) Sohbet satırları (yedek) -----------------------------------------------------------------

-- Yeni istemcilerde satırların başında "[Loot]" linki olur.
local LOOT_LINK = "|HlootHistory:[^|]*|h.-|h%s*:?%s*"

-- Oyunun biçimini ("%s won: %s", "%2$s ..." gibi) Lua desenine çevirir.
function R.Compile(fmt)
  if type(fmt) ~= "string" then return nil end
  fmt = fmt:gsub(LOOT_LINK, ""):gsub("%s+$", "")
  if fmt == "" then return nil end
  local out, order, i = {}, {}, 1
  while i <= #fmt do
    local c = fmt:sub(i, i)
    if c == "%" then
      local pos, kind = fmt:match("^%%(%d)%$([sd])", i)
      local skip = 4
      if not kind then kind, skip = fmt:match("^%%([sd])", i), 2 end
      if kind then
        order[#order + 1] = tonumber(pos) or (#order + 1)
        out[#out + 1] = kind == "d" and "([%d%.,]+)" or "(.-)"
        i = i + skip
      else
        out[#out + 1] = "%%"
        i = i + (fmt:sub(i + 1, i + 1) == "%" and 2 or 1)
      end
    elseif c:find("[%(%)%.%+%-%*%?%[%]%^%$]") then
      out[#out + 1] = "%" .. c
      i = i + 1
    else
      out[#out + 1] = c
      i = i + 1
    end
  end
  local sorted = {}
  for k, v in ipairs(order) do sorted[k] = v end
  table.sort(sorted)
  local rank = {}
  for k, v in ipairs(sorted) do rank[v] = rank[v] or k end
  for k, v in ipairs(order) do order[k] = rank[v] end
  return { pattern = table.concat(out) .. "$", order = order }
end

function R.Match(compiled, line)
  if not compiled or type(line) ~= "string" then return nil end
  line = line:gsub(LOOT_LINK, ""):gsub("^%[[^%]]+%]:%s*", ""):gsub("%s+$", "")
  local caps = { line:match("^" .. compiled.pattern) }
  if #caps == 0 then return nil end
  local args = {}
  for k, idx in ipairs(compiled.order) do args[idx] = caps[k] end
  return args
end

-- { biçim, anlamı, isim sırası ("self" = sen), eşya sırası, zar sırası }
-- Daha özel satırlar önce ("You won" -> "%s won").
local rules
local function chatRules()
  if rules then return rules end
  local function f(name, english)
    local fmt = readable(_G[name])
    if type(fmt) ~= "string" then fmt = english end
    return R.Compile(fmt)
  end
  rules = {
    { f("LOOT_ROLL_YOU_WON", "You won: %s"), "won", "self", 1 },
    { f("LOOT_ROLL_WON", "%s won: %s"), "won", 1, 2 },
    { f("LOOT_ROLL_ALL_PASSED", "Everyone passed on: %s"), "allpassed", nil, 1 },
    { f("LOOT_ROLL_ROLLED_NEED_ROLE_BONUS"), R.NEED, 3, 2, 1 },
    { f("LOOT_ROLL_ROLLED_NEED", "Need Roll - %d for %s by %s"), R.NEED, 3, 2, 1 },
    { f("LOOT_ROLL_ROLLED_TRANSMOG"), R.GREED, 3, 2, 1 },
    { f("LOOT_ROLL_ROLLED_GREED", "Greed Roll - %d for %s by %s"), R.GREED, 3, 2, 1 },
    { f("LOOT_ROLL_ROLLED_DE", "Disenchant Roll - %d for %s by %s"), R.DE, 3, 2, 1 },
    { f("LOOT_ROLL_NEED_SELF", "You have selected Need for: %s"), R.NEED, "self", 1 },
    { f("LOOT_ROLL_GREED_SELF", "You have selected Greed for: %s"), R.GREED, "self", 1 },
    { f("LOOT_ROLL_DISENCHANT_SELF", "You have selected Disenchant for: %s"), R.DE, "self", 1 },
    { f("LOOT_ROLL_TRANSMOG_SELF"), R.GREED, "self", 1 },
    { f("LOOT_ROLL_PASSED_SELF_AUTO", "You automatically passed on: %s because you cannot loot that item."), R.PASS, "self", 1 },
    { f("LOOT_ROLL_PASSED_SELF", "You passed on: %s"), R.PASS, "self", 1 },
    { f("LOOT_ROLL_NEED", "%s has selected Need for: %s"), R.NEED, 1, 2 },
    { f("LOOT_ROLL_GREED", "%s has selected Greed for: %s"), R.GREED, 1, 2 },
    { f("LOOT_ROLL_DISENCHANT", "%s has selected Disenchant for: %s"), R.DE, 1, 2 },
    { f("LOOT_ROLL_TRANSMOG"), R.GREED, 1, 2 },
    { f("LOOT_ROLL_PASSED_AUTO", "%s automatically passed on: %s because he cannot loot that item."), R.PASS, 1, 2 },
    { f("LOOT_ROLL_PASSED_AUTO_FEMALE", "%s automatically passed on: %s because she cannot loot that item."), R.PASS, 1, 2 },
    { f("LOOT_ROLL_PASSED", "%s passed on: %s"), R.PASS, 1, 2 },
    { f("LOOT_ROLL_LOST_ROLL"), "rolled", "self", 3, 2 },
  }
  return rules
end

-- Bir loot satırının anlamı: { kind, who, item, roll, mine } veya nil.
function R.ReadChat(line)
  line = readable(line)
  if type(line) ~= "string" or not line:find("item:", 1, true) then return nil end
  for _, rule in ipairs(chatRules()) do
    local args = rule[1] and R.Match(rule[1], line)
    if args then
      local mine = rule[3] == "self"
      local who = (not mine and rule[3]) and args[rule[3]] or nil
      local item = args[rule[4]]
      if type(who) == "string" and type(item) == "string" and not item:find("item:", 1, true) and who:find("item:", 1, true) then
        who, item = item, who
      end
      return { kind = rule[2], who = who, item = item, roll = rule[5] and number(args[rule[5]]) or nil, mine = mine }
    end
  end
end

local function chatDrop(itemID)
  local drop = findOpen(itemID)
  if drop or not itemID then return drop end
  for i = #R.drops, 1, -1 do
    local d = R.drops[i]
    if d.done and not d.demo and d.itemID == itemID then return d end
  end
end

function R:OnLootChat(line)
  local said = R.ReadChat(line)
  if not said or said.kind == "rolled" or type(said.item) ~= "string" then return end
  local itemID = F.ItemID(said.item)
  local drop = chatDrop(itemID)
  if not drop then
    -- Zar penceresi bizde açılmadıysa (ör. uzaktaydık) yine de kaydet.
    if said.kind == "won" or said.kind == "allpassed" then return end
    drop = self:NewDrop(said.item:match("(|c%x+|Hitem:.-|h.-|h|r)") or said.item)
  end
  local name = said.mine and (F.MyName() or L["Sen"]) or F.PlainName(said.who)
  local late = drop.done
  if said.kind == "allpassed" then
    drop.allPassed = true
  elseif name then
    local p = findPlayer(drop, name, said.mine)
    if said.kind == "won" then
      p.winner = true
      drop.winner = { name = name, class = p.class, isSelf = p.isSelf }
    else
      if not (late and p.kind ~= R.WAITING) then p.kind = said.kind end
      if said.roll and not (late and p.roll) then p.roll = said.roll end
    end
  end
  self:CheckDone(drop)
  changed()
end

-- Temizlik --------------------------------------------------------------------------------------

function R:Prune()
  local now, keep = F.Now(), {}
  local linger = tonumber(F.Get("rollLinger")) or 15
  local any = false
  for _, d in ipairs(self.drops) do
    local old = (d.done and now - d.doneAt > linger and not d.hold) or (not d.done and now > d.expireAt)
    if old then any = true else keep[#keep + 1] = d end
  end
  self.drops = keep
  return any
end

-- Takip penceresinde gösterilecekler (kalite filtresi uygulanmış, kapatılmamış).
function R:Visible()
  self:Prune()
  for _, d in ipairs(self.drops) do
    if d.link and (not d.name or not d.icon or not d.quality) then itemFacts(d) end
  end
  local list, minQ = {}, tonumber(F.Get("rollMinQuality")) or 0
  for _, d in ipairs(self.drops) do
    if not d.hidden and (d.demo or not d.quality or d.quality >= minQ) then list[#list + 1] = d end
  end
  return list
end

function R:Dismiss(drop)
  for _, d in ipairs(self.drops) do
    if drop == nil or d == drop then d.hidden = true end
  end
  changed()
end

-- Paylaş (sadece butona tıklayınca) -------------------------------------------------------------

local KIND_TEXT = setmetatable({ need = "Need", greed = "Greed", de = "DE" }, {
  __index = function(_, k) if k == "pass" then return L["Pas"] end end,
})
R.KIND_TEXT = KIND_TEXT

function R.ShareText(drop)
  local item = drop.link or drop.name or L["eşya"]
  if drop.allPassed then return L["Herkes pas geçti: %s"]:format(item) end
  if not drop.winner then return nil end
  local wp
  for _, p in ipairs(drop.players) do
    if p.winner then wp = p end
  end
  local detail = wp and wp.kind and KIND_TEXT[wp.kind]
  if detail and wp.roll then detail = detail .. " " .. wp.roll end
  return L["%s kazandı: %s"]:format(drop.winner.name, item) .. (detail and (" (" .. detail .. ")") or "")
end

local function groupChannel()
  if LE_PARTY_CATEGORY_INSTANCE and call(IsInGroup, LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  if call(IsInRaid) then return "RAID" end
  if call(IsInGroup) then return "PARTY" end
end

function R:Share(drop)
  local text = drop and R.ShareText(drop)
  if not text then return end
  local channel = F.Get("shareChannel") ~= "self" and groupChannel() or nil
  if not channel or drop.demo then
    F.Print(text)
    return
  end
  if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" and call(C_ChatInfo.InChatMessagingLockdown) then
    F.Print(L["oyun şu an eklentilerin sohbete yazmasına izin vermiyor (boss savaşı?). Birazdan tekrar dene."])
    return
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if type(send) == "function" and pcall(send, F.ChatSafe(text), channel) then drop.shared = true end
end

-- Sohbetteki zar kalabalığını gizle (isteğe bağlı) -------------------------------------------------

local function chatFilter(_, _, line)
  if not F.Get("hideRollSpam") then return false end
  local said = R.ReadChat(line)
  return said ~= nil and said.kind ~= "won" and said.kind ~= "allpassed"
end
do
  local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
  if type(add) == "function" then pcall(add, "CHAT_MSG_LOOT", chatFilter) end
end

-- Test / örnek ----------------------------------------------------------------------------------
-- Uydurma bir eşya ve uydurma oyuncular. Gerçek loot'a ASLA dokunmaz.

local FAKE = {
  { "Brakka", "WARRIOR" }, { "Elowen", "PRIEST" }, { "Grimtusk", "HUNTER" }, { "Mira", "MAGE" },
  { "Fenwick", "ROGUE" }, { "Isolde", "PALADIN" }, { "Kaelen", "DRUID" }, { "Varek", "WARLOCK" },
}

function R:Demo()
  for i = #self.drops, 1, -1 do
    if self.drops[i].demo then table.remove(self.drops, i) end
  end
  local drop = self:NewDrop("|cff0070dd|Hitem:5191::::::::60:::::|h[Cruel Barb]|h|r")
  drop.demo, drop.quality, drop.name = true, 3, drop.name or "Cruel Barb"
  drop.icon = drop.icon or 135346
  drop.rollTime = 12
  drop.rollEnds = F.Now() + drop.rollTime
  local _, myClass = call(UnitClass, "player")
  table.insert(drop.players, { name = F.MyName() or L["Sen"], class = myClass, kind = R.WAITING, isSelf = true })
  for _, c in ipairs(FAKE) do
    table.insert(drop.players, { name = c[1], class = c[2], kind = R.WAITING })
  end
  local plan = {
    { 0.8, 2, R.NEED, 87 }, { 1.4, 5, R.GREED, 63 }, { 2.0, 3, R.PASS }, { 2.6, 4, R.NEED, 42 },
    { 3.0, 6, R.NEED, 91 }, { 3.6, 7, R.GREED, 12 }, { 4.2, 8, R.PASS }, { 5.0, 1, R.GREED, 55 },
  }
  local after = C_Timer and C_Timer.After
  for _, step in ipairs(plan) do
    local fn = function()
      local p = drop.players[step[2]]
      if p and p.kind == R.WAITING then p.kind, p.roll = step[3], step[4] end
      changed()
    end
    if after then after(step[1], fn) else fn() end
  end
  local finish = function()
    local best
    for _, p in ipairs(drop.players) do
      if p.roll and p.kind ~= R.PASS then
        if not best or ORDER[p.kind] < ORDER[best.kind] or (p.kind == best.kind and p.roll > best.roll) then best = p end
      end
    end
    if best then
      best.winner = true
      drop.winner = { name = best.name, class = best.class, isSelf = best.isSelf }
    else
      drop.allPassed = true
    end
    R:CheckDone(drop)
    changed()
  end
  if after then after(6.5, finish) else finish() end
  if F.RollTracker then F.RollTracker:ForceShow() end
  changed()
end

-- Olaylar ---------------------------------------------------------------------------------------

F:On("START_LOOT_ROLL", function(rollID, rollTime) R:OnStartRoll(rollID, rollTime) end)
F:On("LOOT_HISTORY_UPDATE_DROP", function(enc, key) R:OnModernDrop(enc, key) end)
F:On("LOOT_HISTORY_ROLL_CHANGED", function() R:ScanClassic() end)
F:On("LOOT_HISTORY_ROLL_COMPLETE", function() R:ScanClassic() end)
F:On("LOOT_HISTORY_FULL_UPDATE", function() R:ScanClassic() end)
F:On("CHAT_MSG_LOOT", function(line) R:OnLootChat(line) end)
F:On("CANCEL_LOOT_ROLL", function(rollID)
  rollID = readable(rollID)
  for _, d in ipairs(R.drops) do
    if d.rollID == rollID then d.closed = true end
  end
  changed()
end)
F:On("PLAYER_ENTERING_WORLD", function()
  checkInstance()
  local open = call(GetActiveLootRollIDs)
  if type(open) == "table" then
    for _, id in ipairs(open) do R:OnStartRoll(id) end
  end
end)
