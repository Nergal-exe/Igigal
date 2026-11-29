-- Meslek kâr analizi (eski Craft Profit Analyzer şartnamesinin geliştirilmiş hâli).
--
-- Tarif verisi nereden geliyor?
--   WoW Forever'ın 12 mesleğinde 2000'den fazla tarif var ve hayran sitelerinin sayıları birbirini
--   tutmuyor (ör. Demircilik için 462 / 506 / 512). En doğru kaynak oyunun kendisi: bir meslek
--   penceresi açıldığında eklenti oradaki tarifleri (malzemeler, adetler, çıkan ürün ve miktarı)
--   oyundan okur ve hesap genelinde saklar. Böylece:
--     * veri her zaman sunucunun güncel hâlidir (hotfix'ler dahil),
--     * eşya numaraları kesin doğrudur (AH fiyatı eşya numarasıyla bulunur),
--     * bütün karakterlerin (alt'ların) meslekleri tek katalogda birleşir.
--   Yeni tip meslek arayüzünde öğrenilmemiş tarifler de listelenir; eski tipte sadece bilinenler.
--
-- SADECE OKUR. Asla üretim yapmaz (DoTradeSkill / C_TradeSkillUI.CraftRecipe ÇAĞRILMAZ),
-- AH'de alım satım yapmaz.
local F = Igigal
local CR = {}
F.Craft = CR
local call, readable = F.call, F.readable
local L = F.L

-- Meslekler -----------------------------------------------------------------------------------
-- WoW Forever: 9 ana + 3 ikincil meslek (Classic Era ile aynı liste). Ayrıca Eritme (madencilik
-- penceresi) ve Zehirler (haydut) de üretim penceresi açar.
-- names: istemcinin kendi dilindeki adlar (tanımak için) ve eklentinin dilindeki görünen ad.
CR.PROFESSIONS = {
  { key = "alchemy", icon = "Interface\\Icons\\Trade_Alchemy", craft = true,
    names = { tr = "Simya", en = "Alchemy", de = "Alchimie", fr = "Alchimie", ru = "Алхимия", zh = "炼金术", tw = "鍊金術", es = "Alquimia" } },
  { key = "blacksmithing", icon = "Interface\\Icons\\Trade_BlackSmithing", craft = true,
    names = { tr = "Demircilik", en = "Blacksmithing", de = "Schmiedekunst", fr = "Forge", ru = "Кузнечное дело", zh = "锻造", tw = "鍛造", es = "Herrería" } },
  { key = "enchanting", icon = "Interface\\Icons\\Trade_Engraving", craft = true,
    names = { tr = "Efsunculuk", en = "Enchanting", de = "Verzauberkunst", fr = "Enchantement", ru = "Наложение чар", zh = "附魔", tw = "附魔", es = "Encantamiento" } },
  { key = "engineering", icon = "Interface\\Icons\\Trade_Engineering", craft = true,
    names = { tr = "Mühendislik", en = "Engineering", de = "Ingenieurskunst", fr = "Ingénierie", ru = "Инженерное дело", zh = "工程学", tw = "工程學", es = "Ingeniería" } },
  { key = "leatherworking", icon = "Interface\\Icons\\Trade_LeatherWorking", craft = true,
    names = { tr = "Deri İşçiliği", en = "Leatherworking", de = "Lederverarbeitung", fr = "Travail du cuir", ru = "Кожевничество", zh = "制皮", tw = "製皮", es = "Peletería" } },
  { key = "tailoring", icon = "Interface\\Icons\\Trade_Tailoring", craft = true,
    names = { tr = "Terzilik", en = "Tailoring", de = "Schneiderei", fr = "Couture", ru = "Портняжное дело", zh = "裁缝", tw = "裁縫", es = "Sastrería" } },
  { key = "mining", icon = "Interface\\Icons\\Trade_Mining", craft = true,
    names = { tr = "Madencilik", en = "Mining", de = "Bergbau", fr = "Minage", ru = "Горное дело", zh = "采矿", tw = "採礦", es = "Minería" },
    alt = { en = "Smelting", de = "Verhüttung", fr = "Fondre", ru = "Выплавка металлов", zh = "熔炼", tw = "熔煉", es = "Fundición" } },
  { key = "herbalism", icon = "Interface\\Icons\\Spell_Nature_NatureTouchGrow",
    names = { tr = "Bitki Toplama", en = "Herbalism", de = "Kräuterkunde", fr = "Herboristerie", ru = "Травничество", zh = "草药学", tw = "草藥學", es = "Herboristería" } },
  { key = "skinning", icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    names = { tr = "Deri Yüzme", en = "Skinning", de = "Kürschnerei", fr = "Dépeçage", ru = "Снятие шкур", zh = "剥皮", tw = "剝皮", es = "Desuello" } },
  { key = "cooking", icon = "Interface\\Icons\\INV_Misc_Food_15", craft = true,
    names = { tr = "Aşçılık", en = "Cooking", de = "Kochkunst", fr = "Cuisine", ru = "Кулинария", zh = "烹饪", tw = "烹飪", es = "Cocina" } },
  { key = "firstaid", icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", craft = true,
    names = { tr = "İlk Yardım", en = "First Aid", de = "Erste Hilfe", fr = "Secourisme", ru = "Первая помощь", zh = "急救", tw = "急救", es = "Primeros auxilios" } },
  { key = "poisons", icon = "Interface\\Icons\\Trade_BrewPoison", craft = true,
    names = { tr = "Zehirler", en = "Poisons", de = "Gifte", fr = "Poisons", ru = "Яды", zh = "毒药", tw = "毒藥", es = "Venenos" } },
}
local BY_KEY, BY_NAME = {}, {}
for _, p in ipairs(CR.PROFESSIONS) do
  BY_KEY[p.key] = p
  for _, n in pairs(p.names) do BY_NAME[F.Lower(n)] = p.key end
  for _, n in pairs(p.alt or {}) do BY_NAME[F.Lower(n)] = p.key end
end
CR.BY_KEY = BY_KEY

-- İstemcinin verdiği meslek adından anahtar ("Blacksmithing" -> "blacksmithing").
function CR.ProfKey(name)
  if type(name) ~= "string" then return nil end
  return BY_NAME[F.Lower(name)] or F.Lower(name):gsub("%s+", "")
end

-- Eklentinin dilinde meslek adı.
function CR.ProfName(key)
  local p = BY_KEY[key]
  if not p then return key or "?" end
  return p.names[F.LANG] or p.names.en
end

function CR.ProfIcon(key)
  local p = BY_KEY[key]
  return p and p.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Veri ----------------------------------------------------------------------------------------

function CR:DB()
  local db = F.db
  db.craft = db.craft or {}
  local c = db.craft
  c.recipes = c.recipes or {}
  if not c.purgedNonCraft then
    -- Üretimi olmayan meslekler (balıkçılık, bitki toplama, deri yüzme) katalogda olmaz.
    for key, rec in pairs(c.recipes) do
      local p = BY_KEY[rec.prof]
      if rec.prof == "fishing" or (p and not p.craft) then c.recipes[key] = nil end
    end
    c.purgedNonCraft = true
  end
  c.known = c.known or {}
  c.skills = c.skills or {}
  return c
end

function CR:Known(charKey)
  local c = self:DB()
  charKey = charKey or F.CharKey()
  c.known[charKey] = c.known[charKey] or {}
  return c.known[charKey]
end

-- Bu tarifi bilen karakterler (bu hesapta).
function CR:KnownBy(key)
  local out = {}
  for char, set in pairs(self:DB().known) do
    if set[key] then out[#out + 1] = (char:match("^[^-]+")) end
  end
  table.sort(out)
  return out
end

local generation = 0 -- her fiyat/ayar değişiminde artar, hesaplar yeniden yapılır
local function bump()
  generation = generation + 1
  F:Fire("FAL_CRAFT_UPDATED")
end

-- Tarama ---------------------------------------------------------------------------------------

local function itemIDFromLink(link) return F.ItemID(link) end

local function store(prof, rec, known, charKnown)
  local c = CR:DB()
  rec.prof = prof
  rec.seen = F.Clock()
  local old = c.recipes[rec.key]
  if old then
    -- Eksik bilgiyi eskisinden tamamla (bazen eşya bilgisi henüz yüklenmemiş olur).
    for i, r in ipairs(rec.reagents) do
      if not r.id and old.reagents and old.reagents[i] and old.reagents[i].id then r.id = old.reagents[i].id end
    end
    rec.out = rec.out or old.out
    rec.skill = rec.skill or old.skill
  end
  rec.incomplete = nil
  for _, r in ipairs(rec.reagents) do
    if not r.id then rec.incomplete = true end
  end
  c.recipes[rec.key] = rec
  if known then charKnown[rec.key] = true end
end

-- Yeni tip arayüz (C_TradeSkillUI): öğrenilmemiş tarifler de gelir.
local function scanModern()
  local T = C_TradeSkillUI
  if type(T) ~= "table" or type(T.GetAllRecipeIDs) ~= "function" then return nil end
  local ids = call(T.GetAllRecipeIDs)
  if type(ids) ~= "table" or #ids == 0 then return nil end
  local linked = call(T.IsTradeSkillLinked) or call(T.IsTradeSkillGuild) or call(T.IsNPCCrafting)
  local profName, rank, maxRank
  local info = call(T.GetBaseProfessionInfo) or call(T.GetChildProfessionInfo)
  if type(info) == "table" then
    profName, rank, maxRank = readable(info.professionName), readable(info.skillLevel), readable(info.maxSkillLevel)
  end
  if not profName and type(T.GetTradeSkillLine) == "function" then
    local _, n, r, m = call(T.GetTradeSkillLine)
    profName, rank, maxRank = n, r, m
  end
  local prof = CR.ProfKey(profName)
  if not prof or prof == "fishing" then return nil end
  local charKnown = CR:Known()
  local count = 0
  for _, id in ipairs(ids) do
    local ri = call(T.GetRecipeInfo, id)
    if type(ri) == "table" and readable(ri.name) then
      local rec = { key = prof .. ":" .. id, id = id, name = readable(ri.name), icon = readable(ri.icon), reagents = {} }
      local cat = readable(ri.categoryID) and call(T.GetCategoryInfo, ri.categoryID)
      rec.cat = type(cat) == "table" and readable(cat.name) or nil
      local sch = type(T.GetRecipeSchematic) == "function" and call(T.GetRecipeSchematic, id, false)
      if type(sch) == "table" then
        rec.out = readable(sch.outputItemID)
        rec.outMin, rec.outMax = readable(sch.quantityMin), readable(sch.quantityMax)
        for _, slot in ipairs(readable(sch.reagentSlotSchematics) or {}) do
          local basic = slot.reagentType == nil or slot.reagentType == 1
          local r1 = type(slot.reagents) == "table" and slot.reagents[1]
          if basic and type(r1) == "table" and readable(r1.itemID) then
            rec.reagents[#rec.reagents + 1] = { id = readable(r1.itemID), n = readable(slot.quantityRequired) or 1 }
          end
        end
      else
        rec.out = itemIDFromLink(call(T.GetRecipeItemLink, id))
        rec.outMin, rec.outMax = call(T.GetRecipeNumItemsProduced, id)
        local nr = call(T.GetRecipeNumReagents, id) or 0
        for r = 1, nr do
          local rname, _, rcount = call(T.GetRecipeReagentInfo, id, r)
          local rlink = call(T.GetRecipeReagentItemLink, id, r)
          rec.reagents[#rec.reagents + 1] = { id = itemIDFromLink(rlink), n = rcount or 1, name = rname }
        end
      end
      if rec.out and rec.out <= 0 then rec.out = nil end
      store(prof, rec, readable(ri.learned) == true and not linked, charKnown)
      count = count + 1
    end
  end
  return prof, count, rank, maxRank, linked
end

-- Eski tip arayüz (Classic Era tarzı GetTradeSkillInfo): sadece bilinen tarifler.
local function scanClassic()
  if type(GetNumTradeSkills) ~= "function" then return nil end
  local n = call(GetNumTradeSkills) or 0
  if n == 0 then return nil end
  local profName, rank, maxRank = call(GetTradeSkillLine)
  local prof = CR.ProfKey(profName)
  if not prof or prof == "fishing" then return nil end
  local linked = call(IsTradeSkillLinked)
  local charKnown = CR:Known()
  local cat, count = nil, 0
  for i = 1, n do
    local name, kind = call(GetTradeSkillInfo, i)
    if kind == "header" or kind == "subheader" then
      cat = name
    elseif name then
      local itemLink = call(GetTradeSkillItemLink, i)
      local recipeLink = call(GetTradeSkillRecipeLink, i)
      local spell = type(recipeLink) == "string" and tonumber(recipeLink:match("enchant:(%d+)")) or nil
      local out = itemIDFromLink(itemLink)
      local id = spell or (out and ("o" .. out)) or name
      local rec = { key = prof .. ":" .. id, id = spell, name = name, cat = cat, out = out, diff = kind, reagents = {} }
      rec.outMin, rec.outMax = call(GetTradeSkillNumMade, i)
      rec.icon = call(GetTradeSkillIcon, i)
      local tools = call(GetTradeSkillTools, i)
      if type(tools) == "string" and tools ~= "" then rec.tools = tools end
      local nr = call(GetTradeSkillNumReagents, i) or 0
      for r = 1, nr do
        local rname, _, rcount = call(GetTradeSkillReagentInfo, i, r)
        local rlink = call(GetTradeSkillReagentItemLink, i, r)
        rec.reagents[#rec.reagents + 1] = { id = itemIDFromLink(rlink), n = rcount or 1, name = rname }
      end
      store(prof, rec, not linked, charKnown)
      count = count + 1
    end
  end
  return prof, count, rank, maxRank, linked
end

-- Eski tip Efsunculuk penceresi (GetCraftInfo).
local function scanCraftFrame()
  if type(GetNumCrafts) ~= "function" then return nil end
  local n = call(GetNumCrafts) or 0
  if n == 0 then return nil end
  local profName, rank, maxRank = call(GetCraftDisplaySkillLine)
  local prof = CR.ProfKey(profName)
  if not prof or not BY_KEY[prof] then return nil end -- avcı evcil hayvan eğitimi vb. değil
  local charKnown = CR:Known()
  local cat, count = nil, 0
  for i = 1, n do
    local name, sub, kind = call(GetCraftInfo, i)
    if kind == "header" then
      cat = name
    elseif name then
      local link = call(GetCraftItemLink, i)
      local spell = type(link) == "string" and tonumber(link:match("enchant:(%d+)")) or nil
      local out = itemIDFromLink(link)
      local id = spell or (out and ("o" .. out)) or (name .. (sub or ""))
      local rec = { key = prof .. ":" .. id, id = spell, name = name, cat = cat, out = out, diff = kind, reagents = {},
        outMin = 1, outMax = 1, icon = call(GetCraftIcon, i) }
      local nr = call(GetCraftNumReagents, i) or 0
      for r = 1, nr do
        local rname, _, rcount = call(GetCraftReagentInfo, i, r)
        local rlink = call(GetCraftReagentItemLink, i, r)
        rec.reagents[#rec.reagents + 1] = { id = itemIDFromLink(rlink), n = rcount or 1, name = rname }
      end
      store(prof, rec, true, charKnown)
      count = count + 1
    end
  end
  return prof, count, rank, maxRank, false
end

local lastReport = {}
local function finishScan(prof, count, rank, maxRank, linked, verbose)
  if not prof then return false end
  local c = CR:DB()
  c.scannedAt = F.Clock()
  if not linked and type(rank) == "number" then
    c.skills[F.CharKey()] = c.skills[F.CharKey()] or {}
    c.skills[F.CharKey()][prof] = { rank = rank, max = maxRank, at = F.Clock() }
  end
  local key = prof .. count
  if verbose or lastReport[prof] ~= key then
    lastReport[prof] = key
    F.Print(L["%s: %d tarif okundu."]:format(CR.ProfName(prof), count))
  end
  bump()
  return true
end

function CR:ScanNow(verbose)
  local ok = false
  local okm, a, b, c2, d, e = pcall(scanModern)
  if okm and a then ok = finishScan(a, b, c2, d, e, verbose) or ok end
  if not ok then
    local okc, a2, b2, c3, d2, e2 = pcall(scanClassic)
    if okc and a2 then ok = finishScan(a2, b2, c3, d2, e2, verbose) or ok end
  end
  local okf, a3, b3, c4, d3, e3 = pcall(scanCraftFrame)
  if okf and a3 then ok = finishScan(a3, b3, c4, d3, e3, verbose) or ok end
  if not ok and verbose then F.Print(L["taranacak meslek penceresi yok: önce bir meslek penceresi aç."]) end
  return ok
end

-- Olaylar: pencere açılınca ve liste değişince (biraz bekleyip) tara.
local pending = false
local function scanSoon(delay)
  if pending then return end
  pending = true
  F.After(delay or 0.5, function()
    pending = false
    CR:ScanNow(false)
  end)
end
for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE", "NEW_RECIPE_LEARNED" }) do
  F:On(ev, function() scanSoon(0.6) end)
end

-- Karakterin meslek seviyeleri (pencere açmadan da).
local function readSkills()
  local c = CR:DB()
  local me = F.CharKey()
  c.skills[me] = c.skills[me] or {}
  if type(GetNumSkillLines) == "function" then
    for i = 1, (call(GetNumSkillLines) or 0) do
      local name, header, _, rank, _, _, maxRank = call(GetSkillLineInfo, i)
      local key = not header and name and BY_NAME[F.Lower(name)]
      if key then c.skills[me][key] = { rank = rank, max = maxRank, at = F.Clock() } end
    end
  elseif type(GetProfessions) == "function" then
    local list = { call(GetProfessions) }
    for _, idx in pairs(list) do
      local name, _, rank, maxRank = call(GetProfessionInfo, idx)
      local key = name and BY_NAME[F.Lower(name)]
      if key then c.skills[me][key] = { rank = rank, max = maxRank, at = F.Clock() } end
    end
  end
end
F:On("FAL_LOGIN", function() pcall(readSkills) end)
F:On("SKILL_LINES_CHANGED", function() pcall(readSkills) end)

function CR:MySkills() return self:DB().skills[F.CharKey()] or {} end

-- Hesap -----------------------------------------------------------------------------------------

local calcCache = setmetatable({}, { __mode = "k" })

-- Bir tarifin maliyet, satış ve kâr hesabı.
function CR:Calc(rec)
  local hit = calcCache[rec]
  if hit and hit.gen == generation then return hit end
  local P = F.Price
  local r = { gen = generation, reagents = {}, cost = 0, missing = 0, reliable = true, ahCount = 0, liveCount = 0, oldDays = 0 }
  -- AH fiyatının tazeliği: kaç fiyat AH'de şimdi görüldü, en eski kaç günlük.
  local function fresh(id, src)
    if src ~= "ah" or not id then return end
    r.ahCount = r.ahCount + 1
    local kind, v = P.Freshness(id)
    if kind == "live" then r.liveCount = r.liveCount + 1
    elseif kind == "days" and v > r.oldDays then r.oldDays = v end
  end
  for _, g in ipairs(rec.reagents or {}) do
    local unit, src, samples, reliable
    if g.id then unit, src, samples, reliable = P.CraftUnit(g.id, "reagent") end
    local line = { id = g.id, n = g.n or 1, name = g.name, unit = unit, src = src, samples = samples }
    fresh(g.id, src)
    if unit then
      line.total = unit * line.n
      r.cost = r.cost + line.total
      if not reliable then r.reliable = false end
    else
      r.missing = r.missing + 1
    end
    r.reagents[#r.reagents + 1] = line
  end
  local lo, hi = tonumber(rec.outMin) or 1, tonumber(rec.outMax) or tonumber(rec.outMin) or 1
  if lo <= 0 then lo = 1 end
  if hi < lo then hi = lo end
  r.made = (lo + hi) / 2 -- aralık varsa ortalaması
  if not rec.out then
    r.service = true -- eşya çıkmıyor (silaha efsun vb.): satış fiyatı yok
  else
    local unit, src, samples, reliable = P.CraftUnit(rec.out, "product")
    r.sale, r.saleSrc, r.saleSamples = unit, src, samples
    fresh(rec.out, src)
    if unit then
      r.revenue = unit * r.made
      local cut = (F.Get("ahCut") and (src == "ah" or src == "avg")) and 0.05 or 0
      r.cut = math.floor(r.revenue * cut + 0.5)
      r.netRevenue = r.revenue - r.cut
      if not reliable then r.reliable = false end
    end
    -- Satın almak mı üretmek mi: AH'den bir tane almak ile bir tane üretmenin maliyeti.
    r.buy = P.AH(rec.out)
  end
  r.stale = r.oldDays >= 2 -- en az bir fiyat 2+ gün önceki taramadan
  r.complete = r.missing == 0 and not rec.incomplete and r.netRevenue ~= nil
  if r.complete then
    r.net = r.netRevenue - r.cost
    r.pct = r.cost > 0 and (r.net / r.cost * 100) or nil
    r.perItem = r.cost / r.made
  end
  calcCache[rec] = r
  return r
end

-- Liste: ayarlara göre filtrelenmiş ve sıralanmış tarifler.
-- opts.reagent: sadece bu malzemeyi kullananlar; opts.query: arama metni.
function CR:List(opts)
  opts = opts or {}
  local c = self:DB()
  local known = self:Known()
  local fProf, fKnown, fProfit, fPriced = F.Get("craftProf"), F.Get("craftKnown"), F.Get("craftProfit"), F.Get("craftPriced")
  local q = opts.query and F.Lower(opts.query) or ""
  local out = {}
  for key, rec in pairs(c.recipes) do
    local ok = true
    if fProf ~= "all" and rec.prof ~= fProf then ok = false end
    if ok and fKnown == "known" and not known[key] then ok = false end
    if ok and fKnown == "unknown" and known[key] then ok = false end
    if ok and opts.reagent then
      local uses = false
      for _, g in ipairs(rec.reagents or {}) do if g.id == opts.reagent then uses = true end end
      ok = uses
    end
    if ok and q ~= "" then
      local name = F.Lower(rec.name or "")
      local outName = rec.out and F.Lower(F.ItemBasics(rec.out) or "") or ""
      ok = name:find(q, 1, true) ~= nil or outName:find(q, 1, true) ~= nil
    end
    if ok then
      local r = self:Calc(rec)
      if fPriced and not r.complete then ok = false end
      if ok and fProfit == "profit" and not (r.complete and r.net > 0) then ok = false end
      if ok and fProfit == "loss" and not (r.complete and r.net <= 0) then ok = false end
      if ok then out[#out + 1] = { rec = rec, calc = r, known = known[key] and true or false } end
    end
  end
  local mode = F.Get("craftSort")
  local DIFF = { optimal = 1, medium = 2, easy = 3, trivial = 4 }
  table.sort(out, function(a, b)
    local ra, rb = a.calc, b.calc
    -- Fiyatı eksik olanlar her zaman en altta (kârlı gibi görünmesin).
    if ra.complete ~= rb.complete then return ra.complete end
    if mode == "prof" then
      if a.rec.prof ~= b.rec.prof then return CR.ProfName(a.rec.prof) < CR.ProfName(b.rec.prof) end
    elseif mode == "name" then
      if a.rec.name ~= b.rec.name then return (a.rec.name or "") < (b.rec.name or "") end
    elseif mode == "skill" then
      local da, db = DIFF[a.rec.diff] or 9, DIFF[b.rec.diff] or 9
      if da ~= db then return da < db end
    elseif ra.complete then
      local va, vb
      if mode == "pct" then va, vb = ra.pct or -1e9, rb.pct or -1e9
      elseif mode == "cost" then va, vb = ra.cost, rb.cost
      elseif mode == "sale" then va, vb = ra.netRevenue or 0, rb.netRevenue or 0
      else va, vb = ra.net, rb.net end
      if va ~= vb then return va > vb end
    end
    return (a.rec.name or "") < (b.rec.name or "")
  end)
  return out
end

-- Katalogdaki meslekler (filtre için).
function CR:ProfsInCatalog()
  local seen, out = {}, {}
  for _, rec in pairs(self:DB().recipes) do
    local p = rec.prof and BY_KEY[rec.prof]
    if rec.prof and not seen[rec.prof] and rec.prof ~= "fishing" and (not p or p.craft) then
      seen[rec.prof] = true
      out[#out + 1] = rec.prof
    end
  end
  table.sort(out, function(a, b) return CR.ProfName(a) < CR.ProfName(b) end)
  return out
end

function CR:Count()
  local n, known = 0, 0
  local set = self:Known()
  for key in pairs(self:DB().recipes) do
    n = n + 1
    if set[key] then known = known + 1 end
  end
  return n, known
end

-- Fiyat örneklemesi için katalogdaki bütün eşya numaraları.
function CR:AllItemIDs()
  local seen, out = {}, {}
  local function add(id)
    if id and not seen[id] then seen[id] = true; out[#out + 1] = id end
  end
  for _, rec in pairs(self:DB().recipes) do
    add(rec.out)
    for _, g in ipairs(rec.reagents or {}) do add(g.id) end
  end
  return out
end

-- Üretim planı ----------------------------------------------------------------------------------

function CR:Plan() return F.char.plan end

function CR:PlanAdd(key, n)
  local plan = self:Plan()
  plan[key] = math.max(0, (plan[key] or 0) + (n or 1))
  if plan[key] == 0 then plan[key] = nil end
  F:Fire("FAL_CRAFT_UPDATED")
end

function CR:PlanClear()
  wipe(F.char.plan)
  F:Fire("FAL_CRAFT_UPDATED")
end

-- Planın toplamı: ortak malzemeler birleşir; çantada olan düşülür.
function CR:PlanSummary()
  local recipes = self:DB().recipes
  local mats, order = {}, {}
  local sum = { items = {}, invest = 0, missingCost = 0, revenue = 0, net = 0, unknown = 0, crafts = 0 }
  for key, n in pairs(self:Plan()) do
    local rec = recipes[key]
    if rec then
      local r = self:Calc(rec)
      sum.items[#sum.items + 1] = { rec = rec, n = n, calc = r }
      sum.crafts = sum.crafts + n
      for _, g in ipairs(r.reagents) do
        local id = g.id or ("?" .. (g.name or ""))
        local m = mats[id]
        if not m then
          m = { id = g.id, name = g.name, need = 0, unit = g.unit, src = g.src }
          mats[id] = m
          order[#order + 1] = m
        end
        m.need = m.need + g.n * n
      end
      if r.netRevenue then sum.revenue = sum.revenue + r.netRevenue * n else sum.unknown = sum.unknown + 1 end
    end
  end
  for _, m in ipairs(order) do
    if m.id and F.Inventory then
      -- Envanter modülü açıksa: çanta + banka + posta + hesap bankası + alt karakterler.
      local _, _, _, all = F.Inventory:Totals(m.id)
      m.have = all
    else
      m.have = m.id and F.ItemCount(m.id) or 0
    end
    m.missing = math.max(0, m.need - m.have)
    if m.unit then
      sum.invest = sum.invest + m.unit * m.need
      sum.missingCost = sum.missingCost + m.unit * m.missing
    else
      sum.unknown = sum.unknown + 1
    end
  end
  for _, m in ipairs(order) do
    if m.id and not m.name then m.name = F.ItemBasics(m.id) end
  end
  table.sort(order, function(a, b)
    local am, bm = a.missing > 0, b.missing > 0
    if am ~= bm then return am end
    return (a.name or "") < (b.name or "")
  end)
  table.sort(sum.items, function(a, b) return (a.rec.name or "") < (b.rec.name or "") end)
  sum.materials = order
  sum.net = sum.revenue - sum.invest
  return sum
end

-- Alışveriş listesini KENDİ sohbetine yazar (kimseye göndermez).
function CR:PrintShopping()
  local s = self:PlanSummary()
  if #s.materials == 0 then F.Print(L["plan boş."]) return end
  F.Print(L["Alışveriş listesi:"])
  for _, m in ipairs(s.materials) do
    if m.missing > 0 then
      local name = m.id and (select(2, F.ItemBasics(m.id)) or F.ItemBasics(m.id)) or m.name or "?"
      F.Print(("  %d x %s  %s"):format(m.missing, name, m.unit and F.Money(m.unit * m.missing, true) or "?"))
    end
  end
  F.Print(L["Eksik malzeme maliyeti:"] .. " " .. F.Money(s.missingCost))
end

-- Ayar veya fiyat değişince hesapları yenile.
F:On("FAL_PRICES_UPDATED", bump)
F:On("AUCTION_HOUSE_CLOSED", function() F.After(0.2, bump) end)
F:On("FAL_SETTING", function(key)
  if key == "ahCut" or key == "craftPriceMode" or key == "craftUseVendor" then bump() end
end)
F:On("BAG_UPDATE_DELAYED", function() F:Fire("FAL_CRAFT_BAGS") end)
