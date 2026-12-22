-- Igigal - Çekirdek
-- Igigal (Sümerce "bilge, büyük göz"): balıkçılık, zar, meslek kârı ve hedef bulucu.
--
-- GÜVENLİK İLKESİ (ban riski olmaması için):
--   * Bu eklenti oyunun herkese açık olaylarını (event) dinler ve ekrana yazar.
--   * Hiçbir zaman otomatik olta atmaz, şamandıraya tıklamaz, loot toplamaz, zar atmaz,
--     üretim yapmaz, AH'de alım/satım yapmaz (RollOnLoot / LootSlot / CastSpell /
--     PlaceAuctionBid / DoTradeSkill ÇAĞRILMAZ).
--   * Hedef alma sadece SEN butona tıklayınca / tuşa basınca olur (Blizzard'ın izin verdiği
--     güvenli makro butonu, RareScanner'ın kullandığı yöntemin aynısı).
--   * Sohbete kendiliğinden mesaj göndermez; sadece SEN bir butona tıklarsan yazar.
--   * Korumalı (protected) Blizzard pencerelerine dokunmaz, onları taşımaz.
--   * Dış programla konuşmaz, gizli kanal (addon message) kullanmaz.
Igigal = Igigal or {}
local F = Igigal

F.VERSION = "3.5.0"
F.PREFIX = "|cffffcc33Igigal|r"
F.PREFIX_ASCII = "|cffffcc33Igigal|r"

-- Yardımcılar ------------------------------------------------------------------------------

-- Bazı istemciler bazı değerleri eklentilerden gizleyebilir. Gizliyse nil say.
function F.readable(v)
  if issecretvalue and issecretvalue(v) then return nil end
  if canaccessvalue and not canaccessvalue(v) then return nil end
  return v
end
local readable = F.readable

-- Oyun fonksiyonunu güvenle çağırır (yoksa veya hata verirse nil).
function F.call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g = pcall(fn, ...)
  if not ok then return nil end
  return readable(a), readable(b), readable(c), readable(d), readable(e), readable(f), readable(g)
end
local call = F.call

function F.Now()
  local t = call(GetTime)
  return type(t) == "number" and t or 0
end

function F.Clock()
  local t = call(time)
  return type(t) == "number" and t or 0
end

function F.InCombat()
  return call(InCombatLockdown) == true
end

-- Küçük harf (UTF-8): ASCII, Latin-1, Türkçe ve Kiril büyük harfleri küçültür.
local LOWER = { ["İ"] = "i", ["Ğ"] = "ğ", ["Ş"] = "ş", ["Ё"] = "ё" }
do
  -- Latin-1: À..Þ (C3 80..C3 9E) -> à..þ (C3 A0..C3 BE), × hariç
  for b = 0x80, 0x9E do
    if b ~= 0x97 then LOWER[string.char(0xC3, b)] = string.char(0xC3, b + 0x20) end
  end
  -- Kiril: А..П (D0 90..D0 9F) -> а..п (D0 B0..D0 BF); Р..Я (D0 A0..D0 AF) -> р..я (D1 80..D1 8F)
  for b = 0x90, 0x9F do LOWER[string.char(0xD0, b)] = string.char(0xD0, b + 0x20) end
  for b = 0xA0, 0xAF do LOWER[string.char(0xD0, b)] = string.char(0xD1, b - 0x20) end
end
function F.Lower(s)
  if type(s) ~= "string" then return "" end
  s = s:gsub("%u", string.lower)
  return (s:gsub("[\192-\244][\128-\191]+", function(ch) return LOWER[ch] or ch end))
end

-- Sohbet penceresi oyunun kendi yazı tipini kullanır; İngilizce istemcide Türkçe harfler
-- (ı ş ğ) kutucuk görünür. Türkçe seçiliyken sohbete yazılan metin harfsiz yazılır.
local ASCII = {
  ["ı"] = "i", ["İ"] = "I", ["ş"] = "s", ["Ş"] = "S", ["ğ"] = "g", ["Ğ"] = "G",
  ["ü"] = "u", ["Ü"] = "U", ["ö"] = "o", ["Ö"] = "O", ["ç"] = "c", ["Ç"] = "C",
  ["·"] = "-", ["…"] = "...", ["×"] = "x", ["»"] = ">", ["—"] = "-",
}
function F.Ascii(text)
  if type(text) ~= "string" then return text end
  for from, to in pairs(ASCII) do
    if text:find(from, 1, true) then text = text:gsub(from, to) end
  end
  return text
end

-- Sohbete giden metin: Türkçe seçiliyse harfsiz, diğer dillerde olduğu gibi.
function F.ChatSafe(text)
  if F.LANG == "tr" then return F.Ascii(text) end
  return text
end

function F.Print(msg)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage(F.PREFIX_ASCII .. "|cff888888:|r " .. F.ChatSafe(tostring(msg)))
  end
end

-- Son hatalar (/fal hata ile görülür)
F.errors = {}
function F.LogError(where, err)
  table.insert(F.errors, ("%s  %s: %s"):format(date and date("%H:%M:%S") or "", tostring(where), tostring(err)))
  while #F.errors > 30 do table.remove(F.errors, 1) end
  if F.debug then F.Print("|cffff4444" .. tostring(where) .. "|r " .. tostring(err)) end
end

function F.After(sec, fn)
  if C_Timer and C_Timer.After then
    C_Timer.After(sec, function()
      local ok, err = pcall(fn)
      if not ok then F.LogError("timer", err) end
    end)
  else
    pcall(fn)
  end
end

function F.ItemID(link)
  if type(link) == "number" then return link end
  if type(link) ~= "string" then return nil end
  return tonumber(link:match("item:(%-?%d+)"))
end

-- GetItemInfo sonucu tablo olarak (yeni istemcide C_Item.GetItemInfo).
local function pack(ok, ...)
  if not ok then return nil end
  return { n = select("#", ...), ... }
end
function F.ItemInfo(item)
  if item == nil then return nil end
  local fn = (type(C_Item) == "table" and type(C_Item.GetItemInfo) == "function" and C_Item.GetItemInfo)
    or (type(GetItemInfo) == "function" and GetItemInfo) or nil
  if not fn then return nil end
  local info = pack(pcall(fn, item))
  if not info or info[1] == nil then return nil end
  return info
end

function F.ItemIcon(item)
  if item == nil then return nil end
  local fn = (type(C_Item) == "table" and type(C_Item.GetItemIconByID) == "function" and C_Item.GetItemIconByID)
    or (type(GetItemIcon) == "function" and GetItemIcon) or nil
  local id = F.ItemID(item)
  if fn and id then
    local icon = call(fn, id)
    if icon then return icon end
  end
  local info = F.ItemInfo(item)
  return info and info[10] or nil
end

-- Eşya adı, linki, kalitesi ve simgesi (yüklenmemişse eldekiyle).
function F.ItemBasics(id)
  local info = F.ItemInfo(id)
  if not info then return nil, nil, nil, F.ItemIcon(id) end
  return readable(info[1]), readable(info[2]), readable(info[3]), readable(info[10]) or F.ItemIcon(id)
end

-- Çantadaki (ve bankadaki) adet.
function F.ItemCount(id)
  local fn = (type(C_Item) == "table" and type(C_Item.GetItemCount) == "function" and C_Item.GetItemCount)
    or (type(GetItemCount) == "function" and GetItemCount) or nil
  local n = fn and call(fn, id, true)
  return type(n) == "number" and n or 0
end

function F.QualityColor(q)
  q = tonumber(q) or 1
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if c and c.hex then return c.hex end
  local fallback = { [0] = "|cff9d9d9d", "|cffffffff", "|cff1eff00", "|cff0070dd", "|cffa335ee", "|cffff8000", "|cffe6cc80" }
  return fallback[q] or "|cffffffff"
end

function F.ClassColor(class)
  local colors = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)
  local c = type(class) == "string" and colors and colors[class]
  if c then
    if c.colorStr then return "|c" .. c.colorStr end
    return ("|cff%02x%02x%02x"):format((c.r or 1) * 255, (c.g or 1) * 255, (c.b or 1) * 255)
  end
  return "|cffdddddd"
end

-- İsimden renk kodu ve realm temizliği.
function F.PlainName(name)
  if type(name) ~= "string" then return nil end
  name = name:gsub("|Hplayer:[^|]*|h%[?([^%]|]*)%]?|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  name = name:match("^%s*(.-)%s*$")
  name = name:match("^[^-]+") or name
  if name == "" then return nil end
  return name
end

local myName
function F.MyName()
  local n = call(UnitName, "player")
  n = F.PlainName(n)
  if n then myName = n end
  return myName
end

-- Karakter anahtarı: "İsim-Sunucu"
function F.CharKey()
  local realm = call(GetRealmName) or "?"
  return (F.MyName() or "?") .. "-" .. realm
end

-- Süre: 1:05:09 veya 12:34
function F.Duration(sec)
  sec = math.max(0, math.floor(tonumber(sec) or 0))
  local h, m, s = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
  if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
  return ("%d:%02d"):format(m, s)
end

function F.DateText(t)
  if type(t) ~= "number" or t <= 0 or type(date) ~= "function" then return "?" end
  local ok, s = pcall(date, "%d.%m %H:%M", t)
  return ok and s or "?"
end

-- Para biçimi ------------------------------------------------------------------------------
local GOLD, SILVER, COPPER = "|cffffd700", "|cffc7c7cf", "|cffeda55f"

-- 12g 34s 56c (renkli). short: 10 altından sonra bakır, 100 altından sonra gümüş gösterme.
function F.Money(copper, short)
  copper = math.floor((tonumber(copper) or 0) + 0.5)
  local neg = copper < 0
  copper = math.abs(copper)
  local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = GOLD .. g .. "g|r" end
  if s > 0 and not (short and g >= 100) then parts[#parts + 1] = SILVER .. s .. "s|r" end
  if (c > 0 or #parts == 0) and not (short and g > 0) then parts[#parts + 1] = COPPER .. c .. "c|r" end
  return (neg and "|cffff5544-|r" or "") .. table.concat(parts, " ")
end

-- Renksiz para ("12g 34s"), sohbete göndermek için.
function F.MoneyPlain(copper)
  copper = math.floor(tonumber(copper) or 0)
  local neg = copper < 0
  copper = math.abs(copper)
  local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
  local out
  if g > 0 then out = ("%dg %ds"):format(g, s) else out = ("%ds %dc"):format(s, c) end
  return (neg and "-" or "") .. out
end

-- Ayarlar ----------------------------------------------------------------------------------

F.DEFAULTS = {
  language = "en",           -- en | tr | de | fr | ru | zh | auto  (varsayılan: İngilizce)
  scale = 1.0,
  alpha = 0.95,
  locked = false,
  minimap = { angle = 200 },
  minimapHide = false,
  ahCut = true,              -- AH %5 komisyonunu düş (net değer) - balık ve meslek
  -- Balıkçılık
  priceMode = "best",        -- best: AH yoksa satıcı | ah: sadece AH | vendor: sadece satıcı
  autoStart = true,
  idleMinutes = 5,
  resetOnZone = false,
  trackAllContainers = false,
  sortMode = "recent",       -- recent | value | qty | name
  filterSrc = "all",         -- all | F | T
  showLastCaught = true,
  fishSound = false,
  autoOpenFishing = false,
  -- Zarlar
  rollTracker = true,
  rollLinger = 15,
  rollMinQuality = 2,
  hideRollSpam = false,
  shareChannel = "auto",     -- auto | self
  rollTrackerScale = 1.0,
  -- Meslekler
  craftPriceMode = "latest", -- latest: son tarama | avg7: 7 günlük yerel ortalama
  craftUseVendor = true,     -- satıcıdan alınabilen malzemede satıcı fiyatını kullan
  craftProf = "all",
  craftKnown = "all",        -- all | known | unknown
  craftProfit = "all",       -- all | profit | loss
  craftPriced = false,       -- sadece fiyatı tam olanlar
  craftSort = "profit",      -- profit | pct | cost | sale | prof | skill | name
  -- Hedef bulucu
  finderHookTar = true,      -- /tar yazınca işaretle, ok göster, uyar
  finderMark = true,         -- hedefe işaret koy
  finderMarkIndex = 2,       -- 2 = daire (circle)
  finderSound = true,
  finderSpeak = false,        -- sesli okuma (metinden sese)
  finderArrow = true,
  finderWaypoint = true,     -- konumu bilinen hedefe oyunun yol noktasını koy
  finderAlertCooldown = 60,  -- aynı isim için tekrar uyarı (sn)
  finderScale = 1.0,
  finderPlates = false,       -- ararken dost oyuncu / NPC isim plakalarını aç (bitince eski hâline)
  -- Envanter modülü
  invProfPanel = true,       -- meslek penceresinin yanında "Malzemeler nerede?" paneli
  invTooltip = true,         -- eşya ipucunda kimde kaç tane
  invAlts = true,            -- alt karakterleri de say
  invMail = true,            -- posta kutusunu da say
  invForget = "",            -- ayarlar: kaydı silinecek karakter
  -- Parıltı modülü
  spEnabled = true,          -- hepsi
  spHerb = true, spOre = true, spChest = true, spLocker = true, spQuest = false,
  spCorpse = true, spSkin = false, spFish = true, spOther = false,
  spQuestItems = true,       -- görev eşyaları: oyunun kendi loot parıltısı
  spOwnProf = true,          -- bitki / maden / yüzme sadece o meslek varsa
  spStyle = "sparkle", spSize = 1.0, spBright = 1.0,
  spMarker = "icon",         -- tepedeki işaret: icon | arrow | off
  spLabel = false, spSound = false, spHidePlate = true, spHideCombat = true,
  spSafeCast = "units",      -- units | combat | off
}

F.CHAR_DEFAULTS = {
  history = {},
  rollArchive = {},
  plan = {},       -- üretim planı: [recipeKey] = adet
}

local function copyDefaults(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then dst[k] = {} end
      copyDefaults(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
end

function F.Get(key)
  local db = IgigalDB
  local v
  if type(db) == "table" then v = db[key] end
  if v == nil then v = F.DEFAULTS[key] end
  return v
end

function F.Set(key, value)
  if type(IgigalDB) ~= "table" then IgigalDB = {} end
  IgigalDB[key] = value
  F:Fire("FAL_SETTING", key, value)
end

-- Olay sistemi -----------------------------------------------------------------------------
-- Oyun olayları ve eklentinin kendi iç mesajları (FAL_ ile başlayanlar)

local handlers = {}
local frame = CreateFrame("Frame")
F.eventFrame = frame

function F:On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    if not event:match("^FAL_") then
      -- Bu istemcide olmayan bir olay hata vermesin (pcall).
      pcall(frame.RegisterEvent, frame, event)
    end
  end
  table.insert(handlers[event], fn)
end

function F:Fire(event, ...)
  local list = handlers[event]
  if not list then return end
  for _, fn in ipairs(list) do
    local ok, err = pcall(fn, ...)
    if not ok then F.LogError(event, err) end
  end
end

frame:SetScript("OnEvent", function(_, event, ...) F:Fire(event, ...) end)

-- Kurulum ------------------------------------------------------------------------------------

F:On("ADDON_LOADED", function(name)
  if name ~= "Igigal" then return end
  -- Eski adla (Balık & Ganimet / FishAndLoot) kaydedilmiş ayar ve geçmiş varsa bir kez taşınır.
  if type(IgigalDB) ~= "table" and type(FishAndLootDB) == "table" then IgigalDB = FishAndLootDB end
  if type(IgigalCharDB) ~= "table" and type(FishAndLootCharDB) == "table" then IgigalCharDB = FishAndLootCharDB end
  FishAndLootDB, FishAndLootCharDB = nil, nil
  if type(IgigalDB) ~= "table" then IgigalDB = {} end
  if type(IgigalCharDB) ~= "table" then IgigalCharDB = {} end
  copyDefaults(IgigalDB, { minimap = F.DEFAULTS.minimap, finderWatch = {} })
  copyDefaults(IgigalCharDB, F.CHAR_DEFAULTS)
  F.db, F.char = IgigalDB, IgigalCharDB
  if F.SetLanguage then F.SetLanguage(F.Get("language")) end
  F:Fire("FAL_READY")
  -- Tuş ataması adları (oyunun Tuş Atamaları penceresinde görünür)
  local L = F.L
  BINDING_HEADER_IGIGAL = "Igigal"
  BINDING_NAME_IGIGAL_TOGGLE = L["Ana pencere"]
  BINDING_NAME_IGIGAL_TRACKER = L["Zar takip penceresi"]
  _G["BINDING_NAME_CLICK IgigalTargetButton:LeftButton"] = L["Hedef bulucu: hedef al"]
end)

-- Modüller ----------------------------------------------------------------------------------
-- Her özellik ayrı bir eklenti klasörüdür (EllesmereUI gibi). Oyunun AddOn listesinden veya
-- Ayarlar sekmesinden açılıp kapatılır; kapalı modül hiç yüklenmez (bellek / işlemci harcamaz).
-- Modüller çekirdekten SONRA yüklenir: çekirdek hazırsa F:OnReady hemen çalıştırır.
function F:OnReady(fn)
  if F.db then
    local ok, err = pcall(fn)
    if not ok then F.LogError("OnReady", err) end
  else
    F:On("FAL_READY", fn)
  end
end

F.MODULES = {
  { addon = "Igigal_Fishing", key = "Fishing", title = "Balıkçılık" },
  { addon = "Igigal_Rolls", key = "Rolls", title = "Need / Greed zarları" },
  { addon = "Igigal_Crafting", key = "Craft", title = "Meslekler" },
  { addon = "Igigal_Finder", key = "Finder", title = "Hedef bulucu" },
  { addon = "Igigal_Inventory", key = "Inventory", title = "Envanter (çanta / banka / alt karakter)" },
  { addon = "Igigal_KeySpell", key = "KeySpell", title = "Tuş atama (klavye)" },
  { addon = "Igigal_Sparkles", key = "Sparkles", title = "Parıltı (bitki / maden / sandık / görev)" },
  { addon = "Igigal_MarkPing", key = "MarkPing", title = "İşaret ve ping tekerleği" },
}

local function addonApi(name)
  if type(C_AddOns) == "table" and type(C_AddOns[name]) == "function" then return C_AddOns[name] end
  return _G[name]
end

-- Modül şu an yüklü mü?
function F.ModuleLoaded(addon)
  local fn = addonApi("IsAddOnLoaded")
  return fn and call(fn, addon) and true or false
end

-- Modül bu karakter için açık mı (bir sonraki yüklemede yüklenecek mi)?
function F.ModuleEnabled(addon)
  local fn = addonApi("GetAddOnEnableState")
  if not fn then return F.ModuleLoaded(addon) end
  -- Yeni imza (isim, karakter) ve eski imza (karakter, isim) ikisi de denenir.
  local me = F.MyName()
  local v = call(fn, addon, me)
  if v == nil then v = call(fn, me, addon) end
  return (tonumber(v) or 0) > 0
end

function F.SetModuleEnabled(addon, on)
  local fn = addonApi(on and "EnableAddOn" or "DisableAddOn")
  if fn then pcall(fn, addon, F.MyName()) end
end

-- Komut bir modül istiyorsa ve modül kapalıysa söyler.
local function need(key, title)
  if F[key] then return true end
  F.Print(F.L["bu modül kapalı:"] .. " " .. F.L[title] .. "  " .. F.L["(Ayarlar > Modüller)"])
  return false
end
F.NeedModule = need

F:On("PLAYER_LOGIN", function()
  F.MyName()
  F:Fire("FAL_LOGIN")
end)

-- Komutlar ---------------------------------------------------------------------------------

local function help()
  local L = F.L
  F.Print(L["komutlar:"])
  local lines = {
    { "/fal", L["ana pencere (aç/kapat)"] },
    { "/fal balik", L["balıkçılık sekmesi"] },
    { "/fal zar", L["zar geçmişi sekmesi"] },
    { "/fal meslek", L["meslek kâr analizi"] },
    { "/fal hedef", L["hedef bulucu sekmesi"] },
    { "/bul " .. L["isim"], L["ilk harfleri yazılan canlı hedefi ara, bulunca uyar"] },
    { "/tar " .. L["isim"], L["oyunun kendi komutu; eklenti hedefi işaretler, yön oku ve ses ekler"] },
    { "/fal ayar", L["ayarlar"] },
    { "/fal takip", L["zar takip penceresini göster"] },
    { "/fal test", L["örnek bir Need/Greed zarı oynat (gerçek loot'a dokunmaz)"] },
    { "/fal bitir", L["balık oturumunu bitir ve geçmişe kaydet"] },
    { "/fal sifirla", L["balık oturumunu sıfırla (kaydetmeden)"] },
    { "/fal rapor", L["oturum özetini kendi sohbetine yaz"] },
    { "/fal hata", L["son hataları göster"] },
  }
  for _, l in ipairs(lines) do F.Print("  |cffffcc33" .. l[1] .. "|r  " .. l[2]) end
end

SLASH_IGIGAL1 = "/fal"
SLASH_IGIGAL2 = "/balik"
SLASH_IGIGAL3 = "/ganimet"
SLASH_IGIGAL4 = "/fpt"
SLASH_IGIGAL5 = "/igigal"
SLASH_IGIGAL6 = "/igi"
SlashCmdList.IGIGAL = function(msg)
  local L = F.L
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, rest = msg:match("^(%S+)%s*(.-)$")
  -- Komut kelimesi Türkçe harfsiz karşılaştırılır; isim (rest) olduğu gibi kalır.
  cmd = F.Lower(cmd or ""):gsub("ı", "i"):gsub("ş", "s"):gsub("ğ", "g"):gsub("ü", "u"):gsub("ö", "o"):gsub("ç", "c")
  rest = rest or ""
  local restLow = F.Lower(rest)
  if msg == "" then
    F.UI:Toggle()
  elseif cmd == "balik" or cmd == "fish" then
    F.UI:Show("fish")
  elseif cmd == "zar" or cmd == "roll" or cmd == "need" then
    F.UI:Show("rolls")
  elseif cmd == "meslek" or cmd == "craft" or cmd == "cpa" then
    if not need("Craft", "Meslekler") then return end
    if restLow == "tara" or restLow == "scan" then F.Craft:ScanNow(true)
    elseif restLow == "yenile" or restLow == "refresh" then F.Price.Forget(); F.UI:Show("craft")
    elseif restLow == "ornekle" or restLow == "örnekle" or restLow == "sample" then F.Price.SampleAll(true)
    else F.UI:Show("craft") end
  elseif cmd == "hedef" or cmd == "target" or cmd == "bul" or cmd == "find" then
    if not need("Finder", "Hedef bulucu") then return end
    if rest ~= "" then F.Finder:Search(rest, "manual") else F.UI:Show("finder") end
  elseif cmd == "ayar" or cmd == "ayarlar" or cmd == "config" or cmd == "settings" then
    F.UI:Show("settings")
  elseif cmd == "takip" or cmd == "tracker" then
    if need("Rolls", "Need / Greed zarları") then F.RollTracker:ForceShow() end
  elseif cmd == "test" then
    if need("Rolls", "Need / Greed zarları") then F.Rolls:Demo() end
  elseif cmd == "bitir" or cmd == "end" then
    if need("Fishing", "Balıkçılık") then F.Fishing:EndSession(true) end
  elseif cmd == "sifirla" or cmd == "reset" then
    if need("Fishing", "Balıkçılık") then
      F.Fishing:ResetSession()
      F.Print(L["balık oturumu sıfırlandı."])
    end
  elseif cmd == "rapor" or cmd == "report" then
    if need("Fishing", "Balıkçılık") then F.Fishing:Report("SELF") end
  elseif cmd == "hata" or cmd == "errors" then
    if #F.errors == 0 then F.Print(L["hata yok."]) end
    for _, e in ipairs(F.errors) do F.Print(e) end
  elseif cmd == "debug" then
    F.debug = not F.debug
    F.Print(L["hata ayıklama:"] .. " " .. (F.debug and L["açık"] or L["kapalı"]))
  else
    help()
  end
end

-- Meslek kısayolu (eski Craft Profit Analyzer komutu)
SLASH_IGIGALCPA1 = "/cpa"
SlashCmdList.IGIGALCPA = function(msg)
  SlashCmdList.IGIGAL("meslek " .. (msg or ""))
end
