-- Dil sistemi. Eklenti Türkçe yazılmıştır: anahtarlar Türkçe metnin kendisidir.
-- Diğer diller (Locale_enUS / deDE / frFR / ruRU / zhCN) Türkçe metnin karşılığını verir;
-- karşılığı olmayan metin Türkçe görünür.
--
-- Dil Ayarlar sekmesinden seçilir (varsayılan Türkçe). "Otomatik" seçilirse oyunun dili
-- kullanılır (Almanca, Fransızca, Rusça, Çince istemcide o dil, diğerlerinde İngilizce).
local F = Igigal

F.LANGS = F.LANGS or {}   -- [kod] = { ["Türkçe"] = "çeviri" }
F.LANG = "tr"
local words = {}

F.L = setmetatable({}, {
  __index = function(_, key)
    local w = words[key]
    if type(w) == "string" and w ~= "" then return w end
    return key
  end,
})

F.LANGUAGE_LIST = {
  { "tr", "Türkçe" }, { "en", "English" }, { "de", "Deutsch" }, { "fr", "Français" },
  { "ru", "Русский" }, { "zh", "中文" }, { "auto", "Auto" },
}

local CLIENT = { deDE = "de", frFR = "fr", ruRU = "ru", zhCN = "zh", zhTW = "zh" }

function F.AddLocale(code, list)
  F.LANGS[code] = list
  if code == F.LANG then words = list end
end

function F.SetLanguage(code)
  if code == "auto" or code == nil then
    local ok, loc = pcall(GetLocale)
    code = (ok and CLIENT[loc]) or "en"
  end
  if code ~= "tr" and not F.LANGS[code] then code = "tr" end
  F.LANG = code
  words = F.LANGS[code] or {}
end

-- Oyunun istemci dili Çince mi (Çince yazı tipi oyunda var mı)?
function F.ClientIsCJK()
  local ok, loc = pcall(GetLocale)
  return ok and (loc == "zhCN" or loc == "zhTW" or loc == "koKR")
end
