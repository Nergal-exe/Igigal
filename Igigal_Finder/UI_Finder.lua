-- Hedef sekmesi: ilk harflerle arama, şu an görülen eşleşmeler ve kalıcı izleme listesi.
local F = Igigal
local W = F.W
local C = W.C
local L = F.L
local FD = F.Finder

local function build(c)
  local CW = F.UI.CONTENT_W
  -- Açıklama
  local info = W.Panel("Frame", c, nil, { 0.06, 0.1, 0.12, 1 }, { 0.2, 0.4, 0.5, 1 })
  info:SetPoint("TOPLEFT")
  info:SetPoint("TOPRIGHT")
  info:SetHeight(76)
  local it = W.Text(info, L["Mob, NPC veya oyuncu adının ilk birkaç harfini yaz. Bulunca kafasına daire işareti konur, yön oku gösterilir ve sesli uyarılır. Ölü olan seçilmez."]
    .. "\n|cff88ccff" .. L["'Ara' butonu tek tıkla arar, hedef alır ve işaretler. /tar da çalışır; işaret için çıkan butona tıkla."] .. "|r"
    .. "\n|cffff9955" .. L["Blizzard kuralı: savaşta durur, düşman oyuncuları aramaz, savaş alanı ve arenada kapalıdır."] .. "|r", 11, C.text)
  it:SetWordWrap(true)
  it:SetPoint("TOPLEFT", 8, -7)
  it:SetPoint("RIGHT", -8, 0)

  -- Arama satırı
  local bar = CreateFrame("Frame", nil, c)
  bar:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -8)
  bar:SetPoint("TOPRIGHT", info, "BOTTOMRIGHT", 0, -8)
  bar:SetHeight(24)
  c.box = W.EditBox(bar, L["İsim (ilk harfler)…"], nil, function(text) FD:Search(text, "manual") end)
  c.box:SetPoint("LEFT")
  c.box:SetWidth(200)
  c.box:SetHeight(24)
  -- "Ara": tek tıkla arar, hedef alır ve işaretler (savaş dışında, oyunun izin verdiği tıklamayla).
  local go = FD.CreateSearchButton(bar, L["Ara"], 70, 24, function()
    c.box:ClearFocus()
    return c.box:GetText()
  end)
  go:SetPoint("LEFT", c.box, "RIGHT", 6, 0)
  local stop = W.Button(bar, L["Durdur"], 80, 24, function() FD:Stop() end)
  stop:SetPoint("LEFT", go, "RIGHT", 4, 0)
  local watch = W.Button(bar, L["İzlemeye ekle"], 120, 24, function()
    local text = c.box:GetText() or ""
    if text == "" and FD.query then text = FD.query end
    FD:Watch(text)
  end, L["İzlemeye ekle"], L["Bu isim her göründüğünde (arama kapalıyken bile) uyarır. Nadir mob avı için."])
  watch:SetPoint("RIGHT", 0, 0)

  -- Durum
  local st = W.Panel("Frame", c, nil, C.panel, C.edgeSoft)
  st:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -8)
  st:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -8)
  st:SetHeight(44)
  c.icon = st:CreateTexture(nil, "ARTWORK")
  c.icon:SetSize(28, 28)
  c.icon:SetPoint("LEFT", 8, 0)
  c.icon:SetTexture(W.ICON.target)
  c.status = W.Text(st, "", 13, C.gold)
  c.status:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 8, -1)
  c.status:SetPoint("RIGHT", st, "RIGHT", -8, 0)
  c.sub = W.Text(st, "", 11, C.dim)
  c.sub:SetPoint("TOPLEFT", c.status, "BOTTOMLEFT", 0, -3)
  c.sub:SetPoint("RIGHT", st, "RIGHT", -8, 0)

  -- Görülenler
  local h1 = W.Header(c, L["Şu an görülenler"])
  h1:SetPoint("TOPLEFT", st, "BOTTOMLEFT", 0, -6)
  h1:SetPoint("TOPRIGHT", st, "BOTTOMRIGHT", 0, -6)
  c.found = W.List(c, 20, function(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", 4, 0)
    row.name = W.Text(row, "", 12, C.text)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetWidth(CW / 2)
    row.state = W.Text(row, "", 11, C.dim, "RIGHT")
    row.state:SetPoint("RIGHT", -4, 0)
  end, function(row, f)
    local tracked = FD.track and FD.track.guid == f.guid
    -- Simge: gerçekten konmuş işaret varsa o; yoksa canlı (yeşil) / ölü (gri) nokta.
    row.icon:SetTexture(f.mark and ("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. f.mark)
      or (f.dead and "Interface\\COMMON\\Indicator-Gray") or "Interface\\COMMON\\Indicator-Green")
    row.icon:SetAlpha(f.dead and 0.6 or 1)
    local col = f.player and F.ClassColor(f.class) or (f.dead and "|cff777777" or "|cffffffff")
    row.name:SetText(col .. f.name .. "|r" .. (f.watch and ("  |cff88ccff(" .. L["izleme"] .. ")|r") or ""))
    local where = f.kind == "vignette" and L["haritada"] or (f.group and L["grupta"]) or L["yakında"]
    row.state:SetText((f.dead and ("|cffff5544" .. L["ölü"] .. "|r") or ("|cff55dd77" .. L["canlı"] .. "|r")) .. "  ·  " .. where
      .. (tracked and ("  ·  |cffffcc33" .. L["takipte"] .. "|r") or "")
      .. ((not f.dead and not f.mark and f.kind == "unit") and ("  ·  |cff999999" .. L["işaretsiz"] .. "|r") or ""))
  end)
  c.found:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -2)
  c.found:SetPoint("RIGHT", c, "RIGHT", 0, 0)
  c.found:SetHeight(140)
  c.found.empty:SetText(L["Eşleşen kimse görünmüyor. İsim plakaları (V tuşu) açıksa daha çok şey görülür."])
  c.found.empty:SetWidth(CW - 40)

  -- İzleme listesi
  local h2 = W.Header(c, L["İzleme listesi (görününce her zaman uyarır)"])
  h2:SetPoint("TOPLEFT", c.found, "BOTTOMLEFT", 0, -8)
  h2:SetPoint("RIGHT", c, "RIGHT", 0, 0)
  local clearAll = W.Button(h2, L["Temizle"], 70, 18, function(self)
    if self.confirm then
      FD:WatchClear()
      self.confirm = nil
      self.label:SetText(L["Temizle"])
    else
      self.confirm = true
      self.label:SetText("|cffff5544" .. L["Emin misin?"] .. "|r")
    end
  end, L["Temizle"], L["İzleme listesindeki bütün isimleri siler."])
  clearAll:SetPoint("BOTTOMRIGHT", 0, 3)
  clearAll:SetScript("OnHide", function(self) self.confirm = nil self.label:SetText(L["Temizle"]) end)
  local hint = W.Text(h2, L["Tık: ara  ·  X: sil"], 10, C.dim, "RIGHT")
  hint:SetPoint("RIGHT", clearAll, "LEFT", -8, 0)
  c.watch = W.List(c, 20, function(row)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.name = W.Text(row, "", 12, C.text)
    row.name:SetPoint("LEFT", 8, 0)
    -- Satırdaki X: bu ismi izleme listesinden siler.
    local x = CreateFrame("Button", nil, row)
    x:SetSize(16, 16)
    x:SetPoint("RIGHT", -6, 0)
    x.t = x:CreateTexture(nil, "ARTWORK")
    x.t:SetAllPoints()
    x.t:SetTexture("Interface\\Buttons\\UI-StopButton")
    x.t:SetVertexColor(1, 0.45, 0.4)
    x:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    x:SetScript("OnClick", function() if row.data then FD:Watch(row.data, true) end end)
    x:SetScript("OnEnter", function(self) W.Tip(self, L["Sil"], L["Bu ismi izleme listesinden çıkarır."]) end)
    x:SetScript("OnLeave", W.HideTip)
    row:SetScript("OnClick", function(self, button)
      if not self.data then return end
      if button == "RightButton" then
        FD:Watch(self.data, true)
      elseif button == "LeftButton" then
        FD:Search(self.data, "manual")
      end
    end)
  end, function(row, name)
    row.name:SetText(name)
  end)
  c.watch:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -2)
  c.watch:SetPoint("BOTTOMRIGHT", 0, 40)
  c.watch.empty:SetText(L["İzleme listesi boş."])

  local foot = W.Text(c, L["Tuş atama: Oyun Menüsü > Tuş Atamaları > Eklentiler > Igigal > \"Hedef bulucu: hedef al\"."], 10, C.dim)
  foot:SetPoint("BOTTOMLEFT", 0, 20)
  foot:SetPoint("RIGHT", c, "RIGHT", 0, 0)
  foot:SetWordWrap(true)
  local foot2 = W.Text(c, L["Güvenli: hedef alma sadece senin tıklamanla / tuşunla olur (Blizzard'ın güvenli butonu)."], 10, { 0.4, 0.75, 0.45 })
  foot2:SetPoint("BOTTOMLEFT", 0, 2)
  foot2:SetPoint("RIGHT", c, "RIGHT", 0, 0)
end

local function refresh(c)
  if FD.query then
    local t = FD.track
    c.status:SetText(L["Aranıyor:"] .. " " .. FD.query .. (t and ("  →  " .. t.name) or ""))
    local alive, dead = 0, 0
    for _, f in ipairs(FD.found) do
      if f.main then if f.dead then dead = dead + 1 else alive = alive + 1 end end
    end
    c.sub:SetText(L["%d canlı, %d ölü görülüyor"]:format(alive, dead) .. (FD.source == "tar" and ("  ·  " .. L["/tar ile başladı"]) or ""))
  else
    c.status:SetText(L["Arama kapalı"])
    c.sub:SetText(L["İsim yaz ve Enter'a bas (veya sohbete /bul isim)."])
  end
  c.found:SetData(FD.found)
  c.watch:SetData(F.db and F.db.finderWatch or {})
end

F.UI:AddTab("finder", "Hedef", build, refresh)

-- Sohbet komutu: /bul isim (boş: durdur)
SLASH_IGIGALFIND1 = "/bul"
SLASH_IGIGALFIND2 = "/falbul"
SlashCmdList.IGIGALFIND = function(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if msg == "test" then
    FD:Diagnose()
    return
  end
  if msg == "" then
    FD:Stop()
    F.Print(F.L["arama durduruldu."])
  else
    FD:Search(msg, "manual")
  end
end
