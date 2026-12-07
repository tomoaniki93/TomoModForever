-- =====================================================================
-- Modules/QOL/Forever/QuickBar.lua -- TMF quick bar (2.0.1)
--
-- A small bar in the spirit of the micro menu, with TMF's own buttons
-- (icons drawn for TMF, Assets/Textures/QuickBar):
--   * Settings     left: the TMF settings  -  right: the edit mode
--   * Codex        left: the dungeon codex  -  right: its Bestiary tab
--   * Feats        the hunting ranks and feats (HuntFeats.lua)
--   * Games        the flight games picker (/tmfgame)
-- A button whose module is off (codex, games) is left out, and each one
-- can be hidden in the settings.
--
-- Placed in the edit mode (element "Quick bar", group Interface), as a
-- row or a column, with its size and spacing. Mouseover option: the bar
-- fades out and comes back when the mouse is over it (or while the edit
-- mode is open).
-- =====================================================================

TomoMod_QuickBar = TomoMod_QuickBar or {}
local QB = TomoMod_QuickBar

local ART    = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\QuickBar\\"
local SOLID  = "Interface\\Buttons\\WHITE8X8"
local FADE_C = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Codex\\fade_c.tga"

local BRONZE = { 0.620, 0.420, 0.210 }
local GOLD   = { 0.788, 0.635, 0.322 }
local YELLOW = { 1.000, 0.820, 0.000 }
local TEXT   = { 0.949, 0.922, 0.859 }
local DIM    = { 0.660, 0.620, 0.540 }
local GREEN  = { 0.450, 0.900, 0.400 }

local IS_FR = GetLocale() == "frFR"
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end

local function DB() return TomoModForeverDB and TomoModForeverDB.quickBar end
local function Get(path)
    local t = TomoModForeverDB
    for k in path:gmatch("[^.]+") do
        if type(t) ~= "table" then return nil end
        t = t[k]
    end
    return t
end

local function Call(global, fn, ...)
    local m = _G[global]
    if m and type(m[fn]) == "function" then return m[fn](...) end
end

-- ---------------------------------------------------------------------
-- Buttons
-- ---------------------------------------------------------------------
QB.BUTTONS = {
    {
        key = "settings", icon = "settings",
        title = function() return T("Réglages TMF", "TMF settings") end,
        hint = { { T("Clic gauche", "Left click"), T("ouvrir les réglages", "open the settings") },
                 { T("Clic droit", "Right click"), T("mode édition", "edit mode") } },
        slash = "/tmf",
        click = function(button)
            local TMF = _G.TomoModForever
            if not TMF then return end
            if button == "RightButton" then
                if TMF.EditMode and TMF.EditMode.Toggle then TMF.EditMode.Toggle() end
            elseif TMF.ToggleOptions then
                TMF.ToggleOptions()
            end
        end,
    },
    {
        key = "codex", icon = "codex",
        title = function() return T("Codex des donjons", "Dungeon codex") end,
        hint = { { T("Clic gauche", "Left click"), T("ouvrir le codex", "open the codex") },
                 { T("Clic droit", "Right click"), T("bestiaire", "bestiary") } },
        slash = "/codex",
        available = function() return Get("dungeonCodex.enabled") ~= false and _G.TomoMod_DungeonCodex ~= nil end,
        click = function(button)
            if button == "RightButton" then Call("TomoMod_DungeonCodex", "OpenBestiary")
            else Call("TomoMod_DungeonCodex", "Toggle") end
        end,
    },
    {
        key = "feats", icon = "feats",
        title = function() return T("Hauts faits de chasse", "Hunting feats") end,
        hint = { { T("Clic", "Click"), T("rangs et hauts faits", "ranks and feats") } },
        slash = "/tmf hf",
        available = function()
            local HF = _G.TomoMod_HuntFeats
            return HF ~= nil and HF.Enabled and HF.Enabled()
        end,
        status = function()
            local HF = _G.TomoMod_HuntFeats
            if not (HF and HF.MyRank) then return nil end
            local idx, rank, kills = HF.MyRank()
            local got, all = 0, 0
            if HF.Points then got, all = HF.Points() end
            local name = rank and (IS_FR and rank.fr or rank.en) or T("pas encore de rang", "no rank yet")
            return string.format(T("Rang : %s  -  %d tués  -  %d / %d points", "Rank: %s  -  %d killed  -  %d / %d points"),
                name, kills or 0, got, all), idx
        end,
        click = function() Call("TomoMod_HuntFeats", "Toggle") end,
    },
    {
        key = "games", icon = "games",
        title = function() return T("Jeux de TMF", "TMF games") end,
        hint = { { T("Clic", "Click"), T("choisir un jeu (gemmes, solitaire, memory, curveball)", "pick a game (gems, solitaire, memory, curveball)") } },
        slash = "/tmfgame",
        -- /tmfgame works whether the flight offer is on or not.
        available = function() return SlashCmdList ~= nil and SlashCmdList.TMFGAME ~= nil end,
        click = function()
            if InCombatLockdown and InCombatLockdown() then
                print("|cffffd100TomoModForever|r " .. T("Les jeux attendent la fin du combat.", "The games wait for the end of the fight."))
                return
            end
            local slash = SlashCmdList and SlashCmdList.TMFGAME
            if slash then slash("") end
        end,
    },
}

-- ---------------------------------------------------------------------
-- Frame
-- ---------------------------------------------------------------------
local bar, buttons = nil, {}
local editPreview = false
local hoverAlpha, targetAlpha = 1, 1

local function Edge(parent, color, alpha, layer)
    local lines = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = parent:CreateTexture(nil, layer or "BORDER")
        t:SetTexture(SOLID)
        t:SetVertexColor(color[1], color[2], color[3], alpha or 1)
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT"); t:SetPoint(side .. "RIGHT"); t:SetHeight(1)
        else
            t:SetPoint("TOP" .. side); t:SetPoint("BOTTOM" .. side); t:SetWidth(1)
        end
        lines[#lines + 1] = t
    end
    return lines
end

local function PaintEdge(lines, c, a) for _, t in ipairs(lines) do t:SetVertexColor(c[1], c[2], c[3], a or 1) end end

local function IsOver()
    if not bar then return false end
    if bar:IsMouseOver() then return true end
    for _, b in ipairs(buttons) do if b:IsShown() and b:IsMouseOver() then return true end end
    return false
end

local function ShowTooltip(b)
    local def = b.def
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:AddLine(def.title(), YELLOW[1], YELLOW[2], YELLOW[3])
    if def.status then
        local line = def.status()
        if line then GameTooltip:AddLine(line, GOLD[1], GOLD[2], GOLD[3], true) end
    end
    for _, h in ipairs(def.hint or {}) do
        GameTooltip:AddDoubleLine(h[1], h[2], GREEN[1], GREEN[2], GREEN[3], TEXT[1], TEXT[2], TEXT[3])
    end
    if def.slash then GameTooltip:AddLine(def.slash, DIM[1], DIM[2], DIM[3]) end
    GameTooltip:Show()
end

local function NewButton(def)
    local b = CreateFrame("Button", nil, bar)
    b.def = def
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    local FC = TomoMod_ForeverChrome
    if FC and FC.Fill then FC.Fill(bg, 0.95) else bg:SetTexture(SOLID); bg:SetVertexColor(0.07, 0.056, 0.04, 0.95) end
    b.glow = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.glow:SetTexture(FADE_C); b.glow:SetAllPoints(); b.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.10)
    b.edge = Edge(b, BRONZE, 0.95)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(ART .. def.icon .. ".tga")
    b.icon:SetPoint("CENTER")
    b.icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    b:SetScript("OnEnter", function(self)
        PaintEdge(self.edge, YELLOW, 1)
        self.icon:SetVertexColor(YELLOW[1], YELLOW[2], YELLOW[3])
        self.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.28)
        ShowTooltip(self)
    end)
    b:SetScript("OnLeave", function(self)
        PaintEdge(self.edge, BRONZE, 0.95)
        self.icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
        self.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.10)
        GameTooltip:Hide()
    end)
    b:SetScript("OnMouseDown", function(self) self.icon:SetPoint("CENTER", 1, -1) end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetPoint("CENTER", 0, 0) end)
    b:SetScript("OnClick", function(_, button)
        local ok, err = pcall(def.click, button)
        if not ok then
            local TMF = _G.TomoModForever
            if TMF and TMF.Print then TMF.Print(tostring(err)) end
        end
    end)
    return b
end

local function CreateBar()
    if bar then return bar end
    bar = CreateFrame("Frame", "TomoMod_QuickBarFrame", UIParent)
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:SetSize(10, 10)
    for i, def in ipairs(QB.BUTTONS) do buttons[i] = NewButton(def) end
    -- Mouseover: a soft fade towards the wanted alpha.
    bar:SetScript("OnUpdate", function(self, elapsed)
        self.tick = (self.tick or 0) + elapsed
        if self.tick < 0.05 then return end
        local dt = self.tick
        self.tick = 0
        local db = DB()
        if db and db.mouseover and not editPreview then
            targetAlpha = IsOver() and 1 or (db.fadeAlpha or 0)
        else
            targetAlpha = 1
        end
        if hoverAlpha ~= targetAlpha then
            local step = dt * 5
            if hoverAlpha < targetAlpha then hoverAlpha = math.min(targetAlpha, hoverAlpha + step)
            else hoverAlpha = math.max(targetAlpha, hoverAlpha - step) end
            self:SetAlpha(hoverAlpha)
        end
    end)
    return bar
end

local function Shown(def)
    local db = DB()
    if db and db.show and db.show[def.key] == false then return false end
    if def.available and not def.available() then return false end
    return true
end

--- Lays the buttons out: row or column, size and spacing.
local function Layout()
    if not bar then return end
    local db = DB() or {}
    local size = db.size or 30
    local gap = db.spacing or 4
    local vertical = db.orientation == "vertical"
    local n = 0
    for _, b in ipairs(buttons) do
        if Shown(b.def) then
            b:SetSize(size, size)
            b.icon:SetSize(math.floor(size * 0.70), math.floor(size * 0.70))
            b:ClearAllPoints()
            local off = n * (size + gap)
            if vertical then b:SetPoint("TOP", bar, "TOP", 0, -off)
            else b:SetPoint("LEFT", bar, "LEFT", off, 0) end
            b:Show()
            n = n + 1
        else
            b:Hide()
        end
    end
    n = math.max(1, n)
    local long = n * size + (n - 1) * gap
    if vertical then bar:SetSize(size, long) else bar:SetSize(long, size) end
end

local function ApplyPosition()
    local db = DB()
    if not bar then return end
    local U = TomoMod_Utils
    if db and db.position and U and U.ApplyFramePosition then
        U.ApplyFramePosition(bar, db.position)
    else
        bar:ClearAllPoints()
        bar:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -250, 4)
    end
end

--- Edit mode: the bar stays fully visible while it is open.
function QB.Preview(on)
    editPreview = on and true or false
    if bar and editPreview then hoverAlpha = 1; bar:SetAlpha(1) end
end

function QB.ApplySettings()
    local db = DB()
    if not (db and db.enabled) then
        if bar then bar:Hide() end
        return
    end
    CreateBar()
    bar:SetScale(db.scale or 1)
    Layout()
    ApplyPosition()
    if not db.mouseover then hoverAlpha = 1; bar:SetAlpha(1)
    elseif not IsOver() and not editPreview then hoverAlpha = db.fadeAlpha or 0; bar:SetAlpha(hoverAlpha) end
    bar:Show()
end

function QB.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    QB.ApplySettings()
end

-- Modules turned on or off later (codex, games): the buttons follow.
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function()
    C_Timer.After(1, function() if bar and bar:IsShown() then Layout() end end)
end)

function QB.Initialize()
    if not DB() then return end
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    QB.ApplySettings()
end
