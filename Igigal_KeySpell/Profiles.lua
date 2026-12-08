-- Profiller: her karakterin (isim + sunucu) kendi tuş dizilimi.
--   * Tuşlar karaktere özel kaydedilir (oyunun "karaktere özel tuşlar" ayarı): paladin, warlock,
--     shaman... her karakterin dizilimi ayrı kalır, biri diğerini bozmaz.
--   * Her karakterin dizilimi Igigal'de de saklanır (hesap geneli): başka bir karakterde (başka
--     sunucuda bile) o dizilimi tek tıkla yükleyebilirsin. Yüklemeden önce şu anki dizilim
--     otomatik yedeklenir.
--   * Anlık görüntüler: karakter başına en çok 8 adlı yedek; geri yükleme önce sorar.
--   * Dışa / içe aktarma: düz metin ("TUŞ=EYLEM" satırları), elle düzenlenebilir.
--   * Geri al: bu oturumdaki son değişikliği geri alır.
local F = Igigal
local K = F.KeySpell
local call, readable = F.call, F.readable
local L = F.L

local SNAP_MAX = 8
local ACCOUNT, CHARACTER = 1, 2

local function db()
  local d = K.DB()
  d.profiles = d.profiles or {}
  if d.perCharacter == nil then d.perCharacter = true end
  return d
end

function K.MyProfileKey() return F.CharKey() end

-- Bu karakterin profil kaydı (yoksa oluşturur).
function K.MyProfile()
  local d = db()
  local key = K.MyProfileKey()
  local p = d.profiles[key]
  if type(p) ~= "table" then
    p = { binds = {}, snapshots = {} }
    d.profiles[key] = p
  end
  p.name = F.MyName() or p.name
  p.realm = readable(call(GetRealmName)) or p.realm
  local _, class = call(UnitClass, "player")
  p.class = readable(class) or p.class
  p.snapshots = p.snapshots or {}
  return p, key
end

-- Bakılacak bütün tuşlar: klavyedeki her tuş, 8 değiştirici birleşimiyle; ayrıca oyunun komut
-- listesindeki tuşlar.
local MODS = { "", "SHIFT-", "CTRL-", "ALT-", "CTRL-SHIFT-", "ALT-SHIFT-", "ALT-CTRL-", "ALT-CTRL-SHIFT-" }
function K.AllKeys()
  local base, seen = {}, {}
  local function add(k) if k and not seen[k] then seen[k] = true base[#base + 1] = k end end
  for _, k in ipairs({ "ESCAPE", "BACKSPACE", "TAB", "CAPSLOCK", "ENTER", "SPACE", "INSERT", "DELETE", "HOME", "END",
    "PAGEUP", "PAGEDOWN", "UP", "DOWN", "LEFT", "RIGHT", "MOUSEWHEELUP", "MOUSEWHEELDOWN", "NUMLOCK", "NUMPADDIVIDE",
    "NUMPADMULTIPLY", "NUMPADMINUS", "NUMPADPLUS", "NUMPADDECIMAL" }) do add(k) end
  for i = 1, 12 do add("F" .. i) end
  for i = 0, 9 do add(tostring(i)) add("NUMPAD" .. i) end
  for i = 3, 12 do add("BUTTON" .. i) end
  for _, l in ipairs(K.LAYOUTS or {}) do
    for r = 1, 4 do
      for c = 1, #(l["r" .. r] or {}) do
        local _, name = K.KeyAt(l, r, c)
        add(name)
      end
    end
  end
  for _, map in pairs(K.DB().calib or {}) do for _, name in pairs(map) do add(name) end end
  local out, seenFull = {}, {}
  for _, b in ipairs(base) do
    for _, m in ipairs(MODS) do
      local k = m .. b
      if not seenFull[k] then seenFull[k] = true out[#out + 1] = k end
    end
  end
  -- Oyunun komut listesinde kayıtlı ama yukarıda olmayan tuşlar
  local n = readable(call(GetNumBindings)) or 0
  for i = 1, n do
    local res = { call(GetBinding, i) }
    for j = 3, #res do
      local k = readable(res[j])
      if type(k) == "string" and k ~= "" and not seenFull[k] then seenFull[k] = true out[#out + 1] = k end
    end
  end
  return out
end

-- Şu anki dizilim: { [tuş] = eylem }
function K.Capture()
  local binds = {}
  for _, k in ipairs(K.AllKeys()) do
    local a = readable(call(GetBindingAction, k))
    if type(a) == "string" and a ~= "" then binds[k] = a end
  end
  return binds
end

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
K.Count = count

-- Kaydetme: karaktere özel mi, hesap geneli mi
function K.SaveSet()
  local set = db().perCharacter and CHARACTER or (readable(call(GetCurrentBindingSet)) or ACCOUNT)
  if type(SaveBindings) == "function" then pcall(SaveBindings, set) end
end

-- Bu karakterin profilini güncelle (her değişiklikte, birkaç saniye sonra).
local pendingSave = false
function K.StoreMine()
  if pendingSave then return end
  pendingSave = true
  F.After(2, function()
    pendingSave = false
    local p = K.MyProfile()
    p.binds = K.Capture()
    p.at = F.Clock()
  end)
end

-- Geri al: bu oturumdaki son değişiklikten önceki dizilim.
local undo
function K.RememberForUndo()
  undo = K.Capture()
end
function K.CanUndo() return undo ~= nil end

-- Bir dizilimi uygula: önce şu ankini temizler, sonra yazar. Savaşta yapılmaz.
function K.Apply(binds)
  if K.Locked() then return false, L["savaşta tuş atanamaz"] end
  K.RememberForUndo()
  for k in pairs(K.Capture()) do call(SetBinding, k) end
  local failed = 0
  for k, a in pairs(binds) do
    if not call(SetBinding, k, a) then failed = failed + 1 end
  end
  K.SaveSet()
  F:Fire("FAL_KEYS_UPDATED")
  return true, failed
end

function K.Undo()
  if not undo then return false, L["geri alınacak değişiklik yok"] end
  local u = undo
  local ok, err = K.Apply(u)
  undo = nil
  return ok, err
end

-- Anlık görüntüler
function K.Snapshot(name)
  local p = K.MyProfile()
  table.insert(p.snapshots, 1, { name = name or date("%d.%m %H:%M"), at = F.Clock(), binds = K.Capture() })
  while #p.snapshots > SNAP_MAX do table.remove(p.snapshots) end
  return p.snapshots[1]
end

-- Başka bir karakterin (veya bu karakterin) kayıtlı dizilimini bu karaktere yükle.
function K.LoadProfile(key)
  local p = db().profiles[key]
  if type(p) ~= "table" or count(p.binds) == 0 then return false, L["bu profilde kayıtlı tuş yok"] end
  K.Snapshot(L["Otomatik yedek"])
  return K.Apply(p.binds)
end

function K.DeleteProfile(key)
  if key == K.MyProfileKey() then return false, L["kendi profilin silinemez"] end
  db().profiles[key] = nil
  return true
end

-- Profil listesi: sınıfa, sonra isme göre
function K.Profiles()
  local out = {}
  for key, p in pairs(db().profiles) do
    if type(p) == "table" then
      out[#out + 1] = { key = key, name = p.name or key, realm = p.realm or "?", class = p.class, at = p.at, n = count(p.binds), me = key == K.MyProfileKey() }
    end
  end
  table.sort(out, function(a, b)
    if a.me ~= b.me then return a.me end
    if (a.class or "") ~= (b.class or "") then return (a.class or "") < (b.class or "") end
    return a.key < b.key
  end)
  return out
end

-- Dışa / içe aktarma: "TUŞ=EYLEM" satırları
function K.Export(binds)
  local keys = {}
  for k in pairs(binds or K.Capture()) do keys[#keys + 1] = k end
  table.sort(keys)
  local lines = { "# Igigal KeySpell " .. (F.VERSION or "") .. "  " .. (F.CharKey() or "") }
  local b = binds or K.Capture()
  for _, k in ipairs(keys) do lines[#lines + 1] = k .. "=" .. b[k] end
  return table.concat(lines, "\n")
end

function K.ParseImport(text)
  local binds, n = {}, 0
  for line in (text or ""):gmatch("[^\r\n]+") do
    local k, a = line:match("^%s*([^#=%s][^=]-)%s*=%s*(.-)%s*$")
    if k and a and a ~= "" then binds[k:upper()] = a n = n + 1 end
  end
  return binds, n
end

-- Girişte ve her değişiklikte bu karakterin profilini güncelle
F:On("FAL_KEYS_UPDATED", function() K.StoreMine() end)
F:On("PLAYER_ENTERING_WORLD", function() F.After(3, function() K.StoreMine() end) end)
