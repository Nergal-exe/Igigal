-- Parıltı sekmesi: ne parlasın, nasıl görünsün, canlı önizleme, komutlar.
local F = Igigal
local SP = F.Sparkles
local W = F.W
local C = W.C
local L = F.L

local controls = {}
local preview

local function say(text) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(F.ChatSafe and F.ChatSafe(text) or text) end end

-- Renk seçici (oyunun kendi ColorPickerFrame'i)
local function pickColor(cat, onDone)
  if not ColorPickerFrame then return end
  local r, g, b = SP.Color(cat)
  local function apply(nr, ng, nb)
    F.db.spColors = F.db.spColors or {}
    F.db.spColors[cat] = { nr, ng, nb }
    F:Fire("FAL_SETTING", "spColors")
    if onDone then onDone() end
  end
  local function current()
    local cr, cg, cb = ColorPickerFrame:GetColorRGB()
    apply(cr, cg, cb)
  end
  if ColorPickerFrame.SetupColorPickerAndShow then
    ColorPickerFrame:SetupColorPickerAndShow({
      r = r, g = g, b = b, hasOpacity = false,
      swatchFunc = current,
      cancelFunc = function() apply(r, g, b) end,
    })
  else
    ColorPickerFrame.hasOpacity = false
    ColorPickerFrame.func = current
    ColorPickerFrame.cancelFunc = function() apply(r, g, b) end
    ColorPickerFrame:SetColorRGB(r, g, b)
    ColorPickerFrame:Hide()
    ColorPickerFrame:Show()
  end
end

local function swatch(parent, cat)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(36, 16)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.edge = W.Solid(b, { 0.3, 0.3, 0.32, 1 }, "BORDER")
  b.edge:SetAllPoints()
  b.fill = b:CreateTexture(nil, "ARTWORK")
  b.fill:SetPoint("TOPLEFT", 1, -1)
  b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
  function b:Refresh() self.fill:SetColorTexture(SP.Color(cat)) end
  b:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then
      if F.db.spColors then F.db.spColors[cat] = nil end
      F:Fire("FAL_SETTING", "spColors")
      self:Refresh()
    else
      pickColor(cat, function() self:Refresh() end)
    end
  end)
  b:SetScript("OnEnter", function(self) W.Tip(self, L["Renk"], L["Sol tık: renk seç. Sağ tık: varsayılan renk."]) end)
  b:SetScript("OnLeave", W.HideTip)
  b:Refresh()
  return b
end

-- Önizleme: seçili stil ve kategori, ekranda nasıl görüneceği
local PREVIEW_ICONS = SP.ICONS
local previewCat = "herb"

local function buildPreview(parent)
  local p = W.Panel("Frame", parent, nil, { 0.02, 0.03, 0.03, 1 }, C.edgeSoft)
  p:SetHeight(170)
  p:SetClipsChildren(true)
  -- Tek parça, yumuşak geçişli zemin (üstten alta koyu -> hafif yeşil); keskin çizgi yok
  local ground = p:CreateTexture(nil, "BACKGROUND", nil, 1)
  ground:SetPoint("TOPLEFT", 1, -1)
  ground:SetPoint("BOTTOMRIGHT", -1, 1)
  ground:SetTexture("Interface\\Buttons\\WHITE8X8")
  if ground.SetGradient and CreateColor then
    ground:SetGradient("VERTICAL", CreateColor(0.06, 0.09, 0.05, 1), CreateColor(0.02, 0.03, 0.03, 1))
  else
    ground:SetColorTexture(0.03, 0.05, 0.04, 1)
  end
  p.icon = p:CreateTexture(nil, "ARTWORK")
  p.icon:SetSize(44, 44)
  p.icon:SetPoint("CENTER", 0, -22)
  p.fx = SP.NewEffect(p)
  p.fx:SetPoint("CENTER", p.icon, "CENTER", 0, 0)
  p.fx:SetFrameLevel(p:GetFrameLevel() + 5)
  p.title = W.Text(p, "", 12, C.gold)
  p.title:SetPoint("TOPLEFT", 8, -6)
  p.hint = W.Text(p, L["Önizleme: tıkla, sonraki tür"], 10, C.dim)
  p.hint:SetPoint("TOPRIGHT", -8, -7)
  p:EnableMouse(true)
  p:SetScript("OnMouseUp", function(self, mouse)
    local i = 1
    for j, c in ipairs(SP.CATEGORIES) do if c.id == previewCat then i = j end end
    i = i + (mouse == "RightButton" and -1 or 1)
    if i > #SP.CATEGORIES then i = 1 elseif i < 1 then i = #SP.CATEGORIES end
    previewCat = SP.CATEGORIES[i].id
    self:Refresh()
  end)
  function p:Refresh()
    local c = SP.BY_ID[previewCat]
    self.icon:SetTexture(PREVIEW_ICONS[previewCat])
    self.title:SetText(L[c.name])
    for _, g in ipairs(self.fx.glints) do g.placed = false end
    self.fx:Paint(previewCat, false, L[c.name])
    self.fx:Run(true)
  end
  p:SetScript("OnShow", function(self) self:Refresh() end)
  return p
end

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
    self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * 40)))
  end)

  local y = 0
  local function add(widget, gap)
    widget:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    widget:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    y = y + widget:GetHeight() + (gap or 8)
    if widget.Refresh then controls[#controls + 1] = widget end
    return widget
  end
  local function text(s, size, color, h)
    local t = W.Text(child, s, size or 11, color or C.dim)
    t:SetWordWrap(true)
    t:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    t:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    t:SetWidth(CW - 12)
    y = y + (h or (t:GetStringHeight() + 8))
    return t
  end
  local pct = function(v) return math.floor(v * 100 + 0.5) .. "%" end

  local safe = W.Panel("Frame", child, nil, { 0.06, 0.12, 0.07, 1 }, { 0.25, 0.5, 0.3, 1 })
  local st = W.Text(safe, "|cff55dd77" .. L["GÜVENLİ:"] .. "|r " .. L["Yakındaki bitki, maden, sandık ve görev nesnelerinin üstünde parıltı. Hiçbir şeye tıklamaz, toplamaz, hedef almaz; sadece oyunun kendi görüntü ayarlarını kullanır."], 11, C.text)
  st:SetWordWrap(true)
  st:SetPoint("TOPLEFT", 8, -8)
  st:SetPoint("RIGHT", -8, 0)
  st:SetWidth(CW - 30)
  safe:SetHeight(st:GetStringHeight() + 16)
  add(safe, 10)

  add(W.Check(child, L["Parıltıları aç"], "spEnabled", L["Hepsini birden açar / kapatır."]), 8)

  preview = add(buildPreview(child), 12)

  add(W.Header(child, L["Neler parlasın"]), 6)
  for _, cat in ipairs(SP.CATEGORIES) do
    local row = W.Check(child, L[cat.name], cat.key)
    local sw = swatch(row, cat.id)
    sw:SetPoint("TOPRIGHT", 0, -3)
    local r0 = row.Refresh
    function row:Refresh() r0(self) sw:Refresh() end
    add(row, 2)
  end
  y = y + 6
  add(W.Check(child, L["Görev eşyaları (oyunun kendi parıltısı)"], "spQuestItems",
    L["Görev için toplanacak eşyalar ve görev NPC'leri. Grafik ayarı değişince oyun kapatır, Igigal geri açar. Kapatınca oyunu yeniden başlatman gerekir."]))
  add(W.Check(child, L["Sadece mesleğim varsa"], "spOwnProf",
    L["Bitki için Bitkicilik, maden için Madencilik, yüzme için Yüzücülük gerekir."]), 12)

  add(W.Header(child, L["Görünüm"]), 6)
  local styles = {}
  for _, s in ipairs(SP.STYLES) do styles[#styles + 1] = { s.id, L[s.name] } end
  add(W.Cycle(child, L["Stil"], "spStyle", styles, L["Sol tık: sonraki, sağ tık: önceki."], 150))
  add(W.Cycle(child, L["Tepesinde işaret"], "spMarker", {
    { "icon", L["Simge ve ok"] }, { "pointer", L["İkili ok"] }, { "arrow", L["Sadece ok"] }, { "off", L["Yok"] },
  }, L["Parlayan nesnenin tepesinde türünün simgesi ve aşağıyı gösteren bir ok."], 150))
  add(W.Stepper(child, L["Boyut"], "spSize", 0.5, 2, 0.1, pct))
  add(W.Stepper(child, L["Parlaklık"], "spBright", 0.3, 1, 0.1, pct))
  add(W.Check(child, L["Nesnenin adını yaz"], "spLabel"))
  add(W.Check(child, L["Bitki / maden / sandık bulununca ses çal"], "spSound"))
  add(W.Check(child, L["Parıltının altındaki isim plakasını gizle"], "spHidePlate", L["Cesetlerde boş can çubuğu kalmaz."]))
  add(W.Check(child, L["Savaşta gizle"], "spHideCombat"), 12)

  add(W.Header(child, L["Ne kadar uzağa baksın"]), 6)
  add(W.Cycle(child, L["Yön"], "spArc", {
    { 2, L["Her yön"] }, { 1, L["Önümdekiler"] }, { 0, L["Tam önüm"] },
  }, L["Oyun hangi yöndeki nesneyi seçsin."], 150))
  add(W.Stepper(child, L["Mesafe"], "spRange", 5, 30, 5, function(v) return L["%d metre"]:format(v) end,
    L["Oyun bundan uzaktaki nesneyi seçmez; WoW Forever'da en çok yaklaşık 15 metre."]), 12)

  add(W.Header(child, L["Kendine büyü koruması"]), 6)
  add(W.Cycle(child, L["Etkileşim hedefini durdur"], "spSafeCast", {
    { "units", L["Savaşta ve canlı birimde"] }, { "combat", L["Sadece savaşta"] }, { "off", L["Hiç"] },
  }, L["Etkileşim hedefi bir oyuncu veya NPC seçince hedefsiz büyüler ona gidebilir. Igigal o an etkileşim hedefini durdurur, birkaç metre yürüyünce geri açar. Satıcı, bankacı gibi NPC'lere dokunmaz."], 190), 12)

  add(W.Header(child, L["Bilmen gerekenler"]), 6)
  text("• " .. L["Oyun aynı anda sadece bir nesneyi seçer ve yaklaşık 15 metreden uzağı seçmez; parıltı en yakındaki / önündeki nesnede görünür."] .. "\n"
    .. "• " .. L["Gri parıltı: şu an kullanılamaz (meslek seviyen yetmiyor veya uzak)."] .. "\n"
    .. "• " .. L["Değiştirilen oyun ayarları çıkışta eski hâline döner; girişte yeniden açılır."], 11, C.dim)
  local diag = W.Button(child, L["Tanı (sohbete yaz)"], 180, 22, function()
    F.Print("Sparkles:")
    for _, line in ipairs(SP.Diagnose()) do say("  " .. line) end
  end)
  diag:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  local restore = W.Button(child, L["Oyun ayarlarını geri koy"], 200, 22, function()
    F.Set("spEnabled", false)
    SP.RestoreCVars(true)
    F.Print(L["parıltılar kapatıldı, oyun ayarları geri kondu."])
  end)
  restore:SetPoint("LEFT", diag, "RIGHT", 8, 0)
  y = y + 32
  text("/parla  ·  /parla " .. L["yardım"], 11, C.dim)
  child:SetHeight(y)
end

local function refresh()
  for _, w in ipairs(controls) do w:Refresh() end
  if preview and preview:IsVisible() then preview:Refresh() end
end

F.UI:AddTab("sparkles", "Parıltı", build, refresh)

F:On("FAL_SETTING", function(key)
  if type(key) == "string" and key:match("^sp") and preview and preview:IsVisible() then preview:Refresh() end
end)

-- Komutlar --------------------------------------------------------------------------------------
local HELP = {
  { "", "Parıltı sekmesini açar." },
  { "aç / kapat", "Parıltıları açar / kapatır." },
  { "bitki / maden / sandık / görev / balık / ceset", "O türün parıltısını açar / kapatır." },
  { "stil", "Sonraki parıltı stili." },
  { "test", "Seçili nesneyi ve oyun ayarlarını sohbete yazar." },
  { "geri", "Parıltıları kapatır ve oyun ayarlarını eski hâline koyar." },
  { "yardım", "Komutların kısa listesini sohbete yazar." },
}
local TOGGLES = {
  ["bitki"] = "spHerb", herb = "spHerb", ["maden"] = "spOre", ore = "spOre",
  ["sandık"] = "spChest", ["sandik"] = "spChest", chest = "spChest",
  ["görev"] = "spQuest", ["gorev"] = "spQuest", quest = "spQuest",
  ["balık"] = "spFish", ["balik"] = "spFish", fish = "spFish",
  ["ceset"] = "spCorpse", corpse = "spCorpse",
}

local function onOff(v) return v and ("|cff55dd77" .. L["açık"] .. "|r") or ("|cffff5544" .. L["kapalı"] .. "|r") end

SLASH_IGIGALSPARKLES1 = "/parla"
SLASH_IGIGALSPARKLES2 = "/igiparla"
SLASH_IGIGALSPARKLES3 = "/igisparkles"
SlashCmdList.IGIGALSPARKLES = function(msg)
  msg = F.Lower(((msg or ""):gsub("^%s+", ""):gsub("%s+$", "")))
  if msg == "" then F.UI:Show("sparkles") return end
  if msg == "aç" or msg == "ac" or msg == "on" then
    F.Set("spEnabled", true) F.Print("Sparkles: " .. onOff(true))
  elseif msg == "kapat" or msg == "off" then
    F.Set("spEnabled", false) F.Print("Sparkles: " .. onOff(false))
  elseif TOGGLES[msg] then
    local key = TOGGLES[msg]
    F.Set(key, not F.Get(key))
    for _, c in ipairs(SP.CATEGORIES) do if c.key == key then F.Print(L[c.name] .. ": " .. onOff(F.Get(key))) end end
  elseif msg == "stil" or msg == "style" then
    local i = 1
    for j, s in ipairs(SP.STYLES) do if s.id == F.Get("spStyle") then i = j end end
    i = i % #SP.STYLES + 1
    F.Set("spStyle", SP.STYLES[i].id)
    F.Print(L["Stil"] .. ": " .. L[SP.STYLES[i].name])
  elseif msg == "test" then
    F.Print("Sparkles:")
    for _, line in ipairs(SP.Diagnose()) do say("  " .. line) end
  elseif msg == "geri" or msg == "restore" then
    F.Set("spEnabled", false)
    SP.RestoreCVars(true)
    F.Print(L["parıltılar kapatıldı, oyun ayarları geri kondu."])
  else
    F.Print("Sparkles /parla " .. L["yardım"] .. ":")
    for _, h in ipairs(HELP) do say("  |cffffcc33/parla " .. h[1] .. "|r  " .. L[h[2]]) end
  end
end
