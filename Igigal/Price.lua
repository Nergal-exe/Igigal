-- Fiyatlar: kullandığın AH eklentisinden (Auctioneer, Auctionator, TSM, AuctionMaster)
-- SADECE OKUR. AH'yi taramaz, arama yapmaz, alım/satım yapmaz.
-- AH fiyatı yoksa satıcı (vendor) fiyatı yedek olarak kullanılır.
--
-- Meslekler için ek olarak:
--   * Yerel fiyat örnekleri: AH penceresi her kapandığında (yeni tarama gelmiş olabilir) katalogdaki
--     eşyaların fiyatı zaman damgasıyla saklanır. "7 günlük ortalama" bunlardan hesaplanır
--     (en az 2 örnek, örnekler arası en az 15 dakika).
--   * Satıcı alış fiyatları: bir satıcı penceresi açıldığında satıcının sınırsız sattığı eşyaların
--     fiyatı not edilir (iplik, flux, şişe gibi). Malzeme maliyetinde AH'den ucuzsa bu kullanılır.
local F = Igigal
local P = {}
F.Price = P
local call, readable = F.call, F.readable

local CALLER = "Igigal"
local KEEP, RETRY = 60, 30 -- saniye: fiyat önbelleği / fiyat yoksa tekrar sorma süresi
local LIVE_MAX = 60 * 60   -- AH'de kendi gözünle gördüğün fiyat 1 saat boyunca öncelikli
local OBS_GAP, OBS_DAYS, OBS_MAX = 15 * 60, 7, 40

local function whole(v)
  v = readable(v)
  if type(v) ~= "number" or v < 1 then return nil end
  return math.floor(v + 0.5)
end

-- Auctionator: son taramadaki en düşük fiyat.
local function auctionator(id, link)
  local api = type(Auctionator) == "table" and type(Auctionator.API) == "table" and Auctionator.API.v1
  if type(api) ~= "table" then return nil end
  local v
  if link and type(api.GetAuctionPriceByItemLink) == "function" then
    local ok, r = pcall(api.GetAuctionPriceByItemLink, CALLER, link)
    if ok then v = whole(r) end
  end
  if not v and id and type(api.GetAuctionPriceByItemID) == "function" then
    local ok, r = pcall(api.GetAuctionPriceByItemID, CALLER, id)
    if ok then v = whole(r) end
  end
  return v
end

-- TSM
local function tsm(id, link)
  local api = type(TSM_API) == "table" and TSM_API
  if not api or type(api.GetCustomPriceValue) ~= "function" then return nil end
  local itemString = id and ("i:" .. id)
  if link and type(api.ToItemString) == "function" then
    local ok, s = pcall(api.ToItemString, link)
    if ok and type(readable(s)) == "string" then itemString = s end
  end
  if not itemString then return nil end
  for _, src in ipairs({ "DBMinBuyout", "DBMarket", "DBRecent" }) do
    local ok, v = pcall(api.GetCustomPriceValue, src, itemString)
    v = ok and whole(v) or nil
    if v then return v end
  end
end

-- Auctioneer: ortalama (market value) DEĞİL, son AH taramasında şu an listelenen
-- en düşük birim "hemen al" (buyout) fiyatı. Son taramada eşya yoksa Auctioneer fiyat
-- vermez; sıradaki AH eklentisine, o da yoksa satıcı fiyatına geçilir.
-- Meslek listesinde binlerce eşyanın fiyatı gerekir; her biri için ayrı sorgu oyunu dondurur.
-- Bu yüzden son taramanın tamamı bir kez okunup "eşya -> en düşük birim fiyat" dizini kurulur
-- (5 dakikada bir veya AH kapanınca yenilenir). Dizin kurulamazsa eşya başına sorguya düşülür.
local aucIndex, aucIndexAt
local function auctioneerIndex(api, K)
  if aucIndex and F.Now() - aucIndexAt < KEEP then return aucIndex end
  local ok, image = pcall(api.QueryImage, {})
  if not ok or type(image) ~= "table" then return nil end
  local BUYOUT, COUNT, SUFFIX, ITEMID = K.BUYOUT or 17, K.COUNT or 11, K.SUFFIX or 24, K.ITEMID or 23
  local idx = {}
  for _, a in ipairs(image) do
    if type(a) == "table" then
      local item, buy, count = tonumber(a[ITEMID]), tonumber(a[BUYOUT]), tonumber(a[COUNT]) or 1
      if item and buy and buy > 0 and count > 0 then
        local unit = buy / count
        local s = tonumber(a[SUFFIX]) or 0
        if not idx[item] or unit < idx[item] then idx[item] = unit end
        if s ~= 0 then
          local key = item .. ":" .. s
          if not idx[key] or unit < idx[key] then idx[key] = unit end
        end
      end
    end
  end
  aucIndex, aucIndexAt = idx, F.Now()
  return idx
end

local function auctioneer(id, link)
  local api = type(AucAdvanced) == "table" and AucAdvanced.API
  if type(api) ~= "table" or type(api.QueryImage) ~= "function" or not id then return nil end
  local K = type(AucAdvanced.Const) == "table" and AucAdvanced.Const or {}
  local BUYOUT, COUNT, SUFFIX = K.BUYOUT or 17, K.COUNT or 11, K.SUFFIX or 24
  -- Rastgele ekli eşyalar ("of the Bear") için linkteki ek numarası da eşleşmeli.
  local suffix = link and tonumber(link:match("item:%-?%d+:%-?%d*:%-?%d*:%-?%d*:%-?%d*:%-?%d*:(%-?%d+)")) or 0
  local idx = auctioneerIndex(api, K)
  if idx and next(idx) ~= nil then
    local v = suffix ~= 0 and idx[id .. ":" .. suffix] or idx[id]
    return v and whole(v) or nil
  end
  local ok, image = pcall(api.QueryImage, { itemId = id })
  if not ok or type(image) ~= "table" then return nil end
  local low
  for _, a in ipairs(image) do
    if type(a) == "table" then
      local buy, count = tonumber(a[BUYOUT]), tonumber(a[COUNT]) or 1
      local s = tonumber(a[SUFFIX]) or 0
      if buy and buy > 0 and count > 0 and (suffix == 0 or s == suffix) then
        local unit = buy / count
        if not low or unit < low then low = unit end
      end
    end
  end
  return low and whole(low) or nil
end

-- AuctionMaster
local function auctionMaster(id, link)
  local api = type(AuctionMaster) == "table" and AuctionMaster.API
  if type(api) ~= "table" then return nil end
  for _, name in ipairs({ "GetLowestPrice", "GetMarketPrice" }) do
    if type(api[name]) == "function" then
      local ok, v = pcall(api[name], link or id)
      v = ok and whole(v) or nil
      if v then return v end
    end
  end
end

-- Sıra: Auctioneer önce (son taramadaki en düşük fiyat), sonra diğerleri.
local SOURCES = {
  { name = "Auctioneer", get = auctioneer, has = function() return type(AucAdvanced) == "table" end },
  { name = "Auctionator", get = auctionator, has = function() return type(Auctionator) == "table" and type(Auctionator.API) == "table" end },
  { name = "TSM", get = tsm, has = function() return type(TSM_API) == "table" end },
  { name = "AuctionMaster", get = auctionMaster, has = function() return type(AuctionMaster) == "table" end },
}

-- Kurulu AH eklentisinin adı (ilk bulunan) veya nil.
function P.SourceName()
  for _, s in ipairs(SOURCES) do
    if s.has() then return s.name end
  end
end

local cache = {}

function P.Forget()
  cache = {}
  aucIndex = nil
end

-- Ruh bağlı (BoP) eşyalar AH'de satılamaz.
local function soulbound(id)
  local info = F.ItemInfo(id)
  local bind = info and readable(info[14])
  return bind == 1
end

-- Canlı AH fiyatı ----------------------------------------------------------------------------
-- AH penceresinde bir eşyaya baktığında (Blizzard AH'si veya Auctionator'ın Buy sekmesi aynı
-- sonuçları kullanır) oyunun o an gösterdiği EN DÜŞÜK birim fiyat okunur ve saklanır.
-- Sadece okuma: arama yapmaz, satın almaz. Böylece eklenti, AH'de gördüğün fiyatla aynı olur;
-- AH eklentisinin veritabanı eski bir taramadan kalmış olsa bile.
local function liveDB()
  local m = P._market and P._market()
  if not m then return nil end
  m.live = m.live or {}
  return m.live
end

local liveDirty = false
local function setLive(id, unit)
  id, unit = tonumber(readable(id)), whole(unit)
  if not id or not unit then return end
  local live = liveDB()
  if not live then return end
  live[id] = { unit, F.Clock() }
  cache[id] = nil
  if not liveDirty then
    liveDirty = true
    F.After(0.5, function()
      liveDirty = false
      cache = {}
      F:Fire("FAL_PRICES_UPDATED")
    end)
  end
end

-- Son 1 saatte AH'de görülen en düşük birim fiyat ve yaşı (saniye) veya nil.
function P.Live(id)
  local live = id and liveDB()
  local e = live and live[id]
  if type(e) ~= "table" then return nil end
  local age = F.Clock() - (e[2] or 0)
  if age > LIVE_MAX then return nil end
  return e[1], age
end

local AH = function() return type(C_AuctionHouse) == "table" and C_AuctionHouse end

-- Emtia (stack'li eşya: bomba, cevher...): sonuçlar ucuzdan pahalıya sıralı; en düşüğü al.
F:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID)
  local api = AH()
  if not api or type(api.GetNumCommoditySearchResults) ~= "function" then return end
  local n = call(api.GetNumCommoditySearchResults, itemID) or 0
  local low
  for i = 1, math.min(n, 10) do
    local r = call(api.GetCommoditySearchResultInfo, itemID, i)
    local u = type(r) == "table" and readable(r.unitPrice)
    if type(u) == "number" and u > 0 and (not low or u < low) then low = u end
  end
  if low then setLive(itemID, low) end
end)

-- Tekil eşya (silah, zırh): her ilanın buyout / adet.
F:On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
  local api = AH()
  if not api or type(api.GetNumItemSearchResults) ~= "function" or type(itemKey) ~= "table" then return end
  local id = readable(itemKey.itemID)
  local n = call(api.GetNumItemSearchResults, itemKey) or 0
  local low
  for i = 1, math.min(n, 50) do
    local r = call(api.GetItemSearchResultInfo, itemKey, i)
    if type(r) == "table" then
      local buy, q = readable(r.buyoutAmount), readable(r.quantity) or 1
      if type(buy) == "number" and buy > 0 then
        local u = buy / math.max(1, q)
        if not low or u < low then low = u end
      end
    end
  end
  if id and low then setLive(id, low) end
end)

-- Göz atma listesi: her satırda o eşyanın AH'deki en düşük fiyatı (minPrice) vardır.
local function browse(results)
  if type(results) ~= "table" then return end
  for _, b in ipairs(results) do
    local key = type(b) == "table" and b.itemKey
    if type(key) == "table" and (readable(key.itemSuffix) or 0) == 0 then
      setLive(key.itemID, b.minPrice)
    end
  end
end
F:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
  local api = AH()
  if api and type(api.GetBrowseResults) == "function" then browse(call(api.GetBrowseResults)) end
end)
F:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(added) browse(added) end)

-- Eski tip AH (sayfa sayfa liste): bu AH ziyaretinde görülen en düşük fiyat.
local classicSeen = {}
F:On("AUCTION_HOUSE_SHOW", function() classicSeen = {} end)
F:On("AUCTION_ITEM_LIST_UPDATE", function()
  if type(GetNumAuctionItems) ~= "function" or type(GetAuctionItemInfo) ~= "function" then return end
  local n = call(GetNumAuctionItems, "list") or 0
  for i = 1, math.min(n, 200) do
    local ok, _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemId = pcall(GetAuctionItemInfo, "list", i)
    count, buyout, itemId = readable(count), readable(buyout), readable(itemId)
    if ok and type(itemId) == "number" and type(buyout) == "number" and buyout > 0 then
      local u = buyout / math.max(1, tonumber(count) or 1)
      if not classicSeen[itemId] or u < classicSeen[itemId] then
        classicSeen[itemId] = u
        setLive(itemId, u)
      end
    end
  end
end)

-- AH birim fiyatı (bakır, komisyon düşülmemiş) veya nil.
-- Öncelik: son 1 saatte AH'de gördüğün en düşük fiyat, sonra AH eklentisinin verisi.
function P.AH(id, link)
  if not id then return nil end
  local key = link or id
  local now = F.Now()
  local hit = cache[key]
  if hit and now - hit.at < (hit.v and KEEP or RETRY) then return hit.v end
  local v
  local suffixed = link and link:match("item:%-?%d+:%-?%d*:%-?%d*:%-?%d*:%-?%d*:%-?%d*:(%-?%d+)")
  if not suffixed or tonumber(suffixed) == 0 then v = P.Live(id) end
  if not v and not soulbound(id) then
    for _, s in ipairs(SOURCES) do
      if s.has() then
        local ok, r = pcall(s.get, id, link)
        if ok and r then v = r break end
      end
    end
  end
  cache[key] = { at = now, v = v }
  return v
end

-- Fiyat ne kadar taze?
--   "live", saniye : son 1 saatte AH'de senin gözünle görüldü (AH'deki fiyatla aynı)
--   "days", gün    : AH eklentisinin verisi; kaç gün önceki taramadan (Auctionator söyleyebiliyorsa)
--   nil            : bilinmiyor
function P.Freshness(id)
  local live, age = P.Live(id)
  if live then return "live", age end
  local api = type(Auctionator) == "table" and type(Auctionator.API) == "table" and Auctionator.API.v1
  if type(api) == "table" and type(api.GetAuctionAgeByItemID) == "function" then
    local ok, days = pcall(api.GetAuctionAgeByItemID, CALLER, id)
    days = ok and readable(days) or nil
    if type(days) == "number" then return "days", days end
  end
end

-- AH açık mı?
function P.AHOpen()
  local f = _G.AuctionHouseFrame or _G.AuctionFrame
  return f and f.IsShown and f:IsShown() and true or false
end

-- Seçili tarifin ürün ve malzemelerini AH'de arat (Auctionator'ın kendi "çoklu arama"sı).
-- Sadece sen tıklayınca çalışır, sadece arama yapar; alım/satım yok. Arama sonuçları gelince
-- fiyatlar "canlı" olarak kaydedilir ve hesap AH'deki fiyatla aynı olur.
function P.SearchInAH(names)
  if not P.AHOpen() then return false, F.L["Önce Açık Artırma (AH) penceresini aç."] end
  local api = type(Auctionator) == "table" and type(Auctionator.API) == "table" and Auctionator.API.v1
  if type(api) ~= "table" or type(api.MultiSearchExact) ~= "function" then
    return false, F.L["Bunun için Auctionator gerekli. Yoksa AH'de bu eşyalara tek tek bak; eklenti fiyatı kendiliğinden alır."]
  end
  if #names == 0 then return false, nil end
  local ok, err = pcall(api.MultiSearchExact, CALLER, names)
  if not ok then F.LogError("AH search", err) return false, F.L["AH araması başlatılamadı."] end
  return true
end

-- Satıcıya satış fiyatı (bakır) veya nil.
function P.Vendor(id)
  local info = F.ItemInfo(id)
  local v = info and readable(info[11])
  if type(v) == "number" and v > 0 then return v end
end

-- Balıkçılık için birim değer: değer, kaynak ("ah" / "vendor") veya nil.
-- AH değeri, ayar açıksa %5 komisyon düşülmüş net değerdir.
function P.Unit(id, link)
  local mode = F.Get("priceMode")
  if mode ~= "vendor" then
    local ah = P.AH(id, link)
    if ah then
      if F.Get("ahCut") then ah = math.floor(ah * 0.95) end
      return ah, "ah"
    end
    if mode == "ah" then return nil end
  end
  local v = P.Vendor(id)
  if v then return v, "vendor" end
end

-- Yerel fiyat örnekleri ----------------------------------------------------------------------
-- Fiyatlar sunucuya ve tarafa (Horde / Alliance) göre değişir: ayrı saklanır.

local function marketKey()
  return tostring(call(GetRealmName) or "?") .. "|" .. tostring(call(UnitFactionGroup, "player") or "?")
end

local function market()
  local db = F.db
  if type(db) ~= "table" then return nil end
  db.market = db.market or {}
  local key = marketKey()
  local m = db.market[key]
  if type(m) ~= "table" then
    m = { obs = {} }
    db.market[key] = m
  end
  m.obs = m.obs or {}
  return m
end

P._market = market

function P.MarketName()
  return (marketKey():gsub("|", " · "))
end

-- Bir eşyanın şu anki AH fiyatını örnek olarak kaydeder. 15 dakikadan yakın örnek varsa onun
-- yerine yazılır (bağımsız örnek sayılmaz).
function P.Observe(id)
  local m = market()
  if not m or not id then return end
  local v = P.AH(id)
  if not v then return end
  local now = F.Clock()
  local list = m.obs[id]
  if type(list) ~= "table" then
    list = {}
    m.obs[id] = list
  end
  local last = list[#list]
  if last and now - last[1] < OBS_GAP then
    last[2] = v
  else
    list[#list + 1] = { now, v }
  end
  local limit = now - OBS_DAYS * 86400
  while #list > 0 and (list[1][1] < limit or #list > OBS_MAX) do table.remove(list, 1) end
end

-- 7 günlük yerel ortalama ve örnek sayısı.
function P.Avg7(id)
  local m = market()
  local list = m and m.obs[id]
  if type(list) ~= "table" then return nil, 0 end
  local limit, sum, n = F.Clock() - OBS_DAYS * 86400, 0, 0
  for _, o in ipairs(list) do
    if o[1] >= limit then sum, n = sum + o[2], n + 1 end
  end
  if n == 0 then return nil, 0 end
  return math.floor(sum / n + 0.5), n
end

function P.ResetSamples()
  local m = market()
  if m then m.obs = {}; m.sampledAt = nil end
  F:Fire("FAL_PRICES_UPDATED")
end

-- Katalogdaki bütün eşyaların fiyatını parça parça örnekler (oyunu dondurmamak için).
local sampling = false
function P.SampleAll(verbose)
  if sampling then return end
  local ids = F.Craft and F.Craft:AllItemIDs() or {}
  if #ids == 0 then
    if verbose then F.Print(F.L["örneklenecek eşya yok: önce bir meslek penceresi aç."]) end
    return
  end
  if not P.SourceName() then
    if verbose then F.Print(F.L["AH eklentisi bulunamadı (Auctioneer, Auctionator, TSM veya AuctionMaster)."]) end
    return
  end
  sampling = true
  P.Forget()
  local i = 1
  local function step()
    local stop = math.min(#ids, i + 39)
    for k = i, stop do pcall(P.Observe, ids[k]) end
    i = stop + 1
    if i <= #ids then
      F.After(0.05, step)
    else
      sampling = false
      local m = market()
      if m then m.sampledAt = F.Clock() end
      if verbose then F.Print(F.L["fiyat örnekleri kaydedildi:"] .. " " .. #ids) end
      F:Fire("FAL_PRICES_UPDATED")
    end
  end
  step()
end

function P.LastSample()
  local m = market()
  return m and m.sampledAt
end

-- Satıcı alış fiyatları ----------------------------------------------------------------------

local function scanMerchant()
  local db = F.db
  if type(db) ~= "table" then return end
  db.vendorBuy = db.vendorBuy or {}
  local n = call(GetMerchantNumItems) or 0
  local found = 0
  for i = 1, n do
    local link = call(GetMerchantItemLink, i)
    local id = F.ItemID(link)
    local price, quantity, numAvailable
    if type(C_MerchantFrame) == "table" and type(C_MerchantFrame.GetItemInfo) == "function" then
      local info = call(C_MerchantFrame.GetItemInfo, i)
      if type(info) == "table" then
        price, quantity, numAvailable = info.price, info.stackCount, info.numAvailable
        if info.hasExtendedCost then price = nil end
      end
    else
      local _, _, p, q, avail = call(GetMerchantItemInfo, i)
      price, quantity, numAvailable = p, q, avail
    end
    -- Başka eşya / para birimi isteyenler (jeton vb.) sayılmaz.
    local costs = call(GetMerchantItemCostInfo, i)
    if type(costs) == "number" and costs > 0 then price = nil end
    if id and type(price) == "number" and price > 0 and numAvailable == -1 then
      db.vendorBuy[id] = math.max(1, math.floor(price / math.max(1, tonumber(quantity) or 1) + 0.5))
      found = found + 1
    end
  end
  if found > 0 then F:Fire("FAL_PRICES_UPDATED") end
end

-- Satıcıdan alış fiyatı (bakır, tanesi) veya nil.
function P.VendorBuy(id)
  local db = F.db
  local v = type(db) == "table" and type(db.vendorBuy) == "table" and db.vendorBuy[id]
  return type(v) == "number" and v or nil
end

-- Meslek fiyatı ------------------------------------------------------------------------------
-- role: "reagent" (malzeme, alış maliyeti) veya "product" (ürün, satış).
-- Dönüş: birim fiyat, kaynak, örnek sayısı, güvenilir mi
--   kaynak: "ah" (son tarama), "avg" (7 günlük ort.), "vendorbuy" (satıcıdan alış),
--           "vendorsell" (satıcıya satış), nil (fiyat yok)
function P.CraftUnit(id, role)
  local ah, src, reliable
  local avg, count = P.Avg7(id)
  if F.Get("craftPriceMode") == "avg7" then
    if avg and count >= 2 then
      ah, src, reliable = avg, "avg", true
    else
      ah = P.AH(id)
      if ah then src, reliable = "ah", false end -- örnek yetersiz: son fiyat, güvenilmez
    end
  else
    ah = P.AH(id)
    if ah then src, reliable = "ah", true end
  end
  if role == "reagent" then
    local vb = F.Get("craftUseVendor") and P.VendorBuy(id)
    if vb and (not ah or vb <= ah) then return vb, "vendorbuy", count, true end
    return ah, src, count, reliable
  end
  if ah then return ah, src, count, reliable end
  local vs = P.Vendor(id)
  if vs then return vs, "vendorsell", count, true end
  return nil, nil, count, false
end

-- AH penceresi kapanınca yeni tarama gelmiş olabilir: hafızayı sil, örnek al.
F:On("AUCTION_HOUSE_CLOSED", function()
  P.Forget()
  F.After(1.5, function() P.SampleAll(false) end)
end)
F:On("MERCHANT_SHOW", function() F.After(0.3, scanMerchant) end)
F:On("MERCHANT_UPDATE", function() F.After(0.3, scanMerchant) end)
F:On("FAL_SETTING", function(key)
  if key == "priceMode" or key == "ahCut" or key == "craftPriceMode" or key == "craftUseVendor" then P.Forget() end
end)
