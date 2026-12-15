-- Pints Storybook: the Dungeon Journal. One chapter per dungeon or raid:
--   spread 1 - the lore on the left, the bosses and what each one drops on the right (with a "gear I can use" filter)
--   spread 2 - the chronicle of runs: every run that killed a final boss, with date, time, the company (name, level,
--              class) and the loot you received.
-- Runs are watched from the moment you zone in. A run is written into the chronicle when a final boss dies; anything
-- looted after that (and the rest of the bosses) is added to the same entry until you leave for good.
-- Drop log: every boss corpse you open the loot window on is recorded (what it dropped, out of how many kills), kept
-- separately for Classic Era and WoW Forever, so changed or new Forever loot shows up next to the Classic data.
local ADDON, NS = ...
-- Compatibility: WoW Forever runs on the modern game client, where these older functions moved or were renamed.
local GetItemInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
local GetItemIcon = GetItemIcon or (C_Item and C_Item.GetItemIconByID)

local function db() return NS.DB and NS.DB() end
local function CK() return (GetRealmName() or "") .. "." .. ((GetUnitName and GetUnitName("player", false) or UnitName("player")) or "") end
local function Say(msg) print("|cffd4a24cDungeon Journal|r: " .. msg) end

local JD = PintsJournalData
local DUN = JD and JD.dungeons or {}
-- WoW Forever: raids that haven't opened there stay out of sight (the book's dungeon menu can show them); add a raid here once
-- it opens on Forever
local FOREVER_OPEN = { ["Onyxia's Lair"] = true, ["The Barrow Deeps"] = true, ["Hyjal Summit"] = true }   -- (Onyxia: 9 December 2026; the two Forever raids: 10 December)
local function Hidden(d)
  if type(issecretvalue) ~= "function" or d[6] ~= 1 or FOREVER_OPEN[d[2]] then return false end
  local x = db(); return not (x and x.showUnconfirmed)
end
local ITEMS = JD and JD.items or {}
-- Some dungeons share one map but are separate instances (the Scarlet Monastery and Dire Maul wings). The game reports
-- the same map for each, so the wing is told apart by which bosses die there.
local BYMAP, BOSSIDX, BOSSDUN, BYNAME = {}, {}, {}, {}
for i, d in ipairs(DUN) do
  BYMAP[d[1]] = BYMAP[d[1]] or i
  BYNAME[d[2]] = i
  BOSSDUN[d[1]] = BOSSDUN[d[1]] or {}
  local set = {}
  for _, b in ipairs(d[9]) do set[b[1]] = true; BOSSDUN[d[1]][b[1]] = i end
  BOSSIDX[i] = set
end
-- names in the combat log that stand for a journal entry
-- halves that share ONE instance (a full run can do both): moving on starts a new chronicle entry once the first
-- half's final boss is down, and the loot already won stays with the first half
local SAME_INSTANCE = { [229] = true, [329] = true }
local ALIAS = {
  ["Highlord Mograine"] = "The Four Horsemen", ["Thane Korth'azz"] = "The Four Horsemen",
  ["Lady Blaumeux"] = "The Four Horsemen", ["Sir Zeliek"] = "The Four Horsemen",
  ["Doom'rel"] = "The Seven",
  ["The Baron"] = "The Butcher",      -- Ruins of Lordaeron (WoW Forever): the beta guides' name for him
}

---------------------------------------------------------------- saved state
-- db.journal = { usable, allChars, runs = { record, ... }, cur = { [ck] = run in progress }, kills = { [ck] = { [boss] = n } } }
local function J()
  local d = db(); if not d then return end
  d.journal = d.journal or {}
  local j = d.journal
  j.runs = j.runs or {}; j.cur = j.cur or {}; j.kills = j.kills or {}
  if j.usable == nil then j.usable = false end
  if not j.wingsSplit then
    -- runs recorded before the wings had chapters of their own: file them under the wing of their final boss
    for _, rec in ipairs(j.runs) do
      if not BYNAME[rec.dun or ""] then
        local idx = BOSSDUN[rec.map or 0] and BOSSDUN[rec.map][(rec.finals or {})[1] or ""]
        if idx then rec.dun = DUN[idx][2] end
      end
    end
    for _, run in pairs(j.cur) do
      local d = DUN[run.dun or 0]
      if not d or d[1] ~= run.map then run.dun = BYMAP[run.map] end
    end
    j.wingsSplit = true
  end
  -- the list of dungeons can change order between versions (new ones go in by level): keep runs in progress pointing at theirs
  if not NS.djOrderChecked then
    NS.djOrderChecked = true      -- (once per session)
    for _, run in pairs(j.cur) do
      local d = DUN[run.dun or 0]
      if (not d or d[1] ~= run.map) and BYMAP[run.map] then run.dun = BYMAP[run.map] end
    end
  end
  return j
end
local function Kills()
  local j = J(); if not j then return {} end
  j.kills[CK()] = j.kills[CK()] or {}
  return j.kills[CK()]
end

---------------------------------------------------------------- who can use what
local WEAPONS = {   -- weapon subclasses each class can learn
  WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 },
  PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
  HUNTER  = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 },
  ROGUE   = { 2, 3, 4, 7, 13, 15, 16, 18 },
  PRIEST  = { 4, 10, 15, 19 },
  SHAMAN  = { 0, 1, 4, 5, 10, 13, 15 },
  MAGE    = { 7, 10, 15, 19 },
  WARLOCK = { 7, 10, 15, 19 },
  DRUID   = { 4, 5, 10, 13, 15 },
}
local ARMOR = {     -- armour subclasses (mail and plate count even before level 40: that is only a level wait)
  WARRIOR = { 0, 1, 2, 3, 4, 6 }, PALADIN = { 0, 1, 2, 3, 4, 6, 7 }, HUNTER = { 0, 1, 2, 3 }, ROGUE = { 0, 1, 2 },
  PRIEST = { 0, 1 }, SHAMAN = { 0, 1, 2, 3, 6, 9 }, MAGE = { 0, 1 }, WARLOCK = { 0, 1 }, DRUID = { 0, 1, 2, 8 },
}
local canUse
local function BuildCanUse()
  local _, cls, cid = UnitClass("player")
  canUse = { cls = cls, bit = cid and (2 ^ (cid - 1)) or 0, w = {}, a = {} }
  for _, s in ipairs(WEAPONS[cls] or {}) do canUse.w[s] = true end
  canUse.w[14], canUse.w[20] = true, true          -- miscellaneous, fishing poles
  for _, s in ipairs(ARMOR[cls] or {}) do canUse.a[s] = true end
end
-- usable = this class may wear or wield it; a level requirement does not count against it
local function Usable(id)
  if not canUse then BuildCanUse() end
  -- gear made for other classes only ("Classes: Priest"), when the data has no class list for it (WoW Forever's items)
  local CS = _G.CraftUpgradesScore
  local it = ITEMS[id]
  if (not it or not it[5] or it[5] == 0) and CS and CS.ClassOK and canUse.cls and not CS.ClassOK(id, canUse.cls) then return false end
  if not it then return true end
  local mask = it[5]
  if mask and mask > 0 and canUse.bit > 0 and (math.floor(mask / canUse.bit) % 2) == 0 then return false end
  local cls, sub = math.floor(it[2] / 100), it[2] % 100
  if cls == 2 then return canUse.w[sub] == true end
  if cls == 4 then return canUse.a[sub] == true end
  return true
end
NS.JournalUsable = Usable

local SLOT = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [4] = "Shirt", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
  [9] = "Wrist", [10] = "Hands", [11] = "Finger", [12] = "Trinket", [13] = "One-Hand", [14] = "Shield", [15] = "Ranged", [16] = "Back",
  [17] = "Two-Hand", [19] = "Tabard", [20] = "Chest", [21] = "Main Hand", [22] = "Off Hand", [23] = "Held In Off-hand",
  [25] = "Thrown", [26] = "Ranged", [28] = "Relic" }
local WSUB = { [0] = "Axe", [1] = "Axe", [2] = "Bow", [3] = "Gun", [4] = "Mace", [5] = "Mace", [6] = "Polearm", [7] = "Sword", [8] = "Sword",
  [10] = "Staff", [13] = "Fist Weapon", [14] = "", [15] = "Dagger", [16] = "Thrown", [18] = "Crossbow", [19] = "Wand", [20] = "Fishing Pole" }
local ASUB = { [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate", [6] = "", [7] = "Libram", [8] = "Idol", [9] = "Totem" }
local function Kind(it)
  local cls, sub, inv = math.floor(it[2] / 100), it[2] % 100, it[1]
  if cls == 2 then
    local w = WSUB[sub] or ""
    if inv == 17 and w ~= "" and sub ~= 10 and sub ~= 6 then return "Two-Hand " .. w end
    if inv == 15 or inv == 26 or inv == 25 or sub == 10 or sub == 6 then return w end
    return (SLOT[inv] or "") .. (w ~= "" and (" " .. w) or "")
  end
  local a = ASUB[sub]
  if a and a ~= "" and inv ~= 16 then return a .. " " .. (SLOT[inv] or "") end
  return SLOT[inv] or ""
end
-- quality colours deep enough to read on parchment
local QCOL = { [2] = { 0.06, 0.42, 0.04 }, [3] = { 0.02, 0.28, 0.62 }, [4] = { 0.42, 0.12, 0.62 }, [5] = { 0.74, 0.36, 0.00 } }
local LINKQ = { ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5 }

---------------------------------------------------------------- drop log
-- db.drops[flavor][mapID] = { name = instance name, bosses = { [creature] = { kills = n, items = { [itemID] = times } } } }
local FLAVOR = ((select(4, GetBuildInfo())) or 0) >= 16000 and "forever" or "classic"
NS.JournalFlavor = FLAVOR
local deadNames, openedCorpse = {}, {}      -- this session: corpse GUID -> name; corpse GUID -> { itemID = true }
local function Drops(mapID)
  local d = db(); if not d then return end
  d.drops = d.drops or {}
  d.drops[FLAVOR] = d.drops[FLAVOR] or {}
  if mapID == nil then return d.drops[FLAVOR] end
  local m = d.drops[FLAVOR][mapID]
  if not m then m = { bosses = {} }; d.drops[FLAVOR][mapID] = m end
  return m
end
NS.JournalDrops = Drops
local function LinkQuality(link)
  local q = select(3, GetItemInfo(link))
  if q then return q end
  local hex = link:match("|c%x%x(%x%x%x%x%x%x)")
  return hex and ({ ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5 })[hex:lower()] or 1
end
local function OnLootOpened()
  local inInst, kind = IsInInstance()
  if not inInst or (kind ~= "party" and kind ~= "raid") then return end
  if not GetLootSourceInfo then return end
  local instName, _, _, _, _, _, _, mapID = GetInstanceInfo()
  if not mapID then return end
  local known = BYMAP[mapID] ~= nil
  local m
  -- (WoW Forever: no combat log, so a dead boss you're looting is known by your target)
  local tName
  -- (the corpse you clicked is under your mouse, or your target)
  for _, u in ipairs({ "mouseover", "target" }) do
    if not tName and UnitExists(u) then
      local dead, n = UnitIsDead(u), UnitName(u)
      if not (type(issecretvalue) == "function" and (issecretvalue(dead) or issecretvalue(n))) and dead then tName = n end
    end
  end
  for slot = 1, (GetNumLootItems() or 0) do
    local link = GetLootSlotLink(slot)
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then
      local src = { GetLootSourceInfo(slot) }
      for k = 1, #src, 2 do
        local guid = src[k]
        local name = guid and (deadNames[guid] or tName)
        if name and not guid:find("^Player") then
          name = ALIAS[name] or name
          m = m or Drops(mapID)
          m.name = m.name or instName
          local boss = m.bosses[name]
          -- its bosses (from the journal, or any boss encounter the game reports here - that catches new Forever bosses);
          -- in a dungeon the journal doesn't have yet, also anything that drops rare or better
          local enc = m.enc and m.enc[name]
          local track = (known and BOSSDUN[mapID][name]) or enc or (not known and (boss or LinkQuality(link) >= 3))
          if track then
            if not boss then boss = { kills = 0, items = {} }; m.bosses[name] = boss end
            local seen = openedCorpse[guid]
            if not seen then seen = {}; openedCorpse[guid] = seen; boss.kills = boss.kills + 1 end
            if not seen[id] then
              seen[id] = true; boss.items[id] = (boss.items[id] or 0) + 1
              -- this run's boss loot: what each boss dropped (green or better), whoever ended up with it
              if NS.NoteBossLoot and LinkQuality(link) >= 2 then NS.NoteBossLoot(name, link) end
            end
          end
        end
      end
    end
  end
  if m and NS.JournalRefresh then NS.JournalRefresh() end
end

---------------------------------------------------------------- run tracking
local function Now() return time() end
local function DungeonHere()
  local inInst, kind = IsInInstance()
  if not inInst or (kind ~= "party" and kind ~= "raid") then return end
  local instName, _, _, _, _, _, _, mapID = GetInstanceInfo()
  -- (dungeons new in WoW Forever are found by name until their map number is known)
  local i = mapID and (BYMAP[mapID] or (instName and BYNAME[instName]))
  -- (the game's name can be a little different from the journal's: "Excavation Site" for "Excavation Site: Wetlands")
  if mapID and not i and type(instName) == "string" and not (type(issecretvalue) == "function" and issecretvalue(instName)) then
    local a = instName:lower():gsub("[^%w]", "")
    if #a >= 6 then
      for n, idx in pairs(BYNAME) do
        local b = n:lower():gsub("[^%w]", "")
        if b:find(a, 1, true) == 1 or a:find(b, 1, true) == 1 then i = idx; break end
      end
    end
  end
  return i, mapID
end
local function Cur() local j = J(); return j and j.cur[CK()] end
local function EndRun(why)
  local j = J(); if j then j.cur[CK()] = nil end
end

local function UnitsInGroup()
  local u = { "player" }
  if IsInRaid and IsInRaid() then
    u = {}
    for i = 1, (GetNumGroupMembers() or 0) do u[#u + 1] = "raid" .. i end
  else
    for i = 1, 4 do if UnitExists("party" .. i) then u[#u + 1] = "party" .. i end end
  end
  return u
end
-- remember everyone you've been grouped with this run (name -> level, class)
local function NoteGroup(run)
  run.seen = run.seen or {}
  for _, unit in ipairs(UnitsInGroup()) do
    local name, realm = UnitName(unit)
    if name and name ~= UNKNOWNOBJECT and name ~= "Unknown" then
      if realm and realm ~= "" then name = name .. "-" .. realm end
      local _, cls = UnitClass(unit)
      local lvl = UnitLevel(unit) or 0
      local s = run.seen[name] or {}
      s[1] = (lvl and lvl > 0) and lvl or s[1] or 0
      s[2] = cls or s[2]
      run.seen[name] = s
    end
  end
end
-- the company standing in the dungeon when the final boss fell
local function Company(run)
  NoteGroup(run)
  local out, me = {}, (GetUnitName and GetUnitName("player", false) or UnitName("player"))
  for _, unit in ipairs(UnitsInGroup()) do
    local name, realm = UnitName(unit)
    if name then
      if realm and realm ~= "" then name = name .. "-" .. realm end
      local s = run.seen[name] or {}
      out[#out + 1] = { name, s[1] or 0, s[2] or "WARRIOR" }
    end
  end
  table.sort(out, function(a, b)
    if (a[1] == me) ~= (b[1] == me) then return a[1] == me end
    return a[1] < b[1]
  end)
  return out
end
local function Copy(t) local o = {}; for i, v in ipairs(t or {}) do o[i] = v end; return o end
-- keep the chronicle entry in step with the run in progress
local function Sync(run)
  local j = J()
  local rec = run.rec and j.runs[run.rec]
  if not rec or rec.id ~= run.id then return end
  rec.bosses, rec.loot = Copy(run.bosses), Copy(run.loot)
  rec.rolls = run.rolls
  rec.bossLoot = run.bossLoot
end

function NS.NoteBossLoot(boss, link)
  local run = Cur(); if not run then return end
  run.bossLoot = run.bossLoot or {}
  run.bossLoot[#run.bossLoot + 1] = { boss, link }
  Sync(run)
  if NS.JournalRefresh then NS.JournalRefresh() end
end
-- the run you're on, as a chronicle page (written or not): its company, bosses, loot, boss loot and rolls so far
function NS.LiveRec()
  local j = J(); local run = j and Cur()
  if not run or not run.dun or not DUN[run.dun] then return nil end
  local rec = run.rec and j.runs[run.rec]
  if rec and rec.id == run.id then return rec, run end
  return { live = true, id = run.id, ck = CK(), map = run.map, dun = DUN[run.dun][2], start = run.start,
    company = (not run.left) and Company(run) or {}, bosses = run.bosses, loot = run.loot, rolls = run.rolls,
    bossLoot = run.bossLoot }, run
end
local function StartRun(idx, mapID)
  local j = J(); if not j then return end
  local run = j.cur[CK()]
  local t = Now()
  if run then
    local away = run.left and (t - run.left) or 0
    -- same dungeon, back from a corpse run or a quick step outside: carry on
    if run.map == mapID and away < 20 * 60 and (t - (run.last or t)) < 3 * 3600 then
      if run.left then run.entered, run.entryLoot = t, #run.loot + 1 end
      run.left = nil; run.last = t; NoteGroup(run); return
    end
  end
  run = { id = t .. "." .. math.random(1000, 9999), map = mapID, dun = idx, start = t, last = t, bosses = {}, loot = {}, seen = {},
    entered = t, entryLoot = 1 }
  NoteGroup(run)
  j.cur[CK()] = run
end

local function OnBossDied(name)
  local run = Cur(); if not run then return end
  name = ALIAS[name] or name
  -- (a dungeon found by its name has the journal's own number, not the game's map number)
  local bossMap = BOSSDUN[run.map] or (DUN[run.dun] and BOSSDUN[DUN[run.dun][1]])
  local idx = bossMap and bossMap[name]
  if not idx then return end
  if idx ~= run.dun then
    if #run.bosses == 0 then
      run.dun = idx                                  -- first boss of the visit tells us which wing this is
    elseif SAME_INSTANCE[run.map] and not run.rec then
      run.dun = idx                                  -- skipped the first half's final boss: carry on as the other half
    elseif SAME_INSTANCE[run.map] then
      local j = J()
      local nr = { id = Now() .. "." .. math.random(1000, 9999), map = run.map, dun = idx, start = Now(), last = Now(),
        bosses = {}, loot = {}, seen = run.seen, entered = Now(), entryLoot = 1 }
      j.cur[CK()] = nr
      run = nr
    else
      -- a boss from another wing: that is a new instance, so a new run. Loot since you walked in goes with it.
      local j = J()
      local nr = { id = Now() .. "." .. math.random(1000, 9999), map = run.map, dun = idx, start = run.entered or Now(), last = Now(),
        bosses = {}, loot = {}, seen = run.seen, entered = run.entered, entryLoot = 1 }
      for k = #run.loot, (run.entryLoot or #run.loot + 1), -1 do table.insert(nr.loot, 1, table.remove(run.loot, k)) end
      Sync(run)
      j.cur[CK()] = nr
      run = nr
    end
  end
  local d = DUN[run.dun]; if not d then return end
  for _, b in ipairs(run.bosses) do if b == name then return end end      -- once per run
  run.bosses[#run.bosses + 1] = name
  run.last = Now()
  local k = Kills(); k[name] = (k[name] or 0) + 1
  local final = false
  for _, f in ipairs(d[7]) do if f == name then final = true end end
  if final then
    local j = J()
    local rec = run.rec and j.runs[run.rec]
    if rec and rec.id == run.id then
      rec.finals = rec.finals or {}; rec.finals[#rec.finals + 1] = name
      rec.done = Now()
    else
      rec = { id = run.id, ck = CK(), map = run.map, dun = d[2], start = run.start, done = Now(), finals = { name },
        company = Company(run), bosses = {}, loot = {} }
      j.runs[#j.runs + 1] = rec
      run.rec = #j.runs
      Say(("%s has fallen - this run of %s is written into your Dungeon Journal."):format(name, d[2]))
    end
  end
  Sync(run)
  if NS.JournalRefresh then NS.JournalRefresh() end
end

-- /dj save: write the run you're on (or just finished) into the chronicle, even if the final boss wasn't recorded
function NS.SaveRun()
  local j = J(); local run = j and j.cur[CK()]
  if not run then Say("there's no dungeon run to save."); return end
  local d = DUN[run.dun]
  if not d then Say("couldn't tell which dungeon that run was."); return end
  local rec = run.rec and j.runs[run.rec]
  if rec and rec.id == run.id then Say("that run of " .. d[2] .. " is already in your Dungeon Journal."); return end
  local company = {}
  for name, s in pairs(run.seen or {}) do company[#company + 1] = { name, s[1] or 0, s[2] or "WARRIOR" } end
  table.sort(company, function(x, y) return x[1] < y[1] end)
  rec = { id = run.id, ck = CK(), map = run.map, dun = d[2], start = run.start, done = run.last or Now(), finals = {},
    company = company, bosses = {}, loot = {} }
  j.runs[#j.runs + 1] = rec
  run.rec = #j.runs
  Sync(run)
  Say(("your run of %s is written into your Dungeon Journal."):format(d[2]))
  if NS.JournalRefresh then NS.JournalRefresh() end
end

local LOOT_PATTERNS
local function LootPatterns()
  LOOT_PATTERNS = {}
  for _, g in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF" }) do
    local f = _G[g]
    if type(f) == "string" then
      local p = f:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)")
      LOOT_PATTERNS[#LOOT_PATTERNS + 1] = "^" .. p .. "$"
    end
  end
  if #LOOT_PATTERNS == 0 then LOOT_PATTERNS = { "^You receive loot: (.+)x(%d+)%.$", "^You receive loot: (.+)%.$" } end
end
local function OnLoot(msg)
  local run = Cur(); if not run or not DungeonHere() then return end
  if not LOOT_PATTERNS then LootPatterns() end
  local link, count
  for _, p in ipairs(LOOT_PATTERNS) do
    link, count = msg:match(p)
    if link then break end
  end
  if not link or not link:find("|Hitem:", 1, true) then return end
  local q = select(3, GetItemInfo(link))
  if not q then local hex = link:match("|cff(%x%x%x%x%x%x)"); q = hex and LINKQ[hex:lower()] or 1 end
  if q < 2 then return end
  run.loot[#run.loot + 1] = (count and tonumber(count) and tonumber(count) > 1) and (link .. "x" .. count) or link
  run.last = Now()
  Sync(run)
  if NS.JournalRefresh then NS.JournalRefresh() end
end

---------------------------------------------------------------- loot rolls
-- Everyone's Need / Greed / Pass on each item rolled for in the run, their rolls and who won it - read from the loot
-- messages the game puts in chat (the same ones the /loot window is built from), kept with the run in the chronicle.
-- run.rolls = { { link = item, t = time, picks = { [name] = { "need"/"greed"/"de"/"pass", roll } }, winner = name }, ... }
local ROLL_STRINGS = {
  { "LOOT_ROLL_NEED", "need", "name", "item" }, { "LOOT_ROLL_GREED", "greed", "name", "item" },
  { "LOOT_ROLL_DISENCHANT", "de", "name", "item" }, { "LOOT_ROLL_PASSED", "pass", "name", "item" },
  { "LOOT_ROLL_PASSED_AUTO", "pass", "name", "item" }, { "LOOT_ROLL_PASSED_AUTO_FEMALE", "pass", "name", "item" },
  { "LOOT_ROLL_NEED_SELF", "need", "item" }, { "LOOT_ROLL_GREED_SELF", "greed", "item" },
  { "LOOT_ROLL_DISENCHANT_SELF", "de", "item" }, { "LOOT_ROLL_PASSED_SELF", "pass", "item" },
  { "LOOT_ROLL_PASSED_SELF_AUTO", "pass", "item" },
  { "LOOT_ROLL_ROLLED_NEED", "need", "roll", "item", "name" }, { "LOOT_ROLL_ROLLED_GREED", "greed", "roll", "item", "name" },
  { "LOOT_ROLL_ROLLED_DE", "de", "roll", "item", "name" },
  { "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS", "need", "roll", "item", "name" },
  { "LOOT_ROLL_WON", "won", "name", "item" }, { "LOOT_ROLL_YOU_WON", "won", "item" },
  { "LOOT_ROLL_ALL_PASSED", "allpass", "item" },
}
local ROLL_PATTERNS
local function RollPatterns()
  ROLL_PATTERNS = {}
  for _, spec in ipairs(ROLL_STRINGS) do
    local f = _G[spec[1]]
    if type(f) == "string" and f ~= "" then
      -- each %s / %d (or %1$s, %2$d...) becomes a capture; which field each capture is comes from its argument number
      local order, kinds, n = {}, {}, 0
      -- (the placeholders first, marked, then everything else made literal, then the marks become captures)
      -- (WoW Forever's client starts each of these with a link to the /loot window: "|HlootHistory:%d|h[Loot]|h: ...".
      -- That first number is the loot window's id, not one of the message's own parts - its capture is skipped)
      local hist = f:find("lootHistory", 1, true) ~= nil
      local pat = f:gsub("%%(%d?)%$?([sd])", function(pos, kind)
        n = n + 1
        local argN = tonumber(pos) or n
        if hist then argN = argN - 1 end           -- (0: the loot window's id)
        order[n] = argN; kinds[n] = kind
        return "\001"
      end)
      pat = pat:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
      local k = 0
      pat = pat:gsub("\001", function() k = k + 1; return kinds[k] == "d" and "(%d+)" or "(.+)" end)
      ROLL_PATTERNS[#ROLL_PATTERNS + 1] = { "^" .. pat .. "$", spec, order }
    end
  end
end
local function ItemKey(link) return link and (link:match("item:(%d+)") or link) end
local rollSeen, lastOdd, hiddenN = 0, nil, 0
local function OnRoll(msg)
  if not ROLL_PATTERNS then RollPatterns() end
  for _, p in ipairs(ROLL_PATTERNS) do
    local caps = { msg:match(p[1]) }
    if caps[1] then
      rollSeen = rollSeen + 1
      local spec, f = p[2], {}
      for i, argN in ipairs(p[3]) do local field = argN > 0 and spec[2 + argN]; if field then f[field] = caps[i] end end
      -- (kept for checking: the last few roll messages as the game wrote them, and what was read from each -
      -- saved with the journal, so they can be looked at after a /reload)
      local jj = J()
      if jj then
        jj.rollDebug = jj.rollDebug or {}
        table.insert(jj.rollDebug, 1, { msg = (msg:gsub("|", "||")), fmt = (spec[1]), name = f.name, item = f.item and (f.item:gsub("|", "||")), roll = f.roll })
        while #jj.rollDebug > 12 do table.remove(jj.rollDebug) end
      end
      if not (f.item and f.item:find("|Hitem:", 1, true)) then lastOdd = "(item not read) " .. msg; return true end
      local run = Cur(); if not run or not DungeonHere() then lastOdd = "(not on a run) " .. msg; return true end
      local me = (GetUnitName and GetUnitName("player", false)) or UnitName("player") or "you"
      local name = f.name or me
      run.rolls = run.rolls or {}
      -- the latest roll on this item that hasn't been won yet (two of the same can drop)
      local key, e = ItemKey(f.item), nil
      for i = #run.rolls, 1, -1 do local r = run.rolls[i]; if ItemKey(r.link) == key and not r.winner and not r.allPass then e = r; break end end
      if not e then e = { link = f.item, t = Now(), picks = {} }; run.rolls[#run.rolls + 1] = e end
      local kind = spec[2]
      if kind == "won" then e.winner = name
      elseif kind == "allpass" then e.allPass = true
      else
        local pk = e.picks[name] or {}
        if not (pk[1] and kind == "pass" and pk[1] ~= "pass") then pk[1] = kind end
        if f.roll then pk[2] = tonumber(f.roll) end
        e.picks[name] = pk
      end
      run.last = Now()
      Sync(run)
      if NS.JournalRefresh then NS.JournalRefresh() end
      return true
    end
  end
end
-- The game's own loot history (what the /loot window shows), read directly - it works where the chat messages are
-- hidden from add-ons or worded differently. WoW Forever's client lists drops per boss encounter; Classic Era's lists items.
local histN = 0
local function RollEntry(run, link, key)
  run.rolls = run.rolls or {}
  for _, r in ipairs(run.rolls) do if (key and r.key == key) or (not key and r.link == link and not r.winner) then return r end end
  for _, r in ipairs(run.rolls) do if not r.key and r.link == link then r.key = key; return r end end
  local e = { link = link, t = Now(), picks = {}, key = key }
  run.rolls[#run.rolls + 1] = e
  return e
end
local MODERN_STATE = { [0] = "need", [1] = "need", [2] = "greed", [3] = "greed", [5] = "pass" }   -- (4: hasn't chosen yet)
local CLASSIC_TYPE = { [0] = "pass", [1] = "need", [2] = "greed", [3] = "de" }
local function Safe(v) if type(issecretvalue) == "function" and issecretvalue(v) then return nil end; return v end
local function ReadHistory()
  local run = Cur(); if not run or not DungeonHere() then return end
  local H = C_LootHistory
  if not H then return end
  local changed = false
  if H.GetAllEncounterInfos and H.GetSortedDropsForEncounter then
    local ok, encs = pcall(H.GetAllEncounterInfos)
    for _, enc in ipairs(ok and encs or {}) do
      -- (only bosses from this run: the history keeps earlier dungeons' too)
      local st = Safe(enc.startTime)
      if not (type(st) == "number" and st > 1e9 and st < (run.start or 0) - 60) then     -- (only when it's a clock time)
      local ok2, drops = pcall(H.GetSortedDropsForEncounter, enc.encounterID)
      for _, dr in ipairs(ok2 and drops or {}) do
        local link = Safe(dr.itemHyperlink)
        if link then
          local e = RollEntry(run, link, "d" .. tostring(dr.lootListID or dr.dropID or link))
          for _, ri in ipairs(dr.rollInfos or {}) do
            local name = Safe(ri.playerName)
            if name then
              local kind = MODERN_STATE[Safe(ri.state) or 4]
              if kind then e.picks[name] = { kind, Safe(ri.roll) }; changed = true end
              if Safe(ri.isWinner) then e.winner = name end
            end
          end
          if dr.winner and Safe(dr.winner.playerName) then e.winner = Safe(dr.winner.playerName) end
          histN = histN + 1
        end
      end
      end
    end
  elseif H.GetNumItems and H.GetItem and H.GetPlayerInfo then
    for i = 1, (H.GetNumItems() or 0) do
      local rollID, link, numPlayers, isDone, winnerIdx = H.GetItem(i)
      if link and Safe(link) then
        local e = RollEntry(run, link, "r" .. tostring(rollID))
        for k = 1, (numPlayers or 0) do
          local name, _, rollType, roll, isWinner = H.GetPlayerInfo(i, k)
          if name and Safe(name) then
            local kind = CLASSIC_TYPE[rollType or -1]
            if kind then e.picks[name] = { kind, roll }; changed = true end
            if isWinner or k == winnerIdx then e.winner = name end
          end
        end
        histN = histN + 1
      end
    end
  end
  if changed then run.last = Now(); Sync(run); if NS.JournalRefresh then NS.JournalRefresh() end end
end
NS.ReadLootHistory = ReadHistory
do
  local hf = CreateFrame("Frame")
  for _, e in ipairs({ "LOOT_HISTORY_FULL_UPDATE", "LOOT_HISTORY_ROLL_CHANGED", "LOOT_HISTORY_ROLL_COMPLETE",
    "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_UPDATE_ENCOUNTER", "LOOT_ROLLS_COMPLETE", "START_LOOT_ROLL" }) do pcall(hf.RegisterEvent, hf, e) end
  local queued
  hf:SetScript("OnEvent", function()
    if queued then return end
    queued = true
    C_Timer.After(0.5, function() queued = nil; pcall(ReadHistory) end)
  end)
end
-- /dj rolls: this run's rolls in chat (they go into the chronicle with the run once its last boss falls)
function NS.ShowRolls()
  local run = Cur()
  local rolls = run and run.rolls or {}
  pcall(ReadHistory)
  local H = C_LootHistory
  Say(("%d loot roll message%s read this session%s; the game's loot history: %s (%d item reads)."):format(rollSeen, rollSeen == 1 and "" or "s",
    hiddenN > 0 and (", " .. hiddenN .. " hidden by the game") or "",
    (H and H.GetAllEncounterInfos and "by encounter") or (H and H.GetNumItems and "by item") or "not available", histN))
  if #rolls == 0 then Say(run and "no rolls in this run yet." or "not in a dungeon run.") end
  for _, e in ipairs(rolls) do
    local parts = {}
    for name, pk in pairs(e.picks or {}) do parts[#parts + 1] = name .. " " .. (pk[1] or "?") .. (pk[2] and (" " .. pk[2]) or "") end
    table.sort(parts)
    print("  " .. e.link .. "  " .. (e.winner and ("won by " .. e.winner) or e.allPass and "all passed" or "rolling") .. (#parts > 0 and (" - " .. table.concat(parts, ", ")) or ""))
  end
  if lastOdd then print("  last loot message not understood: " .. lastOdd) end
end
NS.RollPatternsFor = function() if not ROLL_PATTERNS then RollPatterns() end; return ROLL_PATTERNS end

local ev = CreateFrame("Frame")
-- the modern game client (WoW Forever) doesn't let add-ons read the combat log; boss kills there come from ENCOUNTER_END
local NO_COMBAT_LOG = type(issecretvalue) == "function"
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE", "COMBAT_LOG_EVENT_UNFILTERED",
  "CHAT_MSG_LOOT", "CHAT_MSG_SYSTEM", "UNIT_LEVEL", "LOOT_OPENED", "ENCOUNTER_END" }) do
  if not (NO_COMBAT_LOG and e == "COMBAT_LOG_EVENT_UNFILTERED") then pcall(ev.RegisterEvent, ev, e) end
end
ev:SetScript("OnEvent", function(_, event, a1, ...)
  if not J() then return end
  -- (WoW Forever can hide chat text from add-ons in some places: skip those messages)
  if type(issecretvalue) == "function" and issecretvalue(a1) then if event == "CHAT_MSG_LOOT" then hiddenN = hiddenN + 1 end; return end
  if event == "COMBAT_LOG_EVENT_UNFILTERED" then
    local _, sub, _, _, _, _, _, destGUID, destName = CombatLogGetCurrentEventInfo()
    if sub == "UNIT_DIED" and destName and destGUID and not destGUID:find("^Player") then
      deadNames[destGUID] = destName
      OnBossDied(destName)
    end
    return
  end
  if event == "LOOT_OPENED" then
    -- looting a dead boss also counts as its kill (for bosses the game doesn't report as an encounter)
    if NO_COMBAT_LOG and UnitExists("target") then
      local dead, name = UnitIsDead("target"), UnitName("target")
      if type(issecretvalue) == "function" and (issecretvalue(dead) or issecretvalue(name)) then dead = nil end
      if dead and name then OnBossDied(name) end
    end
    OnLootOpened(); return
  end
  if event == "ENCOUNTER_END" then
    -- a boss encounter was won: remember its name for this instance so its corpse's loot is logged
    local encName, _, _, success = ...          -- a1 is the encounter ID
    if success == 1 and encName then
      local instName, _, _, _, _, _, _, mapID = GetInstanceInfo()
      local m = mapID and Drops(mapID)
      if m then m.name = m.name or instName; m.enc = m.enc or {}; m.enc[encName] = true end
      -- WoW Forever: the add-on can't see the combat log there, so this is how it knows a boss died
      if NO_COMBAT_LOG then OnBossDied(encName) end
    end
    return
  end
  if event == "CHAT_MSG_LOOT" then
    if a1 and not OnRoll(a1) then
      OnLoot(a1)
      if not a1:find("receive", 1, true) then lastOdd = a1 end
    end
    return
  end
  if event == "CHAT_MSG_SYSTEM" then
    -- "<instance> has been reset." - the next visit is a fresh run
    local f = _G.INSTANCE_RESET_SUCCESS
    if a1 and type(f) == "string" and a1:match("^" .. f:gsub("%%s", ".+"):gsub("%.$", "%%.") .. "$") then
      local run = Cur(); if run and run.left then EndRun("reset") end
    end
    return
  end
  local idx, mapID = DungeonHere()
  local run = Cur()
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    if idx then StartRun(idx, mapID)
    elseif run and not run.left then run.left = Now() end
    if run and run.left and (Now() - run.left) > 3 * 3600 then EndRun("stale") end
  elseif (event == "GROUP_ROSTER_UPDATE" or event == "UNIT_LEVEL") and run and idx then
    NoteGroup(run)
  end
end)

---------------------------------------------------------------- the pages
local L, R
local jIdx, jPage, selRun
local bossRows, itemRows, runRows, mateRows, lootRows = {}, {}, {}, {}, {}
local showQuests                 -- the right page shows the dungeon's quests in place of Bosses & Spoils
local questRows = {}

local function Ink(fs, c, a) fs:SetTextColor(c[1], c[2], c[3], a or 1) end
local function When(t, fmt) return ((date(fmt or "%B %d, %Y at %I:%M %p", t):gsub(" 0(%d)", " %1"):gsub("^0(%d)", "%1"))) end

local function DefaultDungeon()
  local here = DungeonHere()
  local run = Cur()
  if here and run and DUN[run.dun] and DUN[run.dun][1] == DUN[here][1] then return run.dun end
  if here then return here end
  local lvl, best = UnitLevel("player") or 1, 1
  for i, d in ipairs(DUN) do if d[6] == 0 and d[4] <= lvl and lvl <= d[5] + 2 then best = i end end
  if lvl >= 60 then best = BYMAP[230] or best end
  return best
end

local function Turn(dir)
  local w = NS.Win()
  if w and SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN then PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN) end
  NS.Render()
  local leaf = w and ((dir > 0) and w.flipR or w.flipL)
  if leaf then leaf:Play() end
end
function NS.JournalTurn(dir)
  if not jIdx then jIdx = DefaultDungeon() end
  for _ = 1, #DUN do
    jIdx = ((jIdx - 1 + dir) % #DUN) + 1
    if not Hidden(DUN[jIdx]) then break end
  end
  jPage, selRun = 1, nil
  Turn(dir)
end
function NS.JournalFrac() return (jIdx or 1) / math.max(1, #DUN) end
function NS.JournalSpread() return 900 + (jIdx or 1) * 3 + (jPage or 1) end
function NS.JournalReset() jIdx, jPage, selRun = nil, 1, nil end

local function Check(parent, label, get, set, tip)
  local B = NS.Book
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate"); c:SetSize(20, 20)
  c.t = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); c.t:SetPoint("LEFT", c, "RIGHT", 0, 0); c.t:SetText(label)
  c.t:SetTextColor(B.INK_SOFT[1], B.INK_SOFT[2], B.INK_SOFT[3]); c.t:SetShadowOffset(0, 0)
  c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); NS.RenderJournal() end)
  c.Sync = function() c:SetChecked(get() and true or false) end
  if tip then
    c:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(label); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show() end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return c
end

local function ItemTip(self)
  if not self.link and not self.id then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if self.link then GameTooltip:SetHyperlink(self.link:gsub("x%d+$", ""))
  elseif self.id < 0 then
    -- (a WoW Forever item whose number isn't published yet: just its name)
    local it = ITEMS[self.id]
    GameTooltip:AddLine(it and it[6] or "?", 0, 0.44, 0.87)
    GameTooltip:AddLine("New in WoW Forever - the full tooltip shows once the item's number is known.", 0.6, 0.6, 0.6, true)
  else GameTooltip:SetHyperlink("item:" .. self.id) end
  if self.chance and self.chance > 0 then GameTooltip:AddLine(("Drop chance: about %d%%"):format(self.chance), 0.8, 0.8, 0.8) end
  if self.seen then GameTooltip:AddLine(self.seen, 0.4, 0.9, 0.4) end
  GameTooltip:Show()
end
local function ItemClick(self)
  local link = self.link and self.link:gsub("x%d+$", "") or (self.id and select(2, GetItemInfo(self.id)))
  if not link then return end
  if IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(link)
  elseif IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) end
end

---------------------------------------------------------------- dungeon maps
-- The game's own maps of each dungeon (all its floors). Found once by asking the game about every map it has: a map
-- of the "dungeon" kind whose spot in the world is in this dungeon's instance (or, for WoW Forever's new dungeons,
-- whose name matches).
local dunMaps
local function Norm(s) return (s or ""):lower():gsub("[^%w]", "") end
local function FindMaps()
  dunMaps = { byInst = {}, byName = {} }
  if not (C_Map and C_Map.GetMapInfo) then return end
  local DUNGEON = (Enum and Enum.UIMapType and Enum.UIMapType.Dungeon) or 4
  local MICRO = (Enum and Enum.UIMapType and Enum.UIMapType.Micro) or 5
  local v = CreateVector2D and CreateVector2D(0.5, 0.5)
  for id = 1, 5000 do        -- (WoW Forever's newest maps have big numbers)
    local ok, info = pcall(C_Map.GetMapInfo, id)
    if ok and info and (info.mapType == DUNGEON or info.mapType == MICRO) and C_Map.GetMapArtLayers then
      local okL, layers = pcall(C_Map.GetMapArtLayers, id)
      if okL and layers and layers[1] then
        local inst
        if v and C_Map.GetWorldPosFromMapPos then
          local okW, i = pcall(C_Map.GetWorldPosFromMapPos, id, v)
          if okW and type(i) == "number" then inst = i end
        end
        local floorName
        if C_Map.GetMapGroupID and C_Map.GetMapGroupMembersInfo then
          local g = C_Map.GetMapGroupID(id)
          if g then for _, m in ipairs(C_Map.GetMapGroupMembersInfo(g) or {}) do if m.mapID == id then floorName = m.name end end end
        end
        local e = { id = id, name = info.name, floor = floorName or info.name }
        if inst then dunMaps.byInst[inst] = dunMaps.byInst[inst] or {}; table.insert(dunMaps.byInst[inst], e) end
        local n = Norm(info.name)
        dunMaps.byName[n] = dunMaps.byName[n] or {}; table.insert(dunMaps.byName[n], e)
      end
    end
  end
end
local function MapsFor(d)
  if not dunMaps then FindMaps() end
  local list = (d[1] and d[1] > 0) and dunMaps.byInst[d[1]] or nil
  if not list then
    local n = Norm(d[2])
    list = dunMaps.byName[n]
    if not list then   -- ("The Drowned City" / "Drowned City", "Excavation Site: Wetlands" / "Excavation Site")
      for k, l in pairs(dunMaps.byName) do
        if #k >= 6 and (k:find(n, 1, true) or n:find(k, 1, true)) then list = l; break end
      end
    end
  end
  if list then table.sort(list, function(a, b) return a.id < b.id end) end
  return list or {}
end
local mapFloor = {}       -- dungeon index -> floor picked

-- boss spots (BossSpots.lua: world positions) -> this floor's map, through the game's own world -> map transform.
-- The axis order is checked once against a known spot (Marshal McBride in Northshire, Elwynn Forest).
local apiOrder
local function ApiPos(inst, a, b, uiMap)
  local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, inst, CreateVector2D(a, b), uiMap)
  if ok and pos then return pos:GetXY() end
end
local function MapPos(inst, wx, wy, uiMap)
  if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
  if apiOrder == nil then
    apiOrder = false
    for _, o in ipairs({ 1, 2 }) do
      local x, y = ApiPos(0, o == 1 and -8902.6 or -162.6, o == 1 and -162.6 or -8902.6, 1429)
      if x and x > 0.3 and x < 0.7 and y > 0.2 and y < 0.6 then apiOrder = o; break end
    end
  end
  if not apiOrder then return end
  local x, y = ApiPos(inst, apiOrder == 1 and wx or wy, apiOrder == 1 and wy or wx, uiMap)
  if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
end

local function BuildPages()
  local win = NS.Win(); local B = NS.Book
  L = CreateFrame("Frame", nil, win.left); L:SetAllPoints(); L:SetFrameLevel(win.left:GetFrameLevel() + 5); L:Hide()
  R = CreateFrame("Frame", nil, win.right); R:SetAllPoints(); R:SetFrameLevel(win.right:GetFrameLevel() + 5); R:Hide()

  -- left page, spread 1: the tale
  local T = CreateFrame("Frame", nil, L); T:SetAllPoints(); L.tale = T
  T.chapter = T:CreateFontString(nil, "OVERLAY", B.F_CHAPTER); T.chapter:SetPoint("TOP", 0, -10); Ink(T.chapter, B.RUBRIC)
  T.cap = T:CreateFontString(nil, "OVERLAY", B.F_CAP); T.cap:SetPoint("TOPLEFT", 20, -18); Ink(T.cap, B.RUBRIC)
  T.gild = B.Gild(T.cap)
  T.title = T:CreateFontString(nil, "OVERLAY", B.F_TITLE); T.title:SetPoint("BOTTOMLEFT", T.cap, "BOTTOMRIGHT", 1, 6)
  T.title:SetPoint("RIGHT", T, "RIGHT", -20, 0); T.title:SetJustifyH("LEFT"); T.title:SetWordWrap(false)
  T.info = T:CreateFontString(nil, "OVERLAY", B.F_SMALL); T.info:SetPoint("TOPLEFT", 24, -74); Ink(T.info, B.INK_SOFT)
  local o = B.Ornament(T); o:SetPoint("TOPLEFT", 16, -90); o:SetPoint("TOPRIGHT", -16, -90)
  -- everything below the ornament scrolls (mouse wheel or the bar at the right edge) when a long tale and a big boss
  -- checklist run off the page
  local tsf = CreateFrame("ScrollFrame", nil, T); tsf:SetPoint("TOPLEFT", 0, -100); tsf:SetPoint("BOTTOMRIGHT", -14, 34)
  local TC = CreateFrame("Frame", nil, tsf); TC:SetSize(B.PAGE_W - 14, 10); tsf:SetScrollChild(TC)
  T.sf, T.sc = tsf, TC
  local bar = CreateFrame("Frame", nil, T); bar:SetPoint("TOPRIGHT", T, "TOPRIGHT", -8, -104); bar:SetPoint("BOTTOMRIGHT", T, "BOTTOMRIGHT", -8, 38); bar:SetWidth(8)
  bar.track = bar:CreateTexture(nil, "BACKGROUND"); bar.track:SetAllPoints(); bar.track:SetColorTexture(0.35, 0.24, 0.12, 0.18)
  local thumb = CreateFrame("Button", nil, bar); thumb:SetWidth(8); thumb:EnableMouse(true); thumb:RegisterForDrag("LeftButton")
  thumb.t = thumb:CreateTexture(nil, "ARTWORK"); thumb.t:SetAllPoints(); thumb.t:SetColorTexture(0.48, 0.10, 0.06, 0.75)
  T.bar, T.thumb = bar, thumb
  local function MaxScroll() return math.max(0, (TC:GetHeight() or 0) - (tsf:GetHeight() or 0)) end
  local function Place()
    local max, h = MaxScroll(), bar:GetHeight() or 1
    bar:SetShown(max > 2)
    if max <= 2 then tsf:SetVerticalScroll(0); return end
    local vis = tsf:GetHeight() or 1
    local th = math.max(24, h * vis / (vis + max))
    thumb:SetHeight(th)
    thumb:ClearAllPoints(); thumb:SetPoint("TOP", bar, "TOP", 0, -(h - th) * (tsf:GetVerticalScroll() / max))
  end
  local function ScrollTo(v) tsf:SetVerticalScroll(math.max(0, math.min(MaxScroll(), v))); Place() end
  tsf:EnableMouseWheel(true)
  tsf:SetScript("OnMouseWheel", function(_, delta) ScrollTo(tsf:GetVerticalScroll() - delta * 40) end)
  tsf:SetScript("OnSizeChanged", Place)
  thumb:SetScript("OnDragStart", function(self)
    local _, cy = GetCursorPosition(); self.y0, self.v0 = cy / self:GetEffectiveScale(), tsf:GetVerticalScroll()
    self:SetScript("OnUpdate", function(me)
      local _, y = GetCursorPosition(); y = y / me:GetEffectiveScale()
      local h, th = bar:GetHeight() or 1, me:GetHeight() or 1
      ScrollTo(me.v0 + (me.y0 - y) / math.max(1, h - th) * MaxScroll())
    end)
  end)
  thumb:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  bar:EnableMouse(true)
  bar:SetScript("OnMouseDown", function(self)
    local _, cy = GetCursorPosition(); cy = cy / self:GetEffectiveScale()
    local f = ((self:GetTop() or 0) - cy) / math.max(1, self:GetHeight() or 1)
    ScrollTo(f * MaxScroll())
  end)
  T.Place = Place
  T.lore = TC:CreateFontString(nil, "OVERLAY", B.F_BODY); T.lore:SetPoint("TOPLEFT", 24, -8); T.lore:SetWidth(B.PAGE_W - 48)
  T.lore:SetJustifyH("LEFT"); T.lore:SetSpacing(4); Ink(T.lore, B.INK)
  T.finalHead = TC:CreateFontString(nil, "OVERLAY", B.F_HEAD); T.finalHead:SetPoint("TOPLEFT", T.lore, "BOTTOMLEFT", 0, -18); Ink(T.finalHead, B.RUBRIC)
  T.finals = TC:CreateFontString(nil, "OVERLAY", B.F_BODY); T.finals:SetPoint("TOPLEFT", T.finalHead, "BOTTOMLEFT", 2, -4)
  T.finals:SetWidth(B.PAGE_W - 52); T.finals:SetJustifyH("LEFT"); Ink(T.finals, B.INK)
  T.statHead = TC:CreateFontString(nil, "OVERLAY", B.F_HEAD); T.statHead:SetPoint("TOPLEFT", T.finals, "BOTTOMLEFT", -2, -18); Ink(T.statHead, B.RUBRIC)
  T.statHead:SetText("Your deeds here")
  T.stats = TC:CreateFontString(nil, "OVERLAY", B.F_BODY); T.stats:SetPoint("TOPLEFT", T.statHead, "BOTTOMLEFT", 2, -4)
  T.stats:SetWidth(B.PAGE_W - 52); T.stats:SetJustifyH("LEFT"); T.stats:SetSpacing(3); Ink(T.stats, B.INK)
  -- this run's boss checklist: every boss of the dungeon, ticked off as they fall; a new run starts it fresh
  T.runHead = TC:CreateFontString(nil, "OVERLAY", B.F_HEAD); T.runHead:SetPoint("TOPLEFT", T.stats, "BOTTOMLEFT", -2, -16); Ink(T.runHead, B.RUBRIC)
  T.runL = TC:CreateFontString(nil, "OVERLAY", B.F_SMALL); T.runL:SetPoint("TOPLEFT", T.runHead, "BOTTOMLEFT", 2, -5)
  T.runL:SetWidth((B.PAGE_W - 52) / 2); T.runL:SetJustifyH("LEFT"); T.runL:SetSpacing(3); T.runL:SetWordWrap(false); Ink(T.runL, B.INK)
  T.runR = TC:CreateFontString(nil, "OVERLAY", B.F_SMALL); T.runR:SetPoint("TOPLEFT", T.runL, "TOPRIGHT", 4, 0)
  T.runR:SetWidth((B.PAGE_W - 52) / 2); T.runR:SetJustifyH("LEFT"); T.runR:SetSpacing(3); T.runR:SetWordWrap(false); Ink(T.runR, B.INK)

  -- right page, spread 1: bosses and spoils
  local S = CreateFrame("Frame", nil, R); S:SetAllPoints(); R.spoils = S
  S.title = S:CreateFontString(nil, "OVERLAY", B.F_TITLE); S.title:SetPoint("TOPLEFT", 52, -18); S.title:SetText("Bosses & Spoils")
  S.sub = S:CreateFontString(nil, "OVERLAY", B.F_SMALL); S.sub:SetPoint("TOPLEFT", S.title, "BOTTOMLEFT", 2, -2); Ink(S.sub, B.INK_SOFT)
  S.usable = Check(S, "Only gear I can use", function() return J().usable end, function(v) J().usable = v end,
    "Hides gear your class can never wear or wield. Gear you are only too low a level for stays, with its level in red.")
  S.usable:SetPoint("TOPRIGHT", -150, -24)
  local sf, list = B.Scroller(S, "PintsDJJournalLoot"); sf:SetPoint("TOPLEFT", 52, -70); sf:SetPoint("BOTTOMRIGHT", -20, 30)
  sf.cue:SetPoint("BOTTOMRIGHT", -22, 12); list:SetSize(B.PAGE_W - 72, 1)
  S.sf, S.list = sf, list
  -- page links: Bosses & Spoils <-> Quests
  local function PageLink(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent); b:SetSize(120, 18)
    b.t = b:CreateFontString(nil, "OVERLAY", B.F_SMALL); b.t:SetPoint("RIGHT"); b.t:SetText(text); Ink(b.t, B.RUBRIC)
    b:SetScript("OnEnter", function(self) self.t:SetAlpha(0.7) end); b:SetScript("OnLeave", function(self) self.t:SetAlpha(1) end)
    b:SetScript("OnClick", function()
      onClick()
      if SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN then PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN) end
      NS.RenderJournal()
    end)
    return b
  end
  S.toQuests = PageLink(S, "Quests >", function() showQuests = true end); S.toQuests:SetPoint("TOPRIGHT", -24, -8)

  -- right page: the dungeon's quests. Each chain is a column of numbered steps on a gold line (done steps green, the
  -- one you're on gold); steps picked up outside the dungeon say where they start
  local Qp = CreateFrame("Frame", nil, R); Qp:SetAllPoints(); R.quests = Qp; Qp:Hide()
  Qp.title = Qp:CreateFontString(nil, "OVERLAY", B.F_TITLE); Qp.title:SetPoint("TOPLEFT", 52, -18); Qp.title:SetText("Quests")
  Qp.sub = Qp:CreateFontString(nil, "OVERLAY", B.F_SMALL); Qp.sub:SetPoint("TOPLEFT", Qp.title, "BOTTOMLEFT", 2, -2); Ink(Qp.sub, B.INK_SOFT)
  Qp.back = PageLink(Qp, "< Bosses & Spoils", function() showQuests = false end); Qp.back:SetPoint("TOPRIGHT", -24, -8)
  local sfQ, listQ = B.Scroller(Qp, "PintsDJJournalQuests"); sfQ:SetPoint("TOPLEFT", 52, -70); sfQ:SetPoint("BOTTOMRIGHT", -20, 30)
  sfQ.cue:SetPoint("BOTTOMRIGHT", -22, 12); listQ:SetSize(B.PAGE_W - 72, 1)
  Qp.sf, Qp.list = sfQ, listQ
  Qp.empty = Qp:CreateFontString(nil, "OVERLAY", B.F_BODY); Qp.empty:SetPoint("TOPLEFT", 56, -80); Qp.empty:SetWidth(B.PAGE_W - 90)
  Qp.empty:SetJustifyH("LEFT"); Qp.empty:SetSpacing(3); Ink(Qp.empty, B.INK_SOFT)

  -- left page, spread 2: the chronicle of runs
  local C = CreateFrame("Frame", nil, L); C:SetAllPoints(); L.chron = C
  C.chapter = C:CreateFontString(nil, "OVERLAY", B.F_CHAPTER); C.chapter:SetPoint("TOP", 0, -10); Ink(C.chapter, B.RUBRIC)
  C.title = C:CreateFontString(nil, "OVERLAY", B.F_TITLE); C.title:SetPoint("TOPLEFT", 24, -22); C.title:SetText("Chronicle of Runs")
  C.sub = C:CreateFontString(nil, "OVERLAY", B.F_SMALL); C.sub:SetPoint("TOPLEFT", C.title, "BOTTOMLEFT", 2, -2); Ink(C.sub, B.INK_SOFT)
  C.all = Check(C, "All my characters", function() return J().allChars end, function(v) J().allChars = v; selRun = nil end)
  C.all:SetPoint("TOPRIGHT", -130, -26)
  local o2 = B.Ornament(C); o2:SetPoint("TOPLEFT", 16, -74); o2:SetPoint("TOPRIGHT", -16, -74)
  local sf2, list2 = B.Scroller(C, "PintsDJJournalRuns"); sf2:SetPoint("TOPLEFT", 24, -90); sf2:SetPoint("BOTTOMRIGHT", -20, 64)
  sf2.cue:SetPoint("BOTTOMRIGHT", -22, 46); list2:SetSize(B.PAGE_W - 48, 1)
  C.sf, C.list = sf2, list2
  C.empty = C:CreateFontString(nil, "OVERLAY", B.F_BODY); C.empty:SetPoint("TOPLEFT", 28, -96); C.empty:SetWidth(B.PAGE_W - 60)
  C.empty:SetJustifyH("LEFT"); C.empty:SetSpacing(3); Ink(C.empty, B.INK_SOFT)
  -- the overall tally (the runs themselves are listed on the right page)
  sf2:Hide()
  C.heads, C.texts = {}, {}

  -- left page, the map: the game's own map of the dungeon, floor by floor
  local M = CreateFrame("Frame", nil, L); M:SetAllPoints(); L.map = M
  M.chapter = M:CreateFontString(nil, "OVERLAY", B.F_CHAPTER); M.chapter:SetPoint("TOP", 0, -10); Ink(M.chapter, B.RUBRIC)
  M.title = M:CreateFontString(nil, "OVERLAY", B.F_TITLE); M.title:SetPoint("TOPLEFT", 24, -22); M.title:SetText("Map")
  M.sub = M:CreateFontString(nil, "OVERLAY", B.F_SMALL); M.sub:SetPoint("TOPLEFT", M.title, "BOTTOMLEFT", 2, -2); Ink(M.sub, B.INK_SOFT)
  M.floors = {}
  -- the picture: tiles inside a frame that clips them to the map's own size
  M.clip = CreateFrame("Frame", nil, M); M.clip:SetClipsChildren(true)
  M.edge = M:CreateTexture(nil, "BORDER"); M.edge:SetColorTexture(B.INK_FAINT[1], B.INK_FAINT[2], B.INK_FAINT[3], 0.6)
  M.edge:SetPoint("TOPLEFT", M.clip, "TOPLEFT", -2, 2); M.edge:SetPoint("BOTTOMRIGHT", M.clip, "BOTTOMRIGHT", 2, -2)
  M.tiles = {}
  M.empty = M:CreateFontString(nil, "OVERLAY", B.F_BODY); M.empty:SetPoint("TOPLEFT", 28, -110); M.empty:SetWidth(B.PAGE_W - 60)
  M.empty:SetJustifyH("LEFT"); M.empty:SetSpacing(3); Ink(M.empty, B.INK_SOFT)
  M.you = M.clip:CreateTexture(nil, "OVERLAY"); M.you:SetSize(18, 18); M.you:SetTexture("Interface\\Minimap\\MinimapArrow"); M.you:Hide()
  M.pins = {}
  -- (the game has no map of this dungeon) our own drawn map of it (DrawnMaps.lua, Maps\*.tga)
  M.drawn = M.clip:CreateTexture(nil, "ARTWORK"); M.drawn:SetAllPoints(M.clip); M.drawn:Hide()
  -- a drawn map zooms (mouse wheel, + and -) and moves (drag it)
  M.clip:EnableMouse(true); M.clip:EnableMouseWheel(true)
  M.clip:SetScript("OnMouseWheel", function(self, delta)
    if not (M.dmap and M.drawn:IsShown()) then return end
    local x, y = GetCursorPosition(); local sc = self:GetEffectiveScale()
    local l, t = self:GetLeft(), self:GetTop()
    NS.DrawnZoom(delta, (x / sc - l) / self:GetWidth(), (t - y / sc) / self:GetHeight())
  end)
  M.clip:SetScript("OnMouseDown", function(self, button)
    if button ~= "LeftButton" or not (M.dmap and M.drawn:IsShown()) then return end
    local x, y = GetCursorPosition(); local st = NS.DrawnState()
    if st then self.drag = { x = x, y = y, st = st, u0 = st.u, v0 = st.v } end
  end)
  M.clip:SetScript("OnMouseUp", function(self) self.drag = nil end)
  M.clip:SetScript("OnHide", function(self) self.drag = nil end)
  M.clip:SetScript("OnUpdate", function(self)
    local d = self.drag
    if not d or not d.st then return end
    if not IsMouseButtonDown("LeftButton") then self.drag = nil return end
    local x, y = GetCursorPosition(); local sc = self:GetEffectiveScale()
    local w = self:GetWidth() * sc
    d.st.u = d.u0 - (x - d.x) / w / d.st.z
    d.st.v = d.v0 + (y - d.y) / w / d.st.z
    NS.DrawnLayout()
  end)
  M.zoomBar = CreateFrame("Frame", nil, M); M.zoomBar:SetSize(220, 18); M.zoomBar:Hide()
  M.zoomBar.t = M.zoomBar:CreateFontString(nil, "OVERLAY", B.F_SMALL); Ink(M.zoomBar.t, B.INK_SOFT)
  local function ZBtn(label, x, fn)
    local b = CreateFrame("Button", nil, M.zoomBar); b:SetSize(22, 18); b:SetPoint("RIGHT", M.zoomBar, "RIGHT", x, 0)
    b.t = b:CreateFontString(nil, "OVERLAY", B.F_BODY); b.t:SetPoint("CENTER"); b.t:SetText(label); Ink(b.t, B.RUBRIC)
    b:SetScript("OnClick", fn)
    b:SetScript("OnEnter", function(self) self.t:SetAlpha(0.6) end); b:SetScript("OnLeave", function(self) self.t:SetAlpha(1) end)
    return b
  end
  local reset = ZBtn("1:1", 0, function() NS.DrawnZoom(0) end); reset:SetWidth(30)
  ZBtn("-", -32, function() NS.DrawnZoom(-1, 0.5, 0.5) end)
  ZBtn("+", -56, function() NS.DrawnZoom(1, 0.5, 0.5) end)
  M.zoomBar.t:SetPoint("RIGHT", M.zoomBar, "RIGHT", -82, 0)

  -- right page, spread 2: one run in full
  local Dt = CreateFrame("Frame", nil, R); Dt:SetAllPoints(); R.detail = Dt
  Dt.title = Dt:CreateFontString(nil, "OVERLAY", B.F_HEAD); Dt.title:SetPoint("TOPLEFT", 52, -22); Dt.title:SetPoint("RIGHT", -20, 0)
  Dt.title:SetJustifyH("LEFT"); Ink(Dt.title, B.RUBRIC)
  Dt.sub = Dt:CreateFontString(nil, "OVERLAY", B.F_SMALL); Dt.sub:SetPoint("TOPLEFT", Dt.title, "BOTTOMLEFT", 2, -4); Dt.sub:SetPoint("RIGHT", -20, 0)
  Dt.sub:SetJustifyH("LEFT"); Ink(Dt.sub, B.INK_SOFT)
  local sf3, list3 = B.Scroller(Dt, "PintsDJJournalRun"); sf3:SetPoint("TOPLEFT", 52, -70); sf3:SetPoint("BOTTOMRIGHT", -20, 30)
  sf3.cue:SetPoint("BOTTOMRIGHT", -22, 12); list3:SetSize(B.PAGE_W - 72, 1)
  Dt.sf, Dt.list = sf3, list3
  Dt.empty = Dt:CreateFontString(nil, "OVERLAY", B.F_BODY); Dt.empty:SetPoint("TOPLEFT", 56, -80); Dt.empty:SetWidth(B.PAGE_W - 90)
  Dt.empty:SetJustifyH("LEFT"); Dt.empty:SetSpacing(3); Ink(Dt.empty, B.INK_SOFT)
  -- headings and text lines inside the run's scroll list
  Dt.heads, Dt.texts = {}, {}
  -- reading one run: back to the list of runs
  Dt.back = CreateFrame("Button", nil, Dt); Dt.back:SetSize(90, 18); Dt.back:SetPoint("TOPRIGHT", -24, -24)
  Dt.back.t = Dt.back:CreateFontString(nil, "OVERLAY", B.F_SMALL); Dt.back.t:SetPoint("RIGHT"); Dt.back.t:SetText("< All runs"); Ink(Dt.back.t, B.RUBRIC)
  Dt.back:SetScript("OnEnter", function(self) self.t:SetAlpha(0.7) end); Dt.back:SetScript("OnLeave", function(self) self.t:SetAlpha(1) end)
  Dt.back:SetScript("OnClick", function()
    selRun = nil
    if SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN then PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN) end
    NS.RenderJournal()
  end)
end

---------------------------------------------------------------- row factories
local function BossRow(i)
  local r = bossRows[i]; if r then return r end
  local B = NS.Book
  r = CreateFrame("Frame", nil, R.spoils.list); r:SetSize(B.PAGE_W - 76, 26)
  r.line = r:CreateTexture(nil, "ARTWORK"); r.line:SetPoint("BOTTOMLEFT", 0, 2); r.line:SetPoint("BOTTOMRIGHT", 0, 2); r.line:SetHeight(1)
  r.line:SetColorTexture(B.INK_FAINT[1], B.INK_FAINT[2], B.INK_FAINT[3], 0.45)
  r.name = r:CreateFontString(nil, "OVERLAY", B.F_ROW); r.name:SetPoint("BOTTOMLEFT", 0, 5); Ink(r.name, B.INK)
  r.lvl = r:CreateFontString(nil, "OVERLAY", B.F_SMALL); r.lvl:SetPoint("LEFT", r.name, "RIGHT", 6, -1); Ink(r.lvl, B.INK_FAINT)
  r.kills = r:CreateFontString(nil, "OVERLAY", B.F_SMALL); r.kills:SetPoint("BOTTOMRIGHT", -2, 6)
  bossRows[i] = r
  return r
end
local function ItemRow(i, parent, pool)
  local r = pool[i]; if r then r:SetParent(parent); return r end
  local B = NS.Book
  r = CreateFrame("Button", nil, parent); r:SetSize(B.PAGE_W - 76, 20)
  local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(0.45, 0.30, 0.10, 0.12)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(17, 17); r.icon:SetPoint("LEFT", 10, 0)
  r.name = r:CreateFontString(nil, "OVERLAY", B.F_BODY); r.name:SetPoint("LEFT", r.icon, "RIGHT", 5, 0); r.name:SetJustifyH("LEFT")
  r.name:SetWordWrap(false)
  r.right = r:CreateFontString(nil, "OVERLAY", B.F_SMALL); r.right:SetPoint("RIGHT", -2, 0); Ink(r.right, B.INK_SOFT)
  r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
  r:SetScript("OnEnter", ItemTip); r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", ItemClick)
  pool[i] = r
  return r
end
local function RunRow(i)
  local r = runRows[i]; if r then return r end
  local B = NS.Book
  r = CreateFrame("Button", nil, R.detail.list); r:SetSize(B.PAGE_W - 76, 38)
  local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(0.45, 0.30, 0.10, 0.12)
  r.sel = r:CreateTexture(nil, "BORDER"); r.sel:SetAllPoints(); r.sel:SetColorTexture(0.55, 0.35, 0.10, 0.18)
  r.when = r:CreateFontString(nil, "OVERLAY", B.F_ROW); r.when:SetPoint("TOPLEFT", 6, -3); Ink(r.when, B.INK)
  r.num = r:CreateFontString(nil, "OVERLAY", B.F_SMALL); r.num:SetPoint("TOPRIGHT", -6, -5); Ink(r.num, B.INK_FAINT)
  r.info = r:CreateFontString(nil, "OVERLAY", B.F_SMALL); r.info:SetPoint("BOTTOMLEFT", 6, 4); r.info:SetPoint("RIGHT", -6, 0)
  r.info:SetJustifyH("LEFT"); r.info:SetWordWrap(false); Ink(r.info, B.INK_SOFT)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, btn)
    if btn == "RightButton" and IsShiftKeyDown() then
      local j = J()
      for k, rec in ipairs(j.runs) do if rec == self.rec then table.remove(j.runs, k); break end end
      for _, run in pairs(j.cur) do run.rec = nil end
      selRun = nil; Say("that run has been struck from the chronicle."); NS.RenderJournal(); return
    end
    selRun = self.rec
    if SOUNDKIT and SOUNDKIT.IG_ABILITY_PAGE_TURN then PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN) end
    NS.RenderJournal()
  end)
  r:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine("Click to read this run")
    GameTooltip:AddLine("Shift-right-click to strike it from the chronicle", 1, 1, 1); GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  runRows[i] = r
  return r
end
local CLASS_TC = { WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.49609375, 0, 0.25 }, ROGUE = { 0.49609375, 0.7421875, 0, 0.25 },
  DRUID = { 0.7421875, 0.98828125, 0, 0.25 }, HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 },
  PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 }, WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 }, PALADIN = { 0, 0.25, 0.5, 0.75 } }
local function MateRow(i)
  local r = mateRows[i]; if r then return r end
  local B = NS.Book
  r = CreateFrame("Frame", nil, R.detail.list); r:SetSize((B.PAGE_W - 76) / 2, 34)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(24, 24); r.icon:SetPoint("LEFT", 4, 0)
  r.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
  r.name = r:CreateFontString(nil, "OVERLAY", B.F_ROW); r.name:SetPoint("TOPLEFT", 32, -1); r.name:SetPoint("RIGHT", -2, 0)
  r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.info = r:CreateFontString(nil, "OVERLAY", B.F_SMALL); r.info:SetPoint("BOTTOMLEFT", 32, 2); Ink(r.info, B.INK_SOFT)
  mateRows[i] = r
  return r
end
local function DetailHead(i)
  local D = R.detail
  local f = D.heads[i]; if f then return f end
  local B = NS.Book
  f = D.list:CreateFontString(nil, "OVERLAY", B.F_HEAD); Ink(f, B.RUBRIC)
  D.heads[i] = f
  return f
end
local function DetailText(i)
  local D = R.detail
  local f = D.texts[i]; if f then return f end
  local B = NS.Book
  f = D.list:CreateFontString(nil, "OVERLAY", B.F_BODY); f:SetWidth(B.PAGE_W - 80); f:SetJustifyH("LEFT"); f:SetSpacing(3); Ink(f, B.INK)
  D.texts[i] = f
  return f
end

---------------------------------------------------------------- rendering
local function ShownRuns(d)
  local j, ck, out = J(), CK(), {}
  for _, rec in ipairs(j.runs) do
    if rec.dun == d[2] and (j.allChars or rec.ck == ck) then out[#out + 1] = rec end
  end
  table.sort(out, function(a, b) return (a.done or 0) > (b.done or 0) end)
  return out
end
local function Dur(a, b)
  if not (a and b) or b < a then return "" end
  local m = math.floor((b - a) / 60 + 0.5)
  if m >= 60 then return ("%dh %02dm"):format(math.floor(m / 60), m % 60) end
  return m .. " min"
end
local function ClassName(cls)
  return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or (cls and (cls:sub(1, 1) .. cls:sub(2):lower())) or "?"
end
local function ClassInk(cls)
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
  if not c then return 0.2, 0.12, 0.05 end
  return c.r * 0.6, c.g * 0.6, c.b * 0.6           -- deepened to read on parchment
end

local function RenderTale(d)
  local B = NS.Book
  local T = L.tale
  local raid = d[6] == 1
  T.chapter:SetText(raid and "~ The Dungeon Journal: Raids ~" or "~ The Dungeon Journal ~")
  local name = d[2]
  local first = B.FirstChar(name)
  T.cap:SetText(first); T.title:SetText(name:sub(#first + 1))
  T.info:SetText((raid and "Raid  -  level 60" or ("Dungeon  -  levels %d to %d"):format(d[4], d[5])) .. "  -  " .. d[3])
  T.lore:SetText(d[8])
  T.finalHead:SetText(#d[7] > 1 and "Its masters" or "Its master")
  T.finals:SetText(table.concat(d[7], ", "))
  -- this character's tally here
  local k = Kills()
  local slain, total = 0, #d[9]
  for _, b in ipairs(d[9]) do if (k[b[1]] or 0) > 0 then slain = slain + 1 end end
  local mine, last = 0, nil
  local ck = CK()
  for _, rec in ipairs(J().runs) do
    if rec.dun == d[2] and rec.ck == ck then mine = mine + 1; if not last or rec.done > last then last = rec.done end end
  end
  local lines = {}
  lines[#lines + 1] = ("Runs completed: |cff7a1a10%d|r%s"):format(mine, last and ("  (last on " .. When(last, "%b %d, %Y") .. ")") or "")
  lines[#lines + 1] = ("Bosses you have slain here: |cff7a1a10%d|r of %d"):format(slain, total)
  local run = Cur()
  if run and run.dun == jIdx and DungeonHere() then
    lines[#lines + 1] = ("|cff1a6a1aYou are in this dungeon now|r - %d boss%s down, %d spoil%s so far."):format(#run.bosses,
      #run.bosses == 1 and "" or "es", #run.loot, #run.loot == 1 and "" or "s")
  end
  T.stats:SetText(table.concat(lines, "\n"))
  -- the checklist for this run (or, if you're not on one here, the bosses waiting for your next)
  local onRun = run and run.dun == jIdx
  local done = {}
  if onRun then for _, b in ipairs(run.bosses) do done[b] = true end end
  local n, got = #d[9], 0
  local rows = {}
  for _, b in ipairs(d[9]) do
    local nm = b[1]
    if done[nm] then
      got = got + 1
      rows[#rows + 1] = "|TInterface\\RaidFrame\\ReadyCheck-Ready:13:13|t |cff8a7a60" .. nm .. "|r"
    else
      rows[#rows + 1] = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:13:13|t " .. nm
    end
  end
  if onRun then
    T.runHead:SetText(("This run  |cff5a4020%d of %d|r"):format(got, n) .. (got == n and n > 0 and "  |cff1a6a1a- cleared!|r" or ""))
  else
    T.runHead:SetText("This run  |cff5a4020(starts when you walk in)|r")
  end
  local half = n > 8 and math.ceil(n / 2) or n
  local l, r = {}, {}
  for i, row in ipairs(rows) do if i <= half then l[#l + 1] = row else r[#r + 1] = row end end
  T.runL:SetWidth(n > 8 and (NS.Book.PAGE_W - 52) / 2 or (NS.Book.PAGE_W - 52))
  T.runL:SetText(table.concat(l, "\n")); T.runR:SetText(table.concat(r, "\n"))
  T.runR:SetShown(#r > 0)
  -- size the scrolled text to its contents, back to the top, and place the bar
  local top = T.sc:GetTop()
  local bottom = math.min(T.runL:GetBottom() or 0, (#r > 0 and T.runR:GetBottom()) or math.huge)
  local h = (top and bottom and bottom > 0) and (top - bottom + 12) or 600
  T.sc:SetHeight(math.max(10, h)); T.sf:SetVerticalScroll(0)
  if C_Timer then C_Timer.After(0, function()     -- (text sizes settle a frame later)
    local t2, b2 = T.sc:GetTop(), math.min(T.runL:GetBottom() or 0, (T.runR:IsShown() and T.runR:GetBottom()) or math.huge)
    if t2 and b2 and b2 > 0 then T.sc:SetHeight(math.max(10, t2 - b2 + 12)) end
    T.Place()
  end) end
  T.Place()
end

local function RenderSpoils(d)
  local B = NS.Book
  local S = R.spoils
  local j = J()
  S.usable.Sync()
  local k = Kills()
  local lvl = UnitLevel("player") or 1
  local finals = {}
  for _, f in ipairs(d[7]) do finals[f] = true end
  local y, bi, ii, shownItems, hidden = 0, 0, 0, 0, 0
  local obs = (Drops() or {})[d[1]]
  local where = (FLAVOR == "forever") and "in Forever" or "by you"
  local bossList = {}
  for _, b in ipairs(d[9]) do bossList[#bossList + 1] = b end
  if obs then   -- bosses you've looted here that the Classic data doesn't have (new in Forever)
    local listed = {}
    for _, b in ipairs(d[9]) do listed[b[1]] = true end
    for name in pairs(obs.bosses) do
      if not listed[name] and BOSSDUN[d[1]] and not BOSSDUN[d[1]][name] then bossList[#bossList + 1] = { name, "?", {}, new = true } end
    end
  end
  for _, b in ipairs(bossList) do
    bi = bi + 1
    local h = BossRow(bi)
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, -y)
    h.name:SetText(b[1]); Ink(h.name, finals[b[1]] and B.RUBRIC or B.INK)
    h.lvl:SetText(b.new and ("|cff1a6a1anew " .. where .. "|r") or ((finals[b[1]] and "final boss  -  " or "") .. "level " .. b[2]))
    local ob = obs and obs.bosses[b[1]]
    local n = k[b[1]] or 0
    h.kills:SetText(n > 0 and ("|cff1a6a1aslain " .. n .. (n == 1 and " time" or " times") .. "|r") or "|cff8a7050not yet slain|r")
    h:Show()
    y = y + 28
    local any = false
    local loot = b[3]
    for x = 1, #loot, 2 do
      local id, ch = loot[x], loot[x + 1]
      local it = ITEMS[id]
      if it then
        local ok = Usable(id)
        if ok or not j.usable then
          ii = ii + 1; any = true; shownItems = shownItems + 1
          local r = ItemRow(ii, S.list, itemRows)
          r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
          r.id, r.link, r.chance, r.seen = id, nil, ch, nil
          r.icon:SetTexture((GetItemIcon and GetItemIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
          r.icon:SetDesaturated(not ok); r.icon:SetAlpha(ok and 1 or 0.55)
          local c = QCOL[it[4]] or B.INK
          r.name:SetText(it[6] or ("item " .. id)); r.name:SetTextColor(c[1], c[2], c[3], ok and 1 or 0.55)
          local req = it[3] or 0
          local kind = Kind(it)
          local reqTxt = (req > 0) and ((req > lvl) and ("|cffb01010lvl " .. req .. "|r") or ("lvl " .. req)) or ""
          local parts = {}
          if kind ~= "" then parts[#parts + 1] = kind end
          if reqTxt ~= "" then parts[#parts + 1] = reqTxt end
          parts[#parts + 1] = (ch and ch > 0) and (ch .. "%") or "?%"     -- (WoW Forever's new dungeons: not known yet)
          if ob and ob.kills > 0 then
            local n = ob.items[id] or 0
            parts[#parts + 1] = (n > 0 and "|cff1a6a1a" or "|cff8a7050") .. "seen " .. n .. "/" .. ob.kills .. "|r"
            r.seen = ("Seen dropping %s: %d of %d kills you looted"):format(where, n, ob.kills)
          end
          r.right:SetText(table.concat(parts, "  -  "))
          r:Show()
          y = y + 20
        else
          hidden = hidden + 1
        end
      end
    end
    -- items you've seen this boss drop that the Classic data doesn't list
    if ob then
      local inList = {}
      for x = 1, #loot, 2 do inList[loot[x]] = true end
      local extra = {}
      for id, n in pairs(ob.items) do if not inList[id] then extra[#extra + 1] = id end end
      table.sort(extra, function(a, c) return (ob.items[a] or 0) > (ob.items[c] or 0) end)
      for _, id in ipairs(extra) do
        local n = ob.items[id]
        local iname, ilink, iq, _, ireq = GetItemInfo(id)
        local it = ITEMS[id]
        local ok = not it or Usable(id)
        if ok or not j.usable then
          ii = ii + 1; any = true; shownItems = shownItems + 1
          local r = ItemRow(ii, S.list, itemRows)
          r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
          r.id, r.link, r.chance = id, ilink, nil
          r.seen = ("New %s - seen dropping in %d of %d kills you looted"):format(where, n, ob.kills)
          r.icon:SetTexture((GetItemIcon and GetItemIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
          r.icon:SetDesaturated(false); r.icon:SetAlpha(1)
          local c = QCOL[(it and it[4]) or iq or 1] or B.INK
          r.name:SetText((it and it[6]) or iname or ("item " .. id)); r.name:SetTextColor(c[1], c[2], c[3], 1)
          local req = (it and it[3]) or ireq or 0
          local parts = {}
          if it and Kind(it) ~= "" then parts[#parts + 1] = Kind(it) end
          if req > 0 then parts[#parts + 1] = (req > lvl) and ("|cffb01010lvl " .. req .. "|r") or ("lvl " .. req) end
          parts[#parts + 1] = "|cff1a6a1anew  -  seen " .. n .. "/" .. ob.kills .. "|r"
          r.right:SetText(table.concat(parts, "  -  "))
          r:Show()
          y = y + 20
        else
          hidden = hidden + 1
        end
      end
    end
    if not any then
      ii = ii + 1
      local r = ItemRow(ii, S.list, itemRows)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
      r.id, r.link, r.chance, r.seen = nil, nil, nil, nil
      r.icon:SetTexture(nil)
      r.name:SetText(#loot > 0 and "Nothing here your class can use" or "No gear of note"); r.name:SetTextColor(B.INK_FAINT[1], B.INK_FAINT[2], B.INK_FAINT[3])
      r.right:SetText("")
      r:Show()
      y = y + 20
    end
    y = y + 8
  end
  for i = bi + 1, #bossRows do bossRows[i]:Hide() end
  for i = ii + 1, #itemRows do itemRows[i]:Hide() end
  S.sub:SetText(("%d bosses  -  %d pieces of gear%s"):format(#bossList, shownItems, hidden > 0 and ("  (" .. hidden .. " hidden)") or ""))
  S.list:SetHeight(math.max(1, y))
  S.sf:SetVerticalScroll(0); S.sf.Update()
end

local function RenderChronicle(d)
  local B = NS.Book
  local C = L.chron
  C.chapter:SetText("~ " .. d[2] .. " ~")
  C.all.Sync()
  local runs = ShownRuns(d)
  C.sub:SetText(#runs == 0 and "No runs recorded yet" or (#runs .. " run" .. (#runs == 1 and "" or "s") .. " to the final boss"))
  for _, f in ipairs(C.heads) do f:Hide() end
  for _, f in ipairs(C.texts) do f:Hide() end
  C.empty:SetShown(#runs == 0)
  C.empty:SetText("When the final boss of " .. d[2] .. " falls with you there, the run is written into this chronicle: the date and " ..
    "time, who stood with you (name, level and class), the bosses that fell and any gear you looted. A tally of them all appears here.")
  if #runs == 0 then return runs end
  local y, hi, ti = 96, 0, 0
  local function Head(text)
    hi = hi + 1; local f = C.heads[hi]
    if not f then f = C:CreateFontString(nil, "OVERLAY", B.F_HEAD); Ink(f, B.RUBRIC); C.heads[hi] = f end
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", 24, -y); f:SetText(text); f:Show(); y = y + 24
  end
  local function Text(text)
    ti = ti + 1; local f = C.texts[ti]
    if not f then f = C:CreateFontString(nil, "OVERLAY", B.F_BODY); f:SetWidth(B.PAGE_W - 60); f:SetJustifyH("LEFT"); f:SetSpacing(3); Ink(f, B.INK); C.texts[ti] = f end
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", 28, -y); f:SetText(text); f:Show(); y = y + math.max(16, f:GetStringHeight() or 16) + 8
  end
  -- times
  local fastest, total, timed, first, last = nil, 0, 0, nil, nil
  local bossN, lootN, best, mates = {}, 0, {}, {}
  local me = (GetUnitName and GetUnitName("player", false)) or UnitName("player") or "?"
  local meDash = (me:gsub(" ", "-"))   -- (the company list writes "Rain Mon" as "Rain-Mon")
  for _, rec in ipairs(runs) do
    if rec.start and rec.done and rec.done > rec.start then
      local t = rec.done - rec.start; timed = timed + 1; total = total + t
      if not fastest or t < fastest[1] then fastest = { t, rec } end
    end
    local t = rec.done or rec.start
    if t then first = math.min(first or t, t); last = math.max(last or t, t) end
    for _, b in ipairs(rec.bosses or {}) do bossN[b] = (bossN[b] or 0) + 1 end
    for _, link in ipairs(rec.loot or {}) do
      lootN = lootN + 1
      local hex = link:match("|cff(%x%x%x%x%x%x)") or ""
      local q = LINKQ[hex:lower()] or 0
      if q >= 3 then best[#best + 1] = { q, (link:match("|h%[(.-)%]|h") or "item") } end
    end
    for _, m in ipairs(rec.company or {}) do
      local n = m[1]
      if n and n ~= me and n ~= meDash and n:gsub("%-.*$", "") ~= me then mates[n] = (mates[n] or 0) + 1 end
    end
  end
  Head("Your runs")
  local lines = { ("%d run%s to the final boss"):format(#runs, #runs == 1 and "" or "s") }
  if first then lines[#lines + 1] = (first == last) and ("on " .. When(first, "%B %d, %Y")) or ("from " .. When(first, "%B %d, %Y") .. " to " .. When(last, "%B %d, %Y")) end
  Text(table.concat(lines, ", "))
  if timed > 0 then
    Head("Time")
    Text(("Fastest %s (%s)%s"):format(Dur(0, fastest[1]), When(fastest[2].done or fastest[2].start, "%b %d"),
      timed > 1 and ("  -  average " .. Dur(0, total / timed)) or ""))
  end
  Head("Bosses slain")
  local bl = {}
  for _, b in ipairs(d[9]) do if bossN[b[1]] then bl[#bl + 1] = b[1] .. " x" .. bossN[b[1]] end end
  for b, n in pairs(bossN) do local listed = false; for _, x in ipairs(d[9]) do if x[1] == b then listed = true end end; if not listed then bl[#bl + 1] = b .. " x" .. n end end
  Text(#bl > 0 and table.concat(bl, ", ") or "None recorded yet.")
  Head("Spoils")
  table.sort(best, function(a, b) if a[1] ~= b[1] then return a[1] > b[1] end return a[2] < b[2] end)
  local bn = {}
  for i = 1, math.min(6, #best) do local c = QCOL[best[i][1]] or B.INK; bn[#bn + 1] = ("|cff%02x%02x%02x%s|r"):format(c[1] * 255, c[2] * 255, c[3] * 255, best[i][2]) end
  Text(("%d item%s looted"):format(lootN, lootN == 1 and "" or "s") .. (#bn > 0 and (", the best of them: " .. table.concat(bn, ", ")) or ""))
  local ml = {}
  for n, c in pairs(mates) do ml[#ml + 1] = { n, c } end
  if #ml > 0 then
    table.sort(ml, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    Head("Companions")
    local t = {}
    for i = 1, math.min(5, #ml) do t[#t + 1] = ml[i][1] .. (ml[i][2] > 1 and (" (" .. ml[i][2] .. " runs)") or "") end
    Text(table.concat(t, ", "))
  end
  return runs
end

-- the right page with no run chosen: every run, newest first; click one to read it
local function RenderRunList(d, runs)
  local B = NS.Book
  local Dt = R.detail
  for _, f in ipairs(Dt.heads) do f:Hide() end
  for _, f in ipairs(Dt.texts) do f:Hide() end
  for _, r in ipairs(mateRows) do r:Hide() end
  for _, r in ipairs(lootRows) do r:Hide() end
  Dt.back:Hide()
  Dt.title:SetText("The runs")
  -- the run you're on right now (not in the chronicle yet), at the top
  local live = NS.LiveRec and NS.LiveRec()
  local list = runs
  if live and live.live and live.dun == d[2] then
    list = { live }; for _, r in ipairs(runs) do list[#list + 1] = r end
  end
  Dt.sub:SetText(#list > 0 and "Click a run to read it in full" or "")
  local y = 0
  for i, rec in ipairs(list) do
    local r = RunRow(i)
    r.rec = rec
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
    r.when:SetText(rec.live and ("|cff1a6a1aThis run - in progress|r  (since " .. When(rec.start, "%I:%M %p") .. ")") or When(rec.done or rec.start, "%b %d, %Y  -  %I:%M %p"))
    r.num:SetText(rec.live and "now" or ("#" .. (#runs - (i - (#list - #runs)) + 1)))
    local who = (J().allChars and rec.ck) and (rec.ck:match("%.(.+)$") .. "  -  ") or ""
    local nl = #(rec.loot or {})
    r.info:SetText(("%s%d in the company  -  %d boss%s  -  %d spoil%s%s"):format(who, #(rec.company or {}),
      #(rec.bosses or {}), #(rec.bosses or {}) == 1 and "" or "es", nl, nl == 1 and "" or "s",
      (rec.start and rec.done) and ("  -  " .. Dur(rec.start, rec.done)) or ""))
    r.sel:Hide()
    r:Show()
    y = y + 40
  end
  for i = #list + 1, #runRows do runRows[i]:Hide() end
  Dt.empty:SetShown(#list == 0); Dt.empty:SetText("No runs yet.")
  Dt.list:SetHeight(math.max(1, y))
  Dt.sf:SetVerticalScroll(0); Dt.sf.Update()
end

local function RenderRun(d)
  local B = NS.Book
  local Dt = R.detail
  local rec = selRun
  for _, r in ipairs(runRows) do r:Hide() end
  Dt.back:Show()
  for _, f in ipairs(Dt.heads) do f:Hide() end
  for _, f in ipairs(Dt.texts) do f:Hide() end
  if not rec then
    Dt.title:SetText(""); Dt.sub:SetText("")
    for _, r in ipairs(mateRows) do r:Hide() end
    for _, r in ipairs(lootRows) do r:Hide() end
    Dt.empty:SetText("No run to show yet."); Dt.empty:Show()
    Dt.list:SetHeight(1); Dt.sf.Update()
    return
  end
  Dt.empty:Hide()
  Dt.title:SetText(rec.live and "This run - in progress" or When(rec.done or rec.start, "%A, %B %d, %Y"))
  local sub = {}
  if rec.start then sub[#sub + 1] = "Entered " .. When(rec.start, "%I:%M %p") end
  if rec.done then sub[#sub + 1] = (rec.finals and rec.finals[1] or "the final boss") .. " fell at " .. When(rec.done, "%I:%M %p") end
  local dur = Dur(rec.start, rec.done or (rec.live and time()) or nil)
  Dt.sub:SetText(table.concat(sub, "  -  ") .. (dur ~= "" and ("  (" .. dur .. ")") or ""))
  local y, hi, ti = 4, 0, 0
  local function Head(text)
    hi = hi + 1; local f = DetailHead(hi); f:ClearAllPoints(); f:SetPoint("TOPLEFT", 0, -y); f:SetText(text); f:Show(); y = y + 26
  end
  local function Text(text, ink)
    ti = ti + 1; local f = DetailText(ti); f:ClearAllPoints(); f:SetPoint("TOPLEFT", 4, -y); f:SetText(text)
    Ink(f, ink or B.INK); f:Show(); y = y + math.max(16, f:GetStringHeight() or 16) + 6
  end
  -- the company
  local comp = rec.company or {}
  Head("The company")
  local half = (B.PAGE_W - 76) / 2
  for i, m in ipairs(comp) do
    local r = MateRow(i)
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", col * half, -(y + row * 36))
    local tc = CLASS_TC[m[3]]
    if tc then r.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]); r.icon:Show() else r.icon:Hide() end
    r.name:SetText(m[1]); r.name:SetTextColor(ClassInk(m[3]))
    r.info:SetText(("Level %s %s"):format((m[2] and m[2] > 0) and m[2] or "?", ClassName(m[3])))
    r:Show()
  end
  for i = #comp + 1, #mateRows do mateRows[i]:Hide() end
  y = y + math.ceil(#comp / 2) * 36 + 8
  -- bosses slain
  Head("Bosses slain")
  Text(#(rec.bosses or {}) > 0 and table.concat(rec.bosses, ", ") or "-")
  -- spoils
  Head("Your spoils")
  local loot = rec.loot or {}
  if #loot == 0 then Text("Nothing of note came your way this time.", B.INK_SOFT) end
  for i, link in ipairs(loot) do
    local r = ItemRow(i, Dt.list, lootRows)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
    local bare, cnt = link:match("^(.-)x(%d+)$"); bare = bare or link
    r.id, r.link, r.chance = nil, link, nil
    local id = tonumber(bare:match("item:(%d+)"))
    r.icon:SetTexture((id and GetItemIcon and GetItemIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
    r.icon:SetDesaturated(false); r.icon:SetAlpha(1)
    local nm = bare:match("|h%[(.-)%]|h") or "item"
    local hex = bare:match("|cff(%x%x%x%x%x%x)")
    local c = QCOL[hex and LINKQ[hex:lower()] or 0] or B.INK
    r.name:SetText(nm); r.name:SetTextColor(c[1], c[2], c[3], 1)
    local it = id and ITEMS[id]
    r.right:SetText((cnt and ("x" .. cnt .. "  ") or "") .. (it and Kind(it) or ""))
    r:Show()
    y = y + 20
  end
  for i = #loot + 1, #lootRows do lootRows[i]:Hide() end
  -- what each boss dropped, whoever it went to
  local bl = rec.bossLoot or {}
  if #bl > 0 then
    Head("Boss loot")
    local order, by = {}, {}
    for _, e in ipairs(bl) do
      if not by[e[1]] then by[e[1]] = {}; order[#order + 1] = e[1] end
      table.insert(by[e[1]], e[2])
    end
    -- (who won it, from the rolls)
    local wonBy = {}
    for _, e in ipairs(rec.rolls or {}) do if e.winner then wonBy[e.link] = e.winner end end
    for _, b in ipairs(order) do
      local items = {}
      for _, link in ipairs(by[b]) do items[#items + 1] = link .. (wonBy[link] and (" (" .. wonBy[link] .. ")") or "") end
      Text(b .. ":  " .. table.concat(items, ", "))
    end
  end
  -- everyone's rolls: each item, who won it, and who picked Need, Greed or Pass
  local rolls = rec.rolls or {}
  if #rolls > 0 then
    Head("Loot rolls")
    local LABEL = { need = "|cff1a8a1aNeed|r", greed = "|cffb08000Greed|r", de = "|cff8040c0Disenchant|r", pass = "|cff888888Pass|r" }
    for _, e in ipairs(rolls) do
      local wonBy = e.winner and e.picks[e.winner]
      local head = e.link .. "  " .. (e.winner and ("won by " .. e.winner .. (wonBy and wonBy[2] and (" (" .. (wonBy[1] == "need" and "Need" or wonBy[1] == "de" and "Disenchant" or "Greed") .. " " .. wonBy[2] .. ")") or ""))
        or (e.allPass and "everyone passed") or "still rolling")
      Text(head)
      local groups = { need = {}, greed = {}, de = {}, pass = {} }
      for name, pk in pairs(e.picks or {}) do
        local g = groups[pk[1] or "pass"] or groups.pass
        g[#g + 1] = { name, pk[2] }
      end
      local parts = {}
      for _, k in ipairs({ "need", "greed", "de", "pass" }) do
        local g = groups[k]
        if #g > 0 then
          table.sort(g, function(a, b) if (a[2] or -1) ~= (b[2] or -1) then return (a[2] or -1) > (b[2] or -1) end return a[1] < b[1] end)
          local names = {}
          for _, x in ipairs(g) do names[#names + 1] = x[1] .. (x[2] and (" " .. x[2]) or "") end
          parts[#parts + 1] = LABEL[k] .. ": " .. table.concat(names, ", ")
        end
      end
      if #parts > 0 then Text("    " .. table.concat(parts, "   "), B.INK_SOFT) end
    end
  end
  Dt.list:SetHeight(math.max(1, y + 8))
  Dt.sf:SetVerticalScroll(0); Dt.sf.Update()
end

-- a numbered skull on the map (hover: the boss)
local function PlacePin(M, n, order, name, px, py)
  local p = M.pins[n]
  if not p then
    p = CreateFrame("Button", nil, M.clip); p:SetSize(16, 16)
    p.icon = p:CreateTexture(nil, "OVERLAY"); p.icon:SetAllPoints(); p.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
    p.num = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); p.num:SetPoint("LEFT", p, "RIGHT", 1, 0)
    p:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.name, 1, 0.82, 0); GameTooltip:AddLine("Boss " .. self.order .. " in the journal's list", 1, 1, 1); GameTooltip:Show() end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.pins[n] = p
  end
  p.name, p.order = name, order
  p.num:SetText(order)
  p:ClearAllPoints(); p:SetPoint("CENTER", M.clip, "TOPLEFT", px, -py); p:Show()
end
-- where you come in: a green mark with its name beside it ("Entrance", "Entrance (back door)", "Exit")
local function PlaceEntrance(M, n, label, px, py)
  M.ents = M.ents or {}
  local e = M.ents[n]
  if not e then
    e = CreateFrame("Frame", nil, M.clip); e:SetSize(16, 16)
    e.icon = e:CreateTexture(nil, "OVERLAY"); e.icon:SetAllPoints(); e.icon:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    e.t = e:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); e.t:SetPoint("LEFT", e, "RIGHT", 2, 0); e.t:SetTextColor(0.1, 0.45, 0.1)
    M.ents[n] = e
  end
  e.t:SetText(label)
  e:ClearAllPoints(); e:SetPoint("CENTER", M.clip, "TOPLEFT", px, -py); e:Show()
end
-- drawn maps: how far in each is zoomed, and which part is in view (u, v: the top-left corner, 0-1 across the map)
local dzoom = {}
function NS.DrawnState()
  local s = L.map and L.map.dmap
  if not s then return nil end
  local st = dzoom[s.key]
  if not st then st = { z = 1, u = 0, v = 0 }; dzoom[s.key] = st end
  return st
end
function NS.DrawnLayout()
  local M = L.map
  local s, st = M and M.dmap, NS.DrawnState()
  if not (s and st) then return end
  local span = 1 / st.z
  st.u = math.max(0, math.min(1 - span, st.u)); st.v = math.max(0, math.min(1 - span, st.v))
  M.drawn:SetTexCoord(st.u, st.u + span, st.v, st.v + span)
  local side = s.side
  for n, b in ipairs(s.dm[2]) do PlacePin(M, n, b[1], b[2], (b[3] - st.u) * st.z * side, (b[4] - st.v) * st.z * side) end
  for n, e in ipairs(s.dm[3] or {}) do PlaceEntrance(M, n, e[1], (e[2] - st.u) * st.z * side, (e[3] - st.v) * st.z * side) end
  NS.DrawnYou()
  M.zoomBar.t:SetText(st.z > 1 and (("%d%%  -  drag to move"):format(math.floor(st.z * 100 + 0.5))) or "mouse wheel to zoom")
  M.zoomBar:Show()
end
-- you, on a drawn map: the game's position of you (when it gives one inside the dungeon) through the map's own
-- world -> map transform (dm[4] = { A, B, C, D }: across = A * y + B, down = C * x + D)
function NS.DrawnYou()
  local M = L.map
  local s, st = M and M.dmap, NS.DrawnState()
  local xf = s and s.dm[4]
  if not (s and st and xf and UnitPosition) then if M and M.you then M.you:Hide() end return end
  local inst = select(8, GetInstanceInfo())
  local a, b, z = UnitPosition("player")
  if not (a and b) or (s.inst and s.inst > 0 and inst ~= s.inst) then M.you:Hide() return end
  local zr = s.dm.zr     -- a floor drawn for one height only: hide "you" when you're on another floor
  if zr and z and (z < zr[1] or z > zr[2]) then M.you:Hide() return end
  local fx, fy
  if #xf == 6 then       -- (a map drawn turned a little: the full transform)
    fx, fy = xf[1] * a + xf[2] * b + xf[3], xf[4] * a + xf[5] * b + xf[6]
    if fx < 0 or fx > 1 or fy < 0 or fy > 1 then fx, fy = xf[1] * b + xf[2] * a + xf[3], xf[4] * b + xf[5] * a + xf[6] end
  else
    fx, fy = xf[1] * b + xf[2], xf[3] * a + xf[4]
    if fx < 0 or fx > 1 or fy < 0 or fy > 1 then fx, fy = xf[1] * a + xf[2], xf[3] * b + xf[4] end   -- (the other axis order)
  end
  if fx < 0 or fx > 1 or fy < 0 or fy > 1 then M.you:Hide() return end
  M.you:ClearAllPoints(); M.you:SetPoint("CENTER", M.clip, "TOPLEFT", (fx - st.u) * st.z * s.side, -(fy - st.v) * st.z * s.side)
  if GetPlayerFacing and M.you.SetRotation then local f = GetPlayerFacing(); if f then M.you:SetRotation(f) end end
  M.you:Show()
end
do  -- keep "you" moving while the drawn map is open
  local tick, acc = CreateFrame("Frame"), 0
  tick:SetScript("OnUpdate", function(_, e)
    acc = acc + e
    if acc < 0.1 then return end
    acc = 0
    local M = L and L.map
    if M and M.dmap and M.drawn:IsShown() and M:IsVisible() then NS.DrawnYou() end
  end)
end
-- delta > 0 in, < 0 out, 0 back to the whole map; cx, cy: the point to keep still (0-1 across the view)
function NS.DrawnZoom(delta, cx, cy)
  local st = NS.DrawnState()
  if not st then return end
  if delta == 0 then st.z, st.u, st.v = 1, 0, 0
  else
    cx, cy = cx or 0.5, cy or 0.5
    local px, py = st.u + cx / st.z, st.v + cy / st.z
    st.z = math.max(1, math.min(6, st.z * (delta > 0 and 1.5 or 1 / 1.5)))
    st.u, st.v = px - cx / st.z, py - cy / st.z
  end
  NS.DrawnLayout()
end
NS.TAB_W = 96
local function RenderMap(d)
  local M, B = L.map, NS.Book
  M.chapter:SetText("~ " .. d[2] .. " ~")
  local list = MapsFor(d)
  for _, t in ipairs(M.tiles) do t:Hide() end
  for _, f in ipairs(M.floors) do f:Hide() end
  M.you:Hide(); M.drawn:Hide(); M.dmap = nil; M.zoomBar:Hide()
  for _, e in ipairs(M.ents or {}) do e:Hide() end
  for _, p in ipairs(M.pins) do p:Hide() end
  -- WoW Forever's new dungeons: the boss spots from Wowhead name the game's own map they're on - when the map couldn't be
  -- found by the dungeon's name, those maps are the ones to draw
  local fs = _G.PintsJournalForeverSpots and _G.PintsJournalForeverSpots[d[2]]
  if #list == 0 and fs and C_Map and C_Map.GetMapInfo and C_Map.GetMapArtLayers then
    local seen = {}
    list = {}
    for _, sp in ipairs(fs) do
      local id = sp[3]
      if id and not seen[id] then
        seen[id] = true
        local ok, info = pcall(C_Map.GetMapInfo, id)
        local okL, layers = pcall(C_Map.GetMapArtLayers, id)
        -- (only a map of the dungeon itself - not the zone outside it, which is all some of them are on)
        local DUNGEON = (Enum and Enum.UIMapType and Enum.UIMapType.Dungeon) or 4
        local MICRO = (Enum and Enum.UIMapType and Enum.UIMapType.Micro) or 5
        if ok and info and (info.mapType == DUNGEON or info.mapType == MICRO) and okL and layers and layers[1] then
          list[#list + 1] = { id = id, name = info.name, floor = info.name }
        end
      end
    end
  end
  if #list == 0 then
    M.sub:SetText(d[3] .. "  -  levels " .. d[4] .. "-" .. d[5])
    M.clip:Hide(); M.edge:Hide()
    M.empty:SetText("The game has no map of this dungeon" .. ((d[1] or 0) < 0 and " yet (new in WoW Forever - it appears here once the game has one)." or "."))
    M.empty:Show()
    local dm = _G.PintsJournalDrawnMaps and _G.PintsJournalDrawnMaps[d[2]]
    if dm then
      -- a drawn sketch of the halls (from where every creature and object stands), with the bosses on it
      M.empty:Hide()
      -- a dungeon drawn floor by floor: { floors = { { texture, name, pins, entrances, transform }, ... } }
      local cur, key, fname = dm, d[2], nil
      if dm.floors then
        local fl = dm.floors
        local fi = math.min(mapFloor[jIdx] or dm.start or 1, #fl)
        local F = fl[fi]
        cur, key, fname = { F[1], F[3] or {}, F[4] or {}, F[5], zr = F[6] }, d[2] .. "#" .. fi, F[2]
        -- floor tabs down the left side of the map
        for i, f in ipairs(fl) do
          local bt = M.floors[i]
          if not bt then
            bt = CreateFrame("Button", nil, M)
            bt.bg = bt:CreateTexture(nil, "BACKGROUND"); bt.bg:SetAllPoints()
            bt.edge = bt:CreateTexture(nil, "BORDER"); bt.edge:SetPoint("TOPRIGHT"); bt.edge:SetPoint("BOTTOMRIGHT"); bt.edge:SetWidth(3)
            bt.t = bt:CreateFontString(nil, "OVERLAY", B.F_SMALL); bt.t:SetPoint("LEFT", 6, 0); bt.t:SetPoint("RIGHT", -6, 0)
            bt.t:SetJustifyH("LEFT"); bt.t:SetWordWrap(true)
            bt:SetScript("OnClick", function(self) mapFloor[jIdx] = self.i; NS.RenderJournal() end)
            bt:SetScript("OnEnter", function(self) self.t:SetAlpha(0.7) end); bt:SetScript("OnLeave", function(self) self.t:SetAlpha(1) end)
            M.floors[i] = bt
          end
          bt.i = i
          local sel = (i == fi)
          bt.bg:SetColorTexture(sel and 0.50 or 0.36, sel and 0.16 or 0.24, sel and 0.10 or 0.12, sel and 0.40 or 0.16)
          bt.edge:SetColorTexture(0.55, 0.10, 0.06, sel and 0.9 or 0)
          bt.t:SetText((sel and "|cff8a1010" or "|cff5a4020") .. f[2] .. "|r")
          bt:SetSize(NS.TAB_W, 30)
          bt:ClearAllPoints(); bt:SetPoint("TOPLEFT", M, "TOPLEFT", 20, -80 - (i - 1) * 33); bt:Show()
        end
      end
      M.sub:SetText(fname and (d[3] .. "  -  drawn map, floor: " .. fname) or (d[3] .. "  -  levels " .. d[4] .. "-" .. d[5] .. "  -  drawn map (not the game's), north is up"))
      local top, tabs = 80, dm.floors and (NS.TAB_W + 8) or 0
      local side = math.min(B.PAGE_W - 48 - tabs, B.PAGE_H - top - 30)
      M.clip:ClearAllPoints()
      if tabs > 0 then M.clip:SetPoint("TOPLEFT", M, "TOPLEFT", 20 + tabs, -top) else M.clip:SetPoint("TOP", M, "TOP", 0, -top) end
      M.clip:SetSize(side, side); M.clip:Show(); M.edge:Show()
      M.drawn:SetTexture("Interface\\AddOns\\PintsDungeonJournal\\Maps\\" .. cur[1]); M.drawn:Show()
      for _, p in ipairs(M.pins) do p:Hide() end
      for _, e in ipairs(M.ents or {}) do e:Hide() end
      M.dmap = { dm = cur, side = side, key = key, inst = d[1] }
      M.zoomBar:ClearAllPoints(); M.zoomBar:SetPoint("TOPRIGHT", M.clip, "BOTTOMRIGHT", 0, -4)
      NS.DrawnLayout()
    end
    return
  end
  M.empty:Hide()
  local fi = math.min(mapFloor[jIdx] or 1, #list)
  local e = list[fi]
  M.sub:SetText(#list > 1 and ("Floor %d of %d: %s"):format(fi, #list, e.floor or "") or (e.floor or d[2]))
  -- floor buttons (when there's more than one)
  local x = 24
  for i, f in ipairs(list) do
    local b = M.floors[i]
    if not b then
      b = CreateFrame("Button", nil, M); b:SetHeight(18)
      b.t = b:CreateFontString(nil, "OVERLAY", B.F_SMALL); b.t:SetPoint("LEFT")
      b:SetScript("OnClick", function(self) mapFloor[jIdx] = self.i; NS.RenderJournal() end)
      b:SetScript("OnEnter", function(self) self.t:SetAlpha(0.7) end); b:SetScript("OnLeave", function(self) self.t:SetAlpha(1) end)
      M.floors[i] = b
    end
    b.i = i
    if b.bg then b.bg:SetColorTexture(0, 0, 0, 0); b.edge:SetColorTexture(0, 0, 0, 0); b:SetHeight(18) end   -- (a drawn map's tab, reused)
    b.t:SetText((i == fi and "|cff8a1010" or "|cff5a4020") .. (f.floor or ("Floor " .. i)) .. "|r")
    b:SetWidth(b.t:GetStringWidth() + 10)
    if #list > 1 then b:ClearAllPoints(); b:SetPoint("TOPLEFT", M, "TOPLEFT", x, -76); b:Show(); x = x + b:GetWidth() + 4 end
  end
  -- the picture, as big as fits on the page
  local layers = C_Map.GetMapArtLayers(e.id)
  local ly = layers and layers[1]
  local okT, tex = pcall(C_Map.GetMapArtLayerTextures, e.id, 1)
  if not (ly and okT and tex) then M.clip:Hide(); M.edge:Hide(); M.empty:SetText("The game wouldn't draw this map."); M.empty:Show(); return end
  local top = (#list > 1) and 100 or 80
  local maxW, maxH = B.PAGE_W - 48, B.PAGE_H - top - 30
  local s = math.min(maxW / ly.layerWidth, maxH / ly.layerHeight)
  local w, h = ly.layerWidth * s, ly.layerHeight * s
  M.clip:ClearAllPoints(); M.clip:SetPoint("TOP", M, "TOP", 0, -top); M.clip:SetSize(w, h); M.clip:Show(); M.edge:Show()
  local cols = math.ceil(ly.layerWidth / ly.tileWidth)
  local tw, th = ly.tileWidth * s, ly.tileHeight * s
  for i, file in ipairs(tex) do
    local t = M.tiles[i]
    if not t then t = M.clip:CreateTexture(nil, "ARTWORK"); M.tiles[i] = t end
    local r, c = math.floor((i - 1) / cols), (i - 1) % cols
    t:SetTexture(file); t:SetSize(tw, th); t:ClearAllPoints(); t:SetPoint("TOPLEFT", M.clip, "TOPLEFT", c * tw, -r * th); t:Show()
  end
  -- the bosses: a numbered skull at each one's spot (on every floor its spot falls inside - floors that sit over each
  -- other can't be told apart from a position alone)
  local spots = _G.PintsJournalBossSpots and _G.PintsJournalBossSpots[d[2]]
  local inst = spots and spots[1]
  if inst and type(inst) == "number" and inst > 0 then
    local n = 0
    for i = 2, #spots do
      local sp = spots[i]
      local bx, by = MapPos(inst, sp[3], sp[4], e.id)
      if bx then
        n = n + 1
        local p = M.pins[n]
        if not p then
          p = CreateFrame("Button", nil, M.clip); p:SetSize(16, 16)
          p.icon = p:CreateTexture(nil, "OVERLAY"); p.icon:SetAllPoints(); p.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
          p.num = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); p.num:SetPoint("LEFT", p, "RIGHT", 1, 0)
          p:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.name, 1, 0.82, 0); GameTooltip:AddLine("Boss " .. self.order .. " in the journal's list", 1, 1, 1); GameTooltip:Show() end)
          p:SetScript("OnLeave", function() GameTooltip:Hide() end)
          M.pins[n] = p
        end
        p.name, p.order = sp[2], sp[1]
        p.num:SetText(sp[1])
        p:ClearAllPoints(); p:SetPoint("CENTER", M.clip, "TOPLEFT", bx * w, -by * h); p:Show()
      end
    end
  end
  -- WoW Forever's new dungeons: boss spots from Wowhead's WoW Forever NPC pages, as map % on the game's own map
  if fs then
    local n = 0
    for _, p in ipairs(M.pins) do if p:IsShown() then n = n + 1 end end
    for _, sp in ipairs(fs) do
      if sp[3] == e.id then n = n + 1; PlacePin(M, n, sp[1], sp[2], sp[4] / 100 * w, sp[5] / 100 * h) end
    end
  end
  -- the way in (and out), on the game's own map
  local ents = _G.PintsJournalEntrances and _G.PintsJournalEntrances[d[2]]
  local einst = (type(inst) == "number" and inst) or d[1]
  if ents and einst and einst > 0 then
    local n = 0
    for _, en in ipairs(ents) do
      local ex, ey = MapPos(einst, en[2], en[3], e.id)
      if ex then n = n + 1; PlaceEntrance(M, n, en[1], ex * w, ey * h) end
    end
  end
  -- you, when you're on this floor
  if C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") == e.id and C_Map.GetPlayerMapPosition then
    local okP, pos = pcall(C_Map.GetPlayerMapPosition, e.id, "player")
    if okP and pos then
      local px, py = pos:GetXY()
      if type(px) == "number" and not (type(issecretvalue) == "function" and issecretvalue(px)) then
        M.you:ClearAllPoints(); M.you:SetPoint("CENTER", M.clip, "TOPLEFT", px * w, -py * h); M.you:Show()
      end
    end
  end
end
-- the Map button: the dungeon's map on the left page, its bosses and spoils still on the right
function NS.JournalMap()
  if jPage == 3 then jPage = 1 else jPage = 3 end
  selRun = nil; Turn(1)
end

-- the book's bottom bar: pick a dungeon, and flip between the lore and the chronicle of runs
function NS.JournalPick(owner)
  local items = { { text = "Dungeons", header = true } }
  for i, d in ipairs(DUN) do if d[6] == 0 then items[#items + 1] = { text = d[2], right = d[4] .. "-" .. d[5], value = i } end end
  local anyHidden, raids = false, {}
  for i, d in ipairs(DUN) do
    if d[6] == 1 then
      if Hidden(d) then anyHidden = true else raids[#raids + 1] = { text = d[2] .. ((type(issecretvalue) == "function" and not FOREVER_OPEN[d[2]]) and "  |cff909090(not open on Forever)|r" or ""), right = "60", value = i } end
    end
  end
  if #raids > 0 then items[#items + 1] = { text = "Raids", header = true }; for _, r in ipairs(raids) do items[#items + 1] = r end end
  -- (WoW Forever: raids not open there yet - shown on request)
  local x = db()
  if anyHidden or (type(issecretvalue) == "function" and x and x.showUnconfirmed) then
    items[#items + 1] = { text = "|cff909090" .. ((x and x.showUnconfirmed) and "Hide" or "Show") .. " raids not open on Forever|r", value = -1 }
  end
  if NS.ShowMenu then
    NS.ShowMenu(owner, items, function(v)
      if not v then return end
      if v == -1 then local x = db(); if x then x.showUnconfirmed = not x.showUnconfirmed end; if DUN[jIdx or 1] and Hidden(DUN[jIdx or 1]) then jIdx = DefaultDungeon() end; Turn(1); return end
      local dir = (v >= (jIdx or 1)) and 1 or -1
      jIdx, jPage, selRun = v, 1, nil; Turn(dir)
    end)
  end
end
function NS.JournalFlip()
  if jPage == 2 then jPage, selRun = 1, nil; Turn(-1) else jPage, selRun = 2, nil; Turn(1) end
end

function NS.ShowJournalPages(on)
  if on and not L then BuildPages() end
  if L then L:SetShown(on); R:SetShown(on) end
end

---------------------------------------------------------------- the dungeon's quests (from Pint's Quest Book's quest data)
-- which of the game's zone numbers each dungeon's quests are filed under
local QUEST_AREA = {
  ["Ragefire Chasm"] = { 2437 }, ["Wailing Caverns"] = { 718 }, ["The Deadmines"] = { 1581 }, ["Shadowfang Keep"] = { 209 },
  ["Blackfathom Deeps"] = { 719 }, ["The Stockade"] = { 717 }, ["Gnomeregan"] = { 721 }, ["Razorfen Kraul"] = { 491 },
  ["Scarlet Monastery"] = { 796 }, ["Razorfen Downs"] = { 722 }, ["Uldaman"] = { 1337 }, ["Zul'Farrak"] = { 1176 },
  ["Maraudon"] = { 2100 }, ["Sunken Temple"] = { 1477, 1417 }, ["Blackrock Depths"] = { 1584 }, ["Blackrock Spire"] = { 1583 },
  ["Dire Maul"] = { 2557 }, ["Scholomance"] = { 2057 }, ["Stratholme"] = { 2017 }, ["Zul'Gurub"] = { 1977 },
  ["Onyxia's Lair"] = { 2159 }, ["Molten Core"] = { 2717 }, ["Blackwing Lair"] = { 2677 }, ["Ruins of Ahn'Qiraj"] = { 3429 },
  ["Temple of Ahn'Qiraj"] = { 3428 }, ["Naxxramas"] = { 3456 }, ["Ruins of Lordaeron"] = { 16611 }, ["City of Dalaran"] = { 16544, 16560 },
  ["Hall of Thanes"] = { 16919 }, ["Excavation Site: Wetlands"] = { 16732 }, ["The Drowned City"] = { 16550 },
  ["Krol'dok Stronghold"] = { 16842 }, ["Alcaz Prison"] = { 16620 }, ["Blackmaw Hold"] = { 16554 }, ["Shaper's Terrace"] = { 16667 },
}
local function QuestAreas(d)
  local n = d[2]
  local key = n:match("^Scarlet Monastery") and "Scarlet Monastery" or n:match("Blackrock Spire") and "Blackrock Spire"
    or n:match("^Dire Maul") and "Dire Maul" or n:match("^Stratholme") and "Stratholme" or n
  local set = {}
  for _, a in ipairs(QUEST_AREA[key] or {}) do set[a] = true end
  return set
end
local function QDone(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false end
local function QOn(id)
  if C_QuestLog and C_QuestLog.IsOnQuest then local ok, r = pcall(C_QuestLog.IsOnQuest, id); if ok then return r and true or false end end
  return GetQuestLogIndexByID and (GetQuestLogIndexByID(id) or 0) > 0 or false
end
local function QuestRow(i)
  local r = questRows[i]; if r then return r end
  local B = NS.Book
  r = CreateFrame("Button", nil, R.quests.list); r:SetSize(B.PAGE_W - 76, 22)
  local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(0.45, 0.30, 0.10, 0.12)
  r.line = r:CreateTexture(nil, "ARTWORK"); r.line:SetWidth(3); r.line:SetColorTexture(B.GOLD[1], B.GOLD[2], B.GOLD[3], 0.95)
  r.ring = r:CreateTexture(nil, "OVERLAY", nil, 0); r.ring:SetSize(20, 20); r.ring:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
  r.ring:SetVertexColor(B.GOLD[1], B.GOLD[2], B.GOLD[3], 1); r.ring:SetPoint("CENTER", r, "LEFT", 12, 0)
  r.badge = r:CreateTexture(nil, "OVERLAY", nil, 1); r.badge:SetSize(17, 17); r.badge:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
  r.badge:SetPoint("CENTER", r, "LEFT", 12, 0)
  r.n = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.n:SetPoint("CENTER", r.badge, "CENTER")
  r.title = r:CreateFontString(nil, "OVERLAY", B.F_BODY); r.title:SetPoint("LEFT", 28, 0); r.title:SetJustifyH("LEFT"); r.title:SetWordWrap(false)
  r.right = r:CreateFontString(nil, "OVERLAY", B.F_SMALL); r.right:SetPoint("RIGHT", -2, 0); Ink(r.right, B.INK_SOFT)
  r.title:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
  r:SetScript("OnEnter", function(self)
    local D = _G.PintsQuestData
    local q = D and self.id and D.quests[self.id]; if not q then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(q[1], 1, 0.82, 0)
    GameTooltip:AddLine(("Level %d  (from level %d)"):format(q[2] or 0, q[3] or 0), 1, 1, 1)
    local who = q.from or (q[13] and q[13] > 0 and D.names[q[13]])
    local to = q.to or (q[14] and q[14] > 0 and D.names[q[14]])
    if who then GameTooltip:AddLine("From: " .. who, 0.8, 0.8, 0.8) end
    if to and to ~= who then GameTooltip:AddLine("Hand in to: " .. to, 0.8, 0.8, 0.8) end
    if self.step then GameTooltip:AddLine(("Step %d of %d in this chain"):format(self.step, self.of), 0.85, 0.66, 0.26) end
    if q[15] and q[15] ~= "" then GameTooltip:AddLine(" "); GameTooltip:AddLine(q[15], 1, 1, 1, true) end
    GameTooltip:AddLine("Click: open it in Pint's Quest Book", 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    local QB = _G.PintsQuestBook
    if QB and QB.OpenQuest and self.id then QB.OpenQuest(self.id) elseif QB and QB.Toggle then QB.Toggle() end
  end)
  questRows[i] = r
  return r
end
local function RenderQuests(d)
  local B = NS.Book
  local P = R.quests
  local D = _G.PintsQuestData
  for _, r in ipairs(questRows) do r:Hide() end
  if not D then
    P.sub:SetText(""); P.empty:SetText("The quests come from Pint's Quest Book - turn it on to see this dungeon's quests and their chains here."); P.empty:Show()
    P.list:SetHeight(1); return
  end
  local areas = QuestAreas(d)
  local fac = (UnitFactionGroup("player") == "Horde") and 1 or 2
  local _, _, classID = UnitClass("player")
  local cbit = classID and 2 ^ (classID - 1) or 0
  local function ok(id)
    local q = D.quests[id]
    if not q or q.notHere then return false end
    if q[5] ~= 0 and q[5] ~= fac then return false end
    if (q[6] or 0) ~= 0 and cbit > 0 and math.floor(q[6] / cbit) % 2 == 0 then return false end
    return true
  end
  -- quests filed under this dungeon, and every step of the chains they belong to
  local mine, roots, rootSet = {}, {}, {}
  for id, q in pairs(D.quests) do if areas[q[4]] and ok(id) then mine[id] = true end end
  local kids = {}
  for id, q in pairs(D.quests) do
    local p = q[7] or 0
    if p > 0 and ok(id) and ok(p) then kids[p] = kids[p] or {}; table.insert(kids[p], id) end
  end
  for _, l in pairs(kids) do table.sort(l, function(a, c) return (D.quests[a][2] or 0) < (D.quests[c][2] or 0) end) end
  for id in pairs(mine) do
    local r, seen = id, {}
    while true do
      local p = D.quests[r][7] or 0
      if p == 0 or not ok(p) or seen[p] then break end
      seen[r] = true; r = p
    end
    if not rootSet[r] then rootSet[r] = true; roots[#roots + 1] = r end
  end
  local chains = {}
  for _, r in ipairs(roots) do
    local steps, lv = {}, 99
    local function walk(id, depth)
      steps[#steps + 1] = { id = id, depth = depth }
      if mine[id] then lv = math.min(lv, D.quests[id][2] or 99) end
      for _, c in ipairs(kids[id] or {}) do walk(c, depth + 1) end
    end
    walk(r, 1)
    chains[#chains + 1] = { steps = steps, lv = lv }
  end
  table.sort(chains, function(a, c) if a.lv ~= c.lv then return a.lv < c.lv end return D.quests[a.steps[1].id][1] < D.quests[c.steps[1].id][1] end)
  local y, i, nq, ndone = 0, 0, 0, 0
  local plvl = UnitLevel("player") or 1
  for _, ch in ipairs(chains) do
    local single = #ch.steps == 1
    local maxDepth = 0
    for _, st in ipairs(ch.steps) do maxDepth = math.max(maxDepth, st.depth) end
    for k, st in ipairs(ch.steps) do
      i = i + 1
      local r = QuestRow(i)
      local q = D.quests[st.id]
      r.id, r.step, r.of = st.id, (not single) and st.depth or nil, maxDepth
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
      local done, on = QDone(st.id), QOn(st.id)
      if mine[st.id] then nq = nq + 1; if done then ndone = ndone + 1 end end
      -- the step disc: green when done, gold (with a ring) when you're on it, dark ink when still ahead
      if done then r.badge:SetVertexColor(0.18, 0.48, 0.18, 1)
      elseif on then r.badge:SetVertexColor(B.GOLD[1], B.GOLD[2], B.GOLD[3], 1)
      else r.badge:SetVertexColor(0.30, 0.22, 0.12, 1) end
      r.ring:SetShown(on and not done)
      r.n:SetText(single and "!" or st.depth)
      if on and not done then r.n:SetTextColor(0.15, 0.08, 0) else r.n:SetTextColor(1, 0.95, 0.85) end
      -- the gold line joining the steps (top half on the first, bottom half on the last)
      r.line:ClearAllPoints()
      r.line:SetPoint("TOP", r, "TOPLEFT", 12, (k == 1) and -11 or 0)
      r.line:SetPoint("BOTTOM", r, "BOTTOMLEFT", 12, (k == #ch.steps) and 11 or 0)
      r.line:SetShown(not single)
      local col = done and B.INK_FAINT or (mine[st.id] and B.INK or B.INK_SOFT)
      local lvc = (q[2] or 0) > plvl + 4 and "|cffb01010" or (q[2] or 0) > plvl + 2 and "|cffc06010" or ((q[2] or 0) < plvl - 7 and "|cff7a7a7a" or "|cff1a6a1a")
      r.title:SetText(lvc .. "[" .. ((q[2] or 0) > 0 and q[2] or "?") .. "]|r " .. ("|cff%02x%02x%02x"):format(col[1] * 255, col[2] * 255, col[3] * 255) .. q[1] .. "|r")
      local where = mine[st.id] and "" or "leads in"
      local stt = done and "|cff1a6a1adone|r" or on and "|cffa06a10in your log|r" or ((q[3] or 0) > plvl and ("|cffb01010from level " .. q[3] .. "|r") or "")
      r.right:SetText((stt ~= "" and where ~= "") and (stt .. "  -  " .. where) or (stt ~= "" and stt or where))
      r:Show()
      y = y + 22
    end
    y = y + 10
  end
  P.sub:SetText(nq > 0 and ("%d quests here  -  %d done  -  %d chain%s"):format(nq, ndone, #chains, #chains == 1 and "" or "s") or "")
  P.empty:SetText("No quests are known for this dungeon yet."); P.empty:SetShown(nq == 0)
  P.list:SetHeight(math.max(1, y))
  P.sf:SetVerticalScroll(0); P.sf.Update()
end

function NS.RenderJournal()
  if not JD or #DUN == 0 then return end
  if not L then BuildPages() end
  if not J() then return end
  BuildCanUse()
  if not jIdx then jIdx = DefaultDungeon() end
  jPage = jPage or 1
  local d = DUN[jIdx]
  local w = NS.Win()
  local two = (jPage == 2)
  local three = (jPage == 3)
  if w and w.jFlip then w.jFlip:SetText(two and "Lore & spoils" or "Chronicle of runs") end
  if w and w.jMap then w.jMap:SetText(three and "Lore" or "Map") end
  L.tale:SetShown(not two and not three); R.spoils:SetShown(not two and not showQuests); R.quests:SetShown(not two and showQuests and true or false)
  L.chron:SetShown(two); R.detail:SetShown(two)
  L.map:SetShown(three)
  if w and w.pageL then
    w.pageL:SetText("~ " .. (jIdx * 4 - (two and 1 or 3)) .. " ~"); w.pageR:SetText("~ " .. (jIdx * 4 - (two and 0 or 2)) .. " ~")
  end
  if two then
    local runs = RenderChronicle(d)
    local found = false
    for _, r in ipairs(runs) do if r == selRun then found = true end end
    -- (the run in progress: rebuilt each time, so it shows the latest)
    if selRun and selRun.live then
      local live = NS.LiveRec and NS.LiveRec()
      if live and live.dun == d[2] then selRun = live; found = true end
    end
    if not found then selRun = nil end
    if selRun then RenderRun(d) else RenderRunList(d, runs) end
  elseif three then
    RenderMap(d)
    if showQuests then RenderQuests(d) else RenderSpoils(d) end
  else
    RenderTale(d)
    if showQuests then RenderQuests(d) else RenderSpoils(d) end
  end
end

local pending
function NS.JournalRefresh()
  if pending then return end
  pending = true
  C_Timer.After(0.3, function()
    pending = false
    if L and L:IsVisible() then NS.RenderJournal() end
  end)
end
-- open the journal at a dungeon (the map's dungeon icons)
function NS.JournalOpenTo(idx)
  local QB = _G.PintsDungeonJournal
  if QB and QB.OpenBook then QB.OpenBook("journal") end
  jIdx, jPage, selRun = idx, 1, nil
  if NS.RenderJournal then NS.RenderJournal() end
end
-- /dj run: the journal open at the run you're on
function NS.JournalOpenRun()
  local live = NS.LiveRec and NS.LiveRec()
  local QB = _G.PintsDungeonJournal
  if not live then Say("you're not on a dungeon run right now."); return end
  if QB and QB.OpenBook then QB.OpenBook("journal") end
  for i, d in ipairs(DUN) do if d[2] == live.dun then jIdx = i end end
  jPage, selRun = 2, live
  if NS.RenderJournal then NS.RenderJournal() end
end
-- open straight to a dungeon (used by /qb journal while inside one)
function NS.JournalOpenHere()
  if DungeonHere() then jIdx, jPage, selRun = DefaultDungeon(), 1, nil end
end
