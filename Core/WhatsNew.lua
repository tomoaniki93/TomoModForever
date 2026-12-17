-- ============================================================
-- WhatsNew.lua — "What's New" popup after addon updates
-- Compares TomoModForeverDB.lastSeenVersion with current version.
-- Shown once per version on PLAYER_LOGIN via C_Timer.After.
--
-- [fix] The dimmer used to be orphaned on close. It is a SEPARATE
-- full-screen mouse-blocking frame (the panel is its child), and only
-- WN.Hide() ever hid it -- but the panel was registered in
-- UISpecialFrames, so Escape made Blizzard call
-- TomoModWhatsNewFrame:Hide() directly, bypassing WN.Hide(). The panel
-- vanished, the dimmer stayed: dark screen, mouse dead, nothing to
-- click. MarkSeen() lived in the same bypassed function, so the popup
-- came back on the next login instead of staying closed.
--
-- Brand-new characters hit this every time: the popup is created while
-- the intro cinematic is playing (UIParent hidden, so it is invisible
-- but shown), and the first thing the player does is press Escape to
-- skip the cinematic -- closing a window they never saw.
--
-- Three changes make that state unreachable:
--   1. dimmer and panel are created HIDDEN and only shown once the
--      content is built, so a failure mid-construction leaves nothing
--      on screen (same pattern as Config/Installer.lua).
--   2. an OnHide script on the panel is now the single authority: it
--      hides the dimmer and calls MarkSeen(), so every close path
--      (X, "Compris !", Escape, any external Hide) behaves the same.
--   3. Escape is handled on the frame itself instead of through
--      UISpecialFrames -- which also drops the ToggleGameMenu ->
--      ClearTarget() taint path documented in Core/Forge/ForgeStudio.
--
-- The popup is additionally held back while a cinematic or movie is
-- playing, while in combat, and until a character's SECOND login.
-- ============================================================

TomoMod_WhatsNew = TomoMod_WhatsNew or {}
local WN = TomoMod_WhatsNew
local L  = TomoMod_L

-- [2.0] Drawn with the shared design system (Core/Theme.lua).
local Theme = TomoMod_Theme
local TC = Theme.C
local TMF = TomoModForever
local T = TMF.T

local PANEL_W = 560
local PANEL_H = 540

-- ============================================================
-- CHANGELOG DATA
-- Each version entry: { title = "...", highlights = { "...", ... } }
-- Only keep the last few versions to avoid bloating memory.
-- ============================================================

-- Published for the Changelog config page. One table, two readers: the
-- popup that shows what is new after an update, and the page that lets you
-- read any past version. A second copy would drift the first time a release
-- was added to only one of them.
local CHANGELOG
CHANGELOG = {
    {
        version = "2.1.0",
        highlights = {
            L["wn_210_grimoire"],
            L["wn_210_campfire"],
            L["wn_210_more"],
            L["wn_210_hud"],
            L["wn_210_look"],
            L["wn_210_map"],
            L["wn_210_chatfade"],
            L["wn_210_bags"],
            L["wn_210_cdm"],
            L["wn_210_cdmtest"],
            L["wn_210_cdfbuffs"],
            L["wn_210_sell"],
            L["wn_210_spells"],
            L["wn_210_meter"],
            L["wn_210_light"],
            L["wn_210_reload"],
            L["wn_210_bestiary"],
            L["wn_210_firstlogin"],
            L["wn_210_lootmouse"],
            L["wn_210_fixes"],
        },
    },
    {
        version = "2.0.2",
        highlights = {
            L["wn_202_map"],
            L["wn_202_cdm"],
            L["wn_202_totem"],
            L["wn_202_huntfeats"],
            L["wn_202_diag"],
        },
    },
    {
        version = "2.0.1",
        highlights = {
            L["wn_201_lootroll"],
            L["wn_201_restock"],
            L["wn_201_huntfeats"],
            L["wn_201_quickbar"],
            L["wn_201_group"],
            L["wn_201_keys"],
            L["wn_201_codex"],
            L["wn_201_waypoint"],
            L["wn_201_combat"],
            L["wn_201_rollfix"],
            L["wn_201_restockfix"],
        },
    },
    {
        version = "2.0.0",
        highlights = {
            L["wn_200_edit"],
            L["wn_200_options"],
            L["wn_200_home"],
            L["wn_200_wizard"],
            L["wn_200_look"],
            L["wn_200_commands"],
            L["wn_200_kept"],
            L["wn_200_auction"],
        },
    },
    {
        version = "1.4.5",
        highlights = {
            L["wn_145_bestiary"],
        },
    },
    {
        version = "1.4.4",
        highlights = {
            L["wn_144_curveball"],
            L["wn_144_games"],
            L["wn_144_auction"],
            L["wn_144_shop"],
        },
    },
    {
        version = "1.4.3",
        highlights = {
            L["wn_143_rares"],
            L["wn_143_alts"],
            L["wn_143_fishing"],
            L["wn_143_rearm"],
            L["wn_143_hunter"],
            L["wn_143_bg"],
            L["wn_143_dotkill"],
            L["wn_143_threat"],
        },
    },
    {
        version = "1.4.2",
        highlights = {
            L["wn_142_briefing"],
            L["wn_142_party"],
            L["wn_142_items"],
            L["wn_142_boats"],
        },
    },
    {
        version = "1.4.1",
        highlights = {
            L["wn_141_bars"],
            L["wn_141_sets"],
            L["wn_141_ornate"],
            L["wn_141_travel"],
            L["wn_141_codex"],
            L["wn_141_dialogue"],
            L["wn_141_kb"],
        },
    },
    {
        version = "1.4.0b",
        highlights = {
            L["wn_140b_reyes"],
            L["wn_140b_wailing"],
            L["wn_140b_pins"],
        },
    },
    {
        version = "1.4.0",
        highlights = {
            L["wn_140_colour"],
            L["wn_140_look"],
            L["wn_140_mapkey"],
            L["wn_140_simple"],
            L["wn_140_power"],
            L["wn_140_dialogue"],
            L["wn_140_fixes"],
        },
    },
    {
        version = "1.3.9",
        highlights = {
            L["wn_139_dialogue"],
            L["wn_139_scene"],
            L["wn_139_rewards"],
            L["wn_139_books"],
            L["wn_139_overlord"],
            L["wn_139_glow"],
            L["wn_139_maps"],
            L["wn_139_forever"],
            L["wn_139_fixes"],
        },
    },
    {
        version = "1.3.8",
        highlights = {
            L["wn_138_party"],
        },
    },
    {
        version = "1.3.7",
        highlights = {
            L["wn_137_bars"],
            L["wn_137_edge"],
            L["wn_137_xp"],
            L["wn_137_polish"],
            L["wn_137_party"],
        },
    },
    {
        version = "1.3.6",
        highlights = {
            L["wn_136_forever"],
            L["wn_136_levelup"],
            L["wn_136_toasts"],
            L["wn_136_tooltip"],
            L["wn_136_mana"],
            L["wn_136_gather"],
            L["wn_136_fishing"],
            L["wn_136_map"],
            L["wn_136_anim"],
            L["wn_136_memory"],
            L["wn_136_diag"],
        },
    },
    {
        version = "1.3.5",
        highlights = {
            L["wn_135_tracker"],
            L["wn_135_sort"],
            L["wn_135_clicks"],
            L["wn_135_items"],
            L["wn_135_trainer"],
        },
    },
    {
        version = "1.3.4",
        highlights = {
            L["wn_134_tracker"],
            L["wn_134_deathrecap"],
            L["wn_134_dmstable"],
            L["wn_134_dmwindows"],
            L["wn_134_feralcp"],
        },
    },
    {
        version = "1.3.3",
        highlights = {
            L["wn_133_auras"],
            L["wn_133_look"],
            L["wn_133_level"],
            L["wn_133_options"],
            L["wn_133_debug"],
            L["wn_133_clicks"],
            L["wn_133_bank"],
            L["wn_133_bagtoggle"],
            L["wn_133_questslot"],
            L["wn_133_questdone"],
        },
    },
    {
        version = "1.3.2",
        highlights = {
            L["wn_132_anim"],
            L["wn_132_cast"],
            L["wn_132_fx"],
        },
    },
    {
        version = "1.3.1",
        highlights = {
            L["wn_131_classpower"],
            L["wn_131_combo"],
            L["wn_131_nopower"],
        },
    },
    {
        version = "1.3.0",
        highlights = {
            L["wn_130_totems"],
            L["wn_130_omen"],
            L["wn_130_buffcombat"],
        },
    },
    {
        version = "1.2.9",
        highlights = {
            L["wn_129_forever"],
            L["wn_129_loot"],
            L["wn_129_zones"],
            L["wn_129_triage"],
        },
    },
    {
        version = "1.2.8",
        highlights = {
            L["wn_128_ranks"],
            L["wn_128_questitems"],
            L["wn_128_alts"],
            L["wn_128_names"],
            L["wn_128_tracker"],
            L["wn_128_questie"],
        },
    },
    {
        version = "1.2.7",
        highlights = {
            L["wn_127_alts"],
            L["wn_127_guild"],
            L["wn_127_recent"],
            L["wn_127_sparkles"],
            L["wn_127_tracker"],
        },
    },
    {
        version = "1.2.6",
        highlights = {
            L["wn_126_dquests"],
            L["wn_126_levels"],
            L["wn_126_slash"],
        },
    },
    {
        version = "1.2.5",
        highlights = {
            L["wn_125_elites"],
            L["wn_125_mana"],
            L["wn_125_levels"],
            L["wn_125_codexbtn"],
        },
    },
    {
        version = "1.2.4",
        highlights = {
            L["wn_124_triage"],
            L["wn_124_quests"],
        },
    },
    {
        version = "1.2.3",
        highlights = {
            L["wn_123_flight"],
            L["wn_123_pet"],
        },
    },
    {
        version = "1.2.2",
        highlights = {
            L["wn_122_tabs"],
            L["wn_122_overflow"],
            L["wn_122_trainer"],
            L["wn_122_camp"],
            L["wn_122_map"],
            L["wn_122_graphics"],
        },
    },
    {
        version = "1.2.1",
        highlights = {
            L["wn_121_bags"],
            L["wn_121_trainer"],
            L["wn_121_codex"],
            L["wn_121_pet"],
            L["wn_121_fixes"],
        },
    },
    {
        version = "1.2.0",
        highlights = {
            L["wn_120_mail"],
            L["wn_120_flight"],
            L["wn_120_flightmap"],
            L["wn_120_res"],
            L["wn_120_errors"],
            L["wn_120_train"],
            L["wn_120_camera"],
        },
    },
    {
        version = "1.1.3",
        highlights = {
            L["wn_113_actionbars"],
            L["wn_113_barfade"],
            L["wn_113_layout"],
            L["wn_113_magnet"],
            L["wn_113_tracker"],
            L["wn_113_chat"],
            L["wn_113_bags"],
            L["wn_113_narrow"],
            L["wn_113_waypoint"],
        },
    },
    {
        version = "1.1.2",
        highlights = {
            L["wn_112_healer"],
            L["wn_112_arrows"],
            L["wn_112_waypoint"],
            L["wn_112_i18n"],
            L["wn_112_removed"],
            L["wn_112_fixes"],
        },
    },
    {
        version = "1.1.1",
        highlights = {
            L["wn_111_camp"],
            L["wn_111_leave"],
            L["wn_111_signals"],
        },
    },
    {
        version = "1.1.0",
        highlights = {
            L["wn_110_gui"],
            L["wn_110_studios"],
            L["wn_110_showme"],
            L["wn_110_search"],
            L["wn_110_adventure"],
            L["wn_110_xpbar"],
            L["wn_110_power"],
            L["wn_110_anim"],
        },
    },
    {
        version = "1.0.1",
        highlights = {
            L["wn_101_minimap_daycycle"],
            L["wn_101_minimap_zonetext"],
            L["wn_101_minimap_persist"],
            L["wn_101_player_power"],
            L["wn_101_power_toggle"],
        },
    },
    {
        version = "1.0.0",
        highlights = {
            L["wn_100_first_release"],
            L["wn_100_removed_modules"],
            L["wn_100_palette"],
            L["wn_100_fresh_settings"],
        },
    },
}

WN.CHANGELOG = CHANGELOG

-- Returns the release list, newest first. Nil-safe for callers that load
-- before WhatsNew has run.
function WN.GetChangelog()
    return CHANGELOG
end

-- ============================================================
-- VERSION COMPARISON
-- ============================================================

local function GetCurrentVersion()
    return C_AddOns.GetAddOnMetadata("TomoModForever", "Version") or "0.0.0"
end

local function ShouldShow()
    if not TomoModForeverDB then return false end
    local current = GetCurrentVersion()
    local seen    = TomoModForeverDB.lastSeenVersion or ""
    return seen ~= current
end

local function MarkSeen()
    if TomoModForeverDB then
        TomoModForeverDB.lastSeenVersion = GetCurrentVersion()
    end
end

-- ============================================================
-- GATES
-- ============================================================

-- Per-character login counter. TomoModForeverCharDB is declared as
-- SavedVariablesPerCharacter in the TOC, so it starts empty on every
-- freshly created character. A /reload counts as a login, which is
-- fine: past the first one, the player is out of the intro sequence.
local function BumpLoginCount()
    if type(_G.TomoModForeverCharDB) ~= "table" then _G.TomoModForeverCharDB = {} end
    local db = _G.TomoModForeverCharDB
    db.loginCount = (tonumber(db.loginCount) or 0) + 1
    return db.loginCount
end

-- A brand-new character should not be greeted by a changelog while it
-- is still in the intro sequence, so the popup waits for login #2.
function WN.IsReturningCharacter()
    local db = _G.TomoModForeverCharDB
    return (tonumber(db and db.loginCount) or 0) >= 2
end

-- Never put a full-screen modal in front of a cinematic or a fight.
local function IsBlocked()
    if _G.CinematicFrame and _G.CinematicFrame:IsShown() then return true end
    if _G.MovieFrame and _G.MovieFrame:IsShown() then return true end
    if type(_G.InCinematic) == "function" and InCinematic() then return true end
    if InCombatLockdown() or UnitAffectingCombat("player") then return true end
    return false
end

-- ============================================================
-- FIND ENTRY FOR CURRENT VERSION
-- ============================================================

local function GetCurrentEntry()
    local ver = GetCurrentVersion()
    for _, entry in ipairs(CHANGELOG) do
        if entry.version == ver then
            return entry
        end
    end
    return nil
end

-- ============================================================
-- UI
-- ============================================================

local frame

-- A 1.x player who went through the old installer is offered the 2.0
-- tools from here, once (Core/Database.lua sets installer.seenV2 = false).
local function OffersV2Tour()
    local ins = TomoModForeverDB and TomoModForeverDB.installer
    return type(ins) == "table" and ins.seenV2 == false
end

local function CreateFrame_WN()
    if frame then return frame end

    -- Dimmer: created hidden (see the header of this file).
    local dimmer = CreateFrame("Frame", nil, UIParent)
    dimmer:SetFrameStrata("DIALOG")
    dimmer:SetFrameLevel(140)
    dimmer:SetAllPoints()
    local dimTex = dimmer:CreateTexture(nil, "BACKGROUND")
    dimTex:SetAllPoints()
    dimTex:SetColorTexture(0, 0, 0, 0.55)
    dimmer:EnableMouse(true)
    dimmer:Hide()

    frame = CreateFrame("Frame", "TomoModWhatsNewFrame", dimmer)
    frame:SetSize(PANEL_W, PANEL_H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel(141)
    Theme.Panel(frame, TC.bg, TC.borderHi)
    Theme.Shadow(frame, 22, 0.9)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()

    frame._dimmer = dimmer

    -- Single authority for closing: the X, the buttons, Escape or any
    -- external Hide() all land here.
    frame:SetScript("OnHide", function(self)
        -- An ancestor hiding us (UIParent during a cinematic) is not a close.
        if self:IsShown() then return end
        dimmer:Hide()
        if self._browsing then
            self._browsing = nil
            return
        end
        MarkSeen()
        if OffersV2Tour() then TomoModForeverDB.installer.seenV2 = true end
    end)

    -- Escape handled here, never through UISpecialFrames (taint), and not
    -- in combat: SetPropagateKeyboardInput is protected there.
    frame:EnableKeyboard(true)
    frame:SetScript("OnKeyDown", function(self, key)
        if InCombatLockdown() then return end
        if key == "ESCAPE" then
            self:SetPropagateKeyboardInput(false)
            WN.Hide()
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)

    -- Header
    local header = CreateFrame("Frame", nil, frame)
    header:SetHeight(52)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    Theme.Fill(header, TC.panel, "BACKGROUND", -7)
    local accent = header:CreateTexture(nil, "ARTWORK")
    accent:SetTexture(Theme.WHITE)
    accent:SetHeight(2)
    accent:SetPoint("TOPLEFT")
    accent:SetPoint("TOPRIGHT")
    Theme.SetColor(accent, TC.accent, 0.9)
    local line = Theme.Divider(header, false, TC.border)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")

    local logo = header:CreateTexture(nil, "ARTWORK")
    logo:SetSize(30, 30)
    logo:SetPoint("LEFT", 14, 0)
    logo:SetTexture(Theme.LOGO)

    local title = Theme.Text(header, 14, "semi", TC.text)
    title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    frame._title = title

    local close = Theme.IconButton(header, "close", 30, function() WN.Hide() end)
    close:SetPoint("RIGHT", -10, 0)

    -- Scrolling content (mouse wheel, thin gold thumb when needed)
    local scrollFrame = CreateFrame("ScrollFrame", nil, frame)
    scrollFrame:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 20, -16)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 64)
    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetWidth(PANEL_W - 46)
    scrollChild:SetHeight(1)
    scrollFrame:SetScrollChild(scrollChild)

    local thumb = frame:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(Theme.WHITE)
    thumb:SetWidth(3)
    Theme.SetColor(thumb, TC.accent, 0.7)
    thumb:Hide()
    local function UpdateThumb()
        local viewH = scrollFrame:GetHeight() or 0
        local contentH = scrollChild:GetHeight() or 0
        local range = contentH - viewH
        if range <= 1 or viewH <= 0 then thumb:Hide() return end
        local h = math.max(24, viewH * viewH / contentH)
        local pos = (scrollFrame:GetVerticalScroll() or 0) / range
        thumb:SetHeight(h)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", scrollFrame, "TOPRIGHT", 14, -pos * (viewH - h))
        thumb:Show()
    end
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local range = math.max(0, (scrollChild:GetHeight() or 0) - (self:GetHeight() or 0))
        local v = math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * 40))
        self:SetVerticalScroll(v)
        UpdateThumb()
    end)
    frame._scrollChild = scrollChild
    frame._scrollFrame = scrollFrame
    frame._updateThumb = UpdateThumb

    -- Footer
    local foot = CreateFrame("Frame", nil, frame)
    foot:SetHeight(56)
    foot:SetPoint("BOTTOMLEFT", 1, 1)
    foot:SetPoint("BOTTOMRIGHT", -1, 1)
    Theme.Fill(foot, TC.panel, "BACKGROUND", -7)
    local fline = Theme.Divider(foot, false, TC.border)
    fline:SetPoint("TOPLEFT")
    fline:SetPoint("TOPRIGHT")

    frame._ok = Theme.Button(foot, L["wn_btn_ok"], "primary", 140, 34, function() WN.Hide() end)
    frame._ok:SetPoint("RIGHT", -14, 0)

    -- The 2.0 tour for players coming from 1.x.
    frame._edit = Theme.Button(foot, T("Ouvrir le mode édition", "Open the edit mode"), "secondary", nil, 34, function()
        WN.Hide()
        if TMF.EditMode then TMF.EditMode.Open() end
    end)
    frame._edit:SetIcon("move", 14)
    frame._edit:SetPoint("LEFT", 14, 0)
    frame._wizard = Theme.Button(foot, T("Feu de camp", "Campfire"), "secondary", nil, 34, function()
        WN.Hide()
        TMF.OpenInstaller(true)
    end)
    frame._wizard:SetIcon("wand", 14)
    frame._wizard:SetPoint("LEFT", frame._edit, "RIGHT", 8, 0)

    return frame
end

-- ============================================================
-- POPULATE CONTENT
-- ============================================================

local pool = {}

local function PopulateContent(entry, browsing)
    local f = CreateFrame_WN()
    local parent = f._scrollChild
    local width = PANEL_W - 46

    for _, r in ipairs(pool) do r:Hide() end
    local used = 0
    local function Text(size, weight, color)
        used = used + 1
        local fs = pool[used]
        if not fs then
            fs = Theme.Text(parent, size, weight, color)
            pool[used] = fs
        end
        Theme.SetFont(fs, size, weight)
        Theme.SetColor(fs, color)
        fs:SetWordWrap(true)
        fs:SetWidth(width)
        fs:SetSpacing(3)
        fs:ClearAllPoints()
        fs:Show()
        return fs
    end

    f._title:SetText("TomoMod Forever  |  " .. L["wn_title"])

    local y = 0
    local ver = Text(20, "semi", TC.accentHi)
    ver:SetPoint("TOPLEFT", 0, y)
    ver:SetText(string.format(L["wn_version"], entry.version))
    y = y - 32

    local sub = Text(11, "regular", TC.textDim)
    sub:SetPoint("TOPLEFT", 0, y)
    sub:SetText(L["wn_subtitle"])
    y = y - (sub:GetStringHeight() or 14) - 14

    if not f._dots then f._dots = {} end
    for _, d in ipairs(f._dots) do d:Hide() end
    for i, text in ipairs(entry.highlights) do
        local dot = f._dots[i]
        if not dot then
            dot = Theme.IconTexture(parent, "dot", 8, TC.accent)
            f._dots[i] = dot
        end
        dot:ClearAllPoints()
        dot:SetPoint("TOPLEFT", 2, y - 5)
        dot:Show()
        local fs = Text(12, "regular", TC.text)
        fs:SetWidth(width - 18)
        fs:SetPoint("TOPLEFT", 18, y)
        fs:SetText(text)
        y = y - (fs:GetStringHeight() or 16) - 12
    end

    y = y - 4
    local remind = Text(11, "regular", TC.textDim)
    remind:SetPoint("TOPLEFT", 0, y)
    remind:SetText(L["wn_footer"])
    y = y - (remind:GetStringHeight() or 14) - 8

    parent:SetHeight(math.abs(y) + 12)
    f._scrollFrame:SetVerticalScroll(0)
    C_Timer.After(0, f._updateThumb)

    local tour = (not browsing) and OffersV2Tour()
    f._edit:SetShown(tour)
    f._wizard:SetShown(tour)
end

-- ============================================================
-- SHOW / HIDE
-- ============================================================

-- Bypasses every gate on purpose: this is the manual/debug entry point.
-- The automatic path is WN.TryShow().
function WN.Show()
    local entry = GetCurrentEntry()
    if not entry then
        MarkSeen()
        return
    end
    -- Content is built BEFORE anything becomes visible: both frames are
    -- created hidden, so an error in PopulateContent leaves a clean
    -- screen instead of a dimmer with no dialog behind it.
    PopulateContent(entry, false)
    frame._dimmer:Show()
    frame:Show()
end

-- Opens the popup on a given release, for the Changelog config page.
--
-- The page used to lay the notes out inline and they came out overlapping:
-- the info-text widget measures its height right after SetText, before the
-- frame has a width, so a wrapped paragraph measures as a single line. This
-- popup already solves that with a real scroll frame, so the page hands the
-- text to it rather than growing a second layout engine.
function WN.ShowVersion(version)
    if type(CHANGELOG) ~= "table" then return false end

    local entry
    for _, rel in ipairs(CHANGELOG) do
        if tostring(rel.version) == tostring(version) then entry = rel; break end
    end
    if not entry then return false end

    if not frame then CreateFrame_WN() end
    if not frame then return false end

    PopulateContent(entry, true)
    frame._browsing = true
    frame._dimmer:Show()
    frame:Show()
    return true
end

function WN.Hide()
    -- The OnHide script hides the dimmer and calls MarkSeen().
    if frame then
        frame:Hide()
    else
        MarkSeen()
    end
end

-- ============================================================
-- AUTO TRIGGER (called from Init.lua)
-- ============================================================

-- Retry cadence while a cinematic or a fight is in the way. The ceiling
-- is generous (~5 min) but finite: past it we give up WITHOUT marking
-- the version seen, so the changelog simply shows up next session.
local RETRY_DELAY  = 2
local MAX_ATTEMPTS = 150

function WN.TryShow(attempt)
    attempt = tonumber(attempt) or 1
    if not ShouldShow() then return end

    -- Skip if installer is about to show (first run)
    if TomoModForeverDB and TomoModForeverDB.installer and not TomoModForeverDB.installer.completed then
        MarkSeen()
        return
    end

    -- [fix] A character's very first login is the intro sequence:
    -- cinematic, first steps, and a player who has not asked for a
    -- changelog yet. Deliberately no MarkSeen() here -- the popup is
    -- postponed, not consumed.
    if not WN.IsReturningCharacter() then return end

    if IsBlocked() then
        if attempt < MAX_ATTEMPTS then
            C_Timer.After(RETRY_DELAY, function() WN.TryShow(attempt + 1) end)
        end
        return
    end

    WN.Show()
end

-- ============================================================
-- PER-CHARACTER LOGIN COUNTER
-- ============================================================
-- PLAYER_LOGIN fires once per session and well before Init.lua's
-- 3-second TryShow timer, so the counter is always up to date by the
-- time the gate reads it.
local loginWatcher = CreateFrame("Frame")
loginWatcher:RegisterEvent("PLAYER_LOGIN")
loginWatcher:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    BumpLoginCount()
end)
