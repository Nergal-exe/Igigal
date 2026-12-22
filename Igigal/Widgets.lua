-- Arayüz yapı taşları: renkler, yazı tipleri, ipucu, butonlar, kaydırmalı liste, ayar kutuları.
-- Türkçe (ı ş ğ İ), Almanca, Fransızca ve Rusça harfler için eklentiyle gelen Carlito yazı tipi.
local F = Igigal
local W = {}
F.W = W

W.C = {
  bg = { 0.055, 0.06, 0.075, 0.96 },
  panel = { 0.085, 0.09, 0.115, 1 },
  row = { 1, 1, 1, 0.035 },
  rowAlt = { 1, 1, 1, 0.0 },
  edge = { 0.32, 0.27, 0.16, 1 },
  edgeSoft = { 0.18, 0.17, 0.15, 1 },
  gold = { 1, 0.82, 0.25 },
  blue = { 0.35, 0.75, 1 },
  green = { 0.35, 0.9, 0.45 },
  red = { 1, 0.35, 0.3 },
  text = { 0.93, 0.93, 0.95 },
  dim = { 0.58, 0.58, 0.62 },
  need = { 1, 0.4, 0.3 },
  greed = { 1, 0.82, 0.25 },
  de = { 0.75, 0.55, 1 },
  pass = { 0.55, 0.55, 0.58 },
}
local C = W.C
W.WHITE = "Interface\\Buttons\\WHITE8X8"
W.FONT = "Interface\\AddOns\\Igigal\\Fonts\\Carlito-Regular.ttf"
W.FONT_BOLD = "Interface\\AddOns\\Igigal\\Fonts\\Carlito-Bold.ttf"
W.FONT_FALLBACK = "Fonts\\ARIALN.TTF"

W.ICON = {
  need = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
  greed = "Interface\\Buttons\\UI-GroupLoot-Coin-Up",
  de = "Interface\\Buttons\\UI-GroupLoot-DE-Up",
  pass = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
  question = "Interface\\Icons\\INV_Misc_QuestionMark",
  fish = "Interface\\Icons\\INV_Misc_Fish_02",
  pole = "Interface\\Icons\\Trade_Fishing",
  logo = "Interface\\AddOns\\Igigal\\Media\\Logo",        -- Igigal logosu (yazılı)
  medallion = "Interface\\AddOns\\Igigal\\Media\\Medallion", -- küçük yerler için yuvarlak hâli
  chest = "Interface\\Icons\\INV_Box_02",
  craft = "Interface\\Icons\\Trade_BlackSmithing",
  target = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_2",
  arrow = "Interface\\Minimap\\MinimapArrow",
  coin = "Interface\\MoneyFrame\\UI-GoldIcon",
}

function W.Inline(path, size)
  size = size or 14
  return ("|T%s:%d:%d:0:0|t"):format(path, size, size)
end

-- Oyunun kendi yazı tiplerinde (FRIZQT, ARIALN) ğ ş ı İ gibi harfler yok ve kutucuk/bozuk
-- görünür. Bu yüzden eklenti kendi yazı tipini getirir: Carlito (SIL OFL lisanslı, ücretsiz),
-- tüm Türkçe harfleri içerir. 14 punto ve üstü başlıklar kalın yazılır.
-- Yazı tipi dosyası yoksa (kurulum eksikse) oyunun yazı tipine düşer.
-- Carlito Türkçe, İngilizce, Almanca, Fransızca ve Rusça harflerin hepsini içerir.
-- Çince için Carlito yetmez: oyunun Çince yazı tipleri denenir (Çince istemcide kesin var).
local CJK_FONTS = { "Fonts\\ARHei.ttf", "Fonts\\ARKai_T.ttf", "Fonts\\bHEI00M.ttf", "Fonts\\bLEI00D.ttf" }
local fonts = {}
local function trySet(f, file, size, flags)
  if not file then return false end
  local ok, set = pcall(f.SetFont, f, file, size, flags or "")
  if not ok or set == false then return false end
  local got = f:GetFont()
  return got ~= nil
end
function W.Font(size, flags, bold)
  if bold == nil then bold = size >= 14 end
  local key = size .. (flags or "") .. (bold and "b" or "") .. (F.LANG or "")
  if fonts[key] then return fonts[key] end
  local f = CreateFont("IgigalFont" .. key:gsub("%W", ""))
  local list
  if F.LANG == "zh" then
    list = { CJK_FONTS[1], CJK_FONTS[2], CJK_FONTS[3], CJK_FONTS[4], STANDARD_TEXT_FONT }
  else
    list = { bold and W.FONT_BOLD or W.FONT, W.FONT, W.FONT_FALLBACK }
  end
  for _, file in ipairs(list) do
    if trySet(f, file, size, flags) then break end
  end
  f:SetShadowOffset(1, -1)
  f:SetShadowColor(0, 0, 0, 0.8)
  fonts[key] = f
  return f
end

-- Kendi ipucu penceremiz: oyunun ipucu (GameTooltip) Türkçe harfleri gösteremediği için ayrı
-- bir ipucu kullanılır ve satırları bizim yazı tipimizle yazılır. Diğer eklentilerin ipucuna
-- dokunulmaz.
local tip = CreateFrame("GameTooltip", "IgigalTooltip", UIParent, "GameTooltipTemplate")
tip:SetFrameStrata("TOOLTIP")
W.Tooltip = tip
local function tipFonts(self)
  local name = self:GetName()
  for i = 1, (self:NumLines() or 0) do
    local l, r = _G[name .. "TextLeft" .. i], _G[name .. "TextRight" .. i]
    local font = W.Font(i == 1 and 14 or 12, nil, i == 1)
    if l then l:SetFontObject(font) end
    if r then r:SetFontObject(W.Font(12, nil, false)) end
  end
end
hooksecurefunc(tip, "Show", function(self)
  if self.fixing then return end
  self.fixing = true
  tipFonts(self)
  pcall(self.Show, self) -- boyutu yeni yazı tipine göre yeniden hesapla
  self.fixing = nil
end)
local GameTooltip = tip

function W.Text(parent, text, size, color, justify, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFontObject(W.Font(size or 13))
  fs:SetText(text or "")
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  local c = color or C.text
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  return fs
end

function W.Solid(parent, color, layer)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND")
  t:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
  return t
end

function W.Panel(kind, parent, name, fill, edge)
  local f = CreateFrame(kind or "Frame", name, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = W.WHITE, edgeFile = W.WHITE, edgeSize = 1 })
    local b, e = fill or C.bg, edge or C.edge
    f:SetBackdropColor(b[1], b[2], b[3], b[4] or 1)
    f:SetBackdropBorderColor(e[1], e[2], e[3], e[4] or 1)
  end
  return f
end

function W.Sound()
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
    pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  end
end

-- Basit ipucu
function W.Tip(owner, title, ...)
  if not GameTooltip then return end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(title, C.gold[1], C.gold[2], C.gold[3])
  for i = 1, select("#", ...) do
    local line = select(i, ...)
    if line then GameTooltip:AddLine(line, 0.9, 0.9, 0.9, true) end
  end
  GameTooltip:Show()
end

function W.ItemTip(owner, link)
  if not GameTooltip or type(link) ~= "string" then return end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  pcall(GameTooltip.SetHyperlink, GameTooltip, link)
  GameTooltip:Show()
end

function W.HideTip()
  if GameTooltip then GameTooltip:Hide() end
end

-- Shift+tık: eşyayı sohbet kutusuna link olarak ekle (sadece kutuya yazar, göndermez).
function W.ItemClick(link)
  if type(link) ~= "string" then return end
  if IsModifiedClick and IsModifiedClick("CHATLINK") then
    if ChatEdit_InsertLink then pcall(ChatEdit_InsertLink, link) end
  elseif IsModifiedClick and IsModifiedClick("DRESSUP") then
    if DressUpItemLink then pcall(DressUpItemLink, link) end
  end
end

-- Düz buton
function W.Button(parent, text, width, height, onClick, tipTitle, tipText)
  local b = W.Panel("Button", parent, nil, { 0.12, 0.12, 0.15, 1 }, C.edgeSoft)
  b:SetSize(width or 80, height or 22)
  b.label = W.Text(b, text, 12, C.text, "CENTER")
  b.label:SetPoint("CENTER", 0, 0)
  local hl = W.Solid(b, { 1, 0.82, 0.25, 0.12 }, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 1, -1)
  hl:SetPoint("BOTTOMRIGHT", -1, 1)
  b:SetScript("OnClick", function(self, button)
    W.Sound()
    if onClick then onClick(self, button) end
  end)
  if tipTitle then
    b:SetScript("OnEnter", function(self) W.Tip(self, tipTitle, tipText) end)
    b:SetScript("OnLeave", W.HideTip)
  end
  function b:SetActive(on)
    local e = on and C.gold or C.edgeSoft
    self:SetBackdropBorderColor(e[1], e[2], e[3], 1)
    local t = on and C.gold or C.text
    self.label:SetTextColor(t[1], t[2], t[3])
  end
  return b
end

-- Simge butonu
function W.IconButton(parent, texture, size, onClick, tipTitle, tipText)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexture(texture)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b:SetScript("OnClick", function(self, button)
    W.Sound()
    if onClick then onClick(self, button) end
  end)
  if tipTitle then
    b:SetScript("OnEnter", function(self) W.Tip(self, tipTitle, tipText) end)
    b:SetScript("OnLeave", W.HideTip)
  end
  return b
end

-- Kapat (X)
function W.Close(parent, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(22, 22)
  b.label = W.Text(b, "×", 20, C.dim, "CENTER")
  b.label:SetPoint("CENTER", 0, 1)
  b:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 0.4, 0.35) end)
  b:SetScript("OnLeave", function(self) self.label:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
  b:SetScript("OnClick", function() W.Sound() onClick() end)
  return b
end

-- Sürüklenebilir pencere; konumu IgigalDB.pos[key] içinde saklanır.
function W.Movable(frame, key, handle)
  handle = handle or frame
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  handle:EnableMouse(true)
  handle:RegisterForDrag("LeftButton")
  handle:SetScript("OnDragStart", function()
    if F.Get("locked") then return end
    frame:StartMoving()
  end)
  handle:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    local point, _, rel, x, y = frame:GetPoint(1)
    if type(F.db) == "table" then
      F.db.pos = F.db.pos or {}
      F.db.pos[key] = { point, rel, x, y }
    end
  end)
end

function W.RestorePos(frame, key, point, rel, x, y)
  frame:ClearAllPoints()
  local p = type(F.db) == "table" and type(F.db.pos) == "table" and F.db.pos[key]
  if type(p) == "table" and p[1] then
    frame:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
  else
    frame:SetPoint(point, UIParent, rel, x, y)
  end
end

-- Kaydırmalı liste ----------------------------------------------------------------------------
-- Sadece görünen satırlar kadar çerçeve oluşturur. build(row) bir kez, fill(row, data, index)
-- her yenilemede çağrılır. Fare tekerleği ve ince kaydırma çubuğu.
function W.List(parent, rowHeight, build, fill)
  local l = CreateFrame("Frame", nil, parent)
  l.rowHeight, l.rows, l.data, l.offset = rowHeight, {}, {}, 0
  l:EnableMouseWheel(true)

  l.track = W.Solid(l, { 1, 1, 1, 0.05 }, "ARTWORK")
  l.track:SetWidth(3)
  l.track:SetPoint("TOPRIGHT", 0, 0)
  l.track:SetPoint("BOTTOMRIGHT", 0, 0)
  l.thumb = W.Solid(l, { C.gold[1], C.gold[2], C.gold[3], 0.55 }, "OVERLAY")
  l.thumb:SetWidth(3)

  l.empty = W.Text(l, "", 12, C.dim, "CENTER")
  l.empty:SetPoint("TOP", 0, -20)
  l.empty:SetWidth(260)
  l.empty:SetWordWrap(true)

  function l:Visible()
    return math.max(1, math.floor((self:GetHeight() or 0) / self.rowHeight))
  end

  function l:Refresh()
    local n = self:Visible()
    local max = math.max(0, #self.data - n)
    if self.offset > max then self.offset = max end
    if self.offset < 0 then self.offset = 0 end
    for i = 1, n do
      local row = self.rows[i]
      if not row then
        row = CreateFrame("Button", nil, self)
        row:SetHeight(self.rowHeight)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * self.rowHeight)
        row:SetPoint("RIGHT", self, "RIGHT", -6, 0)
        row.bg = W.Solid(row, (i % 2 == 0) and C.rowAlt or C.row, "BACKGROUND")
        row.bg:SetAllPoints()
        local hl = W.Solid(row, { 1, 0.82, 0.25, 0.08 }, "HIGHLIGHT")
        hl:SetAllPoints()
        build(row)
        self.rows[i] = row
      end
      local d = self.data[self.offset + i]
      if d then
        row.data = d
        fill(row, d, self.offset + i)
        row:Show()
      else
        row.data = nil
        row:Hide()
      end
    end
    for i = n + 1, #self.rows do self.rows[i]:Hide() end
    -- kaydırma çubuğu
    if #self.data > n then
      local h = self:GetHeight()
      local th = math.max(16, h * n / #self.data)
      self.thumb:SetHeight(th)
      self.thumb:ClearAllPoints()
      self.thumb:SetPoint("TOPRIGHT", 0, -((h - th) * self.offset / max))
      self.thumb:Show()
      self.track:Show()
    else
      self.thumb:Hide()
      self.track:Hide()
    end
    self.empty:SetShown(#self.data == 0)
  end

  function l:SetData(data)
    self.data = data or {}
    self:Refresh()
  end

  l:SetScript("OnMouseWheel", function(self, delta)
    self.offset = self.offset - delta * (IsShiftKeyDown and IsShiftKeyDown() and 5 or 2)
    self:Refresh()
  end)
  l:SetScript("OnSizeChanged", function(self) self:Refresh() end)
  return l
end

-- Ayar kutuları -------------------------------------------------------------------------------

-- Açık/kapalı kutusu
function W.Check(parent, label, key, desc, onChange)
  local f = CreateFrame("Button", nil, parent)
  f:SetHeight(desc and 34 or 22)
  f.box = W.Panel("Frame", f, nil, { 0.1, 0.1, 0.12, 1 }, C.edgeSoft)
  f.box:SetSize(16, 16)
  f.box:SetPoint("TOPLEFT", 0, -3)
  f.mark = W.Solid(f.box, C.gold, "OVERLAY")
  f.mark:SetPoint("TOPLEFT", 3, -3)
  f.mark:SetPoint("BOTTOMRIGHT", -3, 3)
  f.label = W.Text(f, label, 13, C.text)
  f.label:SetPoint("TOPLEFT", f.box, "TOPRIGHT", 8, 0)
  if desc then
    f.desc = W.Text(f, desc, 11, C.dim)
    f.desc:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -2)
  end
  function f:Refresh() self.mark:SetShown(F.Get(key) and true or false) end
  f:SetScript("OnClick", function(self)
    W.Sound()
    F.Set(key, not F.Get(key))
    self:Refresh()
    if onChange then onChange(F.Get(key)) end
  end)
  f:Refresh()
  return f
end

-- Seçenekler arasında dolaşan buton: options = { {değer, "yazı"}, ... }
function W.Cycle(parent, label, key, options, desc, width)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(desc and 36 or 24)
  f.label = W.Text(f, label, 13, C.text)
  f.label:SetPoint("TOPLEFT", 0, -4)
  f.label:SetPoint("RIGHT", f, "RIGHT", -(width or 130) - 8, 0)
  if desc then
    f.desc = W.Text(f, desc, 11, C.dim)
    f.desc:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -3)
    f.desc:SetPoint("RIGHT", f, "RIGHT", -(width or 130) - 8, 0)
  end
  f.button = W.Button(f, "", width or 130, 20, function(_, button)
    local cur, idx = F.Get(key), 1
    for i, o in ipairs(options) do
      if o[1] == cur then idx = i end
    end
    idx = idx + (button == "RightButton" and -1 or 1)
    if idx > #options then idx = 1 elseif idx < 1 then idx = #options end
    F.Set(key, options[idx][1])
    f:Refresh()
  end)
  f.button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f.button:SetPoint("TOPRIGHT", 0, -2)
  function f:Refresh()
    -- Kayıtlı değer seçeneklerde yoksa (eski kayıt / ilk açılış) ilk seçenek gösterilir.
    local cur = F.Get(key)
    local text = options[1] and options[1][2] or ""
    for _, o in ipairs(options) do
      if o[1] == cur then text = o[2] end
    end
    self.button.label:SetText(text)
  end
  f:Refresh()
  return f
end

-- Sayı ayarı: [-] değer [+]
function W.Stepper(parent, label, key, min, max, step, fmt, desc)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(desc and 36 or 24)
  f.label = W.Text(f, label, 13, C.text)
  f.label:SetPoint("TOPLEFT", 0, -4)
  f.label:SetPoint("RIGHT", f, "RIGHT", -132, 0)
  if desc then
    f.desc = W.Text(f, desc, 11, C.dim)
    f.desc:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -3)
    f.desc:SetPoint("RIGHT", f, "RIGHT", -132, 0)
  end
  local function set(delta)
    local v = (tonumber(F.Get(key)) or min) + delta
    v = math.floor(v / step + 0.5) * step
    v = math.max(min, math.min(max, v))
    F.Set(key, v)
    f:Refresh()
  end
  f.plus = W.Button(f, "+", 22, 20, function() set(step) end)
  f.plus:SetPoint("TOPRIGHT", 0, -2)
  f.value = W.Text(f, "", 13, C.gold, "CENTER")
  f.value:SetWidth(70)
  f.value:SetPoint("RIGHT", f.plus, "LEFT", -4, 0)
  f.minus = W.Button(f, "-", 22, 20, function() set(-step) end)
  f.minus:SetPoint("RIGHT", f.value, "LEFT", -4, 0)
  function f:Refresh()
    local v = tonumber(F.Get(key)) or min
    self.value:SetText(fmt and fmt(v) or tostring(v))
  end
  f:Refresh()
  return f
end

-- Bölüm başlığı
function W.Header(parent, text)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(24)
  f.text = W.Text(f, text, 14, C.gold)
  f.text:SetPoint("BOTTOMLEFT", 0, 4)
  f.line = W.Solid(f, { C.gold[1], C.gold[2], C.gold[3], 0.25 }, "ARTWORK")
  f.line:SetHeight(1)
  f.line:SetPoint("BOTTOMLEFT", 0, 0)
  f.line:SetPoint("BOTTOMRIGHT", 0, 0)
  return f
end

-- Zar türü yazısı (renkli, simgeli)
function W.KindText(kind, roll)
  local L = F.L
  local names = { need = "Need", greed = "Greed", de = "DE", pass = L["Pas"], waiting = L["Bekliyor…"] }
  local col = C[kind] or C.dim
  local hex = ("|cff%02x%02x%02x"):format(col[1] * 255, col[2] * 255, col[3] * 255)
  local icon = W.ICON[kind] and W.Inline(W.ICON[kind], 14) .. " " or ""
  if kind == "waiting" then return "|cff777777" .. names.waiting .. "|r" end
  return icon .. hex .. (names[kind] or kind) .. "|r" .. (roll and ("  |cffffffff" .. roll .. "|r") or "")
end

-- Yazı kutusu (arama vb.). onChange(text) her değişimde, onEnter(text) Enter'da.
function W.EditBox(parent, hint, onChange, onEnter)
  local box = CreateFrame("EditBox", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  if box.SetBackdrop then
    box:SetBackdrop({ bgFile = W.WHITE, edgeFile = W.WHITE, edgeSize = 1 })
    box:SetBackdropColor(0.04, 0.04, 0.05, 1)
    box:SetBackdropBorderColor(C.edgeSoft[1], C.edgeSoft[2], C.edgeSoft[3], 1)
  end
  box:SetHeight(22)
  box:SetFontObject(W.Font(12))
  box:SetTextInsets(6, 6, 0, 0)
  box:SetAutoFocus(false)
  box:SetMaxLetters(60)
  box.hint = W.Text(box, hint or "", 12, C.dim)
  box.hint:SetPoint("LEFT", 7, 0)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    if onEnter then onEnter(self:GetText() or "") end
  end)
  box:SetScript("OnTextChanged", function(self)
    local text = self:GetText() or ""
    self.hint:SetShown(text == "")
    if onChange then onChange(text) end
  end)
  box:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 1) end)
  box:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(C.edgeSoft[1], C.edgeSoft[2], C.edgeSoft[3], 1) end)
  return box
end

-- Küçük seçenek butonu: tıkla -> sıradaki seçenek (sağ tık geri).
-- options = { {değer, "yazı"}, ... }; prefix: "Sırala: " gibi.
function W.Chooser(parent, width, key, options, prefix, tipTitle, tipText)
  local b = W.Button(parent, "", width, 20, function(self, button)
    local cur, idx = F.Get(key), 1
    for i, o in ipairs(options) do if o[1] == cur then idx = i end end
    idx = idx + (button == "RightButton" and -1 or 1)
    if idx > #options then idx = 1 elseif idx < 1 then idx = #options end
    F.Set(key, options[idx][1])
    self:Refresh()
  end, tipTitle, tipText)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.options = options
  function b:Refresh()
    local cur, found = F.Get(key), false
    for _, o in ipairs(self.options) do
      if o[1] == cur then self.label:SetText((prefix or "") .. o[2]) found = true end
    end
    if not found and self.options[1] then
      cur = self.options[1][1]
      F.Set(key, cur)
      self.label:SetText((prefix or "") .. self.options[1][2])
    end
    self:SetActive(cur ~= self.options[1][1])
  end
  b:Refresh()
  return b
end

-- Ses çal (oyunun ses kütüphanesinden).
function W.Alert(kind)
  if type(PlaySound) ~= "function" or not SOUNDKIT then return end
  local kit = kind == "found" and (SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK)
    or kind == "epic" and (SOUNDKIT.UI_EPICLOOT_TOAST or SOUNDKIT.RAID_WARNING)
    or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
  if kit then pcall(PlaySound, kit, "Master") end
end
