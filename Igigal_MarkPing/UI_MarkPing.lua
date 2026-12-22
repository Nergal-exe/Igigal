-- İşaret ve Ping sekmesi: önizleme, tetik, savaş, sıra, komutlar.
local F = Igigal
local MP = F.MarkPing
local W = F.W
local C = W.C
local L = F.L

local controls = {}
local preview

local function say(text) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(F.ChatSafe(text)) end end

-- Önizleme: gerçek tekerleğin aynısı, ama hiçbir şeyi işaretlemez / pinglemez.
-- Ortadaki logo modu değiştirir; iki simgeye sırayla tıklamak yerlerini değiştirir.
local function buildPreview(parent)
  local p = W.Panel("Frame", parent, nil, { 0.09, 0.075, 0.055, 1 }, C.edgeSoft)
  p:SetHeight(226)
  p.mode = "mark"
  p.back = MP.Backdrop(p)
  p.title = W.Text(p, "", 13, C.gold)
  p.title:SetPoint("TOPLEFT", 8, -6)
  p.hint = W.Text(p, "", 11, C.dim, "CENTER")
  p.hint:SetPoint("BOTTOM", 0, 7)
  p.marks, p.pings = {}, {}

  for i = 1, 8 do
    local b = CreateFrame("Button", nil, p)
    b:SetSize(34, 34)
    b.ring = b:CreateTexture(nil, "BACKGROUND")
    b.ring:SetTexture(MP.MEDIA .. "Ring")
    b.ring:SetVertexColor(1, 0.82, 0.2)
    b.ring:SetPoint("CENTER")
    b.ring:SetSize(40, 40)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("CENTER")
    b.icon:SetSize(28, 28)
    b.icon:SetTexture(MP.RAID_ICON .. i)
    b:SetScript("OnClick", function()
      W.Sound()
      if not p.picked then p.picked = i
      else
        local a = p.picked
        p.picked = nil
        if a ~= i then MP.Swap(a, i) end
      end
      p:Refresh()
    end)
    b:SetScript("OnEnter", function(self) W.Tip(self, L[MP.MARKS[i]], L["İki simgeye sırayla tıkla: yerleri değişir."]) end)
    b:SetScript("OnLeave", W.HideTip)
    p.marks[i] = b
  end
  for i, ping in ipairs(MP.PINGS) do
    local b = CreateFrame("Frame", nil, p)
    b:SetSize(38, 38)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    MP.PingArt(b.icon, ping)
    local x, y = MP.Offset(i, #MP.PINGS)
    b:SetPoint("CENTER", p, "CENTER", x, y)
    b.text = W.Text(b, L[ping.name], 12, ping.color)
    if x > 1 then b.text:SetPoint("LEFT", b, "RIGHT", 6, 0)
    elseif x < -1 then b.text:SetPoint("RIGHT", b, "LEFT", -6, 0)
    else b.text:SetPoint("LEFT", b, "RIGHT", 6, y > 0 and 8 or -8) end
    p.pings[i] = b
  end

  p.center = CreateFrame("Button", nil, p)
  p.center:SetSize(60, 60)
  p.center:SetPoint("CENTER")
  MP.CenterArt(p.center)
  p.center:SetScript("OnClick", function()
    W.Sound()
    p.mode = p.mode == "mark" and "ping" or "mark"
    p.picked = nil
    p:Refresh()
  end)
  p.center:SetScript("OnEnter", function(self) self.glow:SetAlpha(1) end)
  p.center:SetScript("OnLeave", function(self) self.glow:SetAlpha(0) end)

  function p:Refresh()
    local mark = self.mode == "mark"
    self.back:Mode(self.mode)
    self.center:Mode(self.mode)
    self.title:SetText(mark and L["İşaret"] or L["Ping"])
    self.hint:SetText(mark and (self.picked and L["Şimdi yer değiştireceği simgeye tıkla."]
      or L["Önizleme: ortaya tıkla, mod değişsin. İki simgeye tıkla, yerleri değişsin."])
      or L["Önizleme: ortaya tıkla, mod değişsin."])
    for pos, m in ipairs(MP.Order()) do
      local b = self.marks[m]
      local x, y = MP.Offset(pos, 8)
      b:ClearAllPoints()
      b:SetPoint("CENTER", self, "CENTER", x, y)
      b:SetShown(mark)
      b.ring:SetShown(self.picked == m)
    end
    for _, b in ipairs(self.pings) do b:SetShown(not mark) end
  end
  return p
end

-- Tuş yakalama satırı: tıkla, tuşa bas. Dolu tuşta ikinci basış ister, eski atamayı habersiz silmez.
local MOUSE = { MiddleButton = "BUTTON3" }
local MODKEYS = { LALT = 1, RALT = 1, LCTRL = 1, RCTRL = 1, LSHIFT = 1, RSHIFT = 1, LMETA = 1, RMETA = 1, UNKNOWN = 1 }

local function keyText(key)
  local t = key and F.call(GetBindingText, key)
  return type(t) == "string" and t ~= "" and t or key
end

local function buildKeyRow(parent)
  local r = CreateFrame("Frame", nil, parent)
  r:SetHeight(40)
  local title = W.Text(r, L["Aç / kapat tuşu"], 13, C.text)
  title:SetPoint("TOPLEFT", 0, -2)
  local desc = W.Text(r, "", 11, C.dim)
  desc:SetPoint("TOPLEFT", 0, -22)
  local clear = W.Button(r, L["Sil"], 76, 22, function()
    r:Stop()
    if F.InCombat() then F.Print(L["Tuş savaşta değiştirilemez."]) return end
    MP.SetKey(nil)
    r:Refresh()
  end)
  clear:SetPoint("TOPRIGHT", 0, 0)
  local b = W.Button(r, "", 150, 22, function(_, button)
    if button ~= "LeftButton" then return end
    if r.listening then r:Stop() r:Refresh() return end
    if F.InCombat() then F.Print(L["Tuş savaşta değiştirilemez."]) return end
    r:Listen()
  end)
  b:SetPoint("RIGHT", clear, "LEFT", -4, 0)
  r.button, r.clear, r.desc = b, clear, desc

  function r:Stop()
    self.listening, self.pending = nil, nil
    b:SetScript("OnKeyDown", nil)
    b:SetScript("OnMouseWheel", nil)
    b:EnableMouseWheel(false)
    if not F.InCombat() then b:EnableKeyboard(false) end
  end
  function r:Refresh()
    if self.listening then return end
    local key = MP.GetKey()
    b.label:SetText(key and keyText(key) or L["Tuş yok"])
    b:SetActive(false)
    desc:SetText(L["Tıkla, sonra tuşa bas. Hedefin varsa hedef, yoksa zemin tekerleği açılır."])
  end
  function r:Take(key)
    if MODKEYS[key] then return end
    if key == "ESCAPE" then self:Stop() self:Refresh() return end
    if F.InCombat() then self:Stop() self:Refresh() return end
    if IsShiftKeyDown() then key = "SHIFT-" .. key end
    if IsControlKeyDown() then key = "CTRL-" .. key end
    if IsAltKeyDown() then key = "ALT-" .. key end
    local user = MP.KeyUser(key)
    if user and self.pending ~= key then
      self.pending = key
      b.label:SetText(keyText(key) .. " ?")
      desc:SetText("|cffff9955" .. L["%s şu an: %s. Değiştirmek için tekrar bas."]:format(keyText(key), user) .. "|r")
      return
    end
    local ok = MP.SetKey(key)
    self:Stop()
    self:Refresh()
    if not ok then desc:SetText("|cffff5555" .. L["Bu tuş atanamadı."] .. "|r") end
  end
  function r:Listen()
    self.listening, self.pending = true, nil
    b.label:SetText(L["Tuşa bas..."])
    b:SetActive(true)
    desc:SetText(L["Esc: vazgeç. Orta tuş, yan tuşlar ve tekerlek için fareyi bu düğmenin üstünde tut."])
    b:EnableKeyboard(true)
    if b.SetPropagateKeyboardInput then b:SetPropagateKeyboardInput(false) end
    b:SetScript("OnKeyDown", function(_, key) r:Take(key) end)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(_, d) r:Take(d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
  end
  b:SetScript("OnMouseDown", function(_, button)
    if not r.listening then return end
    local key = MOUSE[button] or (button:match("^Button(%d+)$") and "BUTTON" .. button:match("%d+"))
    if key then r:Take(key) end
  end)
  b:SetScript("OnHide", function() if r.listening then r:Stop() r:Refresh() end end)
  return r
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
  local function text(s, size, color)
    local t = W.Text(child, s, size or 11, color or C.dim)
    t:SetWordWrap(true)
    t:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    t:SetWidth(CW - 12)
    y = y + t:GetStringHeight() + 8
    return t
  end
  local pct = function(v) return math.floor(v * 100 + 0.5) .. "%" end

  local safe = W.Panel("Frame", child, nil, { 0.06, 0.12, 0.07, 1 }, { 0.25, 0.5, 0.3, 1 })
  local st = W.Text(safe, "|cff55dd77" .. L["GÜVENLİ:"] .. "|r " .. L["Her işaret ve her ping senin tıklamanla olur; oyunun kendi güvenli butonları kullanılır. Igigal kendiliğinden işaret koymaz, ping atmaz."], 11, C.text)
  st:SetWordWrap(true)
  st:SetPoint("TOPLEFT", 8, -8)
  st:SetWidth(CW - 30)
  safe:SetHeight(st:GetStringHeight() + 16)
  add(safe, 10)

  add(W.Check(child, L["Tekerleği aç"], "mpEnabled", L["İşaret ve ping tekerleğini açar / kapatır."]), 8)
  preview = add(buildPreview(child), 12)

  add(W.Header(child, L["Sabit tekerlek"]), 6)
  add(W.Check(child, L["Her zaman açık"], "mpPinned",
    L["Tekerlek ekranda sabit durur, tıklayınca kapanmaz. Hedefin varsa hedef, yoksa zemin simgeleri görünür."]))
  add(W.Check(child, L["Yerini kilitle"], "mpLocked", L["Kilitli değilken ortadaki logodan sürükleyerek taşı (savaş dışında)."]))
  local pos = W.Button(child, L["Yerini sıfırla"], 200, 22, function()
    if not MP.ResetPosition() then F.Print(L["Tekerlek savaşta taşınamaz."]) end
  end)
  pos:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 36

  add(W.Header(child, L["Nasıl açılır"]), 6)
  add(buildKeyRow(child), 8)
  add(W.Cycle(child, L["Tetik"], "mpTrigger", {
    { "alt", L["Alt + sol tık"] }, { "ctrl", L["Ctrl + sol tık"] }, { "shift", L["Shift + sol tık"] }, { "off", L["Sadece tuşla"] },
  }, L["Mob, oyuncu veya isim plakasında: hedef tekerleği. Boş zeminde: zemin tekerleği."], 170))
  add(W.Check(child, L["Savaşta da tıklamayla aç"], "mpCombat",
    L["Savaşta o tuş basılıyken farenin sol tuşuyla kamera dönmez. Kapalıysa savaşta tuş ataması kullan."]))
  add(W.Check(child, L["Tıklama sadece gruptayken"], "mpGroupOnly", L["Tuş atamaları tek başınayken de çalışır."]))
  add(W.Cycle(child, L["Açılış modu"], "mpStart", {
    { "last", L["Son kullanılan"] }, { "mark", L["Hep işaret"] }, { "ping", L["Hep ping"] },
  }, L["Ortadaki logoya tıklayınca mod değişir."], 170), 12)

  add(W.Header(child, L["Görünüm"]), 6)
  add(W.Stepper(child, L["Boyut"], "mpScale", 0.6, 1.8, 0.1, pct))
  add(W.Stepper(child, L["Kendiliğinden kapanma"], "mpTimeout", 2, 15, 1, function(v) return L["%d sn"]:format(v) end,
    L["Fare tekerleğin dışındayken bu süre sonra kapanır."]))
  local reset = W.Button(child, L["Simge sırasını sıfırla"], 200, 22, function() MP.ResetOrder() preview:Refresh() end)
  reset:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 36

  add(W.Header(child, L["Nasıl kullanılır"]), 6)
  text("• " .. L["Hedefe işaret: simgeye tıkla. Aynı simgeye bir daha tıklamak işareti kaldırır."] .. "\n"
    .. "• " .. L["Zemin işareti: simgeye tıkla, sonra zemine tıkla. Simgeye sağ tık o işareti, alttaki çarpı hepsini kaldırır. Grup gerekir."] .. "\n"
    .. "• " .. L["Hedefe ping: ping türüne tıkla. Zemine ping: türe tıkla, sonra zeminde istediğin yere tıkla."] .. "\n"
    .. "• " .. L["Sağ tık tekerleği kapatır; sabit tekerlekte logoya sağ tık hedef / zemin arasında geçer. Raid'de işaret için lider veya yardımcı olmak gerekir."] .. "\n"
    .. "• " .. L["Çok sık ping atınca oyun kısa süre engeller; bu sınır oyunundur."], 12, C.text)
  text(L["Tuş atamaları: Oyun Menüsü > Tuş Atamaları > AddOns > Igigal. Hedef tekerleği, imleç altı, zemin tekerleği ve 'sıradaki boş işaret' tuşu; hepsi savaşta da çalışır."])
  local diag = W.Button(child, L["Tanı (sohbete yaz)"], 180, 22, function()
    F.Print("Mark & Ping:")
    for _, line in ipairs(MP.Diagnose()) do say("  " .. line) end
  end)
  diag:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + 32
  text("/isaret  ·  /isaret " .. L["yardım"])
  child:SetHeight(y)
end

local function refresh()
  for _, w in ipairs(controls) do w:Refresh() end
end

F.UI:AddTab("markping", "İşaret/Ping", build, refresh)

-- Komutlar ----------------------------------------------------------------------------------------
local HELP = {
  { "", "Hedefin için tekerleği açar / kapatır." },
  { "zemin", "Zemin tekerleğini açar." },
  { "sabit", "Her zaman açık modunu açar / kapatır." },
  { "ayar", "İşaret / Ping sekmesini açar." },
  { "aç / kapat", "Tekerleği açar / kapatır (ayar)." },
  { "alt / ctrl / shift", "Tetik tuşunu değiştirir." },
  { "test", "Durumu sohbete yazar." },
  { "yardım", "Komutların kısa listesini sohbete yazar." },
}

SLASH_IGIGALMARK1 = "/isaret"
SLASH_IGIGALMARK2 = "/igimark"
SLASH_IGIGALMARK3 = "/igiping"
SlashCmdList.IGIGALMARK = function(msg)
  msg = F.Lower(((msg or ""):gsub("^%s+", ""):gsub("%s+$", "")))
  local function combat()
    if not F.InCombat() then return false end
    F.Print(L["Savaşta tekerleği tıklamayla veya tuş atamasıyla aç."])
    return true
  end
  if msg == "" then
    if combat() then return end
    if MP.IsShown() then MP.Close(true) elseif not MP.Open(F.Get("mpPinned") and not UnitExists("target") and "ground" or "unit") then F.Print(L["Önce bir hedef seç."]) end
  elseif msg == "zemin" or msg == "ground" then
    if not combat() then MP.Open("ground") end
  elseif msg == "sabit" or msg == "pin" then
    F.Set("mpPinned", not F.Get("mpPinned"))
    F.Print(L["Her zaman açık"] .. ": " .. (F.Get("mpPinned") and L["açık"] or L["kapalı"]))
  elseif msg == "ayar" or msg == "config" then
    F.UI:Show("markping")
  elseif msg == "aç" or msg == "ac" or msg == "on" then
    F.Set("mpEnabled", true) F.Print(L["İşaret ve ping tekerleği"] .. ": " .. L["açık"])
  elseif msg == "kapat" or msg == "off" then
    F.Set("mpEnabled", false) F.Print(L["İşaret ve ping tekerleği"] .. ": " .. L["kapalı"])
  elseif msg == "alt" or msg == "ctrl" or msg == "shift" then
    F.Set("mpTrigger", msg) F.Print(L["Tetik"] .. ": " .. msg)
  elseif msg == "test" then
    F.Print("Mark & Ping:")
    for _, line in ipairs(MP.Diagnose()) do say("  " .. line) end
  else
    F.Print("/isaret " .. L["yardım"] .. ":")
    for _, h in ipairs(HELP) do say("  |cffffcc33/isaret " .. h[1] .. "|r  " .. L[h[2]]) end
  end
end
