-- =====================================
-- Units/UnitFrame.lua — Moteur UnitFrame basé sur oUF
-- TomoMod v2.6.0 — Remplace le moteur hardcodé par oUF
-- Supports: player, target, targettarget, pet, focus
-- =====================================

TomoMod_UnitFrames = TomoMod_UnitFrames or {}
local UF = TomoMod_UnitFrames
local E  = TomoMod_UFElements

-- [PERF] Local caching des API WoW hot-path
local UnitExists                  = UnitExists
local UnitHealth                  = UnitHealth
local UnitHealthMax               = UnitHealthMax
local UnitGetTotalAbsorbs         = UnitGetTotalAbsorbs
local UnitName                    = UnitName
local UnitLevel                   = UnitLevel
local UnitIsPlayer                = UnitIsPlayer
local UnitIsGroupLeader           = UnitIsGroupLeader
local UnitThreatSituation         = UnitThreatSituation
local UnitDetailedThreatSituation = UnitDetailedThreatSituation
local UnitThreatPercentageOfLead  = UnitThreatPercentageOfLead
local GetRaidTargetIndex          = GetRaidTargetIndex
local SetRaidTargetIconTexture    = SetRaidTargetIconTexture
local GetThreatStatusColor        = GetThreatStatusColor
local pairs, wipe                 = pairs, wipe

-- Table des frames par unit (remplie dans Initialize)
local frames      = {}
local isLocked    = true
local initialized = false

-- =====================================
-- RAID ICON COORDS
-- =====================================
local raidIconCoords = {
    [1] = { 0,    0.25, 0,    0.25 },  -- Star
    [2] = { 0.25, 0.5,  0,    0.25 },  -- Circle
    [3] = { 0.5,  0.75, 0,    0.25 },  -- Diamond
    [4] = { 0.75, 1,    0,    0.25 },  -- Triangle
    [5] = { 0,    0.25, 0.25, 0.5  },  -- Moon
    [6] = { 0.25, 0.5,  0.25, 0.5  },  -- Square
    [7] = { 0.5,  0.75, 0.25, 0.5  },  -- Cross
    [8] = { 0.75, 1,    0.25, 0.5  },  -- Skull
}

-- =====================================
-- UPDATE FUNCTIONS
-- Inchangées vs v2.5 — utilisent frame.health / frame.power (aliases oUF).
-- SetMinMaxValues/SetValue sont C-side et acceptent les secret numbers TWW.
-- =====================================

-- =====================================
-- ANIMATIONS (1.1.0)
-- =====================================
local function IsSecret(v)
    return TomoMod_Utils and TomoMod_Utils.IsSecret and TomoMod_Utils.IsSecret(v) or false
end

-- Damage trail: catch up 0.4 s after the last change, eased C-side. A new
-- unit in the frame (target swap) snaps instead of draining from the old
-- unit's health.
local function UpdateHealthTrail(frame, unit, current, max, same)
    local trail = frame.health and frame.health.trail
    if not (trail and trail:IsShown()) then return end
    TomoMod_UFElements.TrailTo(trail, current, max, same)
end

-- Low health: a red frame breathes around the player frame under the
-- threshold. Needs readable numbers; when the client hides them the
-- warning simply stays off rather than guessing.
local function UpdateLowHealth(frame, current, max)
    local db = TomoModForeverDB.unitFrames
    local on = false
    if db.lowHealthPulse ~= false and not IsSecret(current) and not IsSecret(max)
        and type(current) == "number" and type(max) == "number" and max > 0 and current > 0 then
        on = (current / max * 100) <= (db.lowHealthPct or 30)
    end
    local glow = frame._tmLowGlow
    if not glow then
        if not on then return end
        glow = CreateFrame("Frame", nil, frame)
        glow:SetPoint("TOPLEFT", -4, 4)
        glow:SetPoint("BOTTOMRIGHT", 4, -4)
        glow:SetFrameLevel(frame:GetFrameLevel() + 8)
        local fill = glow:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints()
        fill:SetColorTexture(1, 0.1, 0.05, 0.10)
        local function Edge(a, b, horiz)
            local t = glow:CreateTexture(nil, "OVERLAY")
            t:SetColorTexture(1, 0.15, 0.08, 1)
            t:SetPoint(a); t:SetPoint(b)
            if horiz then t:SetHeight(2) else t:SetWidth(2) end
        end
        Edge("TOPLEFT", "TOPRIGHT", true); Edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
        Edge("TOPLEFT", "BOTTOMLEFT", false); Edge("TOPRIGHT", "BOTTOMRIGHT", false)
        glow:Hide()
        frame._tmLowGlow = glow
    end
    local pulse = TomoMod_Utils.Pulse and TomoMod_Utils.Pulse(glow, 0.15, 1, 0.9)
    if on then
        if not glow:IsShown() then glow:Show() end
        if pulse and not pulse:IsPlaying() then pulse:Play() end
    elseif glow:IsShown() then
        if pulse then pulse:Stop() end
        glow:Hide()
    end
end

local function UpdateHealth(frame)
    if not frame or not frame.health or not frame.unit then return end
    if not UnitExists(frame.unit) then return end

    local unit     = frame.unit
    local settings = TomoModForeverDB.unitFrames[unit]
    if not settings then return end

    local current = UnitHealth(unit)
    local max     = UnitHealthMax(unit)

    -- C-side — acceptent les secret numbers nativement
    -- [1.3.7] The fill glides (same unit), the heal gain jumps at once.
    local same = TomoMod_UFElements.SameUnit(frame.health, unit)
    frame.health:SetMinMaxValues(0, max)
    TomoMod_UFElements.SetBarValue(frame.health, current, same and TomoMod_UFElements.SmoothOn())
    local gain = frame.health.gain
    if gain and gain:IsShown() then
        gain:SetMinMaxValues(0, max)
        gain:SetValue(current)
    end
    UpdateHealthTrail(frame, unit, current, max, same)
    if unit == "player" then UpdateLowHealth(frame, current, max) end

    -- Couleur
    --
    -- [12.1] C-side class colour first. GetHealthColor below falls back to
    -- a faction colour when the class is hidden, which is correct but loses
    -- the class colour on exactly the units a dungeon is full of.
    local painted = settings.useClassColor and UnitIsPlayer(unit)
        and TomoMod_Utils and TomoMod_Utils.ApplyClassColor
        and TomoMod_Utils.ApplyClassColor(frame.health, unit, "SetStatusBarColor")
    if not painted then
        local r, g, b = E.GetHealthColor(unit, settings)
        frame.health:SetStatusBarColor(r, g, b, 1)
    end

    -- Astral Forge custom health bars use the exact same secret-safe values:
    -- no percentage or arithmetic is performed in Lua.
    local UFE = TomoMod_UFElements
    if UFE and UFE.RefreshCustomBarsSource and type(settings.elements) == "table" then
        UFE.RefreshCustomBarsSource(frame, settings.elements, "health", current, max)
    end

    -- Texte de santé (SetFormattedText est C-side — zéro taint Lua)
    if settings.showHealthText and frame.health.text then
        -- Look "Forever": "current / max", as on the classic frames.
        local fmt = (UF.IsForeverStyle and UF.IsForeverStyle()) and "current_max" or settings.healthTextFormat
        E.SetHealthText(frame.health.text, current, max, fmt, unit)
        if frame.health.nameText then
            frame.health.nameText:Show()
        end
    else
        frame.health.text:SetText("")
    end
end

local function UpdateAbsorb(frame)
    if not frame or not frame.absorb then return end
    if not UnitExists(frame.unit) then return end

    local absorb = UnitGetTotalAbsorbs(frame.unit)
    local max    = UnitHealthMax(frame.unit)

    frame.absorb:SetMinMaxValues(0, max)
    frame.absorb:SetValue(absorb)
    frame.absorb:Show()
end

local function UpdateName(frame)
    if not frame or not frame.health or not frame.health.nameText then return end
    if not UnitExists(frame.unit) then return end

    -- Look "Forever": the strip always carries the name (even with
    -- "show name" off in the TMF settings), level on the medallion.
    if UF.IsForeverStyle and UF.IsForeverStyle() and (frame._fv or frame._fa) then
        UF.ForeverUpdate(frame)
        return
    end

    local settings = TomoModForeverDB.unitFrames[frame.unit]
    if not settings or not settings.showName then
        frame.health.nameText:SetText("")
        return
    end

    -- Nom toujours en blanc pour rester lisible sur n'importe quelle
    -- couleur de barre de santé (couleur de classe, dégradé, etc.)
    frame.health.nameText:SetTextColor(1, 1, 1, 0.95)

    -- TWW: name = secret string → troncature via clip C-side (SetWidth)
    local name = UnitName(frame.unit)
    if not name then frame.health.nameText:SetText(""); return end

    local nameFS = frame.health.nameText
    if settings.nameTruncate and settings.nameTruncateLength then
        local dbFontSize = (TomoModForeverDB and TomoModForeverDB.unitFrames and TomoModForeverDB.unitFrames.fontSize) or 12
        local maxWidth   = settings.nameTruncateLength * dbFontSize * 0.55
        nameFS:SetWidth(maxWidth)
        nameFS:SetWordWrap(false)
        nameFS:SetNonSpaceWrap(false)
    else
        nameFS:SetWidth(settings.width - 12)
        nameFS:SetWordWrap(false)
        nameFS:SetNonSpaceWrap(false)
    end

    if UF.IsForeverStyle and UF.IsForeverStyle() then
        -- Look "Forever": name alone in the strip, level on the medallion.
        nameFS:SetWidth(settings.width - 8)
        frame.health.nameText:SetFormattedText("%s", name)
        if frame.health.levelText then frame.health.levelText:SetText("") end
        UF.ForeverUpdate(frame)
    elseif settings.showLevel then
        local level = UnitLevel(frame.unit)
        frame.health.nameText:SetFormattedText("%d - %s", level, name)
        if frame.health.levelText then
            frame.health.levelText:SetText("")
        end
    else
        frame.health.nameText:SetFormattedText("%s", name)
    end

    -- Les textes personnalises utilisent les memes jetons d'identite que le
    -- nom : ils se rafraichissent donc au meme moment, sur les memes
    -- evenements, sans en enregistrer de nouveaux.
    local UFE = TomoMod_UFElements
    if UFE and UFE.RefreshCustomTexts then
        UFE.RefreshCustomTexts(frame, settings.elements)
    end
end

local function UpdateLevel(frame)
    if not frame or not frame.health or not frame.health.levelText then return end
    if not UnitExists(frame.unit) then return end

    local settings = TomoModForeverDB.unitFrames[frame.unit]
    if not settings or not settings.showLevel then
        frame.health.levelText:SetText("")
        return
    end

    -- Look "Forever": the level lives on the medallion.
    if UF.IsForeverStyle and UF.IsForeverStyle() then
        frame.health.levelText:SetText("")
        UF.ForeverUpdate(frame)
        return
    end

    -- Si showName aussi, le niveau est affiché combiné dans nameText
    if settings.showName then
        frame.health.levelText:SetText("")
        return
    end

    local level = UnitLevel(frame.unit)
    frame.health.levelText:SetTextColor(1, 0.82, 0, 0.9)
    frame.health.levelText:SetFormattedText("%d", level)
end

local function UpdateThreat(frame)
    if not frame or not frame.threat then return end
    if not UnitExists(frame.unit) then
        frame.threat:Hide()
        return
    end

    local settings = TomoModForeverDB.unitFrames[frame.unit]
    if not settings or not settings.showThreat then
        frame.threat:Hide()
        return
    end

    local status = UnitThreatSituation("player", frame.unit)
    if status and status >= 2 then
        local r, g, b = GetThreatStatusColor(status)
        frame.threat:SetThreatColor(r, g, b)
        frame.threat:Show()
    else
        frame.threat:Hide()
    end
end

-- =====================================
-- UPDATE THREAT TEXT
-- TWW: UnitDetailedThreatSituation / UnitThreatPercentageOfLead
-- retournent des secret floats — passés UNIQUEMENT à SetFormattedText (C-side).
-- =====================================
local function UpdateThreatText(frame, forcePreview)
    if not frame or not frame.threatText then return end

    local unit     = frame.unit
    local settings = TomoModForeverDB.unitFrames[unit]
    local tt       = settings and settings.threatText
    if not tt or not tt.enabled then
        frame.threatText:Hide()
        return
    end

    if forcePreview then
        frame.threatText:SetTextColor(0.6, 0.6, 0.6, 1)
        frame.threatText:SetText("0%")
        frame.threatText:Show()
        return
    end

    if not UnitExists(unit) or UnitIsPlayer(unit) then
        frame.threatText:Hide()
        return
    end

    local status = UnitThreatSituation("player", unit)
    if not status or status == 0 then
        frame.threatText:Hide()
        return
    end

    local r, g, b = GetThreatStatusColor(status)
    frame.threatText:SetTextColor(r, g, b, 1)

    if status >= 3 then
        local lead = UnitThreatPercentageOfLead("player", unit)
        if lead then
            frame.threatText:SetFormattedText("+%1.0f%%", lead)
        else
            -- [TWW TAINT] UnitDetailedThreatSituation 3rd return is a secret float.
            -- SetFormattedText is C-side and safely unwraps, but `pct or 0` has an `or`
            -- short-circuit that is technically Lua-side. pcall is a cheap belt-and-braces
            -- in case Blizzard tightens secret-value handling further.
            local ok, pct = pcall(function() return select(3, UnitDetailedThreatSituation("player", unit)) end)
            frame.threatText:SetFormattedText("%1.0f%%", (ok and pct) or 0)
        end
    else
        local ok, pct = pcall(function() return select(3, UnitDetailedThreatSituation("player", unit)) end)
        frame.threatText:SetFormattedText("%1.0f%%", (ok and pct) or 0)
    end

    frame.threatText:Show()
end

local function UpdateRaidIcon(frame)
    if not frame or not frame.health or not frame.health.raidIcon then return end

    local settings = TomoModForeverDB.unitFrames[frame.unit]
    if not settings or not settings.showRaidIcon then
        frame.health.raidIcon:Hide()
        return
    end
    if not UnitExists(frame.unit) then
        frame.health.raidIcon:Hide()
        return
    end

    -- TWW: GetRaidTargetIndex retourne un secret number — SetRaidTargetIconTexture est C-side
    local index = GetRaidTargetIndex(frame.unit)
    if index then
        SetRaidTargetIconTexture(frame.health.raidIcon, index)
        frame.health.raidIcon:Show()
    else
        frame.health.raidIcon:Hide()
    end
end

local function UpdateLeaderIcon(frame)
    if not frame or not frame.health or not frame.health.leaderIcon then return end

    local settings = TomoModForeverDB.unitFrames[frame.unit]
    if not settings or not settings.showLeaderIcon then
        frame.health.leaderIcon:Hide()
        return
    end
    if not UnitExists(frame.unit) then
        frame.health.leaderIcon:Hide()
        return
    end

    -- [12.1] UnitIsGroupLeader can return a secret boolean, and testing one
    -- throws before the branch is taken. Unknown hides the icon: showing a
    -- leader crown on a unit that may not be the leader is worse than not
    -- showing one.
    local isLeader = UnitIsGroupLeader(frame.unit)
    if TomoMod_Utils and TomoMod_Utils.IsSecret(isLeader) then
        frame.health.leaderIcon:Hide()
    elseif isLeader then
        frame.health.leaderIcon:Show()
    else
        frame.health.leaderIcon:Hide()
    end
end

-- =====================================
-- HUMEUR DU FAMILIER (chasseur, WoW: Forever)
-- =====================================
-- Trois chemins, du plus précis au plus robuste :
--  1. L'état 1/2/3 du jeu, lisible -> un seul visage, exactement celui de la
--     fiche Blizzard. Sur Forever il est dans C_PetInfo.GetPetHappiness
--     (l'ancienne globale GetPetHappiness n'existe plus) ; avant la 1.2.3,
--     seule la globale était cherchée et la courbe ci-dessous servait
--     toujours, d'où des changements de couleur que la fiche ne montrait pas.
--  2. État secret ou absent -> la puissance « Happiness » passe par
--     UnitPowerPercent(pet, Happiness, false, courbe) : une courbe de couleur
--     par visage rend alpha 1 dans sa tranche et 0 ailleurs, évaluée côté C ;
--     la valeur secrète ne touche jamais le Lua. Tranches Classic : 0-1/3
--     malheureux, 1/3-2/3 content, 2/3-1 heureux.
--  3. Rien de lisible -> icône cachée. `/tmf pethappy` dit lequel s'applique.
local HAPPINESS_COLORS = {
    [1] = { 0.85, 0.20, 0.15 },
    [2] = { 1.00, 0.82, 0.00 },
    [3] = { 0.30, 0.80, 0.25 },
}
local lastHappiness, lastDamagePct, lastLoyaltyRate

local function HappinessPowerType()
    return Enum and Enum.PowerType and Enum.PowerType.Happiness
end

local function HappinessFunc()
    if C_PetInfo and type(C_PetInfo.GetPetHappiness) == "function" then return C_PetInfo.GetPetHappiness end
    if type(GetPetHappiness) == "function" then return GetPetHappiness end
end

local function ReadHappiness()
    local fn = HappinessFunc()
    if not fn then return nil end
    local ok, happiness, damagePct, loyaltyRate = pcall(fn)
    if not ok or happiness == nil then return nil end
    if IsSecret(happiness) or type(happiness) ~= "number" or not HAPPINESS_COLORS[happiness] then
        return nil
    end
    if IsSecret(damagePct) or type(damagePct) ~= "number" then damagePct = nil end
    if IsSecret(loyaltyRate) or type(loyaltyRate) ~= "number" then loyaltyRate = nil end
    lastHappiness, lastDamagePct, lastLoyaltyRate = happiness, damagePct, loyaltyRate
    return happiness, damagePct
end

-- Courbes : visage i visible dans sa tranche, bordure colorée par tranche.
local faceCurves, borderCurve
local function BuildHappinessCurves()
    if faceCurves ~= nil then return faceCurves end
    if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor) then
        faceCurves = false
        return false
    end
    local EPS = 0.0001
    local edges = { { 0, 1/3 }, { 1/3, 2/3 }, { 2/3, 1 } }
    faceCurves = {}
    for i = 1, 3 do
        local lo, hi = edges[i][1], edges[i][2]
        local c = C_CurveUtil.CreateColorCurve()
        local on, off = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 0)
        if lo > 0 then
            c:AddPoint(0, off)
            c:AddPoint(lo - EPS, off)
        end
        c:AddPoint(lo, on)
        c:AddPoint(hi < 1 and (hi - EPS) or 1, on)
        if hi < 1 then
            c:AddPoint(hi, off)
            c:AddPoint(1, off)
        end
        faceCurves[i] = c
    end
    borderCurve = C_CurveUtil.CreateColorCurve()
    for i = 1, 3 do
        local lo, hi = edges[i][1], edges[i][2]
        local col = CreateColor(HAPPINESS_COLORS[i][1], HAPPINESS_COLORS[i][2], HAPPINESS_COLORS[i][3], 1)
        borderCurve:AddPoint(lo, col)
        borderCurve:AddPoint(hi < 1 and (hi - EPS) or 1, col)
    end
    return faceCurves
end

local function ApplyHappinessCurves(hap, unit)
    local pt = HappinessPowerType()
    if not pt or type(UnitPowerPercent) ~= "function" then return false end
    local curves = BuildHappinessCurves()
    if not curves then return false end
    for i = 1, 3 do
        local ok, col = pcall(UnitPowerPercent, unit, pt, false, curves[i])
        if not ok or not col or not col.GetRGBA then return false end
        hap.faces[i]:SetVertexColor(col:GetRGBA())
        hap.faces[i]:Show()
    end
    local ok, col = pcall(UnitPowerPercent, unit, pt, false, borderCurve)
    if ok and col and col.GetRGBA then hap:SetBackdropBorderColor(col:GetRGBA()) end
    return true
end

local function ShowFace(hap, state)
    for i = 1, 3 do
        hap.faces[i]:SetVertexColor(1, 1, 1, 1)
        hap.faces[i]:SetShown(i == state)
    end
    local c = HAPPINESS_COLORS[state]
    hap:SetBackdropBorderColor(c[1], c[2], c[3], 1)
end

local function UpdateHappiness(frame)
    local hap = frame and frame.health and frame.health.happiness
    if not hap then return end

    local settings = TomoModForeverDB.unitFrames[frame.unit]
    if not settings or settings.showHappiness == false then
        hap:Hide()
        return
    end
    -- Mode déplacer : aperçu « heureux », même sans familier.
    if hap._unlocked then
        ShowFace(hap, 3)
        hap.mode = "preview"
        hap:Show()
        return
    end
    if not UnitExists(frame.unit) then
        hap:Hide()
        return
    end

    local happiness = ReadHappiness()
    if happiness then
        ShowFace(hap, happiness)
        hap.mode = "state"
        hap:Show()
    elseif select(2, UnitClass("player")) == "HUNTER" and ApplyHappinessCurves(hap, frame.unit) then
        hap.mode = "curve"
        hap:Show()
    else
        hap.mode = nil
        hap:Hide()
    end
end

local function SetHappinessUnlocked(frame, unlocked)
    local hap = frame and frame.health and frame.health.happiness
    if not hap then return end
    hap._unlocked = unlocked or nil
    UpdateHappiness(frame)
end

local function HappinessTooltip(hap)
    GameTooltip:SetOwner(hap, "ANCHOR_RIGHT")
    if hap.mode == "preview" then
        GameTooltip:SetText(TomoMod_L["elem_pet_happiness"], 1, 0.82, 0)
        GameTooltip:Show()
        return
    end
    local happiness, damagePct = lastHappiness, lastDamagePct
    if hap.mode == "state" and happiness then
        local c = HAPPINESS_COLORS[happiness]
        GameTooltip:SetText(_G["PET_HAPPINESS" .. happiness] or ("Happiness " .. happiness), c[1], c[2], c[3])
        if damagePct then
            GameTooltip:AddLine(format(PET_DAMAGE_PERCENTAGE or "Pet is doing %d%% damage", damagePct), 1, 1, 1)
        end
    else
        GameTooltip:SetText(TomoMod_L["elem_pet_happiness"], 1, 0.82, 0)
    end
    -- [1.4.3] Loyalty and diet. On Forever both live in C_PetInfo (the old
    -- globals are gone, as for the happiness): GetPetLoyalty gives the
    -- level text, GetPetHappiness's third value says whether it rises or
    -- falls, GetPetFoodTypes returns a table. Before 1.4.3 only the global
    -- GetPetFoodTypes was asked, so the diet never showed.
    local loyaltyFn = (C_PetInfo and C_PetInfo.GetPetLoyalty) or GetPetLoyalty
    if type(loyaltyFn) == "function" then
        local ok, loyalty = pcall(loyaltyFn)
        if ok and type(loyalty) == "string" and not IsSecret(loyalty) and loyalty ~= "" then
            local fr = GetLocale() == "frFR"
            local rate = lastLoyaltyRate
            local trend = ""
            if rate and rate < 0 then trend = "  |cffff5a40" .. (fr and "en baisse : nourris-le" or "falling: feed it") .. "|r"
            elseif rate and rate > 0 then trend = "  |cff60d060" .. (fr and "en hausse" or "rising") .. "|r" end
            GameTooltip:AddLine(loyalty .. trend, 0.95, 0.92, 0.86)
        end
    end
    local foods
    if C_PetInfo and type(C_PetInfo.GetPetFoodTypes) == "function" then
        local ok, t = pcall(C_PetInfo.GetPetFoodTypes)
        if ok and type(t) == "table" and not IsSecret(t) then foods = t end
    end
    if not foods and type(GetPetFoodTypes) == "function" then
        local ok, t = pcall(function() return { GetPetFoodTypes() } end)
        if ok then foods = t end
    end
    if foods and #foods > 0 then
        local list = {}
        for _, f in ipairs(foods) do
            if type(f) == "string" and not IsSecret(f) then list[#list + 1] = f end
        end
        if #list > 0 then
            GameTooltip:AddLine(format(PET_DIET_TEMPLATE or "Diet: %s", table.concat(list, ", ")), 0.95, 0.92, 0.86, true)
        end
    end
    GameTooltip:Show()
end

-- `/tmf pethappy` : ce que le client expose réellement, pour savoir quel
-- chemin s'applique quand l'icône reste vide.
function UF.DebugHappiness()
    local P = "|cffffd100TMF pet|r "
    local function describe(v)
        if IsSecret(v) then return "|cffff8040<secret>|r" end
        return tostring(v) .. " (" .. type(v) .. ")"
    end
    print(P .. "UnitExists(pet): " .. tostring(UnitExists("pet")))
    local sources = {
        { "C_PetInfo.GetPetHappiness", C_PetInfo and C_PetInfo.GetPetHappiness },
        { "GetPetHappiness", GetPetHappiness },
    }
    for _, src in ipairs(sources) do
        print(P .. src[1] .. ": " .. type(src[2]))
        if type(src[2]) == "function" then
            local ok, h, d, l = pcall(src[2])
            print(P .. "  -> ok=" .. tostring(ok) .. " h=" .. describe(h) .. " dmg=" .. describe(d) .. " rate=" .. describe(l))
        end
    end
    for _, src in ipairs({ { "C_PetInfo.GetPetLoyalty", C_PetInfo and C_PetInfo.GetPetLoyalty },
                           { "C_PetInfo.GetPetFoodTypes", C_PetInfo and C_PetInfo.GetPetFoodTypes } }) do
        if type(src[2]) == "function" then
            local ok, v = pcall(src[2])
            if type(v) == "table" and not IsSecret(v) then v = table.concat(v, ", ") end
            print(P .. src[1] .. " -> ok=" .. tostring(ok) .. " " .. describe(v))
        else
            print(P .. src[1] .. ": " .. type(src[2]))
        end
    end
    local pt = HappinessPowerType()
    print(P .. "Enum.PowerType.Happiness: " .. tostring(pt))
    if pt then
        local ok, v = pcall(UnitPower, "pet", pt)
        local ok2, m = pcall(UnitPowerMax, "pet", pt)
        print(P .. "  UnitPower=" .. (ok and describe(v) or "err") .. " max=" .. (ok2 and describe(m) or "err"))
    end
    print(P .. "UnitPowerPercent: " .. type(UnitPowerPercent) .. "  C_CurveUtil: " .. type(C_CurveUtil))
    local f = frames.pet
    local hap = f and f.health and f.health.happiness
    local s = TomoModForeverDB.unitFrames and TomoModForeverDB.unitFrames.pet
    print(P .. "cadre pet: " .. tostring(f ~= nil) .. "  icône: " .. tostring(hap ~= nil)
        .. "  showHappiness: " .. tostring(s and s.showHappiness))
    if hap then
        UpdateHappiness(f)
        print(P .. "mode: " .. tostring(hap.mode) .. "  visible: " .. tostring(hap:IsShown())
            .. "  disques: " .. tostring(hap.usingDiscs or false))
    end
end

-- =====================================
-- CHAÎNE DE MISE À JOUR DES DONNÉES (API publique)
-- =====================================
-- Exportée pour que l'aperçu du panneau de configuration puisse alimenter ses
-- cadres avec les VRAIES données de l'unité (lot B). L'aperçu n'appelle jamais
-- lui-même une API d'unité : tout passe par ici, où les valeurs secrètes TWW
-- sont déjà traitées côté C (SetValue / SetFormattedText / SetTexture).
--
-- Prérequis : frame.unit renseigné ET UnitExists(frame.unit) vrai. Les
-- fonctions sortent proprement sinon, mais laissent l'affichage inchangé —
-- l'appelant doit donc tester l'existence de l'unité avant d'appeler.

-- Chaîne légère : valeurs, textes, icônes. Sûre à cadence élevée.
function UF.UpdateUnitData(frame)
    if not frame or not frame.unit then return end
    UpdateHealth(frame)
    UpdateAbsorb(frame)
    if frame.power then E.UpdatePower(frame) end
    E.UpdateInfoBar(frame)
    UpdateName(frame)
    UpdateLevel(frame)
    UpdateThreat(frame)
    UpdateThreatText(frame)
    UpdateRaidIcon(frame)
    UpdateLeaderIcon(frame)
    UpdateHappiness(frame)
end

-- Chaîne lourde : parcours des auras. À piloter par événement (UNIT_AURA),
-- pas par ticker.
function UF.UpdateUnitAuras(frame)
    if not frame or not frame.unit then return end
    E.UpdateAuras(frame)
    E.UpdateEnemyBuffs(frame)
end

function UF.UpdateAllData(frame)
    UF.UpdateUnitData(frame)
    UF.UpdateUnitAuras(frame)
end

-- =====================================
-- HIDE BLIZZARD EXTRA
-- oUF:DisableBlizzard(unit) est appelé AUTOMATIQUEMENT par oUF:Spawn
-- et gère: PlayerFrame, TargetFrame, FocusFrame, PetFrame.
-- On gère ici les castbars Blizzard et l'overlay d'action bar.
-- =====================================
local function HideBlizzardExtra()
    -- Castbars Blizzard (TWW: PlayerCastingBarFrame, PetCastingBarFrame)
    for _, castName in ipairs({ "PlayerCastingBarFrame", "PetCastingBarFrame" }) do
        local castFrame = _G[castName]
        if castFrame then
            castFrame:UnregisterAllEvents()
            castFrame:Hide()
            castFrame:ClearAllPoints()
            castFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -9999, 9999)
            castFrame:SetAlpha(0)
        end
    end

    -- Midnight 12.1 action-bar ownership rule:
    -- Never unregister events from Blizzard's ActionBarActionEventsFrame here.
    -- It is the native broadcaster used by ActionButton.lua; mutating its event
    -- registrations from TomoMod taints later native OnEvent/UpdateCooldown
    -- execution, where Midnight passes secret cooldown values to SetCooldown().
    -- Our custom unit frames do not need to alter that global action-bar frame.
end

-- =====================================
-- HELPERS PARTAGÉS
-- =====================================

-- Réapplique la texture de barre sans perdre la teinte courante :
-- SetStatusBarTexture remet le vertex color à blanc opaque.
local function ApplyBarTexture(bar, texture)
    if not bar or not bar.SetStatusBarTexture then return end
    local r, g, b, a = bar:GetStatusBarColor()
    bar:SetStatusBarTexture(texture)
    local t = bar:GetStatusBarTexture()
    if t then t:SetHorizTile(false) end
    if r then bar:SetStatusBarColor(r, g, b, a) end
    if bar.bg then bar.bg:SetTexture(texture) end
end

-- Publique : l'aperçu doit pouvoir re-neutraliser un conteneur créé
-- tardivement par E.UpdateEnemyBuffs. Idempotent.
function UF.NeutralizeContainer(container)
    if not container then return end
    container:SetMovable(false)
    container:EnableMouse(false)
    container:RegisterForDrag()
    container:SetScript("OnDragStart", nil)
    container:SetScript("OnDragStop", nil)
    -- [12.1] Aura buttons belong to the engine, which sets their own mouse
    -- state; the initializer already disables clicks on each one.
end

-- =====================================
-- BUILD VISUALS — construction partagée de l'arbre visuel
-- =====================================
-- Utilisée par StyleTomoMod (frame oUF sécurisée) ET par l'aperçu du panneau
-- de configuration (frame nue, non sécurisée). Ne touche à AUCUN attribut
-- sécurisé, à aucun script de souris et à aucune donnée d'unité : uniquement
-- la construction des widgets à partir de `settings`.
--
-- Conséquence : ce que l'aperçu affiche est produit par les mêmes fabriques
-- que les cadres de jeu — plus de divergence possible entre les deux.
--
-- opts.nameSuffix : suffixe ajouté aux noms globaux des conteneurs d'auras.
--                   Sans lui, l'aperçu écraserait _G["TomoMod_Auras_player"].
-- opts.preview    : neutralise le drag et les tooltips des conteneurs d'auras.
--
-- Renseigne : self.health / self.power / self.infoBar / self.absorb /
--             self.threat / self.threatText / self.auraContainer /
--             self.enemyBuffContainer
-- =====================================

function UF.BuildVisuals(self, unit, settings, opts)
    if not self or not settings then return end

    local suffix    = opts and opts.nameSuffix
    local isPreview = opts and opts.preview

    self:SetSize(settings.width, settings.healthHeight + (settings.powerHeight or 0) + (settings.infoBarHeight or 0))

    -- ── Health ───────────────────────────────────────────────────
    local health = E.CreateHealth(self, unit, settings)
    self.health = health

    -- ── Power ────────────────────────────────────────────────────
    if settings.powerHeight and settings.powerHeight > 0 then
        local power = E.CreatePower(self, unit, settings)
        if power then
            power:SetPoint("TOP", health, "BOTTOM", 0, 0)
            self.power = power
        end
    end

    -- ── Info Bar (bandeau sombre : valeur de ressource + PV totaux) ─
    if settings.infoBarHeight and settings.infoBarHeight > 0 then
        local infoBar = E.CreateInfoBar(self, unit, settings)
        infoBar:SetPoint("TOP", self.power or health, "BOTTOM", 0, 0)
        self.infoBar = infoBar
    end

    -- ── Absorb ───────────────────────────────────────────────────
    if settings.showAbsorb then
        self.absorb = E.CreateAbsorb(self, health, settings)
    end

    -- ── Indicateur de menace glow ────────────────────────────────
    if settings.showThreat then
        self.threat = E.CreateThreatIndicator(health)
    end

    -- ── Texte de menace % ────────────────────────────────────────
    if settings.threatText and settings.threatText.enabled then
        self.threatText = E.CreateThreatText(health, settings)
    end

    -- ── Auras ────────────────────────────────────────────────────
    if settings.auras and settings.auras.enabled then
        self.auraContainer = E.CreateAuraContainer(self, unit, settings,
            suffix and ("TomoMod_Auras_" .. unit .. suffix) or nil)
    end

    -- ── Buffs ennemis ────────────────────────────────────────────
    if settings.enemyBuffs and settings.enemyBuffs.enabled then
        self.enemyBuffContainer = E.CreateEnemyBuffContainer(self, unit, settings,
            suffix and ("TomoMod_EnemyBuffs_" .. unit .. suffix) or nil)
    end

    if isPreview then
        -- Mémorisé sur le cadre : E.UpdateEnemyBuffs peut créer son conteneur
        -- tardivement et doit alors reprendre le même suffixe de nom global.
        self._tomoNameSuffix = suffix
        UF.NeutralizeContainer(self.auraContainer)
        UF.NeutralizeContainer(self.enemyBuffContainer)
    end

    return self
end

-- =====================================
-- oUF STYLE FUNCTION
-- Appelée par oUF:Spawn pour chaque frame créée.
-- self = frame oUF (SecureUnitButtonTemplate)
-- unit = unité ("player", "target", etc.)
-- =====================================
local function StyleTomoMod(self, unit)
    local db = TomoModForeverDB
    if not db or not db.unitFrames then return end
    local settings = db.unitFrames[unit]
    if not settings then return end

    self:SetAttribute("type1", "target")
    self:SetAttribute("type2", "togglemenu")
    self:RegisterForClicks("AnyDown", "AnyUp")

    -- ── Tooltip on hover ─────────────────────────────────────────
    self:SetScript("OnEnter", function(frame)
        GameTooltip_SetDefaultAnchor(GameTooltip, frame)
        GameTooltip:SetUnit(frame:GetAttribute("unit"))
        GameTooltip:Show()
    end)
    self:SetScript("OnLeave", function()
        GameTooltip:FadeOut()
    end)

    -- ── Arbre visuel (partagé avec l'aperçu de configuration) ────
    UF.BuildVisuals(self, unit, settings, nil)

    -- ── Enregistrement oUF ───────────────────────────────────────
    -- Alias canoniques oUF au-dessus des alias TomoMod posés par BuildVisuals.
    self.Health = self.health

    -- Override oUF : remplace le handler par défaut de l'élément Health.
    -- Signature : (parentFrame, event, unit) — self ici = parent frame.
    self.Health.Override = function(oufFrame, event, u)
        UpdateHealth(oufFrame)
        UpdateAbsorb(oufFrame)
        UpdateName(oufFrame)
        UpdateLevel(oufFrame)
        UpdateRaidIcon(oufFrame)
        UpdateLeaderIcon(oufFrame)
        UpdateHappiness(oufFrame)
        E.UpdateInfoBar(oufFrame)
    end

    if self.health.happiness then
        self.health.happiness:SetScript("OnEnter", HappinessTooltip)
        self.health.happiness:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    if self.power then
        self.Power = self.power
        self.Power.Override = function(oufFrame, event, u)
            E.UpdatePower(oufFrame)
            E.UpdateInfoBar(oufFrame)
        end
    end

    -- ── Drag ─────────────────────────────────────────────────────
    -- La position est appliquée dans Initialize après tous les Spawns.
    -- Le libellé vient du manifeste de l'ancre : sans lui, les six
    -- superpositions affichaient toutes le même mot générique.
    TomoMod_Utils.SetupDraggable(self, function()
        if settings.anchorTo and frames[settings.anchorTo] then
            local anchor   = frames[settings.anchorTo]
            local sx, sy   = self:GetCenter()
            local ax, ay   = anchor:GetCenter()
            if sx and sy and ax and ay then
                local dx = sx - ax
                local dy = sy - ay
                self:ClearAllPoints()
                self:SetPoint("CENTER", anchor, "CENTER", dx, dy)
                settings.position = { point = "CENTER", relativePoint = "CENTER", x = dx, y = dy }
            end
        else
            settings.position = settings.position or {}
            if TomoMod_Layout and TomoMod_Layout.Save then
                TomoMod_Layout.Save(settings.position, self)
            else
                -- Compatibility fallback when the V4 engine is unavailable.
                local left, bottom = self:GetLeft(), self:GetBottom()
                if left and bottom then
                    local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
                    settings.position.point = "BOTTOMLEFT"
                    settings.position.relativePoint = "BOTTOMLEFT"
                    settings.position.x = left * scale
                    settings.position.y = bottom * scale
                end
            end
            if TomoMod_LayoutV41 and TomoMod_LayoutV41.OnAnchorSaved then
                TomoMod_LayoutV41.OnAnchorSaved("unitFrames." .. unit, settings.position, self)
            end
        end
    end, TomoMod_Layout and TomoMod_Layout.Label("unitFrames." .. unit))
end

-- =====================================
-- ÉVÉNEMENTS SUPPLÉMENTAIRES
-- oUF gère automatiquement:
--   UNIT_HEALTH, UNIT_MAXHEALTH         → Health.Override
--   UNIT_POWER_UPDATE, UNIT_MAXPOWER    → Power.Override
--   PLAYER_TARGET_CHANGED               → UpdateAllElements sur target
--   PLAYER_FOCUS_CHANGED                → UpdateAllElements sur focus
--   UNIT_PET                            → UpdateAllElements sur pet
--   PLAYER_ENTERING_WORLD               → UpdateAllElements sur tous
--   RegisterUnitWatch                   → visibilité automatique
-- On complète ici: menace, absorbs, auras, icônes.
-- =====================================

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("PLAYER_FOCUS_CHANGED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("UNIT_PET")
eventFrame:RegisterEvent("RAID_TARGET_UPDATE")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("PARTY_LEADER_CHANGED")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    local root = TomoModForeverDB and TomoModForeverDB.unitFrames
    if not root or not root.enabled then return end

    if event == "PLAYER_TARGET_CHANGED" then
        local f = frames.target
        if f then
            UpdateThreat(f)
            UpdateThreatText(f)
            E.UpdateAuras(f)
            E.UpdateEnemyBuffs(f)
        end

    elseif event == "PLAYER_FOCUS_CHANGED" then
        local f = frames.focus
        if f then
            UpdateThreat(f)
            E.UpdateAuras(f)
        end

    elseif event == "PLAYER_ENTERING_WORLD" then
        -- Délai C_Timer pour que les données de l'unité soient disponibles
        C_Timer.After(0, function()
            for _, f in pairs(frames) do
                UpdateThreat(f)
                UpdateThreatText(f)
                E.UpdateAuras(f)
                E.UpdateEnemyBuffs(f)
            end
        end)

    elseif event == "UNIT_PET" then
        local f = frames.pet
        if f then E.UpdateAuras(f) end

    elseif event == "RAID_TARGET_UPDATE" then
        for _, f in pairs(frames) do UpdateRaidIcon(f) end

    elseif event == "GROUP_ROSTER_UPDATE" or event == "PARTY_LEADER_CHANGED" then
        for _, f in pairs(frames) do UpdateLeaderIcon(f) end
    end
end)

-- ── Humeur du familier ───────────────────────────────────────────
-- Cadre à part : la chaîne Health ne tourne pas quand seule l'humeur bouge.
-- UNIT_HAPPINESS n'existe pas sur tous les clients (pcall). La fin du combat
-- relit l'état, qui a pu être secret pendant le combat ; UNIT_AURA couvre
-- la fin de « Nourrir le familier ».
local happinessEvents = CreateFrame("Frame")
happinessEvents:RegisterEvent("UNIT_PET")
happinessEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
happinessEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(happinessEvents.RegisterEvent, happinessEvents, "PET_UI_UPDATE")
pcall(happinessEvents.RegisterUnitEvent, happinessEvents, "UNIT_HAPPINESS", "pet")
happinessEvents:RegisterUnitEvent("UNIT_POWER_UPDATE", "pet")
happinessEvents:RegisterUnitEvent("UNIT_AURA", "pet")
happinessEvents:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_PET" then
        if unit ~= "player" then return end
        lastHappiness, lastDamagePct = nil, nil  -- autre familier
    end
    local root = TomoModForeverDB and TomoModForeverDB.unitFrames
    if not root or not root.enabled or not frames.pet then return end
    if event == "PLAYER_ENTERING_WORLD" or event == "UNIT_PET" then
        C_Timer.After(0, function() UpdateHappiness(frames.pet) end)
    else
        UpdateHappiness(frames.pet)
    end
end)

-- ── Événements par unit (menace, absorb, auras) ─────────────────
-- Enregistrés après que les frames soient créées dans Initialize.
local unitSupplementaryFrames = {}

local function RegisterSupplementaryEvents()
    for unit, _ in pairs(frames) do
        if not unitSupplementaryFrames[unit] then
            local uef = CreateFrame("Frame")
            uef:RegisterUnitEvent("UNIT_THREAT_SITUATION_UPDATE", unit)
            uef:RegisterUnitEvent("UNIT_ABSORB_AMOUNT_CHANGED",   unit)
            uef:RegisterUnitEvent("UNIT_AURA",                    unit)
            -- A Forge power bar may exist even when the native UF power bar
            -- is disabled/centered elsewhere. These two events keep that
            -- custom source live without polling.
            uef:RegisterUnitEvent("UNIT_POWER_UPDATE",            unit)
            uef:RegisterUnitEvent("UNIT_MAXPOWER",                unit)
            -- Mana/énergie : UNIT_POWER_UPDATE seul ne suffit pas sur tous les
            -- clients (Forever). pcall : l'événement peut ne pas exister.
            pcall(uef.RegisterUnitEvent, uef, "UNIT_POWER_FREQUENT", unit)
            uef:RegisterUnitEvent("UNIT_DISPLAYPOWER",            unit)
            uef:SetScript("OnEvent", function(_, event, u)
                local root = TomoModForeverDB and TomoModForeverDB.unitFrames
                if not root or not root.enabled then return end
                local frame = frames[u]
                if not frame then return end

                if event == "UNIT_THREAT_SITUATION_UPDATE" then
                    UpdateThreat(frame)
                    UpdateThreatText(frame)
                    -- Rafraîchir la couleur de santé (menace → GetHealthColor)
                    if frame.Health and frame.Health.ForceUpdate then
                        frame.Health:ForceUpdate()
                    else
                        UpdateHealth(frame)
                    end

                elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
                    UpdateAbsorb(frame)

                elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER"
                    or event == "UNIT_POWER_FREQUENT" or event == "UNIT_DISPLAYPOWER" then
                    -- [FIX] La barre de puissance du cadre joueur restait figée :
                    -- le chemin oUF (Power.Override) ne recevait pas les
                    -- événements de mana pour "player", alors que le cadre cible
                    -- se mettait à jour. On ne dépend plus uniquement d'oUF :
                    -- mise à jour directe ici (UpdatePower rafraîchit aussi
                    -- les barres Forge). Coût négligeable même en doublon.
                    if frame.power then
                        E.UpdatePower(frame)
                        E.UpdateInfoBar(frame)
                    else
                        local settings = TomoModForeverDB.unitFrames[u]
                        local UFE = TomoMod_UFElements
                        if settings and type(settings.elements) == "table"
                            and UFE and UFE.RefreshCustomBarsSource then
                            local powerType = UnitPowerType(u) or 0
                            UFE.RefreshCustomBarsSource(
                                frame, settings.elements, "power",
                                UnitPower(u, powerType), UnitPowerMax(u, powerType),
                                powerType)
                        end
                    end

                elseif event == "UNIT_AURA" then
                    E.UpdateAuras(frame)
                    E.UpdateEnemyBuffs(frame)
                end
            end)
            unitSupplementaryFrames[unit] = uef
        end
    end
end

-- =====================================
-- API PUBLIQUE
-- =====================================

function UF.IsLocked()
    return isLocked
end

-- `silent`: the 2.0 edit mode unlocks the frames as a preview and says
-- so itself; the chat lines below are for /tmf uf.
function UF.ToggleLock(silent)
    -- [TWW] Cadres d'unité protégés : Show / UnitWatch / SetPoint sont bloqués
    -- en combat. On refuse tout (dé)verrouillage tant que le combat est actif
    -- (le mode placement passe normalement par Movers, qui garde déjà l'entrée).
    if InCombatLockdown() then
        print("|cffffd100TomoModForever UF:|r " .. (TomoMod_L["layout_combat_blocked"] or "Impossible de déplacer les cadres en combat."))
        return
    end

    isLocked = not isLocked

    for unit, frame in pairs(frames) do
        if frame._animHidden then
            -- Look "Animation" (AnimHUD): this frame is replaced by the halo
            -- and stays off; the halo has its own move mode.
        elseif not isLocked then
            -- Déverrouillé: retirer RegisterUnitWatch pour garder la frame visible lors du drag
            if frame.SetLocked then frame:SetLocked(false) end
            UnregisterUnitWatch(frame)
            frame:Show()
            if frame.auraContainer then
                frame.auraContainer:EnableMouse(true)
                frame.auraContainer:Show()
            end
            if frame.enemyBuffContainer then
                frame.enemyBuffContainer:EnableMouse(true)
                frame.enemyBuffContainer:Show()
            end
            SetHappinessUnlocked(frame, true)
        else
            -- Verrouillé: réactiver RegisterUnitWatch
            if frame.SetLocked then frame:SetLocked(true) end
            if not InCombatLockdown() then
                frame:SetAttribute("unit", unit)
                RegisterUnitWatch(frame)
            end
            if frame.auraContainer then
                frame.auraContainer:EnableMouse(false)
            end
            if frame.enemyBuffContainer then
                frame.enemyBuffContainer:EnableMouse(false)
            end
            SetHappinessUnlocked(frame, false)

            -- Ré-ancrer les frames anchorTo (ToT, Pet) à leur parent avec le bon offset
            local unitSettings = TomoModForeverDB.unitFrames[unit]
            if unitSettings and unitSettings.anchorTo and frames[unitSettings.anchorTo] then
                local pos = unitSettings.position
                frame:ClearAllPoints()
                frame:SetPoint(
                    pos.point or "TOPLEFT",
                    frames[unitSettings.anchorTo],
                    pos.relativePoint or "TOPRIGHT",
                    pos.x or 8,
                    pos.y or 0
                )
            end

            -- Mise à jour complète via oUF si disponible, sinon manuelle
            if UnitExists(unit) then
                if frame.UpdateAllElements then
                    frame:UpdateAllElements("ToggleLock")
                else
                    UF.UpdateAllData(frame)
                end
            end
        end
    end

    if not silent then
        if isLocked then
            print("|cffffd100TomoModForever UF:|r " .. TomoMod_L["msg_uf_locked"])
        else
            print("|cffffd100TomoModForever UF:|r " .. TomoMod_L["msg_uf_unlocked"])
        end
    end

    -- Sync BossFrames
    if TomoMod_BossFrames and TomoMod_BossFrames.ToggleLock then
        TomoMod_BossFrames.ToggleLock()
    end
end

-- =====================================
-- APPLY VISUALS — mise en forme partagée (géométrie / textures / polices)
-- =====================================
-- Deuxième moitié du moteur partagé : tout ce qui peut être réappliqué à
-- chaud sur un arbre déjà construit, sans lire la moindre donnée d'unité.
-- Appelée par UF.RefreshUnit (cadres de jeu) ET par l'aperçu du panneau.
-- Les changements STRUCTURELS (activer/désactiver une barre, un conteneur
-- d'auras) restent du ressort de BuildVisuals — /reload en jeu, reconstruction
-- immédiate côté aperçu.
-- =====================================
function UF.ApplyVisuals(frame, unitKey, settings)
    if not frame or not settings then return end
    -- Look "Forever": its own compact sizes (ForeverStyle.lua); the unit's
    -- TMF sizes are left untouched in the saved settings.
    if UF.IsForeverStyle and UF.IsForeverStyle() and UF.ForeverSettings then
        settings = UF.ForeverSettings(unitKey, settings)
    end

    local globalDB    = TomoModForeverDB.unitFrames
    local font        = globalDB.fontFamily or globalDB.font or "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
    local fontSize    = globalDB.fontSize or 12
    local fontOutline = globalDB.fontOutline or "OUTLINE"

    -- La hauteur de ressource ne compte que si la barre existe (sinon, barre
    -- centrée ou désactivée, le cadre gardait un trou vide).
    local powerH = frame.power and (settings.powerHeight or 0) or 0
    -- Look "Forever" (ForeverStyle.lua): a name strip above the health bar.
    local nameH = UF.ForeverPre and UF.ForeverPre(frame, unitKey, settings) or 0
    frame:SetSize(settings.width, nameH + settings.healthHeight + powerH + (settings.infoBarHeight or 0))
    frame.health:SetSize(settings.width, settings.healthHeight)

    if E.SetHealthTrail then E.SetHealthTrail(frame.health, globalDB.healthTrail ~= false) end
    if E.SetPowerTrail and frame.power then E.SetPowerTrail(frame.power, globalDB.powerTrail ~= false) end
    if frame._tmLowGlow and globalDB.lowHealthPulse == false then frame._tmLowGlow:Hide() end
    if frame.health.text     then frame.health.text:SetFont(font, fontSize,     fontOutline) end
    if frame.health.nameText then frame.health.nameText:SetFont(font, fontSize - 1, fontOutline) end
    if frame.health.levelText then frame.health.levelText:SetFont(font, fontSize - 2, fontOutline) end

    if frame.power and settings.powerHeight then
        frame.power:SetSize(settings.width, settings.powerHeight)
        -- Text follows the bar: readable on a thick bar, tiny on a thin one.
        if frame.power.text then
            local ps = math.max(8, math.min(fontSize - 1, settings.powerHeight))
            frame.power.text:SetFont(font, ps, fontOutline)
        end
    end

    if frame.infoBar and settings.infoBarHeight then
        frame.infoBar:SetSize(settings.width, settings.infoBarHeight)
        if frame.infoBar.powerText then frame.infoBar.powerText:SetFont(font, fontSize - 1, fontOutline) end
        if frame.infoBar.hpText    then frame.infoBar.hpText:SetFont(font, fontSize - 1, fontOutline) end
    end

    -- Texture des barres — n'était lue qu'à la création (CreateHealth /
    -- CreatePower), donc changer de texture demandait un /reload. Réappliquée
    -- à chaud ici. La couleur est reposée juste après par UpdateHealth /
    -- UpdatePower (SetStatusBarTexture remet la teinte à blanc).
    local barTex = globalDB.texture
    if barTex then
        ApplyBarTexture(frame.health,  barTex)
        if frame.health.trail then
            ApplyBarTexture(frame.health.trail, barTex)
            frame.health.trail:SetStatusBarColor(0.90, 0.20, 0.12, 0.85)
            if frame.health.trail.bg then frame.health.trail.bg:SetTexture(barTex) end
        end
        if frame.health.gain then
            ApplyBarTexture(frame.health.gain, barTex)
            frame.health.gain:SetStatusBarColor(0.40, 0.92, 0.45, 0.85)
            if frame.health.gain.bg then frame.health.gain.bg:SetTexture(barTex) end
        end
        if frame.power and frame.power.trail then
            ApplyBarTexture(frame.power.trail, barTex)
            frame.power.trail:SetStatusBarColor(1, 1, 1, 0.45)
        end
        ApplyBarTexture(frame.power,   barTex)
        ApplyBarTexture(frame.absorb,  barTex)
    end

    -- Texte de menace : créé si l'option vient d'être activée. Sa POSITION
    -- est posée plus bas par le registre, comme tous les autres éléments —
    -- ici on ne s'occupe que de la police.
    if not frame.threatText and settings.threatText and settings.threatText.enabled then
        frame.threatText = E.CreateThreatText(frame.health, settings)
    end
    if frame.threatText then
        local tt = settings.threatText
        frame.threatText:SetFont(font, (tt and tt.fontSize) or 13, fontOutline)
    end

    -- ── Position des éléments (AstralForge) ──────────────────────────
    -- Un seul point d'application : le registre lit `settings.elements` et
    -- pose chaque élément (nom, niveau, texte de vie, barre de ressource,
    -- icônes de raid / chef, texte de menace). Ensure() comble les entrées
    -- absentes depuis les valeurs par défaut du registre, ce qui couvre les
    -- profils importés et les resets partiels sans passer par la DB.
    local UFE = TomoMod_UFElements
    if UFE then
        if type(settings.elements) ~= "table" then settings.elements = {} end
        UFE.Ensure(settings.elements)
        UFE.ApplyAll(frame, settings.elements)
        UFE.RefreshCustomTexts(frame, settings.elements)
        UFE.RefreshCustomBars(frame, settings.elements, false)
    end

    -- Look "Forever": after the registry, which has just placed the texts.
    if UF.ForeverPost then UF.ForeverPost(frame, unitKey, settings) end

    -- Les deux conteneurs d'auras sont desormais des elements du registre
    -- comme les autres : plus de branche dediee ici, et le drag en jeu ecrit
    -- au meme endroit (TomoMod_UFElements.SaveContainerDrag).

    -- Redimensionner les icônes d'aura puis ré-appliquer la grille (même layout
    -- qu'à la création — évite toute incohérence de taille/espacement entre unités).
    -- [12.1] Icon size and the countdown toggle belong to the engine now:
    -- it sizes and anchors its own buttons. Relayout also re-asserts grow
    -- direction/row width, which used to silently no-op here (see the
    -- comment on AC.Relayout for why).
    if frame.auraContainer and settings.auras then
        E.RelayoutAuras(frame.auraContainer, settings.auras)
    end
    if frame.enemyBuffContainer and settings.enemyBuffs then
        E.RelayoutEnemyBuffs(frame.enemyBuffContainer, settings.enemyBuffs)
    end
end

-- =====================================
-- REFRESH UNIT — ApplyVisuals + rafraîchissement des données réelles
-- =====================================
function UF.RefreshUnit(unitKey)
    local frame    = frames[unitKey]
    local settings = TomoModForeverDB.unitFrames[unitKey]
    if not frame or not settings then return end

    UF.ApplyVisuals(frame, unitKey, settings)

    -- Enemy Buff Container : la taille/le nombre/la direction/lignes sont
    -- déjà réappliqués en direct par ApplyVisuals ci-dessus (RelayoutEnemyBuffs).
    -- Il ne reste que l'activation/désactivation et la création tardive.
    if settings.enemyBuffs then
        local eb = frame.enemyBuffContainer
        if eb and not settings.enemyBuffs.enabled then
            eb:Hide()
        elseif settings.enemyBuffs.enabled then
            E.UpdateEnemyBuffs(frame)
        end
    end

    -- Mise à jour visuelle via oUF:UpdateAllElements si disponible
    if frame.UpdateAllElements then
        frame:UpdateAllElements("RefreshUnit")
    else
        UF.UpdateAllData(frame)
    end

    -- Re-anchor standalone castbar to this UF frame (if applicable)
    if TomoMod_Castbar and TomoMod_Castbar.castbars and TomoMod_Castbar.castbars[unitKey] then
        local cb = TomoMod_Castbar.castbars[unitKey]
        if cb.ReanchorToUF then cb:ReanchorToUF() end
    end
end

-- Changement STRUCTUREL de la barre de ressource, à chaud (sans /reload).
-- La barre n'était créée qu'au Spawn : passer powerHeight de 0 à >0, ou
-- basculer resourceBars.primaryPowerCentered, n'avait aucun effet avant
-- un /reload. Appelée par AstralForge et ResourceCastStudio.
-- Le cadre est protégé : rien en combat (SetSize serait bloqué).
local function SyncPowerBar(frame, unitKey, settings)
    local wanted = (settings.powerHeight or 0) > 0
        and not (E.IsPowerBarSuppressed and E.IsPowerBarSuppressed(unitKey))

    if wanted and not frame.power then
        -- Réutilise la barre mise de côté, sinon en crée une.
        local power = frame._tmPowerCache or E.CreatePower(frame, unitKey, settings)
        if not power then return end
        frame._tmPowerCache = nil
        power:ClearAllPoints()
        power:SetPoint("TOP", frame.health, "BOTTOM", 0, 0)
        power:Show()
        frame.power = power
        frame.Power = power
        power.Override = function(oufFrame)
            E.UpdatePower(oufFrame)
            E.UpdateInfoBar(oufFrame)
        end
        if frame.EnableElement then frame:EnableElement("Power") end
    elseif not wanted and frame.power then
        if frame.DisableElement then frame:DisableElement("Power") end
        frame.power:Hide()
        frame._tmPowerCache = frame.power
        frame.power = nil
        frame.Power = nil
    else
        return
    end

    if frame.infoBar then
        frame.infoBar:ClearAllPoints()
        frame.infoBar:SetPoint("TOP", frame.power or frame.health, "BOTTOM", 0, 0)
    end
end

function UF.RebuildUnit(unitKey)
    local frame    = frames[unitKey]
    local settings = TomoModForeverDB.unitFrames[unitKey]
    if not frame or not settings then return end
    if not InCombatLockdown() then
        SyncPowerBar(frame, unitKey, settings)
    end
    UF.RefreshUnit(unitKey)
end

-- Preview de la menace (appelé par ConfigUI OnShow/OnHide)
function UF.RefreshThreatPreview(enabled)
    local targetFrame = frames["target"]
    if not targetFrame or not targetFrame.threatText then return end
    local settings = TomoModForeverDB.unitFrames and TomoModForeverDB.unitFrames["target"]
    local tt = settings and settings.threatText
    if not tt or not tt.enabled then return end
    UpdateThreatText(targetFrame, enabled and true or false)
end

function UF.RefreshAllUnits()
    for _, unitKey in ipairs({ "player", "target", "focus", "targettarget", "pet" }) do
        if frames[unitKey] then
            UF.RefreshUnit(unitKey)
        end
    end
    UF.ApplyAnimationVisibility()
    if TomoMod_BossFrames and TomoMod_BossFrames.RefreshAll then
        TomoMod_BossFrames.RefreshAll()
    end
end

-- =====================================
-- INITIALIZE — Spawn des frames via oUF:Factory
-- oUF:Factory s'exécute immédiatement puisqu'on est
-- dans le handler PLAYER_LOGIN de Init.lua (IsLoggedIn() = true).
-- =====================================
function UF.Initialize()
    if not TomoModForeverDB or not TomoModForeverDB.unitFrames then return end
    if not TomoModForeverDB.unitFrames.enabled then return end
    if initialized then return end

    local oUF = TomoMod_oUF
    if not oUF then
        print("|cffff0000TomoMod UF:|r " .. TomoMod_L["msg_uf_ouf_missing"])
        return
    end

    oUF:Factory(function(ouf)
        -- Enregistrer le style et l'activer avant tout Spawn
        ouf:RegisterStyle("TomoMod", StyleTomoMod)
        ouf:SetActiveStyle("TomoMod")

        -- Spawn des frames actives dans l'ordre de construction
        local buildOrder = { "player", "target", "focus", "targettarget", "pet" }
        for _, unit in ipairs(buildOrder) do
            local settings = TomoModForeverDB.unitFrames[unit]
            if settings and settings.enabled then
                -- ouf:Spawn crée la frame, appelle StyleTomoMod,
                -- puis appelle oUF:DisableBlizzard(unit) automatiquement.
                local f = ouf:Spawn(unit, "TomoMod_UF_" .. unit)
                frames[unit] = f
            end
        end

        -- ── Positionnement initial ──────────────────────────────────
        -- Frames autonomes (player, target, focus) → ancrées à UIParent
        for _, unit in ipairs({ "player", "target", "focus" }) do
            local f        = frames[unit]
            local settings = TomoModForeverDB.unitFrames[unit]
            if f and settings and settings.position then
                local pos = settings.position
                if TomoMod_Layout and TomoMod_Layout.Apply then
                    TomoMod_Layout.Apply(pos, f)
                else
                    f:ClearAllPoints()
                    f:SetPoint(
                        pos.point or "CENTER", UIParent,
                        pos.relativePoint or pos.anchor or "CENTER",
                        pos.x or 0, pos.y or 0
                    )
                end
            end
        end

        -- Frames ancrées (ToT → Target, Pet → Player)
        for _, unit in ipairs({ "targettarget", "pet" }) do
            local f        = frames[unit]
            local settings = TomoModForeverDB.unitFrames[unit]
            if f and settings then
                if settings.anchorTo and frames[settings.anchorTo] then
                    local pos = settings.position
                    f:ClearAllPoints()
                    f:SetPoint(
                        pos.point or "TOPLEFT",
                        frames[settings.anchorTo],
                        pos.relativePoint or "TOPRIGHT",
                        pos.x or 8, pos.y or 0
                    )
                elseif settings.position then
                    local pos = settings.position
                    f:ClearAllPoints()
                    f:SetPoint(
                        pos.point or "CENTER", UIParent,
                        pos.relativePoint or "CENTER",
                        pos.x or 0, pos.y or 0
                    )
                end
            end
        end

        -- ── Castbars Blizzard + ActionBar cast overlay ──────────────
        if TomoModForeverDB.unitFrames.hideBlizzardFrames then
            HideBlizzardExtra()
        end

        -- ── Événements supplémentaires (menace, absorb, auras) ──────
        RegisterSupplementaryEvents()

        -- ── Updater de durée des auras ──────────────────────────────
        E.StartAuraDurationUpdater(frames)

        -- ── Appliquer tailles, polices et offsets ───────────────────
        UF.RefreshAllUnits()

        -- ── Totems du chaman (TotemBar.lua) : Blizzard's TotemFrame
        -- vanishes with the Blizzard player frame oUF hides.
        if TomoMod_TotemBar and TomoMod_TotemBar.Initialize then TomoMod_TotemBar.Initialize() end

    end)
    initialized = true

    -- Look "Animation": the halo takes over player / target / ToT / pet.
    if TomoMod_AnimHUD and TomoMod_AnimHUD.Sync then TomoMod_AnimHUD.Sync() end
end

-- =====================================
-- LOOK "ANIMATION" (Modules/Interface/AnimHUD, 1.3.2)
-- The halo replaces the frames of the player, the target, the target of
-- target and the pet (the last two can be kept, AnimHUD options). Those
-- frames are switched off the oUF way (UnregisterUnitWatch + Hide) and
-- flagged, so the move mode and the master switch leave them alone, and
-- switched back on when the look changes. Out of combat only (protected
-- frames); AnimHUD defers its sync to the end of combat.
-- =====================================
local ANIM_UNITS = { "player", "target", "targettarget", "pet" }

function UF.ApplyAnimationVisibility()
    if InCombatLockdown() then return end
    local root = TomoModForeverDB and TomoModForeverDB.unitFrames
    if not root then return end
    local AH = TomoMod_AnimHUD
    for _, unit in ipairs(ANIM_UNITS) do
        local f = frames[unit]
        if f then
            local hide = root.enabled and AH and AH.HidesUnit and AH.HidesUnit(unit) or false
            if hide and not f._animHidden then
                f._animHidden = true
                if f.SetLocked then f:SetLocked(true) end
                if f.dragFrame then f.dragFrame:Hide() end
                if f.Disable then f:Disable()
                else
                    UnregisterUnitWatch(f)
                    f:Hide()
                end
            elseif not hide and f._animHidden then
                f._animHidden = nil
                local settings = root[unit]
                if root.enabled and settings and settings.enabled ~= false then
                    f:SetAttribute("unit", unit)
                    if isLocked then
                        if f.Enable then f:Enable() else RegisterUnitWatch(f) end
                    else
                        if f.SetLocked then f:SetLocked(false) end
                        f:Show()
                    end
                    UF.RefreshUnit(unit)
                end
            end
        end
    end
end

local function SetBossRuntimeEnabled(enabled)
    local root = TomoModForeverDB and TomoModForeverDB.unitFrames
    local bossDB = root and root.bossFrames
    local BF = TomoMod_BossFrames
    if not BF then return end

    -- BossFrames are a child of the UnitFrames master switch. Preserve the
    -- player's bossFrames.enabled preference while temporarily suspending the
    -- whole UnitFrames family.
    if enabled and bossDB and bossDB.enabled ~= false then
        if not _G.TomoMod_Boss_1 and BF.Initialize then
            BF.Initialize()
            return
        end
        for i = 1, 5 do
            local f = _G["TomoMod_Boss_" .. i]
            if f then
                f:SetAttribute("unit", "boss" .. i)
                RegisterUnitWatch(f)
            end
        end
        if BF.RefreshAll then BF.RefreshAll() end
    else
        for i = 1, 5 do
            local f = _G["TomoMod_Boss_" .. i]
            if f then
                UnregisterUnitWatch(f)
                f:Hide()
                if f.dragFrame then f.dragFrame:Hide() end
                if f.lockLabel then f.lockLabel:Hide() end
            end
        end
    end
end

-- Runtime master switch used by ModuleLifecycle / Accueil.
-- ModuleLifecycle already defers this setter until PLAYER_REGEN_ENABLED when
-- combat lockdown is active, so all protected unit-watch work stays legal.
function UF.SetEnabled(value)
    local root = TomoModForeverDB and TomoModForeverDB.unitFrames
    if not root then return false end
    value = value and true or false
    root.enabled = value

    if not value then
        for _, frame in pairs(frames) do
            if frame then
                if frame.dragFrame then frame.dragFrame:Hide() end
                if frame.Disable then frame:Disable()
                else
                    UnregisterUnitWatch(frame)
                    frame:Hide()
                end
            end
        end
        SetBossRuntimeEnabled(false)
        if TomoMod_AnimHUD and TomoMod_AnimHUD.Sync then TomoMod_AnimHUD.Sync() end
        return true
    end

    if not initialized then
        UF.Initialize()
    else
        for unit, frame in pairs(frames) do
            local settings = root[unit]
            if frame and frame._animHidden then
                -- replaced by the Animation look: stays off
            elseif frame and settings and settings.enabled ~= false then
                if frame.Enable then frame:Enable()
                else RegisterUnitWatch(frame) end
            elseif frame and frame.Disable then
                frame:Disable()
            end
        end
        UF.RefreshAllUnits()
    end

    SetBossRuntimeEnabled(true)
    if TomoMod_AnimHUD and TomoMod_AnimHUD.Sync then TomoMod_AnimHUD.Sync() end
    return true
end

-- =====================================
-- ENREGISTREMENT DU MODULE
-- =====================================
TomoMod_RegisterModule("unitFrames", UF)
