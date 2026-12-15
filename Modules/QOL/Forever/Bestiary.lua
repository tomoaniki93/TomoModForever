-- =====================================================================
-- Modules/QOL/Forever/Bestiary.lua -- bestiary: the monsters you killed
-- (1.4.5)
--
-- Like the hunting log of FFXIV: every monster you (or your group) kill
-- is counted, per character, by name and by zone. The codex shows it in
-- its Bestiary tab (DungeonCodex.lua); this file only counts.
--
-- What WoW: Forever lets an addon see, and so how a kill is known:
--   * the combat log is closed (COMBAT_LOG_EVENT_UNFILTERED is refused):
--     deaths are read on the units the client gives a token to: target,
--     focus, mouseover and the nameplates. UNIT_HEALTH then UnitIsDead,
--     and a last look when a nameplate goes away.
--   * health and GUIDs can be secret (GUIDs in instances): nothing secret
--     is read or compared. A mob is known by its GUID when readable, by
--     its nameplate token otherwise (as in DotKill.lua).
--   * a kill counts only for a mob you fought: on your threat table (or
--     your pet's, a party member's), targeting you or your group, hit by
--     your spells, auto attack or auto shot, or your target in combat.
--     A mob tapped by someone outside your group never counts; one killed
--     by guards neither (nobody fought it).
--   * name, level, classification and creature type are read while the
--     mob is alive (often out of combat, when nothing is secret), so a
--     kill inside an instance keeps them.
-- Critters, pets and totems are left out.
--   * inside an instance most of that is secret (names, GUIDs, often the
--     state of the unit): the units see nothing there. The hostile death
--     lines of the chat (CHAT_MSG_COMBAT_HOSTILE_DEATH: "X dies.", "You
--     have slain X!") count instead, by name: an instance is your group's
--     alone, so a death there is your group's. Level, type and rank come
--     from the last time the name was readable, the boss flag from the
--     boss names (see Bosses). Once such a line was read, the units stop
--     counting in instances, so a kill is never counted twice.
--   /codex bestiaire sonde: what the client lets the addon read on your
--   target (readable, secret or nothing), to see what a place hides.
--
-- Data, account wide since 1.4.5 so the alts share one bestiary view:
-- TomoModForeverAltsDB.bestiary[character] (the full-name key of
-- AltItems.lua, as for the items of your alts), one record per character:
--   { v, total, first, class, level, rules, seen,
--     mobs = { [name] = { n, f, l, lo, hi, boss, c, t, id, z = { [zone] = n } } },
--     zones = { [zone] = { n, i } } }
--   n count, f / l first and last kill (time()), lo / hi level range, boss
--   (level "??", or a dungeon boss: see Bosses below), c classification
--   (elite, rare, rareelite, worldboss),
--   t creature type (client language), id NPC ID when known, i instance.
--
-- Each character counts its own kills (and earns its own ranks). The codex
-- shows either the character played or all your characters added up
-- (dungeonCodex.bestiaryScope "me" | "all"); with "all", only the
-- characters of the same ruleset when altItems.sameRules is on, as for
-- the items. Older per-character data (TomoModForeverCharDB.bestiary,
-- 1.4.5 test builds) moves there at the first kill or look. Forgetting a
-- character in AltItems forgets its bestiary too.
--
-- Ranks per species: Hunter at 10 kills, Tracker at 50, Master hunter at
-- 100. Reaching one gives a notification (Toasts.lua) when allowed
-- (dungeonCodex.bestiaryToasts).
--
-- /codex bestiaire debug: one chat line per kill seen, counted or not,
-- and why. /codex bestiaire reset: forget this character's bestiary.
-- =====================================================================

TomoMod_Bestiary = TomoMod_Bestiary or {}
local B = TomoMod_Bestiary

local PREFIX = "|cffffd100TomoModForever|r "
local ICON   = "Interface\\Icons\\Ability_Tracking"
local GOLD   = { 0.788, 0.635, 0.322 }

local IS_FR = GetLocale() == "frFR"
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end

-- Ranks of a species, by kills.
B.RANKS = {
    { n = 10,  fr = "Chasseur",        en = "Hunter" },
    { n = 50,  fr = "Traqueur",        en = "Tracker" },
    { n = 100, fr = "Maître chasseur", en = "Master hunter" },
}

--- Rank reached with n kills: index (0 = none) and the rank.
function B.Rank(n)
    local idx = 0
    for i, r in ipairs(B.RANKS) do if n >= r.n then idx = i end end
    return idx, B.RANKS[idx]
end

function B.RankName(r) return r and (IS_FR and r.fr or r.en) end

-- Creature types left out, in the client languages.
local SKIP_TYPE = {
    ["Critter"] = true, ["Non-combat Pet"] = true, ["Totem"] = true, ["Wild Pet"] = true,
    ["Bestiole"] = true, ["Familier pacifique"] = true, ["Mascotte sauvage"] = true,
    ["Kleintier"] = true, ["Haustier"] = true, ["Ungezähmtes Haustier"] = true,
    ["Alimaña"] = true, ["Mascota no combatiente"] = true, ["Mascota salvaje"] = true,
    ["Animale"] = true, ["Animale non combattente"] = true, ["Mascotte selvatica"] = true,
    ["Bicho"] = true, ["Mascote não-combatente"] = true, ["Mascote selvagem"] = true,
    ["Totém"] = true,
}

-- Strongest classification kept for a species.
local CLASS_RANK = { rare = 1, elite = 2, rareelite = 3, worldboss = 4 }

-- ---------------------------------------------------------------------
-- Secret-safe reads
-- ---------------------------------------------------------------------
local function Secret(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s == true
end
local function Plain(v) if v ~= nil and not Secret(v) then return v end return nil end

-- Calls fn safely; nil when it fails or its answer is secret.
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return Plain(a) end
end

local function DB() return TomoModForeverDB and TomoModForeverDB.dungeonCodex end

--- Counting is on: codex on and its bestiary not turned off.
function B.Enabled()
    local d = DB()
    return (d and d.enabled and d.bestiary ~= false) and true or false
end

local function Fix(s)
    if type(s.mobs) ~= "table" then s.mobs = {} end
    if type(s.zones) ~= "table" then s.zones = {} end
    s.total = tonumber(s.total) or 0
    return s
end

local function Empty() return { v = 1, total = 0, mobs = {}, zones = {} } end

-- Key and ruleset of the character played (AltItems.lua); nil before login.
local function MeKey()
    local AI = TomoMod_AltItems
    if AI and AI.MeKey then
        local ok, key, rules = pcall(AI.MeKey)
        if ok and type(key) == "string" and key ~= "" then return key, rules end
    end
end

local function Account()
    if type(TomoModForeverAltsDB) ~= "table" then TomoModForeverAltsDB = {} end
    local a = TomoModForeverAltsDB.bestiary
    if type(a) ~= "table" then a = {}; TomoModForeverAltsDB.bestiary = a end
    return a
end

local changedAt = 0              -- the merged view is rebuilt after a change
local function Touch() changedAt = changedAt + 1 end

-- The record of the character played. Without a character key (before
-- login, or no AltItems), the per-character table stands in.
local function Store()
    if type(TomoModForeverCharDB) ~= "table" then TomoModForeverCharDB = {} end
    local key, rules = MeKey()
    if not key then
        if type(TomoModForeverCharDB.bestiary) ~= "table" then TomoModForeverCharDB.bestiary = Empty() end
        return Fix(TomoModForeverCharDB.bestiary)
    end
    local a = Account()
    local s = a[key]
    if type(s) ~= "table" then
        -- Move the older per-character bestiary, if any.
        local old = TomoModForeverCharDB.bestiary
        s = type(old) == "table" and old or Empty()
        a[key] = s
        TomoModForeverCharDB.bestiary = nil
        Touch()
    end
    local _, class = UnitClass("player")
    s.class = class or s.class
    s.level = Call(UnitLevel, "player") or s.level
    if type(rules) == "string" and rules ~= "" then s.rules = rules end
    return Fix(s)
end
B.Store = Store

-- Scope shown by the codex: "me" or "all".
function B.Scope()
    local d = DB()
    return (d and d.bestiaryScope == "all") and "all" or "me"
end

function B.SetScope(v)
    local d = DB()
    if d then d.bestiaryScope = (v == "all") and "all" or "me" end
end

-- Characters whose bestiary the "all" view adds up: { key, rec, current }.
function B.Characters()
    local me = Store()
    local key, rules = MeKey()
    local out = { { key = key or T("Ce personnage", "This character"), rec = me, current = true } }
    if not key then return out end
    local alt = TomoModForeverDB and TomoModForeverDB.altItems
    local sameRules = not (alt and alt.sameRules == false)
    for k, rec in pairs(Account()) do
        if k ~= key and type(rec) == "table" then
            if not (sameRules and rules and rules ~= "" and rec.rules and rec.rules ~= "" and rec.rules ~= rules) then
                out[#out + 1] = { key = k, rec = Fix(rec), current = false }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.current ~= b.current then return a.current end
        return a.key < b.key
    end)
    return out
end

-- All the characters added up, in the shape of one record; each species
-- also gets by[character] = kills. Cached until the next change.
local merged, mergedAt, mergedChars
local function Merged()
    local chars = B.Characters()
    local sig = #chars
    if merged and mergedAt == changedAt and mergedChars == sig then return merged end
    local out = Empty()
    out.chars = #chars
    for _, c in ipairs(chars) do
        local s = c.rec
        out.total = out.total + (s.total or 0)
        if s.first and (not out.first or s.first < out.first) then out.first = s.first end
        for zname, z in pairs(s.zones) do
            local o = out.zones[zname]
            if not o then o = { n = 0 }; out.zones[zname] = o end
            o.n = o.n + (z.n or 0)
            if z.i then o.i = true end
        end
        for name, m in pairs(s.mobs) do
            local o = out.mobs[name]
            if not o then o = { n = 0, z = {}, by = {} }; out.mobs[name] = o end
            o.n = o.n + (m.n or 0)
            o.by[c.key] = (o.by[c.key] or 0) + (m.n or 0)
            if m.f and (not o.f or m.f < o.f) then o.f = m.f end
            if m.l and (not o.l or m.l > o.l) then o.l = m.l end
            if m.lo then o.lo = math.min(o.lo or m.lo, m.lo) end
            if m.hi then o.hi = math.max(o.hi or m.hi, m.hi) end
            if m.boss then o.boss = true end
            if m.c and (CLASS_RANK[m.c] or 0) > (CLASS_RANK[o.c] or 0) then o.c = m.c end
            o.t = o.t or m.t
            o.id = o.id or m.id
            for zname, n in pairs(m.z or {}) do o.z[zname] = (o.z[zname] or 0) + n end
        end
    end
    merged, mergedAt, mergedChars = out, changedAt, sig
    return out
end

-- What the codex shows: the character played, or all of them.
local function View()
    if B.Scope() == "all" then return Merged() end
    return Store()
end
B.View = View

local debug = false
local function Debug(fmt, ...)
    if debug then print(PREFIX .. "|cff8b6b3f[bestiaire]|r " .. string.format(fmt, ...)) end
end

-- ---------------------------------------------------------------------
-- Units
-- ---------------------------------------------------------------------
local function PlateToken(unit)
    if type(unit) == "string" and unit:find("^nameplate%d") then return unit end
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and Call(C_NamePlate.GetNamePlateForUnit, unit)
    local t = plate and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
    return Plain(t)
end

-- A key that stays the same for one mob: its GUID when readable, else its
-- nameplate, else the unit token itself (target, focus).
local function KeyFor(unit)
    local guid = Call(UnitGUID, unit)
    if type(guid) == "string" then return guid, guid end
    local token = PlateToken(unit)
    if token then return "plate:" .. token end
    if unit == "target" or unit == "focus" then return unit end
end

local function NpcID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

-- ---------------------------------------------------------------------
-- Bosses
-- ---------------------------------------------------------------------
-- Forever's dungeon bosses show a plain level (Lord Roccor: 51, elite),
-- not "??", and their names follow the client's language: neither the
-- level nor an English name list finds them on their own. A boss is:
--   * a unit the game gives a boss1..boss8 token (the encounter's
--     bosses): no name needed, any language;
--   * a name learned from ENCOUNTER_START / ENCOUNTER_END (in the
--     client's language), kept account wide in
--     TomoModForeverAltsDB.bestiaryBosses, so the kills made before are
--     recognised too;
--   * a boss name of the dungeon maps (DungeonMapData.lua: the "b" and
--     "o" pins, in English, French, German, Spanish and Portuguese), the
--     way most classic dungeons are found, since many of them start no
--     encounter and give no boss token (Targorr the Dread is a plain
--     level 24 elite); and the English boss names of the codex loot
--     (DungeonLootData.lua, trash and rares left out). Both cover the
--     kills made before.
local knownBosses
local function AddName(t, n)
    if type(n) ~= "string" or n == "" then return end
    t[n] = true
    -- The map data writes some apostrophes typographic, the game plain.
    t[(n:gsub("\226\128\153", "'"))] = true
end
local function KnownBosses()
    if knownBosses then return knownBosses end
    knownBosses = {}
    local LD = TomoMod_DungeonLootData
    for _, list in pairs(LD and LD.loot or {}) do
        for _, b in ipairs(list) do
            if not b.trash and b.t ~= "trash" and b.t ~= "rare" then AddName(knownBosses, b.n) end
        end
    end
    local MD = TomoMod_DungeonMapData
    for _, list in pairs(MD and MD.pins or {}) do
        for _, pin in ipairs(list) do
            if (pin[1] == "b" or pin[1] == "o") and type(pin[5]) == "table" then
                for _, n in pairs(pin[5]) do AddName(knownBosses, n) end
            end
        end
    end
    return knownBosses
end

local function LearnedBosses()
    if type(TomoModForeverAltsDB) ~= "table" then TomoModForeverAltsDB = {} end
    local t = TomoModForeverAltsDB.bestiaryBosses
    if type(t) ~= "table" then t = {}; TomoModForeverAltsDB.bestiaryBosses = t end
    return t
end

--- A species is a boss: flagged when killed, or its name is a known boss.
function B.IsBoss(name, m)
    if m and (m.boss or m.c == "worldboss") then return true end
    if type(name) ~= "string" then return false end
    return (LearnedBosses()[name] or KnownBosses()[name]) and true or false
end

local function IsBossUnit(unit)
    for i = 1, 8 do
        local b = "boss" .. i
        if Call(UnitExists, b) and Call(UnitIsUnit, unit, b) then return true end
    end
    return false
end

-- The last readable look at each name, for the kills only a chat line
-- tells (inside instances): { lvl, cls, typ, boss }.
local byName = {}
local function Remember(info)
    local o = byName[info.name] or {}
    o.lvl = info.lvl or o.lvl
    o.cls = info.cls or o.cls
    o.typ = info.typ or o.typ
    o.boss = info.boss or o.boss
    byName[info.name] = o
end

-- What the bestiary keeps of a living mob, or nil for what it ignores
-- (players, pets and totems, friends, critters, unreadable names).
local function Info(unit, guid)
    if Call(UnitExists, unit) ~= true then return nil end
    if Call(UnitIsPlayer, unit) ~= false then return nil end
    if Call(UnitPlayerControlled, unit) then return nil end
    if Call(UnitCanAttack, "player", unit) ~= true then return nil end
    local name = Call(UnitName, unit)
    if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT or name == UNKNOWN then return nil end
    local typ = Call(UnitCreatureType, unit)
    if type(typ) == "string" and SKIP_TYPE[typ] then return nil end
    local lvl = tonumber(Call(UnitLevel, unit))
    local cls = Call(UnitClassification, unit)
    local info = { name = name, lvl = lvl, cls = type(cls) == "string" and cls or nil,
                   typ = type(typ) == "string" and typ or nil, id = NpcID(guid),
                   boss = IsBossUnit(unit) or nil }
    Remember(info)
    return info
end

-- The mob fights you or your group.
local function Engaged(unit)
    if Call(UnitThreatSituation, "player", unit) then return true end
    if Call(UnitExists, "pet") and Call(UnitThreatSituation, "pet", unit) then return true end
    local n = Call(GetNumSubgroupMembers) or 0
    for i = 1, math.min(n, 4) do
        if Call(UnitThreatSituation, "party" .. i, unit) then return true end
    end
    local tt = unit .. "target"
    if Call(UnitExists, tt) then
        if Call(UnitIsUnit, tt, "player") or Call(UnitIsUnit, tt, "pet") then return true end
        if Call(UnitInParty, tt) or Call(UnitInRaid, tt) then return true end
    end
    if Call(UnitAffectingCombat, "player") and Call(UnitIsUnit, unit, "target") then return true end
    return false
end

-- ---------------------------------------------------------------------
-- Watch list
-- ---------------------------------------------------------------------
local watch   = {}   -- [key] = info + { engaged, seen, chk }
local counted = {}   -- [key] = GetTime() of the kill, so one death counts once
local chatCounts = false   -- a death line was read in an instance: it counts there
local unitKills = {}       -- [name] = GetTime(), instance kills the units counted
local listeners = {}

-- force: the mob is fought for sure (your spell, your auto attack).
-- now: check the fight at once (threat list changed), not throttled.
local function Watch(unit, force, now)
    local key, guid = KeyFor(unit)
    if not key or counted[key] then return end
    local w = watch[key]
    if not w then
        w = Info(unit, guid)
        if not w then return end
        watch[key] = w
    end
    local t = GetTime()
    w.seen = t
    if not w.boss and (not w.bchk or t - w.bchk > 1) then
        w.bchk = t
        if IsBossUnit(unit) then w.boss = true end
    end
    if force then
        w.engaged = true
    elseif not w.engaged and (now or not w.chk or t - w.chk > 0.25) then
        w.chk = t
        if Engaged(unit) then w.engaged = true end
    end
end

-- A unit token now shows another mob: forget what was kept under it.
local function Forget(key)
    if key then watch[key], counted[key] = nil, nil end
end

local function Notify()
    for _, fn in ipairs(listeners) do pcall(fn) end
end

--- fn() runs after each kill counted (the codex refreshes itself).
function B.OnChange(fn) listeners[#listeners + 1] = fn end

local function ZoneNow()
    local z = Call(GetRealZoneText)
    if type(z) ~= "string" or z == "" then z = Call(GetZoneText) end
    if type(z) ~= "string" or z == "" then z = T("Zone inconnue", "Unknown zone") end
    return z, (IsInInstance and Call(IsInInstance)) and true or false
end

local function Record(w)
    local s = Store()
    local zone, inst = ZoneNow()
    local now = time()
    local m = s.mobs[w.name]
    local isNew = m == nil
    if isNew then
        m = { n = 0, f = now, z = {} }
        s.mobs[w.name] = m
    end
    if type(m.z) ~= "table" then m.z = {} end
    local before = m.n or 0
    m.n = before + 1
    m.l = now
    m.z[zone] = (m.z[zone] or 0) + 1
    if w.lvl then
        if w.lvl < 1 then
            m.boss = true
        else
            m.lo = math.min(m.lo or w.lvl, w.lvl)
            m.hi = math.max(m.hi or w.lvl, w.lvl)
        end
    end
    if w.boss or B.IsBoss(w.name) then m.boss = true end
    if w.cls and CLASS_RANK[w.cls] and (CLASS_RANK[w.cls] > (CLASS_RANK[m.c] or 0)) then m.c = w.cls end
    if w.typ then m.t = w.typ end
    if w.id then m.id = w.id end

    local z = s.zones[zone]
    if type(z) ~= "table" then z = { n = 0 }; s.zones[zone] = z end
    z.n = (z.n or 0) + 1
    if inst then z.i = true end
    s.total = s.total + 1
    s.first = s.first or now

    s.seen = now
    Touch()
    Debug("%s (%s) : %d%s", w.name, zone, m.n, m.boss and " [boss]" or "")

    -- A new rank for this species.
    local r0 = B.Rank(before)
    local r1, rank = B.Rank(m.n)
    local d = DB()
    if r1 > r0 and rank and d and d.bestiaryToasts ~= false then
        local TS = TomoMod_Toasts
        local name = w.name
        if TS and TS.Push then
            TS.Push({
                kind = T("BESTIAIRE", "BESTIARY"),
                text = name,
                sub = string.format(T("Rang %s : %d tués", "Rank %s: %d killed"), B.RankName(rank), m.n),
                icon = ICON, color = GOLD,
                onClick = function() local DC = TomoMod_DungeonCodex; if DC and DC.OpenBestiary then DC.OpenBestiary(name) end end,
            })
        else
            print(PREFIX .. string.format(T("Bestiaire : %s, rang %s (%d tués).", "Bestiary: %s, rank %s (%d killed)."),
                name, B.RankName(rank), m.n))
        end
    end
    Notify()
end

local function Died(unit)
    local key = KeyFor(unit)
    if not key or counted[key] then return end
    local w = watch[key]
    if not w then return end
    local denied = Call(UnitIsTapDenied, unit)
    if not w.boss and IsBossUnit(unit) then w.boss = true end
    counted[key] = GetTime()
    watch[key] = nil
    if denied == true then
        Debug("%s : %s", w.name, T("tapé par un autre joueur, non compté", "tapped by another player, not counted"))
        return
    end
    -- Killed between two looks: one last check on the corpse (your
    -- target in combat, its target you or your group).
    if not w.engaged and Engaged(unit) then w.engaged = true end
    if not w.engaged then
        Debug("%s : %s", w.name, T("pas combattu par toi ou ton groupe, non compté", "not fought by you or your group, not counted"))
        return
    end
    local _, inst = ZoneNow()
    if inst then
        if chatCounts then return end   -- the death line counts it
        unitKills[w.name] = GetTime()
    end
    Record(w)
end

-- ---------------------------------------------------------------------
-- Death lines of the chat (instances)
-- ---------------------------------------------------------------------
-- Patterns from the client's own strings, so any language works; the
-- victim is the first name of each.
local DIES  = { "UNITDIESOTHER", "UNITDESTROYEDOTHER" }   -- "X dies.", "X is destroyed."
local SLAIN = { "SELFKILLOTHER", "PARTYKILLOTHER" }       -- "You have slain X!", "X is slain by Y!"
local patterns
local function ToPattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local p = fmt:gsub("%%%d?%$?s", "\001")
    p = p:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1")
    p = p:gsub("\001", "(.+)")
    return "^" .. p .. "$"
end
local function Patterns()
    if patterns then return patterns end
    patterns = {}
    for _, list in ipairs({ { DIES, "dies" }, { SLAIN, "slain" } }) do
        for _, g in ipairs(list[1]) do
            local p = ToPattern(_G[g])
            if p then patterns[#patterns + 1] = { p = p, kind = list[2] } end
        end
    end
    return patterns
end

local lastDies = {}   -- [name] = GetTime() of the last "dies" line

local function ChatKill(name)
    local info = byName[name] or {}
    if info.typ and SKIP_TYPE[info.typ] then return end
    -- The first line read in an instance: if the units just counted this
    -- kill, it is the same one.
    if not chatCounts then
        chatCounts = true
        local t = unitKills[name]
        if t and GetTime() - t < 3 then
            Debug("%s : %s", name, T("déjà compté par les unités", "already counted by the units"))
            return
        end
    end
    Record({ name = name, lvl = info.lvl, cls = info.cls, typ = info.typ, boss = info.boss })
end

local function OnDeathLine(msg)
    msg = Plain(msg)
    if type(msg) ~= "string" then
        Debug("%s", T("ligne de mort secrète, illisible", "secret death line, unreadable"))
        return
    end
    local _, inst = ZoneNow()
    if not inst then return end   -- outside, the units count (with the fight check)
    for _, e in ipairs(Patterns()) do
        local name = msg:match(e.p)
        if name then
            local now = GetTime()
            if e.kind == "dies" then
                lastDies[name] = now
                ChatKill(name)
            else
                -- "You have slain X!" may come with "X dies.": count it
                -- only when no "dies" line comes for X around it.
                C_Timer.After(1, function()
                    local t = lastDies[name]
                    if not (t and math.abs(t - now) < 1.5) then ChatKill(name) end
                end)
            end
            return
        end
    end
    Debug("%s : %s", T("ligne de mort non reconnue", "death line not understood"), msg)
end

-- ---------------------------------------------------------------------
-- Probe: what the client lets the addon read on the target
-- ---------------------------------------------------------------------
function B.Probe()
    local function Show(label, fn, ...)
        local ok, v = pcall(fn, ...)
        local text
        if not ok then text = "|cffff5050" .. T("erreur", "error") .. "|r"
        elseif Secret(v) then text = "|cffff9f40" .. T("SECRET", "SECRET") .. "|r"
        elseif v == nil then text = "|cff888888nil|r"
        else text = "|cff7fff7f" .. tostring(v) .. "|r" end
        print("   " .. label .. " : " .. text)
    end
    local _, inst = ZoneNow()
    print(PREFIX .. T("Sonde du bestiaire sur ta cible", "Bestiary probe on your target")
        .. (inst and T(" (en instance)", " (in an instance)") or T(" (hors instance)", " (outside instances)")))
    if not UnitExists("target") then
        print("   " .. T("Pas de cible.", "No target."))
    else
        Show("UnitName", UnitName, "target")
        Show("UnitGUID", UnitGUID, "target")
        Show("UnitLevel", UnitLevel, "target")
        Show("UnitClassification", UnitClassification, "target")
        Show("UnitCreatureType", UnitCreatureType, "target")
        Show("UnitIsDead", UnitIsDead, "target")
        Show("UnitCanAttack", UnitCanAttack, "player", "target")
        Show("UnitThreatSituation", UnitThreatSituation, "player", "target")
        Show("UnitIsTapDenied", UnitIsTapDenied, "target")
        Show("UnitIsUnit boss1", UnitIsUnit, "target", "boss1")
    end
    print("   " .. T("Noms de boss connus", "Known boss names") .. " : " .. (function()
        local n = 0; for _ in pairs(KnownBosses()) do n = n + 1 end; return n end)()
        .. "  -  " .. T("lignes de mort lues en instance", "death lines read in instances") .. " : "
        .. (chatCounts and T("oui", "yes") or T("pas encore", "not yet")))
end

local function Look(unit, now)
    if not B.Enabled() then return end
    if Call(UnitExists, unit) ~= true then return end
    local dead = Call(UnitIsDead, unit)
    if dead == true then Died(unit)
    elseif dead == false then Watch(unit, false, now) end
end

-- Units the bestiary listens to.
local function Tracked(unit)
    return type(unit) == "string" and (unit == "target" or unit == "focus" or unit == "mouseover" or unit:find("^nameplate%d") ~= nil)
end

-- ---------------------------------------------------------------------
-- Reading the data (for the codex)
-- ---------------------------------------------------------------------
--- Totals: kills, species, zones, ranks reached (by rank index), elites,
--- rares, bosses.
function B.Totals()
    local s = View()
    local t = { chars = s.chars or 1, kills = s.total, species = 0, zones = 0, ranks = { 0, 0, 0 }, elites = 0, rares = 0, bosses = 0, first = s.first }
    for name, m in pairs(s.mobs) do
        t.species = t.species + 1
        local r = B.Rank(m.n or 0)
        for i = 1, r do t.ranks[i] = t.ranks[i] + 1 end
        if B.IsBoss(name, m) then t.bosses = t.bosses + 1
        elseif m.c == "rare" or m.c == "rareelite" then t.rares = t.rares + 1
        elseif m.c == "elite" then t.elites = t.elites + 1 end
    end
    for _ in pairs(s.zones) do t.zones = t.zones + 1 end
    return t
end

--- Zones where something was killed, most kills first:
--- { zone, n, inst, species }.
function B.Zones()
    local s, out = View(), {}
    local species = {}
    for _, m in pairs(s.mobs) do
        for z in pairs(m.z or {}) do species[z] = (species[z] or 0) + 1 end
    end
    for name, z in pairs(s.zones) do
        out[#out + 1] = { zone = name, n = z.n or 0, inst = z.i and true or false, species = species[name] or 0 }
    end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.zone < b.zone
    end)
    return out
end

--- Species, of one zone (kills there) or of all (zone nil), sorted by
--- "kills", "name" or "level": { name, n, total, m }.
function B.Creatures(zone, sort)
    local s, out = View(), {}
    for name, m in pairs(s.mobs) do
        local n = zone and (m.z and m.z[zone]) or (not zone and m.n)
        if n and n > 0 then out[#out + 1] = { name = name, n = n, total = m.n or n, m = m } end
    end
    table.sort(out, function(a, b)
        if sort == "name" then return a.name < b.name end
        if sort == "level" then
            local la, lb = a.m.hi or (a.m.boss and 99) or 0, b.m.hi or (b.m.boss and 99) or 0
            if la ~= lb then return la > lb end
        elseif a.n ~= b.n then
            return a.n > b.n
        end
        return a.name < b.name
    end)
    return out
end

--- Forget the bestiary of the character played (the others stay).
function B.Reset()
    if type(TomoModForeverCharDB) == "table" then TomoModForeverCharDB.bestiary = nil end
    local key = MeKey()
    if key then Account()[key] = nil end
    wipe(watch); wipe(counted)
    Touch()
    Notify()
end

function B.SetDebug(v) debug = v and true or false end
function B.Debugging() return debug end

-- ---------------------------------------------------------------------
-- Init
-- ---------------------------------------------------------------------
function B.Initialize()
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "UNIT_HEALTH", "UNIT_THREAT_LIST_UPDATE", "UNIT_TARGET", "NAME_PLATE_UNIT_ADDED",
                         "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
                         "UPDATE_MOUSEOVER_UNIT", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_ENTER_COMBAT",
                         "START_AUTOREPEAT_SPELL", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
                         "ENCOUNTER_START", "ENCOUNTER_END", "CHAT_MSG_COMBAT_HOSTILE_DEATH" }) do
        pcall(f.RegisterEvent, f, e)   -- an event missing from the client is ignored
    end
    f:SetScript("OnEvent", function(_, event, unit, ...)
        if not B.Enabled() then return end
        if event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
            OnDeathLine(unit)   -- unit is the message here
        elseif event == "ENCOUNTER_START" or event == "ENCOUNTER_END" then
            -- unit is the encounter ID here; then its name (client language).
            local name = Plain((...))
            if type(name) ~= "string" or name == "" then return end
            local learned = LearnedBosses()
            local fresh = not learned[name]
            learned[name] = true
            -- A boss killed before it was known: flag its species now.
            local m = Store().mobs[name]
            if m and not m.boss then m.boss = true; fresh = true end
            if fresh then
                Debug("%s : %s", name, T("boss reconnu", "boss learned"))
                Touch()
                Notify()
            end
        elseif event == "UNIT_HEALTH" or event == "UNIT_THREAT_LIST_UPDATE" then
            if Plain(unit) and Tracked(unit) then Look(unit, event == "UNIT_THREAT_LIST_UPDATE") end
        elseif event == "NAME_PLATE_UNIT_ADDED" then
            unit = Plain(unit)
            if not unit then return end
            Forget("plate:" .. unit)
            Look(unit)
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            -- Last look: the plate of a mob that just died goes away.
            unit = Plain(unit)
            if not unit then return end
            if Call(UnitIsDead, unit) == true then Died(unit) end
            Forget("plate:" .. unit)
        elseif event == "PLAYER_TARGET_CHANGED" then
            Forget("target")
            Look("target")
            if Call(UnitAffectingCombat, "player") then Watch("target") end
        elseif event == "PLAYER_FOCUS_CHANGED" then
            Forget("focus")
            Look("focus")
        elseif event == "UPDATE_MOUSEOVER_UNIT" then
            Look("mouseover")
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            -- Your spell (or your pet's) on your target: you fight it.
            if (unit == "player" or unit == "pet") and Call(UnitIsDead, "target") == false then Watch("target", true) end
        elseif event == "PLAYER_ENTER_COMBAT" or event == "START_AUTOREPEAT_SPELL" then
            if Call(UnitIsDead, "target") == false then Watch("target", true) end
        elseif event == "UNIT_TARGET" then
            if unit == "pet" and Call(UnitAffectingCombat, "pet") and Call(UnitIsDead, "pettarget") == false then Watch("pettarget", true) end
        elseif event == "PLAYER_REGEN_DISABLED" then
            Look("target")
        elseif event == "PLAYER_REGEN_ENABLED" then
            -- Housekeeping: mobs left alive, deaths long past.
            local now = GetTime()
            for k, w in pairs(watch) do if now - (w.seen or 0) > 180 then watch[k] = nil end end
            for k, t in pairs(counted) do if now - t > 600 then counted[k] = nil end end
        end
    end)
end
