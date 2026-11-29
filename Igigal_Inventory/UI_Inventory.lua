-- Envanter görünümü:
--   1) Oyunun meslek penceresinin yanında "Malzemeler nerede?" paneli: seçili tarifin her
--      malzemesi için çantanda, bankanda, postanda, hesap bankasında ve alt karakterlerinde kaç
--      tane olduğu; "Bankadan al / Alt karakterden getir / Eksik" özeti.
--   2) Eşya ipucuna (tooltip) "kimde kaç tane" satırları.
-- Oyunun penceresini değiştirmez: panel ayrı bir çerçevedir, sadece yanına konur.
local F = Igigal
local W = F.W
local C = W.C
local L = F.L
local INV = F.Inventory
local call, readable = F.call, F.readable

-- Yer adları --------------------------------------------------------------------------------

-- Küçük harfli yer adı (alt karakter satırları) ve büyük harfli (senin satırların).
local function fromLow(k)
  if k == "bags" then return L["çanta"] elseif k == "bank" then return L["banka"] end
  return L["posta"]
end
local function fromCap(k)
  if k == "bags" then return L["Çanta"] elseif k == "bank" then return L["Banka"] end
  return L["Posta"]
end

local function whoColor(w)
  if w.me then return "|cffffcc33" end
  if w.account then return "|cff66bbff" end
  return F.ClassColor(w.class) or "|cffffffff"
end

-- "Çanta 1 · Banka 2" (bir yer için)
local function partsText(w)
  local parts = {}
  if w.bags > 0 then parts[#parts + 1] = (w.account and L["Banka"] or L["Çanta"]) .. " " .. w.bags end
  if w.bank > 0 then parts[#parts + 1] = L["Banka"] .. " " .. w.bank end
  if w.mail > 0 then parts[#parts + 1] = L["Posta"] .. " " .. w.mail end
  return table.concat(parts, " · ")
end

-- Seçili tarifi oku -------------------------------------------------------------------------

-- Dönüş: anahtar, ad, ürün itemID, { { id, n, name } } veya nil
local function modernRecipe()
  local pf = _G.ProfessionsFrame
  if not (pf and pf:IsShown()) then return nil end
  local ok, ri = pcall(function()
    local sf = pf.CraftingPage and pf.CraftingPage.SchematicForm
    return sf and sf.GetRecipeInfo and sf:GetRecipeInfo()
  end)
  local id = ok and type(ri) == "table" and readable(ri.recipeID)
  if type(id) ~= "number" then return nil end
  local sch = type(C_TradeSkillUI) == "table" and call(C_TradeSkillUI.GetRecipeSchematic, id, false)
  if type(sch) ~= "table" then return nil end
  local list = {}
  for _, slot in ipairs(readable(sch.reagentSlotSchematics) or {}) do
    local basic = slot.reagentType == nil or slot.reagentType == 1
    local r1 = type(slot.reagents) == "table" and slot.reagents[1]
    if basic and type(r1) == "table" and readable(r1.itemID) then
      list[#list + 1] = { id = readable(r1.itemID), n = readable(slot.quantityRequired) or 1 }
    end
  end
  return "m" .. id, readable(sch.name) or readable(ri.name), readable(sch.outputItemID), list, pf
end

local function classicRecipe(frameName, selFn, infoFn, numFn, reagentFn, linkFn)
  local frame = _G[frameName]
  if not (frame and frame:IsShown()) or type(_G[selFn]) ~= "function" then return nil end
  local idx = readable(call(_G[selFn]))
  if type(idx) ~= "number" or idx <= 0 then return nil end
  local name = readable(call(_G[infoFn], idx))
  local n = readable(call(_G[numFn], idx)) or 0
  local list = {}
  for r = 1, n do
    local rname, _, rcount = call(_G[reagentFn], idx, r)
    local id = F.ItemID(readable(call(_G[linkFn], idx, r)))
    list[#list + 1] = { id = id, n = readable(rcount) or 1, name = readable(rname) }
  end
  return frameName .. idx .. (name or ""), name, nil, list, frame
end

local function currentRecipe()
  local key, name, out, list, host = modernRecipe()
  if key then return key, name, out, list, host end
  key, name, out, list, host = classicRecipe("TradeSkillFrame", "GetTradeSkillSelectionIndex", "GetTradeSkillInfo",
    "GetTradeSkillNumReagents", "GetTradeSkillReagentInfo", "GetTradeSkillReagentItemLink")
  if key then return key, name, out, list, host end
  return classicRecipe("CraftFrame", "GetCraftSelectionIndex", "GetCraftInfo",
    "GetCraftNumReagents", "GetCraftReagentInfo", "GetCraftReagentItemLink")
end

-- Panel -------------------------------------------------------------------------------------

local MAX_ROWS = 10
local ROW_H = 34
local panel = W.Panel("Frame", UIParent, "IgigalInventoryPanel")
panel:SetSize(310, 200)
panel:SetFrameStrata("HIGH")
panel:SetClampedToScreen(true)
panel:Hide()
local built = false

local function build()
  if built then return end
  built = true
  panel.title = W.Text(panel, L["Malzemeler nerede?"], 14, C.gold)
  panel.title:SetPoint("TOPLEFT", 10, -8)
  panel.recipe = W.Text(panel, "", 11, C.dim)
  panel.recipe:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -2)
  panel.recipe:SetPoint("RIGHT", -28, 0)
  local close = W.Close(panel, function() panel.closedFor = panel.key panel:Hide() end)
  close:SetPoint("TOPRIGHT", -4, -4)
  panel.rows = {}
  for i = 1, MAX_ROWS do
    local r = CreateFrame("Button", nil, panel)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", 8, -42 - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", -8, 0)
    r.bg = W.Solid(r, (i % 2 == 0) and C.rowAlt or C.row, "BACKGROUND")
    r.bg:SetAllPoints()
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(22, 22)
    r.icon:SetPoint("LEFT", 2, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = W.Text(r, "", 12, C.text)
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 2)
    r.name:SetPoint("RIGHT", -50, 0)
    r.count = W.Text(r, "", 12, C.text, "RIGHT")
    r.count:SetPoint("TOPRIGHT", -2, -3)
    r.where = W.Text(r, "", 10, C.dim)
    r.where:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.where:SetPoint("RIGHT", -2, 0)
    r:SetScript("OnEnter", function(self)
      if not self.id then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetItemByID, GameTooltip, self.id)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:Hide()
    panel.rows[i] = r
  end
  panel.summary = W.Text(panel, "", 11, C.text)
  panel.summary:SetWordWrap(true)
  panel.summary:SetJustifyV("TOP")
  panel.summary:SetPoint("LEFT", 10, 0)
  panel.summary:SetPoint("RIGHT", -10, 0)
end

local function itemLabel(id, fallback)
  local name, _, q = F.ItemBasics(id)
  return F.QualityColor(q) .. (name or fallback or ("#" .. tostring(id))) .. "|r", name or fallback or "?"
end

local function fill(name, list)
  build()
  panel.recipe:SetText(name or "")
  local bankFrom, altFrom, accountFrom, missing = {}, {}, {}, {}
  local craftable, allInBags = math.huge, true
  local n = math.min(#list, MAX_ROWS)
  for i, row in ipairs(panel.rows) do
    local g = list[i]
    if i <= n and g then
      row.id = g.id
      row.icon:SetTexture(g.id and F.ItemIcon(g.id) or W.ICON.question)
      local label, plain = itemLabel(g.id, g.name)
      row.name:SetText(label .. " |cffffffffx" .. g.n .. "|r")
      local a = INV:Allocate(g.id, g.n)
      local ok = a.missing == 0
      row.count:SetText((ok and "|cff55dd77" or "|cffff5544") .. math.min(a.have, 9999) .. "/" .. g.n .. "|r")
      craftable = math.min(craftable, math.floor(a.have / math.max(1, g.n)))
      local where = {}
      for _, t in ipairs(a.take) do
        local w = t.w
        if w.me then
          where[#where + 1] = fromCap(t.from) .. " " .. t.n
          if t.from ~= "bags" then
            allInBags = false
            bankFrom[#bankFrom + 1] = plain .. " x" .. t.n .. (t.from == "mail" and (" (" .. L["posta"] .. ")") or "")
          end
        elseif w.account then
          allInBags = false
          where[#where + 1] = L["Hesap bankası"] .. " " .. t.n
          accountFrom[#accountFrom + 1] = plain .. " x" .. t.n
        else
          allInBags = false
          where[#where + 1] = whoColor(w) .. w.label .. "|r: " .. fromLow(t.from) .. " " .. t.n
          altFrom[w.label] = altFrom[w.label] or { w = w, items = {} }
          table.insert(altFrom[w.label].items, plain .. " x" .. t.n .. " (" .. fromLow(t.from) .. ")")
        end
      end
      if a.missing > 0 then
        allInBags = false
        where[#where + 1] = "|cffff5544" .. L["Eksik"] .. " " .. a.missing .. "|r"
        local unit = F.Price and F.Price.CraftUnit and F.Price.CraftUnit(g.id, "reagent")
        missing[#missing + 1] = plain .. " x" .. a.missing .. (unit and ("  (" .. F.Money(unit * a.missing, true) .. ")") or "")
      end
      row.where:SetText(#where > 0 and table.concat(where, "  ·  ") or "")
      row:Show()
    else
      row.id = nil
      row:Hide()
    end
  end
  if #list == 0 then craftable = 0 end

  local lines = {}
  if #list == 0 then
    lines[#lines + 1] = "|cff999999" .. L["Bu tarif malzeme istemiyor."] .. "|r"
  elseif allInBags then
    lines[#lines + 1] = "|cff55dd77" .. L["Hepsi çantanda: üretebilirsin."] .. "|r"
  end
  if #list > 0 and craftable > 0 and craftable < math.huge then
    lines[#lines + 1] = L["Bütün yerlerdekiyle yapılabilir:"] .. " |cffffffff" .. craftable .. "|r"
  end
  if #bankFrom > 0 then
    lines[#lines + 1] = "|cffffcc33" .. L["Bankadan al:"] .. "|r " .. table.concat(bankFrom, ", ")
  end
  if #accountFrom > 0 then
    lines[#lines + 1] = "|cff66bbff" .. L["Hesap bankasından al:"] .. "|r " .. table.concat(accountFrom, ", ")
  end
  for label, e in pairs(altFrom) do
    lines[#lines + 1] = L["%s karakterinden getir:"]:format(whoColor(e.w) .. label .. "|r") .. " " .. table.concat(e.items, ", ")
      .. " |cff777777(" .. INV.Age(e.w.at) .. ")|r"
  end
  if #missing > 0 then
    lines[#lines + 1] = "|cffff5544" .. L["Eksik:"] .. "|r " .. table.concat(missing, ", ")
  end
  if not INV:BankKnown() then
    lines[#lines + 1] = "|cff999999" .. L["Bankanı bir kez aç; bankadakiler de sayılsın."] .. "|r"
  end
  panel.summary:ClearAllPoints()
  panel.summary:SetPoint("TOPLEFT", 10, -48 - n * ROW_H)
  panel.summary:SetPoint("RIGHT", -10, 0)
  panel.summary:SetText(table.concat(lines, "\n"))
  local h = 52 + n * ROW_H + (panel.summary:GetStringHeight() or 0) + 12
  panel:SetHeight(math.max(90, h))
end

local lastKey, lastHost
local function update(force)
  if not F.Get("invProfPanel") then panel:Hide() return end
  local key, name, _, list, host = currentRecipe()
  if not key then panel:Hide() lastKey = nil return end
  if panel.closedFor == key then return end
  panel.closedFor = nil
  if host ~= lastHost or not panel:IsShown() then
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
    lastHost = host
  end
  if force or key ~= lastKey or not panel:IsShown() then
    lastKey = key
    panel.key = key
    local ok, err = pcall(fill, name, list)
    if not ok then F.LogError("inventory panel", err) return end
  end
  panel:Show()
end

-- Meslek penceresi açıkken seçili tarifi takip et (pencereye kanca atmadan, sadece okuyarak).
local poll = CreateFrame("Frame")
local acc = 0
poll:SetScript("OnUpdate", function(_, dt)
  acc = acc + dt
  if acc < 0.3 then return end
  acc = 0
  local anyOpen = (_G.ProfessionsFrame and _G.ProfessionsFrame:IsShown())
    or (_G.TradeSkillFrame and _G.TradeSkillFrame:IsShown())
    or (_G.CraftFrame and _G.CraftFrame:IsShown())
  if anyOpen then
    update(false)
  elseif panel:IsShown() then
    panel:Hide()
    lastKey = nil
  end
end)
F:On("FAL_INVENTORY_UPDATED", function() if panel:IsShown() then update(true) end end)
F:On("FAL_PRICES_UPDATED", function() if panel:IsShown() then update(true) end end)
F:On("FAL_SETTING", function(key) if key and key:find("^inv") then update(true) end end)

-- Eşya ipucu ---------------------------------------------------------------------------------
-- Oyunun ipucu yazı tipinde Türkçe harfler yok: Türkçe seçiliyse bu satırlar ğ->g, ş->s gibi
-- sadeleştirilir (F.ChatSafe).

local function addLines(tt, id)
  if not F.Get("invTooltip") or type(id) ~= "number" or not tt or type(tt.AddDoubleLine) ~= "function" then return end
  local list = INV:Where(id)
  if #list == 0 then return end
  local total = 0
  for _, w in ipairs(list) do total = total + w.total end
  tt:AddDoubleLine(F.ChatSafe("Igigal: " .. L["toplam"]), tostring(total), 1, 0.82, 0.25, 1, 1, 1)
  for i, w in ipairs(list) do
    if i > 8 then break end
    local right = partsText(w)
    if not w.me and not w.account and (F.Clock() - (w.at or 0)) > 3600 then
      right = right .. "  |cff777777" .. INV.Age(w.at) .. "|r"
    end
    tt:AddDoubleLine(F.ChatSafe("  " .. whoColor(w) .. (w.me and (L["Sen"] .. " (" .. w.label .. ")") or w.label) .. "|r"),
      F.ChatSafe(right), 1, 1, 1, 0.85, 0.85, 0.85)
  end
end

local hooked = false
local function hookTooltips()
  if hooked then return end
  hooked = true
  if type(TooltipDataProcessor) == "table" and type(TooltipDataProcessor.AddTooltipPostCall) == "function"
    and type(Enum) == "table" and Enum.TooltipDataType and Enum.TooltipDataType.Item then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
      if tt == W.Tooltip then return end
      local id = type(data) == "table" and readable(data.id)
      pcall(addLines, tt, id)
    end)
    return
  end
  for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
    if tt and tt.HookScript then
      tt:HookScript("OnTooltipSetItem", function(self)
        local ok, _, link = pcall(self.GetItem, self)
        if ok then pcall(addLines, self, F.ItemID(readable(link))) end
      end)
    end
  end
end

F:OnReady(hookTooltips)

-- /igi envanter: bu karakteri şimdi say
SLASH_IGIGALINV1 = "/igienv"
SlashCmdList.IGIGALINV = function()
  INV:ScanBags()
  F.Print(L["çanta sayıldı. Bankayı saymak için bankayı aç."])
end
