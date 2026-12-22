-- Ayarlar sekmesi (kaydırılabilir).
local F = Igigal
local W = F.W
local C = W.C
local L = F.L

local controls = {}

local function build(c)
  local CW = F.UI.CONTENT_W
  local scroll = CreateFrame("ScrollFrame", nil, c)
  scroll:SetPoint("TOPLEFT")
  scroll:SetPoint("BOTTOMRIGHT", -8, 0)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(CW - 12, 10)
  scroll:SetScrollChild(child)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, child:GetHeight() - self:GetHeight())
    local v = math.max(0, math.min(max, self:GetVerticalScroll() - delta * 40))
    self:SetVerticalScroll(v)
  end)

  local y = 0
  local function add(widget, gap)
    widget:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    widget:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    y = y + widget:GetHeight() + (gap or 8)
    if widget.Refresh then controls[#controls + 1] = widget end
    return widget
  end
  local pct = function(v) return math.floor(v * 100 + 0.5) .. "%" end

  -- Güvenlik notu
  local safe = W.Panel("Frame", child, nil, { 0.06, 0.12, 0.07, 1 }, { 0.25, 0.5, 0.3, 1 })
  safe:SetHeight(78)
  local st = W.Text(safe, "|cff55dd77" .. L["GÜVENLİ:"] .. "|r " .. L["Bu eklenti sadece oyunun olaylarını okur."] .. "\n"
    .. L["Otomatik olta atmaz, tıklamaz, loot toplamaz, zar atmaz, üretim ve AH alım/satımı yapmaz."] .. "\n"
    .. L["Hedef alma sadece sen tıklayınca / tuşa basınca olur. Sohbete sadece sen butona basınca yazar."] .. "\n"
    .. L["Blizzard pencerelerine dokunmaz."], 11, C.text)
  st:SetWordWrap(true)
  st:SetPoint("TOPLEFT", 8, -8)
  st:SetPoint("RIGHT", -8, 0)
  add(safe, 12)

  -- Dil
  add(W.Header(child, L["Dil / Language"]), 6)
  local langOpts = {}
  for _, l in ipairs(F.LANGUAGE_LIST) do langOpts[#langOpts + 1] = { l[1], l[2] } end
  local lang = W.Cycle(child, L["Dil"], "language", langOpts, L["Değişiklik arayüz yeniden yüklenince geçerli olur."], 140)
  add(lang)
  local reload = W.Button(child, L["Uygula (arayüzü yeniden yükle)"], 240, 22, function() ReloadUI() end)
  reload:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 30
  local zh = W.Text(child, L["Çince: Çince olmayan oyun istemcisinde Çince yazı tipi bulunmayabilir; o zaman harfler kutucuk görünür."], 10, C.dim)
  zh:SetWordWrap(true)
  zh:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  zh:SetPoint("RIGHT", child, "RIGHT", 0, 0)
  y = y + 30

  -- Modüller: her özellik ayrı eklenti; buradan veya oyunun AddOn listesinden açılıp kapanır.
  add(W.Header(child, L["Modüller"]), 6)
  local mnote = W.Text(child, L["Her özellik ayrı bir modüldür. Kapalı modül hiç yüklenmez; bellek ve işlemci harcamaz."]
    .. " " .. L["AddOn listesinde de açılıp kapatılabilir."], 11, C.dim)
  mnote:SetWordWrap(true)
  mnote:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  mnote:SetPoint("RIGHT", child, "RIGHT", 0, 0)
  y = y + 34
  for _, m in ipairs(F.MODULES) do
    local row = CreateFrame("Frame", nil, child)
    row:SetHeight(24)
    row.label = W.Text(row, L[m.title], 13, C.text)
    row.label:SetPoint("LEFT", 0, 0)
    row.state = W.Text(row, "", 11, C.dim)
    row.state:SetPoint("LEFT", row.label, "RIGHT", 10, 0)
    row.button = W.Button(row, "", 110, 20, function()
      F.SetModuleEnabled(m.addon, not F.ModuleEnabled(m.addon))
      row:Refresh()
    end)
    row.button:SetPoint("RIGHT", 0, 0)
    function row:Refresh()
      local on, loaded = F.ModuleEnabled(m.addon), F.ModuleLoaded(m.addon)
      self.button.label:SetText(on and ("|cff55dd77" .. L["açık"] .. "|r") or ("|cffff5544" .. L["kapalı"] .. "|r"))
      local st = loaded and L["yüklü"] or L["yüklü değil"]
      if on ~= loaded then st = st .. "  ·  |cffffcc33" .. L["Değişiklik arayüz yeniden yüklenince geçerli olur."] .. "|r" end
      self.state:SetText(st)
    end
    add(row, 4)
  end
  local mreload = W.Button(child, L["Uygula (arayüzü yeniden yükle)"], 240, 22, function() ReloadUI() end)
  mreload:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 34

  add(W.Header(child, L["Genel"]), 6)
  add(W.Stepper(child, L["Pencere boyutu"], "scale", 0.6, 1.6, 0.05, pct))
  add(W.Stepper(child, L["Saydamlık"], "alpha", 0.3, 1.0, 0.05, pct))
  add(W.Check(child, L["Pencereleri kilitle"], "locked", L["Sürüklenerek taşınmasın"]))
  add(W.Check(child, L["Minimap butonunu gizle"], "minimapHide", L["/fal ile yine açılır"], function()
    if F.Minimap then F.Minimap:Update() end
  end))
  add(W.Check(child, L["AH komisyonunu düş (%5)"], "ahCut", L["Gerçekte eline geçecek net değeri gösterir (balık ve meslek)"]), 14)

  if F.Fishing then
  add(W.Header(child, L["Balıkçılık"]), 6)
  add(W.Cycle(child, L["Değer kaynağı"], "priceMode", {
    { "best", L["AH, yoksa satıcı"] }, { "ah", L["Sadece AH"] }, { "vendor", L["Sadece satıcı"] },
  }, L["Fiyatı olmayan eşya toplama eklenmez"], 150))
  add(W.Check(child, L["Olta atınca süreyi başlat"], "autoStart"))
  add(W.Stepper(child, L["AFK durdurma"], "idleMinutes", 0, 30, 1, function(v)
    return v == 0 and L["kapalı"] or L["%d dk"]:format(v)
  end, L["Bu süre olta atmazsan süre durur (saatlik doğru kalır)"]))
  add(W.Check(child, L["Son yakalananı göster"], "showLastCaught"))
  add(W.Check(child, L["Nadir yakalamada ses çal"], "fishSound", L["Mavi ve üstü kalitede eşya yakalanınca"]))
  add(W.Check(child, L["Olta atınca pencereyi aç"], "autoOpenFishing"))
  add(W.Check(child, L["Bölge değişince oturumu bitir"], "resetOnZone", L["Kapalıysa oturum sen bitirene kadar sürer"]))
  add(W.Check(child, L["Tüm kutuları say"], "trackAllContainers", L["Kapalıysa sadece balık tutarken açılan sandıklar sayılır"]), 14)

  end
  if F.Rolls then
  add(W.Header(child, L["Need / Greed zarları"]), 6)
  add(W.Check(child, L["Zar başlayınca takip penceresini aç"], "rollTracker", L["Kim Need / Greed attı canlı görünür"]))
  add(W.Stepper(child, L["Kazanan sonrası bekleme"], "rollLinger", 3, 120, 1, function(v) return L["%d sn"]:format(v) end,
    L["Sonuç ekranda bu kadar kalır (fare üstündeyken kapanmaz)"]))
  add(W.Cycle(child, L["En düşük kalite"], "rollMinQuality", {
    { 0, "|cff9d9d9d" .. L["Gri"] .. "|r" }, { 1, "|cffffffff" .. L["Beyaz"] .. "|r" }, { 2, "|cff1eff00" .. L["Yeşil"] .. "|r" },
    { 3, "|cff0070dd" .. L["Mavi"] .. "|r" }, { 4, "|cffa335ee" .. L["Mor"] .. "|r" },
  }, L["Bundan düşük eşyalar takip penceresinde gösterilmez"], 110))
  add(W.Stepper(child, L["Takip penceresi boyutu"], "rollTrackerScale", 0.6, 1.6, 0.05, pct))
  add(W.Check(child, L["Sohbetteki zar kalabalığını gizle"], "hideRollSpam", L["'X Need seçti' satırları gizlenir, kazanan görünür"]))
  add(W.Cycle(child, L["Paylaş butonu"], "shareChannel", {
    { "auto", L["Grup sohbetine"] }, { "self", L["Sadece bana"] },
  }, L["Sonucu paylaş butonuna basınca nereye yazsın"], 130))
  local pos = W.Button(child, L["Takip penceresinin yerini sıfırla"], 240, 22, function()
    if F.db and F.db.pos then F.db.pos.tracker = nil end
    if F.RollTracker then F.RollTracker:ResetPos() end
  end)
  pos:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 34

  end
  if F.Craft then
  add(W.Header(child, L["Meslekler"]), 6)
  add(W.Cycle(child, L["Fiyat yöntemi"], "craftPriceMode", {
    { "latest", L["Son tarama"] }, { "avg7", L["7 günlük ortalama"] },
  }, L["7 gün: AH kapanışlarında kaydedilen örneklerin ortalaması (en az 2)"], 150))
  add(W.Check(child, L["Satıcıdan alınabilen malzemede satıcı fiyatı"], "craftUseVendor",
    L["İplik, flux, şişe gibi: bir satıcı penceresi açınca fiyatı öğrenilir"]))
  local resetObs = W.Button(child, L["Yerel fiyat örneklerini sıfırla"], 240, 22, function(self)
    if self.confirm then
      F.Price.ResetSamples()
      self.confirm = nil
      self.label:SetText(L["Yerel fiyat örneklerini sıfırla"])
      F.Print(L["fiyat örnekleri silindi."])
    else
      self.confirm = true
      self.label:SetText("|cffff5544" .. L["Emin misin?"] .. "|r")
    end
  end)
  resetObs:SetScript("OnHide", function(self) self.confirm = nil self.label:SetText(L["Yerel fiyat örneklerini sıfırla"]) end)
  resetObs:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 34

  end
  if F.Finder then
  add(W.Header(child, L["Hedef bulucu"]), 6)
  add(W.Check(child, L["/tar komutunu izle"], "finderHookTar", L["/tar yazınca hedefe işaret, yön oku ve ses eklenir"]))
  add(W.Check(child, L["Hedefe işaret koy"], "finderMark", L["Butona tıklayınca / tuşa basınca konur; birden çok mob varsa farklı işaretler. Raid'de lider/yardımcı yetkisi gerekir."]))
  add(W.Cycle(child, L["İşaret"], "finderMarkIndex", {
    { 2, W.Inline("Interface\\TargetingFrame\\UI-RaidTargetingIcon_2", 14) .. " " .. L["Daire"] },
    { 1, W.Inline("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1", 14) .. " " .. L["Yıldız"] },
    { 3, W.Inline("Interface\\TargetingFrame\\UI-RaidTargetingIcon_3", 14) .. " " .. L["Elmas"] },
    { 4, W.Inline("Interface\\TargetingFrame\\UI-RaidTargetingIcon_4", 14) .. " " .. L["Üçgen"] },
    { 5, W.Inline("Interface\\TargetingFrame\\UI-RaidTargetingIcon_5", 14) .. " " .. L["Ay"] },
    { 6, W.Inline("Interface\\TargetingFrame\\UI-RaidTargetingIcon_6", 14) .. " " .. L["Kare"] },
    { 7, W.Inline("Interface\\TargetingFrame\\UI-RaidTargetingIcon_7", 14) .. " " .. L["Çarpı"] },
    { 8, W.Inline("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", 14) .. " " .. L["Kurukafa"] },
  }, nil, 120))
  add(W.Check(child, L["Bulununca ses çal"], "finderSound"))
  add(W.Check(child, L["Yön okunu göster"], "finderArrow", L["Ekranın üstünde dönen ok ve mesafe; hedef ekrandaysa kafasının üstünde işaret"]))
  add(W.Check(child, L["Ararken isim plakalarını aç"], "finderPlates", L["Yön ve uzaklık isim plakasından bulunur. Dost oyuncu/NPC plakaları kapalıysa arama boyunca açılır, bitince eski hâline döner."]))
  add(W.Check(child, L["Mini haritada hedefe noktalı yol çiz"], "finderWaypoint", L["Oyuncudan hedefe doğru noktalar ve hedefin işareti"]))
  add(W.Stepper(child, L["Aynı hedef için tekrar uyarı"], "finderAlertCooldown", 10, 600, 10, function(v) return L["%d sn"]:format(v) end))
  add(W.Stepper(child, L["Hedef butonu boyutu"], "finderScale", 0.6, 1.6, 0.05, pct))
  local fpos = W.Button(child, L["Hedef butonunun yerini sıfırla"], 240, 22, function()
    if F.db and F.db.pos then F.db.pos.finder = nil end
    F.Finder:ResetPos()
  end)
  fpos:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 34

  end
  if F.Inventory then
  add(W.Header(child, L["Envanter"]), 6)
  add(W.Check(child, L["Meslek penceresinde malzemelerin yerini göster"], "invProfPanel",
    L["Çanta, banka, posta, hesap bankası ve alt karakterler"]))
  add(W.Check(child, L["Eşya ipucunda kimde kaç tane olduğunu göster"], "invTooltip"))
  add(W.Check(child, L["Alt karakterleri de say"], "invAlts", L["Aynı sunucudakiler; o karaktere en son girdiğin andaki hâli"]))
  add(W.Check(child, L["Posta kutusunu da say"], "invMail"))
  local chars = {}
  for _, ch in ipairs(F.Inventory:Characters()) do
    chars[#chars + 1] = { ch.key, ch.key .. (ch.me and (" (" .. L["sen"] .. ")") or "") }
  end
  if #chars > 0 then
    if F.Get("invForget") == "" then F.Set("invForget", chars[1][1]) end
    add(W.Cycle(child, L["Karakter"], "invForget", chars, nil, 220))
    local forget = W.Button(child, L["Seçili karakterin envanter kaydını sil"], 280, 22, function(self)
      if self.confirm then
        F.Inventory:Forget(F.Get("invForget"))
        F.Print(L["envanter kaydı silindi:"] .. " " .. tostring(F.Get("invForget")))
        self.confirm = nil
        self.label:SetText(L["Seçili karakterin envanter kaydını sil"])
      else
        self.confirm = true
        self.label:SetText("|cffff5544" .. L["Emin misin?"] .. "|r")
      end
    end, L["Seçili karakterin envanter kaydını sil"], L["Sildiğin ya da artık oynamadığın karakter için."])
    forget:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    y = y + 34
  end
  end
  if F.Sparkles then
  add(W.Header(child, L["Parıltı"]), 6)
  add(W.Check(child, L["Parıltıları aç"], "spEnabled"))
  for _, cat in ipairs(F.Sparkles.CATEGORIES) do add(W.Check(child, L[cat.name], cat.key), 2) end
  add(W.Check(child, L["Görev eşyaları (oyunun kendi parıltısı)"], "spQuestItems"))
  local spOpen = W.Button(child, L["Stil, renk ve önizleme"], 240, 22, function() F.UI:Show("sparkles") end)
  spOpen:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 34

  end
  if F.MarkPing then
  add(W.Header(child, L["İşaret ve ping tekerleği"]), 6)
  add(W.Check(child, L["Tekerleği aç"], "mpEnabled"))
  local mpOpen = W.Button(child, L["Tetik, sıra ve önizleme"], 240, 22, function() F.UI:Show("markping") end)
  mpOpen:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 34

  end
  add(W.Header(child, L["Komutlar"]), 6)
  local cmds = W.Text(child, "/fal  ·  /fal balik  ·  /fal zar  ·  /fal meslek  ·  /fal hedef  ·  /fal ayar\n"
    .. "/bul " .. L["isim"] .. "  ·  /tar " .. L["isim"] .. "  ·  /cpa  ·  /fal test  ·  /fal bitir  ·  /fal rapor  ·  /fal hata", 11, C.dim)
  cmds:SetWordWrap(true)
  cmds:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  cmds:SetPoint("RIGHT", child, "RIGHT", 0, 0)
  y = y + 44

  child:SetHeight(y)
end

local function refresh()
  for _, w in ipairs(controls) do w:Refresh() end
end

F.UI:AddTab("settings", "Ayarlar", build, refresh)
