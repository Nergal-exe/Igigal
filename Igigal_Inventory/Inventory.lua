-- Envanter: her karakterin çanta, banka ve posta kutusundaki eşyaları sayar; kayıt hesap
-- genelindedir. Böylece ana karakterindeyken alt karakterlerinin çanta ve bankası da bilinir.
--
-- Nasıl sayılır:
--   * Çanta: çanta değiştikçe (BAG_UPDATE_DELAYED).
--   * Banka: banka penceresi açıkken (oyun banka içeriğini sadece o zaman verir). Banka eşyası
--     sadece bankada değiştiği için kayıt banka kapanınca da doğru kalır.
--   * Posta: posta kutusu açıkken (isteğe bağlı).
--   * Hesap bankası (varsa): banka açıkken, bütün karakterler için ortak.
-- Sınır: başka bir karakterin bilgisi, o karaktere en son girdiğin andaki hâlidir.
--
-- SADECE OKUR: eşya taşımaz, bankadan almaz, posta göndermez.
local F = Igigal
local INV = {}
F.Inventory = INV
local call, readable = F.call, F.readable

local ACCOUNT = "#account" -- hesap bankası kaydının anahtarı (sunucu eklenir)

local function realm() return call(GetRealmName) or "?" end

local function changed()
  if INV.dirty then return end
  INV.dirty = true
  F.After(0.2, function()
    INV.dirty = false
    F:Fire("FAL_INVENTORY_UPDATED")
  end)
end

function INV:DB()
  F.db.inv = F.db.inv or {}
  return F.db.inv
end

-- Bu karakterin kaydı.
function INV:Me()
  local db, key = self:DB(), F.CharKey()
  local me = db[key]
  if type(me) ~= "table" then
    me = {}
    db[key] = me
  end
  me.name = F.MyName() or me.name
  me.realm = realm()
  local _, class = call(UnitClass, "player")
  me.class = readable(class) or me.class
  me.faction = readable(call(UnitFactionGroup, "player")) or me.faction
  me.bags = me.bags or {}
  return me, key
end

-- Kapları okuma -----------------------------------------------------------------------------

local function numSlots(bag)
  local fn = (type(C_Container) == "table" and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  local n = type(fn) == "function" and call(fn, bag)
  return type(readable(n)) == "number" and n or 0
end

local function slotItem(bag, slot)
  if type(C_Container) == "table" and type(C_Container.GetContainerItemInfo) == "function" then
    local info = call(C_Container.GetContainerItemInfo, bag, slot)
    if type(info) == "table" then return readable(info.itemID), readable(info.stackCount) or 1 end
    return nil
  end
  if type(GetContainerItemInfo) == "function" then
    local ok, _, count, _, _, _, _, link, _, _, id = pcall(GetContainerItemInfo, bag, slot)
    if ok then return readable(id) or F.ItemID(readable(link)), readable(count) or 1 end
  end
end

local function countBags(list)
  local into, slots = {}, 0
  for _, bag in ipairs(list) do
    local n = numSlots(bag)
    slots = slots + n
    for slot = 1, n do
      local id, c = slotItem(bag, slot)
      if type(id) == "number" and type(c) == "number" and c > 0 then into[id] = (into[id] or 0) + c end
    end
  end
  return into, slots
end

local function bagList()
  local last = (type(NUM_TOTAL_EQUIPPED_BAG_SLOTS) == "number" and NUM_TOTAL_EQUIPPED_BAG_SLOTS) or NUM_BAG_SLOTS or 4
  local out = {}
  for i = 0, last do out[#out + 1] = i end
  return out, last
end

-- Banka kapları: karakter bankası ve (varsa) hesap bankası sekmeleri.
local function bankLists()
  local char, account, seen = {}, {}, {}
  local _, lastBag = bagList()
  local function add(t, b)
    if type(b) == "number" and not seen[b] then seen[b] = true t[#t + 1] = b end
  end
  local BI = type(Enum) == "table" and Enum.BagIndex
  if type(BI) == "table" then
    for name, idx in pairs(BI) do
      if type(name) == "string" and type(idx) == "number" then
        if name:find("^AccountBank") then add(account, idx)
        elseif name == "Bank" or name == "Reagentbank" or name:find("^BankBag") or name:find("^CharacterBank") then add(char, idx) end
      end
    end
  end
  add(char, BANK_CONTAINER or -1)
  for i = lastBag + 1, lastBag + (NUM_BANKBAGSLOTS or 7) do add(char, i) end
  if type(REAGENTBANK_CONTAINER) == "number" then add(char, REAGENTBANK_CONTAINER) end
  return char, account
end

-- Taramalar ---------------------------------------------------------------------------------

function INV:ScanBags()
  local me = self:Me()
  me.bags = countBags((bagList()))
  me.at = F.Clock()
  changed()
end

local bankOpen, mailOpen = false, false

function INV:ScanBank()
  if not bankOpen then return end
  local me = self:Me()
  local charList, accountList = bankLists()
  local items, slots = countBags(charList)
  if slots > 0 then
    me.bank = items
    me.bankAt = F.Clock()
  end
  if #accountList > 0 then
    local acc, aslots = countBags(accountList)
    if aslots > 0 then
      local db = self:DB()
      db[ACCOUNT .. "-" .. realm()] = { account = true, realm = realm(), bags = acc, at = F.Clock() }
    end
  end
  changed()
end

function INV:ScanMail()
  if not mailOpen or not F.Get("invMail") then return end
  local me = self:Me()
  local n = readable(call(GetInboxNumItems)) or 0
  local mail = {}
  for i = 1, n do
    for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
      local ok, _, itemID, _, count = pcall(GetInboxItem, i, a)
      itemID, count = ok and readable(itemID), ok and readable(count)
      if type(itemID) ~= "number" then
        itemID = F.ItemID(readable(call(GetInboxItemLink, i, a)))
      end
      if type(itemID) == "number" and type(count) == "number" and count > 0 then
        mail[itemID] = (mail[itemID] or 0) + count
      end
    end
  end
  me.mail, me.mailAt = mail, F.Clock()
  changed()
end

local pending = {}
local function soon(what, fn)
  if pending[what] then return end
  pending[what] = true
  F.After(0.3, function()
    pending[what] = nil
    local ok, err = pcall(fn)
    if not ok then F.LogError("inventory " .. what, err) end
  end)
end

local function bags() soon("bags", function() INV:ScanBags() end) end
local function bank() soon("bank", function() INV:ScanBank() end) end

F:On("PLAYER_ENTERING_WORLD", function() F.After(2, bags) end)
F:On("BAG_UPDATE_DELAYED", function() bags() if bankOpen then bank() end end)
F:On("BAG_UPDATE", function() if bankOpen then bank() end end)
F:On("BANKFRAME_OPENED", function() bankOpen = true bank() bags() end)
F:On("BANKFRAME_CLOSED", function() bankOpen = false end)
F:On("PLAYERBANKSLOTS_CHANGED", bank)
F:On("PLAYERBANKBAGSLOTS_CHANGED", bank)
F:On("PLAYERREAGENTBANKSLOTS_CHANGED", bank)
F:On("PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", bank)
F:On("MAIL_SHOW", function() mailOpen = true soon("mail", function() INV:ScanMail() end) end)
F:On("MAIL_INBOX_UPDATE", function() soon("mail", function() INV:ScanMail() end) end)
F:On("MAIL_CLOSED", function() mailOpen = false end)

F:OnReady(function()
  INV:Me()
  F.After(2, bags)
end)

-- Sorgular ----------------------------------------------------------------------------------

-- Bir eşyanın bulunduğu yerler. Her biri:
--   { label = "Sen" / karakter adı / "Hesap bankası", key, me = bool, account = bool,
--     bags = n, bank = n, mail = n, total = n, at = kayıt zamanı, faction }
-- Sadece aynı sunucudaki karakterler (başka sunucuya eşya gönderilemez), alt karakterler
-- ayarı kapalıysa sadece sen.
function INV:Where(id)
  local out = {}
  if not id then return out end
  local myKey, myRealm = F.CharKey(), realm()
  local useAlts = F.Get("invAlts")
  for key, c in pairs(self:DB()) do
    if type(c) == "table" and c.realm == myRealm and (key == myKey or c.account or useAlts) then
      local b = c.bags and c.bags[id] or 0
      local k = c.bank and c.bank[id] or 0
      local m = (F.Get("invMail") and c.mail and c.mail[id]) or 0
      if c.account then b, k = 0, c.bags and c.bags[id] or 0 end
      local total = b + k + m
      if total > 0 then
        out[#out + 1] = {
          key = key, me = key == myKey, account = c.account or false,
          label = c.account and F.L["Hesap bankası"] or c.name or key,
          class = c.class, faction = c.faction,
          bags = b, bank = k, mail = m, total = total,
          at = c.account and c.at or (key == myKey and F.Clock()) or math.max(c.at or 0, c.bankAt or 0),
          bankKnown = c.bankAt ~= nil,
        }
      end
    end
  end
  table.sort(out, function(a, b)
    if a.me ~= b.me then return a.me end
    if a.account ~= b.account then return a.account end
    if a.total ~= b.total then return a.total > b.total end
    return a.label < b.label
  end)
  return out
end

-- Toplam adet: sendeki (çanta + banka + posta), hesap bankası, alt karakterler.
function INV:Totals(id)
  local mine, account, alts = 0, 0, 0
  for _, w in ipairs(self:Where(id)) do
    if w.me then mine = mine + w.total
    elseif w.account then account = account + w.total
    else alts = alts + w.total end
  end
  return mine, account, alts, mine + account + alts
end

-- Bu karakter bankasını hiç saydı mı?
function INV:BankKnown()
  local me = self:DB()[F.CharKey()]
  return type(me) == "table" and me.bankAt ~= nil
end

-- Bir malzemeden "need" tane nereden karşılanır? Önce çantan, sonra bankan, postan,
-- hesap bankası, en son alt karakterler (en çok olandan başlayarak).
-- Dönüş: { need, have = toplam bulunan, missing, take = { { w = yer, from = "bags"/"bank"/"mail", n } } }
function INV:Allocate(id, need)
  local res = { need = need, have = 0, missing = need, take = {} }
  if not id or need <= 0 then return res end
  local left = need
  local list = self:Where(id)
  local function grab(w, from)
    if left <= 0 then return end
    local n = math.min(left, w[from] or 0)
    if n > 0 then
      res.take[#res.take + 1] = { w = w, from = from, n = n }
      left = left - n
    end
  end
  for _, w in ipairs(list) do if w.me then grab(w, "bags") end end
  for _, w in ipairs(list) do if w.me then grab(w, "bank") grab(w, "mail") end end
  for _, w in ipairs(list) do if w.account then grab(w, "bank") end end
  for _, w in ipairs(list) do
    if not w.me and not w.account then grab(w, "bags") grab(w, "bank") grab(w, "mail") end
  end
  for _, w in ipairs(list) do res.have = res.have + w.total end
  res.missing = math.max(0, left)
  return res
end

-- Kayıtlı karakterler (ayarlar için).
function INV:Characters()
  local out = {}
  for key, c in pairs(self:DB()) do
    if type(c) == "table" and not c.account then
      out[#out + 1] = { key = key, name = c.name or key, realm = c.realm, at = c.at, bankAt = c.bankAt, me = key == F.CharKey() }
    end
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

function INV:Forget(key)
  self:DB()[key] = nil
  if key == F.CharKey() then self:ScanBags() end
  changed()
end

-- "2 gün önce" gibi kısa yaş.
function INV.Age(at)
  if not at or at == 0 then return "?" end
  local s = math.max(0, F.Clock() - at)
  if s < 3600 then return F.L["şimdi"] end
  if s < 86400 then return F.L["%d sa önce"]:format(math.floor(s / 3600)) end
  return F.L["%d gün önce"]:format(math.floor(s / 86400))
end
