-- Hedef bulucu: ilk harfleri yazılan mob / NPC / oyuncuyu bulur, kafasına daire işareti koyar,
-- yön okuyla nerede olduğunu gösterir ve uyarı sesi çalar (isim sesli okunmaz). Ölü olanı seçmez.
--
-- GÜVENLİK (Blizzard kuralları):
--   * Eklenti kodu kendi başına hedef ALAMAZ (TargetUnit korumalıdır). Hedef alma sadece
--     iki yolla olur, ikisi de senin tuş/tık hareketinle:
--       1) Oyunun kendi /tar (/target) komutu: sen yazarsın, oyun hedef alır. Eklenti sadece
--          ardından ne olduğuna bakar (işaret, ok, ses ekler).
--       2) Eklentinin "Hedef al" butonu (veya ona atadığın tuş): Blizzard'ın güvenli makro butonu
--          (SecureActionButtonTemplate). Tıkladığında şu makro çalışır:
--            /cleartarget  /targetexact <isim>  /cleartarget [dead]
--          Yani ölü çıkarsa hedef bırakılır. RareScanner da birebir bu yöntemi kullanır.
--   * İşaret (daire vb.) de SADECE bu güvenli makroyla konur: /tm komutu (RareScanner'ın yöntemi).
--     Eklenti kodu SetRaidTarget çağırmaz: bu istemcide korumalıdır ve çağırmak
--     "Igigal_Finder has been blocked..." uyarısına yol açar. Birden fazla canlı eşleşme varsa
--     her birine farklı işaret konur (daire, yıldız, elmas...).
--   * Butonlar "InsecureActionButtonTemplate" ile yapılır (ForeverDungeonJournal'ın yöntemi):
--     savaş dışında tek tıkla makro çalıştırır ama korumalı çerçeve olmaz; savaşta hiçbir şey yapmaz.
--     Hedef sekmesindeki "Ara" butonu da böyledir: aramayı başlatır, hedef alır ve işaretler.
--   * Yön: ekranın üstünde dönen ok + mesafe (hedef nerede olursa olsun), kafasının üstünde
--     işaret ve mini haritada noktalı yol. Ayrıntı aşağıda "Yön göstergesi" bölümünde.
--   * Mobun yeri: oyun eklentilere NPC koordinatı vermez. Ok şunlardan hesaplanır:
--       - ekrandaki isim plakası (nameplate) görünüyorsa ekrandaki yönü,
--       - grup üyesiyse harita konumu,
--       - nadir mob (vignette) ise harita işareti.
-- BLIZZARD KURALLARI (Midnight "combat philosophy": eklentiler savaşta rekabet avantajı vermemeli):
--   * Savaşta bulucu DURUR: tarama, uyarı, ok ve otomatik işaret yok (sadece görüntü "duraklatıldı").
--   * Düşman (saldırılabilir) OYUNCULAR hiç aranmaz, uyarılmaz, işaretlenmez: PvP avantajı yok.
--   * Savaş alanı ve arenada (PvP alanları) bulucu tamamen kapalıdır.
--   * Gizli (secret) değerler okunmaz; oyun bir bilgiyi gizlerse o birim yok sayılır.
local F = Igigal
local FD = {}
F.Finder = FD
local call, readable = F.call, F.readable
local L = F.L

FD.query = nil        -- aranan ilk harfler
FD.found = {}         -- şu an görülen eşleşmeler (arayüz için)
FD.track = nil
FD.muted = {}         -- [guid] = true: kapatılan uyarı (bu oturumda tekrar açılmaz)        -- takip edilen: { guid, name, kind = "unit" / "vignette" }
local alerted = {}    -- [guid veya isim] = son uyarı zamanı
local markExpectUntil = 0

-- Kurallar ------------------------------------------------------------------------------------

local function inPvPZone()
  if type(GetInstanceInfo) ~= "function" then return false end
  local ok, _, kind = pcall(GetInstanceInfo)
  kind = ok and readable(kind) or nil
  return kind == "pvp" or kind == "arena"
end

-- Bulucu şu an çalışabilir mi? Değilse nedeni (gösterilecek yazı).
function FD.Blocked()
  if inPvPZone() then return F.L["PvP alanında kapalı"] end
  if F.InCombat() or call(UnitAffectingCombat, "player") then return F.L["savaşta duraklatıldı"] end
  return nil
end

-- Düşman oyuncu: aranmaz (PvP avantajı vermemek için).
local function hostilePlayer(unit)
  return call(UnitIsPlayer, unit) == true and call(UnitCanAttack, "player", unit) == true
end

-- Eşleşme --------------------------------------------------------------------------------------

-- 2: isim bu harflerle başlıyor; 1: isimdeki bir kelime bu harflerle başlıyor; 0: değil.
function FD.Score(name, q)
  if type(name) ~= "string" or type(q) ~= "string" or q == "" then return 0 end
  local n = F.Lower(name)
  if n:sub(1, #q) == q then return 2 end
  for word in n:gmatch("[^%s%-']+") do
    if word:sub(1, #q) == q then return 1 end
  end
  return 0
end

local function cleanQuery(q)
  q = (q or ""):gsub("%b[]", ""):gsub("^%s+", ""):gsub("%s+$", "")
  return q
end

-- Birimler (unit) -------------------------------------------------------------------------------

local function groupUnits(out)
  local n = call(GetNumGroupMembers) or 0
  if call(IsInRaid) then
    for i = 1, n do out[#out + 1] = "raid" .. i end
  else
    for i = 1, math.max(0, n - 1) do out[#out + 1] = "party" .. i end
  end
end

-- İsim plakaları: WoW Forever'da plaka sadece oyunun NAME_PLATE_UNIT_ADDED ile verdiği
-- "nameplateN" adıyla istenebilir; "target" gibi adlarla istenince boş döner.
-- (ShortestPathForever ve EllesmereUI Nameplates de böyle yapar.)
local plateTokens = {}
F:On("NAME_PLATE_UNIT_ADDED", function(unit) if type(unit) == "string" then plateTokens[unit] = true end end)
F:On("NAME_PLATE_UNIT_REMOVED", function(unit) if type(unit) == "string" then plateTokens[unit] = nil end end)

local function plateUnits(out)
  local seen = {}
  for token in pairs(plateTokens) do
    seen[token] = true
    out[#out + 1] = token
  end
  if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlates) ~= "function" then return end
  local ok, plates = pcall(C_NamePlate.GetNamePlates)
  if not ok or type(plates) ~= "table" then return end
  for _, plate in ipairs(plates) do
    local unit = readable(plate.namePlateUnitToken) or (plate.UnitFrame and readable(plate.UnitFrame.unit))
    if type(unit) == "string" and not seen[unit] then out[#out + 1] = unit end
  end
end

local function allUnits()
  -- Önce plakalar: bulunan birimin plakası (ekrandaki yeri) doğrudan alınabilsin.
  local out = {}
  plateUnits(out)
  out[#out + 1] = "target"
  out[#out + 1] = "mouseover"
  out[#out + 1] = "focus"
  groupUnits(out)
  return out
end

local function isGroupUnit(unit)
  return unit:match("^party%d") or unit:match("^raid%d")
end

local function rawPlate(token)
  if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlateForUnit) ~= "function" then return nil end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, token)
  if ok and type(plate) == "table" then return plate end
end

-- Birimin plakası. "target" gibi adlar için önce aynı birimin "nameplateN" adı bulunur.
local function plateFor(unit)
  if type(unit) ~= "string" then return nil end
  if unit:match("^nameplate%d+$") then return rawPlate(unit) end
  for token in pairs(plateTokens) do
    if readable(call(UnitIsUnit, token, unit)) == true then return rawPlate(token) end
  end
  return rawPlate(unit)
end

-- Plaka ekranda mı? Kameranın arkasındaki birimin plakası da görünür kalır (oyun altına
-- "arkanda" oku koyar); o durumda ekrandaki yeri işe yaramaz.
local function plateOnScreen(plate)
  if not plate then return false end
  local ok, shown = pcall(plate.IsShown, plate)
  if not ok or readable(shown) ~= true then return false end
  local uf = plate.UnitFrame
  local icon = uf and not (uf.IsForbidden and uf:IsForbidden()) and uf.behindCameraIcon
  if icon and icon.IsShown then
    local ok2, behind = pcall(icon.IsShown, icon)
    if ok2 and readable(behind) == true then return false end
  end
  return true
end

-- GUID ile şu anki birim adı (nameplate numarası değişebilir).
local function unitFor(guid)
  if not guid then return nil end
  for _, u in ipairs(allUnits()) do
    if call(UnitExists, u) and readable(call(UnitGUID, u)) == guid then return u end
  end
end

-- Terimler: aktif arama + izleme listesi.
local function terms()
  local out = {}
  if FD.query then out[#out + 1] = { q = FD.queryLow, main = true } end
  for _, w in ipairs(F.db and F.db.finderWatch or {}) do
    local low = F.Lower(w)
    if low ~= "" and low ~= FD.queryLow then out[#out + 1] = { q = low, watch = w } end
  end
  return out
end

-- Tarama: görülen eşleşen birimler ve nadir mob işaretleri.
local function scan()
  local list, seen = {}, {}
  local ts = terms()
  if #ts == 0 then FD.found = {} return list end
  for _, u in ipairs(allUnits()) do
    if call(UnitExists, u) and not call(UnitIsUnit, u, "player") and not hostilePlayer(u) then
      local name = F.PlainName(readable(call(UnitName, u)))
      local guid = readable(call(UnitGUID, u))
      local key = guid or name
      if name and key and not seen[key] then
        for _, t in ipairs(ts) do
          local score = FD.Score(name, t.q)
          if score > 0 then
            seen[key] = true
            local _, class = call(UnitClass, u)
            list[#list + 1] = {
              kind = "unit", unit = u, guid = guid, name = name, score = score + (t.main and 10 or 0),
              main = t.main, watch = t.watch, dead = call(UnitIsDeadOrGhost, u) == true,
              player = call(UnitIsPlayer, u) == true, class = class, group = isGroupUnit(u) and true or false,
              mark = FD.MarkOf(u),
            }
            break
          end
        end
      end
    end
  end
  -- Nadir mob / hazine işaretleri (minimapte görünen)
  if type(C_VignetteInfo) == "table" and type(C_VignetteInfo.GetVignettes) == "function" then
    local ok, guids = pcall(C_VignetteInfo.GetVignettes)
    if ok and type(guids) == "table" then
      for _, vg in ipairs(guids) do
        local info = call(C_VignetteInfo.GetVignetteInfo, vg)
        local name = type(info) == "table" and readable(info.name)
        if name and not seen[vg] then
          for _, t in ipairs(ts) do
            local score = FD.Score(name, t.q)
            if score > 0 then
              seen[vg] = true
              list[#list + 1] = { kind = "vignette", guid = vg, name = name, score = score + (t.main and 10 or 0) - 0.5,
                main = t.main, watch = t.watch, dead = false }
              break
            end
          end
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.dead ~= b.dead then return not a.dead end
    if a.score ~= b.score then return a.score > b.score end
    return a.name < b.name
  end)
  FD.found = list
  return list
end

-- İşaret, ses, söyleme -------------------------------------------------------------------------

-- Birimin şu anki işareti (1-8) veya nil. Sadece okur; işaret koymak güvenli makronun işidir.
function FD.MarkOf(unit)
  if not unit or not call(UnitExists, unit) then return nil end
  local i = readable(call(GetRaidTargetIndex, unit))
  return type(i) == "number" and i > 0 and i or nil
end

function FD.MainMark() return tonumber(F.Get("finderMarkIndex")) or 2 end

local function banner(text)
  if type(RaidNotice_AddMessage) == "function" and RaidWarningFrame then
    local info = ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.8, b = 0.2 }
    pcall(RaidNotice_AddMessage, RaidWarningFrame, text, info)
  end
end

local lastAlertKey, lastAlertAt = nil, 0
local function alert(c, why)
  local key = c.guid or c.name
  local now = F.Now()
  -- Aynı hedef için art arda iki uyarı (ör. /tar + hedef değişimi) tek ses olsun.
  if key == lastAlertKey and now - lastAlertAt < 2 then return end
  local cd = tonumber(F.Get("finderAlertCooldown")) or 60
  if why ~= "force" and alerted[key] and now - alerted[key] < cd then return end
  alerted[key] = now
  lastAlertKey, lastAlertAt = key, now
  -- Sadece uyarı sesi çalar; isim sesli okunmaz.
  if F.Get("finderSound") then F.W.Alert("found") end
  banner("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. FD.MainMark() .. ":20|t " .. c.name)
  F.Print(L["bulundu:"] .. " |cffffcc33" .. c.name .. "|r" .. (c.kind == "vignette" and (" " .. L["(haritada işaretli)"]) or ""))
end

-- Güvenli "Hedef al" butonu ----------------------------------------------------------------------

-- Korumasız eylem butonu: savaş dışında makro çalıştırır, çerçeve korumalı olmaz.
local function actionTemplate()
  local ok = pcall(CreateFrame, "Button", nil, nil, "InsecureActionButtonTemplate")
  return ok and "InsecureActionButtonTemplate" or "SecureActionButtonTemplate"
end
FD.ACTION_TEMPLATE = actionTemplate()
local button = CreateFrame("Button", "IgigalTargetButton", UIParent, FD.ACTION_TEMPLATE .. ", BackdropTemplate")
FD.button = button
button:SetSize(270, 70)
button:SetFrameStrata("HIGH")
button:SetClampedToScreen(true)
button:SetMovable(true)
button:Hide()
button:RegisterForClicks("AnyUp")
button:RegisterForDrag("LeftButton")
button:SetAttribute("useOnKeyDown", false)
button:SetAttribute("type1", "macro")
local pendingMacro, pendingShow, lastMacro

local function setMacro(text)
  if text == lastMacro and not pendingMacro then return end
  if F.InCombat() then pendingMacro = text return end
  pendingMacro = nil
  lastMacro = text
  button:SetAttribute("macrotext", text)
  button:SetAttribute("macrotext1", text)
end

local function showButton(on)
  if F.InCombat() then pendingShow = on and 1 or 0 return end
  pendingShow = nil
  if on then button:Show() else button:Hide() end
end

F:On("PLAYER_REGEN_ENABLED", function()
  if pendingMacro then setMacro(pendingMacro) end
  if pendingShow ~= nil then showButton(pendingShow == 1) end
end)

-- Makro: tam isim biliniyorsa /targetexact, bilinmiyorsa ilk harflerle /target.
-- Her iki durumda da ölü çıkarsa hedef bırakılır.
-- İşaretler (/tm): önce ekrandaki diğer canlı eşleşmelere sırayla farklı işaretler, en son
-- hedefe ana işaret (ayarlardaki, varsayılan daire). Aynı işaret başka birindeyse oyun onu
-- kendiliğinden yeni hedefe taşır: yeni bir isim aradığında daire yeni hedefe geçer.
local MARK_ORDER = { 2, 1, 3, 4, 5, 6, 7, 8 }
local MACRO_MAX = 255

local function extraMarkLines(mainIdx)
  local pool, lines = {}, {}
  for _, i in ipairs(MARK_ORDER) do if i ~= mainIdx then pool[#pool + 1] = i end end
  local trackGuid = FD.track and FD.track.guid
  for _, c in ipairs(FD.found) do
    if #lines >= #pool then break end
    if c.kind == "unit" and c.main and not c.dead and c.guid ~= trackGuid and type(c.unit) == "string"
      and (c.unit:match("^nameplate%d+$") or isGroupUnit(c.unit)) then
      lines[#lines + 1] = ("/tm [@%s,exists,nodead] %d"):format(c.unit, pool[#lines + 1])
    end
  end
  return lines
end

local function macroFor(exactName, query, noExtras)
  local line
  if exactName then
    line = "/targetexact " .. exactName
  elseif query then
    line = "/target " .. query
  else
    return ""
  end
  local head = "/cleartarget\n" .. line .. "\n/cleartarget [dead]"
  if not F.Get("finderMark") then return head end
  local idx = FD.MainMark()
  local tail = "\n/tm [exists,nodead] 0\n/tm [exists,nodead] " .. idx
  local extra = ""
  for _, l in ipairs(noExtras and {} or extraMarkLines(idx)) do
    if #head + #extra + 1 + #l + #tail > MACRO_MAX then break end
    extra = extra .. "\n" .. l
  end
  return head .. extra .. tail
end

local function buildButton()
  local W = F.W
  local C = W.C
  if button.SetBackdrop then
    button:SetBackdrop({ bgFile = W.WHITE, edgeFile = W.WHITE, edgeSize = 1 })
    button:SetBackdropColor(0.06, 0.065, 0.08, 0.95)
    button:SetBackdropBorderColor(C.edge[1], C.edge[2], C.edge[3], 1)
  end
  local hl = button:CreateTexture(nil, "HIGHLIGHT")
  hl:SetColorTexture(1, 0.82, 0.25, 0.10)
  hl:SetAllPoints()
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetSize(30, 30)
  button.icon:SetPoint("LEFT", 8, 0)
  button.icon:SetTexture(W.ICON.target)
  button.name = W.Text(button, "", 14, C.gold)
  button.name:SetPoint("TOPLEFT", button.icon, "TOPRIGHT", 8, 2)
  button.name:SetPoint("RIGHT", button, "RIGHT", -60, 0)
  button.info = W.Text(button, "", 11, C.text)
  button.info:SetPoint("TOPLEFT", button.name, "BOTTOMLEFT", 0, -3)
  button.info:SetPoint("RIGHT", button, "RIGHT", -60, 0)
  button.status = W.Text(button, "", 11, C.dim)
  button.status:SetPoint("TOPLEFT", button.info, "BOTTOMLEFT", 0, -2)
  button.status:SetPoint("RIGHT", button, "RIGHT", -60, 0)
  button.hint = W.Text(button, "", 10, { 0.5, 0.5, 0.55 })
  button.hint:SetPoint("TOPLEFT", button.status, "BOTTOMLEFT", 0, -2)
  button.hint:SetPoint("RIGHT", button, "RIGHT", -60, 0)
  button.arrow = button:CreateTexture(nil, "OVERLAY")
  button.arrow:SetSize(38, 38)
  button.arrow:SetPoint("RIGHT", -24, 2)
  if button.arrow:SetTexture("Interface\\AddOns\\Igigal_Finder\\Media\\Arrow") == false then
    button.arrow:SetTexture(W.ICON.arrow)
    button.arrow:SetVertexColor(1, 0.82, 0.25)
  end
  button.dist = W.Text(button, "", 10, C.text, "CENTER")
  button.dist:SetPoint("TOP", button.arrow, "BOTTOM", 0, 2)
  button.dist:SetWidth(60)
  button:SetScript("OnDragStart", function(self)
    if not F.Get("locked") and not F.InCombat() then self:StartMoving() end
  end)
  button:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint(1)
    if F.db then
      F.db.pos = F.db.pos or {}
      F.db.pos.finder = { point, rel, x, y }
    end
  end)
  -- Buton hem basışta hem bırakışta tetiklenir (oyunun tuş ayarına göre); sadece bırakışta bak.
  button:SetScript("PostClick", function(_, mouse)
    if mouse == "RightButton" then FD:Dismiss() return end
    if mouse == "LeftButton" then
      markExpectUntil = F.Now() + 1.5
      F.After(0.05, function() FD:OnTargetChanged(true) end)
      F.After(0.4, function() FD:CheckMarked() end)
    end
  end)
  -- Kapat (X): aramayı bitirir; izleme listesinden gelen uyarıyı da susturur.
  local x = CreateFrame("Button", nil, button)
  x:SetSize(18, 18)
  x:SetPoint("TOPRIGHT", -2, -2)
  x:SetFrameLevel(button:GetFrameLevel() + 5)
  x.t = x:CreateTexture(nil, "ARTWORK")
  x.t:SetAllPoints()
  x.t:SetTexture("Interface\\Buttons\\UI-StopButton")
  x.t:SetVertexColor(1, 0.45, 0.4)
  x:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  x:SetScript("OnClick", function() FD:Dismiss() end)
  x:SetScript("OnEnter", function(self) W.Tip(self, L["Kapat"], L["Aramayı bitirir (sağ tık da aynı)."]) end)
  x:SetScript("OnLeave", W.HideTip)
  button.closeX = x
  button:SetScript("OnEnter", function(self)
    W.Tip(self, L["Hedef bulucu"], L["Sol tık: hedef al (ölüyse almaz) ve işaretle."],
      L["Sağ tık veya X: aramayı kapat."], L["Sürükle: taşı."],
      L["Tuş atamak için: Oyun Menüsü > Tuş Atamaları > Eklentiler > Igigal."])
  end)
  button:SetScript("OnLeave", W.HideTip)
  button.built = true
end

function FD:ApplyScale()
  if not F.InCombat() then button:SetScale(tonumber(F.Get("finderScale")) or 1) end
end

function FD:ResetPos()
  if F.InCombat() then return end
  button:ClearAllPoints()
  button:SetPoint("TOP", UIParent, "TOP", 0, -140)
end

-- Yön göstergesi ---------------------------------------------------------------------------------
-- Oyunun yol noktası (user waypoint) WoW Forever'da güvenilir değil; bu yüzden kendi göstergemiz var:
--   * Yön oku (ekranın üstünde, taşınabilir): hedef nerede olursa olsun döner ve mesafeyi yazar.
--   * Kafasının üstünde işaret + mesafe (hedef ekrandayken).
--   * Mini haritada oyuncudan hedefe doğru noktalı yol ve hedef simgesi.
-- Hedefin yeri:
--   * grup üyesi ve nadir mob (vignette): oyunun verdiği tam harita konumu,
--   * diğer mob / NPC: isim plakası ekrandayken yönü (ekrandaki yeri + bakış yönü) ve mesafesi
--     (menzil kontrolleriyle tahmin) haritaya işlenir. Ekrandan çıkınca o nokta kalır; ok ve
--     mesafe oraya göre hesaplanmaya devam eder. Tekrar görününce nokta düzeltilir.
local ARROW_ART = "Interface\\AddOns\\Igigal_Finder\\Media\\Arrow"
local FALLBACK_ART = "Interface\\Minimap\\MinimapArrow"

local function artOr(tex, file, fallback)
  if tex:SetTexture(file) == false then tex:SetTexture(fallback) end
end

local function fontOf(fs, size)
  fs:SetFontObject(F.W.Font(size, "OUTLINE", true))
  if not fs:GetFont() then fs:SetFontObject(GameFontNormalSmall) end
  fs:SetShadowOffset(1, -1)
end

-- Kafanın üstündeki işaret
local overlay = CreateFrame("Frame", nil, UIParent)
overlay:SetSize(30, 30)
overlay:SetFrameStrata("HIGH")
overlay:Hide()
overlay.tex = overlay:CreateTexture(nil, "OVERLAY")
overlay.tex:SetAllPoints()
overlay.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_2")
overlay.chev = overlay:CreateTexture(nil, "OVERLAY")
overlay.chev:SetSize(16, 16)
overlay.chev:SetPoint("BOTTOM", overlay, "TOP", 0, 2)
artOr(overlay.chev, ARROW_ART, FALLBACK_ART)
overlay.chev:SetRotation(math.pi)
overlay.text = overlay:CreateFontString(nil, "OVERLAY")

-- Yön oku
local nav = CreateFrame("Button", "IgigalFinderArrow", UIParent)
nav:SetSize(160, 92)
nav:SetFrameStrata("MEDIUM")
nav:SetClampedToScreen(true)
nav:SetMovable(true)
nav:EnableMouse(true)
nav:RegisterForDrag("LeftButton")
nav:RegisterForClicks("RightButtonUp")
nav:Hide()
nav.arrow = nav:CreateTexture(nil, "ARTWORK")
nav.arrow:SetSize(56, 56)
nav.arrow:SetPoint("TOP", 0, 0)
artOr(nav.arrow, ARROW_ART, FALLBACK_ART)
nav.title = nav:CreateFontString(nil, "OVERLAY")
nav.dist = nav:CreateFontString(nil, "OVERLAY")
nav.built = false

local function buildNav()
  if nav.built then return end
  nav.built = true
  fontOf(overlay.text, 12)
  overlay.text:SetPoint("TOP", overlay, "BOTTOM", 0, -1)
  overlay.text:SetTextColor(1, 0.82, 0.25)
  fontOf(nav.title, 14)
  nav.title:SetPoint("TOP", nav.arrow, "BOTTOM", 0, -1)
  nav.title:SetTextColor(1, 0.82, 0.25)
  fontOf(nav.dist, 12)
  nav.dist:SetPoint("TOP", nav.title, "BOTTOM", 0, -2)
  nav.dist:SetTextColor(1, 1, 1)
  if nav.SetHitRectInsets then nav:SetHitRectInsets(50, 50, 0, 36) end -- sadece ok tutulur
  local p = F.db and F.db.pos and F.db.pos.finderArrow
  nav:ClearAllPoints()
  if type(p) == "table" and p[1] then
    nav:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
  else
    nav:SetPoint("TOP", UIParent, "TOP", 0, -70)
  end
  nav:SetScript("OnDragStart", function(self) if not F.Get("locked") then self:StartMoving() end end)
  nav:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint(1)
    if F.db then F.db.pos = F.db.pos or {} F.db.pos.finderArrow = { point, rel, x, y } end
  end)
  nav:SetScript("OnClick", function() FD:Dismiss() end)
  nav:SetScript("OnEnter", function(self)
    F.W.Tip(self, L["Yön oku"], L["Hedefin yönünü ve uzaklığını gösterir."], L["Sürükle: taşı."], L["Sağ tık: aramayı kapat."])
  end)
  nav:SetScript("OnLeave", F.W.HideTip)
end

-- Mini harita: oyuncudan hedefe noktalı yol
local DOTS = 14
local dots = {}
local mmTarget
local function minimapParts()
  if mmTarget or not Minimap then return end
  for i = 1, DOTS do
    local d = Minimap:CreateTexture(nil, "OVERLAY")
    d:SetSize(5, 5)
    d:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    d:SetVertexColor(1, 0.82, 0.25, 0.95)
    d:Hide()
    dots[i] = d
  end
  mmTarget = Minimap:CreateTexture(nil, "OVERLAY")
  mmTarget:SetSize(14, 14)
  mmTarget:Hide()
end

local function hideMinimap()
  for _, d in ipairs(dots) do d:Hide() end
  if mmTarget then mmTarget:Hide() end
end

local MM_OUT = { 233.33, 200, 166.67, 133.33, 100, 66.67 } -- dış mekan: yakınlığa göre yarıçap (yarda)
local MM_IN = { 150, 120, 90, 60, 40, 25 }
local function minimapRadius()
  if type(C_Minimap) == "table" and type(C_Minimap.GetViewRadius) == "function" then
    local r = readable(call(C_Minimap.GetViewRadius))
    if type(r) == "number" and r > 0 then return r end
  end
  local zoom = (Minimap and Minimap.GetZoom and Minimap:GetZoom() or 0) + 1
  local indoors = call(IsIndoors) == true
  return (indoors and MM_IN or MM_OUT)[zoom] or 200
end

-- east/south: hedefin oyuncuya göre doğu/güney uzaklığı (yarda).
local function drawMinimap(east, south, mark)
  if not F.Get("finderWaypoint") or not Minimap or not Minimap:IsVisible() then hideMinimap() return end
  minimapParts()
  local radius = minimapRadius()
  local half = (Minimap:GetWidth() or 140) / 2
  local x, y = east, -south -- harita: sağ doğu, yukarı kuzey
  local rotate = type(GetCVar) == "function" and call(GetCVar, "rotateMinimap") == "1"
  if rotate then
    local f = readable(call(GetPlayerFacing)) or 0
    local c, s = math.cos(-f), math.sin(-f)
    x, y = x * c - y * s, x * s + y * c
  end
  local dist = math.sqrt(x * x + y * y)
  if dist < 0.5 then hideMinimap() return end
  local scale = half / radius
  local inside = dist <= radius * 0.92
  local reach = inside and dist or radius * 0.92
  local ux, uy = x / dist, y / dist
  local step = (half * 0.92) / DOTS
  for i, d in ipairs(dots) do
    local r = i * step
    if r < reach * scale - 4 then
      d:ClearAllPoints()
      d:SetPoint("CENTER", Minimap, "CENTER", ux * r, uy * r)
      d:SetAlpha(1 - (i / DOTS) * 0.5)
      d:Show()
    else
      d:Hide()
    end
  end
  mmTarget:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. (mark or FD.MainMark()))
  mmTarget:ClearAllPoints()
  mmTarget:SetPoint("CENTER", Minimap, "CENTER", ux * reach * scale, uy * reach * scale)
  mmTarget:SetAlpha(inside and 1 or 0.6)
  mmTarget:Show()
end

local function hideIndicators()
  overlay:Hide()
  nav:Hide()
  hideMinimap()
end

-- Konum hesapları -----------------------------------------------------------------------------------

local mapSize = {}
local function mapYards(mapID)
  if mapSize[mapID] then return mapSize[mapID][1], mapSize[mapID][2] end
  if type(C_Map) == "table" and type(C_Map.GetMapWorldSize) == "function" then
    local w, h = call(C_Map.GetMapWorldSize, mapID)
    w, h = readable(w), readable(h)
    if type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
      mapSize[mapID] = { w, h }
      return w, h
    end
  end
  if type(C_Map) ~= "table" or type(C_Map.GetWorldPosFromMapPos) ~= "function" or type(CreateVector2D) ~= "function" then return nil end
  local ok1, _, a = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0, 0))
  local ok2, _, b = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(1, 1))
  if not (ok1 and ok2 and a and b) then return nil end
  local ax, ay = a:GetXY()
  local bx, by = b:GetXY()
  local w, h = math.abs(ay - by), math.abs(ax - bx)
  if w <= 0 or h <= 0 then return nil end
  mapSize[mapID] = { w, h }
  return w, h
end

-- Oyuncunun harita konumu: mapID, x, y, genişlik, yükseklik (yarda) veya nil.
local function playerSpot()
  if type(C_Map) ~= "table" then return nil end
  local mapID = call(C_Map.GetBestMapForUnit, "player")
  if not mapID then return nil end
  local pos = call(C_Map.GetPlayerMapPosition, mapID, "player")
  if not pos then return nil end
  local x, y = pos:GetXY()
  x, y = readable(x), readable(y)
  if type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0) then return nil end
  local w, h = mapYards(mapID)
  if not w then return nil end
  return mapID, x, y, w, h
end

-- Haritadaki noktaya göre: ok açısı (bakış yönüne göre), mesafe, doğu, güney (yarda).
local function relTo(pos)
  local mapID, px, py, w, h = playerSpot()
  if not mapID then return nil end
  if mapID ~= pos.map and FD.QDB then
    local pc, pn, pw = FD.QDB.worldOf(mapID, px, py)
    local tc, tn, tw = FD.QDB.worldOf(pos.map, pos.x, pos.y)
    if not (pc and tc and pc == tc) then return nil end
    local north, west = tn - pn, tw - pw
    local facing = readable(call(GetPlayerFacing))
    local d = math.sqrt(north * north + west * west)
    return facing and (math.atan2(west, north) - facing) or nil, d, -west, -north
  end
  local facing = readable(call(GetPlayerFacing))
  local east, south = (pos.x - px) * w, (pos.y - py) * h
  local d = math.sqrt(east * east + south * south)
  local a = facing and (math.atan2(-east, -south) - facing) or nil
  return a, d, east, south
end

local function unitMapPos(unit)
  local mapID = call(C_Map.GetBestMapForUnit, "player")
  local pos = mapID and call(C_Map.GetPlayerMapPosition, mapID, unit)
  if pos then
    local x, y = pos:GetXY()
    if readable(x) and readable(y) and not (x == 0 and y == 0) then return { map = mapID, x = x, y = y, exact = true } end
  end
end

local function vignettePos(guid)
  local mapID = call(C_Map.GetBestMapForUnit, "player")
  if not mapID or type(C_VignetteInfo) ~= "table" then return nil end
  local pos = call(C_VignetteInfo.GetVignettePosition, guid, mapID)
  if pos then
    local x, y = pos:GetXY()
    if readable(x) and readable(y) then return { map = mapID, x = x, y = y, exact = true } end
  end
end

-- Mesafe tahmini (yarda). Önce kesin olanlar, sonra menzil basamakları.
local RANGE_ITEMS = { -- LibRangeCheck'in kullandığı eşyalar: menzil, eşya
  { 5, 37727 }, { 8, 34368 }, { 10, 32321 }, { 15, 1251 }, { 20, 21519 }, { 25, 31463 },
  { 30, 34191 }, { 35, 18904 }, { 40, 34471 }, { 45, 32698 }, { 50, 116139 }, { 60, 32825 },
  { 70, 41265 }, { 80, 35278 }, { 100, 33119 },
}
local function estimateDistance(unit)
  local itemRange = type(C_Item) == "table" and C_Item.IsItemInRange or IsItemInRange
  if type(UnitDistanceSquared) == "function" then
    local ok, d2, checked = pcall(UnitDistanceSquared, unit)
    d2, checked = ok and readable(d2), ok and readable(checked)
    if checked == true and type(d2) == "number" and d2 > 0 then return math.sqrt(d2), true end
  end
  if type(itemRange) == "function" then
    local prev = 0
    for _, r in ipairs(RANGE_ITEMS) do
      local ok, inRange = pcall(itemRange, r[2], unit)
      inRange = ok and readable(inRange)
      if inRange == true then return (prev + r[1]) / 2, true end
      prev = r[1]
    end
    if prev > 0 then
      -- hiçbir eşya cevap vermediyse bu yol çalışmıyor; aşağıdakilere geç
    end
  end
  if call(CheckInteractDistance, unit, 3) == true then return 7, true end
  if call(CheckInteractDistance, unit, 4) == true then return 20, true end
  return 35, false -- ölçülemedi: ortalama bir değer
end

-- Ekrandaki isim plakasından: (ekran merkezinden açı, tahmini dünya yönü).
-- Dünya yönü: kamera oyuncunun arkasındayken ekrandaki yatay konum, bakış yönünden sapmadır
-- (yaklaşık 90 derece görüş açısı).
local function screenDirection(plate)
  local ok, x, y = pcall(plate.GetCenter, plate)
  x, y = ok and readable(x), ok and readable(y)
  if type(x) ~= "number" or type(y) ~= "number" then return nil end
  local s = plate:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local cx, cy = UIParent:GetCenter()
  local dx, dy = x * s - cx, y * s - cy
  local half = (UIParent:GetWidth() or 1000) / 2
  local facing = readable(call(GetPlayerFacing))
  local bearing = facing and (facing - math.atan(dx / half)) or nil
  return math.atan2(-dx, dy), bearing
end

-- Görülen birimin tahmini harita konumu.
-- npcID verilirse ve uzaklık ölçülemediyse: Questie'deki doğma noktalarından yönü plakanın
-- yönüne en uyan (100 yardaya kadar) noktanın uzaklığı kullanılır.
local function estimatePos(unit, bearing, npcID)
  local mapID, px, py, w, h = playerSpot()
  if not mapID or not bearing then return nil end
  local d, known = estimateDistance(unit)
  if not known and npcID and FD.QDB then
    local bestDiff
    for _, sp in ipairs(FD.QDB.Spawns(npcID)) do
      if sp.map == mapID then
        local east, south = (sp.x - px) * w, (sp.y - py) * h
        local sd = math.sqrt(east * east + south * south)
        if sd > 2 and sd < 100 then
          local b = math.atan2(-east, -south)
          local diff = math.abs((b - bearing + math.pi) % (2 * math.pi) - math.pi)
          if diff < 0.5 and (not bestDiff or diff < bestDiff) then bestDiff, d = diff, sd end
        end
      end
    end
  end
  local east, north = -math.sin(bearing) * d, math.cos(bearing) * d
  return { map = mapID, x = px + east / w, y = py - north / h, exact = false, d = d }
end

-- Questie veritabanı (Forever QuestieDB) -----------------------------------------------------------
-- WoW Forever isim plakalarını eklentilere vermez (GetNamePlateForUnit boş döner), oyun da NPC'nin
-- yerini söylemez. ForeverQuestSort ve ForeverDungeonJournal gibi, NPC'nin yeri Questie'nin
-- veritabanındaki doğma (spawn) noktalarından alınır: hedefin GUID'indeki NPC numarası veya
-- adıyla bulunur, oyuncuya en yakın doğma noktası hedef kabul edilir. Sadece okur.
local QDB = { spawnCache = {} }
FD.QDB = QDB

local function qprovider()
  local p = _G.LibQuestieDB
  if type(p) ~= "table" or type(p.Npc) ~= "table" or type(p.Npc.Get) ~= "function" then return nil end
  if type(p.RequireContract) == "function" then
    local ok, r = pcall(p.RequireContract, 4)
    if not ok or r ~= true then return nil end
  end
  return p
end
function QDB.Available() return qprovider() ~= nil end

local function dataTable(v)
  if type(v) == "table" then return v end
  if type(v) ~= "string" or type(loadstring) ~= "function" then return nil end
  local chunk = loadstring(v)
  if not chunk then return nil end
  -- Boş ortam: veri dışında hiçbir şeye erişemez. Oyun her betiğin başına "debug.setstacktaint"
  -- satırı eklediği için sadece "debug" verilir (yoksa betik çöker ve tablo okunamaz).
  if setfenv then setfenv(chunk, { debug = _G.debug }) end
  local ok, t = pcall(chunk)
  return ok and type(t) == "table" and t or nil
end

local zoneMaps
local function areaMaps(p)
  if zoneMaps ~= nil then return zoneMaps or nil end
  zoneMaps = false
  if type(p.Support) ~= "table" or type(p.Support.Get) ~= "function" then return nil end
  local ok, zones = pcall(p.Support.Get, "ZoneDB")
  local priv = ok and type(zones) == "table" and zones.private
  if type(priv) ~= "table" then return nil end
  local base, over = dataTable(priv.areaIdToUiMapId), dataTable(priv.areaIdToUiMapIdOverride)
  if not base then return nil end
  local m = {}
  for k, v in pairs(base) do m[k] = v end
  for k, v in pairs(over or {}) do m[k] = v end
  zoneMaps = m
  return m
end

-- GUID'den NPC numarası: "Creature-0-1-2-3-4567-0000ABCD" -> 4567
function QDB.NpcID(guid)
  guid = readable(guid)
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind == "Creature" or kind == "Vehicle" or kind == "Pet" then return tonumber(id) end
end

-- Bir NPC'nin doğma noktaları: { { map, x, y }, ... }
function QDB.Spawns(id)
  if not id then return {} end
  if QDB.spawnCache[id] then return QDB.spawnCache[id] end
  local out = {}
  local p = qprovider()
  local maps = p and areaMaps(p)
  if maps then
    local ok, spawns = pcall(p.Npc.Get, id, "spawns")
    for area, points in pairs(ok and type(spawns) == "table" and spawns or {}) do
      local mapID = maps[area]
      if type(mapID) == "number" and mapID > 0 and type(points) == "table" then
        for _, xy in ipairs(points) do
          if type(xy) == "table" and (xy[3] == nil or xy[3] == 0) and type(xy[1]) == "number" and type(xy[2]) == "number"
            and xy[1] >= 0 and xy[1] <= 100 and xy[2] >= 0 and xy[2] <= 100 then
            out[#out + 1] = { map = mapID, x = xy[1] / 100, y = xy[2] / 100 }
          end
        end
      end
    end
  end
  QDB.spawnCache[id] = out
  return out
end

-- Dünya koordinatı (kıta, kuzey, batı) veya nil.
local function worldOf(mapID, x, y)
  if type(C_Map) ~= "table" or type(C_Map.GetWorldPosFromMapPos) ~= "function" or type(CreateVector2D) ~= "function" then return nil end
  local ok, cont, v = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
  if not ok or not v then return nil end
  local n, w = v:GetXY()
  n, w, cont = readable(n), readable(w), readable(cont)
  if type(n) ~= "number" or type(w) ~= "number" then return nil end
  return cont, n, w
end
QDB.worldOf = worldOf

-- Oyuncuya en yakın doğma noktası: { map, x, y, exact = false, db = true, d } veya nil.
-- wantD verilirse (hedef görünüyor ve uzaklığı ölçüldü): uzaklığı buna en yakın doğma noktası.
-- Mob dolaşabildiği için bu yine de bir tahmindir; görünürde olmayan hedefte en yakın nokta seçilir.
function QDB.SpotKey(map, x, y)
  return map .. ":" .. math.floor(x * 1000 + 0.5) .. ":" .. math.floor(y * 1000 + 0.5)
end

-- skip: { [SpotKey] = true } gezilmiş (mob orada çıkmamış) noktalar, atlanır.
function QDB.Nearest(id, wantD, skip)
  local spots = QDB.Spawns(id)
  if #spots == 0 then return nil end
  local pmap = call(C_Map.GetBestMapForUnit, "player")
  local ppos = pmap and call(C_Map.GetPlayerMapPosition, pmap, "player")
  if not ppos then return nil end
  local px, py = ppos:GetXY()
  local pc, pn, pw = worldOf(pmap, px, py)
  local best, bestD
  for _, s in ipairs(spots) do
    local d
    local c, n, w = worldOf(s.map, s.x, s.y)
    if pc and c and c == pc then
      d = math.sqrt((n - pn) ^ 2 + (w - pw) ^ 2)
    elseif s.map == pmap then
      local mw, mh = mapYards(pmap)
      if mw then d = math.sqrt(((s.x - px) * mw) ^ 2 + ((s.y - py) * mh) ^ 2) end
    end
    if d and not (skip and skip[QDB.SpotKey(s.map, s.x, s.y)]) then
      local score = wantD and math.abs(d - wantD) or d
      if not best or score < best.score then best = { s = s, d = d, score = score } end
    end
  end
  if not best then return nil end
  best, bestD = best.s, best.d
  return { map = best.map, x = best.x, y = best.y, exact = false, db = true, d = bestD, total = #spots }
end

-- Ad dizini: ilk aramada parça parça kurulur (oyunu dondurmamak için).
function QDB.BuildIndex()
  if QDB.index or QDB.building then return end
  local p = qprovider()
  if not p or type(p.Npc.GetAllIds) ~= "function" then return end
  local ok, ids = pcall(p.Npc.GetAllIds)
  if not ok or type(ids) ~= "table" then return end
  QDB.building = true
  local index, i = {}, 1
  local function step()
    local stop = math.min(#ids, i + 1500)
    for k = i, stop do
      local id = ids[k]
      local okN, name = pcall(p.Npc.Get, id, "name")
      if okN and type(name) == "string" and name ~= "" then index[#index + 1] = { id = id, name = name, low = F.Lower(name) } end
    end
    i = stop + 1
    if i <= #ids then
      F.After(0.02, step)
    else
      QDB.index, QDB.building = index, false
    end
  end
  step()
end

-- Bu harflerle başlayan, oyuncuya en yakın NPC: { id, name, pos } veya nil.
function QDB.FindByName(q)
  if not QDB.index then QDB.BuildIndex() return nil end
  if QDB.lastQ == q and F.Now() - (QDB.lastAt or 0) < 3 then return QDB.lastRes end
  local best
  for _, e in ipairs(QDB.index) do
    if FD.Score(e.name, q) > 0 then
      local pos = QDB.Nearest(e.id)
      if pos and pos.d < 3000 and (not best or pos.d < best.pos.d) then best = { id = e.id, name = e.name, pos = pos } end
    end
  end
  QDB.lastQ, QDB.lastAt, QDB.lastRes = q, F.Now(), best
  return best
end

-- Yükseklik farkı (yarda, artı = yukarıda) veya nil. Oyun yüksekliği sadece UnitPosition ile ve
-- sadece bazı birimler için verir (genelde grup üyeleri); veremezse "bilinmiyor" sayılır.
local function heightDiff(unit)
  if type(UnitPosition) ~= "function" or not unit then return nil end
  local ok1, _, _, pz = pcall(UnitPosition, "player")
  local ok2, _, _, tz = pcall(UnitPosition, unit)
  pz, tz = ok1 and readable(pz), ok2 and readable(tz)
  if type(pz) ~= "number" or type(tz) ~= "number" or (pz == 0 and tz == 0) then return nil end
  return tz - pz
end

-- Takip ---------------------------------------------------------------------------------------

-- Oyun mesafeyi yarda verir. İngilizce ve Çince yarda, diğer diller metre gösterir.
local function distText(yards, approx)
  if not yards then return "" end
  local v = (F.LANG == "en" or F.LANG == "zh") and yards or yards * 0.9144
  return (approx and "~" or "") .. L["%d m"]:format(math.floor(v + 0.5))
end

local function setArrow(angle, text)
  if not button.built then return end
  if angle and F.Get("finderArrow") then
    button.arrow:Show()
    button.arrow:SetRotation(angle)
  else
    button.arrow:Hide()
  end
  button.dist:SetText(text or "")
end

local function showNav(t, angle, text)
  if not F.Get("finderArrow") then nav:Hide() return end
  buildNav()
  nav.title:SetText(t.name or "")
  nav.dist:SetText(text or "")
  if angle then nav.arrow:SetRotation(angle) nav.arrow:Show() else nav.arrow:Hide() end
  nav:Show()
end

local function clearWaypoint() hideMinimap() end -- eski adı: konum göstergesini temizle

-- Hedef butonundaki bilgi satırı: "~23 yd · 47.2, 64.1 · 5 yd yukarıda"
local function setInfo(d, approx, pos, dz)
  if not button.built then return end
  local parts = {}
  if d then parts[#parts + 1] = distText(d, approx) end
  if pos and pos.x and pos.y then parts[#parts + 1] = ("%.1f, %.1f"):format(pos.x * 100, pos.y * 100) end
  if dz and math.abs(dz) >= 3 then
    local v = distText(math.abs(dz))
    parts[#parts + 1] = dz > 0 and ("|cff66ccff" .. L["%s yukarıda"]:format(v) .. "|r") or ("|cffff9955" .. L["%s aşağıda"]:format(v) .. "|r")
  elseif dz then
    parts[#parts + 1] = L["aynı seviyede"]
  end
  button.info:SetText(#parts > 0 and table.concat(parts, "  ·  ") or "|cff777777" .. L["konum bilinmiyor"] .. "|r")
end
local lastEstimate = 0

local function updateTrack()
  local t = FD.track
  hideIndicators()
  if not t then setArrow(nil, "") return end
  local unit = t.kind == "unit" and unitFor(t.guid) or nil
  local dz = unit and heightDiff(unit) or nil
  if unit and call(UnitIsDeadOrGhost, unit) then
    setArrow(nil, L["ölü"])
    showNav(t, nil, L["ölü"])
    return
  end

  -- 1) Konumu güncelle
  local onScreenAngle
  if t.kind == "vignette" then
    t.pos = vignettePos(t.guid) or t.pos
  elseif unit then
    local plate = plateFor(unit)
    if plateOnScreen(plate) then
      local a, bearing = screenDirection(plate)
      onScreenAngle = a
      if isGroupUnit(unit) then
        t.pos = unitMapPos(unit) or t.pos
      elseif bearing and F.Now() - lastEstimate > 0.4 then
        lastEstimate = F.Now()
        t.pos = estimatePos(unit, bearing, t.npcID) or t.pos
      end
      if F.Get("finderArrow") then
        buildNav()
        local mark = FD.MarkOf(unit)
        overlay.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. (mark or FD.MainMark()))
        overlay.tex:SetAlpha(mark and 1 or 0.55)
        local rel = t.pos and { relTo(t.pos) }
        overlay.text:SetText(rel and rel[2] and distText(rel[2], not t.pos.exact) or "")
        pcall(function()
          overlay:ClearAllPoints()
          overlay:SetPoint("BOTTOM", plate, "TOP", 0, 22)
          overlay:Show()
        end)
      end
    elseif isGroupUnit(unit) then
      t.pos = unitMapPos(unit) or t.pos
    end
  end

  -- Plakadan konum yoksa: Questie veritabanındaki en yakın doğma noktası (2 sn'de bir).
  -- Doğma noktasına varıldı ama mob görünmüyor: o nokta "gezildi", sıradaki en yakın noktaya geç.
  -- Hepsi gezilince baştan başlanır (mob yeniden doğmuş olabilir).
  if t.npcID and t.pos and t.pos.db and not unit then
    local _, here = relTo(t.pos)
    if here and here < 15 then
      t.visited = t.visited or {}
      t.visited[QDB.SpotKey(t.pos.map, t.pos.x, t.pos.y)] = true
      local n = 0
      for _ in pairs(t.visited) do n = n + 1 end
      if n >= (t.pos.total or #QDB.Spawns(t.npcID)) then
        t.visited = {}
        F.Print(L["bütün doğma noktalarına bakıldı; en yakından yeniden başlanıyor."])
      else
        F.Print(L["burada yok; sıradaki doğma noktası gösteriliyor."])
      end
      t.dbAt = 0
    end
  end
  if t.npcID and (not t.pos or t.pos.db) and F.Now() - (t.dbAt or 0) > (unit and 1 or 2) then
    t.dbAt = F.Now()
    local wantD, known
    if unit then wantD, known = estimateDistance(unit) end
    t.pos = QDB.Nearest(t.npcID, known and wantD or nil, (not unit) and t.visited or nil) or t.pos
    if t.pos then t.pos.seen = unit ~= nil end
  end

  -- 2) Ok, mesafe ve mini harita
  if t.pos then
    local a, d, east, south = relTo(t.pos)
    if d then
      local txt = distText(d, not t.pos.exact)
      if d < 4 and not t.pos.exact and not onScreenAngle then txt = L["buralarda"] end
      if t.pos.db then
        local seenN = 0
        for _ in pairs(t.visited or {}) do seenN = seenN + 1 end
        local of = (t.pos.total and t.pos.total > 1 and not t.pos.seen) and ("  " .. (seenN + 1) .. "/" .. t.pos.total) or ""
        txt = txt .. "  ·  |cffaaaaaa" .. (t.pos.seen and L["doğma noktası (tahmini)"] or L["en yakın doğma noktası"]) .. of .. "|r"
      end
      setArrow(a, distText(d, not t.pos.exact))
      showNav(t, a, txt .. ((dz and math.abs(dz) >= 3) and ("  ·  " .. (dz > 0 and L["yukarıda"] or L["aşağıda"])) or ""))
      setInfo(d, not t.pos.exact, t.pos, dz)
      drawMinimap(east, south, unit and FD.MarkOf(unit))
      return
    end
    setArrow(nil, L["başka bölgede"])
    showNav(t, nil, L["başka bölgede"])
    return
  end
  if onScreenAngle then
    setArrow(onScreenAngle, L["ekranda"])
    showNav(t, onScreenAngle, L["ekranda"])
  elseif unit then
    -- Seçili ama isim plakası yok: yön bilinemez, sadece uzaklık tahmini.
    -- Uzaklık ölçülemediyse uydurma bir sayı (varsayılan 35 yarda) gösterme.
    local d, known = estimateDistance(unit)
    if not known then d = nil end
    local why = call(UnitIsFriend, "player", unit) and L["plaka yok (Shift+V)"] or L["uzakta"]
    setArrow(nil, why)
    showNav(t, nil, (d and (distText(d, true) .. "  ·  ") or "") .. why)
    setInfo(d, true, nil, dz)
  else
    setArrow(nil, L["görüş dışında"])
  end
end

FD._UpdateTrack = updateTrack -- testler (simülatör) için

local function W_Inline(path, size) return F.W.Inline(path, size) end

local function updateButtonText()
  if not button.built then return end
  local t = FD.track
  if t then
    button.name:SetText(t.name)
    local u = t.kind == "unit" and unitFor(t.guid)
    local mark = u and FD.MarkOf(u)
    local st = t.kind == "vignette" and L["haritada işaretli (nadir)"] or (t.player and L["oyuncu"] or L["canlı"])
    if mark then st = st .. "  " .. W_Inline("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. mark, 12) end
    button.status:SetText(st)
    button.hint:SetText(mark and L["Tıkla: hedef al"] or L["Tıkla: hedef al ve işaretle"])
  elseif FD.query then
    button.name:SetText(FD.query .. "…")
    local deadOnly = false
    for _, c in ipairs(FD.found) do if c.main and c.dead then deadOnly = true end end
    button.status:SetText(deadOnly and L["sadece ölü bulundu, canlı bekleniyor"] or L["aranıyor…"])
    button.hint:SetText(L["Tıkla: bu harflerle hedef al (ölüyse almaz)"])
  end
end

-- Tarama sonucu: en iyi canlı adayı takip et, yeni çıkanı duyur.
function FD:Refresh()
  local list = scan()
  local best, trackDead
  local muted = self.muted
  if self.track then
    for _, c in ipairs(list) do
      if c.guid == self.track.guid then
        if c.dead then trackDead = true else best = c end
      end
    end
  end
  if not best and not (self.track and self.query and not trackDead and self.track.pos) then
    for _, c in ipairs(list) do
      if not c.dead and (c.main or not self.query) and not muted[c.guid] then best = c break end
    end
    if not best then
      for _, c in ipairs(list) do
        if not c.dead and c.watch and not muted[c.guid] then best = c break end
      end
    end
  end
  if not best and self.track and self.query and not trackDead and self.track.pos then
    -- Hedef görüş dışına çıktı: son bilinen yerine doğru ok göstermeye devam et.
    self.track.lost = true
    updateButtonText()
    F:Fire("FAL_FINDER_UPDATED")
    return
  end
  if not best and self.query then
    -- Görünürde yok: Questie veritabanında bu harflerle başlayan en yakın NPC
    local m = QDB.FindByName(self.queryLow)
    if m then
      best = { kind = "db", guid = "db:" .. m.id, name = m.name, npcID = m.id, pos = m.pos, main = true }
      if not (self.track and self.track.guid == best.guid) then
        F.Print(L["görünürde yok; Questie veritabanındaki en yakın yeri gösteriliyor:"] .. " |cffffcc33" .. m.name .. "|r")
      end
    end
  end
  if best then
    self.lastAlive = F.Now()
    local new = not self.track or self.track.guid ~= best.guid
    local pos = (not new and self.track.pos) or best.pos or nil
    self.track = { guid = best.guid, name = best.name, kind = best.kind, player = best.player, pos = pos,
      npcID = best.npcID or QDB.NpcID(best.guid), dbAt = not new and self.track.dbAt or nil,
      visited = not new and self.track.visited or nil }
    if new then alert(best) end
    if best.kind == "unit" or best.kind == "db" then
      setMacro(macroFor(best.name))
    elseif self.query then
      setMacro(macroFor(nil, self.query))
    end
    if not button:IsShown() then showButton(true) end
  else
    if self.track then self.track = nil end
    clearWaypoint()
    if self.query then setMacro(macroFor(nil, self.query)) end
    if not self.query and button:IsShown() then showButton(false) end
  end
  -- /tar ile başlayan arama: 90 sn boyunca canlı bulunmazsa kendiliğinden kapanır.
  if self.query and self.source == "tar" and F.Now() - (self.lastAlive or self.startedAt or 0) > 90 then
    self:Stop()
    return
  end
  updateButtonText()
  F:Fire("FAL_FINDER_UPDATED")
end

-- Hedef değişti: aranan isimse ve canlıysa işaretle, takip et, uyar.
function FD:OnTargetChanged(fromButton)
  if not self.query then return end
  if FD.Blocked() then return end
  if call(UnitExists, "target") and hostilePlayer("target") then return end
  if not call(UnitExists, "target") then return end
  local name = F.PlainName(readable(call(UnitName, "target")))
  if FD.Score(name, self.queryLow) == 0 then return end
  if call(UnitIsDeadOrGhost, "target") then
    if fromButton or F.Now() < markExpectUntil then
      F.Print(L["%s ölü; işaret konmadı. Canlı biri görününce haber vereceğim."]:format(name))
    end
    return
  end
  local guid = readable(call(UnitGUID, "target"))
  self.track = { guid = guid, name = name, kind = "unit", player = call(UnitIsPlayer, "target") == true, npcID = QDB.NpcID(guid) }
  alert({ guid = guid, name = name, kind = "unit" }, (fromButton or F.Now() < markExpectUntil) and "force" or nil)
  -- /tar ile hedef alındıysa işaret henüz yok: oyun kuralı gereği işaret sadece tıklamayla konur.
  if not fromButton and F.Get("finderMark") and FD.MarkOf("target") ~= FD.MainMark() and not self.markHintShown then
    self.markHintShown = true
    F.Print(L["İşaret koymak için Hedef bulucu butonuna tıkla veya tuşuna bas (oyun, işareti sadece senin tıklamanla koydurur)."])
  end
  self:Refresh()
end

-- Butona tıklandıktan sonra: işaret konamadıysa nedenini söyle.
function FD:CheckMarked()
  if not F.Get("finderMark") or not call(UnitExists, "target") or call(UnitIsDeadOrGhost, "target") then return end
  if FD.Score(F.PlainName(readable(call(UnitName, "target"))), self.queryLow or "") == 0 then return end
  if FD.MarkOf("target") ~= FD.MainMark() then
    F.Print(L["işaret konamadı (raid'de lider/yardımcı yetkisi gerekir); sadece sana görünen daire gösteriliyor."])
  end
  self:Refresh()
end

-- İsim plakaları ---------------------------------------------------------------------------------
-- Oyun eklentilere mobun / oyuncunun yerini vermez; yön ve uzaklık ekrandaki isim plakasından
-- hesaplanır. Dost oyuncu ve NPC plakaları varsayılan kapalı olduğu için arama sırasında açılır
-- (oyunun kendi ayarı, Shift+V ile aynı), arama bitince eski hâline döner. Savaşta değiştirilmez.
local PLATE_CVARS = { "nameplateShowFriends", "nameplateShowFriendlyNPCs", "nameplateShowEnemies" }
local getCVar = (type(C_CVar) == "table" and C_CVar.GetCVar) or GetCVar
local setCVar = (type(C_CVar) == "table" and C_CVar.SetCVar) or SetCVar
local platesPending

local function platesOn()
  if not F.Get("finderPlates") or type(getCVar) ~= "function" or type(setCVar) ~= "function" then return end
  if F.InCombat() then platesPending = "on" return end
  platesPending = nil
  F.db.finderPlateRestore = F.db.finderPlateRestore or {}
  local saved = F.db.finderPlateRestore
  for _, cv in ipairs(PLATE_CVARS) do
    local v = readable(call(getCVar, cv))
    if v ~= nil and v ~= "1" then
      if saved[cv] == nil then saved[cv] = v end
      pcall(setCVar, cv, "1")
    end
  end
end

local function platesRestore()
  local saved = F.db and F.db.finderPlateRestore
  if type(saved) ~= "table" or not next(saved) or type(setCVar) ~= "function" then return end
  if F.InCombat() then platesPending = "off" return end
  platesPending = nil
  for cv, v in pairs(saved) do pcall(setCVar, cv, v) end
  F.db.finderPlateRestore = nil
end
F:On("PLAYER_REGEN_ENABLED", function()
  if platesPending == "on" then platesOn() elseif platesPending == "off" then platesRestore() end
end)
F:On("FAL_LOGIN", function()
  if F.db and not F.db.finderPlatesOff then
    -- 3.3.1 plakaları açıyordu (yeşil isimler); artık varsayılan kapalı, eski ayarını geri ver.
    F.db.finderPlatesOff = true
    F.Set("finderPlates", false)
  end
  if not FD.query then platesRestore() end
end)

-- Arama başlat / durdur ------------------------------------------------------------------------------

function FD:Search(q, source)
  q = cleanQuery(q)
  if q == "" then self:Stop() return end
  if not button.built then buildButton() end
  self.query, self.queryLow, self.source = q, F.Lower(q), source
  self.startedAt, self.lastAlive = F.Now(), nil
  self.track = nil
  self.markHintShown = nil
  self.muted = {}
  platesOn()
  QDB.BuildIndex()
  clearWaypoint()
  wipe(alerted)
  setMacro(macroFor(nil, q))
  showButton(true)
  self:Refresh()
  if source ~= "tar" then F.Print(L["aranıyor:"] .. " |cffffcc33" .. q .. "|r  " .. L["(durdurmak için /bul)"]) end
end

function FD:Stop()
  self.query, self.queryLow, self.track = nil, nil, nil
  FD.found = {}
  hideIndicators()
  clearWaypoint()
  setMacro("")
  platesRestore()
  if button.built then button.info:SetText("") end
  showButton(false) -- izleme listesinde biri görünürse kendiliğinden yine açılır
  F:Fire("FAL_FINDER_UPDATED")
end

-- X / sağ tık: aramayı bitir; şu an uyarılan kişi (izleme listesinden) bir daha bu oturumda
-- açılmasın. Başka biri görünürse yine uyarır.
function FD:Dismiss()
  if self.track and self.track.guid then self.muted[self.track.guid] = true end
  self:Stop()
end

-- Hedef sekmesindeki "Ara" butonu: tıklayınca aramayı başlatır VE (savaş dışında) aynı tıkla
-- hedef alıp işaretler. getText: aranacak metni veren fonksiyon.
function FD.CreateSearchButton(parent, label, width, height, getText)
  local W, C = F.W, F.W.C
  local b = CreateFrame("Button", nil, parent, FD.ACTION_TEMPLATE .. ", BackdropTemplate")
  b:SetSize(width, height)
  if b.SetBackdrop then
    b:SetBackdrop({ bgFile = W.WHITE, edgeFile = W.WHITE, edgeSize = 1 })
    b:SetBackdropColor(0.12, 0.12, 0.15, 1)
    b:SetBackdropBorderColor(C.edgeSoft[1], C.edgeSoft[2], C.edgeSoft[3], 1)
  end
  b.label = W.Text(b, label, 12, C.text, "CENTER")
  b.label:SetPoint("CENTER")
  local hl = W.Solid(b, { 1, 0.82, 0.25, 0.12 }, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 1, -1)
  hl:SetPoint("BOTTOMRIGHT", -1, 1)
  b:RegisterForClicks("LeftButtonUp")
  b:SetAttribute("useOnKeyDown", false)
  b:SetScript("PreClick", function(self)
    if F.InCombat() then return end
    local q = cleanQuery(getText() or "")
    if q == "" or FD.Blocked() then
      self:SetAttribute("type1", nil)
      return
    end
    self:SetAttribute("type1", "macro")
    self:SetAttribute("macrotext1", macroFor(nil, q, true)) -- eski aramanın diğer eşleşmeleri işaretlenmesin
  end)
  b:SetScript("PostClick", function()
    W.Sound()
    local q = cleanQuery(getText() or "")
    if q == "" then return end
    FD:Search(q, "manual")
    markExpectUntil = F.Now() + 1.5
    F.After(0.05, function() FD:OnTargetChanged(true) end)
    F.After(0.4, function() FD:CheckMarked() end)
  end)
  b:SetScript("OnEnter", function(self)
    W.Tip(self, L["Ara"], L["Tek tıkla: arar, yakındaysa hedef alır ve işaretler (ölüyse almaz)."])
  end)
  b:SetScript("OnLeave", W.HideTip)
  return b
end

-- Tanı: "/bul test". Yön okunun her adımını sohbete yazar; hangi adımın çalışmadığını gösterir.
function FD:Diagnose()
  local out = {}
  local function line(k, v) out[#out + 1] = "|cffffcc33" .. k .. "|r " .. tostring(v) end
  local facing = readable(call(GetPlayerFacing))
  line("facing:", facing)
  local mapID, px, py, w, h = playerSpot()
  line("map:", mapID and ("%s  x=%.4f y=%.4f  size=%.0fx%.0f"):format(mapID, px, py, w, h) or "YOK")
  if not mapID then
    local m = call(C_Map.GetBestMapForUnit, "player")
    local pos = m and call(C_Map.GetPlayerMapPosition, m, "player")
    line("  bestMap / pos / size:", tostring(m) .. " / " .. tostring(pos and "var" or "yok") .. " / " .. tostring(m and mapYards(m)))
  end
  local t = self.track
  line("query / track:", tostring(self.query) .. " / " .. (t and (t.name .. " (" .. t.kind .. ")") or "yok"))
  local unit = t and t.kind == "unit" and unitFor(t.guid) or (call(UnitExists, "target") and "target") or nil
  line("unit:", unit or "yok")
  if unit then
    local plate = plateFor(unit)
    line("plate:", plate and (plateOnScreen(plate) and "ekranda" or "var ama ekranda değil") or "YOK")
    local okP, plates = pcall(C_NamePlate.GetNamePlates)
    local nTok = 0
    for _ in pairs(plateTokens) do nTok = nTok + 1 end
    line("nameplates (olay / GetNamePlates):", nTok .. " / " .. (okP and type(plates) == "table" and #plates or "?"))
    line("plate forbidden:", plate and plate.IsForbidden and tostring(plate:IsForbidden()) or "-")
    local d, known = estimateDistance(unit)
    line("measured distance:", tostring(d) .. (known and " (ölçüldü)" or " (ölçülemedi)"))
    if plateOnScreen(plate) then
      local a, bearing = screenDirection(plate)
      line("screen angle / bearing:", tostring(a) .. " / " .. tostring(bearing))
      local d = estimateDistance(unit)
      line("distance:", d)
      local pos = bearing and estimatePos(unit, bearing, t and t.npcID)
      line("estimate:", pos and ("%.4f, %.4f"):format(pos.x, pos.y) or "YOK")
    end
    line("height diff:", tostring(heightDiff(unit)))
  end
  if t and t.pos then
    local a, d = relTo(t.pos)
    line("saved pos / angle / dist:", ("%.4f, %.4f"):format(t.pos.x, t.pos.y) .. " / " .. tostring(a) .. " / " .. tostring(d))
  end
  line("questie db:", QDB.Available() and ("var, dizin " .. (QDB.index and #QDB.index or (QDB.building and "kuruluyor" or "yok"))) or "YOK (Forever QuestieDB yüklü değil)")
  if t and t.npcID then
    line("npc id / spawns:", t.npcID .. " / " .. #QDB.Spawns(t.npcID))
  end
  line("blocked:", tostring(FD.Blocked()))
  line("arrow setting / nav shown:", tostring(F.Get("finderArrow")) .. " / " .. tostring(nav:IsShown()))
  local errs = 0
  for _, e in ipairs(F.errors or {}) do
    if e:find("finder", 1, true) then errs = errs + 1 out[#out + 1] = "|cffff5544" .. e .. "|r" end
  end
  if errs == 0 then line("errors:", "yok") end
  F.Print("Igigal finder test:")
  for _, l in ipairs(out) do
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("  " .. F.ChatSafe(l)) end
  end
end

-- İzleme listesi (kalıcı): görününce her zaman uyar.
function FD:WatchClear()
  if not F.db then return end
  wipe(F.db.finderWatch)
  if not self.query then self:Stop() end
  F:Fire("FAL_FINDER_UPDATED")
end

function FD:Watch(name, remove)
  name = cleanQuery(name)
  if name == "" or not F.db then return end
  local list = F.db.finderWatch
  for i = #list, 1, -1 do
    if F.Lower(list[i]) == F.Lower(name) then table.remove(list, i) end
  end
  if not remove then list[#list + 1] = name end
  if not button.built then buildButton() end
  if remove and #list == 0 and not self.query then self:Stop() end
  F:Fire("FAL_FINDER_UPDATED")
end

-- Oyunun /tar komutunu izle --------------------------------------------------------------------------
-- Sohbet kutusuna yazılan güvenli komutlar (/tar dahil) çalıştıktan sonra oyun satırı geçmişe ekler
-- (AddHistoryLine). Eklenti o satırı okur; komutu değiştirmez, engellemez, yeniden çalıştırmaz.
local TARGET_CMDS = {}
local function buildCommands()
  for _, base in ipairs({ "SLASH_TARGET", "SLASH_TARGET_EXACT" }) do
    for i = 1, 12 do
      local c = readable(_G[base .. i])
      if type(c) == "string" then TARGET_CMDS[F.Lower(c)] = true end
    end
  end
  TARGET_CMDS["/tar"], TARGET_CMDS["/target"], TARGET_CMDS["/targetexact"] = true, true, true
end

local function onHistory(_, text)
  if not F.Get("finderHookTar") or type(text) ~= "string" then return end
  local cmd, rest = text:match("^%s*(/%S+)%s*(.*)$")
  if not cmd or not TARGET_CMDS[F.Lower(cmd)] then return end
  local q = cleanQuery(rest)
  if q == "" then return end
  F.After(0.05, function()
    FD:Search(q, "tar")
    if call(UnitExists, "target") and FD.Score(F.PlainName(readable(call(UnitName, "target"))), FD.queryLow) > 0 then
      markExpectUntil = F.Now() + 1.5
      FD:OnTargetChanged(false)
    else
      F.Print(L["'%s' yakında bulunamadı; görününce haber vereceğim."]:format(q))
    end
  end)
end

F:On("FAL_LOGIN", function()
  buildCommands()
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local box = _G["ChatFrame" .. i .. "EditBox"]
    if box and type(box.AddHistoryLine) == "function" then
      hooksecurefunc(box, "AddHistoryLine", onHistory)
    end
  end
  if not button.built then buildButton() end
  local p = F.db.pos and F.db.pos.finder
  if not F.InCombat() then
    button:ClearAllPoints()
    if type(p) == "table" and p[1] then
      button:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
    else
      button:SetPoint("TOP", UIParent, "TOP", 0, -140)
    end
    FD:ApplyScale()
    if #(F.db.finderWatch or {}) > 0 then showButton(false) end
  end
end)


-- Zamanlayıcı ve olaylar ---------------------------------------------------------------------------

local ticker = CreateFrame("Frame")
local tArrow, tScan = 0, 0
ticker:SetScript("OnUpdate", function(_, dt)
  if not FD.query and not (F.db and #(F.db.finderWatch or {}) > 0) then return end
  local blocked = FD.Blocked()
  if blocked then
    -- Savaşta / PvP alanında: hiçbir şey hesaplanmaz, sadece durum yazılır.
    if button.built and FD.query then
      button.arrow:Hide()
      button.dist:SetText("")
      button.status:SetText("|cffff9955" .. blocked .. "|r")
    end
    hideIndicators()
    return
  end
  tArrow, tScan = tArrow + dt, tScan + dt
  if tArrow >= 0.08 then
    tArrow = 0
    local ok, err = pcall(updateTrack)
    if not ok then F.LogError("finder arrow", err) end
  end
  if tScan >= 0.5 then
    tScan = 0
    local ok, err = pcall(FD.Refresh, FD)
    if not ok then F.LogError("finder scan", err) end
  end
end)

local function quick() tScan = 1 end
F:On("NAME_PLATE_UNIT_ADDED", quick)
F:On("NAME_PLATE_UNIT_REMOVED", quick)
F:On("RAID_TARGET_UPDATE", function() if FD.query then F:Fire("FAL_FINDER_UPDATED") end end)
F:On("UPDATE_MOUSEOVER_UNIT", quick)
F:On("VIGNETTE_MINIMAP_UPDATED", quick)
F:On("VIGNETTES_UPDATED", quick)
F:On("PLAYER_TARGET_CHANGED", function()
  if FD.query then
    local ok, err = pcall(FD.OnTargetChanged, FD, false)
    if not ok then F.LogError("finder target", err) end
  end
end)
F:On("FAL_SETTING", function(key)
  if key == "finderScale" then FD:ApplyScale() end
end)
