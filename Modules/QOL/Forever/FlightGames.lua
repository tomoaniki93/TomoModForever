-- =====================================================================
-- FlightGames.lua -- the flight games hub (1.4.4)
-- =====================================================================
-- On boarding a flight path long enough (flightGame.minFlight seconds,
-- from TMF's flight timer; a flight it does not know yet counts as long),
-- a small window offers the games: Curveball, Gems, Solitaire, Memory.
-- The player picks one or declines. A game opened for a flight closes on
-- landing (its state is kept for the session), and warns ten seconds
-- before; a fight closes it at once. /tmfgame opens the choice anytime,
-- /tmfgame gems | solitaire | memory | curveball opens a game.
--
-- The games register here (FG.Register) and build their window with
-- FG.Window: one look for all (bronze frame, title bar to drag, close,
-- landing warning), positions and records saved per game.
-- =====================================================================

TomoMod_FlightGames = TomoMod_FlightGames or {}
local FG = TomoMod_FlightGames

local FONT = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local FONT_M = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local IS_FR = GetLocale() == "frFR"
FG.TEX = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\FlightGames\\"
FG.FONT, FG.FONT_M, FG.WHITE = FONT, FONT_M, WHITE
FG.GOLD = { 1, 0.82, 0.35 }
FG.BRONZE = { 0.55, 0.42, 0.22 }

local function DB() return TomoModForeverDB and TomoModForeverDB.flightGame end
FG.DB = DB
function FG.T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local T = FG.T
function FG.Print(msg) print("|cffffd100TomoModForever|r " .. msg) end

--- Per-character records of a game (a table kept in TomoModForeverCharDB).
function FG.Char(key)
    if type(TomoModForeverCharDB) ~= "table" then TomoModForeverCharDB = {} end
    local c = TomoModForeverCharDB
    if type(c.flightGames) ~= "table" then c.flightGames = {} end
    if type(c.flightGames[key]) ~= "table" then c.flightGames[key] = {} end
    return c.flightGames[key]
end

--- Settings of a game (flightGame[key], made if missing).
function FG.Settings(key)
    local db = DB()
    if not db then return {} end
    if type(db[key]) ~= "table" then db[key] = {} end
    return db[key]
end

function FG.Sound(kind)
    local db = DB()
    if db and db.sound == false then return end
    local K = SOUNDKIT or {}
    local ids = {
        click = K.IG_MAINMENU_OPTION_CHECKBOX_ON, soft = K.IG_MAINMENU_OPTION_CHECKBOX_OFF,
        flip = K.IG_ABILITY_PAGE_TURN or K.IG_MAINMENU_OPTION_CHECKBOX_OFF,
        match = K.IG_QUEST_LIST_SELECT or K.IG_MAINMENU_OPTION_CHECKBOX_ON,
        combo = K.IG_QUEST_LIST_COMPLETE, win = K.LEVEL_UP, lose = K.IG_QUEST_FAILED,
    }
    local id = ids[kind]
    if id and PlaySound then pcall(PlaySound, id, "SFX") end
end

function FG.Clock(s)
    s = math.max(0, math.floor(s or 0))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- ---------------------------------------------------------------------
-- Registry
-- ---------------------------------------------------------------------
-- def = { key, label, icon (path or function), iconCoords, desc, order, Open(flight), Close(),
--         IsOpen(), Record() -> short text for the choice window }
local games, order = {}, {}
local flightGame          -- key of the game opened for the current flight

function FG.Register(def)
    if games[def.key] then return end
    games[def.key] = def
    order[#order + 1] = def
    table.sort(order, function(a, b) return (a.order or 9) < (b.order or 9) end)
end

function FG.Games() return order end
function FG.Get(key) return games[key] end

function FG.OpenGame(key, flight)
    local g = games[key]
    if not g then return end
    if InCombatLockdown() then FG.Print(T("Pas pendant un combat.", "Not during a fight.")) return end
    for _, o in ipairs(order) do
        if o ~= g and o.IsOpen() then o.Close() end
    end
    if flight then flightGame = key end
    FG.Char("hub").last = key
    g.Open(flight)
end

function FG.CloseAll()
    for _, g in ipairs(order) do if g.IsOpen() then g.Close() end end
end

function FG.FromFlight(key) return flightGame == key end

-- ---------------------------------------------------------------------
-- Shared window
-- ---------------------------------------------------------------------
local windows = {}

--- A game window: returns the frame, its body sits in frame.body.
--- opts = { key, title, width, height, hint, onClose, onHide }
function FG.Window(opts)
    local key = opts.key
    local name = "TomoMod_FlightGame_" .. key
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(opts.width + 12, opts.height + 34)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(0.04, 0.035, 0.03, 0.97)
    f:SetBackdropBorderColor(FG.BRONZE[1], FG.BRONZE[2], FG.BRONZE[3], 1)
    f:Hide()
    tinsert(UISpecialFrames, name)   -- Escape closes it

    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", 1, -25)
    line:SetPoint("TOPRIGHT", -1, -25)
    line:SetHeight(1)
    line:SetColorTexture(FG.BRONZE[1], FG.BRONZE[2], FG.BRONZE[3], 0.8)

    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(24)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() f:StartMoving() end)
    bar:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local db = DB()
        if not db then return end
        if type(db.positions) ~= "table" then db.positions = {} end
        local point, _, rel, x, y = f:GetPoint(1)
        db.positions[key] = { point = point, relativePoint = rel, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
    end)
    local title = bar:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT, 12, "")
    title:SetPoint("LEFT", 8, 0)
    title:SetTextColor(FG.GOLD[1], FG.GOLD[2], FG.GOLD[3])
    title:SetText(opts.title)
    f.hint = bar:CreateFontString(nil, "OVERLAY")
    f.hint:SetFont(FONT_M, 10, "")
    f.hint:SetPoint("LEFT", title, "RIGHT", 12, 0)
    f.hint:SetTextColor(0.66, 0.62, 0.54)
    f.hint:SetText(opts.hint or "")
    f.landing = bar:CreateFontString(nil, "OVERLAY")
    f.landing:SetFont(FONT, 11, "")
    f.landing:SetPoint("RIGHT", -30, 0)
    f.landing:SetTextColor(1, 0.5, 0.3)
    local close = CreateFrame("Button", nil, bar)
    close:SetSize(20, 20)
    close:SetPoint("RIGHT", -2, 0)
    close.t = close:CreateFontString(nil, "OVERLAY")
    close.t:SetFont(FONT, 14, "")
    close.t:SetPoint("CENTER")
    close.t:SetText("x")
    close.t:SetTextColor(0.8, 0.7, 0.55)
    close:SetScript("OnEnter", function(s) s.t:SetTextColor(1, 0.4, 0.3) end)
    close:SetScript("OnLeave", function(s) s.t:SetTextColor(0.8, 0.7, 0.55) end)
    close:SetScript("OnClick", function() if opts.onClose then opts.onClose() else f:Hide() end end)

    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", 6, -28)
    f.body:SetSize(opts.width, opts.height)
    if opts.onHide then f:SetScript("OnHide", opts.onHide) end

    local db = DB() or {}
    local p = type(db.positions) == "table" and db.positions[key] or {}
    f:SetPoint(p.point or "CENTER", UIParent, p.relativePoint or "CENTER", p.x or 0, p.y or 40)
    f:SetScale(db.scale or 1)
    windows[key] = f
    return f
end

--- A gold-edged button in the TMF look.
function FG.Button(parent, w, h, label, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b:SetBackdropColor(0.16, 0.12, 0.08, 1)
    b:SetBackdropBorderColor(FG.BRONZE[1], FG.BRONZE[2], FG.BRONZE[3], 1)
    b.t = b:CreateFontString(nil, "OVERLAY")
    b.t:SetFont(FONT, 11, "")
    b.t:SetPoint("CENTER")
    b.t:SetTextColor(FG.GOLD[1], FG.GOLD[2], FG.GOLD[3])
    b.t:SetText(label)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(FG.GOLD[1], FG.GOLD[2], FG.GOLD[3], 0.12)
    b:SetScript("OnDisable", function(s) s:SetAlpha(0.45) end)
    b:SetScript("OnEnable", function(s) s:SetAlpha(1) end)
    if onClick then b:SetScript("OnClick", function(...) FG.Sound("click"); onClick(...) end) end
    return b
end

--- A text in the TMF look.
function FG.Text(parent, size, font, col, layer)
    local t = parent:CreateFontString(nil, layer or "OVERLAY")
    t:SetFont(font or FONT_M, size, "")
    col = col or { 0.93, 0.9, 0.84 }
    t:SetTextColor(col[1], col[2], col[3])
    return t
end

-- Landing warning on the window of the game opened for the flight.
local ticker = CreateFrame("Frame")
local acc = 0
ticker:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 0.25 then return end
    acc = 0
    local key = flightGame
    local w = key and windows[key]
    for k, win in pairs(windows) do
        if win ~= w then win.landing:SetText("") end
    end
    if not (w and w:IsShown()) then return end
    local FT = TomoMod_FlightTimer
    local left = FT and FT.Remaining and FT.Remaining()
    if left and left <= 10 then
        w.landing:SetText(string.format(T("Atterrissage dans %d s", "Landing in %d s"), math.ceil(left)))
    else
        w.landing:SetText("")
    end
end)

-- ---------------------------------------------------------------------
-- The choice window
-- ---------------------------------------------------------------------
local picker
local TILE_W, TILE_H = 116, 128

local function BuildPicker()
    if picker then return end
    picker = CreateFrame("Frame", "TomoMod_FlightGamesPicker", UIParent, "BackdropTemplate")
    picker:SetFrameStrata("DIALOG")
    picker:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    picker:SetBackdropColor(0.05, 0.04, 0.03, 0.96)
    picker:SetBackdropBorderColor(FG.BRONZE[1], FG.BRONZE[2], FG.BRONZE[3], 1)
    picker:SetPoint("TOP", UIParent, "TOP", 0, -130)
    picker:EnableMouse(true)
    picker:Hide()
    tinsert(UISpecialFrames, "TomoMod_FlightGamesPicker")
    local top = picker:CreateTexture(nil, "ARTWORK")
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(2)
    top:SetColorTexture(FG.GOLD[1], FG.GOLD[2], FG.GOLD[3], 0.9)
    picker.title = FG.Text(picker, 14, FONT, FG.GOLD)
    picker.title:SetPoint("TOP", 0, -12)
    picker.sub = FG.Text(picker, 11, FONT_M, { 0.75, 0.72, 0.65 })
    picker.sub:SetPoint("TOP", picker.title, "BOTTOM", 0, -4)
    picker.tiles = {}
    picker.no = FG.Button(picker, 120, 22, T("Non merci", "No thanks"), function() picker:Hide() end)
    picker.no:SetPoint("BOTTOM", 0, 10)
    local intro = picker:CreateAnimationGroup()
    local a = intro:CreateAnimation("Alpha")
    a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.2)
    local m = intro:CreateAnimation("Translation")
    m:SetOffset(0, -12); m:SetDuration(0.2); m:SetSmoothing("OUT")
    picker.intro = intro
end

local function Tile(i, g)
    local t = picker.tiles[i]
    if not t then
        t = CreateFrame("Button", nil, picker, "BackdropTemplate")
        t:SetSize(TILE_W, TILE_H)
        t:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        t:SetBackdropColor(0.1, 0.08, 0.06, 1)
        t:SetBackdropBorderColor(FG.BRONZE[1], FG.BRONZE[2], FG.BRONZE[3], 1)
        t.icon = t:CreateTexture(nil, "ARTWORK")
        t.icon:SetSize(52, 52)
        t.icon:SetPoint("TOP", 0, -12)
        t.name = FG.Text(t, 12, FONT, FG.GOLD)
        t.name:SetPoint("TOP", t.icon, "BOTTOM", 0, -8)
        t.rec = FG.Text(t, 10, FONT_M, { 0.72, 0.69, 0.62 })
        t.rec:SetPoint("TOP", t.name, "BOTTOM", 0, -4)
        t.rec:SetWidth(TILE_W - 8)
        t.rec:SetWordWrap(true)
        local hl = t:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(FG.GOLD[1], FG.GOLD[2], FG.GOLD[3], 0.1)
        t:SetScript("OnEnter", function(s)
            s:SetBackdropBorderColor(FG.GOLD[1], FG.GOLD[2], FG.GOLD[3], 1)
            if s.def and s.def.desc then
                GameTooltip:SetOwner(s, "ANCHOR_BOTTOM")
                GameTooltip:SetText(s.def.label, 1, 0.82, 0)
                GameTooltip:AddLine(s.def.desc, 1, 1, 1, true)
                GameTooltip:Show()
            end
        end)
        t:SetScript("OnLeave", function(s)
            s:SetBackdropBorderColor(FG.BRONZE[1], FG.BRONZE[2], FG.BRONZE[3], 1)
            GameTooltip:Hide()
        end)
        t:SetScript("OnClick", function(s)
            FG.Sound("click")
            picker:Hide()
            FG.OpenGame(s.def.key, picker.flight)
        end)
        picker.tiles[i] = t
    end
    t.def = g
    t.icon:SetTexture(type(g.icon) == "function" and g.icon() or g.icon)
    if g.iconCoords then t.icon:SetTexCoord(unpack(g.iconCoords)) else t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    t.name:SetText(g.label)
    t.rec:SetText(g.Record and g.Record() or "")
    t:SetPoint("TOPLEFT", 12 + (i - 1) * (TILE_W + 10), -56)
    t:Show()
    return t
end

--- Opens the choice. seconds: length of the flight (nil: unknown or none).
function FG.Picker(flight, seconds)
    BuildPicker()
    picker.flight = flight and true or false
    if flight and seconds then
        picker.title:SetText(string.format(T("Vol de %d min %02d s : un petit jeu ?", "A %d min %02d s flight: a little game?"),
            math.floor(seconds / 60), math.floor(seconds % 60)))
    elseif flight then
        picker.title:SetText(T("Long vol : un petit jeu ?", "Long flight: a little game?"))
    else
        picker.title:SetText(T("Jeux de vol", "Flight games"))
    end
    picker.sub:SetText(flight and T("Le jeu se ferme à l'atterrissage, ta partie est gardée.", "The game closes on landing, your game is kept.")
        or T("Choisis un jeu.", "Pick a game."))
    for i, g in ipairs(order) do Tile(i, g) end
    for i = #order + 1, #picker.tiles do picker.tiles[i]:Hide() end
    picker:SetSize(12 * 2 + #order * TILE_W + (#order - 1) * 10, 56 + TILE_H + 44)
    picker:SetScale((DB() or {}).scale or 1)
    picker:Show()
    picker.intro:Stop(); picker.intro:Play()
    if flight then
        C_Timer.After(25, function() if picker:IsShown() and picker.flight then picker:Hide() end end)
    end
end

-- ---------------------------------------------------------------------
-- Flights
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event)
    local db = DB()
    if not (db and db.enabled) then return end
    if event == "PLAYER_CONTROL_LOST" then
        C_Timer.After(1.5, function()
            if not (UnitOnTaxi and UnitOnTaxi("player")) or InCombatLockdown() then return end
            local FT = TomoMod_FlightTimer
            local left = FT and FT.Remaining and FT.Remaining()
            local min = tonumber(db.minFlight) or 60
            if left and left < min then return end
            local fav = db.favorite
            if db.autoOpen and fav and games[fav] then
                FG.OpenGame(fav, true)
            elseif db.offer ~= false then
                FG.Picker(true, left)
            end
        end)
    elseif event == "PLAYER_CONTROL_GAINED" then
        C_Timer.After(1, function()
            if UnitOnTaxi and UnitOnTaxi("player") then return end
            if picker and picker.flight then picker:Hide() end
            local g = flightGame and games[flightGame]
            if g and g.IsOpen() then g.Close() end
            flightGame = nil
        end)
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- A fight on the way: the games step aside.
        FG.CloseAll()
        if picker then picker:Hide() end
    end
end)

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function FG.ApplySettings()
    local db = DB()
    if not db then return end
    for _, w in pairs(windows) do w:SetScale(db.scale or 1) end
    for _, g in ipairs(order) do if g.ApplySettings then g.ApplySettings() end end
end

function FG.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    if not db.enabled then
        FG.CloseAll()
        if picker then picker:Hide() end
    end
end

function FG.Initialize()
    local db = DB()
    if not db then return end
    -- [1.4.4] Games are offered from one minute of flight (was 90 s).
    if not db.min60 then
        if db.minFlight == 90 then db.minFlight = 60 end
        db.min60 = true
    end
    ev:RegisterEvent("PLAYER_CONTROL_LOST")
    ev:RegisterEvent("PLAYER_CONTROL_GAINED")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    SLASH_TMFGAME1 = "/tmfgame"
    SLASH_TMFGAME2 = "/tmfjeu"
    SlashCmdList.TMFGAME = function(msg)
        msg = strtrim((msg or ""):lower())
        local alias = { gemmes = "gems", gems = "gems", solitaire = "solitaire", memory = "memory",
                        curveball = "curveball", pong = "curveball" }
        local key = alias[msg]
        local onTaxi = UnitOnTaxi and UnitOnTaxi("player")
        if key and games[key] then
            local g = games[key]
            if g.IsOpen() then g.Close() else FG.OpenGame(key, onTaxi) end
        elseif picker and picker:IsShown() then
            picker:Hide()
        else
            FG.Picker(onTaxi, nil)
        end
    end
    SLASH_CURVEBALL1 = "/curveball"
    SlashCmdList.CURVEBALL = function() SlashCmdList.TMFGAME("curveball") end
end

-- Test hooks.
function FG._Picker() return picker end
function FG._Windows() return windows end
