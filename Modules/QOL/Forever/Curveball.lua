-- =====================================================================
-- Curveball.lua -- a 3D pong for long flights (1.4.4)
-- =====================================================================
-- In the spirit of the old Flash game "Curveball" (3D pong in a tunnel):
-- written for TMF, drawings and code our own.
--
-- The game. You hold the blue paddle at the mouth of a tunnel, the
-- computer holds the red one at the far end. Hit the ball back; move the
-- paddle while it touches the ball and the ball leaves curving, which is
-- how the computer gets beaten. Every ball it misses costs it a life and
-- pays you the bonus, which melts while the rally lasts. Three lives
-- taken: next level, faster ball, quicker opponent who curves too. You
-- have five lives. Left click serves, right click pauses.
--
-- Flights. On boarding a flight path long enough (minFlight seconds,
-- from TMF's flight timer; a flight it does not know yet counts as long),
-- a small offer asks whether to play. The game pauses and closes on
-- landing; ten seconds before, the HUD warns. /tmfgame opens it anytime.
--
-- Drawing. No 3D in an addon: the tunnel is a perspective projection,
-- s(z) = 1 / (1 + 3z) for z from 0 (you) to 1 (far end), drawn with
-- lines. A bright frame slides along the tunnel at the ball's depth, as
-- in the original, so the depth can be read at a glance.
-- =====================================================================

TomoMod_Curveball = TomoMod_Curveball or {}
local CB = TomoMod_Curveball

local TEX = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Curveball\\"
local FONT = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local IS_FR = GetLocale() == "frFR"

local function DB() return TomoModForeverDB and TomoModForeverDB.flightGame end
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local function CharDB()
    if type(TomoModForeverCharDB) ~= "table" then TomoModForeverCharDB = {} end
    local t = TomoModForeverCharDB.curveball
    if type(t) ~= "table" then t = { best = 0, bestLevel = 0, played = 0 }; TomoModForeverCharDB.curveball = t end
    return t
end

-- ---------------------------------------------------------------------
-- Constants (world units: x, y from -1 to 1, z from 0 to 1)
-- ---------------------------------------------------------------------
local W, H = 640, 400            -- play field, pixels at scale 1
local DEPTH_K = 3                -- far end is 1 / (1 + 3) = a quarter
local RINGS = 10                 -- tunnel frames drawn
local R = 0.11                   -- ball radius
local PAD = 0.24                 -- paddle half size
local PLAYER_LIVES, AI_LIVES = 5, 3
local BONUS_START, BONUS_MELT = 3000, 100   -- points, points per second
local AI_BASE, AI_ERR = 0.9, 0.38            -- computer speed, aiming error at level 1

local COL = {
    tunnel = { 0.1, 0.75, 0.35, 0.8 },
    mouth  = { 0.45, 0.8, 0.95, 0.9 },
    marker = { 0.45, 1, 0.65, 1 },
    ball   = { 0.35, 1, 0.35 },
    player = { 0.25, 0.45, 1 },
    ai     = { 1, 0.3, 0.25 },
    hud    = { 0.3, 0.85, 1 },
    gold   = { 1, 0.82, 0.35 },
}

local function Scale(z) return 1 / (1 + DEPTH_K * z) end
local function Clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end

-- ---------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------
local frame, field            -- window and play field
local cx, cy, SX, SY          -- field centre and half sizes in pixels
local ball, player, ai, game
local paused = false
local fromFlight = false

local function NewGame()
    game = { score = 0, level = 1, lives = PLAYER_LIVES, aiLives = AI_LIVES,
             bonus = BONUS_START, state = "serve", over = false, banner = nil, bannerUntil = 0 }
    ball = { x = 0, y = 0, z = 0, vx = 0, vy = 0, vz = 0, sx = 0, sy = 0 }
    player = { x = 0, y = 0, vx = 0, vy = 0, hist = {} }
    ai = { x = 0, y = 0, ex = 0, ey = 0 }
    CharDB().played = (CharDB().played or 0) + 1
end

local function LevelSpeed() return math.min(2.2, 0.7 + 0.08 * (game.level - 1)) end
local function AISpeed() return math.min(3, AI_BASE + 0.12 * (game.level - 1)) end

-- A rally speeds up, to a ceiling.
local function MaxSpeed() return math.min(2.8, LevelSpeed() * 1.5) end

-- The computer's aiming error for one approach: wide at level 1, tight later.
local function NewAim()
    local e = math.max(0.06, AI_ERR - 0.035 * (game.level - 1))
    local a = math.random() * 2 * math.pi
    local d = e * (0.4 + 0.6 * math.random())
    ai.ex, ai.ey = math.cos(a) * d, math.sin(a) * d
end

local function Banner(text, secs)
    game.banner, game.bannerUntil = text, GetTime() + (secs or 1.6)
end

local function Sound(kind)
    local db = DB()
    if db and db.sound == false then return end
    local K = SOUNDKIT or {}
    local ids = {
        hit = K.IG_MAINMENU_OPTION_CHECKBOX_ON, wall = K.IG_MAINMENU_OPTION_CHECKBOX_OFF,
        ai = K.IG_MAINMENU_OPTION_CHECKBOX_ON, point = K.IG_QUEST_LIST_COMPLETE,
        lose = K.IG_QUEST_FAILED, level = K.LEVEL_UP,
    }
    local id = ids[kind]
    if id and PlaySound then pcall(PlaySound, id, "SFX") end
end

-- ---------------------------------------------------------------------
-- Drawing helpers
-- ---------------------------------------------------------------------
local HAS_LINE

-- A straight line between two points of the field, CreateLine when the
-- client has it, a rotated texture otherwise.
local function NewLine(parent, layer, col, thick)
    if HAS_LINE == nil then HAS_LINE = parent.CreateLine ~= nil end
    local l
    if HAS_LINE then
        l = parent:CreateLine(nil, layer or "ARTWORK")
        l:SetColorTexture(1, 1, 1, 1)
        l:SetThickness(thick or 1.5)
    else
        l = parent:CreateTexture(nil, layer or "ARTWORK")
        l:SetTexture(WHITE)
        l.thick = thick or 1.5
    end
    l:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
    return l
end

local function SetLine(l, x1, y1, x2, y2)
    if HAS_LINE then
        l:SetStartPoint("BOTTOMLEFT", field, x1, y1)
        l:SetEndPoint("BOTTOMLEFT", field, x2, y2)
    else
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        l:ClearAllPoints()
        l:SetSize(math.max(1, len), l.thick)
        l:SetPoint("CENTER", field, "BOTTOMLEFT", (x1 + x2) / 2, (y1 + y2) / 2)
        l:SetRotation(math.atan2(dy, dx))
    end
end

-- Field pixels of a world point.
local function Project(x, y, z)
    local s = Scale(z)
    return cx + x * s * SX, cy + y * s * SY, s
end

-- A rectangle of four lines at depth z, half size hx, hy around (x, y).
local function NewRect(col, thick, layer)
    local r = {}
    for i = 1, 4 do r[i] = NewLine(field, layer, col, thick) end
    return r
end

local function SetRect(r, x, y, z, hx, hy)
    local x1, y1 = Project(x - hx, y - hy, z)
    local x2, y2 = Project(x + hx, y + hy, z)
    SetLine(r[1], x1, y1, x2, y1)
    SetLine(r[2], x2, y1, x2, y2)
    SetLine(r[3], x2, y2, x1, y2)
    SetLine(r[4], x1, y2, x1, y1)
end

local function ShowRect(r, on) for i = 1, 4 do r[i]:SetShown(on) end end

-- ---------------------------------------------------------------------
-- Building the window
-- ---------------------------------------------------------------------
local tunnelRects, corners, marker
local ballTex, ballGlow, playerTex, aiTex
local hud = {}
local livesP, livesA = {}, {}

local function Layout()
    local w, h = field:GetWidth(), field:GetHeight()
    cx, cy = w / 2, h / 2
    SX, SY = w / 2 - 6, h / 2 - 6
    for i, r in ipairs(tunnelRects) do
        local z = (i - 1) / RINGS
        SetRect(r, 0, 0, z, 1, 1)
    end
    local c = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
    for i, l in ipairs(corners) do
        local x1, y1 = Project(c[i][1], c[i][2], 0)
        local x2, y2 = Project(c[i][1], c[i][2], 1)
        SetLine(l, x1, y1, x2, y2)
    end
end

local function SavePosition()
    local db = DB()
    local point, _, rel, x, y = frame:GetPoint(1)
    db.position = { point = point, relativePoint = rel, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

local Update        -- defined below

local function Build()
    if frame then return end
    local db = DB()
    frame = CreateFrame("Frame", "TomoMod_CurveballFrame", UIParent, "BackdropTemplate")
    frame:SetSize(W + 12, H + 34)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    frame:SetBackdropColor(0.04, 0.035, 0.03, 0.97)
    frame:SetBackdropBorderColor(0.55, 0.42, 0.22, 1)
    frame:Hide()
    tinsert(UISpecialFrames, "TomoMod_CurveballFrame")   -- Escape closes it

    -- Title bar: drag here, close on the right.
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(24)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() frame:StartMoving() end)
    bar:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); SavePosition() end)
    local title = bar:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT, 12, "")
    title:SetPoint("LEFT", 8, 0)
    title:SetTextColor(COL.gold[1], COL.gold[2], COL.gold[3])
    title:SetText("Curveball")
    hud.hint = bar:CreateFontString(nil, "OVERLAY")
    hud.hint:SetFont(FONT, 10, "")
    hud.hint:SetPoint("LEFT", title, "RIGHT", 12, 0)
    hud.hint:SetTextColor(0.66, 0.62, 0.54)
    hud.hint:SetText(T("Clic gauche : servir. Clic droit : pause.", "Left click: serve. Right click: pause."))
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
    close:SetScript("OnClick", function() CB.Close() end)

    field = CreateFrame("Frame", nil, frame)
    field:SetPoint("TOPLEFT", 6, -28)
    field:SetSize(W, H)
    field:SetClipsChildren(true)
    local bg = field:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 1)

    tunnelRects, corners = {}, {}
    for i = 1, RINGS + 1 do
        local col = i == 1 and COL.mouth or COL.tunnel
        tunnelRects[i] = NewRect(col, i == 1 and 2 or 1.2, "BORDER")
    end
    for i = 1, 4 do corners[i] = NewLine(field, "BORDER", COL.tunnel, 1.4) end
    marker = NewRect(COL.marker, 2, "ARTWORK")

    aiTex = field:CreateTexture(nil, "ARTWORK", nil, 1)
    aiTex:SetTexture(TEX .. "paddle")
    aiTex:SetVertexColor(COL.ai[1], COL.ai[2], COL.ai[3], 0.85)
    ballGlow = field:CreateTexture(nil, "ARTWORK", nil, 2)
    ballGlow:SetTexture(TEX .. "glow")
    ballGlow:SetVertexColor(COL.ball[1], COL.ball[2], COL.ball[3], 0.35)
    ballGlow:SetBlendMode("ADD")
    ballTex = field:CreateTexture(nil, "ARTWORK", nil, 3)
    ballTex:SetTexture(TEX .. "ball")
    ballTex:SetVertexColor(COL.ball[1], COL.ball[2], COL.ball[3])
    playerTex = field:CreateTexture(nil, "OVERLAY", nil, 1)
    playerTex:SetTexture(TEX .. "paddle")
    playerTex:SetVertexColor(COL.player[1], COL.player[2], COL.player[3], 0.6)

    local function Text(size, point, x, y, col)
        local fs = field:CreateFontString(nil, "OVERLAY", nil)
        fs:SetFont(FONT, size, "OUTLINE")
        fs:SetPoint(point, x, y)
        fs:SetTextColor(col[1], col[2], col[3])
        return fs
    end
    hud.score = Text(18, "TOPLEFT", 26, -12, COL.hud)
    hud.level = Text(18, "TOPRIGHT", -26, -12, COL.hud)
    hud.bonus = Text(16, "BOTTOMRIGHT", -26, 12, COL.hud)
    hud.best = Text(11, "BOTTOMLEFT", 26, 14, { 0.6, 0.6, 0.6 })
    hud.center = Text(26, "CENTER", 0, 30, COL.gold)
    hud.sub = Text(13, "CENTER", 0, -6, { 0.9, 0.9, 0.9 })
    hud.landing = Text(13, "TOP", 0, -44, { 1, 0.5, 0.3 })
    for i = 1, PLAYER_LIVES do
        local t = field:CreateTexture(nil, "OVERLAY")
        t:SetTexture(TEX .. "ball")
        t:SetSize(14, 14)
        t:SetVertexColor(COL.player[1], COL.player[2], COL.player[3])
        t:SetPoint("TOPRIGHT", field, "TOPRIGHT", -26 - (i - 1) * 17, -40)
        livesP[i] = t
    end
    for i = 1, AI_LIVES do
        local t = field:CreateTexture(nil, "OVERLAY")
        t:SetTexture(TEX .. "ball")
        t:SetSize(14, 14)
        t:SetVertexColor(COL.ai[1], COL.ai[2], COL.ai[3])
        t:SetPoint("TOPLEFT", field, "TOPLEFT", 26 + (i - 1) * 17, -40)
        livesA[i] = t
    end

    field:EnableMouse(true)
    field:SetScript("OnMouseDown", function(_, button)
        if button == "RightButton" then
            if not game.over then paused = not paused end
        elseif game.over then
            NewGame()
        elseif paused then
            paused = false
        elseif game.state == "serve" then
            game.state = "play"
            ball.x, ball.y, ball.z = player.x, player.y, 0.02
            local v = LevelSpeed()
            ball.vz = v
            ball.vx = player.vx * 0.15 + (math.random() - 0.5) * 0.3
            ball.vy = player.vy * 0.15 + (math.random() - 0.5) * 0.3
            ball.sx = Clamp(player.vx * 1.1, -3.5, 3.5)
            ball.sy = Clamp(player.vy * 1.1, -3.5, 3.5)
            game.bonus = BONUS_START
            NewAim()
            Sound("hit")
        end
    end)
    frame:SetScript("OnHide", function() paused = true end)
    frame:SetScript("OnUpdate", function(_, dt) Update(math.min(dt, 0.05)) end)

    local p = db.position or {}
    frame:SetPoint(p.point or "CENTER", UIParent, p.relativePoint or "CENTER", p.x or 0, p.y or 60)
    frame:SetScale(db.scale or 1)
    Layout()
end

-- ---------------------------------------------------------------------
-- Game logic
-- ---------------------------------------------------------------------
local function Cursor()
    local x, y = GetCursorPosition()
    local s = field:GetEffectiveScale()
    local left, bottom = field:GetLeft(), field:GetBottom()
    if not left then return 0, 0 end
    local wx = (x / s - left - cx) / SX
    local wy = (y / s - bottom - cy) / SY
    return Clamp(wx, -1 + PAD, 1 - PAD), Clamp(wy, -1 + PAD, 1 - PAD)
end

-- Paddle speed over the last tenth of a second (world units per second).
local function TrackPlayer(dt)
    local x, y = Cursor()
    local now = GetTime()
    local h = player.hist
    h[#h + 1] = { now, x, y }
    while #h > 2 and now - h[1][1] > 0.1 do table.remove(h, 1) end
    local span = now - h[1][1]
    if span > 0.01 then
        player.vx, player.vy = (x - h[1][2]) / span, (y - h[1][3]) / span
    else
        player.vx, player.vy = 0, 0
    end
    player.x, player.y = x, y
end

local function Point(winner)
    local cdb = CharDB()
    if winner == "player" then
        game.bonus = math.floor(game.bonus)
        game.score = game.score + game.bonus
        game.aiLives = game.aiLives - 1
        Sound("point")
        if game.aiLives <= 0 then
            game.level = game.level + 1
            game.aiLives = AI_LIVES
            Banner(string.format(T("Niveau %d", "Level %d"), game.level), 2)
            Sound("level")
        else
            Banner(string.format(T("Bonus %d", "Bonus %d"), game.bonus), 1.2)
        end
    else
        game.lives = game.lives - 1
        Sound("lose")
        if game.lives <= 0 then
            game.over = true
            if game.score > (cdb.best or 0) then
                cdb.best, cdb.bestLevel = game.score, game.level
                Banner(T("Nouveau record !", "New best!"), 3)
            end
        else
            Banner(T("Raté", "Missed"), 1.2)
        end
    end
    game.state = "serve"
    ball.x, ball.y, ball.z = player.x, player.y, 0.02
    ball.vx, ball.vy, ball.vz, ball.sx, ball.sy = 0, 0, 0, 0, 0
    ai.x, ai.y = 0, 0
end

local function Step(dt)
    TrackPlayer(dt)
    if game.state == "serve" then
        ball.x, ball.y, ball.z = player.x, player.y, 0.02
        return
    end
    game.bonus = math.max(0, game.bonus - BONUS_MELT * dt)
    -- Curve: the spin bends the path, and slowly fades.
    ball.vx = ball.vx + ball.sx * dt
    ball.vy = ball.vy + ball.sy * dt
    local fade = 1 - 0.25 * dt
    ball.sx, ball.sy = ball.sx * fade, ball.sy * fade
    ball.x = ball.x + ball.vx * dt
    ball.y = ball.y + ball.vy * dt
    ball.z = ball.z + ball.vz * dt
    local lim = 1 - R
    if ball.x > lim or ball.x < -lim then
        ball.x = Clamp(ball.x, -lim, lim); ball.vx = -ball.vx; ball.sx = -ball.sx; Sound("wall")
    end
    if ball.y > lim or ball.y < -lim then
        ball.y = Clamp(ball.y, -lim, lim); ball.vy = -ball.vy; ball.sy = -ball.sy; Sound("wall")
    end

    -- The computer works out where the ball will reach its end (walls and
    -- curve included), aims there with an error that shrinks each level,
    -- and moves at its own speed.
    local tx, ty = 0, 0
    if ball.vz > 0 then
        -- It reads curves badly at first: only part of the spin is seen.
        local seen = math.min(1, 0.25 + 0.12 * (game.level - 1))
        local x, y, z, vx, vy = ball.x, ball.y, ball.z, ball.vx, ball.vy
        local sx, sy = ball.sx * seen, ball.sy * seen
        local h = 1 / 30
        for _ = 1, 120 do
            if z >= 1 then break end
            vx, vy = vx + sx * h, vy + sy * h
            sx, sy = sx * (1 - 0.25 * h), sy * (1 - 0.25 * h)
            x, y, z = x + vx * h, y + vy * h, z + ball.vz * h
            if x > lim or x < -lim then x = Clamp(x, -lim, lim); vx = -vx; sx = -sx end
            if y > lim or y < -lim then y = Clamp(y, -lim, lim); vy = -vy; sy = -sy end
        end
        tx, ty = x + ai.ex, y + ai.ey
    end
    tx, ty = Clamp(tx, -1 + PAD, 1 - PAD), Clamp(ty, -1 + PAD, 1 - PAD)
    local step = AISpeed() * dt
    ai.x = ai.x + Clamp(tx - ai.x, -step, step)
    ai.y = ai.y + Clamp(ty - ai.y, -step, step)

    local reach = PAD + R * 0.6
    if ball.z >= 1 and ball.vz > 0 then
        if math.abs(ball.x - ai.x) <= reach and math.abs(ball.y - ai.y) <= reach then
            ball.z = 1
            ball.vz = -math.min(MaxSpeed(), math.abs(ball.vz) * 1.03)
            -- Its own curve, stronger each level.
            local c = math.min(2.4, 0.25 * game.level)
            ball.sx = (math.random() - 0.5) * 2 * c
            ball.sy = (math.random() - 0.5) * 2 * c
            -- and it plays away from you.
            local away = math.min(0.9, 0.08 * game.level)
            ball.vx = ball.vx * 0.5 + (ball.x - ai.x) * 1.2 - (player.x >= 0 and away or -away)
            ball.vy = ball.vy * 0.5 + (ball.y - ai.y) * 1.2 - (player.y >= 0 and away or -away) * 0.6
            Sound("ai")
        else
            Point("player")
        end
    elseif ball.z <= 0 and ball.vz < 0 then
        if math.abs(ball.x - player.x) <= reach and math.abs(ball.y - player.y) <= reach then
            ball.z = 0
            ball.vz = math.min(MaxSpeed(), math.abs(ball.vz) * 1.02)
            -- Hitting while moving: the ball leaves curving the way the
            -- paddle went, more and more.
            ball.vx = ball.vx * 0.4 + player.vx * 0.15 + (ball.x - player.x) * 1.2
            ball.vy = ball.vy * 0.4 + player.vy * 0.15 + (ball.y - player.y) * 1.2
            ball.sx = Clamp(player.vx * 1.1, -3.5, 3.5)
            ball.sy = Clamp(player.vy * 1.1, -3.5, 3.5)
            game.score = game.score + 10 * game.level
            NewAim()
            Sound("hit")
        else
            Point("ai")
        end
    end
end

local function Draw()
    -- Ball and its depth frame.
    local bx, by, s = Project(ball.x, ball.y, ball.z)
    local size = 2 * R * s * SX
    ballTex:ClearAllPoints()
    ballTex:SetPoint("CENTER", field, "BOTTOMLEFT", bx, by)
    ballTex:SetSize(size, size)
    ballGlow:ClearAllPoints()
    ballGlow:SetPoint("CENTER", field, "BOTTOMLEFT", bx, by)
    ballGlow:SetSize(size * 1.9, size * 1.9)
    SetRect(marker, 0, 0, Clamp(ball.z, 0, 1), 1, 1)

    local function Paddle(tex, x, y, z)
        local px, py, ps = Project(x, y, z)
        tex:ClearAllPoints()
        tex:SetPoint("CENTER", field, "BOTTOMLEFT", px, py)
        tex:SetSize(2 * PAD * ps * SX, 2 * PAD * ps * SY)
    end
    Paddle(aiTex, ai.x, ai.y, 1)
    Paddle(playerTex, player.x, player.y, 0)

    hud.score:SetText(string.format(T("SCORE : %d", "SCORE: %d"), game.score))
    hud.level:SetText(string.format(T("NIVEAU : %d", "LEVEL: %d"), game.level))
    hud.bonus:SetText(string.format("BONUS : %d", math.floor(game.bonus)))
    local cdb = CharDB()
    hud.best:SetText(string.format(T("Record : %d (niveau %d)", "Best: %d (level %d)"), cdb.best or 0, cdb.bestLevel or 0))
    for i, t in ipairs(livesP) do t:SetShown(i <= game.lives) end
    for i, t in ipairs(livesA) do t:SetShown(i <= game.aiLives) end

    local now = GetTime()
    if game.over then
        hud.center:SetText(T("PARTIE TERMINÉE", "GAME OVER"))
        hud.sub:SetText(T("Clic gauche pour rejouer", "Left click to play again"))
    elseif paused then
        hud.center:SetText("PAUSE")
        hud.sub:SetText(T("Clic pour reprendre", "Click to resume"))
    elseif game.banner and now < game.bannerUntil then
        hud.center:SetText(game.banner)
        hud.sub:SetText(game.state == "serve" and T("Clic gauche pour servir", "Left click to serve") or "")
    elseif game.state == "serve" then
        hud.center:SetText("")
        hud.sub:SetText(T("Clic gauche pour servir", "Left click to serve"))
    else
        hud.center:SetText("")
        hud.sub:SetText("")
    end

    -- Landing soon.
    local FT = TomoMod_FlightTimer
    local left = fromFlight and FT and FT.Remaining and FT.Remaining()
    if left and left <= 10 then
        hud.landing:SetText(string.format(T("Atterrissage dans %d s", "Landing in %d s"), math.ceil(left)))
    else
        hud.landing:SetText("")
    end
end

Update = function(dt)
    if not game then return end
    if not (paused or game.over) then Step(dt) end
    Draw()
end
CB._Step = function(dt) Step(dt) end

-- ---------------------------------------------------------------------
-- Opening, closing
-- ---------------------------------------------------------------------
function CB.Open(flight)
    if InCombatLockdown() then
        print("|cffffd100TomoModForever|r " .. T("Pas pendant un combat.", "Not during a fight."))
        return
    end
    Build()
    fromFlight = flight and true or false
    if not game or game.over then NewGame() end
    paused = game.state == "play"   -- a rally left open waits for a click
    frame:Show()
    Layout()
end

function CB.Close()
    if frame then frame:Hide() end
    paused = true
end

function CB.IsOpen() return frame and frame:IsShown() or false end

-- ---------------------------------------------------------------------
-- The offer on boarding a long flight
-- ---------------------------------------------------------------------
local offer

local function Offer(seconds)
    if not offer then
        offer = CreateFrame("Frame", "TomoMod_CurveballOffer", UIParent, "BackdropTemplate")
        offer:SetSize(300, 64)
        offer:SetPoint("TOP", UIParent, "TOP", 0, -150)
        offer:SetFrameStrata("DIALOG")
        offer:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        offer:SetBackdropColor(0.06, 0.05, 0.04, 0.95)
        offer:SetBackdropBorderColor(0.55, 0.42, 0.22, 1)
        offer.text = offer:CreateFontString(nil, "OVERLAY")
        offer.text:SetFont(FONT, 12, "")
        offer.text:SetPoint("TOP", 0, -10)
        offer.text:SetTextColor(0.95, 0.92, 0.86)
        local function Button(label, x, fn)
            local b = CreateFrame("Button", nil, offer, "BackdropTemplate")
            b:SetSize(110, 22)
            b:SetPoint("BOTTOM", x, 9)
            b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
            b:SetBackdropColor(0.16, 0.12, 0.08, 1)
            b:SetBackdropBorderColor(0.55, 0.42, 0.22, 1)
            b.t = b:CreateFontString(nil, "OVERLAY")
            b.t:SetFont(FONT, 11, "")
            b.t:SetPoint("CENTER")
            b.t:SetText(label)
            b.t:SetTextColor(1, 0.82, 0.35)
            b:SetScript("OnClick", fn)
            return b
        end
        Button(T("Jouer", "Play"), -60, function() offer:Hide(); CB.Open(true) end)
        Button(T("Non merci", "No thanks"), 60, function() offer:Hide() end)
    end
    local txt
    if seconds then
        txt = string.format(T("Vol de %d min %02d s : une partie de Curveball ?", "A %d min %02d s flight: a game of Curveball?"),
            math.floor(seconds / 60), math.floor(seconds % 60))
    else
        txt = T("Long vol : une partie de Curveball ?", "Long flight: a game of Curveball?")
    end
    offer.text:SetText(txt)
    offer:Show()
    C_Timer.After(20, function() if offer:IsShown() then offer:Hide() end end)
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event)
    local db = DB()
    if not (db and db.enabled) then return end
    if event == "PLAYER_CONTROL_LOST" then
        C_Timer.After(1.5, function()
            if not (UnitOnTaxi and UnitOnTaxi("player")) or InCombatLockdown() then return end
            local FT = TomoMod_FlightTimer
            local left = FT and FT.Remaining and FT.Remaining()
            local min = tonumber(db.minFlight) or 90
            if left and left < min then return end
            if db.autoOpen then CB.Open(true) elseif db.offer ~= false then Offer(left) end
        end)
    elseif event == "PLAYER_CONTROL_GAINED" then
        C_Timer.After(1, function()
            if UnitOnTaxi and UnitOnTaxi("player") then return end
            if offer then offer:Hide() end
            if fromFlight and CB.IsOpen() then CB.Close() end
            fromFlight = false
        end)
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- A fight on the way: the game steps aside.
        if CB.IsOpen() then CB.Close() end
        if offer then offer:Hide() end
    end
end)

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function CB.ApplySettings()
    local db = DB()
    if not db then return end
    if frame then
        frame:SetScale(db.scale or 1)
    end
end

function CB.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    if not db.enabled then
        CB.Close()
        if offer then offer:Hide() end
    end
end

function CB.Initialize()
    local db = DB()
    if not db then return end
    ev:RegisterEvent("PLAYER_CONTROL_LOST")
    ev:RegisterEvent("PLAYER_CONTROL_GAINED")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    SLASH_TMFGAME1 = "/tmfgame"
    SLASH_TMFGAME2 = "/curveball"
    SlashCmdList.TMFGAME = function()
        if CB.IsOpen() then CB.Close() else CB.Open(UnitOnTaxi and UnitOnTaxi("player")) end
    end
end

-- Test hooks (headless checks).
function CB._State() return game, ball, player, ai end
function CB._New() NewGame() end
