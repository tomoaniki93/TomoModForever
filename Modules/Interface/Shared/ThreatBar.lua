-- =====================================================================
-- Shared/ThreatBar.lua -- threat bar for the TMF and Forever looks (1.4.3)
-- =====================================================================
-- The Animation HUD draws its threat gauge as an arc of the halo
-- (AnimHUD/Signs.lua). The TMF and Forever looks have no halo: this is
-- the same gauge as a plain horizontal bar, same rules, same colours.
--
-- Shown in combat against an attackable target, when someone else could
-- be holding it: in a group, or with a pet out (solo it would only ever
-- say "you have aggro").
--   level 0 calm, 1 getting close, 2 about to change hands, 3 alarm
-- Tank mode reads it the other way round: holding the target is calm,
-- "SLIPPING" when someone is above you, "LOST" when it left you.
--
-- Expert mode only, like DoT finish and the TMF action bars: it runs when
-- it is on AND the settings window is in expert mode
-- (TomoModForeverDB.configGUI.expert) AND the unit frames use the TMF or
-- Forever look (the Animation look keeps its own gauge). K.SetExpert and
-- the look selector call TB.ApplySettings, so it follows at once.
--
-- Nothing protected: a plain frame, threat values the game hands out as
-- secret are not compared (the bar is then full, without a percentage).
-- =====================================================================

TomoMod_ThreatBar = TomoMod_ThreatBar or {}
local TB = TomoMod_ThreatBar

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT  = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local W, H  = 200, 12

local COLORS = {
    [0] = { 0.45, 0.86, 0.52 }, [1] = { 0.96, 0.82, 0.28 },
    [2] = { 1.00, 0.55, 0.15 }, [3] = { 0.96, 0.22, 0.18 },
}

local function T(fr, en) return GetLocale() == "frFR" and fr or en end
-- Tank mode words, in the six languages (Locales/Locale_143.lua).
local function Word(key, fr, en)
    local L = TomoMod_L
    local v = L and rawget(L, key)
    return type(v) == "string" and v or T(fr, en)
end
local function DB() return TomoModForeverDB and TomoModForeverDB.threatBar end
local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end
local function Num(v) return type(v) == "number" and not Secret(v) and v or nil end
local function Flag(v) if Secret(v) then return false end return v and true or false end

--- The settings window is in expert mode (the only place it is offered).
function TB.Expert()
    -- [2.1.0] No more simple / expert mode: the module's own switch in
    -- the module list decides alone.
    return true
end

--- The unit frames use a look without its own gauge (TMF or Forever).
function TB.LookFits()
    local uf = TomoModForeverDB and TomoModForeverDB.unitFrames
    return type(uf) == "table" and uf.enabled ~= false and uf.style ~= "animation"
end

--- On in the settings, expert mode, TMF or Forever look.
function TB.IsActive()
    local db = DB()
    return (db and db.enabled and TB.Expert() and TB.LookFits()) and true or false
end

-- ---------------------------------------------------------------------
-- Frame
-- ---------------------------------------------------------------------
local bar, unlocked
local inCombat = false

local function Place()
    local db = DB()
    local p = db and db.pos
    bar:ClearAllPoints()
    if p and p.point then
        bar:SetPoint(p.point, UIParent, p.relativePoint or p.point, p.x or 0, p.y or 0)
    else
        bar:SetPoint("CENTER", UIParent, "CENTER", 0, -170)
    end
end

local function Create()
    if bar then return bar end
    bar = CreateFrame("Frame", "TomoMod_ThreatBarFrame", UIParent)
    bar:SetSize(W, H)
    bar:SetFrameStrata("MEDIUM")
    bar:Hide()

    -- 1 px dark border around a dim track.
    local border = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetTexture(WHITE)
    border:SetVertexColor(0, 0, 0, 0.9)
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(WHITE)
    bg:SetVertexColor(0.12, 0.12, 0.12, 0.75)
    bg:SetAllPoints()

    bar.sb = CreateFrame("StatusBar", nil, bar)
    bar.sb:SetAllPoints()
    bar.sb:SetStatusBarTexture(WHITE)
    bar.sb:SetMinMaxValues(0, 100)
    bar.sb:SetValue(0)

    bar.glow = bar:CreateTexture(nil, "OVERLAY")
    bar.glow:SetTexture(WHITE)
    bar.glow:SetBlendMode("ADD")
    bar.glow:SetPoint("TOPLEFT", -2, 2)
    bar.glow:SetPoint("BOTTOMRIGHT", 2, -2)
    bar.glow:SetAlpha(0)
    bar.pulse = bar.glow:CreateAnimationGroup()
    bar.pulse:SetLooping("BOUNCE")
    bar.beat = bar.pulse:CreateAnimation("Alpha")
    bar.beat:SetFromAlpha(0)
    bar.beat:SetToAlpha(0.35)
    bar.beat:SetSmoothing("IN_OUT")

    bar.text = bar.sb:CreateFontString(nil, "OVERLAY")
    bar.text:SetFont(FONT, 10, "OUTLINE")
    bar.text:SetPoint("CENTER", bar, "CENTER", 0, 0)

    local U = TomoMod_Utils
    if U and U.SetupDraggable then
        U.SetupDraggable(bar, function()
            local db = DB()
            if db and U.SaveFramePosition then
                db.pos = db.pos or {}
                U.SaveFramePosition(bar, db.pos)
            end
        end, T("Barre de menace", "Threat bar"))
    end
    Place()
    return bar
end

local function Paint(level, value, text)
    local c = COLORS[level]
    bar.sb:SetStatusBarColor(c[1], c[2], c[3])
    bar.glow:SetVertexColor(c[1], c[2], c[3])
    bar.text:SetTextColor(1, 1, 1)
    bar.sb:SetValue(value)
    bar.text:SetText(text or "")
end

local function WritePct(pct) bar.text:SetFormattedText("%d%%", pct) end

-- ---------------------------------------------------------------------
-- Update
-- ---------------------------------------------------------------------
local function Update()
    if not bar then return end
    if unlocked then return end          -- the preview stays put while moving
    local db = DB()
    local status, pct, _
    local show = TB.IsActive() and inCombat and UnitDetailedThreatSituation
        and Flag(UnitExists("target")) and Flag(UnitCanAttack("player", "target"))
        and (Flag(IsInGroup()) or Flag(UnitExists("pet")))
    if show then
        _, status, pct = UnitDetailedThreatSituation("player", "target")
        status = Num(status)
        show = status ~= nil             -- nil: not on this target's threat list
    end
    if not show then
        if bar.level ~= nil or bar:IsShown() then
            bar.level = nil
            bar.pulse:Stop()
            bar:Hide()
        end
        return
    end

    -- status: 0 below the tank, 1 above the tank but not targeted yet,
    -- 2 targeted but someone is higher, 3 targeted and on top.
    local level, label
    local p = Num(pct)
    if db.tankMode then
        if status == 3 then level = 0
        elseif status == 2 then level, label = 2, Word("tb_slipping", "FRAGILE", "SLIPPING")
        else level, label = 3, Word("tb_lost", "PERDU", "LOST") end
    else
        if status >= 2 then level, label = 3, "AGGRO"
        elseif status == 1 then level = 2
        elseif p and p >= 70 then level = 1
        else level = 0 end
    end

    Paint(level, p or 100, label)
    if not label and type(pct) == "number" then
        if not pcall(WritePct, pct) then bar.text:SetText("") end
    end

    if level ~= bar.level then
        bar.level = level
        bar.pulse:Stop()
        bar.glow:SetAlpha(0)
        if level >= 2 then
            bar.beat:SetDuration(level == 3 and 0.28 or 0.55)   -- the alarm beats faster
            bar.pulse:Play()
        end
    end
    bar:Show()
end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then inCombat = false end
    Update()
end)

local function Start()
    Create()
    inCombat = InCombatLockdown() and true or false
    for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
                         "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    pcall(ev.RegisterUnitEvent, ev, "UNIT_THREAT_SITUATION_UPDATE", "player")
    pcall(ev.RegisterUnitEvent, ev, "UNIT_THREAT_LIST_UPDATE", "target")
    pcall(ev.RegisterUnitEvent, ev, "UNIT_PET", "player")
    Update()
end

local function Stop()
    ev:UnregisterAllEvents()
    if bar and not unlocked then
        bar.level = nil
        bar.pulse:Stop()
        bar:Hide()
    end
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function TB.ApplySettings()
    if TB.IsActive() then Start() else Stop() end
end

function TB.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    TB.ApplySettings()
end

function TB.ResetPosition()
    local db = DB()
    if not db then return end
    db.pos = nil
    if bar then Place() end
end

--- Layout mode: an example bar to drag.
local function Unlock()
    unlocked = true
    Create()
    Place()
    bar.pulse:Stop()
    bar.glow:SetAlpha(0)
    Paint(1, 72, T("Menace", "Threat"))
    bar:Show()
    if bar.SetLocked then bar:SetLocked(false) end
end

local function Lock()
    unlocked = false
    if not bar then return end
    if bar.SetLocked then bar:SetLocked(true) end
    bar.level = nil
    bar:Hide()
    Update()
end

function TB.Initialize()
    if not DB() then return end
    local M = TomoMod_Movers
    if M and M.RegisterEntry then
        M.RegisterEntry({
            id       = "threatBar",   -- 2.0 edit mode: native element of the same id
            label    = T("Barre de menace", "Threat bar"),
            unlock   = Unlock,
            lock     = Lock,
            isActive = function() return TB.IsActive() end,
        })
    end
    TB.ApplySettings()
end
