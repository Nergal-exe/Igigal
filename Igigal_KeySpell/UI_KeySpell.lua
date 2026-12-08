-- KeySpell penceresi: ekranda gerçek klavyene benzeyen bir klavye.
local F = Igigal
local W = F.W
local C = W.C
local L = F.L
local K = F.KeySpell
local call, readable = F.call, F.readable

local U, G = 44, 4          -- tuş boyu ve aralık
local S = U + G             -- bir birim
local PAD = 12
local TOP = 82              -- klavyenin başladığı yükseklik

local win, board, keysFrame, overlay, status, layerText, unassignedPanel
local buttons = {}           -- bütün tuş düğmeleri
local byName = {}            -- WoW tuş adı -> düğme(ler)
local locked = { shift = false, ctrl = false, alt = false } -- tıklayarak kilitlenen değiştiriciler
local selected               -- seçilmiş (taşınacak) tuş düğmesi
local pending                -- Atanmamış panelinden seçilen yetenek
local calibrating, calibTarget

local PINK = { 1, 0.3, 0.85 }
local BLUE = { 0.3, 0.6, 1 }

-- Şu anki katman: kilitli ya da basılı tutulan değiştiriciler
local function layer()
  return {
    shift = locked.shift or (IsShiftKeyDown and IsShiftKeyDown()) or false,
    ctrl = locked.ctrl or (IsControlKeyDown and IsControlKeyDown()) or false,
    alt = locked.alt or (IsAltKeyDown and IsAltKeyDown()) or false,
  }
end

local function fullKey(b) return K.Prefix(layer()) .. b.wow end

local function setStatus(text, color)
  if not status then return end
  status:SetText(text or "")
  local c = color or C.dim
  status:SetTextColor(c[1], c[2], c[3])
end

-- Tuş tanımları ----------------------------------------------------------------------------------

-- WoW tuş adı: kalibre edilmişse o, değilse düzenin verdiği
local function layoutKey(r, c)
  local db = K.DB()
  local layout = K.LAYOUT_BY_ID[db.layout] or K.LAYOUTS[1]
  local label, name = K.KeyAt(layout, r, c)
  if not label then return nil end
  local cal = db.calib[layout.id] and db.calib[layout.id][r .. ":" .. c]
  return label, cal or name
end

-- { id, wow, label, x, y, w, h, mod, pos }
local function definitions()
  local defs = {}
  local function add(d) defs[#defs + 1] = d end
  local function key(wow, label, x, y, w, h) add({ wow = wow, label = label, x = x, y = y, w = w or 1, h = h or 1 }) end
  -- İşlev satırı
  key("ESCAPE", "Esc", 0, 0)
  for i = 1, 12 do
    local x = 2 + (i - 1) + math.floor((i - 1) / 4) * 0.5
    key("F" .. i, "F" .. i, x, 0)
  end
  -- Düzene bağlı satırlar
  local y1, y2, y3, y4, y5 = 1.25, 2.25, 3.25, 4.25, 5.25
  local function pos(r, c, x, y)
    local label, wow = layoutKey(r, c)
    if label then add({ wow = wow, label = label, x = x, y = y, w = 1, h = 1, pos = r .. ":" .. c }) end
  end
  for c = 1, 13 do pos(1, c, c - 1, y1) end
  key("BACKSPACE", L["Bksp"], 13, y1, 2)
  key("TAB", "Tab", 0, y2, 1.5)
  for c = 1, 12 do pos(2, c, 1.5 + (c - 1), y2) end
  key("ENTER", "Enter", 13.5, y2, 1.5, 2)
  key("CAPSLOCK", "Caps", 0, y3, 1.5)
  for c = 1, 12 do pos(3, c, 1.5 + (c - 1), y3) end
  local db = K.DB()
  local layout = K.LAYOUT_BY_ID[db.layout] or K.LAYOUTS[1]
  local hasIntl = layout.r4[1] and true or false
  add({ wow = "LSHIFT", label = "Shift", x = 0, y = y4, w = hasIntl and 1.25 or 2.25, h = 1, mod = "shift" })
  for c = 1, 11 do
    if c > 1 or hasIntl then pos(4, c, 1.25 + (c - 1), y4) end
  end
  add({ wow = "RSHIFT", label = "Shift", x = 12.25, y = y4, w = 2.75, h = 1, mod = "shift" })
  add({ wow = "LCTRL", label = "Ctrl", x = 0, y = y5, w = 1.5, h = 1, mod = "ctrl" })
  add({ wow = "LALT", label = "Alt", x = 2.5, y = y5, w = 1.5, h = 1, mod = "alt" })
  key("SPACE", L["Boşluk"], 4, y5, 7)
  add({ wow = "RALT", label = "Alt", x = 11, y = y5, w = 1.5, h = 1, mod = "alt" })
  add({ wow = "RCTRL", label = "Ctrl", x = 13.5, y = y5, w = 1.5, h = 1, mod = "ctrl" })
  -- Fare
  local ym = 6.5
  key("BUTTON3", L["Fare 3"], 0, ym, 2)
  key("BUTTON4", L["Fare 4"], 2, ym, 2)
  key("BUTTON5", L["Fare 5"], 4, ym, 2)
  key("MOUSEWHEELUP", L["Tek. Yukarı"], 6, ym, 2)
  key("MOUSEWHEELDOWN", L["Tek. Aşağı"], 8, ym, 2)
  -- Numpad
  if db.numpad then
    local nx = 15.5
    key("NUMLOCK", "Num", nx, y1)
    key("NUMPADDIVIDE", "/", nx + 1, y1)
    key("NUMPADMULTIPLY", "*", nx + 2, y1)
    key("NUMPADMINUS", "-", nx + 3, y1)
    key("NUMPAD7", "7", nx, y2) key("NUMPAD8", "8", nx + 1, y2) key("NUMPAD9", "9", nx + 2, y2)
    key("NUMPADPLUS", "+", nx + 3, y2, 1, 2)
    key("NUMPAD4", "4", nx, y3) key("NUMPAD5", "5", nx + 1, y3) key("NUMPAD6", "6", nx + 2, y3)
    key("NUMPAD1", "1", nx, y4) key("NUMPAD2", "2", nx + 1, y4) key("NUMPAD3", "3", nx + 2, y4)
    key("ENTER", "Enter", nx + 3, y4, 1, 2)
    key("NUMPAD0", "0", nx, y5, 2)
    key("NUMPADDECIMAL", ",", nx + 2, y5)
  end
  return defs
end

-- Görünüm -----------------------------------------------------------------------------------

local function paint(b)
  local m = layer()
  local prefix = K.Short(m)
  b.top:SetText((not b.mod and prefix ~= "" and ("|cffaaaaaa" .. prefix .. "|r") or "") .. b.label)
  local border = C.edgeSoft
  local fill = { 0.07, 0.07, 0.09, 1 }
  if b.mod then
    b.icon:Hide()
    b.bottom:SetText(locked[b.mod] and L["kilitli"] or "")
    if locked[b.mod] or m[b.mod] then border = BLUE fill = { 0.08, 0.16, 0.3, 1 } end
  else
    local d = K.Describe(fullKey(b))
    b.desc = d
    if d.icon then b.icon:SetTexture(d.icon) b.icon:Show() else b.icon:Hide() end
    -- Ad tuşa sığmazsa kısaltılır (UTF-8 harf sınırında).
    local name = d.name or ""
    local maxChars = math.max(4, math.floor((b:GetWidth() - 4) / 5.2))
    local chars = {}
    for ch in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    if #chars > maxChars then name = table.concat(chars, "", 1, maxChars - 1) .. "…" end
    b.bottom:SetText(name)
    local c = d.color or C.dim
    b.bottom:SetTextColor(c[1], c[2], c[3])
    if d.state == "command" then fill = { 0.13, 0.11, 0.05, 1 }
    elseif d.state == "emptyslot" then fill = { 0.1, 0.1, 0.12, 1 } end
  end
  if selected == b then border = C.gold end
  if calibTarget == b then border = PINK end
  b:SetBackdropColor(fill[1], fill[2], fill[3], fill[4])
  b:SetBackdropBorderColor(border[1], border[2], border[3], 1)
end

local function paintAll()
  if not win or not win:IsShown() then return end
  for _, b in ipairs(buttons) do paint(b) end
  if layerText then layerText:SetText(K.LayerName(layer())) end
  if overlay then
    if K.Locked() then overlay:Show() else overlay:Hide() end
  end
end
K.Repaint = paintAll

local function flash(name)
  for _, b in ipairs(byName[name] or {}) do
    b.flash:SetAlpha(0.55)
    b.flash:Show()
    b.flashAt = GetTime()
  end
end

local flasher = CreateFrame("Frame")
flasher:SetScript("OnUpdate", function()
  local now = GetTime()
  for _, b in ipairs(buttons) do
    if b.flashAt and now - b.flashAt > 0.18 then b.flash:Hide() b.flashAt = nil end
  end
end)

-- Tıklama ----------------------------------------------------------------------------------------

local function cancelSelection()
  selected = nil
  pending = nil
  setStatus("")
  paintAll()
end

local function assign(b, what)
  local key = fullKey(b)
  local ok, err = K.Bind(key, what)
  if ok then
    ClearCursor()
    pending = nil
    setStatus(L["%s tuşuna atandı:"]:format(key) .. " " .. what.name, C.green)
    if unassignedPanel and unassignedPanel:IsShown() then unassignedPanel:Fill() end
  else
    setStatus(err or L["atanamadı"], C.red)
  end
  paintAll()
end

local function onClick(b, mouse)
  if K.Locked() then setStatus(L["savaşta tuş atanamaz"], C.red) return end
  if b.mod then
    locked[b.mod] = not locked[b.mod]
    paintAll()
    return
  end
  if calibrating then
    if not b.pos then setStatus(L["Bu tuş düzene bağlı değil; kalibre edilmez."], C.dim) return end
    calibTarget = b
    setStatus(L["Şimdi gerçek klavyende bu tuşa bas (Esc: vazgeç)."], PINK)
    paintAll()
    return
  end
  local what = K.FromCursor() or pending
  if what and mouse == "LeftButton" then assign(b, what) return end
  local key = fullKey(b)
  if mouse == "RightButton" then
    if selected or pending then cancelSelection() return end
    local had = K.Action(key)
    local ok, err = K.Clear(key)
    setStatus(ok and had and L["%s tuşu boşaltıldı."]:format(key) or err or "", ok and C.dim or C.red)
    paintAll()
    return
  end
  if selected == b then cancelSelection() return end
  if selected then
    local from = fullKey(selected)
    local ok, err
    if K.Action(key) then
      ok, err = K.Swap(from, key)
      if ok then setStatus(L["%s ile %s yer değiştirdi."]:format(from, key), C.green) end
    else
      ok, err = K.Move(from, key)
      if ok then setStatus(L["%s, %s tuşuna taşındı."]:format(from, key), C.green) end
    end
    if not ok then setStatus(err or L["atanamadı"], C.red) end
    selected = nil
    paintAll()
    return
  end
  if K.Action(key) then
    selected = b
    setStatus(L["%s seçildi: taşımak için boş bir tuşa, yer değiştirmek için dolu bir tuşa tıkla."]:format(key), C.gold)
    paintAll()
  end
end

local function onEnter(b)
  if b.mod then
    W.Tip(b, b.label, L["Tıkla: kilitle / aç. Kilitliyken fareyle rahatça atama yaparsın."])
    return
  end
  local key = fullKey(b)
  local d = b.desc or K.Describe(key)
  GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
  local spellID
  if d.action and d.action:match("^SPELL ") and type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function" then
    local info = call(C_Spell.GetSpellInfo, d.action:sub(7))
    spellID = type(info) == "table" and readable(info.spellID)
  end
  if spellID then
    pcall(GameTooltip.SetSpellByID, GameTooltip, spellID)
  else
    GameTooltip:SetText(d.name or F.ChatSafe(L["Boş"]), 1, 0.82, 0.25)
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddDoubleLine(F.ChatSafe(L["Tuş"]), key, 0.7, 0.7, 0.7, 1, 1, 1)
  if d.action then GameTooltip:AddDoubleLine(F.ChatSafe(L["Komut"]), d.action, 0.7, 0.7, 0.7, 1, 1, 1) end
  GameTooltip:AddLine(F.ChatSafe(L["Sürükle-bırak: ata · Sol tık: seç / taşı / yer değiştir · Sağ tık: kaldır"]), 0.6, 0.8, 1, true)
  GameTooltip:Show()
end

-- Pencere ------------------------------------------------------------------------------------------

local function makeKey(parent, d)
  local b = W.Panel("Button", parent, nil, { 0.07, 0.07, 0.09, 1 }, C.edgeSoft)
  b:SetSize(d.w * S - G, d.h * S - G)
  b:SetPoint("TOPLEFT", PAD + d.x * S, -(TOP + d.y * S))
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.wow, b.label, b.mod, b.pos = d.wow, d.label, d.mod, d.pos
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.icon:SetAlpha(0.85)
  b.strip = W.Solid(b, { 0, 0, 0, 0.55 }, "OVERLAY")
  b.strip:SetPoint("BOTTOMLEFT", 2, 2)
  b.strip:SetPoint("BOTTOMRIGHT", -2, 2)
  b.strip:SetHeight(11)
  b.top = W.Text(b, "", 10, C.text, "LEFT", "OVERLAY")
  b.top:SetPoint("TOPLEFT", 3, -2)
  b.top:SetPoint("RIGHT", -2, 0)
  b.bottom = W.Text(b, "", 8, C.dim, "CENTER", "OVERLAY")
  b.bottom:SetPoint("BOTTOMLEFT", 1, 3)
  b.bottom:SetPoint("BOTTOMRIGHT", -1, 3)
  b.flash = W.Solid(b, { 1, 0.95, 0.5, 0.55 }, "OVERLAY")
  b.flash:SetAllPoints()
  b.flash:Hide()
  local hl = W.Solid(b, { 1, 0.82, 0.25, 0.15 }, "HIGHLIGHT")
  hl:SetAllPoints()
  b:SetScript("OnReceiveDrag", function(self)
    if K.Locked() then return end
    local what = K.FromCursor()
    if what then assign(self, what) end
  end)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", onEnter)
  b:SetScript("OnLeave", function() GameTooltip:Hide() W.HideTip() end)
  buttons[#buttons + 1] = b
  byName[d.wow] = byName[d.wow] or {}
  table.insert(byName[d.wow], b)
  return b
end

local function buildBoard()
  for _, b in ipairs(buttons) do b:Hide() b:SetParent(nil) end
  wipe(buttons)
  wipe(byName)
  selected, calibTarget = nil, nil
  local maxX, maxY = 0, 0
  for _, d in ipairs(definitions()) do
    makeKey(board, d)
    maxX = math.max(maxX, d.x + d.w)
    maxY = math.max(maxY, d.y + d.h)
  end
  win:SetSize(PAD * 2 + maxX * S - G, TOP + maxY * S - G + 34)
  paintAll()
end

local function layoutIndex()
  local id = K.DB().layout
  for i, l in ipairs(K.LAYOUTS) do if l.id == id then return i end end
  return 1
end

local function buildUnassigned()
  local p = W.Panel("Frame", win, nil, C.bg, C.edge)
  p:SetPoint("TOPLEFT", win, "TOPRIGHT", 4, 0)
  p:SetSize(220, 360)
  p:Hide()
  local t = W.Text(p, L["Atanmamış yetenekler"], 13, C.gold)
  t:SetPoint("TOPLEFT", 10, -10)
  local hint = W.Text(p, L["Bir ikona tıkla, sonra bir tuşa tıkla."], 10, C.dim)
  hint:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
  hint:SetPoint("RIGHT", -8, 0)
  hint:SetWordWrap(true)
  p.icons = {}
  p.page = 0
  local PER, COLS = 30, 5
  for i = 1, PER do
    local ib = CreateFrame("Button", nil, p)
    ib:SetSize(36, 36)
    ib:SetPoint("TOPLEFT", 10 + ((i - 1) % COLS) * 40, -48 - math.floor((i - 1) / COLS) * 40)
    ib.tex = ib:CreateTexture(nil, "ARTWORK")
    ib.tex:SetAllPoints()
    ib.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    ib:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    ib.sel = W.Solid(ib, { 1, 0.82, 0.25, 0.35 }, "OVERLAY")
    ib.sel:SetAllPoints()
    ib.sel:Hide()
    ib:SetScript("OnClick", function(self)
      pending = self.data
      for _, o in ipairs(p.icons) do o.sel:SetShown(o == self) end
      setStatus(L["%s seçildi: şimdi bir tuşa tıkla."]:format(self.data.name), C.gold)
    end)
    ib:SetScript("OnEnter", function(self)
      if not self.data then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetSpellByID, GameTooltip, self.data.id)
      GameTooltip:Show()
    end)
    ib:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.icons[i] = ib
  end
  p.info = W.Text(p, "", 10, C.dim, "CENTER")
  p.info:SetPoint("BOTTOM", 0, 12)
  local prev = W.Button(p, "<", 26, 20, function() p.page = math.max(0, p.page - 1) p:Fill() end)
  prev:SetPoint("BOTTOMLEFT", 10, 8)
  local nxt = W.Button(p, ">", 26, 20, function() p.page = p.page + 1 p:Fill() end)
  nxt:SetPoint("BOTTOMRIGHT", -10, 8)
  function p:Fill()
    local list = K.Unassigned()
    local pages = math.max(1, math.ceil(#list / PER))
    if self.page >= pages then self.page = pages - 1 end
    for i, ib in ipairs(self.icons) do
      local d = list[self.page * PER + i]
      ib.data = d
      ib.sel:Hide()
      if d then ib.tex:SetTexture(d.icon) ib:Show() else ib:Hide() end
    end
    self.info:SetText(#list == 0 and L["Hepsi atanmış."] or ((self.page + 1) .. "/" .. pages .. "  ·  " .. #list))
  end
  return p
end

local function build()
  win = W.Panel("Frame", UIParent, "IgigalKeySpellFrame", C.bg, C.edge)
  win:SetFrameStrata("HIGH")
  win:SetToplevel(true)
  win:EnableMouse(true)
  win:Hide()
  W.Movable(win, "keyspell")
  W.RestorePos(win, "keyspell", "CENTER", "CENTER", 0, 60)
  tinsert(UISpecialFrames, "IgigalKeySpellFrame")

  local title = W.Text(win, "KeySpell", 16, C.gold)
  title:SetPoint("TOPLEFT", PAD, -10)
  layerText = W.Text(win, "", 15, C.text, "CENTER")
  layerText:SetPoint("TOP", 0, -10)
  local close = W.Close(win, function() win:Hide() end)
  close:SetPoint("TOPRIGHT", -6, -6)

  -- Düğmeler
  local layoutBtn = W.Button(win, "", 200, 22, function(self, mouse)
    if K.Locked() then return end
    local i = layoutIndex() + (mouse == "RightButton" and -1 or 1)
    if i > #K.LAYOUTS then i = 1 elseif i < 1 then i = #K.LAYOUTS end
    K.DB().layout = K.LAYOUTS[i].id
    self.label:SetText(K.LAYOUTS[i].name)
    buildBoard()
  end, L["Düzen"], L["Sol tık: sonraki düzen, sağ tık: önceki."])
  layoutBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  layoutBtn:SetPoint("TOPLEFT", PAD, -40)
  layoutBtn.label:SetText((K.LAYOUT_BY_ID[K.DB().layout] or K.LAYOUTS[1]).name)

  local un = W.Button(win, L["Atanmamış"], 110, 22, function()
    if not unassignedPanel then unassignedPanel = buildUnassigned() end
    local show = not unassignedPanel:IsShown()
    unassignedPanel:SetShown(show)
    K.DB().unassigned = show
    if show then unassignedPanel:Fill() end
  end, L["Atanmamış"], L["Hiçbir tuşa bağlı olmayan yeteneklerin. Bir ikona, sonra bir tuşa tıkla."])
  un:SetPoint("LEFT", layoutBtn, "RIGHT", 8, 0)

  local cal = W.Button(win, L["Kalibre Et"], 110, 22, function(self)
    if K.Locked() then return end
    calibrating = not calibrating
    calibTarget = nil
    self:SetActive(calibrating)
    setStatus(calibrating and L["Kalibrasyon: ekrandaki bir tuşa tıkla, sonra gerçek klavyende o tuşa bas."] or "", PINK)
    paintAll()
  end, L["Kalibre Et"], L["Ekrandaki bir tuşun gerçek klavyende hangi tuş olduğunu öğretir. Düzenin tam uymadığı tuşlar için."])
  cal:SetPoint("LEFT", un, "RIGHT", 8, 0)

  local quick = W.Button(win, L["Hızlı Tuş Atama"], 130, 22, function()
    if K.Locked() then return end
    if QuickKeybindFrame and ShowUIPanel then
      pcall(ShowUIPanel, QuickKeybindFrame)
    else
      F.Print(L["Bu oyun sürümünde hızlı tuş atama yok."])
    end
  end, L["Hızlı Tuş Atama"], L["Oyunun kendi hızlı tuş atama modunu açar."])
  quick:SetPoint("LEFT", cal, "RIGHT", 8, 0)

  local num = W.Button(win, "", 120, 22, function(self)
    if K.Locked() then return end
    K.DB().numpad = not K.DB().numpad
    self.label:SetText(K.DB().numpad and L["Numpad: AÇIK"] or L["Numpad: KAPALI"])
    buildBoard()
  end)
  num:SetPoint("LEFT", quick, "RIGHT", 8, 0)
  num.label:SetText(K.DB().numpad and L["Numpad: AÇIK"] or L["Numpad: KAPALI"])

  board = CreateFrame("Frame", nil, win)
  board:SetAllPoints()

  status = W.Text(win, "", 11, C.dim)
  status:SetPoint("BOTTOMLEFT", PAD, 24)
  status:SetPoint("RIGHT", -PAD, 0)
  local foot = W.Text(win, L["Büyü/makro/eşyaları tuşlara sürükle  |  Tuşa tıkla ve al, başka tuşa tıklayıp taşı/değiştir  |  Sağ tık atamayı kaldırır  |  Katmanlar için Shift/Ctrl/Alt'ı basılı tut veya tıkla"], 10, C.dim)
  foot:SetPoint("BOTTOMLEFT", PAD, 8)
  foot:SetPoint("RIGHT", -PAD, 0)

  -- Savaş: pencere kararır
  overlay = CreateFrame("Frame", nil, win)
  overlay:SetAllPoints()
  overlay:SetFrameLevel(win:GetFrameLevel() + 50)
  overlay:EnableMouse(true)
  local dark = W.Solid(overlay, { 0, 0, 0, 0.65 }, "OVERLAY")
  dark:SetAllPoints()
  local ot = W.Text(overlay, L["Savaşta - duraklatıldı"], 20, C.red, "CENTER")
  ot:SetPoint("CENTER")
  overlay:Hide()

  -- Gerçek klavye: basılan tuşun ekrandaki karşılığı parlar; kalibrasyonda tuş öğrenilir.
  keysFrame = CreateFrame("Frame", nil, win)
  keysFrame:EnableKeyboard(true)
  keysFrame:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown() then return end
    if calibrating and calibTarget then
      self:SetPropagateKeyboardInput(false)
      if key ~= "ESCAPE" then
        local db = K.DB()
        db.calib[db.layout] = db.calib[db.layout] or {}
        db.calib[db.layout][calibTarget.pos] = key
        setStatus(L["Kalibre edildi:"] .. " " .. calibTarget.label .. " = " .. key, C.green)
      end
      calibTarget = nil
      buildBoard()
      return
    end
    self:SetPropagateKeyboardInput(true)
    flash(key)
    if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then paintAll() end
  end)
  keysFrame:SetScript("OnKeyUp", function() if win:IsShown() then paintAll() end end)
  win:EnableMouseWheel(true)
  win:SetScript("OnMouseWheel", function(_, delta) flash(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
  win:SetScript("OnShow", function()
    if not InCombatLockdown() then keysFrame:SetPropagateKeyboardInput(true) end
    if K.DB().unassigned then
      if not unassignedPanel then unassignedPanel = buildUnassigned() end
      unassignedPanel:Show()
      unassignedPanel:Fill()
    end
    paintAll()
  end)
  win:SetScript("OnHide", function()
    calibrating, calibTarget, selected, pending = false, nil, nil, nil
    cal:SetActive(false)
  end)
  buildBoard()
end

function K.Toggle()
  if not win then build() end
  if win:IsShown() then win:Hide() else win:Show() end
end

F:On("FAL_KEYS_UPDATED", function() paintAll() if unassignedPanel and unassignedPanel:IsShown() then unassignedPanel:Fill() end end)
F:On("FAL_KEYS_COMBAT", paintAll)
F:On("MODIFIER_STATE_CHANGED", paintAll)
F:On("GLOBAL_MOUSE_DOWN", function(button)
  if not win or not win:IsShown() then return end
  local map = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
  if map[button] then flash(map[button]) end
end)

-- Ana penceredeki Tuşlar sekmesi: kısa açıklama ve pencereyi açan düğme
local function tabBuild(c)
  local info = W.Panel("Frame", c, nil, { 0.06, 0.1, 0.12, 1 }, { 0.2, 0.4, 0.5, 1 })
  info:SetPoint("TOPLEFT")
  info:SetPoint("TOPRIGHT")
  local t = W.Text(info, L["Ekranda gerçek klavyene benzeyen bir klavye açılır; her tuşta o tuşa atanmış büyünün, makronun veya eşyanın ikonu ve adı görünür."]
    .. "\n\n" .. L["Büyü kitabından (P), çantadan, makrodan veya binek listesinden sürükleyip bir tuşa bırak. Tuşa tıklayıp başka tuşa tıklayarak taşı veya yer değiştir. Sağ tık: kaldır."]
    .. "\n\n" .. L["Shift / Ctrl / Alt katmanları, numpad, 17 klavye düzeni ve kalibrasyon. Oyunun kendi tuş ayarına kaydedilir; savaşta değiştirilemez."], 12, C.text)
  t:SetWordWrap(true)
  t:SetPoint("TOPLEFT", 10, -10)
  t:SetPoint("RIGHT", -10, 0)
  t:SetWidth(F.UI.CONTENT_W - 20)
  info:SetHeight(t:GetStringHeight() + 20)
  local open = W.Button(c, L["Klavyeyi aç"], 200, 28, function() K.Toggle() end)
  open:SetPoint("TOP", info, "BOTTOM", 0, -16)
  local cmd = W.Text(c, "/igitus  ·  /igitus numpad  ·  /igitus kontrol", 11, C.dim, "CENTER")
  cmd:SetPoint("TOP", open, "BOTTOM", 0, -10)
end
F.UI:AddTab("keys", "Tuşlar", tabBuild, function() end)

-- Komutlar: /igitus (aç/kapa), /igitus numpad, /igitus kontrol
SLASH_IGIGALKEYS1 = "/igitus"
SLASH_IGIGALKEYS2 = "/igikeys"
SlashCmdList.IGIGALKEYS = function(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "numpad" then
    K.DB().numpad = not K.DB().numpad
    if win then buildBoard() end
    F.Print(K.DB().numpad and L["Numpad: AÇIK"] or L["Numpad: KAPALI"])
  elseif msg == "kontrol" or msg == "check" then
    local prefix = K.Prefix(layer())
    F.Print(K.LayerName(layer()) .. ":")
    for _, n in ipairs({ "NUMLOCK", "NUMPADDIVIDE", "NUMPADMULTIPLY", "NUMPADMINUS", "NUMPAD7", "NUMPAD8", "NUMPAD9", "NUMPADPLUS",
      "NUMPAD4", "NUMPAD5", "NUMPAD6", "NUMPAD1", "NUMPAD2", "NUMPAD3", "NUMPAD0", "NUMPADDECIMAL", "ENTER" }) do
      local d = K.Describe(prefix .. n)
      if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("  " .. prefix .. n .. ": " .. (d.action or "-")) end
    end
  else
    K.Toggle()
  end
end
