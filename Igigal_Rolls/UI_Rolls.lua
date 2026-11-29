-- Zarlar sekmesi: bu zindan/raid boyunca her eşyaya kim Need, kim Greed attı, kim kazandı.
-- Eşyaya tıkla: herkesin seçimi açılır. "Oyuncular" görünümü: kim kaç eşya aldı.
local F = Igigal
local W = F.W
local GameTooltip = W.Tooltip -- Türkçe harfli kendi ipucumuz
local C = W.C
local R = F.Rolls
local L = F.L

local ROW = 22
local view = "items"     -- items | players
local runIndex = 0       -- 0 = şimdiki kayıt, 1.. = arşiv
local query = ""
local expanded = setmetatable({}, { __mode = "k" })

local function selectedRun()
  if runIndex == 0 then return R:Run() end
  return F.char.rollArchive[runIndex] or R:Run()
end

local function colored(name, class)
  return F.ClassColor(class) .. (name or "?") .. "|r"
end

local function clockText(t)
  if type(t) ~= "number" or type(date) ~= "function" then return "" end
  local ok, s = pcall(date, "%H:%M", t)
  return ok and s or ""
end

local function matches(e)
  if query == "" then return true end
  local hay = ((e.link and e.link:match("%[(.-)%]")) or "") .. " " .. (e.wn or "")
  for _, p in ipairs(e.players or {}) do hay = hay .. " " .. (p.n or "") end
  return F.Lower(hay):find(query, 1, true) ~= nil
end

local function winnerOf(e)
  for _, p in ipairs(e.players or {}) do
    if p.w then return p end
  end
end

local function sortedPlayers(e)
  local list = {}
  for _, p in ipairs(e.players or {}) do list[#list + 1] = p end
  table.sort(list, function(a, b)
    if (a.w == true) ~= (b.w == true) then return a.w == true end
    local oa, ob = R.ORDER[a.k] or 9, R.ORDER[b.k] or 9
    if oa ~= ob then return oa < ob end
    if (a.r or -1) ~= (b.r or -1) then return (a.r or -1) > (b.r or -1) end
    return (a.n or "") < (b.n or "")
  end)
  return list
end

-- Eşya görünümü: her eşya bir satır, açılmışsa altına oyuncular.
local function itemRows(run)
  local out = {}
  local log = run.log or {}
  for i = #log, 1, -1 do
    local e = log[i]
    if matches(e) then
      out[#out + 1] = { kind = "item", e = e }
      if expanded[e] then
        for _, p in ipairs(sortedPlayers(e)) do out[#out + 1] = { kind = "player", p = p, e = e } end
        if #(e.players or {}) == 0 then out[#out + 1] = { kind = "note", text = L["Kimse seçim yapmadı."] } end
      end
    end
  end
  return out
end

-- Oyuncu görünümü: isim, kazandığı, Need / Greed / Pas sayıları.
local function playerRows(run)
  local by = {}
  for _, e in ipairs(run.log or {}) do
    for _, p in ipairs(e.players or {}) do
      if p.n then
        local s = by[p.n]
        if not s then
          s = { name = p.n, class = p.c, wins = 0, need = 0, greed = 0, pass = 0, won = {} }
          by[p.n] = s
        end
        s.class = s.class or p.c
        if p.k == "need" then s.need = s.need + 1
        elseif p.k == "greed" or p.k == "de" then s.greed = s.greed + 1
        elseif p.k == "pass" then s.pass = s.pass + 1 end
        if p.w then
          s.wins = s.wins + 1
          s.won[#s.won + 1] = e.link or "?"
        end
      end
    end
  end
  local out = {}
  for _, s in pairs(by) do
    if query == "" or F.Lower(s.name):find(query, 1, true) then out[#out + 1] = { kind = "stat", s = s } end
  end
  table.sort(out, function(a, b)
    if a.s.wins ~= b.s.wins then return a.s.wins > b.s.wins end
    return a.s.name < b.s.name
  end)
  return out
end

local function build(c)
  -- Üst kutu
  local top = W.Panel("Frame", c, nil, C.panel, C.edge)
  top:SetPoint("TOPLEFT")
  top:SetPoint("TOPRIGHT")
  top:SetHeight(58)
  c.runName = W.Text(top, "", 14, C.gold)
  c.runName:SetPoint("TOPLEFT", 10, -8)
  c.runName:SetWidth(F.UI.CONTENT_W - 120)
  c.runInfo = W.Text(top, "", 11, C.dim)
  c.runInfo:SetPoint("TOPLEFT", c.runName, "BOTTOMLEFT", 0, -4)

  c.prev = W.Button(top, "<", 22, 20, function()
    runIndex = math.min(#F.char.rollArchive, runIndex + 1)
    F.UI:Refresh()
  end, L["Önceki kayıt"], L["Daha eski bir zindan/raid kaydına bak."])
  c.next = W.Button(top, ">", 22, 20, function()
    runIndex = math.max(0, runIndex - 1)
    F.UI:Refresh()
  end, L["Sonraki kayıt"], L["Şimdiki kayda doğru git."])
  c.next:SetPoint("TOPRIGHT", -8, -8)
  c.prev:SetPoint("RIGHT", c.next, "LEFT", -4, 0)

  local newRun = W.Button(top, L["Yeni kayıt"], 90, 20, function(self)
    if self.confirm then
      R:NewRun(nil, nil)
      runIndex = 0
      self.confirm = nil
      self.label:SetText(L["Yeni kayıt"])
    else
      self.confirm = true
      self.label:SetText("|cffff5544" .. L["Emin misin?"] .. "|r")
    end
  end, L["Yeni kayıt başlat"], L["Şimdiki kaydı arşive alır, boş bir kayıt açar.\nYeni bir zindana girince bu kendiliğinden olur."])
  newRun:SetPoint("BOTTOMRIGHT", -8, 8)
  newRun:SetScript("OnHide", function(self) self.confirm = nil self.label:SetText(L["Yeni kayıt"]) end)
  local tracker = W.Button(top, L["Takip"], 64, 20, function() F.RollTracker:ForceShow() end,
    L["Zar takip penceresi"], L["Zar sırasında açılan küçük pencereyi gösterir."])
  tracker:SetPoint("RIGHT", newRun, "LEFT", -4, 0)
  local test = W.Button(top, L["Test"], 56, 20, function() R:Demo() end,
    L["Test zarı"], L["Uydurma bir eşya ve oyuncularla zar takibini gösterir.\nGerçek loot'a dokunmaz."])
  test:SetPoint("RIGHT", tracker, "LEFT", -4, 0)

  -- Görünüm + arama
  local bar = CreateFrame("Frame", nil, c)
  bar:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -6)
  bar:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", 0, -6)
  bar:SetHeight(22)
  c.vItems = W.Button(bar, L["Eşyalar"], 90, 22, function() view = "items" F.UI:Refresh() end)
  c.vItems:SetPoint("LEFT")
  c.vPlayers = W.Button(bar, L["Oyuncular"], 90, 22, function() view = "players" F.UI:Refresh() end)
  c.vPlayers:SetPoint("LEFT", c.vItems, "RIGHT", 4, 0)

  local box = W.EditBox(bar, L["Ara: eşya veya oyuncu…"], function(text)
    query = F.Lower(text)
    F.UI:Refresh()
  end)
  box:SetPoint("LEFT", c.vPlayers, "RIGHT", 8, 0)
  box:SetPoint("RIGHT", 0, 0)

  -- Liste
  c.list = W.List(c, ROW, function(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 4, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.left = W.Text(row, "", 12, C.text)
    row.left:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.left:SetWidth((F.UI.CONTENT_W - 40) / 2)
    row.right = W.Text(row, "", 12, C.text, "RIGHT")
    row.right:SetPoint("RIGHT", -4, 0)
    row.right:SetWidth((F.UI.CONTENT_W - 40) / 2)
    row:SetScript("OnClick", function(self)
      local d = self.data
      if not d then return end
      if d.kind == "item" then
        if IsModifiedClick and IsModifiedClick("CHATLINK") then
          W.ItemClick(d.e.link)
        else
          expanded[d.e] = not expanded[d.e] or nil
          F.UI:Refresh()
        end
      elseif d.kind == "player" and d.e then
        expanded[d.e] = nil
        F.UI:Refresh()
      end
    end)
    row:SetScript("OnEnter", function(self)
      local d = self.data
      if not d then return end
      if d.kind == "item" then
        W.ItemTip(self, d.e.link)
      elseif d.kind == "stat" and GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(colored(d.s.name, d.s.class))
        GameTooltip:AddDoubleLine("Need / Greed / " .. L["Pas"], ("%d / %d / %d"):format(d.s.need, d.s.greed, d.s.pass), 0.7, 0.7, 0.7, 1, 1, 1)
        if #d.s.won > 0 then
          GameTooltip:AddLine(" ")
          GameTooltip:AddLine(L["Kazandıkları:"], 1, 0.82, 0.25)
          for _, link in ipairs(d.s.won) do GameTooltip:AddLine(link) end
        end
        GameTooltip:Show()
      end
    end)
    row:SetScript("OnLeave", W.HideTip)
  end, function(row, d)
    row.icon:ClearAllPoints()
    if d.kind == "item" then
      local e = d.e
      row.icon:SetPoint("LEFT", 4, 0)
      row.icon:SetTexture(e.icon or F.ItemIcon(e.link) or W.ICON.question)
      row.icon:Show()
      local name = e.link and e.link:match("%[(.-)%]") or "?"
      local arrow = expanded[e] and "|cffffcc33-|r " or "|cff888888+|r "
      row.left:SetText(arrow .. F.QualityColor(e.q) .. name .. "|r")
      local w = winnerOf(e)
      if e.passed then
        row.right:SetText("|cff888888" .. L["herkes pas"] .. "|r  |cff666666" .. clockText(e.t) .. "|r")
      elseif e.wn then
        local how = w and w.k and (R.KIND_TEXT[w.k] or "") or ""
        if w and w.r then how = how .. " " .. w.r end
        row.right:SetText(colored(e.wn, e.wc) .. " |cff999999" .. how .. "|r  |cff666666" .. clockText(e.t) .. "|r")
      else
        row.right:SetText("|cff666666" .. clockText(e.t) .. "|r")
      end
    elseif d.kind == "player" then
      local p = d.p
      row.icon:SetPoint("LEFT", 28, 0)
      row.icon:SetTexture(p.w and "Interface\\GroupFrame\\UI-Group-LeaderIcon" or nil)
      row.icon:SetShown(p.w and true or false)
      row.left:SetText("      " .. colored(p.n, p.c) .. (p.me and (" |cff888888(" .. L["sen"] .. ")|r") or "") .. (p.w and (" |cffffcc33" .. L["KAZANDI"] .. "|r") or ""))
      row.right:SetText(W.KindText(p.k, p.r))
    elseif d.kind == "note" then
      row.icon:Hide()
      row.left:SetText("      |cff777777" .. d.text .. "|r")
      row.right:SetText("")
    elseif d.kind == "stat" then
      local s = d.s
      row.icon:SetPoint("LEFT", 4, 0)
      row.icon:SetTexture(s.wins > 0 and "Interface\\GroupFrame\\UI-Group-LeaderIcon" or nil)
      row.icon:SetShown(s.wins > 0)
      row.left:SetText(colored(s.name, s.class))
      row.right:SetText("|cffffcc33" .. L["%d eşya"]:format(s.wins) .. ("|r   |cffff6655N %d|r  |cffffd040G %d|r  |cff8c8c94P %d|r"):format(s.need, s.greed, s.pass))
    end
  end)
  c.list:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -6)
  c.list:SetPoint("BOTTOMRIGHT", 0, 20)

  c.foot = W.Text(c, "", 10, C.dim)
  c.foot:SetPoint("BOTTOMLEFT", 2, 2)
end

local function refresh(c)
  if runIndex > #F.char.rollArchive then runIndex = 0 end
  local run = selectedRun()
  local name = run.name or L["Grup / açık dünya"]
  c.runName:SetText(name .. (runIndex > 0 and (" |cff888888(" .. L["arşiv"] .. ")|r") or ""))
  local wins = 0
  for _, e in ipairs(run.log or {}) do if e.wn then wins = wins + 1 end end
  c.runInfo:SetText(L["%s başladı  ·  %d eşya zarlandı  ·  %d kazanıldı"]:format(F.DateText(run.startedAt), #(run.log or {}), wins))
  c.prev:SetEnabled(runIndex < #F.char.rollArchive)
  c.next:SetEnabled(runIndex > 0)
  c.vItems:SetActive(view == "items")
  c.vPlayers:SetActive(view == "players")
  if view == "items" then
    c.list:SetData(itemRows(run))
    c.list.empty:SetText(L["Bu kayıtta henüz zar yok.\n\nGrupta bir eşya çıkınca burada kimin Need,\nkimin Greed attığı ve kimin kazandığı listelenir."]
      .. "\n\n|cff888888" .. L["Denemek için 'Test' butonuna bas."] .. "|r")
    c.foot:SetText(L["Tık: herkesin seçimini aç/kapat  ·  Shift+tık: sohbete link"])
  else
    c.list:SetData(playerRows(run))
    c.list.empty:SetText(L["Henüz oyuncu yok."])
    c.foot:SetText(L["N = Need, G = Greed, P = Pas  ·  Üzerine gel: kazandığı eşyalar"])
  end
end

F.UI:AddTab("rolls", "Zarlar", build, refresh)
