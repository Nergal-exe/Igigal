-- KeySpell: ekrandaki klavyeye büyü, eşya, makro veya binek sürükleyip bırakarak tuş atama.
--
-- Oyunun kendi tuş atama fonksiyonlarını kullanır (SetBindingSpell, SetBindingItem,
-- SetBindingMacro, SetBinding) ve oyunun tuş ayarına kaydeder (SaveBindings). Bu, oyunun
-- Tuş Atamaları penceresinde elle yapılanla aynıdır. Savaşta oyun tuş değiştirmeye izin
-- vermez; o sırada hiçbir şey yapılmaz.
local F = Igigal
local K = {}
F.KeySpell = K
local call, readable = F.call, F.readable
local L = F.L

-- Değiştiriciler: tuş adının önüne eklenir ("SHIFT-1", "CTRL-Q").
K.MODIFIERS = { "", "SHIFT-", "CTRL-", "ALT-", "CTRL-SHIFT-", "ALT-SHIFT-" }

-- Klavye satırları: { tuş adı (oyunun), görünen yazı, genişlik çarpanı }
K.ROWS = {
  { { "ESCAPE", "Esc", 1 }, { "F1" }, { "F2" }, { "F3" }, { "F4" }, { "F5" }, { "F6" }, { "F7" }, { "F8" },
    { "F9" }, { "F10" }, { "F11" }, { "F12" } },
  { { "`" }, { "1" }, { "2" }, { "3" }, { "4" }, { "5" }, { "6" }, { "7" }, { "8" }, { "9" }, { "0" }, { "-" }, { "=" } },
  { { "TAB", "Tab", 1 }, { "Q" }, { "W" }, { "E" }, { "R" }, { "T" }, { "Y" }, { "U" }, { "I" }, { "O" }, { "P" }, { "[" }, { "]" } },
  { { "CAPSLOCK", "Caps", 1 }, { "A" }, { "S" }, { "D" }, { "F" }, { "G" }, { "H" }, { "J" }, { "K" }, { "L" }, { ";" }, { "'" }, { "\\" } },
  { { "Z" }, { "X" }, { "C" }, { "V" }, { "B" }, { "N" }, { "M" }, { "," }, { "." }, { "/" },
    { "SPACE", "Space", 2 } },
  { { "BUTTON3", "M3", 1 }, { "BUTTON4", "M4", 1 }, { "BUTTON5", "M5", 1 }, { "MOUSEWHEELUP", "WhUp", 1 },
    { "MOUSEWHEELDOWN", "WhDn", 1 }, { "INSERT", "Ins" }, { "DELETE", "Del" }, { "HOME", "Home" }, { "END", "End" },
    { "PAGEUP", "PgUp" }, { "PAGEDOWN", "PgDn" } },
}

function K.Locked()
  return F.InCombat()
end

-- Bir tuşa ne atanmış: action (oyunun yazısı), tür, ad/numara.
function K.Action(key)
  local action = readable(call(GetBindingAction, key))
  if type(action) ~= "string" or action == "" then return nil end
  local kind, rest = action:match("^(%u+) (.+)$")
  if kind == "SPELL" or kind == "ITEM" or kind == "MACRO" then return action, kind, rest end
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

local function spellIcon(nameOrID)
  if type(C_Spell) == "table" and type(C_Spell.GetSpellTexture) == "function" then
    local t = readable(call(C_Spell.GetSpellTexture, nameOrID))
    if t then return t end
  end
  if type(GetSpellTexture) == "function" then return readable(call(GetSpellTexture, nameOrID)) end
end

-- Eylem çubuğu düğmesinin yuvası (ACTIONBUTTON1 -> 1, MULTIACTIONBAR1BUTTON3 -> 63 ...).
local BAR_BASE = { MULTIACTIONBAR1 = 60, MULTIACTIONBAR2 = 48, MULTIACTIONBAR3 = 24, MULTIACTIONBAR4 = 36 }
local function actionSlot(action)
  local n = action:match("^ACTIONBUTTON(%d+)$")
  if n then return tonumber(n) end
  local bar, b = action:match("^(MULTIACTIONBAR%d)BUTTON(%d+)$")
  if bar and BAR_BASE[bar] then return BAR_BASE[bar] + tonumber(b) end
end

-- Tuşta gösterilecek simge ve kısa yazı.
function K.Display(key)
  local action, kind, rest = K.Action(key)
  if not action then return nil end
  if kind == "SPELL" then
    return spellIcon(rest), rest
  elseif kind == "ITEM" then
    local icon
    if type(C_Item) == "table" and type(C_Item.GetItemIconByID) == "function" then icon = readable(call(C_Item.GetItemIconByID, rest)) end
    if not icon and type(GetItemInfoInstant) == "function" then icon = readable(select(5, call(GetItemInfoInstant, rest))) end
    return icon or "Interface\\Icons\\INV_Misc_QuestionMark", rest
  elseif kind == "MACRO" then
    local _, icon = call(GetMacroInfo, rest)
    return readable(icon) or "Interface\\Icons\\INV_Misc_QuestionMark", rest
  end
  local slot = actionSlot(action)
  local icon = slot and readable(call(GetActionTexture, slot)) or nil
  local label = readable(_G["BINDING_NAME_" .. action]) or action
  return icon, label
end

-- İmleçte tutulan şey (büyü kitabından, çantadan, makro penceresinden, binek listesinden):
-- { kind, value, name, icon } veya nil.
function K.FromCursor()
  local kind, a, b, c = call(GetCursorInfo)
  kind = readable(kind)
  if kind == "spell" then
    local id = readable(c)
    if type(id) ~= "number" and type(a) == "number" and type(b) == "string" and type(GetSpellBookItemInfo) == "function" then
      local _, sid = call(GetSpellBookItemInfo, a, b)
      id = readable(sid)
    end
    local name = id and spellName(id)
    if name then return { kind = "SPELL", value = name, name = name, icon = spellIcon(id) } end
  elseif kind == "item" then
    local id = readable(a)
    local name = id and readable((call(C_Item and C_Item.GetItemNameByID or GetItemInfo, id)))
    if name then return { kind = "ITEM", value = name, name = name, icon = F.ItemIcon(id) } end
  elseif kind == "macro" then
    local index = readable(a)
    local name, icon = call(GetMacroInfo, index)
    name = readable(name)
    if name then return { kind = "MACRO", value = name, name = name, icon = readable(icon) } end
  elseif kind == "mount" then
    local mountID = readable(a)
    if type(C_MountJournal) == "table" and mountID then
      local name, sid, icon = call(C_MountJournal.GetMountInfoByID, mountID)
      name = readable(sid) and spellName(readable(sid)) or readable(name)
      if name then return { kind = "SPELL", value = name, name = name, icon = readable(icon) } end
    end
  end
  return nil
end

local function save()
  local set = readable(call(GetCurrentBindingSet))
  if type(set) == "number" and type(SaveBindings) == "function" then pcall(SaveBindings, set) end
end

-- Tuşa ata. Dönüş: true veya false, hata yazısı.
function K.Bind(key, what)
  if K.Locked() then return false, L["savaşta tuş atanamaz"] end
  if not key or not what then return false end
  local ok
  if what.kind == "SPELL" then
    ok = call(SetBindingSpell, key, what.value)
  elseif what.kind == "ITEM" then
    ok = call(SetBindingItem, key, what.value)
  elseif what.kind == "MACRO" then
    ok = call(SetBindingMacro, key, what.value)
  end
  if not ok then return false, L["oyun bu tuşu atamadı"] end
  save()
  F:Fire("FAL_KEYS_UPDATED")
  return true
end

-- Tuşu boşalt (oyunun varsayılanı da dahil kaldırılır).
function K.Clear(key)
  if K.Locked() then return false, L["savaşta tuş atanamaz"] end
  call(SetBinding, key)
  save()
  F:Fire("FAL_KEYS_UPDATED")
  return true
end

F:On("UPDATE_BINDINGS", function() F:Fire("FAL_KEYS_UPDATED") end)
F:On("PLAYER_REGEN_DISABLED", function() F:Fire("FAL_KEYS_UPDATED") end)
F:On("PLAYER_REGEN_ENABLED", function() F:Fire("FAL_KEYS_UPDATED") end)
