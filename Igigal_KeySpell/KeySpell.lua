-- KeySpell: ekranda gerçek klavyene benzeyen bir klavye; her tuşta o tuşa atanmış büyünün,
-- makronun, eşyanın ikonu ve adı. Sürükle-bırakla atama, taşıma, yer değiştirme, sağ tıkla
-- kaldırma; Shift / Ctrl / Alt katmanları; numpad; klavye düzenleri ve kalibrasyon.
--
-- Oyunun kendi tuş atama fonksiyonlarını kullanır (SetBinding, SetBindingSpell, SetBindingItem,
-- SetBindingMacro) ve oyunun tuş ayarına kaydeder (SaveBindings): oyunun Tuş Atamaları
-- penceresinde elle yapılanla aynıdır. Savaşta oyun tuş değiştirmeye izin vermez; o sırada
-- pencere kararır ve hiçbir şey değiştirilmez.
local F = Igigal
local K = {}
F.KeySpell = K
local call, readable = F.call, F.readable
local L = F.L

-- Ayarlar (hesap geneli): düzen, kalibrasyonlar, numpad, atanmamış paneli
function K.DB()
  F.db.keyspell = F.db.keyspell or {}
  local d = F.db.keyspell
  d.calib = d.calib or {}
  if d.numpad == nil then d.numpad = true end
  if d.mouse == nil then d.mouse = 5 end           -- fare tuşu sayısı (3..12)
  if d.confirm == nil then d.confirm = true end    -- dolu tuşu değiştirmeden önce sor
  d.theme = d.theme or "gold"
  d.scale = d.scale or 1
  if not d.layout then
    local loc = readable(call(GetLocale)) or "enUS"
    d.layout = ({ deDE = "de", frFR = "fr", esES = "es", esMX = "es", itIT = "it", ptBR = "pt", enUS = "us", enGB = "uk" })[loc] or "trq"
  end
  return d
end

function K.Locked()
  return F.InCombat()
end

-- Katman: Ctrl, Alt, Shift. Tuş adı oyunun sırasıyla: ALT-CTRL-SHIFT-X
function K.Prefix(m)
  return (m.alt and "ALT-" or "") .. (m.ctrl and "CTRL-" or "") .. (m.shift and "SHIFT-" or "")
end
function K.Short(m)
  return (m.ctrl and "C" or "") .. (m.alt and "A" or "") .. (m.shift and "S" or "")
end
function K.LayerName(m)
  local parts = {}
  if m.ctrl then parts[#parts + 1] = "Ctrl" end
  if m.alt then parts[#parts + 1] = "Alt" end
  if m.shift then parts[#parts + 1] = "Shift" end
  if #parts == 0 then return L["Temel katman"] end
  return L["%s katmanı"]:format(table.concat(parts, "+"))
end

-- Bir tuşa ne atanmış (oyunun yazısıyla), türü ve geri kalanı.
function K.Action(key)
  local action = readable(call(GetBindingAction, key))
  if type(action) ~= "string" or action == "" then return nil end
  local kind, rest = action:match("^(%u+) (.+)$")
  if kind == "SPELL" or kind == "ITEM" or kind == "MACRO" or kind == "CLICK" then return action, kind, rest end
  return action, "COMMAND", action
end

local function spellName(id)
  if type(C_Spell) == "table" and type(C_Spell.GetSpellName) == "function" then
    local n = readable(call(C_Spell.GetSpellName, id))
    if n then return n end
  end
  if type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function" then
    local info = call(C_Spell.GetSpellInfo, id)
    if type(info) == "table" and readable(info.name) then return readable(info.name) end
  end
  return readable((call(GetSpellInfo, id)))
end
K.SpellName = spellName

local function spellIcon(nameOrID)
  if type(C_Spell) == "table" and type(C_Spell.GetSpellTexture) == "function" then
    local t = readable(call(C_Spell.GetSpellTexture, nameOrID))
    if t then return t end
  end
  if type(GetSpellTexture) == "function" then return readable(call(GetSpellTexture, nameOrID)) end
end

-- Karakter bu büyüyü biliyor mu (ada göre)? Bilmiyorsa oyun bilgisini vermez.
local function knowsSpell(name)
  if type(C_Spell) == "table" and type(C_Spell.GetSpellInfo) == "function" then
    return type(call(C_Spell.GetSpellInfo, name)) == "table"
  end
  return call(GetSpellInfo, name) ~= nil
end

-- Eylem çubuğu yuvası (ACTIONBUTTON1 -> 1, MULTIACTIONBAR1BUTTON3 -> 63 ...).
local BAR_BASE = { MULTIACTIONBAR1 = 60, MULTIACTIONBAR2 = 48, MULTIACTIONBAR3 = 24, MULTIACTIONBAR4 = 36,
  MULTIACTIONBAR5 = 144, MULTIACTIONBAR6 = 156, MULTIACTIONBAR7 = 168 }
local function actionSlot(action)
  local n = action:match("^ACTIONBUTTON(%d+)$")
  if n then return tonumber(n) end
  local bar, b = action:match("^(MULTIACTIONBAR%d)BUTTON(%d+)$")
  if bar and BAR_BASE[bar] then return BAR_BASE[bar] + tonumber(b) end
end

-- Bartender4, ElvUI ve LibActionButton düğmeleri: "CLICK BT4Button1:LeftButton"
local function clickSlot(frameName)
  local f = _G[frameName]
  if type(f) ~= "table" then return nil end
  local slot = readable(f._state_action) or readable(f.action)
  if not slot and f.GetAttribute then
    local ok, a = pcall(f.GetAttribute, f, "action")
    slot = ok and readable(a) or nil
  end
  return tonumber(slot)
end

local function slotContent(slot)
  local icon = readable(call(GetActionTexture, slot))
  if not icon then return nil end
  local kind, id = call(GetActionInfo, slot)
  kind, id = readable(kind), readable(id)
  local name
  if kind == "spell" then name = spellName(id)
  elseif kind == "macro" then name = readable((call(GetMacroInfo, id)))
  elseif kind == "item" then name = readable((call(C_Item and C_Item.GetItemNameByID or GetItemInfo, id)))
  end
  return icon, name
end

local GREEN, YELLOW, GREY, ORANGE = { 0.45, 1, 0.45 }, { 1, 0.82, 0.1 }, { 0.55, 0.55, 0.6 }, { 1, 0.6, 0.3 }
K.COLORS = { GREEN = GREEN, YELLOW = YELLOW, GREY = GREY, ORANGE = ORANGE }

-- Tuşun durumu: { state, icon, name, color, action }
--   state: "empty", "bound" (büyü/makro/eşya/dolu yuva), "command" (oyun komutu),
--          "emptyslot" (boş eylem yuvası), "unknown" (karakterin bilmediği büyü)
function K.Describe(key)
  local action, kind, rest = K.Action(key)
  if not action then return { state = "empty" } end
  if kind == "SPELL" then
    if not knowsSpell(rest) then
      return { state = "unknown", icon = "Interface\\Icons\\INV_Misc_QuestionMark", name = rest, color = ORANGE, action = action }
    end
    return { state = "bound", icon = spellIcon(rest), name = rest, color = GREEN, action = action }
  elseif kind == "ITEM" then
    local icon
    if type(C_Item) == "table" and type(C_Item.GetItemIconByID) == "function" then icon = readable(call(C_Item.GetItemIconByID, rest)) end
    if not icon and type(GetItemInfoInstant) == "function" then icon = readable(select(5, call(GetItemInfoInstant, rest))) end
    return { state = "bound", icon = icon or "Interface\\Icons\\INV_Misc_QuestionMark", name = rest, color = GREEN, action = action }
  elseif kind == "MACRO" then
    local _, icon = call(GetMacroInfo, rest)
    return { state = "bound", icon = readable(icon) or "Interface\\Icons\\INV_Misc_QuestionMark", name = rest, color = GREEN, action = action }
  end
  local slot = actionSlot(action)
  if kind == "CLICK" then slot = clickSlot(rest:match("^([^:]+)") or rest) end
  if slot then
    local icon, name = slotContent(slot)
    if icon then return { state = "bound", icon = icon, name = name or L["Eylem %d"]:format(slot), color = GREEN, action = action } end
    return { state = "emptyslot", name = L["Eylem %d"]:format(slot), color = GREY, action = action }
  end
  local stance = action:match("^SHAPESHIFTBUTTON(%d+)$")
  if stance then
    local icon, active, castable, sid = call(GetShapeshiftFormInfo, tonumber(stance))
    icon = readable(icon)
    if icon then return { state = "bound", icon = icon, name = readable(sid) and spellName(readable(sid)) or L["Duruş %s"]:format(stance), color = GREEN, action = action } end
    return { state = "emptyslot", name = L["Duruş %s"]:format(stance), color = GREY, action = action }
  end
  local pet = action:match("^BONUSACTIONBUTTON(%d+)$")
  if pet then
    local name, texture, isToken = call(GetPetActionInfo, tonumber(pet))
    name, texture = readable(name), readable(texture)
    if texture and isToken then texture = readable(_G[texture]) or texture end
    if texture then return { state = "bound", icon = texture, name = (isToken and readable(_G[name or ""])) or name or L["Pet %s"]:format(pet), color = GREEN, action = action } end
    return { state = "emptyslot", name = L["Pet %s"]:format(pet), color = GREY, action = action }
  end
  local label = readable(_G["BINDING_NAME_" .. action]) or action
  return { state = "command", name = label, color = YELLOW, action = action }
end

-- İmleçte tutulan şey: { kind, value, name, icon, rank } veya nil.
function K.FromCursor()
  local kind, a, b, c = call(GetCursorInfo)
  kind = readable(kind)
  if kind == "spell" then
    local id = readable(c)
    if type(id) ~= "number" and type(a) == "number" and type(GetSpellBookItemInfo) == "function" then
      local _, sid = call(GetSpellBookItemInfo, a, b)
      id = readable(sid)
    end
    local name = id and spellName(id)
    if name then
      local sub = type(C_Spell) == "table" and type(C_Spell.GetSpellSubtext) == "function" and readable(call(C_Spell.GetSpellSubtext, id))
      return { kind = "SPELL", value = name, name = name, icon = spellIcon(id), rank = type(sub) == "string" and sub:match("%d") and sub or nil }
    end
  elseif kind == "item" then
    local id = readable(a)
    local name = id and readable((call(C_Item and C_Item.GetItemNameByID or GetItemInfo, id)))
    if name then return { kind = "ITEM", value = name, name = name, icon = F.ItemIcon(id) } end
  elseif kind == "macro" then
    local name, icon = call(GetMacroInfo, readable(a))
    name = readable(name)
    if name then return { kind = "MACRO", value = name, name = name, icon = readable(icon) } end
  elseif kind == "mount" then
    local mountID = readable(a)
    if type(C_MountJournal) == "table" and mountID then
      local mname, sid, icon = call(C_MountJournal.GetMountInfoByID, mountID)
      local name = readable(sid) and spellName(readable(sid)) or readable(mname)
      if name then return { kind = "SPELL", value = name, name = name, icon = readable(icon) } end
    end
  end
  return nil
end

-- Kaydet: karaktere özel ya da hesap geneli (Profiles.lua'daki ayar)
local function save()
  if K.SaveSet then K.SaveSet() else
    local set = readable(call(GetCurrentBindingSet))
    if type(set) == "number" and type(SaveBindings) == "function" then pcall(SaveBindings, set) end
  end
  F:Fire("FAL_KEYS_UPDATED")
end
local function remember() if K.RememberForUndo then K.RememberForUndo() end end

-- Tuşa ata (imleçten veya Atanmamış panelinden gelen şey).
function K.Bind(key, what)
  if K.Locked() then return false, L["savaşta tuş atanamaz"] end
  if not key or not what then return false end
  remember()
  local ok
  if what.kind == "SPELL" then ok = call(SetBindingSpell, key, what.value)
  elseif what.kind == "ITEM" then ok = call(SetBindingItem, key, what.value)
  elseif what.kind == "MACRO" then ok = call(SetBindingMacro, key, what.value)
  elseif what.kind == "ACTION" then ok = call(SetBinding, key, what.value)
  end
  if not ok then return false, L["oyun bu tuşu atamadı"] end
  save()
  if what.rank then
    F.Print(L["Rütbe uyarısı: WoW büyüyü adıyla bağlar; tuş büyünün olası en yüksek rütbesini kullanır (%s değil). Belli bir rütbe için büyüyü bir eylem çubuğuna koyup o düğmeye tuş ata."]:format(what.rank))
  end
  return true
end

function K.Clear(key)
  if K.Locked() then return false, L["savaşta tuş atanamaz"] end
  remember()
  call(SetBinding, key)
  save()
  return true
end

-- Bir tuşun atamasını başka tuşa taşı (eski tuş boşalır).
function K.Move(from, to)
  if K.Locked() then return false, L["savaşta tuş atanamaz"] end
  local action = K.Action(from)
  if not action then return false end
  remember()
  call(SetBinding, from)
  local ok = call(SetBinding, to, action)
  save()
  return ok and true or false, not ok and L["oyun bu tuşu atamadı"] or nil
end

-- İki tuşun atamalarını değiştir.
function K.Swap(a, b)
  if K.Locked() then return false, L["savaşta tuş atanamaz"] end
  local actA, actB = K.Action(a), K.Action(b)
  remember()
  call(SetBinding, a)
  call(SetBinding, b)
  if actB then call(SetBinding, a, actB) end
  if actA then call(SetBinding, b, actA) end
  save()
  return true
end

-- Atanmamış yetenekler: büyü kitabındaki, hiçbir tuşa bağlı olmayan (doğrudan ya da tuşu olan bir
-- eylem çubuğu düğmesi üzerinden) aktif büyüler. { { kind="SPELL", value, name, icon, id } }
local function boundSpells()
  local set = {}
  for slot = 1, 180 do
    local kind, id = call(GetActionInfo, slot)
    if readable(kind) == "spell" and readable(id) then
      set[readable(id)] = set[readable(id)] or {}
      table.insert(set[readable(id)], slot)
    end
  end
  return set
end

local function slotHasKey(slot)
  local cmd
  if slot <= 12 then cmd = "ACTIONBUTTON" .. slot
  else
    for bar, base in pairs(BAR_BASE) do
      if slot > base and slot <= base + 12 then cmd = bar .. "BUTTON" .. (slot - base) end
    end
  end
  return cmd and readable(call(GetBindingKey, cmd)) ~= nil
end

local function spellbookSpells()
  local out = {}
  if type(C_SpellBook) == "table" and type(C_SpellBook.GetNumSpellBookSkillLines) == "function" then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    for line = 1, readable(call(C_SpellBook.GetNumSpellBookSkillLines)) or 0 do
      local info = call(C_SpellBook.GetSpellBookSkillLineInfo, line)
      if type(info) == "table" and not readable(info.shouldHide) then
        local first, n = readable(info.itemIndexOffset) or 0, readable(info.numSpellBookItems) or 0
        for i = first + 1, first + n do
          local it = call(C_SpellBook.GetSpellBookItemInfo, i, bank)
          if type(it) == "table" and readable(it.spellID) and not readable(it.isPassive) and not readable(it.isOffSpec) then
            local t = readable(it.itemType)
            if t == nil or t == (Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1) then
              out[#out + 1] = readable(it.spellID)
            end
          end
        end
      end
    end
  elseif type(GetNumSpellTabs) == "function" then
    for tab = 1, readable(call(GetNumSpellTabs)) or 0 do
      local _, _, offset, n = call(GetSpellTabInfo, tab)
      for i = (offset or 0) + 1, (offset or 0) + (n or 0) do
        local kind, sid = call(GetSpellBookItemInfo, i, "spell")
        if readable(kind) == "SPELL" and readable(sid) and not call(IsPassiveSpell, i, "spell") then out[#out + 1] = readable(sid) end
      end
    end
  end
  return out
end

function K.Unassigned()
  local onBars = boundSpells()
  local out, seen = {}, {}
  for _, id in ipairs(spellbookSpells()) do
    local name = spellName(id)
    if name and not seen[name] then
      seen[name] = true
      local direct = readable(call(GetBindingKey, "SPELL " .. name)) ~= nil
      local viaBar = false
      for _, slot in ipairs(onBars[id] or {}) do if slotHasKey(slot) then viaBar = true end end
      if not direct and not viaBar then
        out[#out + 1] = { kind = "SPELL", value = name, name = name, icon = spellIcon(id), id = id }
      end
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

F:On("UPDATE_BINDINGS", function() F:Fire("FAL_KEYS_UPDATED") end)
F:On("ACTIONBAR_SLOT_CHANGED", function() F:Fire("FAL_KEYS_UPDATED") end)
F:On("SPELLS_CHANGED", function() F:Fire("FAL_KEYS_UPDATED") end)
F:On("PLAYER_REGEN_DISABLED", function() F:Fire("FAL_KEYS_COMBAT") end)
F:On("PLAYER_REGEN_ENABLED", function() F:Fire("FAL_KEYS_COMBAT") end)
