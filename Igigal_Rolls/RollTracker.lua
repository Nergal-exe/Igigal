-- Zar takip penceresi: zar sırasında açılan küçük pencere. Her eşya için bir kart:
-- kim Need, kim Greed attı (zarlarıyla), kim pas geçti, kim hâlâ seçmedi, kim kazandı.
-- Blizzard'ın zar pencerelerine DOKUNMAZ; kendi ayrı penceresidir. Zar atmaz.
local F = Igigal
local W = F.W
local C = W.C
local R = F.Rolls
local L = F.L
local T = {}
F.RollTracker = T

local WIDTH = 300
local HEAD = 44
local LINE = 16
local MAX_ROWS = 12
local MAX_CARDS = 3

local frame
local cards = {}

local function colored(name, class) return F.ClassColor(class) .. (name or "?") .. "|r" end

local function newCard(parent)
  local c = W.Panel("Frame", parent, nil, { 0.06, 0.065, 0.08, 0.95 }, C.edge)
  c:SetWidth(WIDTH)
  c:EnableMouse(true)
  c:SetScript("OnEnter", function(self) if self.drop then self.drop.hold = true end end)
  c:SetScript("OnLeave", function(self)
    if self.drop and not self:IsMouseOver() then
      self.drop.hold = nil
      if self.drop.done then self.drop.doneAt = F.Now() end
    end
  end)

  c.iconBtn = CreateFrame("Button", nil, c)
  c.iconBtn:SetSize(32, 32)
  c.iconBtn:SetPoint("TOPLEFT", 6, -6)
  c.icon = c.iconBtn:CreateTexture(nil, "ARTWORK")
  c.icon:SetAllPoints()
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  c.iconBtn:SetScript("OnEnter", function(self)
    local d = self:GetParent().drop
    if d then d.hold = true W.ItemTip(self, d.link) end
  end)
  c.iconBtn:SetScript("OnLeave", function(self)
    W.HideTip()
    local card = self:GetParent()
    if card.drop and not card:IsMouseOver() then card.drop.hold = nil end
  end)
  c.iconBtn:SetScript("OnClick", function(self)
    local d = self:GetParent().drop
    if d then W.ItemClick(d.link) end
  end)

  c.name = W.Text(c, "", 13, C.text)
  c.name:SetPoint("TOPLEFT", c.iconBtn, "TOPRIGHT", 7, -1)
  c.name:SetPoint("RIGHT", c, "RIGHT", -48, 0)
  c.status = W.Text(c, "", 11, C.dim)
  c.status:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3)
  c.status:SetPoint("RIGHT", c, "RIGHT", -8, 0)

  c.barBg = W.Solid(c, { 1, 1, 1, 0.06 }, "ARTWORK")
  c.barBg:SetHeight(3)
  c.barBg:SetPoint("TOPLEFT", 6, -HEAD + 2)
  c.barBg:SetPoint("TOPRIGHT", -6, -HEAD + 2)
  c.bar = W.Solid(c, { C.gold[1], C.gold[2], C.gold[3], 0.8 }, "OVERLAY")
  c.bar:SetHeight(3)
  c.bar:SetPoint("TOPLEFT", c.barBg, "TOPLEFT")

  c.close = W.Close(c, function()
    if c.drop then R:Dismiss(c.drop) end
  end)
  c.close:SetPoint("TOPRIGHT", -2, -2)
  c.share = W.IconButton(c, "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up", 18, function()
    if c.drop then R:Share(c.drop) end
  end, L["Sonucu paylaş"], L["Kazananı grup sohbetine yazar (ayarlardan 'sadece bana' yapılabilir)."])
  c.share:SetPoint("RIGHT", c.close, "LEFT", -2, 0)

  c.rows = {}
  return c
end

local function rowAt(c, i)
  local r = c.rows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, c)
  r:SetHeight(LINE)
  r:SetPoint("TOPLEFT", 10, -HEAD - 4 - (i - 1) * LINE)
  r:SetPoint("RIGHT", c, "RIGHT", -10, 0)
  r.left = W.Text(r, "", 12, C.text)
  r.left:SetPoint("LEFT")
  r.left:SetWidth(170)
  r.right = W.Text(r, "", 12, C.text, "RIGHT")
  r.right:SetPoint("RIGHT")
  r.right:SetWidth(110)
  r.mark = W.Solid(r, { C.gold[1], C.gold[2], C.gold[3], 0.12 }, "BACKGROUND")
  r.mark:SetAllPoints()
  c.rows[i] = r
  return r
end

local function nameList(list, max)
  local parts = {}
  for i, p in ipairs(list) do
    if i > max then
      parts[#parts + 1] = ("+%d"):format(#list - max)
      break
    end
    parts[#parts + 1] = colored(p.name, p.class)
  end
  return table.concat(parts, ", ")
end

local function fillCard(c, d)
  c.drop = d
  c.icon:SetTexture(d.icon or W.ICON.question)
  local name = d.name or (d.link and d.link:match("%[(.-)%]")) or "?"
  c.name:SetText(F.QualityColor(d.quality) .. name .. "|r" .. (d.demo and " |cffff9955[TEST]|r" or "")
    .. (d.bop == false and " |cffff5544BoE|r" or ""))

  local rolled, waiting, passed = R.Sorted(d)
  -- durum satırı
  if d.allPassed then
    c.status:SetText("|cff999999" .. L["Herkes pas geçti"] .. "|r")
  elseif d.winner then
    local wp
    for _, p in ipairs(d.players) do if p.winner then wp = p end end
    local how = wp and R.KIND_TEXT[wp.kind] or ""
    if wp and wp.roll then how = how .. " " .. wp.roll end
    local before = R:WinsBefore(d.winner.name, d)
    c.status:SetText("|cffffcc33" .. L["Kazanan:"] .. "|r " .. colored(d.winner.name, d.winner.class) .. " |cffaaaaaa" .. how .. "|r"
      .. (before > 0 and (" |cff888888(" .. L["daha önce %d eşya"]:format(before) .. ")|r") or ""))
  else
    local total = #d.players
    local picked = total - #waiting
    c.status:SetText((L["Seçim:"] .. " |cffffffff%d/%d|r   |cffff6655Need %d|r  |cffffd040Greed %d|r  |cff8c8c94" .. L["Pas"] .. " %d|r"):format(
      picked, total, (function() local n = 0 for _, p in ipairs(rolled) do if p.kind == "need" then n = n + 1 end end return n end)(),
      (function() local n = 0 for _, p in ipairs(rolled) do if p.kind ~= "need" then n = n + 1 end end return n end)(),
      #passed))
  end
  c.share:SetShown((d.winner or d.allPassed) and true or false)

  -- satırlar: önce zar atanlar
  local i = 0
  for _, p in ipairs(rolled) do
    if i >= MAX_ROWS then break end
    i = i + 1
    local r = rowAt(c, i)
    local wins = R:WinsBefore(p.name, d)
    r.left:SetText((p.winner and "|cffffcc33» |r" or "") .. colored(p.name, p.class)
      .. (p.isSelf and (" |cff888888(" .. L["sen"] .. ")|r") or "") .. (wins > 0 and (" |cff777777[%d]|r"):format(wins) or ""))
    r.right:SetText(W.KindText(p.kind, p.roll or (d.done and nil or "|cff666666…|r")))
    r.mark:SetShown(p.winner and true or false)
    r:Show()
  end
  if #rolled > MAX_ROWS then
    i = i + 1
    local r = rowAt(c, i)
    r.left:SetText("|cff777777" .. L["+%d kişi daha (Zarlar sekmesinde tamamı)"]:format(#rolled - MAX_ROWS) .. "|r")
    r.right:SetText("")
    r.mark:Hide()
    r:Show()
  end
  if #passed > 0 then
    i = i + 1
    local r = rowAt(c, i)
    r.left:SetText(W.Inline(W.ICON.pass, 12) .. " |cff8c8c94" .. L["Pas"] .. ":|r " .. nameList(passed, 6))
    r.left:SetWidth(WIDTH - 20)
    r.right:SetText("")
    r.mark:Hide()
    r:Show()
  end
  if #waiting > 0 and not d.done then
    i = i + 1
    local r = rowAt(c, i)
    r.left:SetText("|cff777777" .. L["Bekleyen:"] .. "|r " .. nameList(waiting, 6))
    r.left:SetWidth(WIDTH - 20)
    r.right:SetText("")
    r.mark:Hide()
    r:Show()
  end
  for k = i + 1, #c.rows do c.rows[k]:Hide() end
  -- satır genişliklerini geri ayarla (pas/bekleyen satırı genişletilmiş olabilir)
  for k = 1, i do
    local r = c.rows[k]
    if r.right:GetText() ~= "" then r.left:SetWidth(170) end
  end
  if i == 0 then
    i = 1
    local r = rowAt(c, 1)
    r.left:SetText("|cff777777" .. L["Seçimler bekleniyor…"] .. "|r")
    r.right:SetText("")
    r.mark:Hide()
    r:Show()
  end
  c:SetHeight(HEAD + 8 + i * LINE + 4)
end

local function updateBars()
  for _, c in ipairs(cards) do
    local d = c:IsShown() and c.drop
    if d then
      local w = WIDTH - 12
      if d.done then
        c.bar:SetWidth(w)
        c.bar:SetColorTexture(C.green[1], C.green[2], C.green[3], 0.6)
      elseif d.rollEnds and d.rollTime and d.rollTime > 0 then
        local left = math.max(0, d.rollEnds - F.Now())
        c.bar:SetWidth(math.max(1, w * left / d.rollTime))
        c.bar:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.8)
      else
        c.bar:SetWidth(1)
      end
    end
  end
end

local function create()
  frame = CreateFrame("Frame", "IgigalRollTracker", UIParent)
  frame:SetSize(WIDTH, 20)
  frame:SetFrameStrata("HIGH")
  frame:SetClampedToScreen(true)
  frame:Hide()

  local head = W.Panel("Frame", frame, nil, { 0.1, 0.09, 0.07, 0.95 }, C.edge)
  head:SetPoint("TOPLEFT")
  head:SetPoint("TOPRIGHT")
  head:SetHeight(20)
  head.text = W.Text(head, W.Inline(W.ICON.need, 13) .. " |cffffcc33" .. L["Zar Takibi"] .. "|r  |cff777777(" .. L["sürükle"] .. ")|r", 11, C.text)
  head.text:SetPoint("LEFT", 6, 0)
  local close = W.Close(head, function()
    T.forced = nil
    frame:Hide()
  end)
  close:SetPoint("RIGHT", 0, 0)
  local book = W.IconButton(head, "Interface\\Icons\\INV_Misc_Book_09", 16, function() F.UI:Show("rolls") end,
    L["Zar geçmişi"], L["Bu zindandaki tüm zarlar."])
  book:SetPoint("RIGHT", close, "LEFT", -2, 0)
  W.Movable(frame, "tracker", head)
  frame.head = head

  frame.empty = W.Panel("Frame", frame, nil, { 0.06, 0.065, 0.08, 0.95 }, C.edge)
  frame.empty:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
  frame.empty:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, -2)
  frame.empty:SetHeight(40)
  local et = W.Text(frame.empty, L["Şu an zar yok. Test için: /fal test"], 11, C.dim, "CENTER")
  et:SetPoint("CENTER")

  local acc = 0
  frame:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    updateBars()
    if acc >= 1 then
      acc = 0
      if R:Prune() then T:Refresh() end
    end
  end)
  T:ResetPos(true)
  T:ApplyScale()
end

function T:ResetPos(keepSaved)
  if not frame then return end
  if keepSaved then
    W.RestorePos(frame, "tracker", "BOTTOMLEFT", "BOTTOM", 170, 260)
  else
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOM", 170, 260)
  end
end

function T:ApplyScale()
  if frame then frame:SetScale(tonumber(F.Get("rollTrackerScale")) or 1) end
end

function T:Refresh()
  if not frame then create() end
  local list = R:Visible()
  local shown = 0
  local y = -22
  -- en yeni üstte
  for idx = #list, math.max(1, #list - MAX_CARDS + 1), -1 do
    shown = shown + 1
    local c = cards[shown]
    if not c then
      c = newCard(frame)
      cards[shown] = c
    end
    fillCard(c, list[idx])
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, y)
    y = y - c:GetHeight() - 4
    c:Show()
  end
  for k = shown + 1, #cards do
    cards[k]:Hide()
    cards[k].drop = nil
  end
  frame.empty:SetShown(shown == 0)
  frame:SetHeight(math.max(20, -y))
  if shown > 0 then
    if F.Get("rollTracker") or T.forced then frame:Show() end
  elseif not T.forced then
    frame:Hide()
  end
  updateBars()
end

function T:ForceShow()
  if not frame then create() end
  T.forced = true
  frame:Show()
  T:Refresh()
end

F:On("FAL_ROLLS_CHANGED", function() T:Refresh() end)
F:On("FAL_SETTING", function(key)
  if key == "rollTrackerScale" then T:ApplyScale() end
  if key == "rollMinQuality" or key == "rollTracker" then T:Refresh() end
end)
