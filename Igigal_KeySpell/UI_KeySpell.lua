-- KeySpell penceresi: ekranda gerçek klavyene benzeyen bir klavye.
local F = Igigal
local W = F.W
local C = W.C
local L = F.L
local K = F.KeySpell
local call, readable = F.call, F.readable

local U, G = 44, 4          -- tuş boyu ve aralık
local S = U + G             -- bir birim
local PAD = 14
local TOP = 112             -- klavyenin başladığı yükseklik

local win, board, keysFrame, overlay, status, layerPill, counter, searchBox
local unassignedPanel, profilePanel, textDialog
local buttons = {}
local byName = {}
local locked = { shift = false, ctrl = false, alt = false }
local selected, pending, calibrating, calibTarget
local freeOnly, search = false, ""

-- Temalar: vurgu rengi, arka plan, tuş dolgusu
K.THEMES = {
  { id = "gold", name = "Gold", accent = { 1, 0.78, 0.25 }, bg = { 0.05, 0.05, 0.06, 0.97 }, key = { 0.11, 0.1, 0.09 } },
  { id = "arcane", name = "Arcane", accent = { 0.75, 0.45, 1 }, bg = { 0.05, 0.04, 0.08, 0.97 }, key = { 0.1, 0.08, 0.14 } },
  { id = "fel", name = "Fel", accent = { 0.45, 1, 0.3 }, bg = { 0.03, 0.06, 0.03, 0.97 }, key = { 0.07, 0.11, 0.07 } },
  { id = "frost", name = "Frost", accent = { 0.4, 0.8, 1 }, bg = { 0.03, 0.05, 0.08, 0.97 }, key = { 0.07, 0.1, 0.14 } },
  { id = "blood", name = "Blood", accent = { 1, 0.3, 0.3 }, bg = { 0.07, 0.03, 0.03, 0.97 }, key = { 0.14, 0.07, 0.07 } },
  { id = "glass", name = "Glass", accent = { 0.9, 0.95, 1 }, bg = { 0.05, 0.06, 0.08, 0.72 }, key = { 0.12, 0.13, 0.16 } },
}
local function theme()
  local id = K.DB().theme
  for _, t in ipairs(K.THEMES) do if t.id == id then return t end end
  return K.THEMES[1]
end

local PINK = { 1, 0.3, 0.85 }
local BLUE = { 0.3, 0.6, 1 }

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

-- Onay sorusu (oyunun kendi açılır penceresi). "Sormadan değiştir" seçiliyse doğrudan yapar.
local function confirm(text, onYes, always)
  if (not always and not K.DB().confirm) or not StaticPopup_Show or not StaticPopupDialogs then onYes() return end
  StaticPopupDialogs.IGIGAL_KEYSPELL_CONFIRM = StaticPopupDialogs.IGIGAL_KEYSPELL_CONFIRM or {
    text = "%s", button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function(_, data) if data then data() end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopup_Show("IGIGAL_KEYSPELL_CONFIRM", F.ChatSafe(text), nil, onYes)
end

-- Tuş tanımları ----------------------------------------------------------------------------------

local function layoutKey(r, c)
  local db = K.DB()
  local layout = K.LAYOUT_BY_ID[db.layout] or K.LAYOUTS[1]
  local label, name = K.KeyAt(layout, r, c)
  if not label then return nil end
  local cal = db.calib[layout.id] and db.calib[layout.id][r .. ":" .. c]
  return label, cal or name
end

local function definitions()
  local defs = {}
  local function add(d) defs[#defs + 1] = d end
  local function key(wow, label, x, y, w, h) add({ wow = wow, label = label, x = x, y = y, w = w or 1, h = h or 1 }) end
  key("ESCAPE", "Esc", 0, 0)
  for i = 1, 12 do key("F" .. i, "F" .. i, 2 + (i - 1) + math.floor((i - 1) / 4) * 0.5, 0) end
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
  for c = 1, 11 do if c > 1 or hasIntl then pos(4, c, 1.25 + (c - 1), y4) end end
  add({ wow = "RSHIFT", label = "Shift", x = 12.25, y = y4, w = 2.75, h = 1, mod = "shift" })
  add({ wow = "LCTRL", label = "Ctrl", x = 0, y = y5, w = 1.5, h = 1, mod = "ctrl" })
  add({ wow = "LALT", label = "Alt", x = 2.5, y = y5, w = 1.5, h = 1, mod = "alt" })
  key("SPACE", L["Boşluk"], 4, y5, 7)
  add({ wow = "RALT", label = "Alt", x = 11, y = y5, w = 1.5, h = 1, mod = "alt" })
  add({ wow = "RCTRL", label = "Ctrl", x = 13.5, y = y5, w = 1.5, h = 1, mod = "ctrl" })
  -- Fare: ayardaki tuş sayısı kadar (3..12) ve tekerlek
  local ym, x = 6.5, 0
  for i = 3, math.max(3, math.min(12, db.mouse or 5)) do
    key("BUTTON" .. i, L["Fare %d"]:format(i), x, ym, 1.5)
    x = x + 1.5
  end
  key("MOUSEWHEELUP", L["Tek. Yukarı"], x, ym, 1.5)
  key("MOUSEWHEELDOWN", L["Tek. Aşağı"], x + 1.5, ym, 1.5)
  if db.numpad then
    local nx = 15.5
    key("NUMLOCK", "Num", nx, y1) key("NUMPADDIVIDE", "/", nx + 1, y1)
    key("NUMPADMULTIPLY", "*", nx + 2, y1) key("NUMPADMINUS", "-", nx + 3, y1)
    key("NUMPAD7", "7", nx, y2) key("NUMPAD8", "8", nx + 1, y2) key("NUMPAD9", "9", nx + 2, y2)
    key("NUMPADPLUS", "+", nx + 3, y2, 1, 2)
    key("NUMPAD4", "4", nx, y3) key("NUMPAD5", "5", nx + 1, y3) key("NUMPAD6", "6", nx + 2, y3)
    key("NUMPAD1", "1", nx, y4) key("NUMPAD2", "2", nx + 1, y4) key("NUMPAD3", "3", nx + 2, y4)
    key("ENTER", "Enter", nx + 3, y4, 1, 2)
    key("NUMPAD0", "0", nx, y5, 2) key("NUMPADDECIMAL", ",", nx + 2, y5)
  end
  return defs
end

-- Görünüm -------------------------------------------------------------------------------------------

local function utf8cut(text, maxChars)
  local chars = {}
  for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
  if #chars > maxChars then return table.concat(chars, "", 1, maxChars - 1) .. "…" end
  return text
end

local function matches(b, d)
  if search == "" then return false end
  local s = F.Lower(search)
  if F.Lower(d.name or ""):find(s, 1, true) then return true end
  if F.Lower(d.action or ""):find(s, 1, true) then return true end
  local full = F.Lower(fullKey(b))
  return full == s or F.Lower(b.wow) == s or F.Lower(b.label or "") == s
end

local function paint(b)
  local t = theme()
  local m = layer()
  local prefix = K.Short(m)
  b.top:SetText((not b.mod and prefix ~= "" and ("|cff999999" .. prefix .. "|r") or "") .. b.label)
  local k = t.key
  local border, fill, glow = { 0.22, 0.22, 0.25 }, { k[1], k[2], k[3] }, nil
  local alpha = 1
  if b.mod then
    b.icon:Hide()
    b.bottom:SetText(locked[b.mod] and L["kilitli"] or "")
    b.bottom:SetTextColor(BLUE[1], BLUE[2], BLUE[3])
    if locked[b.mod] or m[b.mod] then border = BLUE fill = { 0.08, 0.16, 0.32 } end
  else
    local d = K.Describe(fullKey(b))
    b.desc = d
    if d.icon then b.icon:SetTexture(d.icon) b.icon:Show() else b.icon:Hide() end
    b.bottom:SetText(utf8cut(d.name or "", math.max(4, math.floor((b:GetWidth() - 4) / 5.2))))
    local c = d.color or C.dim
    b.bottom:SetTextColor(c[1], c[2], c[3])
    if d.state == "bound" then border = { t.accent[1] * 0.75, t.accent[2] * 0.75, t.accent[3] * 0.75 }
    elseif d.state == "command" then fill = { 0.16, 0.13, 0.05 } border = { 0.55, 0.45, 0.15 }
    elseif d.state == "unknown" then border = { 0.8, 0.45, 0.2 }
    elseif d.state == "emptyslot" then fill = { k[1] * 1.2, k[2] * 1.2, k[3] * 1.2 } end
    if freeOnly and d.state ~= "empty" then alpha = 0.25 end
    if matches(b, d) then glow = t.accent end
    if search ~= "" and not glow then alpha = math.min(alpha, 0.35) end
  end
  if selected == b then border = C.gold glow = C.gold end
  if calibTarget == b then border = PINK glow = PINK end
  b.fillTop:SetColorTexture(math.min(1, fill[1] * 1.6 + 0.03), math.min(1, fill[2] * 1.6 + 0.03), math.min(1, fill[3] * 1.6 + 0.03), 1)
  b:SetBackdropColor(fill[1], fill[2], fill[3], 1)
  b:SetBackdropBorderColor(border[1], border[2], border[3], 1)
  if glow then b.glow:SetVertexColor(glow[1], glow[2], glow[3], 0.9) b.glow:Show() else b.glow:Hide() end
  b:SetAlpha(alpha)
end

local function updateCounter()
  if not counter then return end
  local used, free = 0, 0
  for _, b in ipairs(buttons) do
    if not b.mod then
      if K.Action(fullKey(b)) then used = used + 1 else free = free + 1 end
    end
  end
  counter:SetText(L["Dolu %d · Boş %d"]:format(used, free))
end

local function paintAll()
  if not win or not win:IsShown() then return end
  local t = theme()
  win:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], t.bg[4])
  win:SetBackdropBorderColor(t.accent[1] * 0.6, t.accent[2] * 0.6, t.accent[3] * 0.6, 1)
  win.titleBar:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.12)
  win.title:SetTextColor(t.accent[1], t.accent[2], t.accent[3])
  for _, b in ipairs(buttons) do paint(b) end
  local m = layer()
  layerPill.text:SetText(K.LayerName(m))
  local any = m.shift or m.ctrl or m.alt
  layerPill:SetBackdropColor(any and 0.1 or 0.12, any and 0.2 or 0.12, any and 0.38 or 0.14, 1)
  layerPill:SetBackdropBorderColor(any and BLUE[1] or 0.3, any and BLUE[2] or 0.3, any and BLUE[3] or 0.32, 1)
  updateCounter()
  if overlay then if K.Locked() then overlay:Show() else overlay:Hide() end end
end
K.Repaint = paintAll

local function flash(name)
  for _, b in ipairs(byName[name] or {}) do
    b.flash:Show()
    b.flashAt = GetTime()
  end
end
local flasher = CreateFrame("Frame")
flasher:SetScript("OnUpdate", function()
  local now = GetTime()
  for _, b in ipairs(buttons) do
    if b.flashAt then
      local age = now - b.flashAt
      if age > 0.25 then b.flash:Hide() b.flashAt = nil else b.flash:SetAlpha(0.7 * (1 - age / 0.25)) end
    end
  end
end)

-- Tıklama ----------------------------------------------------------------------------------------

local function cancelSelection()
  selected, pending = nil, nil
  setStatus("")
  if unassignedPanel then for _, o in ipairs(unassignedPanel.icons) do o.sel:Hide() end end
  paintAll()
end

local function assign(b, what)
  local key = fullKey(b)
  local function doIt()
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
  local old = K.Describe(key)
  if old.action and old.state ~= "empty" then
    confirm(L["%s tuşunda zaten şu var: %s. Yerine %s atansın mı?"]:format(key, old.name or old.action, what.name), doIt)
  else
    doIt()
  end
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
  if spellID then pcall(GameTooltip.SetSpellByID, GameTooltip, spellID)
  else GameTooltip:SetText(d.name or F.ChatSafe(L["Boş"]), 1, 0.82, 0.25) end
  GameTooltip:AddLine(" ")
  GameTooltip:AddDoubleLine(F.ChatSafe(L["Tuş"]), key, 0.7, 0.7, 0.7, 1, 1, 1)
  if d.action then GameTooltip:AddDoubleLine(F.ChatSafe(L["Komut"]), d.action, 0.7, 0.7, 0.7, 1, 1, 1) end
  GameTooltip:AddLine(F.ChatSafe(L["Sürükle-bırak: ata · Sol tık: seç / taşı / yer değiştir · Sağ tık: kaldır"]), 0.6, 0.8, 1, true)
  GameTooltip:Show()
end

-- Tuş düğmesi --------------------------------------------------------------------------------------

local function makeKey(parent, d)
  local b = W.Panel("Button", parent, nil, { 0.1, 0.1, 0.11, 1 }, C.edgeSoft)
  b:SetSize(d.w * S - G, d.h * S - G)
  b:SetPoint("TOPLEFT", PAD + d.x * S, -(TOP + d.y * S))
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.wow, b.label, b.mod, b.pos = d.wow, d.label, d.mod, d.pos
  -- Üstte hafif açık şerit: tuşa kabartma hissi
  b.fillTop = b:CreateTexture(nil, "BACKGROUND", nil, 2)
  b.fillTop:SetPoint("TOPLEFT", 1, -1)
  b.fillTop:SetPoint("TOPRIGHT", -1, -1)
  b.fillTop:SetHeight(math.floor((d.h * S - G) * 0.45))
  b.fillTop:SetAlpha(0.35)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 3, -3)
  b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.icon:SetAlpha(0.9)
  b.shade = W.Solid(b, { 0, 0, 0, 0.6 }, "OVERLAY")
  b.shade:SetPoint("BOTTOMLEFT", 3, 3)
  b.shade:SetPoint("BOTTOMRIGHT", -3, 3)
  b.shade:SetHeight(11)
  b.top = W.Text(b, "", 10, C.text, "LEFT", "OVERLAY")
  b.top:SetPoint("TOPLEFT", 4, -3)
  b.top:SetPoint("RIGHT", -2, 0)
  b.top:SetShadowOffset(1, -1)
  b.bottom = W.Text(b, "", 8, C.dim, "CENTER", "OVERLAY")
  b.bottom:SetPoint("BOTTOMLEFT", 2, 4)
  b.bottom:SetPoint("BOTTOMRIGHT", -2, 4)
  b.glow = b:CreateTexture(nil, "OVERLAY", nil, 7)
  b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  b.glow:SetBlendMode("ADD")
  b.glow:SetPoint("CENTER")
  b.glow:SetSize((d.w * S - G) * 1.8, (d.h * S - G) * 1.8)
  b.glow:Hide()
  b.flash = W.Solid(b, { 1, 0.95, 0.55, 0.7 }, "OVERLAY")
  b.flash:SetAllPoints()
  b.flash:Hide()
  local hl = W.Solid(b, { 1, 1, 1, 0.08 }, "HIGHLIGHT")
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
  for _, b in ipairs(buttons) do b:Hide() end
  wipe(buttons)
  wipe(byName)
  selected, calibTarget = nil, nil
  local maxX, maxY = 0, 0
  for _, d in ipairs(definitions()) do
    makeKey(board, d)
    maxX = math.max(maxX, d.x + d.w)
    maxY = math.max(maxY, d.y + d.h)
  end
  win:SetSize(math.max(900, PAD * 2 + maxX * S - G), TOP + maxY * S - G + 46)
  paintAll()
end
K.Rebuild = function()
  if not win then return end
  buildBoard()
  for _, b in ipairs(win.cycles or {}) do b.label:SetText(b.getText()) end
end

-- Yan paneller ------------------------------------------------------------------------------------

local function sidePanel(height)
  local p = W.Panel("Frame", win, nil, { 0.05, 0.05, 0.06, 0.97 }, C.edge)
  p:SetPoint("TOPLEFT", win, "TOPRIGHT", 4, 0)
  p:SetSize(250, height)
  p:EnableMouse(true)
  local solid = p:CreateTexture(nil, "BACKGROUND", nil, -8)
  solid:SetPoint("TOPLEFT", 1, -1)
  solid:SetPoint("BOTTOMRIGHT", -1, 1)
  solid:SetColorTexture(0.05, 0.05, 0.06, 1)
  p:Hide()
  return p
end

local function buildUnassigned()
  local p = sidePanel(380)
  local t = W.Text(p, L["Atanmamış yetenekler"], 13, C.gold)
  t:SetPoint("TOPLEFT", 10, -10)
  local hint = W.Text(p, L["Bir ikona tıkla, sonra bir tuşa tıkla."], 10, C.dim)
  hint:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
  p.icons, p.page = {}, 0
  local PER, COLS = 30, 6
  for i = 1, PER do
    local ib = CreateFrame("Button", nil, p)
    ib:SetSize(34, 34)
    ib:SetPoint("TOPLEFT", 10 + ((i - 1) % COLS) * 38, -46 - math.floor((i - 1) / COLS) * 38)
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
  p.info:SetPoint("BOTTOM", 0, 13)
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

local CLASS_ICON = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local function buildProfiles()
  local p = sidePanel(480)
  local t = W.Text(p, L["Profiller"], 13, C.gold)
  t:SetPoint("TOPLEFT", 10, -10)
  local per = W.Button(p, "", 230, 22, function(self)
    K.DB().perCharacter = not K.DB().perCharacter
    K.SaveSet()
    self:Refresh()
  end, L["Bu karaktere özel tuşlar"], L["Açıkken her karakterin tuşları ayrı kaydedilir; kapalıyken bütün karakterler aynı tuşları kullanır."])
  function per:Refresh()
    local on = K.DB().perCharacter
    self.label:SetText(L["Bu karaktere özel tuşlar"] .. ": " .. (on and L["AÇIK"] or L["KAPALI"]))
    self:SetActive(on)
  end
  per:SetPoint("TOPLEFT", 10, -32)
  p.per = per
  local snap = W.Button(p, L["Anlık görüntü al"], 112, 22, function()
    K.Snapshot()
    setStatus(L["Anlık görüntü kaydedildi."], C.green)
    p:Fill()
  end, L["Anlık görüntü al"], L["Bu karakterin şu anki tuşlarını adlı bir yedeğe kaydeder (en çok 8)."])
  snap:SetPoint("TOPLEFT", 10, -62)
  local undoB = W.Button(p, L["Geri al"], 112, 22, function()
    local ok, err = K.Undo()
    setStatus(ok and L["Son değişiklik geri alındı."] or err, ok and C.green or C.red)
    paintAll()
  end, L["Geri al"], L["Bu oturumdaki son tuş değişikliğini geri alır."])
  undoB:SetPoint("TOPRIGHT", -10, -62)

  local h1 = W.Text(p, L["Bu karakterin yedekleri"], 11, C.dim)
  h1:SetPoint("TOPLEFT", 10, -92)
  p.snaps = W.List(p, 20, function(row)
    row.name = W.Text(row, "", 11, C.text)
    row.name:SetPoint("LEFT", 4, 0)
    row:RegisterForClicks("LeftButtonUp")
    row:SetScript("OnClick", function(self)
      local sn = self.data
      if not sn then return end
      confirm(L["'%s' yedeği yüklensin mi? Şu anki tuşlar önce otomatik yedeklenir."]:format(sn.name), function()
        K.Snapshot(L["Otomatik yedek"])
        local ok, err = K.Apply(sn.binds)
        setStatus(ok and L["Yedek yüklendi."] or err, ok and C.green or C.red)
        p:Fill()
      end, true)
    end)
  end, function(row, sn)
    row.name:SetText(sn.name .. "  |cff888888" .. K.Count(sn.binds) .. "|r")
  end)
  p.snaps:SetPoint("TOPLEFT", 8, -108)
  p.snaps:SetPoint("RIGHT", -8, 0)
  p.snaps:SetHeight(110)
  p.snaps.empty:SetText(L["Henüz yedek yok."])

  local h2 = W.Text(p, L["Karakterler (her sunucu)"], 11, C.dim)
  h2:SetPoint("TOPLEFT", 10, -226)
  p.list = W.List(p, 24, function(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 2, 0)
    row.icon:SetTexture(CLASS_ICON)
    row.name = W.Text(row, "", 11, C.text)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.name:SetPoint("RIGHT", -64, 0)
    row.name:SetWordWrap(false)
    row.name:SetJustifyH("LEFT")
    row.load = W.Button(row, L["Yükle"], 42, 18, function()
      local d = row.data
      if not d then return end
      confirm(L["%s (%s) tuşları bu karaktere yüklensin mi? Şu anki tuşlar önce otomatik yedeklenir."]:format(d.name, d.realm), function()
        local ok, err = K.LoadProfile(d.key)
        setStatus(ok and L["Profil yüklendi."] or err, ok and C.green or C.red)
        p:Fill()
      end, true)
    end)
    row.load:SetPoint("RIGHT", -20, 0)
    row.del = W.Button(row, "x", 18, 18, function()
      local d = row.data
      if not d or d.me then return end
      confirm(L["%s profili silinsin mi?"]:format(d.key), function() K.DeleteProfile(d.key) p:Fill() end, true)
    end)
    row.del:SetPoint("RIGHT", 0, 0)
  end, function(row, d)
    local coords = CLASS_ICON_TCOORDS and d.class and CLASS_ICON_TCOORDS[d.class]
    if coords then row.icon:SetTexCoord(unpack(coords)) row.icon:Show() else row.icon:Hide() end
    row.name:SetText(F.ClassColor(d.class) .. d.name .. "|r |cff888888" .. d.realm .. " · " .. d.n .. "|r" .. (d.me and ("  |cff55dd77" .. L["sen"] .. "|r") or ""))
    row.name:SetPoint("RIGHT", d.me and -2 or -64, 0)
    row.load:SetShown(not d.me)
    row.del:SetShown(not d.me)
  end)
  p.list:SetPoint("TOPLEFT", 8, -242)
  p.list:SetPoint("BOTTOMRIGHT", -8, 40)
  local ex = W.Button(p, L["Dışa aktar"], 112, 22, function() K.ShowText("export") end)
  ex:SetPoint("BOTTOMLEFT", 10, 10)
  local im = W.Button(p, L["İçe aktar"], 112, 22, function() K.ShowText("import") end)
  im:SetPoint("BOTTOMRIGHT", -10, 10)
  function p:Fill()
    local mine = K.MyProfile()
    self.snaps:SetData(mine.snapshots or {})
    self.list:SetData(K.Profiles())
    self.per:Refresh()
  end
  return p
end

-- Dışa / içe aktarma penceresi
function K.ShowText(mode)
  if not textDialog then
    local d = W.Panel("Frame", UIParent, "IgigalKeySpellText", C.bg, C.edge)
    d:SetSize(460, 360)
    d:SetPoint("CENTER")
    d:SetFrameStrata("DIALOG")
    d:EnableMouse(true)
    W.Movable(d, "keyspelltext")
    d.title = W.Text(d, "", 13, C.gold)
    d.title:SetPoint("TOPLEFT", 12, -10)
    local close = W.Close(d, function() d:Hide() end)
    close:SetPoint("TOPRIGHT", -6, -6)
    local sf = CreateFrame("ScrollFrame", nil, d, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 12, -34)
    sf:SetPoint("BOTTOMRIGHT", -30, 44)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetFontObject(W.Font(11))
    eb:SetWidth(400)
    eb:SetMaxLetters(0)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sf:SetScrollChild(eb)
    d.edit = eb
    d.apply = W.Button(d, L["İçe aktar"], 120, 22, function()
      local binds, n = K.ParseImport(eb:GetText())
      if n == 0 then setStatus(L["İçe aktarılacak satır bulunamadı."], C.red) return end
      confirm(L["%d tuş ataması içe aktarılsın mı? Şu anki tuşlar önce otomatik yedeklenir."]:format(n), function()
        K.Snapshot(L["İçe aktarmadan önce"])
        local ok, err = K.Apply(binds)
        setStatus(ok and L["İçe aktarıldı:"] .. " " .. n or err, ok and C.green or C.red)
        d:Hide()
      end, true)
    end)
    d.apply:SetPoint("BOTTOMRIGHT", -12, 10)
    d.hint = W.Text(d, "", 10, C.dim)
    d.hint:SetPoint("BOTTOMLEFT", 12, 16)
    d.hint:SetPoint("RIGHT", d.apply, "LEFT", -8, 0)
    textDialog = d
  end
  local d = textDialog
  if mode == "export" then
    d.title:SetText(L["Dışa aktar"])
    d.edit:SetText(K.Export())
    d.hint:SetText(L["Ctrl+A, Ctrl+C ile kopyala."])
    d.apply:Hide()
    d.edit:HighlightText()
  else
    d.title:SetText(L["İçe aktar"])
    d.edit:SetText("")
    d.hint:SetText(L["Metni yapıştır (TUŞ=EYLEM satırları)."])
    d.apply:Show()
  end
  d:Show()
  d.edit:SetFocus()
end

-- Pencere -------------------------------------------------------------------------------------------

local function cycleButton(parent, width, getText, onCycle, tipTitle, tipText)
  local b = W.Button(parent, getText(), width, 22, function(self, mouse)
    if K.Locked() then return end
    onCycle(mouse == "RightButton" and -1 or 1)
    self.label:SetText(getText())
  end, tipTitle, tipText)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.getText = getText
  parent.cycles = parent.cycles or {}
  table.insert(parent.cycles, b)
  return b
end

local function togglePanel(which)
  local p
  if which == "unassigned" then
    unassignedPanel = unassignedPanel or buildUnassigned()
    p = unassignedPanel
    if profilePanel then profilePanel:Hide() end
  else
    profilePanel = profilePanel or buildProfiles()
    p = profilePanel
    if unassignedPanel then unassignedPanel:Hide() end
  end
  local show = not p:IsShown()
  p:SetShown(show)
  K.DB().panel = show and which or nil
  if show then p:Fill() end
end

local build
function K.Toggle()
  if not win then build() end
  if win:IsShown() then win:Hide() else win:Show() end
end
function K.Window() return win end
K.TogglePanel = function(which)
  if not win then build() end
  if not win:IsShown() then win:Show() end
  togglePanel(which)
end

build = function()
  win = W.Panel("Frame", UIParent, "IgigalKeySpellFrame", C.bg, C.edge)
  win:SetFrameStrata("HIGH")
  win:SetToplevel(true)
  win:EnableMouse(true)
  win:Hide()
  win:SetScale(K.DB().scale or 1)
  W.Movable(win, "keyspell")
  W.RestorePos(win, "keyspell", "CENTER", "CENTER", 0, 60)
  tinsert(UISpecialFrames, "IgigalKeySpellFrame")

  win.titleBar = win:CreateTexture(nil, "BORDER")
  win.titleBar:SetPoint("TOPLEFT", 1, -1)
  win.titleBar:SetPoint("TOPRIGHT", -1, -1)
  win.titleBar:SetHeight(34)
  win.title = W.Text(win, "Igigal KeySpell", 17, C.gold)
  win.title:SetPoint("TOPLEFT", PAD, -9)
  layerPill = W.Panel("Frame", win, nil, { 0.12, 0.12, 0.14, 1 }, C.edgeSoft)
  layerPill:SetSize(190, 22)
  layerPill:SetPoint("TOP", 0, -6)
  layerPill.text = W.Text(layerPill, "", 13, C.text, "CENTER")
  layerPill.text:SetPoint("CENTER")
  local close = W.Close(win, function() win:Hide() end)
  close:SetPoint("TOPRIGHT", -6, -6)

  -- 1. sıra: düzen, paneller, araçlar
  local x = PAD
  local function place(b, w) b:SetPoint("TOPLEFT", x, -42) x = x + w + 6 end
  local layoutBtn = cycleButton(win, 170, function() return (K.LAYOUT_BY_ID[K.DB().layout] or K.LAYOUTS[1]).name end, function(dir)
    local i = 1
    for j, l in ipairs(K.LAYOUTS) do if l.id == K.DB().layout then i = j end end
    i = i + dir
    if i > #K.LAYOUTS then i = 1 elseif i < 1 then i = #K.LAYOUTS end
    K.DB().layout = K.LAYOUTS[i].id
    buildBoard()
  end, L["Düzen"], L["Sol tık: sonraki düzen, sağ tık: önceki."])
  place(layoutBtn, 170)
  local un = W.Button(win, L["Atanmamış"], 96, 22, function() togglePanel("unassigned") end, L["Atanmamış"], L["Hiçbir tuşa bağlı olmayan yeteneklerin. Bir ikona, sonra bir tuşa tıkla."])
  place(un, 96)
  local pr = W.Button(win, L["Profiller"], 90, 22, function() togglePanel("profiles") end, L["Profiller"], L["Her karakterin (her sunucuda) ayrı tuş dizilimi; yedekler, geri al, dışa / içe aktar."])
  place(pr, 90)
  local cal = W.Button(win, L["Kalibre Et"], 92, 22, function(self)
    if K.Locked() then return end
    calibrating = not calibrating
    calibTarget = nil
    self:SetActive(calibrating)
    setStatus(calibrating and L["Kalibrasyon: ekrandaki bir tuşa tıkla, sonra gerçek klavyende o tuşa bas."] or "", PINK)
    paintAll()
  end, L["Kalibre Et"], L["Ekrandaki bir tuşun gerçek klavyende hangi tuş olduğunu öğretir. Düzenin tam uymadığı tuşlar için."])
  place(cal, 92)
  win.cal = cal
  local quick = W.Button(win, L["Hızlı Tuş Atama"], 118, 22, function()
    if K.Locked() then return end
    if QuickKeybindFrame and ShowUIPanel then pcall(ShowUIPanel, QuickKeybindFrame) else F.Print(L["Bu oyun sürümünde hızlı tuş atama yok."]) end
  end, L["Hızlı Tuş Atama"], L["Oyunun kendi hızlı tuş atama modunu açar."])
  place(quick, 118)
  local num = cycleButton(win, 104, function() return K.DB().numpad and L["Numpad: AÇIK"] or L["Numpad: KAPALI"] end, function()
    K.DB().numpad = not K.DB().numpad
    buildBoard()
  end)
  place(num, 104)
  local mouseB = cycleButton(win, 84, function() return L["Fare: %d"]:format(K.DB().mouse or 5) end, function(dir)
    local n = (K.DB().mouse or 5) + dir
    if n > 12 then n = 3 elseif n < 3 then n = 12 end
    K.DB().mouse = n
    buildBoard()
  end, L["Fare tuşları"], L["Farendeki tuş sayısı (3-12). Sol tık artırır, sağ tık azaltır."])
  place(mouseB, 84)
  local themeB = cycleButton(win, 80, function() return theme().name end, function(dir)
    local i = 1
    for j, t in ipairs(K.THEMES) do if t.id == K.DB().theme then i = j end end
    i = i + dir
    if i > #K.THEMES then i = 1 elseif i < 1 then i = #K.THEMES end
    K.DB().theme = K.THEMES[i].id
    paintAll()
  end, L["Tema"], L["Sol tık: sonraki tema, sağ tık: önceki."])
  place(themeB, 80)

  -- 2. sıra: arama, sadece boşlar, sor/sorma, sayaç
  searchBox = W.EditBox(win, L["Ara: büyü adı veya tuş (shift-f)…"], function(text) search = text or "" paintAll() end)
  searchBox:SetPoint("TOPLEFT", PAD, -72)
  searchBox:SetSize(240, 24)
  local freeB = W.Button(win, L["Sadece boşlar"], 110, 22, function(self)
    freeOnly = not freeOnly
    self:SetActive(freeOnly)
    paintAll()
  end, L["Sadece boşlar"], L["Dolu tuşları soluklaştırır; boş tuşlar öne çıkar."])
  freeB:SetPoint("LEFT", searchBox, "RIGHT", 8, 0)
  win.freeB = freeB
  local confB = W.Button(win, "", 160, 22, function(self)
    K.DB().confirm = not K.DB().confirm
    self.label:SetText(K.DB().confirm and L["Değiştirmeden önce sor"] or L["Sormadan değiştir"])
    self:SetActive(K.DB().confirm)
  end, L["Değiştirmeden önce sor"], L["Dolu bir tuşa yeni bir şey bırakınca önce sorar."])
  confB:SetPoint("LEFT", freeB, "RIGHT", 6, 0)
  confB.label:SetText(K.DB().confirm and L["Değiştirmeden önce sor"] or L["Sormadan değiştir"])
  confB:SetActive(K.DB().confirm)
  counter = W.Text(win, "", 12, C.text, "RIGHT")
  counter:SetPoint("TOPRIGHT", -PAD, -78)

  board = CreateFrame("Frame", nil, win)
  board:SetAllPoints()

  status = W.Text(win, "", 11, C.dim)
  status:SetPoint("BOTTOMLEFT", PAD, 26)
  status:SetPoint("RIGHT", -PAD, 0)
  local foot = W.Text(win, L["Büyü/makro/eşyaları tuşlara sürükle  |  Tuşa tıkla ve al, başka tuşa tıklayıp taşı/değiştir  |  Sağ tık atamayı kaldırır  |  Katmanlar için Shift/Ctrl/Alt'ı basılı tut veya tıkla"] .. "  |  /iks " .. L["yardım"], 10, C.dim)
  foot:SetPoint("BOTTOMLEFT", PAD, 9)
  foot:SetPoint("RIGHT", -PAD, 0)

  overlay = CreateFrame("Frame", nil, win)
  overlay:SetAllPoints()
  overlay:SetFrameLevel(win:GetFrameLevel() + 60)
  overlay:EnableMouse(true)
  local dark = W.Solid(overlay, { 0, 0, 0, 0.65 }, "OVERLAY")
  dark:SetAllPoints()
  local ot = W.Text(overlay, L["Savaşta - duraklatıldı"], 22, C.red, "CENTER")
  ot:SetPoint("CENTER")
  overlay:Hide()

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
    if key:match("SHIFT$") or key:match("CTRL$") or key:match("ALT$") then paintAll() end
  end)
  keysFrame:SetScript("OnKeyUp", function() if win:IsShown() then paintAll() end end)
  win:EnableMouseWheel(true)
  win:SetScript("OnMouseWheel", function(_, delta) flash(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
  win:SetScript("OnShow", function()
    if not InCombatLockdown() then keysFrame:SetPropagateKeyboardInput(true) end
    local panel = K.DB().panel
    if (panel == "unassigned" or panel == "profiles") and not ((panel == "unassigned" and unassignedPanel and unassignedPanel:IsShown()) or (panel == "profiles" and profilePanel and profilePanel:IsShown())) then
      togglePanel(panel)
    end
    paintAll()
  end)
  win:SetScript("OnHide", function()
    calibrating, calibTarget, selected, pending = false, nil, nil, nil
    win.cal:SetActive(false)
    local panel = K.DB().panel
    if unassignedPanel then unassignedPanel:Hide() end
    if profilePanel then profilePanel:Hide() end
    K.DB().panel = panel
  end)
  buildBoard()
end

F:On("FAL_KEYS_UPDATED", function()
  paintAll()
  if unassignedPanel and unassignedPanel:IsShown() then unassignedPanel:Fill() end
  if profilePanel and profilePanel:IsShown() then profilePanel:Fill() end
end)
F:On("FAL_KEYS_COMBAT", paintAll)
F:On("MODIFIER_STATE_CHANGED", paintAll)
F:On("GLOBAL_MOUSE_DOWN", function(button)
  if not win or not win:IsShown() or type(button) ~= "string" then return end
  if button == "MiddleButton" then flash("BUTTON3") return end
  local n = button:match("^Button(%d+)$")
  if n then flash("BUTTON" .. n) end
end)

-- Ana penceredeki Tuşlar sekmesi
local function tabBuild(c)
  local info = W.Panel("Frame", c, nil, { 0.06, 0.1, 0.12, 1 }, { 0.2, 0.4, 0.5, 1 })
  info:SetPoint("TOPLEFT")
  info:SetPoint("TOPRIGHT")
  local t = W.Text(info, L["Ekranda gerçek klavyene benzeyen bir klavye açılır; her tuşta o tuşa atanmış büyünün, makronun veya eşyanın ikonu ve adı görünür."]
    .. "\n\n" .. L["Büyü kitabından (P), çantadan, makrodan veya binek listesinden sürükleyip bir tuşa bırak. Tuşa tıklayıp başka tuşa tıklayarak taşı veya yer değiştir. Sağ tık: kaldır."]
    .. "\n\n" .. L["Her karakterin (her sunucuda) ayrı tuş dizilimi, yedekler, dışa / içe aktarma, arama, 3-12 fare tuşu ve 17 klavye düzeni."], 12, C.text)
  t:SetWordWrap(true)
  t:SetPoint("TOPLEFT", 10, -10)
  t:SetPoint("RIGHT", -10, 0)
  t:SetWidth(F.UI.CONTENT_W - 20)
  info:SetHeight(t:GetStringHeight() + 20)
  local open = W.Button(c, L["Klavyeyi aç"], 200, 28, function() K.Toggle() end)
  open:SetPoint("TOP", info, "BOTTOM", 0, -16)
  local cmd = W.Text(c, "/iks  ·  /iks " .. L["yardım"], 11, C.dim, "CENTER")
  cmd:SetPoint("TOP", open, "BOTTOM", 0, -10)
end
F.UI:AddTab("keys", "Tuşlar", tabBuild, function() end)

-- Komutlar ------------------------------------------------------------------------------------------
local function say(text) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(F.ChatSafe(text)) end end

local HELP = {
  { "", "Pencereyi açar / kapatır." },
  { "numpad", "Numpad (NumLock bloğu) gösterir / gizler." },
  { "kontrol", "Numpad tuşlarının neye bağlı olduğunu sohbete listeler." },
  { "sıfırla", "Pencerenin yerini, ölçeğini, temasını ve kalibrasyonları sıfırlar (tuşlara dokunmaz)." },
  { "profil", "Profiller panelini açar." },
  { "kaydet [ad]", "Bu karakterin tuşlarını adlı bir yedeğe kaydeder." },
  { "yükle <isim-sunucu>", "Başka bir karakterin tuş dizilimini bu karaktere yükler; adsız: profilleri listeler." },
  { "geri", "Son tuş değişikliğini geri alır." },
  { "dışa / içe", "Tuşları metin olarak dışa / içe aktarır." },
  { "düzen [ad]", "Klavye düzenini değiştirir; adsız: düzenleri listeler." },
  { "fare <3-12>", "Fare tuşu sayısını ayarlar." },
  { "ölçek <0.6-1.5>", "Pencere büyüklüğü." },
  { "tema [ad]", "Renk teması: gold, arcane, fel, frost, blood, glass." },
  { "boşlar", "Sadece boş tuşları öne çıkarır." },
  { "ara <metin>", "Büyü adı veya tuş adıyla arar (ör. shift-f)." },
  { "atanmamış", "Atanmamış yetenekler panelini açar." },
  { "ham", "Bu katmandaki bütün atamaları ham olarak sohbete yazar (hata bildirimi için)." },
  { "yardım", "Komutların kısa listesini sohbete yazar." },
}

local function handle(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, rest = msg:match("^(%S*)%s*(.-)$")
  cmd = F.Lower(cmd or "")
  if cmd == "" then K.Toggle()
  elseif cmd == "numpad" then
    K.DB().numpad = not K.DB().numpad
    K.Rebuild()
    F.Print(K.DB().numpad and L["Numpad: AÇIK"] or L["Numpad: KAPALI"])
  elseif cmd == "kontrol" or cmd == "check" then
    local m = layer()
    local prefix = K.Prefix(m)
    F.Print(K.LayerName(m) .. ":")
    for _, n in ipairs({ "NUMLOCK", "NUMPADDIVIDE", "NUMPADMULTIPLY", "NUMPADMINUS", "NUMPAD7", "NUMPAD8", "NUMPAD9", "NUMPADPLUS",
      "NUMPAD4", "NUMPAD5", "NUMPAD6", "NUMPAD1", "NUMPAD2", "NUMPAD3", "NUMPAD0", "NUMPADDECIMAL", "ENTER" }) do
      local d = K.Describe(prefix .. n)
      say("  " .. prefix .. n .. ": " .. (d.action or "-"))
    end
  elseif cmd == "sıfırla" or cmd == "sifirla" or cmd == "reset" then
    local d = K.DB()
    d.scale, d.theme, d.calib, d.panel = 1, "gold", {}, nil
    if F.db.pos then F.db.pos.keyspell = nil end
    if win then
      win:SetScale(1)
      win:ClearAllPoints()
      win:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
      K.Rebuild()
    end
    F.Print(L["KeySpell sıfırlandı (pencere yeri, ölçek, tema, kalibrasyon). Tuşlara dokunulmadı."])
  elseif cmd == "profil" or cmd == "profile" then K.TogglePanel("profiles")
  elseif cmd == "atanmamış" or cmd == "atanmamis" or cmd == "unbound" then K.TogglePanel("unassigned")
  elseif cmd == "kaydet" or cmd == "save" then
    local sn = K.Snapshot(rest ~= "" and rest or nil)
    F.Print(L["Anlık görüntü kaydedildi."] .. " " .. sn.name)
  elseif cmd == "yükle" or cmd == "yukle" or cmd == "load" then
    if rest == "" then
      for _, p in ipairs(K.Profiles()) do say("  " .. p.key .. "  (" .. (p.class or "?") .. ", " .. p.n .. ")") end
      return
    end
    local ok, err = K.LoadProfile(rest)
    F.Print(ok and L["Profil yüklendi."] or err)
  elseif cmd == "geri" or cmd == "undo" then
    local ok, err = K.Undo()
    F.Print(ok and L["Son değişiklik geri alındı."] or err)
  elseif cmd == "dışa" or cmd == "disa" or cmd == "export" then K.ShowText("export")
  elseif cmd == "içe" or cmd == "ice" or cmd == "import" then K.ShowText("import")
  elseif cmd == "düzen" or cmd == "duzen" or cmd == "layout" then
    if rest == "" then
      for _, l in ipairs(K.LAYOUTS) do say("  " .. l.id .. "  " .. l.name) end
      return
    end
    local id = rest:lower()
    if K.LAYOUT_BY_ID[id] then K.DB().layout = id K.Rebuild() F.Print(K.LAYOUT_BY_ID[id].name) end
  elseif cmd == "fare" or cmd == "mouse" then
    local n = tonumber(rest)
    if n and n >= 3 and n <= 12 then K.DB().mouse = math.floor(n) K.Rebuild() F.Print(L["Fare: %d"]:format(K.DB().mouse)) end
  elseif cmd == "ölçek" or cmd == "olcek" or cmd == "scale" then
    local n = tonumber(rest)
    if n and n >= 0.6 and n <= 1.5 then K.DB().scale = n if win then win:SetScale(n) end end
  elseif cmd == "tema" or cmd == "theme" then
    for _, t in ipairs(K.THEMES) do
      if F.Lower(t.name) == F.Lower(rest) or t.id == F.Lower(rest) then K.DB().theme = t.id K.Rebuild() paintAll() end
    end
  elseif cmd == "boşlar" or cmd == "boslar" or cmd == "free" then
    if not win or not win:IsShown() then K.Toggle() end
    freeOnly = not freeOnly
    if win.freeB then win.freeB:SetActive(freeOnly) end
    paintAll()
  elseif cmd == "ara" or cmd == "search" then
    if not win or not win:IsShown() then K.Toggle() end
    search = rest
    if searchBox then searchBox:SetText(rest) end
    paintAll()
  elseif cmd == "ham" or cmd == "raw" then
    local prefix = K.Prefix(layer())
    local binds = K.Capture()
    local keys = {}
    for k in pairs(binds) do
      local own = (prefix == "" and not k:match("^ALT%-") and not k:match("^CTRL%-") and not k:match("^SHIFT%-")) or (prefix ~= "" and k:sub(1, #prefix) == prefix)
      if own then keys[#keys + 1] = k end
    end
    table.sort(keys)
    F.Print(K.LayerName(layer()) .. ": " .. #keys)
    for _, k in ipairs(keys) do say("  " .. k .. " = " .. binds[k]) end
  else
    F.Print("KeySpell /iks " .. L["yardım"] .. ":")
    for _, h in ipairs(HELP) do say("  |cffffcc33/iks " .. h[1] .. "|r  " .. L[h[2]]) end
  end
end

SLASH_IGIGALKEYS1 = "/iks"
SLASH_IGIGALKEYS2 = "/igitus"
SLASH_IGIGALKEYS3 = "/igikeys"
SlashCmdList.IGIGALKEYS = handle
