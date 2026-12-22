-- Ana pencere: başlık ve sekmeler (Balıkçılık / Balık Geçmişi / Zarlar / Meslekler / Hedef / Ayarlar).
local F = Igigal
local W = F.W
local C = W.C
local L = F.L
local UI = { tabs = {}, order = {} }
F.UI = UI

UI.WIDTH, UI.HEIGHT = 620, 600
UI.CONTENT_W = UI.WIDTH - 18 -- sekme içeriğinin genişliği

-- Modüller sekmelerini buraya ekler: build(content) bir kez, refresh(content) her yenilemede.
-- title: çeviri anahtarı (gösterirken çevrilir).
local TAB_ORDER = { fish = 10, history = 20, rolls = 30, craft = 40, finder = 50, sparkles = 55, markping = 57, keys = 60, settings = 90 }
function UI:AddTab(key, title, build, refresh)
  self.tabs[key] = { key = key, title = title, build = build, refresh = refresh }
  self.order[#self.order + 1] = key
  table.sort(self.order, function(a, b) return (TAB_ORDER[a] or 60) < (TAB_ORDER[b] or 60) end)
end

local function create()
  local f = W.Panel("Frame", UIParent, "IgigalMainFrame", C.bg, C.edge)
  f:SetSize(UI.WIDTH, UI.HEIGHT)
  f:SetFrameStrata("MEDIUM")
  f:SetToplevel(true)
  f:Hide()
  W.RestorePos(f, "main", "RIGHT", "RIGHT", -80, 0)
  table.insert(UISpecialFrames, "IgigalMainFrame") -- ESC ile kapanır

  -- Başlık şeridi
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT", 1, -1)
  head:SetPoint("TOPRIGHT", -1, -1)
  head:SetHeight(54)
  local hbg = W.Solid(head, { 0.1, 0.09, 0.07, 1 })
  hbg:SetAllPoints()
  local line = W.Solid(head, { C.gold[1], C.gold[2], C.gold[3], 0.35 }, "ARTWORK")
  line:SetHeight(1)
  line:SetPoint("BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT")
  W.Movable(f, "main", head)

  local logo = head:CreateTexture(nil, "ARTWORK")
  logo:SetSize(50, 50)
  logo:SetPoint("LEFT", 6, 0)
  logo:SetTexture(W.ICON.logo)

  local title = W.Text(head, "|cffffcc33Igigal|r", 22)
  title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 8, -7)
  f.sub = W.Text(head, "", 11, C.dim)
  f.sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
  f.sub:SetPoint("RIGHT", head, "RIGHT", -40, 0)

  local close = W.Close(head, function() f:Hide() end)
  close:SetPoint("TOPRIGHT", -4, -4)

  -- Sekmeler
  f.tabButtons = {}
  local tabBar = CreateFrame("Frame", nil, f)
  tabBar:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 8, -8)
  tabBar:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", -8, -8)
  tabBar:SetHeight(24)
  local n = #UI.order
  -- Sekme genişliği yazıya göre: uzun adlar (Fish History, Professions) taşmaz.
  local room, total, x = UI.WIDTH - 18 - (n - 1) * 4, 0, 0
  for _, key in ipairs(UI.order) do
    local b = W.Button(tabBar, L[UI.tabs[key].title], 10, 24, function() UI:Select(key) end)
    b.textW = b.label:GetStringWidth() or 40
    total = total + b.textW
    f.tabButtons[key] = b
  end
  local pad = (room - total) / n
  for _, key in ipairs(UI.order) do
    local tab, b = UI.tabs[key], f.tabButtons[key]
    local tw = pad >= 4 and (b.textW + pad) or (b.textW * room / total)
    if pad < 4 then b.label:SetFontObject(W.Font(10)) end
    b:SetWidth(tw)
    b:SetPoint("LEFT", x, 0)
    x = x + tw + 4
    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", tabBar, "BOTTOMLEFT", 0, -8)
    content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -9, 9)
    content:SetWidth(UI.CONTENT_W)
    content:Hide()
    tab.content = content
    local ok, err = pcall(tab.build, content)
    if not ok then F.LogError("UI " .. key, err) F.Print("|cffff4444UI|r (" .. key .. "): " .. tostring(err)) end
  end

  f:SetScript("OnShow", function() UI:Refresh() end)
  f:SetScript("OnHide", function() F:Fire("FAL_UI_HIDDEN") end)
  UI.frame = f
  UI:ApplyLook()
  return f
end

function UI:ApplyLook()
  local f = self.frame
  if not f then return end
  f:SetScale(tonumber(F.Get("scale")) or 1)
  f:SetAlpha(tonumber(F.Get("alpha")) or 1)
end

function UI:Frame() return self.frame or create() end

function UI:IsShown() return self.frame and self.frame:IsShown() end

function UI:Select(key)
  local f = self:Frame()
  if not self.tabs[key] then key = self.order[1] end
  self.current = key
  for k, tab in pairs(self.tabs) do
    tab.content:SetShown(k == key)
    f.tabButtons[k]:SetActive(k == key)
  end
  if F.db then F.db.lastTab = key end
  self:Refresh()
end

function UI:Show(key)
  local f = self:Frame()
  f:Show()
  self:Select(key or self.current or (F.db and F.db.lastTab) or "fish")
end

function UI:Toggle()
  local f = self:Frame()
  if f:IsShown() then f:Hide() else self:Show() end
end

-- Yenileme: sık gelen olaylarda saniyede en fazla birkaç kez.
local pending = false
function UI:Refresh()
  if not self:IsShown() then return end
  local tab = self.tabs[self.current]
  if tab and tab.refresh then
    local ok, err = pcall(tab.refresh, tab.content)
    if not ok then F.LogError("UI refresh " .. tostring(self.current), err) end
  end
  local src = F.Price.SourceName()
  self.frame.sub:SetText((src and ("|cff55dd77" .. L["%s bağlı"]:format(src) .. "|r")
    or ("|cffff9955" .. L["AH eklentisi yok, satıcı fiyatı"] .. "|r")) .. "  ·  v" .. F.VERSION)
end

function UI:Soon()
  if pending or not self:IsShown() then return end
  pending = true
  F.After(0.2, function()
    pending = false
    UI:Refresh()
  end)
end

-- Her olay sadece ilgili sekme açıksa yeniler (gereksiz hesap olmasın).
local WHO = {
  FAL_FISH_UPDATED = { fish = true, history = true },
  FAL_ROLLS_UPDATED = { rolls = true }, FAL_ROLLS_CHANGED = { rolls = true },
  FAL_CRAFT_UPDATED = { craft = true }, FAL_CRAFT_BAGS = { craft = true },
  FAL_FINDER_UPDATED = { finder = true },
  FAL_PRICES_UPDATED = { fish = true, history = true, craft = true },
}
for ev, tabs in pairs(WHO) do
  F:On(ev, function() if tabs[UI.current] then UI:Soon() end end)
end
F:On("FAL_SETTING", function(key)
  if key == "scale" or key == "alpha" then UI:ApplyLook() end
  UI:Soon()
end)
