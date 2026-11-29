-- Minimap butonu: sol tık ana pencere, sağ tık zar takibi, sürükle: yer değiştir.
local F = Igigal
local W = F.W
local GameTooltip = W.Tooltip -- Türkçe harfli kendi ipucumuz
local L = F.L
local M = {}
F.Minimap = M

local button

local function place()
  if not button or not Minimap then return end
  local angle = math.rad((F.db and F.db.minimap and F.db.minimap.angle) or 200)
  local r = (Minimap:GetWidth() / 2) + 6
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function create()
  if button or not Minimap then return end
  button = CreateFrame("Button", "IgigalMinimapButton", Minimap)
  button:SetSize(32, 32)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local icon = button:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER", 0, 1)
  icon:SetTexture(W.ICON.logo)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetSize(54, 54)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

  button:SetScript("OnClick", function(_, b)
    if b == "RightButton" then
      if F.RollTracker then F.RollTracker:ForceShow() else F.UI:Toggle() end
    else
      F.UI:Toggle()
    end
  end)
  button:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(F.PREFIX)
    if F.Fishing then
      local s = F.Fishing:Session()
      local sum = F.Fishing:Summary(s)
      GameTooltip:AddDoubleLine(L["Oturum"], F.Duration(s.elapsed), 0.7, 0.7, 0.7, 1, 1, 1)
      GameTooltip:AddDoubleLine(L["Yakalama / sandık"], s.catches .. " / " .. s.trunks, 0.7, 0.7, 0.7, 1, 1, 1)
      GameTooltip:AddDoubleLine(L["Değer"], F.Money(sum.total, true), 0.7, 0.7, 0.7)
      if sum.perHour then GameTooltip:AddDoubleLine(L["Saatlik"], F.Money(sum.perHour, true), 0.7, 0.7, 0.7) end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|cffffcc33" .. L["Sol tık:"] .. "|r " .. L["ana pencere"], 0.9, 0.9, 0.9)
    GameTooltip:AddLine("|cffffcc33" .. L["Sağ tık:"] .. "|r " .. L["zar takibi"], 0.9, 0.9, 0.9)
    GameTooltip:AddLine("|cffffcc33" .. L["Sürükle:"] .. "|r " .. L["yerini değiştir"], 0.9, 0.9, 0.9)
    if F.Finder and F.Finder.query then GameTooltip:AddLine("|cffffcc33" .. L["Hedef:"] .. "|r " .. F.Finder.query, 0.9, 0.9, 0.9) end
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", W.HideTip)
  button:SetScript("OnDragStart", function(self)
    if F.Get("locked") then return end
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      cx, cy = cx / scale, cy / scale
      F.db.minimap.angle = math.deg(math.atan2(cy - my, cx - mx)) % 360
      place()
    end)
  end)
  button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  place()
end

function M:Update()
  create()
  if button then button:SetShown(not F.Get("minimapHide")) end
end

F:On("FAL_LOGIN", function() M:Update() end)
