-- Klavye düzenleri. Her düzen, fiziksel tuş konumlarında hangi harfin yazdığını verir:
--   r1: rakam satırı (13 tuş: sol üst köşe, 1..0, iki tuş)
--   r2: Q satırı (12 tuş), r3: A satırı (12 tuş, sonuncusu Enter'ın yanındaki tuş),
--   r4: Z satırı (11 tuş, ilki sol Shift'in yanındaki "<" tuşu; ABD düzeninde yok = false)
-- WoW'un tuş adı harfin büyüğüdür; rakam satırının 1..0 tuşları her düzende "1".."0" adını alır
-- (Windows bu tuşlara her düzende rakam kodunu verir). Emin olunamayan tuşlar oyunda
-- "Kalibre Et" ile düzeltilir: ekrandaki tuşa tıklayıp gerçek klavyede o tuşa basılır.
local F = Igigal
local K = F.KeySpell

local function split(s)
  local out = {}
  for ch in s:gmatch("%S+") do
    if ch == "_" then out[#out + 1] = false else out[#out + 1] = ch end
  end
  return out
end

local QWE = "q w e r t y u i o p"
local ASD = "a s d f g h j k l"
local ZXC = "z x c v b n m"

K.LAYOUTS = {
  { id = "trq", name = "Türkçe Q",
    r1 = split('" 1 2 3 4 5 6 7 8 9 0 * -'), r2 = split("q w e r t y u ı o p ğ ü"),
    r3 = split("a s d f g h j k l ş i ,"), r4 = split("< z x c v b n m ö ç .") },
  { id = "trf", name = "Türkçe F",
    r1 = split("+ 1 2 3 4 5 6 7 8 9 0 / -"), r2 = split("f g ğ ı o d r n h p q w"),
    r3 = split("u i e a ü t k m l y ş x"), r4 = split("< j ö v c ç z s b . ,") },
  { id = "us", name = "English (US) QWERTY",
    r1 = split("` 1 2 3 4 5 6 7 8 9 0 - ="), r2 = split(QWE .. " [ ]"),
    r3 = split(ASD .. " ; ' \\"), r4 = split("_ " .. ZXC .. " , . /") },
  { id = "uk", name = "English (UK) QWERTY",
    r1 = split("` 1 2 3 4 5 6 7 8 9 0 - ="), r2 = split(QWE .. " [ ]"),
    r3 = split(ASD .. " ; ' #"), r4 = split("\\ " .. ZXC .. " , . /") },
  { id = "de", name = "Deutsch QWERTZ",
    r1 = split("^ 1 2 3 4 5 6 7 8 9 0 ß ´"), r2 = split("q w e r t z u i o p ü +"),
    r3 = split(ASD .. " ö ä #"), r4 = split("< y x c v b n m , . -") },
  { id = "ch", name = "Schweiz QWERTZ",
    r1 = split("§ 1 2 3 4 5 6 7 8 9 0 ' ^"), r2 = split("q w e r t z u i o p ü ¨"),
    r3 = split(ASD .. " ö ä $"), r4 = split("< y x c v b n m , . -") },
  { id = "fr", name = "Français AZERTY",
    r1 = split('² & é " \' ( - è _ ç à ) ='), r2 = split("a z e r t y u i o p ^ $"),
    r3 = split("q s d f g h j k l m ù *"), r4 = split("< w x c v b n , ; : !") },
  { id = "be", name = "Belgique AZERTY",
    r1 = split('² & é " \' ( § è ! ç à ) -'), r2 = split("a z e r t y u i o p ^ $"),
    r3 = split("q s d f g h j k l m ù µ"), r4 = split("< w x c v b n , ; : =") },
  { id = "es", name = "Español QWERTY",
    r1 = split("º 1 2 3 4 5 6 7 8 9 0 ' ¡"), r2 = split(QWE .. " ` +"),
    r3 = split(ASD .. " ñ ´ ç"), r4 = split("< " .. ZXC .. " , . -") },
  { id = "it", name = "Italiano QWERTY",
    r1 = split("\\ 1 2 3 4 5 6 7 8 9 0 ' ì"), r2 = split(QWE .. " è +"),
    r3 = split(ASD .. " ò à ù"), r4 = split("< " .. ZXC .. " , . -") },
  { id = "pt", name = "Português QWERTY",
    r1 = split("\\ 1 2 3 4 5 6 7 8 9 0 ' «"), r2 = split(QWE .. " + ´"),
    r3 = split(ASD .. " ç º ~"), r4 = split("< " .. ZXC .. " , . -") },
  { id = "se", name = "Svenska / Suomi QWERTY",
    r1 = split("§ 1 2 3 4 5 6 7 8 9 0 + ´"), r2 = split(QWE .. " å ¨"),
    r3 = split(ASD .. " ö ä '"), r4 = split("< " .. ZXC .. " , . -") },
  { id = "dk", name = "Dansk QWERTY",
    r1 = split("½ 1 2 3 4 5 6 7 8 9 0 + ´"), r2 = split(QWE .. " å ¨"),
    r3 = split(ASD .. " æ ø '"), r4 = split("< " .. ZXC .. " , . -") },
  { id = "no", name = "Norsk QWERTY",
    r1 = split("| 1 2 3 4 5 6 7 8 9 0 + \\"), r2 = split(QWE .. " å ¨"),
    r3 = split(ASD .. " ø æ '"), r4 = split("< " .. ZXC .. " , . -") },
  { id = "cz", name = "Čeština QWERTZ",
    r1 = split("; + ě š č ř ž ý á í é = ´"), r2 = split("q w e r t z u i o p ú )"),
    r3 = split(ASD .. " ů § ¨"), r4 = split("\\ y x c v b n m , . -") },
  { id = "dvorak", name = "Dvorak (US)",
    r1 = split("` 1 2 3 4 5 6 7 8 9 0 [ ]"), r2 = split("' , . p y f g c r l / ="),
    r3 = split("a o e u i d h t n s - \\"), r4 = split("_ ; q j k x b m w v z") },
  { id = "colemak", name = "Colemak (US)",
    r1 = split("` 1 2 3 4 5 6 7 8 9 0 - ="), r2 = split("q w f p g j l u y ; [ ]"),
    r3 = split("a r s t d h n e i o ' \\"), r4 = split("_ z x c v b k m , . /") },
}
K.LAYOUT_BY_ID = {}
for _, l in ipairs(K.LAYOUTS) do K.LAYOUT_BY_ID[l.id] = l end

-- Küçük harften WoW tuş adına (büyük harf). "ı" tuşu (I konumunda) WoW'da "I"dir.
local UPPER = {
  ["ı"] = "I", ["ğ"] = "Ğ", ["ü"] = "Ü", ["ş"] = "Ş", ["ö"] = "Ö", ["ç"] = "Ç",
  ["ä"] = "Ä", ["å"] = "Å", ["æ"] = "Æ", ["ø"] = "Ø", ["ñ"] = "Ñ", ["é"] = "É", ["è"] = "È", ["à"] = "À",
  ["ù"] = "Ù", ["ì"] = "Ì", ["ò"] = "Ò", ["á"] = "Á", ["í"] = "Í", ["ú"] = "Ú", ["ý"] = "Ý", ["ů"] = "Ů",
  ["ě"] = "Ě", ["š"] = "Š", ["č"] = "Č", ["ř"] = "Ř", ["ž"] = "Ž",
}

-- row: 1..4, col: 1.., layout: düzen tablosu. Dönüş: görünen yazı, WoW tuş adı (veya nil: tuş yok).
function K.KeyAt(layout, row, col)
  local list = layout["r" .. row]
  local ch = list and list[col]
  if not ch then return nil end
  local turkish = layout.id == "trq" or layout.id == "trf"
  -- Türkçe düzende "i" tuşunun büyüğü "İ"dir (I konumundaki "ı" tuşu ayrıdır).
  local label
  if turkish and ch == "i" then
    label = "İ"
  else
    label = UPPER[ch] or (ch:match("^%a$") and ch:upper()) or ch
  end
  local name = label
  if row == 1 and col >= 2 and col <= 11 then name = tostring((col - 1) % 10) end
  return label, name
end
