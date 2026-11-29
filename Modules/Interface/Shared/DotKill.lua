-- =====================================================================
-- Shared/DotKill.lua -- what your DoTs will still deal (1.4.3)
-- =====================================================================
-- Idea from the addon "Does It Die", written anew for TMF and Forever.
--
-- On the target's health bar (TMF's, or the game's when TMF frames are
-- off) and on enemy nameplates, the part of the health your running
-- damage-over-time effects will still take is shaded, from the end of the
-- fill backwards. When they are enough to finish the unit, a skull shows
-- beside the bar: you can move on to the next one.
--
-- How the damage is known. Each DoT of yours (and of your pet) is learnt
-- from the combat log: its last tick (SPELL_PERIODIC_DAMAGE) and the time
-- between two ticks, per spell ID (a rank on Forever), kept per character
-- in TomoModForeverCharDB.dotKill since it follows your gear. Before the
-- first tick of a spell ever seen, the debuff's tooltip gives a first
-- guess ("22 Shadow damage every 3 sec."). What remains is then
-- ticks left (time left / interval) x tick, summed over your DoTs.
--
-- Health. When the game gives real health values they are used. When it
-- gives a percentage (max 100), the unit's real health is estimated from
-- the damage seen on it in the combat log against the percentage it lost.
--
-- Nothing protected is touched: a plain frame laid over the health bar.
-- Values the game hands out as secret are skipped.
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
local PERIOD = 0.2

-- Tick interval before one is learnt. Most DoTs tick every 3 s on
-- Forever; these spells (all their ranks share the name) tick every 2.
local TWO_SECONDS = {
    [980] = true,   -- Curse of Agony
    [1943] = true,  -- Rupture
    [1079] = true,  -- Rip
    [5570] = true,  -- Insect Swarm
}

local function DB() return TomoModForeverDB and TomoModForeverDB.dotKill end
local function T(fr, en) return GetLocale() == "frFR" and fr or en end

--- The settings window is in expert mode (the only place it is offered).
function DK.Expert()
    local g = TomoModForeverDB and TomoModForeverDB.configGUI
    return type(g) == "table" and g.expert == true
end

--- Turned on in the settings AND the window in expert mode.
function DK.IsActive()
    local db = DB()
    return (db and db.enabled and DK.Expert()) and true or false
end
local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end
local function Num(v) return type(v) == "number" and not Secret(v) and v or nil end

-- ---------------------------------------------------------------------
-- What each DoT deals (learnt)
-- ---------------------------------------------------------------------
local function Learnt()
    if type(TomoModForeverCharDB) ~= "table" then TomoModForeverCharDB = {} end
    local t = TomoModForeverCharDB.dotKill
    if type(t) ~= "table" then t = {}; TomoModForeverCharDB.dotKill = t end
    return t
end

local twoNames                  -- localized names of TWO_SECONDS spells
local function DefaultInterval(spellID, name)
    if TWO_SECONDS[spellID] then return 2 end
    if not twoNames then
        twoNames = {}
        for id in pairs(TWO_SECONDS) do
            local n = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and GetSpellInfo(id))
            if n then twoNames[n] = true end
        end
    end
    if name and twoNames[name] then return 2 end
    return 3
end

local myGUID, petGUID
local lastTick = {}             -- [destGUID .. ":" .. spellID] = GetTime()

local function OnPeriodic(dest, spellID, amount)
    local now = GetTime()
    local t = Learnt()
    local e = t[spellID]
    if type(e) ~= "table" then e = {}; t[spellID] = e end
    e.tick = amount
    local key = dest .. ":" .. spellID
    local last = lastTick[key]
    if last then
        local dt = now - last
        if dt > 0.8 and dt < 6 then
            -- Rounded to a tenth, eased: one late tick does not move it far.
            dt = math.floor(dt * 10 + 0.5) / 10
            e.every = e.every and (e.every * 0.7 + dt * 0.3) or dt
        end
    end
    lastTick[key] = now
end

-- ---------------------------------------------------------------------
-- Real health of units the game shows in percent
-- ---------------------------------------------------------------------
local seen = {}                 -- [guid] = { dmg, pct0 } since first seen

local function OnDamage(dest, amount)
    local s = seen[dest]
    if s then s.dmg = s.dmg + amount end
end

local function Health(unit)
    local cur, max = Num(UnitHealth(unit)), Num(UnitHealthMax(unit))
    if not (cur and max and max > 0) then return nil end
    if max ~= 100 or UnitIsUnit(unit, "player") then return cur, max end
    local guid = UnitGUID(unit)
    if not guid or Secret(guid) then return nil end
    local s = seen[guid]
    if not s then
        seen[guid] = { dmg = 0, pct0 = cur }
        return nil
    end
    local lost = s.pct0 - cur
    if lost < 3 or s.dmg <= 0 then return nil end
    local realMax = s.dmg * 100 / lost
    return cur * realMax / 100, realMax
end

-- ---------------------------------------------------------------------
-- What the DoTs on a unit will still deal
-- ---------------------------------------------------------------------
local function TooltipGuess(unit, aura)
    if not (C_TooltipInfo and C_TooltipInfo.GetUnitDebuffByAuraInstanceID and aura.auraInstanceID) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetUnitDebuffByAuraInstanceID, unit, aura.auraInstanceID)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
    for i = 2, #data.lines do
        local text = data.lines[i] and data.lines[i].leftText
        if type(text) == "string" and not Secret(text) then
            local nums = {}
            for n in text:gsub("(%d)[,%.%s](%d%d%d)", "%1%2"):gmatch("%d+%.?%d*") do nums[#nums + 1] = tonumber(n) end
            if nums[1] and nums[1] > 0 then
                local dur = Num(aura.duration) or 0
                local every = DefaultInterval(aura.spellId, aura.name)
                local n2 = nums[2]
                if n2 and dur > 0 and math.abs(n2 - dur) < 0.6 then
                    return nums[1] * every / dur, every      -- "N damage over D sec"
                elseif n2 and n2 > 0 and n2 <= 10 then
                    return nums[1], n2                        -- "N damage every T sec"
                end
                return nums[1], every
            end
        end
    end
    return nil
end

local guessCache = {}           -- [spellID] = { tick, every } from tooltips

local function ForAura(unit, aura, now)
    local src = aura.sourceUnit
    if src ~= "player" and src ~= "pet" then return 0 end
    local id = Num(aura.spellId)
    local expires = Num(aura.expirationTime)
    if not id or not expires or expires <= 0 then return 0 end
    local left = expires - now
    if left <= 0 then return 0 end
    local e = Learnt()[id]
    local tick = e and e.tick
    local every = e and e.every
    if not tick then
        local g = guessCache[id]
        if not g then
            local t, ev = TooltipGuess(unit, aura)
            g = { t or false, ev }
            guessCache[id] = g
        end
        tick, every = g[1] or nil, every or g[2]
    end
    if not tick or tick <= 0 then return 0 end
    every = every or DefaultInterval(id, aura.name)
    local ticks = math.floor((left + 0.05) / every)
    return ticks * tick
end

local function AuraAt(unit, i)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
        return ok and a or nil
    end
    if UnitDebuff then
        local name, _, count, _, duration, expirationTime, source, _, _, spellId = UnitDebuff(unit, i)
        if not name then return nil end
        return { name = name, applications = count, duration = duration, expirationTime = expirationTime,
                 sourceUnit = source, spellId = spellId }
    end
end

--- Damage the player's and pet's DoTs will still deal to unit.
function DK.Pending(unit)
    local now = GetTime()
    local total = 0
    for i = 1, 40 do
        local a = AuraAt(unit, i)
        if not a then break end
        total = total + ForAura(unit, a, now)
    end
    return total
end

-- ---------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------
local function Short(n)
    if n >= 10000 then return string.format("%.0fk", n / 1000) end
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
    return tostring(math.floor(n + 0.5))
end

local function Overlay(bar, withText)
    local o = bar.__tmfDotKill
    if o then return o end
    -- On the bar's parent: TMF nameplate bars clip their children, and the
    -- skull sits outside the bar.
    o = CreateFrame("Frame", nil, bar:GetParent() or bar)
    o:SetAllPoints(bar)
    o:SetFrameLevel(bar:GetFrameLevel() + 3)
    o:EnableMouse(false)

    o.fill = o:CreateTexture(nil, "ARTWORK", nil, 1)
    o.fill:SetTexture(WHITE)
    o.edge = o:CreateTexture(nil, "ARTWORK", nil, 2)
    o.edge:SetTexture(WHITE)
    o.edge:SetWidth(1)

    o.skull = o:CreateTexture(nil, "OVERLAY")
    o.skull:SetTexture(SKULL)
    o.skull:Hide()
    local ag = o.skull.CreateAnimationGroup and o.skull:CreateAnimationGroup()
    if ag then
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1)
        a:SetToAlpha(0.45)
        a:SetDuration(0.6)
        a:SetSmoothing("IN_OUT")
        ag:SetLooping("BOUNCE")
        o.pulse = ag
    end

    if withText then
        o.text = o:CreateFontString(nil, "OVERLAY")
        o.text:SetFont(FONT, 10, "OUTLINE")
        o.text:SetTextColor(1, 0.82, 0.35)
    end
    bar.__tmfDotKill = o
    return o
end

local function Hide(bar)
    local o = bar and bar.__tmfDotKill
    if o and o:IsShown() then
        if o.pulse then o.pulse:Stop() end
        o:Hide()
    end
end

local function Draw(bar, unit, isTarget)
    local db = DB()
    local pending = DK.Pending(unit)
    if pending <= 0 then Hide(bar) return end
    local cur, max = Health(unit)
    if not cur or cur <= 0 then Hide(bar) return end
    local w = bar:GetWidth()
    if not w or w <= 0 then Hide(bar) return end

    local o = Overlay(bar, isTarget)
    local kills = pending >= cur
    local part = math.min(pending, cur)
    local reverse = bar.GetReverseFill and bar:GetReverseFill()
    local from = (cur - part) / max * w        -- where health will stop
    local to = cur / max * w                   -- the end of the fill
    local c = db.color or {}
    local r, g, b, a = c.r or 1, c.g or 0.72, c.b or 0.18, db.alpha or 0.55
    if kills then r, g, b = 1, 0.25, 0.2 end

    o.fill:ClearAllPoints()
    o.edge:ClearAllPoints()
    if reverse then
        o.fill:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -from, 0)
        o.fill:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -from, 0)
        o.edge:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -from, 0)
        o.edge:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -from, 0)
    else
        o.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", from, 0)
        o.fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", from, 0)
        o.edge:SetPoint("TOPLEFT", bar, "TOPLEFT", from, 0)
        o.edge:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", from, 0)
    end
    o.fill:SetWidth(math.max(1, to - from))
    o.fill:SetVertexColor(r, g, b, a)
    o.edge:SetVertexColor(1, 1, 1, kills and 0 or 0.8)

    local h = bar:GetHeight() or 12
    local size = math.max(12, math.min(isTarget and 22 or 16, h + 6))
    o.skull:SetSize(size, size)
    o.skull:ClearAllPoints()
    if reverse then o.skull:SetPoint("LEFT", bar, "RIGHT", 3, 0)
    else o.skull:SetPoint("RIGHT", bar, "LEFT", -3, 0) end
    if kills and db.skull ~= false then
        if not o.skull:IsShown() then
            o.skull:Show()
            if o.pulse and db.pulse ~= false then o.pulse:Play() end
        end
    else
        if o.pulse then o.pulse:Stop() end
        o.skull:SetAlpha(1)
        o.skull:Hide()
    end

    if o.text then
        if db.text ~= false then
            o.text:ClearAllPoints()
            o.text:SetPoint("BOTTOM", o.fill, "TOP", 0, 1)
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

local plateUnits = {}           -- [unit] = true while its nameplate is up
local drawn = {}                -- [bar] = true when drawn on the last pass

local function Pass()
    local db = DB()
    local now = {}
    if db.target ~= false and UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target") then
        local bar = TargetBar()
        if bar then Draw(bar, "target", true); now[bar] = true end
    end
    if db.plates ~= false then
        for unit in pairs(plateUnits) do
            if UnitExists(unit) and UnitCanAttack("player", unit) and not UnitIsDead(unit) then
                local bar = PlateBar(unit)
                if bar and not now[bar] then Draw(bar, unit, false); now[bar] = true end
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
-- Events
-- ---------------------------------------------------------------------
local frame = CreateFrame("Frame")
local ticker

local DAMAGE = { SWING_DAMAGE = 12, RANGE_DAMAGE = 15, SPELL_DAMAGE = 15, SPELL_PERIODIC_DAMAGE = 15 }

frame:SetScript("OnEvent", function(_, event, unit)
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
        local _, sub, _, src, _, _, _, dest, _, _, _, a12, _, _, a15 = CombatLogGetCurrentEventInfo()
        local at = DAMAGE[sub]
        if not at or not dest then return end
        local amount = Num(at == 12 and a12 or a15)
        if not amount or amount <= 0 then return end
        if seen[dest] then OnDamage(dest, amount) end
        if sub == "SPELL_PERIODIC_DAMAGE" and (src == myGUID or (petGUID and src == petGUID)) then
            local spellID = Num(a12)
            if spellID then OnPeriodic(dest, spellID, amount) end
        end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        plateUnits[unit] = true
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        plateUnits[unit] = nil
        local bar = PlateBar(unit)
        if bar then Hide(bar); drawn[bar] = nil end
    elseif event == "UNIT_PET" then
        petGUID = UnitGUID("pet")
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- Out of combat: forget the percentage estimates and tick times.
        wipe(seen)
        wipe(lastTick)
    end
end)

local EVENTS = { "COMBAT_LOG_EVENT_UNFILTERED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_ENABLED" }

local function Start()
    myGUID = UnitGUID("player")
    petGUID = UnitGUID("pet")
    for _, e in ipairs(EVENTS) do pcall(frame.RegisterEvent, frame, e) end
    pcall(frame.RegisterUnitEvent, frame, "UNIT_PET", "player")
    wipe(plateUnits)
    if C_NamePlate and C_NamePlate.GetNamePlates then
        for _, p in ipairs(C_NamePlate.GetNamePlates() or {}) do
            local u = p.namePlateUnitToken or (p.UnitFrame and p.UnitFrame.unit)
            if u then plateUnits[u] = true end
        end
    end
    if not ticker then ticker = C_Timer.NewTicker(PERIOD, function() pcall(Pass) end) end
end

local function Stop()
    frame:UnregisterAllEvents()
    if ticker then ticker:Cancel(); ticker = nil end
    HideAll()
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function DK.ApplySettings()
    if DK.IsActive() then Start(); pcall(Pass) else Stop() end
end

function DK.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    DK.ApplySettings()
end

--- Forget the learnt ticks of this character.
function DK.Reset()
    if type(TomoModForeverCharDB) == "table" then TomoModForeverCharDB.dotKill = {} end
    wipe(guessCache)
end

function DK.Initialize()
    local db = DB()
    if not db then return end
    SLASH_TMFDOT1 = "/tmfdot"
    SlashCmdList.TMFDOT = function(msg)
        msg = (msg or ""):lower()
        local P = "|cffffd100TomoModForever|r "
        if not DK.Expert() then
            print(P .. T("L'achèvement par DoT est réservé au mode expert (bouton Mode expert en haut de la fenêtre d'options).",
                         "DoT finish is an expert-mode feature (Expert mode button at the top of the settings window)."))
            return
        end
        if msg == "reset" then DK.Reset(); print(P .. "DoT: reset.") return end
        local n = 0
        for id, e in pairs(Learnt()) do
            n = n + 1
            local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and GetSpellInfo(id)) or id
            print(P .. tostring(name) .. " (" .. id .. ") : " .. tostring(e.tick) .. " / " .. string.format("%.1f", e.every or DefaultInterval(id)) .. " s")
        end
        if UnitExists("target") then
            local cur, max = Health("target")
            print(P .. "target: " .. Short(DK.Pending("target")) .. " / " .. (cur and Short(cur) or "?") .. " (" .. (max and Short(max) or "?") .. ")")
        end
        if n == 0 then print(P .. "DoT: nothing learnt yet.") end
    end
    if DK.IsActive() then Start() end
end
