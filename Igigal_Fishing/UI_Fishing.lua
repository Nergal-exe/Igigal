-- Balıkçılık sekmesi ve Balık Geçmişi sekmesi.
local F = Igigal
local W = F.W
local GameTooltip = W.Tooltip -- Türkçe harfli kendi ipucumuz
local C = W.C
local L = F.L
local Fi = F.Fishing

local ROW = 22

-- Küçük istatistik kutusu
local function statBox(parent, label)
  local b = W.Panel("Frame", parent, nil, C.panel, C.edgeSoft)
  b:SetHeight(48)
  b.label = W.Text(b, label, 10, C.dim, "CENTER")
  b.label:SetPoint("TOP", 0, -6)
  b.value = W.Text(b, "-", 14, C.text, "CENTER")
  b.value:SetPoint("TOP", b.label, "BOTTOM", 0, -3)
  b.extra = W.Text(b, "", 10, C.dim, "CENTER")
  b.extra:SetPoint("TOP", b.value, "BOTTOM", 0, -1)
  return b
end

local SORTS = { { "recent", "Son yakalanan" }, { "value", "Değer" }, { "qty", "Adet" }, { "name", "İsim" } }

local function groupChannel()
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end

local function buildFishing(c)
  local CW = F.UI.CONTENT_W
  -- 1) Süre şeridi
  local bar = W.Panel("Frame", c, nil, C.panel, C.edgeSoft)
  bar:SetPoint("TOPLEFT")
  bar:SetPoint("TOPRIGHT")
  bar:SetHeight(30)
  c.timer = W.Text(bar, "", 15, C.gold)
  c.timer:SetPoint("LEFT", 10, 0)
  c.state = W.Text(bar, "", 11, C.dim)
  c.state:SetPoint("LEFT", c.timer, "RIGHT", 8, 0)

  local reportBtn = W.IconButton(bar, "Interface\\Icons\\INV_Letter_15", 22, function(_, button)
    if button == "RightButton" and groupChannel() then Fi:Report(groupChannel()) else Fi:Report("SELF") end
  end, L["Rapor"], L["Sol tık: özeti kendi sohbetine yaz.\nSağ tık: grubuna gönder."])
  reportBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  reportBtn:SetPoint("RIGHT", -6, 0)
  local endBtn = W.IconButton(bar, "Interface\\Icons\\INV_Misc_Note_01", 22, function()
    Fi:EndSession(true)
  end, L["Oturumu bitir"], L["Bu oturumu Geçmiş sekmesine kaydeder ve yenisini başlatır."])
  endBtn:SetPoint("RIGHT", reportBtn, "LEFT", -5, 0)
  local resetBtn = W.IconButton(bar, "Interface\\Buttons\\UI-RefreshButton", 20, function()
    if IsShiftKeyDown and IsShiftKeyDown() then
      Fi:ResetSession()
      F.Print(L["oturum kaydedilmeden sıfırlandı."])
    else
      Fi:ResetTimer()
    end
  end, L["Süreyi sıfırla"], L["Tık: sadece süreyi sıfırlar.\nShift+tık: tüm oturumu KAYDETMEDEN sıfırlar."])
  resetBtn:SetPoint("RIGHT", endBtn, "LEFT", -6, 0)
  c.pause = W.IconButton(bar, "Interface\\TimeManager\\PauseButton", 22, function() Fi:TogglePause() end,
    L["Duraklat / Devam"], L["Süreyi durdurur veya devam ettirir. Olta atınca kendiliğinden de başlar."])
  c.pause:SetPoint("RIGHT", resetBtn, "LEFT", -5, 0)

  -- 2) İstatistikler
  local stats = CreateFrame("Frame", nil, c)
  stats:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -6)
  stats:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -6)
  stats:SetHeight(48)
  c.stats = {}
  local labels = { L["SAATLİK KAZANÇ"], L["YAKALAMA"], L["ATIŞ"], L["SANDIK"] }
  local bw = (CW - 3 * 5) / 4
  for i, label in ipairs(labels) do
    local b = statBox(stats, label)
    b:SetWidth(bw)
    b:SetPoint("TOPLEFT", (i - 1) * (bw + 5), 0)
    c.stats[i] = b
  end
  c.statsFrame = stats

  -- 3) Son yakalanan
  local last = W.Panel("Frame", c, nil, { 0.12, 0.1, 0.06, 0.9 }, C.edge)
  last:SetPoint("TOPLEFT", stats, "BOTTOMLEFT", 0, -6)
  last:SetPoint("TOPRIGHT", stats, "BOTTOMRIGHT", 0, -6)
  last:SetHeight(54)
  c.last = last
  last.title = W.Text(last, L["SON YAKALANAN"], 10, C.gold)
  last.title:SetPoint("TOPLEFT", 8, -5)
  last.ago = W.Text(last, "", 10, C.dim, "RIGHT")
  last.ago:SetPoint("TOPRIGHT", -8, -5)
  last.icons = {}
  local slotW = (CW - 16) / 4
  for i = 1, 4 do
    local ic = CreateFrame("Button", nil, last)
    ic:SetSize(30, 30)
    ic:SetPoint("BOTTOMLEFT", 8 + (i - 1) * slotW, 6)
    ic.tex = ic:CreateTexture(nil, "ARTWORK")
    ic.tex:SetAllPoints()
    ic.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    ic.name = W.Text(last, "", 11, C.text)
    ic.name:SetPoint("LEFT", ic, "RIGHT", 4, 0)
    ic.name:SetWidth(slotW - 40)
    ic:SetScript("OnEnter", function(self) W.ItemTip(self, self.link) end)
    ic:SetScript("OnLeave", W.HideTip)
    ic:SetScript("OnClick", function(self) W.ItemClick(self.link) end)
    last.icons[i] = ic
  end
  last.single = W.Text(last, "", 14, C.text)
  last.single:SetPoint("LEFT", last.icons[1], "RIGHT", 8, 0)
  last.single:SetWidth(CW - 70)
  last.none = W.Text(last, L["Henüz bir şey yakalamadın. Oltanı at!"], 12, C.dim, "CENTER")
  last.none:SetPoint("CENTER", 0, -6)

  -- 4) Filtre ve sıralama
  local fbar = CreateFrame("Frame", nil, c)
  fbar:SetHeight(22)
  c.fbar = fbar
  c.filters = {}
  local fl = { { "all", L["Tümü"] }, { "F", L["Balık"] }, { "T", L["Sandık"] } }
  for i, o in ipairs(fl) do
    local b = W.Button(fbar, o[2], 70, 20, function() F.Set("filterSrc", o[1]) end)
    b:SetPoint("LEFT", (i - 1) * 74, 0)
    c.filters[o[1]] = b
  end
  local sortOpts = {}
  for _, o in ipairs(SORTS) do sortOpts[#sortOpts + 1] = { o[1], L[o[2]] } end
  c.sort = W.Chooser(fbar, 170, "sortMode", sortOpts, L["Sırala:"] .. " ", L["Sıralama"], L["Sol tık: sonraki, sağ tık: önceki."])
  c.sort:SetPoint("RIGHT", 0, 0)

  -- 5) Sütun başlıkları
  local cols = CreateFrame("Frame", nil, c)
  cols:SetPoint("TOPLEFT", fbar, "BOTTOMLEFT", 0, -6)
  cols:SetPoint("TOPRIGHT", fbar, "BOTTOMRIGHT", 0, -6)
  cols:SetHeight(14)
  local h1 = W.Text(cols, L["EŞYA"], 10, C.dim) h1:SetPoint("LEFT", 44, 0)
  local h2 = W.Text(cols, L["ADET"], 10, C.dim, "RIGHT") h2:SetPoint("RIGHT", -198, 0)
  local h3 = W.Text(cols, L["BİRİM"], 10, C.dim, "RIGHT") h3:SetPoint("RIGHT", -104, 0)
  local h4 = W.Text(cols, L["TOPLAM"], 10, C.dim, "RIGHT") h4:SetPoint("RIGHT", -8, 0)

  -- 7) Alt özet (listeden önce kur ki liste arasına otursun)
  local foot = W.Panel("Frame", c, nil, C.panel, C.edge)
  foot:SetPoint("BOTTOMLEFT")
  foot:SetPoint("BOTTOMRIGHT")
  foot:SetHeight(66)
  c.foot = foot
  foot.fishL = W.Text(foot, W.Inline(W.ICON.fish, 14) .. "  " .. L["Balık ganimeti"], 12, C.blue)
  foot.fishL:SetPoint("TOPLEFT", 10, -8)
  foot.fishQ = W.Text(foot, "", 12, C.text, "RIGHT")
  foot.fishQ:SetPoint("TOPRIGHT", -170, -8)
  foot.fishV = W.Text(foot, "", 12, C.text, "RIGHT")
  foot.fishV:SetPoint("TOPRIGHT", -10, -8)
  foot.trunkL = W.Text(foot, W.Inline(W.ICON.chest, 14) .. "  " .. L["Sandık ganimeti"], 12, { 0.85, 0.7, 0.5 })
  foot.trunkL:SetPoint("TOPLEFT", 10, -26)
  foot.trunkQ = W.Text(foot, "", 12, C.text, "RIGHT")
  foot.trunkQ:SetPoint("TOPRIGHT", -170, -26)
  foot.trunkV = W.Text(foot, "", 12, C.text, "RIGHT")
  foot.trunkV:SetPoint("TOPRIGHT", -10, -26)
  foot.totalL = W.Text(foot, L["TOPLAM DEĞER"], 14, C.gold)
  foot.totalL:SetPoint("BOTTOMLEFT", 10, 7)
  foot.total = W.Text(foot, "", 15, C.text, "RIGHT")
  foot.total:SetPoint("BOTTOMRIGHT", -10, 7)
  local hit = CreateFrame("Frame", nil, foot)
  hit:SetAllPoints()
  hit:SetScript("OnEnter", function(self)
    local sum = Fi:Summary()
    W.Tip(self, L["Değer nasıl hesaplanır?"],
      L["Birim fiyat × adet. Fiyat kaynağı:"] .. " " .. (F.Price.SourceName() or L["satıcı"]),
      F.Get("ahCut") and L["AH fiyatlarından %5 AH komisyonu düşülmüştür (net)."] or L["AH komisyonu düşülmemiştir."],
      L["Sandıklardan çıkan altın:"] .. " " .. F.Money(sum.T.money + sum.F.money),
      L["Fiyatı bilinmeyen eşya: %d adet (toplama eklenmez)"]:format(sum.F.unknown + sum.T.unknown))
  end)
  hit:SetScript("OnLeave", W.HideTip)

  -- 6) Liste
  local nameW = CW - 44 - 210
  c.list = W.List(c, ROW, function(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 4, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.src = W.Text(row, "", 11, C.blue, "CENTER")
    row.src:SetWidth(16)
    row.src:SetPoint("LEFT", row.icon, "RIGHT", 2, 0)
    row.name = W.Text(row, "", 12, C.text)
    row.name:SetPoint("LEFT", row.src, "RIGHT", 2, 0)
    row.name:SetWidth(nameW)
    row.qty = W.Text(row, "", 12, C.text, "RIGHT")
    row.qty:SetPoint("RIGHT", row, "RIGHT", -192, 0)
    row.unit = W.Text(row, "", 11, C.text, "RIGHT")
    row.unit:SetPoint("RIGHT", row, "RIGHT", -98, 0)
    row.total = W.Text(row, "", 12, C.text, "RIGHT")
    row.total:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    row:SetScript("OnEnter", function(self)
      if self.data then W.ItemTip(self, self.data.link) end
    end)
    row:SetScript("OnLeave", W.HideTip)
    row:SetScript("OnClick", function(self) if self.data then W.ItemClick(self.data.link) end end)
  end, function(row, e)
    row.icon:SetTexture(e.icon or W.ICON.question)
    row.src:SetText(e.src == "T" and ("|cffd9b380" .. L["S"] .. "|r") or ("|cff59bfff" .. L["B"] .. "|r"))
    row.name:SetText(F.QualityColor(e.q) .. (e.name or "?") .. "|r")
    row.qty:SetText("x" .. e.qty)
    if e._unit then
      if e._kind == "vendor" then
        -- satıcı fiyatı: gri yazılır (AH fiyatı renkli)
        local plain = function(t) return "|cff9a9a9a" .. t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r" end
        row.unit:SetText(plain(F.Money(e._unit, true)))
        row.total:SetText(plain(F.Money(e._total, true)))
      else
        row.unit:SetText(F.Money(e._unit, true))
        row.total:SetText(F.Money(e._total, true))
      end
    else
      row.unit:SetText("|cff777777" .. L["fiyat yok"] .. "|r")
      row.total:SetText("|cff777777-|r")
    end
  end)
  c.list:SetPoint("TOPLEFT", cols, "BOTTOMLEFT", 0, -2)
  c.list:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT", 0, 6)
  c.list.empty:SetText(L["Bu oturumda henüz ganimet yok.\n\nOlta at, balıklar burada listelenir."] .. "\n|cff888888"
    .. L["B = balık, S = sandık. Gri fiyat = satıcı fiyatı. Shift+tık: link."] .. "|r")
end

local function timerText(c)
  local s = Fi:Session()
  c.timer:SetText(L["SÜRE"] .. " " .. F.Duration(s.elapsed))
  local st
  if not s.running then st = "|cff888888(" .. L["durdu: olta at veya devam et"] .. ")|r"
  elseif s.paused then st = s.autoPaused and ("|cffff9955(" .. L["AFK, durduruldu"] .. ")|r") or ("|cffff9955(" .. L["duraklatıldı"] .. ")|r")
  else st = "|cff55dd77(" .. L["çalışıyor"] .. ")|r" end
  c.state:SetText(st)
  c.pause.icon:SetTexture((s.running and not s.paused) and "Interface\\TimeManager\\PauseButton" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
end

local function agoText(t)
  local d = F.Clock() - (t or 0)
  if d < 60 then return L["az önce"] end
  if d < 3600 then return L["%d dk önce"]:format(math.floor(d / 60)) end
  return L["%d sa önce"]:format(math.floor(d / 3600))
end

local function refreshFishing(c)
  local s = Fi:Session()
  local sum = Fi:Summary(s)
  timerText(c)

  -- istatistikler
  c.stats[1].value:SetText(sum.perHour and F.Money(sum.perHour, true) or "|cff777777-|r")
  c.stats[1].extra:SetText("")
  c.stats[2].value:SetText(tostring(s.catches))
  c.stats[2].extra:SetText(sum.catchesPerHour and L["%d/saat"]:format(sum.catchesPerHour) or "")
  c.stats[3].value:SetText(tostring(s.casts))
  local extra = ""
  if s.casts > 0 then
    extra = L["%%%d isabet"]:format(math.floor(s.catches / s.casts * 100 + 0.5))
    local missed = math.max(0, s.casts - s.catches)
    if missed > 0 then extra = extra .. " · " .. L["%d kaçtı"]:format(missed) end
  end
  c.stats[3].extra:SetText(extra)
  c.stats[4].value:SetText(tostring(s.trunks))
  c.stats[4].extra:SetText((s.rare or 0) > 0 and ("|cff4da6ff" .. L["%d nadir"]:format(s.rare) .. "|r") or "")

  -- son yakalanan
  local last = c.last
  last:SetShown(F.Get("showLastCaught") and true or false)
  local items = s.last and s.last.items or {}
  for _, it in ipairs(items) do
    if not it.icon or not it.name or it.name:sub(1, 1) == "#" then
      local name, _, q, icon = F.ItemBasics(it.id)
      it.name, it.icon, it.q = name or it.name, icon or it.icon, q or it.q
    end
  end
  for i, ic in ipairs(last.icons) do
    local it = items[i]
    if it and #items > 1 then
      ic.link = it.link
      ic.tex:SetTexture(it.icon or W.ICON.question)
      ic.name:SetText(F.QualityColor(it.q) .. (it.name or "?") .. "|r" .. (it.qty > 1 and (" x" .. it.qty) or ""))
      ic:Show(); ic.name:Show()
    elseif it and i == 1 then
      ic.link = it.link
      ic.tex:SetTexture(it.icon or W.ICON.question)
      ic.name:Hide()
      ic:Show()
    else
      ic:Hide(); ic.name:Hide()
    end
  end
  if #items == 1 then
    last.single:SetText(F.QualityColor(items[1].q) .. (items[1].name or "?") .. "|r" .. (items[1].qty > 1 and ("  |cffffffffx" .. items[1].qty .. "|r") or ""))
    last.single:Show()
  else
    last.single:Hide()
  end
  last.none:SetShown(#items == 0)
  last.ago:SetText(s.last and #items > 0 and agoText(s.last.at) or "")

  -- son yakalanan kapalıysa filtre çubuğu ve liste yukarı kayar
  local above = last:IsShown() and last or c.statsFrame
  c.fbar:ClearAllPoints()
  c.fbar:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -6)
  c.fbar:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -6)

  local fs = F.Get("filterSrc")
  for k, b in pairs(c.filters) do b:SetActive(k == fs) end
  c.sort:Refresh()

  c.list:SetData(Fi:Entries())

  -- alt özet
  local foot = c.foot
  foot.fishQ:SetText(L["%d adet"]:format(sum.F.qty))
  foot.fishV:SetText(F.Money(sum.F.value + sum.F.money, true))
  foot.trunkQ:SetText(L["%d adet"]:format(sum.T.qty))
  foot.trunkV:SetText(F.Money(sum.T.value + sum.T.money, true))
  foot.total:SetText(F.Money(sum.total))
end

F.UI:AddTab("fish", "Balıkçılık", buildFishing, refreshFishing)

-- Her saniye sadece süre yazısını güncelle (hafif).
F:On("FAL_FISH_TICK", function()
  local UI = F.UI
  if UI:IsShown() and UI.current == "fish" then
    local c = UI.tabs.fish.content
    if c and c.timer then timerText(c) end
  end
end)

-- Fiyatlar zamanla değişir: balık sekmesi açıkken 30 sn'de bir tam yenile.
do
  local t = 0
  local ticker = CreateFrame("Frame")
  ticker:SetScript("OnUpdate", function(_, dt)
    t = t + dt
    if t < 30 then return end
    t = 0
    if F.UI:IsShown() and (F.UI.current == "fish" or F.UI.current == "history") then F.UI:Refresh() end
  end)
end

-- Balık geçmişi sekmesi -------------------------------------------------------------------------

local function buildHistory(c)
  local CW = F.UI.CONTENT_W
  local box = W.Panel("Frame", c, nil, C.panel, C.edge)
  box:SetPoint("TOPLEFT")
  box:SetPoint("TOPRIGHT")
  box:SetHeight(112)
  box.title = W.Text(box, L["TÜM ZAMANLAR (bu karakter)"], 11, C.gold)
  box.title:SetPoint("TOPLEFT", 10, -8)
  c.tot = {}
  local labels = { L["Toplam süre"], L["Atış / yakalama"], L["Sandık"], L["Sandıktan altın"], L["Toplam değer*"], L["Ortalama saatlik*"] }
  local colW = (CW - 20) / 3
  for i, label in ipairs(labels) do
    local col = (i - 1) % 3
    local rowi = math.floor((i - 1) / 3)
    local l = W.Text(box, label, 11, C.dim)
    l:SetPoint("TOPLEFT", 10 + col * colW, -30 - rowi * 38)
    local v = W.Text(box, "", 14, C.text)
    v:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -2)
    c.tot[i] = v
  end
  box.note = W.Text(box, L["* şimdiki fiyatlarla"], 9, C.dim, "RIGHT")
  box.note:SetPoint("TOPRIGHT", -8, -8)

  local head = W.Header(c, L["Kaydedilen oturumlar"])
  head:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -6)
  head:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -6)
  local hint = W.Text(head, L["Shift+Sağ tık: sil"], 10, C.dim, "RIGHT")
  hint:SetPoint("BOTTOMRIGHT", 0, 5)

  c.list = W.List(c, 36, function(row)
    row.date = W.Text(row, "", 12, C.text)
    row.date:SetPoint("TOPLEFT", 6, -4)
    row.zone = W.Text(row, "", 11, C.dim)
    row.zone:SetPoint("BOTTOMLEFT", 6, 4)
    row.zone:SetWidth(CW / 2 - 20)
    row.info = W.Text(row, "", 11, C.dim, "RIGHT")
    row.info:SetPoint("BOTTOMRIGHT", -4, 4)
    row.value = W.Text(row, "", 13, C.text, "RIGHT")
    row.value:SetPoint("TOPRIGHT", -4, -4)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
      if button == "RightButton" and IsShiftKeyDown and IsShiftKeyDown() and self.index then
        Fi:DeleteHistory(self.index)
      end
    end)
    row:SetScript("OnEnter", function(self)
      local h = self.data
      if not h or not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(F.DateText(h.startedAt) .. "  " .. (h.zone or ""), C.gold[1], C.gold[2], C.gold[3])
      GameTooltip:AddDoubleLine(L["Süre"], F.Duration(h.elapsed), 0.7, 0.7, 0.7, 1, 1, 1)
      GameTooltip:AddDoubleLine(L["Atış / yakalama / sandık"], ("%d / %d / %d"):format(h.casts or 0, h.catches or 0, h.trunks or 0), 0.7, 0.7, 0.7, 1, 1, 1)
      GameTooltip:AddDoubleLine(L["Balık değeri"], F.Money(h.fishValue or 0), 0.7, 0.7, 0.7)
      GameTooltip:AddDoubleLine(L["Sandık değeri"], F.Money(h.trunkValue or 0), 0.7, 0.7, 0.7)
      GameTooltip:AddDoubleLine(L["Altın"], F.Money(h.money or 0), 0.7, 0.7, 0.7)
      GameTooltip:AddDoubleLine(L["Toplam"], F.Money(h.total or 0), 1, 0.82, 0.25)
      if h.items and #h.items > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["En değerliler (o anki fiyat):"], 1, 0.82, 0.25)
        for i = 1, math.min(8, #h.items) do
          local it = h.items[i]
          GameTooltip:AddDoubleLine(W.Inline(it.icon or W.ICON.question, 14) .. " " .. F.QualityColor(it.q) .. (it.name or "?") .. "|r x" .. it.qty,
            it.value and F.Money(it.value, true) or "-")
        end
      end
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", W.HideTip)
  end, function(row, h, index)
    row.index = index
    row.date:SetText(F.DateText(h.startedAt) .. "  |cff888888" .. F.Duration(h.elapsed) .. "|r")
    row.zone:SetText(h.zone or "?")
    row.info:SetText(L["%d yakalama · %d sandık · %s/sa"]:format(h.catches or 0, h.trunks or 0, h.perHour and F.Money(h.perHour, true) or "-"))
    row.value:SetText(F.Money(h.total or 0, true))
  end)
  c.list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
  c.list:SetPoint("BOTTOMRIGHT", 0, 30)
  c.list.empty:SetText(L["Kayıtlı oturum yok.\nBalıkçılık sekmesindeki 'Oturumu bitir' ile kaydedilir."])

  local clear = W.Button(c, L["Geçmişi temizle"], 140, 22, function(self)
    if self.confirm then
      Fi:DeleteHistory()
      self.confirm = nil
      self.label:SetText(L["Geçmişi temizle"])
    else
      self.confirm = true
      self.label:SetText("|cffff5544" .. L["Emin misin?"] .. "|r")
    end
  end, L["Geçmişi temizle"], L["İki kez tıkla. Toplamlar silinmez."])
  clear:SetPoint("BOTTOMRIGHT", 0, 0)
  clear:SetScript("OnHide", function(self) self.confirm = nil self.label:SetText(L["Geçmişi temizle"]) end)
end

local function refreshHistory(c)
  local t = Fi:Totals()
  local value = 0
  for id, qty in pairs(t.items or {}) do
    local unit = F.Price.Unit(id)
    if unit then value = value + unit * qty end
  end
  value = value + (t.money or 0)
  local time = (t.time or 0) + (Fi:Session().elapsed or 0)
  c.tot[1]:SetText(F.Duration(time))
  c.tot[2]:SetText(("%d / %d"):format(t.casts or 0, t.catches or 0))
  c.tot[3]:SetText(tostring(t.trunks or 0))
  c.tot[4]:SetText(F.Money(t.money or 0, true))
  c.tot[5]:SetText(F.Money(value, true))
  c.tot[6]:SetText(time > 60 and F.Money(value / (time / 3600), true) or "-")
  c.list:SetData(F.char.history)
end

F.UI:AddTab("history", "Balık Geçmişi", buildHistory, refreshHistory)
