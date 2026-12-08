-- Tuşlar sekmesi: ekranda bir klavye. Büyü kitabından (P), çantadan, makro penceresinden veya
-- binek listesinden bir şeyi alıp bir tuşun üstüne bırak: o tuşa atanır. Sağ tık: tuşu boşalt.
-- Üstteki düğmelerle Shift / Ctrl / Alt'lı tuşlar seçilir.
local F = Igigal
local W = F.W
local C = W.C
local L = F.L
local K = F.KeySpell

local KEY = 37     -- tuş boyu
local GAP = 3
local keys = {}    -- oluşturulan tuş düğmeleri
local modIndex = 1
local status

local function modName(m)
  if m == "" then return L["Yok"] end
  return (m:gsub("%-$", ""):gsub("%-", "+"):gsub("SHIFT", "Shift"):gsub("CTRL", "Ctrl"):gsub("ALT", "Alt"))
end

local function fullKey(base) return K.MODIFIERS[modIndex] .. base end

local function setStatus(text, color)
  if status then
    status:SetText(text or "")
    local c = color or C.dim
    status:SetTextColor(c[1], c[2], c[3])
  end
end

local function refreshKey(b)
  local icon, label = K.Display(fullKey(b.base))
  if icon then
    b.icon:SetTexture(icon)
    b.icon:Show()
  else
    b.icon:Hide()
  end
  b.bound:SetText(label and not icon and label or "")
  b:SetBackdropBorderColor(label and C.gold[1] or C.edgeSoft[1], label and C.gold[2] or C.edgeSoft[2], label and C.gold[3] or C.edgeSoft[3], label and 0.8 or 1)
end

local function refreshAll()
  for _, b in ipairs(keys) do refreshKey(b) end
  if K.Locked() then
    setStatus(L["Savaştasın: oyun şu an tuş değiştirmeye izin vermiyor."], C.red)
  end
end

local function drop(b)
  local what = K.FromCursor()
  if not what then return false end
  local key = fullKey(b.base)
  local ok, err = K.Bind(key, what)
  if ok then
    ClearCursor()
    setStatus(L["%s tuşuna atandı:"]:format(key) .. " " .. what.name, C.green)
  else
    setStatus(err or L["atanamadı"], C.red)
  end
  refreshKey(b)
  return true
end

local function makeKey(parent, def, x, y)
  local base, text, wide = def[1], def[2] or def[1], def[3] or 1
  local b = W.Panel("Button", parent, nil, { 0.09, 0.09, 0.11, 1 }, C.edgeSoft)
  b:SetSize(KEY * wide + GAP * (wide - 1), KEY)
  b:SetPoint("TOPLEFT", x, -y)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.base = base
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.icon:SetAlpha(0.9)
  b.key = W.Text(b, text, 10, C.text, "LEFT", "OVERLAY")
  b.key:SetPoint("TOPLEFT", 3, -2)
  b.key:SetShadowOffset(1, -1)
  b.bound = W.Text(b, "", 8, C.dim, "CENTER", "OVERLAY")
  b.bound:SetPoint("BOTTOMLEFT", 1, 2)
  b.bound:SetPoint("BOTTOMRIGHT", -1, 2)
  local hl = W.Solid(b, { 1, 0.82, 0.25, 0.18 }, "HIGHLIGHT")
  hl:SetAllPoints()
  b:SetScript("OnReceiveDrag", drop)
  b:SetScript("OnClick", function(self, button)
    if drop(self) then return end
    if button == "RightButton" then
      local key = fullKey(self.base)
      local had = K.Action(key)
      local ok, err = K.Clear(key)
      if ok then
        setStatus(had and (L["%s tuşu boşaltıldı."]:format(key)) or "", C.dim)
      else
        setStatus(err, C.red)
      end
      refreshKey(self)
    end
  end)
  b:SetScript("OnEnter", function(self)
    local key = fullKey(self.base)
    local _, label = K.Display(key)
    W.Tip(self, key, label and (L["Atanmış:"] .. " " .. label) or L["Boş"],
      L["Büyü kitabından (P), çantadan, makrodan veya binek listesinden sürükleyip buraya bırak."],
      L["Sağ tık: tuşu boşalt."])
  end)
  b:SetScript("OnLeave", W.HideTip)
  keys[#keys + 1] = b
  return b
end

local function build(c)
  local CW = F.UI.CONTENT_W
  -- Değiştirici seçimi
  local bar = CreateFrame("Frame", nil, c)
  bar:SetPoint("TOPLEFT")
  bar:SetPoint("TOPRIGHT")
  bar:SetHeight(24)
  local mods = {}
  local mw = math.floor((CW - (#K.MODIFIERS - 1) * 4) / #K.MODIFIERS)
  for i, m in ipairs(K.MODIFIERS) do
    local btn = W.Button(bar, modName(m), mw, 22, function()
      modIndex = i
      for j, o in ipairs(mods) do o:SetActive(j == i) end
      refreshAll()
    end)
    btn:SetPoint("LEFT", (i - 1) * (mw + 4), 0)
    btn:SetActive(i == 1)
    mods[i] = btn
  end

  -- Klavye
  local board = CreateFrame("Frame", nil, c)
  board:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -10)
  board:SetPoint("RIGHT", c, "RIGHT", 0, 0)
  local y = 0
  for r, row in ipairs(K.ROWS) do
    local units = 0
    for _, def in ipairs(row) do units = units + (def[3] or 1) end
    local width = units * KEY + (units - 1) * GAP
    local x = math.max(0, math.floor((CW - width) / 2))
    for _, def in ipairs(row) do
      local b = makeKey(board, def, x, y)
      x = x + b:GetWidth() + GAP
    end
    y = y + KEY + GAP + (r == 1 and 8 or 0) + (r == #K.ROWS - 1 and 8 or 0)
  end
  board:SetHeight(y)

  -- Açıklama ve durum
  local info = W.Panel("Frame", c, nil, { 0.06, 0.1, 0.12, 1 }, { 0.2, 0.4, 0.5, 1 })
  info:SetPoint("TOPLEFT", board, "BOTTOMLEFT", 0, -8)
  info:SetPoint("RIGHT", c, "RIGHT", 0, 0)
  info:SetHeight(64)
  local it = W.Text(info, L["Büyü kitabını (P), çantanı, makro penceresini veya binek listesini aç; bir büyüyü, eşyayı, makroyu ya da bineği tutup bir tuşun üstüne bırak."]
    .. "\n" .. L["Sağ tık: tuşu boşalt. Üstteki düğmeler: Shift / Ctrl / Alt ile basılan tuşlar."]
    .. "\n|cff88ccff" .. L["Oyunun kendi tuş atama ayarına kaydedilir; savaşta değiştirilemez."] .. "|r", 11, C.text)
  it:SetWordWrap(true)
  it:SetPoint("TOPLEFT", 8, -7)
  it:SetPoint("RIGHT", -8, 0)
  it:SetWidth(CW - 16)
  info:SetHeight(math.max(64, (it:GetStringHeight() or 50) + 14))
  status = W.Text(c, "", 12, C.dim)
  status:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 2, -8)
  status:SetPoint("RIGHT", c, "RIGHT", 0, 0)
end

local function refresh() refreshAll() end

F.UI:AddTab("keys", "Tuşlar", build, refresh)
F:On("FAL_KEYS_UPDATED", function() if #keys > 0 then refreshAll() end end)

-- /igitus: Tuşlar sekmesini aç
SLASH_IGIGALKEYS1 = "/igitus"
SLASH_IGIGALKEYS2 = "/igikeys"
SlashCmdList.IGIGALKEYS = function() F.UI:Show("keys") end
