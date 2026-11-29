-- Meslekler sekmesi: en kârlı üretimler, filtreler, tarif ayrıntısı, ters malzeme araması,
-- "üret mi al mı" karşılaştırması, alışveriş listesi ve üretim planı.
local F = Igigal
local W = F.W
local GameTooltip = W.Tooltip
local C = W.C
local L = F.L
local CR = F.Craft
local P = F.Price

local ROW = 22
local query = ""
local reagentFilter     -- ters arama: bu malzemeyi kullanan tarifler
local selected          -- ayrıntısı açık tarif anahtarı
local panelMode         -- "detail" | "plan" | nil

local SRC_TEXT = { ah = "AH", avg = "Ort.7g", vendorbuy = "Satıcı", vendorsell = "Satıcıya" }
-- Kaynak etiketi. AH fiyatında tazelik de yazılır:
--   yeşil "AH" + tik: son 1 saatte AH'de görüldü (AH'dekiyle aynı)
--   turuncu "AH 3g": AH eklentisinin 3 gün önceki taramasından (eski olabilir)
local function srcTag(src, id)
  if not src then return "" end
  if src == "ah" and id then
    local kind, v = P.Freshness(id)
    if kind == "live" then
      return "|cff55dd77" .. L["AH"] .. "|r" .. W.Inline("Interface\\RaidFrame\\ReadyCheck-Ready", 10)
    elseif kind == "days" and v >= 1 then
      return "|cffff9955" .. L["AH"] .. " " .. L["%dg"]:format(v) .. "|r"
    end
  end
  local col = (src == "ah" or src == "avg") and "|cff66bbff" or "|cffaaaaaa"
  return col .. L[SRC_TEXT[src] or src] .. "|r"
end

local function itemName(id, fallback)
  local name, _, q = F.ItemBasics(id)
  return F.QualityColor(q) .. (name or fallback or ("#" .. tostring(id))) .. "|r", name
end

local function pctText(p)
  if not p then return "|cff777777-|r" end
  local col = p > 0 and "|cff55dd77" or "|cffff5544"
  return col .. ("%d%%"):format(math.floor(p + 0.5)) .. "|r"
end

local function netText(v)
  if not v then return "|cff777777-|r" end
  return F.Money(v, true)
end

-- Ayrıntı / plan paneli (ana pencerenin sağına yapışık) ----------------------------------------------

local panel
local function buildPanel()
  local main = F.UI:Frame()
  panel = W.Panel("Frame", main, nil, C.bg, C.edge)
  panel:SetWidth(330)
  panel:SetPoint("TOPLEFT", main, "TOPRIGHT", 4, 0)
  panel:SetPoint("BOTTOMLEFT", main, "BOTTOMRIGHT", 4, 0)
  panel:Hide()
  panel.close = W.Close(panel, function() panelMode = nil panel:Hide() end)
  panel.close:SetPoint("TOPRIGHT", -4, -4)

  -- Ayrıntı görünümü
  local d = CreateFrame("Frame", nil, panel)
  d:SetPoint("TOPLEFT", 10, -10)
  d:SetPoint("BOTTOMRIGHT", -10, 10)
  panel.detail = d
  d.iconBtn = CreateFrame("Button", nil, d)
  d.iconBtn:SetSize(36, 36)
  d.iconBtn:SetPoint("TOPLEFT")
  d.icon = d.iconBtn:CreateTexture(nil, "ARTWORK")
  d.icon:SetAllPoints()
  d.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  d.iconBtn:SetScript("OnEnter", function(self) if self.link then W.ItemTip(self, self.link) end end)
  d.iconBtn:SetScript("OnLeave", W.HideTip)
  d.iconBtn:SetScript("OnClick", function(self) W.ItemClick(self.link) end)
  d.name = W.Text(d, "", 15, C.text)
  d.name:SetPoint("TOPLEFT", d.iconBtn, "TOPRIGHT", 8, -1)
  d.name:SetPoint("RIGHT", d, "RIGHT", -20, 0)
  d.prof = W.Text(d, "", 11, C.dim)
  d.prof:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -3)
  d.prof:SetPoint("RIGHT", d, "RIGHT", 0, 0)
  d.known = W.Text(d, "", 11, C.text)
  d.known:SetPoint("TOPLEFT", d.iconBtn, "BOTTOMLEFT", 0, -6)
  d.known:SetPoint("RIGHT", d, "RIGHT", 0, 0)
  d.made = W.Text(d, "", 11, C.dim)
  d.made:SetPoint("TOPLEFT", d.known, "BOTTOMLEFT", 0, -3)
  d.made:SetPoint("RIGHT", d, "RIGHT", 0, 0)

  local h = W.Header(d, L["Malzemeler"])
  h:SetPoint("TOPLEFT", d.made, "BOTTOMLEFT", 0, -4)
  h:SetPoint("RIGHT", d, "RIGHT", 0, 0)
  d.rows = {}
  for i = 1, 10 do
    local r = CreateFrame("Button", nil, d)
    r:SetHeight(20)
    r:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -2 - (i - 1) * 20)
    r:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    local hl = W.Solid(r, { 1, 0.82, 0.25, 0.08 }, "HIGHLIGHT")
    hl:SetAllPoints()
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(16, 16)
    r.icon:SetPoint("LEFT", 0, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = W.Text(r, "", 11, C.text)
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    r.name:SetWidth(150)
    r.unit = W.Text(r, "", 10, C.text, "RIGHT")
    r.unit:SetPoint("RIGHT", -70, 0)
    r.total = W.Text(r, "", 11, C.text, "RIGHT")
    r.total:SetPoint("RIGHT", 0, 0)
    r:SetScript("OnEnter", function(self)
      if not self.id then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id)
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(L["Tık: bu malzemeyi kullanan tarifler"], 1, 0.82, 0.25)
      GameTooltip:AddLine(L["Çantada:"] .. " " .. F.ItemCount(self.id), 0.8, 0.8, 0.8)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", W.HideTip)
    r:SetScript("OnClick", function(self)
      if not self.id then return end
      if IsModifiedClick and IsModifiedClick("CHATLINK") then
        local _, link = F.ItemBasics(self.id)
        W.ItemClick(link)
      else
        reagentFilter = self.id
        F.UI:Refresh()
      end
    end)
    d.rows[i] = r
  end

  d.sumHead = W.Header(d, L["Hesap"])
  d.sumHead:SetPoint("RIGHT", d, "RIGHT", 0, 0)
  d.lines, d.labels = {}, {}
  local labels = { L["Malzeme maliyeti"], L["Satış (birim × adet)"], L["AH kesintisi (%5)"], L["Net kâr"], L["Kâr %"], L["Fiyat güvenilirliği"] }
  for i, label in ipairs(labels) do
    local l = W.Text(d, label, 12, C.dim)
    l:SetPoint("TOPLEFT", d.sumHead, "BOTTOMLEFT", 0, -4 - (i - 1) * 18)
    local v = W.Text(d, "", 12, C.text, "RIGHT")
    v:SetPoint("TOP", l, "TOP", 0, 0)
    v:SetPoint("RIGHT", d, "RIGHT", 0, 0)
    d.lines[i] = v
    d.labels[i] = l
  end

  d.bvc = W.Panel("Frame", d, nil, C.panel, C.edgeSoft)
  d.bvc:SetPoint("TOPLEFT", d.labels[6], "BOTTOMLEFT", 0, -10)
  d.bvc:SetPoint("RIGHT", d, "RIGHT", 0, 0)
  d.bvc:SetHeight(64)
  d.bvcTitle = W.Text(d.bvc, L["Üret mi, al mı?"], 12, C.gold)
  d.bvcTitle:SetPoint("TOPLEFT", 8, -6)
  d.bvcText = W.Text(d.bvc, "", 11, C.text)
  d.bvcText:SetPoint("TOPLEFT", d.bvcTitle, "BOTTOMLEFT", 0, -3)
  d.bvcText:SetPoint("RIGHT", d.bvc, "RIGHT", -8, 0)
  d.bvcText:SetWordWrap(true)
  d.bvcText:SetJustifyV("TOP")
  d.bvcText:SetHeight(40)

  d.add1 = W.Button(d, L["Plana +1"], 90, 22, function() if selected then CR:PlanAdd(selected, 1) end end)
  d.add1:SetPoint("BOTTOMLEFT", 0, 0)
  d.add5 = W.Button(d, "+5", 40, 22, function() if selected then CR:PlanAdd(selected, 5) end end)
  d.add5:SetPoint("LEFT", d.add1, "RIGHT", 4, 0)
  d.usedBy = W.Button(d, L["Malzeme olarak ara"], 140, 22, function()
    local rec = selected and CR:DB().recipes[selected]
    if rec and rec.out then reagentFilter = rec.out F.UI:Refresh() end
  end, L["Malzeme olarak ara"], L["Bu ürünü malzeme olarak kullanan tarifleri listeler."])
  d.usedBy:SetPoint("BOTTOMRIGHT", 0, 0)
  d.refresh = W.Button(d, L["AH fiyatlarını yenile"], 200, 22, function()
    local rec = selected and CR:DB().recipes[selected]
    if not rec then return end
    local names, seen = {}, {}
    local function add(id)
      if not id or seen[id] then return end
      seen[id] = true
      if F.Get("craftUseVendor") and P.VendorBuy(id) then return end -- satıcıdan alınan malzeme
      local name = F.ItemBasics(id)
      if name then names[#names + 1] = name end
    end
    add(rec.out)
    for _, g in ipairs(rec.reagents or {}) do add(g.id) end
    local ok, msg = P.SearchInAH(names)
    if ok then F.Print(L["AH'de aranıyor:"] .. " " .. #names .. " " .. L["eşya. Sonuçlar gelince fiyatlar yeşil tikle işaretlenir."])
    elseif msg then F.Print(msg) end
  end, L["AH fiyatlarını yenile"], L["AH açıkken, bu tarifin ürününü ve malzemelerini Auctionator ile arar. Gelen en düşük fiyatlar hesaba girer; böylece eklenti ile AH aynı fiyatı gösterir."]
    .. "\n" .. L["Yeşil tik: fiyat AH'de şimdi görüldü. Turuncu 'AH 3g': 3 gün önceki taramadan."])
  d.refresh:SetPoint("BOTTOMLEFT", d.add1, "TOPLEFT", 0, 6)
  d.refresh:SetPoint("RIGHT", d, "RIGHT", 0, 0)

  -- Plan görünümü
  local p = CreateFrame("Frame", nil, panel)
  p:SetPoint("TOPLEFT", 10, -10)
  p:SetPoint("BOTTOMRIGHT", -10, 10)
  panel.plan = p
  p.title = W.Text(p, L["Üretim planı"], 15, C.gold)
  p.title:SetPoint("TOPLEFT")
  p.info = W.Text(p, "", 11, C.dim)
  p.info:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -3)
  p.list = W.List(p, 20, function(row)
    row.name = W.Text(row, "", 11, C.text)
    row.name:SetPoint("LEFT", 2, 0)
    row.name:SetWidth(170)
    row.qty = W.Text(row, "", 11, C.gold, "CENTER")
    row.qty:SetWidth(30)
    row.qty:SetPoint("RIGHT", -60, 0)
    row.minus = W.Button(row, "-", 18, 16, function(self) if self:GetParent().data then CR:PlanAdd(self:GetParent().data.rec.key, -1) end end)
    row.minus:SetPoint("RIGHT", row.qty, "LEFT", -2, 0)
    row.plus = W.Button(row, "+", 18, 16, function(self) if self:GetParent().data then CR:PlanAdd(self:GetParent().data.rec.key, 1) end end)
    row.plus:SetPoint("LEFT", row.qty, "RIGHT", 2, 0)
    row.net = W.Text(row, "", 10, C.text, "RIGHT")
    row.net:SetPoint("RIGHT", 0, 0)
    row:SetScript("OnClick", function(self) if self.data then selected = self.data.rec.key panelMode = "detail" F.UI:Refresh() end end)
  end, function(row, it)
    row.name:SetText((it.rec.name or "?"))
    row.qty:SetText(tostring(it.n))
    row.net:SetText(it.calc.net and netText(it.calc.net * it.n) or "|cff777777?|r")
  end)
  p.list:SetPoint("TOPLEFT", p.info, "BOTTOMLEFT", 0, -6)
  p.list:SetPoint("RIGHT", p, "RIGHT", 0, 0)
  p.list:SetHeight(120)
  p.list.empty:SetText(L["Plan boş. Bir tarifi seçip 'Plana +1' de."])
  p.list.empty:SetWidth(280)
  local mh = W.Header(p, L["Gereken malzemeler"])
  mh:SetPoint("TOPLEFT", p.list, "BOTTOMLEFT", 0, -6)
  mh:SetPoint("RIGHT", p, "RIGHT", 0, 0)
  local mcols = W.Text(p, F.Inventory and L["gerekli / her yerde / eksik"] or L["gerekli / çantada / eksik"], 9, C.dim, "RIGHT")
  mcols:SetPoint("BOTTOMRIGHT", mh, "BOTTOMRIGHT", 0, 5)
  p.mats = W.List(p, 20, function(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", 2, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.name = W.Text(row, "", 11, C.text)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.name:SetWidth(140)
    row.counts = W.Text(row, "", 11, C.text, "RIGHT")
    row.counts:SetPoint("RIGHT", -70, 0)
    row.cost = W.Text(row, "", 10, C.text, "RIGHT")
    row.cost:SetPoint("RIGHT", 0, 0)
    row:SetScript("OnEnter", function(self) if self.data and self.data.id then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.data.id)
      GameTooltip:Show()
    end end)
    row:SetScript("OnLeave", W.HideTip)
  end, function(row, m)
    row.icon:SetTexture(m.id and F.ItemIcon(m.id) or W.ICON.question)
    row.name:SetText(m.id and (itemName(m.id, m.name)) or (m.name or "?"))
    local miss = m.missing > 0 and ("|cffff5544" .. m.missing .. "|r") or "|cff55dd770|r"
    row.counts:SetText(("%d / %d / %s"):format(m.need, m.have, miss))
    row.cost:SetText(m.unit and F.Money(m.unit * m.missing, true) or "|cff777777?|r")
  end)
  p.mats:SetPoint("TOPLEFT", mh, "BOTTOMLEFT", 0, -2)
  p.mats:SetPoint("RIGHT", p, "RIGHT", 0, 0)
  p.mats:SetPoint("BOTTOM", p, "BOTTOM", 0, 120)
  p.mats.empty:SetText("")
  p.tot = {}
  local tl = { L["Toplam yatırım (tüm malzeme)"], L["Eksik malzeme maliyeti"], L["Beklenen satış (net)"], L["Toplam net kâr"] }
  for i, label in ipairs(tl) do
    local l = W.Text(p, label, 12, C.dim)
    l:SetPoint("BOTTOMLEFT", 0, 98 - (i - 1) * 18)
    local v = W.Text(p, "", 12, C.text, "RIGHT")
    v:SetPoint("BOTTOMRIGHT", 0, 98 - (i - 1) * 18)
    p.tot[i] = v
  end
  p.shop = W.Button(p, L["Alışveriş listesini yaz"], 170, 22, function() CR:PrintShopping() end,
    L["Alışveriş listesini yaz"], L["Eksik malzemeleri sadece SENİN sohbet pencerene yazar."])
  p.shop:SetPoint("BOTTOMLEFT", 0, 0)
  p.clear = W.Button(p, L["Planı temizle"], 110, 22, function(self)
    if self.confirm then CR:PlanClear() self.confirm = nil self.label:SetText(L["Planı temizle"])
    else self.confirm = true self.label:SetText("|cffff5544" .. L["Emin misin?"] .. "|r") end
  end)
  p.clear:SetPoint("BOTTOMRIGHT", 0, 0)
  p.clear:SetScript("OnHide", function(self) self.confirm = nil self.label:SetText(L["Planı temizle"]) end)
end

local function fillDetail()
  local d = panel.detail
  local rec = selected and CR:DB().recipes[selected]
  if not rec then panel:Hide() return end
  local r = CR:Calc(rec)
  local link
  if rec.out then
    local name, l, q, icon = F.ItemBasics(rec.out)
    link = l
    d.icon:SetTexture(icon or rec.icon or W.ICON.question)
    d.name:SetText(F.QualityColor(q) .. (name or rec.name or "?") .. "|r")
  else
    d.icon:SetTexture(rec.icon or CR.ProfIcon(rec.prof))
    d.name:SetText(rec.name or "?")
  end
  d.iconBtn.link = link
  local skill = CR:MySkills()[rec.prof]
  d.prof:SetText(W.Inline(CR.ProfIcon(rec.prof), 12) .. " " .. CR.ProfName(rec.prof) .. (rec.cat and ("  ·  " .. rec.cat) or "")
    .. (skill and ("  ·  " .. skill.rank .. "/" .. (skill.max or "?")) or ""))
  local knownBy = CR:KnownBy(rec.key)
  if CR:Known()[rec.key] then
    d.known:SetText("|cff55dd77" .. L["Bu tarifi biliyorsun."] .. "|r")
  elseif #knownBy > 0 then
    d.known:SetText("|cffffcc33" .. L["Bilen karakterlerin:"] .. "|r " .. table.concat(knownBy, ", "))
  else
    d.known:SetText("|cffff9955" .. L["Bu tarifi bilmiyorsun."] .. "|r")
  end
  local lo, hi = tonumber(rec.outMin) or 1, tonumber(rec.outMax) or tonumber(rec.outMin) or 1
  local madeText = lo == hi and ("x" .. lo) or ("x%d-%d (%s %.1f)"):format(lo, hi, L["ort."], r.made)
  d.made:SetText(rec.out and (L["Üretim miktarı:"] .. " " .. madeText) or ("|cffaaaaaa" .. L["Eşya üretmiyor (efsun / hizmet): satış fiyatı yok."] .. "|r"))
  if rec.tools then d.made:SetText(d.made:GetText() .. "  ·  " .. L["Araç:"] .. " " .. rec.tools) end

  for i, row in ipairs(d.rows) do
    local g = r.reagents[i]
    if g then
      row.id = g.id
      row.icon:SetTexture(g.id and F.ItemIcon(g.id) or W.ICON.question)
      local label = g.id and itemName(g.id, g.name) or (g.name or "?")
      row.name:SetText(label .. " |cffffffffx" .. g.n .. "|r")
      row.unit:SetText(g.unit and (F.Money(g.unit, true) .. " " .. srcTag(g.src, g.id)) or ("|cffff5544" .. L["fiyat yok"] .. "|r"))
      row.total:SetText(g.total and F.Money(g.total, true) or "|cff777777-|r")
      row:Show()
    else
      row.id = nil
      row:Hide()
    end
  end
  local n = math.max(1, math.min(#r.reagents, #d.rows))
  d.sumHead:ClearAllPoints()
  d.sumHead:SetPoint("TOPLEFT", d.rows[n], "BOTTOMLEFT", 0, -6)
  d.sumHead:SetPoint("RIGHT", d, "RIGHT", 0, 0)

  d.lines[1]:SetText(r.missing > 0 and ("|cffff5544" .. L["%d malzemenin fiyatı yok"]:format(r.missing) .. "|r") or F.Money(r.cost))
  if r.service then
    d.lines[2]:SetText("|cff777777-|r")
  elseif r.revenue then
    d.lines[2]:SetText(F.Money(r.sale, true) .. " × " .. ("%g"):format(r.made) .. " = " .. F.Money(r.revenue, true) .. " " .. srcTag(r.saleSrc, rec.out))
  else
    d.lines[2]:SetText("|cffff5544" .. L["ürünün fiyatı yok"] .. "|r")
  end
  d.lines[3]:SetText(r.cut and r.cut > 0 and ("-" .. F.Money(r.cut, true)) or "|cff7777770|r")
  d.lines[4]:SetText(r.complete and F.Money(r.net) or "|cff777777" .. L["hesaplanamadı"] .. "|r")
  d.lines[5]:SetText(r.complete and pctText(r.pct) or "|cff777777-|r")
  local mode = F.Get("craftPriceMode")
  local rel
  if not r.complete then
    rel = "|cff777777-|r"
  elseif mode == "avg7" then
    rel = r.reliable and ("|cff55dd77" .. L["yeterli (7 günlük ort.)"] .. "|r") or ("|cffff9955" .. L["yetersiz örnek: son fiyat kullanıldı"] .. "|r")
  elseif r.ahCount > 0 and r.liveCount == r.ahCount then
    rel = "|cff55dd77" .. L["AH'deki fiyatla aynı"] .. "|r"
  elseif r.ahCount > 0 then
    rel = (r.stale and "|cffff9955" or "|cff66bbff") .. L["%d/%d fiyat AH'de şimdi görüldü"]:format(r.liveCount, r.ahCount) .. "|r"
  else
    rel = "|cff66bbff" .. L["son tarama fiyatı"] .. "|r" .. ((r.saleSamples or 0) > 0 and (" · " .. L["%d örnek"]:format(r.saleSamples)) or "")
  end
  d.lines[6]:SetText(rel)

  -- Üret mi al mı
  local text
  if r.service or not rec.out then
    text = L["Bu tarif eşya üretmiyor."]
  elseif r.missing > 0 then
    text = L["Malzeme fiyatları eksik; karşılaştırılamıyor."]
  elseif not r.buy then
    text = L["Üretmenin maliyeti (1 adet):"] .. " " .. F.Money(r.perItem or 0, true) .. "\n" .. L["Ürün AH'de yok: almak mümkün değil."]
  else
    local diff = r.buy - (r.perItem or 0)
    text = L["Üretmek (1 adet):"] .. " " .. F.Money(r.perItem or 0, true) .. "   " .. L["AH'den almak:"] .. " " .. F.Money(r.buy, true) .. "\n"
      .. (diff > 0 and ("|cff55dd77" .. L["Üretmek %s daha ucuz."]:format(F.Money(diff, true)) .. "|r")
        or ("|cffff9955" .. L["AH'den almak %s daha ucuz."]:format(F.Money(-diff, true)) .. "|r"))
  end
  d.bvcText:SetText(text)
  d.add1:SetEnabled(true)
  d.usedBy:SetEnabled(rec.out ~= nil)
end

local function fillPlan()
  local p = panel.plan
  local s = CR:PlanSummary()
  p.info:SetText(L["%d tarif, toplam %d üretim"]:format(#s.items, s.crafts))
  p.list:SetData(s.items)
  p.mats:SetData(s.materials)
  p.tot[1]:SetText(F.Money(s.invest))
  p.tot[2]:SetText(F.Money(s.missingCost))
  p.tot[3]:SetText(F.Money(s.revenue))
  p.tot[4]:SetText(F.Money(s.net) .. (s.unknown > 0 and (" |cffff9955(" .. L["%d fiyat eksik"]:format(s.unknown) .. ")|r") or ""))
end

local function refreshPanel()
  if not panel then buildPanel() end
  if not panelMode or F.UI.current ~= "craft" then panel:Hide() return end
  panel:Show()
  panel.detail:SetShown(panelMode == "detail")
  panel.plan:SetShown(panelMode == "plan")
  if panelMode == "detail" then fillDetail() else fillPlan() end
end

-- Sekme -------------------------------------------------------------------------------------------

local function profOptions()
  local out = { { "all", L["Tüm meslekler"] } }
  for _, key in ipairs(CR:ProfsInCatalog()) do out[#out + 1] = { key, CR.ProfName(key) } end
  return out
end

local function build(c)
  local CW = F.UI.CONTENT_W
  -- 1. satır: arama, meslek, durum, plan
  local r1 = CreateFrame("Frame", nil, c)
  r1:SetPoint("TOPLEFT")
  r1:SetPoint("TOPRIGHT")
  r1:SetHeight(22)
  c.search = W.EditBox(r1, L["Ara: tarif veya ürün…"], function(text) query = text F.UI:Soon() end)
  c.search:SetPoint("LEFT")
  c.search:SetWidth(170)
  c.prof = W.Chooser(r1, 150, "craftProf", profOptions(), "", L["Meslek"], L["Sol tık: sonraki, sağ tık: önceki."])
  c.prof:SetPoint("LEFT", c.search, "RIGHT", 6, 0)
  c.known = W.Chooser(r1, 100, "craftKnown", { { "all", L["Hepsi"] }, { "known", L["Bilinen"] }, { "unknown", L["Bilinmeyen"] } }, "",
    L["Tarif durumu"], L["Bu karakterin bildiği / bilmediği tarifler."])
  c.known:SetPoint("LEFT", c.prof, "RIGHT", 4, 0)
  c.planBtn = W.Button(r1, L["Plan"], 80, 20, function()
    panelMode = panelMode == "plan" and nil or "plan"
    F.UI:Refresh()
  end, L["Üretim planı"], L["Seçtiğin tariflerin toplam malzemesi, yatırımı ve kârı."])
  c.planBtn:SetPoint("RIGHT", 0, 0)

  -- 2. satır: kâr, fiyatlı, fiyat yöntemi, sıralama
  local r2 = CreateFrame("Frame", nil, c)
  r2:SetPoint("TOPLEFT", r1, "BOTTOMLEFT", 0, -4)
  r2:SetPoint("TOPRIGHT", r1, "BOTTOMRIGHT", 0, -4)
  r2:SetHeight(22)
  c.profit = W.Chooser(r2, 100, "craftProfit", { { "all", L["Kâr: hepsi"] }, { "profit", L["Kârlı"] }, { "loss", L["Zararda"] } }, "",
    L["Kârlılık"], L["Fiyatı eksik tarifler kârlı/zararda sayılmaz."])
  c.profit:SetPoint("LEFT")
  c.priced = W.Button(r2, L["Fiyatı tam"], 90, 20, function() F.Set("craftPriced", not F.Get("craftPriced")) end,
    L["Fiyatı tam"], L["Sadece bütün malzemelerinin ve ürününün fiyatı bilinen tarifler."])
  c.priced:SetPoint("LEFT", c.profit, "RIGHT", 4, 0)
  c.mode = W.Chooser(r2, 140, "craftPriceMode", { { "latest", L["Fiyat: son tarama"] }, { "avg7", L["Fiyat: 7 gün ort."] } }, "",
    L["Fiyat yöntemi"], L["Son tarama: AH eklentinin şu anki en düşük fiyatı.\n7 gün ort.: eklentinin AH kapanışlarında kaydettiği örneklerin ortalaması (en az 2 örnek, 15 dk arayla)."])
  c.mode:SetPoint("LEFT", c.priced, "RIGHT", 4, 0)
  c.sort = W.Chooser(r2, 170, "craftSort", {
    { "profit", L["Net kâr"] }, { "pct", L["Kâr %"] }, { "cost", L["Maliyet"] }, { "sale", L["Satış"] },
    { "prof", L["Meslek"] }, { "skill", L["Zorluk"] }, { "name", L["İsim"] },
  }, L["Sırala:"] .. " ", L["Sıralama"], L["Fiyatı eksik tarifler her zaman en altta."])
  c.sort:SetPoint("RIGHT", 0, 0)

  -- Bilgi satırı
  c.info = W.Text(c, "", 10, C.dim)
  c.info:SetPoint("TOPLEFT", r2, "BOTTOMLEFT", 0, -6)
  c.info:SetPoint("RIGHT", c, "RIGHT", -80, 0)
  c.clearRe = W.Button(c, "", 76, 16, function() reagentFilter = nil F.UI:Refresh() end)
  c.clearRe:SetPoint("TOPRIGHT", r2, "BOTTOMRIGHT", 0, -4)
  c.clearRe.label:SetText(L["filtreyi kaldır"])

  -- Sütun başlıkları
  local cols = CreateFrame("Frame", nil, c)
  cols:SetPoint("TOPLEFT", c.info, "BOTTOMLEFT", 0, -6)
  cols:SetPoint("RIGHT", c, "RIGHT", 0, 0)
  cols:SetHeight(14)
  local function col(text, x, j) local t = W.Text(cols, text, 10, C.dim, j or "RIGHT") t:SetPoint(j == "LEFT" and "LEFT" or "RIGHT", x, 0) return t end
  col(L["ÜRÜN"], 26, "LEFT")
  col(L["MALİYET"], -262)
  col(L["SATIŞ (birim)"], -172)
  col(L["NET KÂR"], -62)
  col("%", -8)

  -- Liste
  c.list = W.List(c, ROW, function(row)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 4, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.name = W.Text(row, "", 12, C.text)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.name:SetWidth(CW - 26 - 340)
    row.cost = W.Text(row, "", 11, C.text, "RIGHT")
    row.cost:SetPoint("RIGHT", -256, 0)
    row.sale = W.Text(row, "", 11, C.text, "RIGHT")
    row.sale:SetPoint("RIGHT", -166, 0)
    row.net = W.Text(row, "", 12, C.text, "RIGHT")
    row.net:SetPoint("RIGHT", -56, 0)
    row.pct = W.Text(row, "", 11, C.text, "RIGHT")
    row.pct:SetPoint("RIGHT", -2, 0)
    row:SetScript("OnClick", function(self, button)
      local d = self.data
      if not d then return end
      if button == "RightButton" then
        CR:PlanAdd(d.rec.key, 1)
        F.Print(L["plana eklendi:"] .. " " .. (d.rec.name or "?"))
      elseif IsModifiedClick and IsModifiedClick("CHATLINK") and d.rec.out then
        local _, link = F.ItemBasics(d.rec.out)
        W.ItemClick(link)
      else
        selected = d.rec.key
        panelMode = "detail"
        F.UI:Refresh()
      end
    end)
    row:SetScript("OnEnter", function(self)
      local d = self.data
      if d and d.rec.out then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. d.rec.out)
        GameTooltip:AddLine(" ")
        local r = d.calc
        if r and r.sale and r.revenue then
          GameTooltip:AddDoubleLine(L["Satış (birim × adet)"], F.Money(r.sale, true) .. " × " .. ("%g"):format(r.made) .. " = " .. F.Money(r.revenue, true), 0.8, 0.8, 0.8, 1, 1, 1)
          if r.cut and r.cut > 0 then
            GameTooltip:AddDoubleLine(L["AH kesintisi (%5)"], "-" .. F.Money(r.cut, true), 0.8, 0.8, 0.8, 1, 0.6, 0.4)
          end
        end
        GameTooltip:AddLine(L["Tık: ayrıntı  ·  Sağ tık: plana ekle"], 1, 0.82, 0.25)
        GameTooltip:Show()
      end
    end)
    row:SetScript("OnLeave", W.HideTip)
  end, function(row, d)
    local rec, r = d.rec, d.calc
    local name, _, q, icon
    if rec.out then name, _, q, icon = F.ItemBasics(rec.out) end
    row.icon:SetTexture(icon or rec.icon or CR.ProfIcon(rec.prof))
    local mark = d.known and (W.Inline("Interface\\RaidFrame\\ReadyCheck-Ready", 12) .. " ") or "|cff666666·|r  "
    row.name:SetText(mark .. F.QualityColor(q) .. (name or rec.name or "?") .. "|r |cff777777" .. CR.ProfName(rec.prof) .. "|r")
    row.cost:SetText(r.missing > 0 and ("|cffff5544" .. L["eksik"] .. "|r") or F.Money(r.cost, true))
    if r.service then
      row.sale:SetText("|cff777777" .. L["hizmet"] .. "|r")
    else
      -- AH ile karşılaştırılabilsin diye BİRİM fiyat gösterilir; çoklu üretimde ortalama adet yanında.
      local made = (r.made and r.made ~= 1) and (" |cff999999x" .. ("%g"):format(r.made) .. "|r") or ""
      row.sale:SetText(r.sale and (F.Money(r.sale, true) .. made) or ("|cffff5544" .. L["yok"] .. "|r"))
    end
    row.net:SetText(r.complete and netText(r.net) or "|cff777777-|r")
    -- Turuncu ünlem: bir fiyat 2+ gün önceki taramadan (AH'de bakıp yenilemekte fayda var).
    row.pct:SetText(r.complete and (pctText(r.pct) .. (r.stale and "|cffff9955!|r" or "")) or "")
  end)
  c.list:SetPoint("TOPLEFT", cols, "BOTTOMLEFT", 0, -2)
  c.list:SetPoint("BOTTOMRIGHT", 0, 34)
  c.list.empty:SetWidth(420)

  -- Alt şerit
  c.scan = W.Button(c, L["Tara"], 70, 22, function() CR:ScanNow(true) end, L["Tara"],
    L["Açık olan meslek penceresindeki tarifleri okur. Pencere açılınca bu kendiliğinden olur."])
  c.scan:SetPoint("BOTTOMLEFT", 0, 4)
  c.sample = W.Button(c, L["Fiyat örnekle"], 110, 22, function() P.SampleAll(true) end, L["Fiyat örnekle"],
    L["Katalogdaki bütün eşyaların şu anki AH fiyatını örnek olarak kaydeder. AH penceresi kapanınca bu kendiliğinden olur."])
  c.sample:SetPoint("LEFT", c.scan, "RIGHT", 4, 0)
  c.foot = W.Text(c, "", 10, C.dim, "RIGHT")
  c.foot:SetPoint("BOTTOMRIGHT", 0, 9)
  c.foot:SetPoint("LEFT", c.sample, "RIGHT", 8, 0)
end

local function refresh(c)
  c.prof.options = profOptions()
  c.prof:Refresh()
  c.known:Refresh()
  c.profit:Refresh()
  c.mode:Refresh()
  c.sort:Refresh()
  c.priced:SetActive(F.Get("craftPriced") and true or false)
  local planCount = 0
  for _ in pairs(CR:Plan()) do planCount = planCount + 1 end
  c.planBtn.label:SetText(L["Plan"] .. (planCount > 0 and (" (" .. planCount .. ")") or ""))
  c.planBtn:SetActive(panelMode == "plan")

  local list = CR:List({ query = query, reagent = reagentFilter })
  c.list:SetData(list)
  local total, known = CR:Count()
  local priced, profitable = 0, 0
  for _, d in ipairs(list) do
    if d.calc.complete then
      priced = priced + 1
      if d.calc.net > 0 then profitable = profitable + 1 end
    end
  end
  if reagentFilter then
    c.info:SetText("|cffffcc33" .. L["Malzeme:"] .. "|r " .. itemName(reagentFilter) .. "  ·  " .. L["%d tarif kullanıyor"]:format(#list))
    c.clearRe:Show()
  else
    local scanned = CR:DB().scannedAt
    c.info:SetText(L["Katalog: %d tarif (%d bilinen)"]:format(total, known) .. "  ·  " .. L["kârlı: %d / fiyatlı: %d"]:format(profitable, priced)
      .. "  ·  " .. P.MarketName())
    c.clearRe:Hide()
  end
  if total == 0 then
    c.list.empty:SetText(L["Henüz tarif yok.\n\nBir meslek penceresi aç (ör. Demircilik): tarifler oyundan otomatik okunur.\nBütün karakterlerinin meslekleri aynı kataloğa eklenir."]
      .. "\n\n|cff888888" .. L["Fiyatlar için AH'de Auctioneer veya Auctionator ile tarama yap."] .. "|r")
  else
    c.list.empty:SetText(L["Filtrelere uyan tarif yok."])
  end
  local sampled = P.LastSample()
  c.foot:SetText((P.SourceName() or L["AH eklentisi yok"]) .. "  ·  " .. L["son örnek:"] .. " " .. (sampled and F.DateText(sampled) or "-"))
  refreshPanel()
end

F.UI:AddTab("craft", "Meslekler", build, refresh)

-- Sekme değişince / pencere kapanınca panel gizlensin.
F:On("FAL_UI_HIDDEN", function() if panel then panel:Hide() end end)
hooksecurefunc(F.UI, "Select", function() if panel and F.UI.current ~= "craft" then panel:Hide() end end)
