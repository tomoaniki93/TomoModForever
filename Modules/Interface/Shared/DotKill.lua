-- =====================================================================
-- Shared/DotKill.lua -- what your DoTs will still deal (1.4.3)
-- =====================================================================
-- Idea from the addon "Does It Die" (Joe Greive) and its Forever port
-- DoesItDiePlus (Ironship): written anew for TMF, no code taken.
--
-- On the target's health bar (TMF's, or the game's when TMF frames are
-- off) and on enemy nameplates, the part of the health your running DoTs
-- will still take is shaded, from the end of the fill backwards. When
-- they are enough to finish the unit, a skull shows beside the bar.
--
-- What WoW: Forever lets an addon see, and so how this works:
--   * the combat log is closed: registering COMBAT_LOG_EVENT_UNFILTERED
--     is refused with a "blocked" popup. Not used here.
--   * an enemy's auras, health and the amount of a hit are secret in
--     combat. Lua never reads nor compares them.
--   * your own casts (UNIT_SPELLCAST_SUCCEEDED) and the spell's
--     description stay readable: the DoT is known from its cast, its
--     damage and duration from the description ("222 Shadow damage over
--     18 sec"), its end from the cast time. Refreshing restarts it.
--   * a StatusBar accepts secret values. The shade is a reverse-filled
--     bar on the health bar's scale (max = max health, secret), anchored
--     to the end of the health fill. The skull rides the fill of a very
--     long bar whose max is the current health (secret) and whose value
--     is the pending damage: only its last skull-width shows, so the
--     skull appears only once the damage reaches the health.
--   * Blizzard's damage meter (C_DamageMeter) is readable once the fight
--     is over: what each DoT really did, against what its description
--     says, gives a factor per spell (spell power, talents, resists),
--     kept per character in TomoModForeverCharDB.dotKill.
--
-- A description lists the base damage only: until a factor is learnt
-- the shade is short, never long, so the skull never lies early.
-- Finishers whose description lists several sizes (Rupture, Rip) are
-- left out.
--
-- Expert mode only: it runs when it is turned on AND the settings window
-- is in expert mode (TomoModForeverDB.configGUI.expert), like the TMF
-- action bars. In simple mode nothing is drawn, no event is listened to,
-- its page is not listed and /tmfdot only says so. K.SetExpert calls
-- DK.ApplySettings, so switching the mode starts or stops it at once.
-- =====================================================================

TomoMod_DotKill = TomoMod_DotKill or {}
local DK = TomoMod_DotKill

local WHITE = "Interface\\Buttons\\WHITE8X8"
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local FONT  = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local PERIOD = 0.15
local SKULL_BAR = 10000          -- length of the hidden skull bar
local RATIO_MIN, RATIO_MAX, WEIGHT_CAP = 0.5, 3, 20

-- Spells (and all their ranks, by name) ticking every 2 s, the
-- description not saying it. 3 s otherwise.
local TWO_SECONDS = { 980, 1943, 1079, 5570, 14914, 133 }
-- Curse of Agony, Rupture, Rip, Insect Swarm, Holy Fire, Fireball

local function DB() return TomoModForeverDB and TomoModForeverDB.dotKill end
local function T(fr, en) return GetLocale() == "frFR" and fr or en end

--- The settings window is in expert mode (the only place it is offered).
function DK.Expert()
    -- [2.1.0] No more simple / expert mode: the module's own switch in
    -- the module list decides alone.
    return true
end

--- Turned on in the settings AND the window in expert mode.
function DK.IsActive()
    local db = DB()
    return (db and db.enabled and DK.Expert()) and true or false
end
local function Secret(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s == true
end
local function Plain(v) if v ~= nil and not Secret(v) then return v end return nil end

-- ---------------------------------------------------------------------
-- Learnt factors
-- ---------------------------------------------------------------------
local function Learnt()
    if type(TomoModForeverCharDB) ~= "table" then TomoModForeverCharDB = {} end
    local t = TomoModForeverCharDB.dotKill
    if type(t) ~= "table" or t.v ~= 2 then t = { v = 2 }; TomoModForeverCharDB.dotKill = t end
    return t
end

local function Ratio(spellID)
    local e = Learnt()[spellID]
    return type(e) == "table" and tonumber(e.r) or 1
end

-- ---------------------------------------------------------------------
-- Reading a DoT from its description
-- ---------------------------------------------------------------------
local TIME_WORDS = {
    sec = true, secs = true, s = true, seg = true, segs = true, sek = true, sekunden = true, sekunde = true,
    seconde = true, secondes = true, segundo = true, segundos = true, secondo = true, secondi = true,
}
local DAMAGE_WORDS = { "damage", "dégâts", "degats", "schaden", "daño", "dano", "danni" }
-- "Heals the target of 45 damage over 15 sec." (Renew) is no DoT.
local HEAL_WORDS = { "heal", "soign", "rend %d", "heilt", "cura", "sana", "curar" }

local function SpellName(id)
    if not (C_Spell and C_Spell.GetSpellName) then return nil end
    local ok, n = pcall(C_Spell.GetSpellName, id)
    if ok and type(n) == "string" and not Secret(n) then return n end
end

local twoNames
local function TicksEvery2(spellID)
    if not twoNames then
        twoNames = {}
        for _, id in ipairs(TWO_SECONDS) do
            local n = SpellName(id)
            if n then twoNames[n] = true end
        end
    end
    local n = SpellName(spellID)
    return n and twoNames[n] or false
end

-- { tick, every, ticks, dur, upfront } or false (not a DoT), nil (not
-- loaded yet).
local function Parse(spellID)
    if not (C_Spell and C_Spell.GetSpellDescription) then return false end
    local ok, text = pcall(C_Spell.GetSpellDescription, spellID)
    if not ok or Secret(text) or type(text) ~= "string" then return false end
    if text == "" then return nil end
    local low = text:lower()
    local hurts = false
    for _, w in ipairs(DAMAGE_WORDS) do if low:find(w, 1, true) then hurts = true break end end
    if not hurts then return false end
    for _, w in ipairs(HEAL_WORDS) do if low:find(w) then return false end end
    -- Numbers in order, each marked when it is a time (followed by sec, s ...).
    low = low:gsub("(%d)[,%.](%d%d%d)", "%1%2")
    local nums = {}
    for num, rest in low:gmatch("(%d+%.?%d*)%s*([^%s%d]*)") do
        local word = rest:gsub("[%.,;:%)]+$", "")
        nums[#nums + 1] = { n = tonumber(num), time = TIME_WORDS[word] or false }
    end
    local times = {}
    for i, e in ipairs(nums) do if e.time then times[#times + 1] = i end end
    local tick, every, dur, at
    if #times == 1 then
        at = times[1] - 1
        dur = nums[times[1]].n
        local total = at >= 1 and not nums[at].time and nums[at].n
        if not total then return false end
        every = TicksEvery2(spellID) and 2 or 3
        if dur < every then return false end
        tick = total / math.floor(dur / every + 0.01)
    elseif #times == 2 and nums[times[1]].n <= 5 and nums[times[2]].n > nums[times[1]].n then
        at = times[1] - 1
        every, dur = nums[times[1]].n, nums[times[2]].n
        tick = at >= 1 and not nums[at].time and nums[at].n
        if not tick then return false end
    else
        return false            -- no duration, or several sizes (finishers)
    end
    if not (tick and tick > 0 and every and every > 0 and dur and dur > 0) then return false end
    -- Numbers before the DoT's: its upfront hit ("14 to 22 Fire damage").
    local before = {}
    for i = 1, at - 1 do if not nums[i].time then before[#before + 1] = nums[i].n end end
    local upfront = 0
    if #before == 1 then upfront = before[1]
    elseif #before >= 2 then upfront = (before[#before - 1] + before[#before]) / 2 end
    return { tick = tick, every = every, ticks = math.floor(dur / every + 0.01), dur = dur, upfront = upfront }
end
DK.Parse = Parse

local parsed = {}
local function DotOf(spellID)
    local p = parsed[spellID]
    if p == nil then
        p = Parse(spellID)
        if p ~= nil then parsed[spellID] = p end
    end
    return p or nil
end

-- ---------------------------------------------------------------------
-- Units: a key that stays the same for one mob
-- ---------------------------------------------------------------------
-- The GUID when readable; in instances it is secret, the nameplate token
-- then stands for the mob, and "target" as the last resort.
local function PlateToken(unit)
    if type(unit) == "string" and unit:find("^nameplate%d") then return unit end
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
    local t = plate and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
    return Plain(t)
end

local function KeyFor(unit)
    local ok, guid = pcall(UnitGUID, unit)
    guid = ok and Plain(guid)
    if type(guid) == "string" then return guid end
    local token = PlateToken(unit)
    if token then return "plate:" .. token end
    if unit == "target" then return "target" end
end

-- ---------------------------------------------------------------------
-- Running DoTs
-- ---------------------------------------------------------------------
local dots = {}                 -- [key] = { [spellID] = { start, expires, tick, every, ticks } }
local tally = {}                -- [spellID] = { ticks, desc, casts, upfront } this fight

local function TallyOf(spellID, d)
    local t = tally[spellID]
    if not t then t = { ticks = 0, desc = d.tick, casts = 0, upfront = d.upfront or 0 }; tally[spellID] = t end
    return t
end

local function Count(spellID, d, now)
    local done = math.floor((math.min(now, d.expires) - d.start) / d.every + 0.02)
    local t = TallyOf(spellID, d)
    t.ticks = t.ticks + math.max(0, math.min(done, d.ticks))
end

local function Drop(key, now)
    local list = dots[key]
    if not list then return end
    for id, d in pairs(list) do Count(id, d, now) end
    dots[key] = nil
end

local function OnCast(spellID)
    if not DK.IsActive() then return end
    local p = DotOf(spellID)
    if not p then return end
    local ok, hostile = pcall(UnitCanAttack, "player", "target")
    if not ok or Secret(hostile) or not hostile then return end
    local key = KeyFor("target")
    if not key then return end
    local now = GetTime()
    local list = dots[key]
    if not list then list = {}; dots[key] = list end
    local old = list[spellID]
    if old then Count(spellID, old, now) end
    local d = { start = now, expires = now + p.dur, tick = p.tick, every = p.every, ticks = p.ticks, upfront = p.upfront }
    list[spellID] = d
    local t = TallyOf(spellID, d)
    t.casts = t.casts + 1
end
DK.OnCast = OnCast

--- Damage your DoTs will still deal to unit (plain number).
function DK.Pending(unit)
    local key = KeyFor(unit)
    local list = key and dots[key]
    if not list then return 0 end
    local now = GetTime()
    local total = 0
    for id, d in pairs(list) do
        local left = d.expires - now
        if left <= -0.5 then
            Count(id, d, now)
            list[id] = nil
        elseif left > 0 then
            local ticks = math.min(d.ticks, math.floor((left + 0.05) / d.every))
            total = total + ticks * d.tick * Ratio(id)
        end
    end
    if next(list) == nil then dots[key] = nil end
    return total
end

-- ---------------------------------------------------------------------
-- After the fight: learn from the damage meter
-- ---------------------------------------------------------------------
local function Readable(t)
    if Secret(t) or type(t) ~= "table" then return false end
    if type(canaccesstable) == "function" then
        local ok, yes = pcall(canaccesstable, t)
        return ok and yes == true
    end
    return true
end

-- { [spellID] = total } of the player this session; nil while still
-- secret; false when there is no meter.
local function MeterTotals()
    local DM = C_DamageMeter
    if type(DM) ~= "table" or type(DM.GetCombatSessionSourceFromType) ~= "function" then return false end
    local okG, guid = pcall(UnitGUID, "player")
    if not okG or Secret(guid) or type(guid) ~= "string" then return false end
    local kinds = Enum and Enum.DamageMeterType or {}
    local sessions = Enum and Enum.DamageMeterSessionType or {}
    local ok, src = pcall(DM.GetCombatSessionSourceFromType, sessions.Current or 1, kinds.DamageDone or 0, guid)
    if not ok or not Readable(src) or not Readable(src.combatSpells) then return nil end
    local list = src.combatSpells
    local n = #list
    if Secret(n) or type(n) ~= "number" then return nil end
    local out = {}
    for i = 1, n do
        local row = list[i]
        if Readable(row) then
            local id, amount = row.spellID, row.totalAmount
            if Secret(id) or Secret(amount) then return nil end
            if type(id) == "number" and type(amount) == "number" and amount > 0 then out[id] = (out[id] or 0) + amount end
        end
    end
    return out
end

local function Learn(counted, totals)
    local store = Learnt()
    for id, t in pairs(counted) do
        local real = totals[id]
        local base = t.ticks * t.desc
        if real and t.ticks >= 2 and base > 0 then
            local r = (real - t.upfront * t.casts) / base
            -- Far off: something else got mixed in (another rank, a proc).
            if r >= RATIO_MIN * 0.8 and r <= RATIO_MAX * 1.2 then
                r = math.max(RATIO_MIN, math.min(RATIO_MAX, r))
                local e = type(store[id]) == "table" and store[id] or { r = 1, n = 0 }
                local k = t.ticks
                e.r = (e.r * e.n + r * k) / (e.n + k)
                e.n = math.min(WEIGHT_CAP, e.n + k)
                store[id] = e
            end
        end
    end
end
DK.Learn = Learn

local function AfterFight()
    local now = GetTime()
    for key in pairs(dots) do Drop(key, now) end
    local counted = tally
    tally = {}
    if next(counted) == nil then return end
    local tries = 0
    local function Try()
        tries = tries + 1
        local totals = MeterTotals()
        if totals == false then return end
        if totals then Learn(counted, totals) return end
        if tries < 20 then C_Timer.After(0.5, Try) end
    end
    C_Timer.After(0.5, Try)
end

-- ---------------------------------------------------------------------
-- Drawing (secret-safe)
-- ---------------------------------------------------------------------
local function Short(n)
    if n >= 10000 then return string.format("%.0fk", n / 1000) end
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
    return tostring(math.floor(n + 0.5))
end

local function Overlay(bar, isTarget)
    local o = bar.__tmfDotKill
    if o then return o end
    local parent = bar:GetParent() or bar
    o = CreateFrame("Frame", nil, parent)
    o:SetAllPoints(bar)
    o:SetFrameLevel(bar:GetFrameLevel() + 3)
    o:SetClipsChildren(true)        -- the shade never leaves the bar
    o:EnableMouse(false)

    o.mark = CreateFrame("StatusBar", nil, o)
    o.mark:SetStatusBarTexture(WHITE)
    o.mark:SetMinMaxValues(0, 1)
    o.mark:SetValue(0)
    o.span = o.mark:GetStatusBarTexture()
    o.edge = o.mark:CreateTexture(nil, "OVERLAY")
    o.edge:SetTexture(WHITE)
    o.edge:SetWidth(1)

    -- Skull: a window as wide as the skull, beside the bar; inside, a very
    -- long bar (max = health, value = pending) whose fill end carries the
    -- skull. It reaches the window only when pending >= health.
    o.win = CreateFrame("Frame", nil, parent)
    o.win:SetClipsChildren(true)
    o.win:SetFrameLevel(bar:GetFrameLevel() + 4)
    o.win:Hide()
    o.skullBar = CreateFrame("StatusBar", nil, o.win)
    o.skullBar:SetStatusBarTexture(WHITE)
    o.skullBar:SetStatusBarColor(0, 0, 0, 0)
    o.skullBar:SetPoint("RIGHT", o.win, "RIGHT")
    o.skullBar:SetSize(SKULL_BAR, 4)
    o.skullBar:SetMinMaxValues(0, 1)
    o.skull = o.skullBar:CreateTexture(nil, "OVERLAY")
    o.skull:SetTexture(SKULL)
    o.skull:SetPoint("RIGHT", o.skullBar:GetStatusBarTexture(), "RIGHT")
    local ag = o.skull:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.45)
    a:SetDuration(0.6)
    a:SetSmoothing("IN_OUT")
    ag:SetLooping("BOUNCE")
    o.pulse = ag

    if isTarget then
        o.text = o:CreateFontString(nil, "OVERLAY")
        o.text:SetFont(FONT, 10, "OUTLINE")
        o.text:SetTextColor(1, 0.82, 0.35)
    end
    bar.__tmfDotKill = o
    return o
end

local function Hide(bar)
    local o = bar and bar.__tmfDotKill
    if o and (o:IsShown() or o.win:IsShown()) then
        o.pulse:Stop()
        o:Hide()
        o.win:Hide()
    end
end

local function Layout(o, bar, isTarget)
    local w, h = bar:GetWidth(), bar:GetHeight()
    if o.w == w and o.h == h then return end
    o.w, o.h = w, h
    local fill = bar:GetStatusBarTexture()
    local reverse = bar.GetReverseFill and bar:GetReverseFill()
    o.mark:ClearAllPoints()
    o.mark:SetSize(w, h)
    o.edge:ClearAllPoints()
    if reverse then
        o.mark:SetPoint("LEFT", fill, "LEFT")
        o.mark:SetReverseFill(false)
        o.edge:SetPoint("TOPRIGHT", o.span, "TOPRIGHT")
        o.edge:SetPoint("BOTTOMRIGHT", o.span, "BOTTOMRIGHT")
    else
        o.mark:SetPoint("RIGHT", fill, "RIGHT")
        o.mark:SetReverseFill(true)
        o.edge:SetPoint("TOPLEFT", o.span, "TOPLEFT")
        o.edge:SetPoint("BOTTOMLEFT", o.span, "BOTTOMLEFT")
    end
    local size = math.max(12, math.min(isTarget and 22 or 16, h + 6))
    o.win:SetSize(size, size)
    o.skull:SetSize(size, size)
    o.win:ClearAllPoints()
    if reverse then o.win:SetPoint("LEFT", bar, "RIGHT", 3, 0)
    else o.win:SetPoint("RIGHT", bar, "LEFT", -3, 0) end
    if o.text then
        o.text:ClearAllPoints()
        o.text:SetPoint("BOTTOMRIGHT", fill, "TOPRIGHT", 0, 1)
    end
end

local function Draw(bar, unit, isTarget)
    local db = DB()
    local pending = DK.Pending(unit)
    if pending <= 0 then Hide(bar) return end
    local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
    if not fill then Hide(bar) return end
    -- Secret values go straight to the widgets, Lua never looks at them.
    local okM, max = pcall(UnitHealthMax, unit)
    local okH, cur = pcall(UnitHealth, unit)
    if not (okM and okH) or max == nil or cur == nil then Hide(bar) return end
    local o = Overlay(bar, isTarget)
    Layout(o, bar, isTarget)

    o.mark:SetMinMaxValues(0, max)
    o.mark:SetValue(pending)
    local c = db.color or {}
    o.mark:SetStatusBarColor(c.r or 1, c.g or 0.72, c.b or 0.18, db.alpha or 0.55)
    o.edge:SetVertexColor(1, 1, 1, 0.8)

    if db.skull ~= false then
        o.skullBar:SetMinMaxValues(0, cur)
        o.skullBar:SetValue(pending)
        if not o.win:IsShown() then
            o.win:Show()
            if db.pulse ~= false then o.pulse:Play() end
        end
    else
        o.pulse:Stop()
        o.win:Hide()
    end

    if o.text then
        if db.text ~= false then
            o.text:SetText("-" .. Short(pending))
            o.text:Show()
        else
            o.text:Hide()
        end
    end
    o:Show()
end

-- ---------------------------------------------------------------------
-- Bars
-- ---------------------------------------------------------------------
local function Visible(f) return f and f.IsVisible and f:IsVisible() end

local function TargetBar()
    local f = _G.TomoMod_UF_target
    if Visible(f) and f.health and Visible(f.health) then return f.health end
    local b = _G.TargetFrameHealthBar or (_G.TargetFrame and _G.TargetFrame.healthbar)
    if Visible(b) then return b end
end

local function PlateBar(unit)
    local NP = TomoMod_Nameplates
    if NP and NP.PlateForUnit then
        local p = NP.PlateForUnit(unit)
        if p and p.health and Visible(p.health) then return p.health end
    end
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
    local uf = plate and plate.UnitFrame
    local b = uf and (uf.healthBar or uf.HealthBar)
    if Visible(b) then return b end
end

local function Alive(unit)
    if not UnitExists(unit) then return false end
    local ok, dead = pcall(UnitIsDead, unit)
    if ok and not Secret(dead) and dead then
        local key = KeyFor(unit)
        if key then Drop(key, GetTime()) end
        return false
    end
    return true
end

local plateUnits = {}
local drawn = {}

local function Pass()
    local db = DB()
    local now = {}
    if next(dots) ~= nil then
        if db.target ~= false and Alive("target") then
            local bar = TargetBar()
            if bar then Draw(bar, "target", true); now[bar] = true end
        end
        if db.plates ~= false then
            for unit in pairs(plateUnits) do
                if Alive(unit) then
                    local bar = PlateBar(unit)
                    if bar and not now[bar] then Draw(bar, unit, false); now[bar] = true end
                end
            end
        end
    end
    for bar in pairs(drawn) do
        if not now[bar] then Hide(bar) end
    end
    drawn = now
end

local function HideAll()
    for bar in pairs(drawn) do Hide(bar) end
    drawn = {}
end

-- ---------------------------------------------------------------------
-- Events (no combat log: Forever refuses it)
-- ---------------------------------------------------------------------
local frame = CreateFrame("Frame")
local ticker

frame:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        spellID = Plain(spellID)
        if type(spellID) == "number" then OnCast(spellID) end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        plateUnits[unit] = true
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        plateUnits[unit] = nil
        -- Tracked by its plate: the mob is out of sight, its key goes.
        local key = "plate:" .. tostring(unit)
        if dots[key] then Drop(key, GetTime()) end
        local bar = PlateBar(unit)
        if bar then Hide(bar); drawn[bar] = nil end
    elseif event == "PLAYER_REGEN_ENABLED" then
        AfterFight()
    elseif event == "PLAYER_ENTERING_WORLD" then
        wipe(dots)
        wipe(tally)
    end
end)

local function Start()
    pcall(frame.RegisterUnitEvent, frame, "UNIT_SPELLCAST_SUCCEEDED", "player")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do
        pcall(frame.RegisterEvent, frame, e)
    end
    wipe(plateUnits)
    if C_NamePlate and C_NamePlate.GetNamePlates then
        for _, p in ipairs(C_NamePlate.GetNamePlates() or {}) do
            local u = Plain(p.namePlateUnitToken or (p.UnitFrame and p.UnitFrame.unit))
            if u then plateUnits[u] = true end
        end
    end
    if not ticker then ticker = C_Timer.NewTicker(PERIOD, function() pcall(Pass) end) end
end

local function Stop()
    frame:UnregisterAllEvents()
    if ticker then ticker:Cancel(); ticker = nil end
    wipe(dots)
    HideAll()
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function DK.ApplySettings()
    for bar in pairs(drawn) do
        if bar.__tmfDotKill then bar.__tmfDotKill.w = nil end
    end
    if DK.IsActive() then Start(); pcall(Pass) else Stop() end
end

function DK.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    DK.ApplySettings()
end

--- Forget what the damage meter taught this character.
function DK.Reset()
    if type(TomoModForeverCharDB) == "table" then TomoModForeverCharDB.dotKill = nil end
    wipe(parsed)
end

local function Report()
    local P = "|cffffd100TomoModForever|r "
    local n = 0
    for id, e in pairs(Learnt()) do
        if type(e) == "table" then
            n = n + 1
            print(P .. tostring(SpellName(id) or id) .. " (" .. id .. ") x" .. string.format("%.2f", e.r or 1))
        end
    end
    if n == 0 then
        print(P .. "DoT: " .. T("rien d'appris encore (après un combat).", "nothing learnt yet (after a fight)."))
    end
    for _, list in pairs(dots) do
        for id, d in pairs(list) do
            print(P .. tostring(SpellName(id) or id) .. "  " .. string.format("%.1f x %d / %.0f s", d.tick * Ratio(id), d.ticks, d.every)
                .. "  " .. string.format("%.1f s", math.max(0, d.expires - GetTime())))
        end
    end
    if UnitExists("target") then print(P .. "target: -" .. Short(DK.Pending("target"))) end
end

function DK.Initialize()
    local db = DB()
    if not db then return end
    SLASH_TMFDOT1 = "/tmfdot"
    SlashCmdList.TMFDOT = function(msg)
        msg = (msg or ""):lower()
        if not DK.Expert() then
            print("|cffffd100TomoModForever|r " .. T("L'achèvement par DoT est réservé au mode expert (bouton Mode expert en haut de la fenêtre d'options).",
                "DoT finish is an expert-mode feature (Expert mode button at the top of the settings window)."))
            return
        end
        if msg == "reset" then DK.Reset(); print("|cffffd100TomoModForever|r DoT: reset.") return end
        Report()
    end
    if DK.IsActive() then Start() end
end
