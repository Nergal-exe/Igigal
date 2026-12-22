-- İşaret ve Ping: imlecin altında açılan tekerlek.
-- Ortadaki Igigal logosu iki mod arasında geçer: işaretleme (raid / zemin işaretleri) ve ping.
--
-- Güvenlik: SetRaidTarget, PlaceRaidMarker ve C_Ping eklentilere kapalıdır. Buradaki her simge oyunun
-- güvenli butonudur; işareti / pingi oyunun kendisi, sadece SEN tıklayınca koyar. Otomatik işaret yok.
-- Savaşta tekerlek güvenli (secure) kod parçacıklarıyla açılır, kapanır ve mod değiştirir.
--
-- Tetikleme (Alt+tık), savaş içi geçici fare ataması ve "sıradaki boş simge" fikri ve kodunun bir kısmı
-- EasyMarks Forever (Configurable) eklentisinden uyarlandı; MIT lisansı: THIRD-PARTY.txt.
local ADDON = ...
local F = Igigal
local W = F.W
local L = F.L
local call = F.call
local MP = {}
F.MarkPing = MP

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
MP.MEDIA = MEDIA
MP.RADIUS = 64

MP.DEFAULTS = {
  mpEnabled = true,
  mpTrigger = "alt",     -- alt | ctrl | shift | off
  mpCombat = true,       -- savaşta da değiştirici + tık (o tuşla kamera döndürme savaşta çalışmaz)
  mpGroupOnly = false,   -- tek başınayken tıklama tetiği kapalı
  mpStart = "last",      -- last | mark | ping
  mpMode = "mark",       -- son kullanılan mod
  mpScale = 1.0,
  mpTimeout = 5,
  mpPinned = false,      -- tekerlek hep açık, sabit yerde
  mpLocked = false,      -- sabit tekerlek sürüklenemez
}
for k, v in pairs(MP.DEFAULTS) do if F.DEFAULTS[k] == nil then F.DEFAULTS[k] = v end end

MP.MARKS = { "Yıldız", "Daire", "Elmas", "Üçgen", "Ay", "Kare", "Çarpı", "Kurukafa" }
-- Zemin işaretlerinin oyundaki numarası raid simgesinin numarasından farklıdır.
local WORLD_ID = { 5, 6, 3, 2, 7, 1, 4, 8 }
MP.RAID_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"

-- "/ping 1..4": numara her oyun dilinde çalışır (Blizzard_ChatFrameBase SlashCommandsOverrides.lua)
local E = Enum and Enum.PingSubjectType or {}
MP.PINGS = {
  { n = 1, type = E.Attack or 0, kit = "Attack", name = "Saldır", color = { 1, 0.35, 0.25 }, icon = "Interface\\Icons\\INV_Sword_04" },
  { n = 2, type = E.Warning or 1, kit = "Warning", name = "Dikkat", color = { 1, 0.8, 0.2 }, icon = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" },
  { n = 3, type = E.OnMyWay or 3, kit = "OnMyWay", name = "Geliyorum", color = { 0.35, 0.75, 1 }, icon = "Interface\\Icons\\Ability_Rogue_Sprint" },
  { n = 4, type = E.Assist or 2, kit = "Assist", name = "Yardım et", color = { 0.4, 0.95, 0.5 }, icon = "Interface\\Icons\\Spell_Holy_PrayerOfHealing" },
}

local wheel, toggle, groundToggle, keyButton, mouseover, combatClick, driver, nextMark, catcher
local buttons = { markunit = {}, markground = {}, pingunit = {}, pingground = {} }
local ready, waiting, worldOK = false, false, false
local serial = 0

-- Yardımcılar -------------------------------------------------------------------------------------
-- WoW Forever'da bazı değerler gizlidir (secret): karşılaştırılamaz. F.call okunamayan değeri nil döndürür.
local function flag(fn, ...)
  local v = call(fn, ...)
  if type(v) == "boolean" then return v end
end
local function exists(unit) return type(unit) == "string" and call(UnitExists, unit) and true or false end
local function lock() return InCombatLockdown and InCombatLockdown() and true or false end

local function markOf(unit)
  local i = exists(unit) and call(GetRaidTargetIndex, unit)
  if type(i) == "number" and i >= 1 and i <= 8 then return i end
end

function MP.Order()
  local o, seen = F.db and F.db.mpOrder, {}
  if type(o) == "table" and #o == 8 then
    local ok = true
    for i = 1, 8 do
      local v = o[i]
      if type(v) ~= "number" or v < 1 or v > 8 or v % 1 ~= 0 or seen[v] then ok = false break end
      seen[v] = true
    end
    if ok then return o end
  end
  return { 1, 2, 3, 4, 5, 6, 7, 8 }
end

function MP.Swap(a, b)
  local o = {}
  for i, v in ipairs(MP.Order()) do o[i] = v == a and b or v == b and a or v end
  F.db.mpOrder = o
  F:Fire("FAL_SETTING", "mpOrder")
end

function MP.ResetOrder()
  F.db.mpOrder = nil
  F:Fire("FAL_SETTING", "mpOrder")
end

-- i. yer: saat 12'den başlayıp saat yönünde
function MP.Offset(i, count)
  local a = math.rad(90 - (i - 1) * 360 / count)
  return MP.RADIUS * math.cos(a), MP.RADIUS * math.sin(a)
end

-- Partide herkes, raid'de sadece lider ve yardımcılar işaret koyabilir.
local function noPermission()
  if flag(IsInRaid) ~= true then return false end
  if flag(UnitIsGroupLeader, "player") ~= false or flag(UnitIsGroupAssistant, "player") ~= false then return false end
  if IsEveryoneAssistant and flag(IsEveryoneAssistant) ~= false then return false end
  return true
end
MP.NoPermission = noPermission

-- Görünüm (tekerlek ve ayarlardaki önizleme aynı çizimi kullanır) ---------------------------------
function MP.PingArt(tex, ping)
  local kit = C_Ping and call(C_Ping.GetTextureKitForType, ping.type) or ping.kit
  local atlas = "Ping_Wheel_Icon_" .. tostring(kit)
  if C_Texture and C_Texture.GetAtlasInfo and call(C_Texture.GetAtlasInfo, atlas) then
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetAtlas(atlas, false)
  else
    tex:SetTexture(ping.icon)
    if ping.icon:find("Icons\\", 1, true) then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  end
end

local GOLD, BLUE = { 1, 0.82, 0.25 }, { 0.4, 0.75, 1 }

function MP.Backdrop(f)
  local a = {}
  a.disc = f:CreateTexture(nil, "BACKGROUND")
  a.disc:SetTexture(MEDIA .. "Disc")
  a.disc:SetSize(210, 210)
  a.disc:SetPoint("CENTER")
  function a:Mode(mode)
    if mode == "ping" then self.disc:SetVertexColor(0.02, 0.07, 0.13) else self.disc:SetVertexColor(0.09, 0.06, 0.02) end
  end
  return a
end

function MP.CenterArt(button)
  local t = button:CreateTexture(nil, "ARTWORK")
  t:SetPoint("CENTER")
  t:SetSize(60, 60)
  button.logo = t
  local glow = button:CreateTexture(nil, "BACKGROUND")
  glow:SetTexture(MEDIA .. "Ring")
  glow:SetPoint("CENTER")
  glow:SetSize(70, 70)
  glow:SetAlpha(0)
  button.glow = glow
  function button:Mode(mode)
    self.logo:SetTexture(MEDIA .. (mode == "ping" and "CenterPing" or "CenterMark"))
    local c = mode == "ping" and BLUE or GOLD
    self.glow:SetVertexColor(c[1], c[2], c[3])
  end
end

-- Güvenli kod parçacıkları ------------------------------------------------------------------------
local GROUPS = { "markunit", "markground", "pingunit", "pingground" }

local LAYOUT = [[
  local mode, ctx = self:GetAttribute("mode"), self:GetAttribute("ctx")
  local want = mode .. ctx
]]
for _, g in ipairs(GROUPS) do
  LAYOUT = LAYOUT .. ('if want == "%s" then self:GetFrameRef("%s"):Show() else self:GetFrameRef("%s"):Hide() end\n'):format(g, g, g)
end
LAYOUT = LAYOUT .. [[
  local clear = self:GetFrameRef("clearunit")
  if want == "markunit" then clear:Show() else clear:Hide() end
  clear = self:GetFrameRef("clearground")
  if want == "markground" then clear:Show() else clear:Hide() end
  self:CallMethod("Paint", mode, ctx)
]]

local OPEN = [[
  local ctx = ...
  -- Sabit tekerlek yerinde kalır, sadece hedef / zemin değişir.
  if self:GetAttribute("pinned") then
    self:GetFrameRef("catcher"):Hide()
    self:SetAttribute("ctx", ctx)
    self:RunAttribute("layout")
    self:Show()
    return
  end
  local start = self:GetAttribute("startmode")
  if start == "mark" or start == "ping" then self:SetAttribute("mode", start) end
  self:GetFrameRef("catcher"):Hide()
  self:SetAttribute("ctx", ctx)
  self:RunAttribute("layout")
  self:ClearAllPoints()
  self:SetPoint("CENTER", "$cursor", "BOTTOMLEFT", 0, 0)
  self:Show()
  self:RegisterAutoHide(self:GetAttribute("timeout") or 5)
]]

local CENTER_CLICK = [[
  local wheel = self:GetFrameRef("wheel")
  if button == "RightButton" then
    if not wheel:GetAttribute("pinned") then wheel:Hide() return end
    -- Sabit tekerlekte sağ tık: hedef <-> zemin
    if wheel:GetAttribute("ctx") == "unit" then
      wheel:SetAttribute("ctx", "ground")
    elseif UnitExists("target") then
      wheel:SetAttribute("ctx", "unit")
    end
    wheel:RunAttribute("layout")
    return
  end
  if wheel:GetAttribute("mode") == "ping" then
    wheel:SetAttribute("mode", "mark")
  else
    wheel:SetAttribute("mode", "ping")
  end
  wheel:RunAttribute("layout")
]]

-- Zemin pingi: türü seç, sonra zemine tıkla (zemin işaretindeki gibi). Ping imlecin olduğu yere gider,
-- bu yüzden tekerleğin simgesinden değil, asıl tıkladığın noktadan gönderilir.
local GROUND_PING = [[
  local wheel = self:GetFrameRef("wheel")
  if button == "LeftButton" then
    local catcher = self:GetFrameRef("catcher")
    catcher:SetAttribute("*macrotext1", self:GetAttribute("pingtext"))
    catcher:SetAttribute("ping", self:GetAttribute("ping"))
    catcher:Show()
  end
  if not wheel:GetAttribute("pinned") then wheel:Hide() end
]]

local HIDE_AFTER = [[ if not down and not control:GetAttribute("pinned") then control:Hide() end ]]

-- Sabit tekerlek hedefi izler: hedef varsa hedef simgeleri, yoksa zemin (savaşta da).
local FOLLOW_TARGET = [[
  if not self:GetAttribute("pinned") or (newstate ~= "unit" and newstate ~= "ground") then return end
  self:SetAttribute("ctx", newstate)
  self:RunAttribute("layout")
]]

-- Tek tuş: açıksa kapat; kapalıysa hedef varsa hedef, yoksa zemin tekerleği.
local KEY_TOGGLE = [[
  local wheel = self:GetFrameRef("wheel")
  if not wheel:GetAttribute("enabled") then return end
  if wheel:IsShown() then
    wheel:Hide()
  elseif UnitExists("target") then
    wheel:RunAttribute("open", "unit")
  else
    wheel:RunAttribute("open", "ground")
  end
]]

local UNIT_TOGGLE = [[
  local wheel = self:GetFrameRef("wheel")
  if not wheel:GetAttribute("enabled") then return end
  if wheel:IsShown() then
    wheel:Hide()
  elseif UnitExists("target") then
    wheel:RunAttribute("open", "unit")
  end
]]
local GROUND_TOGGLE = [[
  local wheel = self:GetFrameRef("wheel")
  if not wheel:GetAttribute("enabled") then return end
  if wheel:IsShown() then wheel:Hide() else wheel:RunAttribute("open", "ground") end
]]

local MOUSEOVER_PRE = [[
  if button ~= "LeftButton" or down or not control:GetAttribute("enabled") or not UnitExists("mouseover") then
    return false
  end
  return nil, true
]]
local OPEN_TARGET = [[ if UnitExists("target") then control:RunAttribute("open", "unit") end ]]

-- Savaşta Alt+tık geçici bir fare atamasıyla gelir: mob üstündeyse önce hedef alınır, zemindeyse zemin tekerleği.
local COMBAT_PRE = [[
  if button ~= "LeftButton" or down or not control:GetAttribute("enabled")
    or (control:GetAttribute("grouponly") and SecureCmdOptionParse("[group] yes; no") == "no") then
    return false
  end
  if not UnitExists("mouseover") then
    control:RunAttribute("open", "ground")
    return false
  end
  return nil, true
]]

-- Zemin işareti seçilince yerleştirme halkası çıkar; Alt hâlâ basılıyken yapılan tık halkaya gitsin diye
-- geçici atama, tuş bırakılana kadar kaldırılır.
local PLACE_PAUSE = [[
  if button == "LeftButton" and not down then control:ClearBindings() end
]]

local DRIVER_STATE = [[
  self:ClearBindings()
  local key = self:GetAttribute("bindkey")
  -- Durum sürücüsü "0"ı sayı olarak gönderir; ikisi de "kapalı" demektir.
  if newstate and newstate ~= "0" and newstate ~= 0 and key then
    self:SetBindingClick(true, key, "IgigalMarkCombatClick", "LeftButton")
  end
]]

local NEXT_PRE = [[
  if button ~= "LeftButton" or down or not UnitExists("target") then return end
  return nil, true
]]
local NEXT_POST = [[
  local queue = strsub(self:GetAttribute("queue") or "", 2)
  local marker = tonumber(strsub(queue, 1, 1))
  self:SetAttribute("queue", queue)
  self:SetAttribute("marker", marker)
  if not marker then self:SetAttribute("*type1", nil) end
]]

-- Tekerleğin parçaları ----------------------------------------------------------------------------
local function tipText(text)
  if wheel then wheel.hint:SetText(text or wheel.baseHint or "") end
end

local function hover(b, art, size, text)
  b.art, b.size = art, size
  b:SetScript("OnEnter", function(self)
    self.art:SetSize(size * 1.35, size * 1.35)
    if self.ring then self.ring:SetSize(size * 1.35 * 1.35, size * 1.35 * 1.35) end
    tipText(type(text) == "function" and text() or text)
  end)
  b:SetScript("OnLeave", function(self)
    self.art:SetSize(size, size)
    if self.ring then self.ring:SetSize(size * 1.35, size * 1.35) end
    tipText()
  end)
end

local function secureButton(name, parent, template, size)
  local b = CreateFrame("Button", name, parent, template)
  b:SetSize(size, size)
  b:RegisterForClicks("AnyUp")
  b:SetAttribute("useOnKeyDown", false)
  b:SetAttribute("checkselfcast", false)
  b:SetAttribute("checkfocuscast", false)
  return b
end

local function markButton(group, parent, i)
  local ground = group == "markground"
  local b = secureButton("IgigalMark" .. (ground and "Ground" or "Unit") .. i, parent, "SecureActionButtonTemplate", 34)
  b.mark = i
  -- Alt basılıyken de aynı iş: "*" ile başlayan özellik her değiştiricide geçerlidir.
  b:SetAttribute("*type1", ground and "worldmarker" or "raidtarget")
  b:SetAttribute("marker", ground and WORLD_ID[i] or i)
  if ground then
    b:SetAttribute("*action1", "set")
    b:SetAttribute("*type2", "worldmarker")   -- sağ tık: sadece o zemin işaretini kaldır
    b:SetAttribute("*action2", "clear")
  else
    b:SetAttribute("action", "toggle")        -- hedefte zaten varsa kaldırır
    b:SetAttribute("unit", "target")
  end
  local t = b:CreateTexture(nil, "ARTWORK")
  t:SetPoint("CENTER")
  t:SetSize(28, 28)
  t:SetTexture(MP.RAID_ICON .. i)
  local ring = b:CreateTexture(nil, "BACKGROUND")
  ring:SetTexture(MEDIA .. "Ring")
  ring:SetVertexColor(1, 0.82, 0.2)
  ring:SetPoint("CENTER")
  ring:SetSize(28 * 1.35, 28 * 1.35)
  ring:Hide()
  b.ring = ring
  hover(b, t, 28, function()
    local name = L[MP.MARKS[i]]
    if ground then return name .. "  |cff999999" .. L["sağ tık: kaldır"] .. "|r" end
    return markOf("target") == i and (name .. "  |cff999999" .. L["tıkla: kaldır"] .. "|r") or name
  end)
  wheel:WrapScript(b, "OnClick", "return nil, true", HIDE_AFTER)
  if ground then driver:WrapScript(b, "OnClick", PLACE_PAUSE) end
  buttons[group][i] = b
end

local function pingButton(group, parent, i)
  local ping, ground = MP.PINGS[i], group == "pingground"
  local b = secureButton("IgigalPing" .. (ground and "Ground" or "Unit") .. i, parent,
    ground and "SecureHandlerClickTemplate" or "SecureActionButtonTemplate", 46)
  local slash = (type(SLASH_PING1) == "string" and SLASH_PING1) or "/ping"
  if ground then
    b:SetFrameRef("wheel", wheel)
    b:SetFrameRef("catcher", catcher)
    b:SetAttribute("pingtext", slash .. " [@cursor] " .. ping.n)
    b:SetAttribute("ping", i)
    b:SetAttribute("_onclick", GROUND_PING)
  else
    b:SetAttribute("*type1", "macro")
    b:SetAttribute("*macrotext1", slash .. " [@target,exists] " .. ping.n)
    wheel:WrapScript(b, "OnClick", "return nil, true", HIDE_AFTER)
  end
  local t = b:CreateTexture(nil, "ARTWORK")
  t:SetPoint("CENTER")
  t:SetSize(38, 38)
  MP.PingArt(t, ping)
  hover(b, t, 38, function() return L[ping.name] end)
  local x, y = MP.Offset(i, #MP.PINGS)
  b:SetPoint("CENTER", wheel, "CENTER", x, y)
  buttons[group][i] = b
end

local function clearButton(ground)
  local b = secureButton(ground and "IgigalMarkClearGround" or "IgigalMarkClearUnit", wheel, "SecureActionButtonTemplate", 22)
  b:SetPoint("CENTER", wheel, "CENTER", 0, -MP.RADIUS - 34)
  b:SetAttribute("*type1", ground and "worldmarker" or "raidtarget")
  b:SetAttribute("action", "clear")           -- zeminde numara verilmezse hepsini kaldırır
  if not ground then b:SetAttribute("unit", "target") end
  local t = b:CreateTexture(nil, "ARTWORK")
  t:SetPoint("CENTER")
  t:SetSize(18, 18)
  t:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
  hover(b, t, 18, function() return ground and L["Bütün zemin işaretlerini kaldır"] or L["Hedefin işaretini kaldır"] end)
  wheel:WrapScript(b, "OnClick", "return nil, true", HIDE_AFTER)
  return b
end

-- Zemin pingi bekleyen tam ekran buton: sol tık pingi atar, sağ tık vazgeçer.
local function makeCatcher()
  catcher = CreateFrame("Button", "IgigalPingCatcher", UIParent, "SecureActionButtonTemplate")
  catcher:Hide()
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("FULLSCREEN_DIALOG")
  catcher:RegisterForClicks("AnyUp")
  catcher:SetAttribute("useOnKeyDown", false)
  catcher:SetAttribute("*type1", "macro")
  local art = CreateFrame("Frame", nil, UIParent)
  art:SetFrameStrata("TOOLTIP")
  art:SetSize(36, 36)
  art:EnableMouse(false)
  art:Hide()
  art.icon = art:CreateTexture(nil, "ARTWORK")
  art.icon:SetAllPoints()
  art.text = W.Text(art, "", 12, F.W.C.text, "CENTER")
  art.text:SetPoint("TOP", art, "BOTTOM", 0, -2)
  local function follow()
    local x, y = GetCursorPosition()
    local s = art:GetEffectiveScale()
    art:ClearAllPoints()
    art:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x / s, y / s + 14)
    if art.started and GetTime() - art.started > 8 and not lock() then catcher:Hide() end
  end
  art:SetScript("OnUpdate", follow)
  catcher:HookScript("OnShow", function()
    local p = MP.PINGS[tonumber(catcher:GetAttribute("ping")) or 1] or MP.PINGS[1]
    MP.PingArt(art.icon, p)
    art.text:SetText(L[p.name] .. "  |cff999999" .. L["zemine tıkla, sağ tık: vazgeç"] .. "|r")
    art.started = GetTime()
    follow()
    art:Show()
  end)
  catcher:HookScript("OnHide", function() art:Hide() end)
end

-- Tekerlek açılınca / mod değişince (savaşta da): sadece görüntü değişir.
local function paint(self, mode, ctx)
  mode, ctx = mode or "mark", ctx or "unit"
  if F.db then F.db.mpMode = mode end
  self.back:Mode(mode)
  self.center:Mode(mode)
  local col = mode == "ping" and BLUE or GOLD
  self.title:SetTextColor(col[1], col[2], col[3])
  self.title:SetText(mode == "ping" and L["Ping"] or L["İşaret"])
  if ctx == "ground" then
    self.name:SetText(L["Zemin"])
  else
    -- İsim gizli değer olabilir: karşılaştırmadan doğrudan yazdırılır.
    self.name:SetText("")
    pcall(function() self.name:SetText(UnitName("target")) end)
  end
  self.baseHint = L["ortaya tıkla:"] .. " " .. (mode == "ping" and L["İşaret"] or L["Ping"])
  if F.Get("mpPinned") then self.baseHint = self.baseHint .. "  |cff999999" .. L["sağ tık: hedef / zemin"] .. "|r" end
  self.hint:SetText(self.baseHint)
  MP.RefreshMarks()
end

function MP.RefreshMarks()
  if not wheel then return end
  local locked = noPermission()
  local current = markOf("target")
  for i = 1, 8 do
    local u, g = buttons.markunit[i], buttons.markground[i]
    u.art:SetDesaturated(locked)
    u.art:SetAlpha(locked and 0.45 or 1)
    u.ring:SetShown(current == i)
    local placed = IsRaidMarkerActive and flag(IsRaidMarkerActive, WORLD_ID[i]) == true
    local off = locked or not worldOK
    g.art:SetDesaturated(off)
    g.art:SetAlpha((off or placed) and 0.45 or 1)
    g.ring:SetShown(placed)
  end
  local mode, ctx = wheel:GetAttribute("mode"), wheel:GetAttribute("ctx")
  local warn = ""
  if mode == "mark" then
    if locked then warn = L["Raid'de işaret için lider veya yardımcı olmalısın"]
    elseif ctx == "ground" and not worldOK then warn = L["Zemin işaretleri bu oyunda kapalı"]
    elseif ctx == "ground" and flag(IsInGroup) == false then warn = L["Zemin işareti için grupta olmalısın"] end
  end
  wheel.warn:SetText(warn)
end

local function makeWheel()
  wheel = CreateFrame("Frame", "IgigalMarkPingWheel", UIParent, "SecureHandlerStateTemplate")
  wheel:Hide()
  wheel:SetSize(200, 230)
  wheel:SetPoint("CENTER")
  wheel:SetFrameStrata("DIALOG")
  wheel:SetClampedToScreen(true)
  wheel:EnableMouse(true)
  wheel.Paint = paint
  wheel.back = MP.Backdrop(wheel)

  driver = CreateFrame("Frame", "IgigalMarkPingDriver", UIParent, "SecureHandlerStateTemplate")
  makeCatcher()
  -- Tıklayınca (zemine ping) veya sağ tıkla kapanır.
  wheel:WrapScript(catcher, "OnClick", "return nil, true", [[ if not down then self:Hide() end ]])

  -- Boş yere sağ tık: kapat (simgelerin altında durur)
  local close = CreateFrame("Button", nil, wheel, "SecureHandlerClickTemplate")
  close:SetAllPoints(wheel)
  close:RegisterForClicks("RightButtonUp")
  wheel.close = close
  close:SetFrameRef("wheel", wheel)
  close:SetAttribute("_onclick", [[ self:GetFrameRef("wheel"):Hide() ]])

  local level = wheel:GetFrameLevel()
  for _, g in ipairs(GROUPS) do
    local box = CreateFrame("Frame", nil, wheel, "SecureHandlerBaseTemplate")
    box:SetAllPoints(wheel)
    box:SetFrameLevel(level + 3)
    box:EnableMouse(false)
    box:Hide()
    wheel:SetFrameRef(g, box)
    wheel[g] = box
  end
  for i = 1, 8 do
    markButton("markunit", wheel.markunit, i)
    markButton("markground", wheel.markground, i)
  end
  for i = 1, #MP.PINGS do
    pingButton("pingunit", wheel.pingunit, i)
    pingButton("pingground", wheel.pingground, i)
  end
  local cu, cg = clearButton(false), clearButton(true)
  cu:SetFrameLevel(level + 4)
  cg:SetFrameLevel(level + 4)
  wheel:SetFrameRef("clearunit", cu)
  wheel:SetFrameRef("clearground", cg)
  wheel:SetFrameRef("catcher", catcher)

  -- Orta: Igigal logosu, mod değiştirir
  local center = secureButton("IgigalMarkPingCenter", wheel, "SecureHandlerClickTemplate", 60)
  center:SetPoint("CENTER")
  center:SetFrameLevel(level + 5)
  center:SetFrameRef("wheel", wheel)
  center:SetAttribute("_onclick", CENTER_CLICK)
  MP.CenterArt(center)
  center:SetScript("OnEnter", function(self) self.glow:SetAlpha(1) self.logo:SetSize(64, 64) end)
  center:SetScript("OnLeave", function(self) self.glow:SetAlpha(0) self.logo:SetSize(60, 60) end)
  wheel.center = center
  -- Sabit tekerlek ortadaki logodan sürüklenir (savaş dışında; oyun savaşta taşımaya izin vermez).
  wheel:SetMovable(true)
  center:RegisterForDrag("LeftButton")
  center:SetScript("OnDragStart", function()
    if lock() or not F.Get("mpPinned") or F.Get("mpLocked") then return end
    wheel.moving = true
    wheel:StartMoving()
  end)
  center:SetScript("OnDragStop", function() MP.StopMoving() end)

  local C = W.C
  wheel.title = W.Text(wheel, "", 14, C.gold, "CENTER")
  wheel.title:SetPoint("BOTTOM", wheel, "CENTER", 0, MP.RADIUS + 38)
  wheel.name = W.Text(wheel, "", 12, C.text, "CENTER")
  wheel.name:SetPoint("BOTTOM", wheel.title, "TOP", 0, 1)
  wheel.hint = W.Text(wheel, "", 12, C.text, "CENTER")
  wheel.hint:SetPoint("TOP", wheel, "CENTER", 0, -MP.RADIUS - 48)
  wheel.warn = W.Text(wheel, "", 11, C.red, "CENTER")
  wheel.warn:SetPoint("TOP", wheel.hint, "BOTTOM", 0, -2)

  wheel:SetAttribute("mode", F.Get("mpMode") == "ping" and "ping" or "mark")
  wheel:SetAttribute("ctx", "unit")
  wheel:SetAttribute("layout", LAYOUT)
  wheel:SetAttribute("open", OPEN)
  wheel:SetAttribute("_onstate-follow", FOLLOW_TARGET)
  -- Zemin işaretlerinin olayı yok: açıkken yarım saniyede bir bakılır.
  local acc = 0
  wheel:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc > 0.5 then acc = 0 MP.RefreshMarks() end
    -- Sabit tekerlekte ipucu ve uyarı sadece fare üstündeyken görünür.
    local a = (not F.Get("mpPinned") or wheel:IsMouseOver()) and 1 or 0
    if a ~= wheel.hintAlpha then
      wheel.hintAlpha = a
      wheel.hint:SetAlpha(a)
      wheel.warn:SetAlpha(a)
    end
  end)
end

local function hiddenButton(name, template)
  local b = secureButton(name, UIParent, template, 1)
  b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
  b:EnableMouse(false)
  return b
end

local function makeOpeners()
  toggle = hiddenButton("IgigalMarkToggle", "SecureHandlerClickTemplate")
  toggle:SetFrameRef("wheel", wheel)
  toggle:SetAttribute("_onclick", UNIT_TOGGLE)
  keyButton = hiddenButton("IgigalMarkKey", "SecureHandlerClickTemplate")
  keyButton:SetFrameRef("wheel", wheel)
  keyButton:SetAttribute("_onclick", KEY_TOGGLE)
  groundToggle = hiddenButton("IgigalMarkGroundToggle", "SecureHandlerClickTemplate")
  groundToggle:SetFrameRef("wheel", wheel)
  groundToggle:SetAttribute("_onclick", GROUND_TOGGLE)

  local function targeter(name, pre)
    local b = hiddenButton(name, "SecureActionButtonTemplate")
    b:SetAttribute("*type1", "target")
    b:SetAttribute("unit", "mouseover")
    wheel:WrapScript(b, "OnClick", pre, OPEN_TARGET)
    return b
  end
  mouseover = targeter("IgigalMarkMouseover", MOUSEOVER_PRE)
  combatClick = targeter("IgigalMarkCombatClick", COMBAT_PRE)
  driver:SetAttribute("_onstate-combat", DRIVER_STATE)

  nextMark = hiddenButton("IgigalMarkNext", "SecureActionButtonTemplate")
  nextMark:SetAttribute("unit", "target")
  nextMark:SetAttribute("action", "set")
  wheel:WrapScript(nextMark, "OnClick", NEXT_PRE, NEXT_POST)
end

-- "Sıradaki boş simge" tuşu: sıra savaş dışında hazırlanır, savaşta her basış bir sonrakine geçer.
local function updateNext()
  if not nextMark or lock() then return end
  local first = call(GetNextAvailableRaidTargetMarkerIndex)
  local used, queue = {}, ""
  local function see(unit) local i = markOf(unit) if i then used[i] = true end end
  for _, u in ipairs({ "target", "focus", "mouseover", "player", "pet" }) do see(u) end
  for i = 1, 4 do see("party" .. i) end
  for i = 1, 40 do see("raid" .. i) see("nameplate" .. i) end
  if type(first) == "number" and first >= 1 and first <= 8 then queue = tostring(first) used[first] = true end
  for i = 8, 1, -1 do if not used[i] then queue = queue .. i end end
  local marker = tonumber(queue:sub(1, 1))
  nextMark:SetAttribute("queue", queue)
  nextMark:SetAttribute("marker", marker)
  nextMark:SetAttribute("*type1", F.Get("mpEnabled") and marker and "raidtarget" or nil)
end

-- Ayarlar -----------------------------------------------------------------------------------------
local KEYS = { alt = "ALT-BUTTON1", ctrl = "CTRL-BUTTON1", shift = "SHIFT-BUTTON1" }

-- Sabit tekerlek ------------------------------------------------------------------------------------
-- Yer, ekran ortasına göre ve ölçekten bağımsız saklanır: boyut değişince tekerlek kaymaz.
local function placePinned()
  local p = F.db.mpPos
  local x, y = 0, -160
  if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then x, y = p.x, p.y end
  local s = wheel:GetScale()
  wheel:ClearAllPoints()
  wheel:SetPoint("CENTER", UIParent, "CENTER", x / s, y / s)
end

function MP.StopMoving()
  if not wheel or not wheel.moving then return end
  wheel.moving = nil
  wheel:StopMovingOrSizing()
  wheel:SetUserPlaced(false)
  local x, y = wheel:GetCenter()
  local ux, uy = UIParent:GetCenter()
  if not (x and ux) then return end
  local s = wheel:GetScale()
  F.db.mpPos = { x = x * s - ux, y = y * s - uy }
  placePinned()
end

function MP.ResetPosition()
  if not ready or lock() then return false end
  F.db.mpPos = nil
  if F.Get("mpPinned") then placePinned() end
  return true
end

local isPinned = false
local function applyPinned(on)
  local pin = on and F.Get("mpPinned") and true or false
  wheel:SetAttribute("pinned", pin)
  if pin then
    wheel:SetFrameStrata("MEDIUM")
    -- Simgelerin arasından tıklama oyuna geçer: hep açık tekerlek ekranı kapatmasın.
    wheel:EnableMouse(false)
    wheel.close:Hide()
    if not wheel.moving then placePinned() end
    if not isPinned then
      isPinned = true
      SecureHandlerExecute(wheel, [[ self:UnregisterAutoHide() ]])
      RegisterStateDriver(wheel, "follow", "[@target,exists] unit; ground")
      MP.Open(exists("target") and "unit" or "ground")
    end
  elseif isPinned then
    isPinned = false
    MP.StopMoving()
    UnregisterStateDriver(wheel, "follow")
    wheel:Hide()
    wheel:SetFrameStrata("DIALOG")
    wheel:EnableMouse(true)
    wheel.close:Show()
  end
end

-- Tuş ataması --------------------------------------------------------------------------------------
-- Oyunun kendi tuş ayarına yazılır: Tuş Atamaları menüsünde ve KeySpell'de de görünür.
MP.KEY_ACTION = "CLICK IgigalMarkKey:LeftButton"

function MP.GetKey()
  local key = call(GetBindingKey, MP.KEY_ACTION)
  return type(key) == "string" and key ~= "" and key or nil
end

-- Tuş başka bir işe bağlıysa o işin adı
function MP.KeyUser(key)
  local a = call(GetBindingAction, key)
  if type(a) ~= "string" or a == "" or a == MP.KEY_ACTION then return nil end
  return F.readable(_G["BINDING_NAME_" .. a]) or a
end

-- key nil: atamayı kaldır
function MP.SetKey(key)
  if lock() then return false end
  if key and not call(SetBinding, key, MP.KEY_ACTION) then return false end
  for _, old in ipairs({ call(GetBindingKey, MP.KEY_ACTION) }) do
    if old ~= key then call(SetBinding, old) end
  end
  local set = call(GetCurrentBindingSet)
  if type(set) == "number" then call(SaveBindings, set) end
  return true
end

function MP.Apply()
  if not ready then return end
  if lock() then waiting = true return end
  waiting = false
  local on = F.Get("mpEnabled") and true or false
  local trig = KEYS[F.Get("mpTrigger")] and F.Get("mpTrigger") or nil
  wheel:SetScale(tonumber(F.Get("mpScale")) or 1)
  wheel:SetAttribute("enabled", on)
  wheel:SetAttribute("grouponly", F.Get("mpGroupOnly") and true or false)
  wheel:SetAttribute("startmode", F.Get("mpStart"))
  wheel:SetAttribute("timeout", tonumber(F.Get("mpTimeout")) or 5)
  for pos, mark in ipairs(MP.Order()) do
    local x, y = MP.Offset(pos, 8)
    for _, g in ipairs({ "markunit", "markground" }) do
      local b = buttons[g][mark]
      b:ClearAllPoints()
      b:SetPoint("CENTER", wheel, "CENTER", x, y)
    end
  end
  driver:SetAttribute("bindkey", on and trig and F.Get("mpCombat") and KEYS[trig] or nil)
  UnregisterStateDriver(driver, "combat")
  local cond = F.Get("mpGroupOnly") and "combat,group" or "combat"
  RegisterStateDriver(driver, "combat", trig and ("[%s,mod:%s] 2; [%s] 1; 0"):format(cond, trig, cond) or "0")
  if not on then wheel:Hide() catcher:Hide() end
  applyPinned(on)
  updateNext()
end

-- Açma --------------------------------------------------------------------------------------------
-- Başka yere tıklamak sabit tekerleği kapatmaz; force: kullanıcı kapatmak istedi.
function MP.Close(force)
  if ready and not lock() and (force or not F.Get("mpPinned")) then wheel:Hide() end
end

function MP.Open(ctx)
  if not ready or lock() then return false end
  if ctx == "unit" and not exists("target") then return false end
  SecureHandlerExecute(wheel, ([[ self:RunAttribute("open", "%s") ]]):format(ctx == "ground" and "ground" or "unit"))
  return true
end

function MP.IsShown() return wheel and wheel:IsShown() end

-- İmlecin altında ne var: "world", bir birim veya nil (başka bir pencere) -------------------------
local function safeFrame(f)
  if f == nil or (issecretvalue and issecretvalue(f)) then return false end
  local ok, forbidden = pcall(function() return f.IsForbidden and f:IsForbidden() end)
  return ok and not forbidden
end

local function frameUnit(f)
  for _, field in ipairs({ "namePlateUnitToken", "unit", "displayedUnit" }) do
    local ok, u = pcall(function() return f[field] end)
    if ok and F.readable(u) and exists(u) then return u end
  end
  local ok, u = pcall(function() return f:GetAttribute("unit") end)
  if ok and F.readable(u) and exists(u) then return u end
end

local function under()
  local foci
  if GetMouseFoci then
    local ok, t = pcall(GetMouseFoci)
    foci = ok and type(t) == "table" and t or nil
  elseif GetMouseFocus then
    local ok, f = pcall(GetMouseFocus)
    foci = ok and { f } or nil
  end
  if not foci then return nil end
  local f = foci[1]
  if f == nil or f == WorldFrame then
    if exists("mouseover") then return "mouseover" end
    return "world"
  end
  for _ = 1, 20 do
    if not safeFrame(f) then return nil end
    if f == wheel or f == catcher then return "own" end
    if f == WorldFrame then return exists("mouseover") and "mouseover" or "world" end
    local u = frameUnit(f)
    if u then return u end
    local ok, p = pcall(f.GetParent, f)
    if not ok or p == nil then return nil end
    f = p
  end
end
MP.Under = under

local MODS = { alt = "IsAltKeyDown", ctrl = "IsControlKeyDown", shift = "IsShiftKeyDown" }
local function onlyModifier(which)
  if not MODS[which] then return false end
  for k, fn in pairs(MODS) do
    if (flag(_G[fn]) == true) ~= (k == which) then return false end
  end
  return true
end

-- Basış anı: tekerleğin / yerleştirme halkasının üstünde başlayan veya uzun süren (kamera döndürme)
-- basışlar tetik sayılmaz.
local press = {}
local function mouseDown()
  press.at = GetTime()
  press.skip = false
  if not ready or lock() then return end
  press.skip = catcher:IsShown() or (wheel:IsShown() and under() == "own")
    or (SpellIsTargeting ~= nil and flag(SpellIsTargeting) == true)
end

local function mouseUp(button)
  serial = serial + 1
  if press.skip then press.skip = false return end
  if not ready or lock() or not F.Get("mpEnabled") or catcher:IsShown() then return end
  local where = under()
  if where == "own" then return end
  if button ~= "LeftButton" or not onlyModifier(F.Get("mpTrigger")) then MP.Close() return end
  if press.at and GetTime() - press.at > 0.35 then return end
  if F.Get("mpGroupOnly") and flag(IsInGroup) == false then return end
  if SpellIsTargeting and flag(SpellIsTargeting) ~= false then return end
  if where == nil then MP.Close() return end
  if where == "world" then MP.Open("ground") return end
  -- Aynı sol tık mobu zaten hedef alır; yeni hedef okunabilsin diye kısa bir bekleme.
  local mine, unit = serial, where
  F.After(0.1, function()
    if mine ~= serial or lock() then return end
    -- İmlecin altındakinin hedef OLMADIĞI kesinse eski hedefi yanlışlıkla işaretleme.
    if not exists("target") or (exists(unit) and flag(UnitIsUnit, unit, "target") == false) then
      F.Print(L["Önce o birimi hedef al, sonra tekrar dene."])
      return
    end
    MP.Open("unit")
  end)
end

-- Tanı --------------------------------------------------------------------------------------------
function MP.Diagnose()
  local out = {}
  local function add(k, v) out[#out + 1] = k .. ": " .. tostring(v) end
  add("ready", ready)
  add("enabled / trigger / combat", tostring(F.Get("mpEnabled")) .. " / " .. tostring(F.Get("mpTrigger")) .. " / " .. tostring(F.Get("mpCombat")))
  add("pinned / locked / key", tostring(F.Get("mpPinned")) .. " / " .. tostring(F.Get("mpLocked")) .. " / " .. tostring(MP.GetKey() or "-"))
  add("mode", wheel and wheel:GetAttribute("mode"))
  add("target", exists("target"))
  add("target mark", markOf("target") or "-")
  add("ground markers", worldOK)
  add("group / raid", tostring(flag(IsInGroup)) .. " / " .. tostring(flag(IsInRaid)))
  add("no mark permission", noPermission())
  add("ping system", C_Ping and flag(C_Ping.IsPingSystemEnabled))
  add("ping command", type(SLASH_PING1) == "string" and SLASH_PING1 or "/ping (default)")
  add("next free marks", nextMark and nextMark:GetAttribute("queue"))
  add("last setup error", MP.error or "-")
  return out
end

-- Kurulum -----------------------------------------------------------------------------------------
local function start()
  if ready or MP.error then return end
  if lock() then waiting = true return end
  worldOK = type(PlaceRaidMarker) == "function" and type(ClearRaidMarker) == "function"
  if IsRaidMarkerSystemEnabled and flag(IsRaidMarkerSystemEnabled) == false then worldOK = false end
  local ok, err = pcall(function() makeWheel() makeOpeners() end)
  if not ok then
    MP.error = err
    if wheel then wheel:Hide() end
    F.LogError("MarkPing", err)
    return
  end
  ready = true
  MP.Apply()
end

F:OnReady(function()
  _G["BINDING_NAME_CLICK IgigalMarkKey:LeftButton"] = L["İşaret / Ping: tekerleği aç / kapat"]
  _G["BINDING_NAME_CLICK IgigalMarkToggle:LeftButton"] = L["İşaret / Ping: hedef için tekerlek"]
  _G["BINDING_NAME_CLICK IgigalMarkMouseover:LeftButton"] = L["İşaret / Ping: imlecin altındakini hedef al ve aç"]
  _G["BINDING_NAME_CLICK IgigalMarkGroundToggle:LeftButton"] = L["İşaret / Ping: zemin tekerleği"]
  _G["BINDING_NAME_CLICK IgigalMarkNext:LeftButton"] = L["Hedefe sıradaki boş işareti koy"]
end)

F:On("PLAYER_LOGIN", start)
F:On("PLAYER_REGEN_ENABLED", function()
  if not ready then start() elseif waiting then MP.Apply() else updateNext() end
end)
-- Savaş başlarken sürükleme sürüyorsa bırak: kilitten sonra taşınamaz.
F:On("PLAYER_REGEN_DISABLED", function() MP.StopMoving() end)
F:On("GLOBAL_MOUSE_DOWN", mouseDown)
F:On("GLOBAL_MOUSE_UP", mouseUp)
F:On("FAL_SETTING", function(key)
  if type(key) == "string" and key:match("^mp") then MP.Apply() end
end)
local function marksChanged()
  if not ready then return end
  updateNext()
  if wheel:IsShown() then MP.RefreshMarks() end
end
F:On("RAID_TARGET_UPDATE", marksChanged)
F:On("GROUP_ROSTER_UPDATE", marksChanged)
F:On("PLAYER_TARGET_CHANGED", function()
  marksChanged()
  if ready and wheel:IsShown() then paint(wheel, wheel:GetAttribute("mode"), wheel:GetAttribute("ctx")) end
end)
