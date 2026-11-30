-- =====================================================================
-- Gems.lua -- match-3 for long flights (1.4.4)
-- =====================================================================
-- A board of 8 x 8 ores, bars and gems. Swap two neighbours (click one
-- then the other, or drag) to line up three or more of a kind: they
-- vanish, the rest falls, new ones drop in, and chains pay a combo.
-- Two modes: Timed (90 seconds, best score kept) and Zen (no clock).
-- A board without moves is shuffled. Written for TMF.
-- =====================================================================

TomoMod_FlightGems = TomoMod_FlightGems or {}
local GM = TomoMod_FlightGems
local FG = TomoMod_FlightGames
if not FG then return end
local T = FG.T

local N = 8
local S = 46                    -- cell size
local BOARD = N * S
local SPEED = 720               -- pixels per second for falls and swaps
local TIMED = 90
local GLOW = FG.TEX .. "glow"

-- Ores, bars and gems of Azeroth (item icons), each with a tint for the
-- cell so that the kinds read at a glance.
local KINDS = {
    { item = 2772,  col = { 0.62, 0.64, 0.7 } },   -- iron ore
    { item = 2776,  col = { 1, 0.78, 0.2 } },      -- gold ore
    { item = 3577,  col = { 0.95, 0.62, 0.15 } },  -- gold bar
    { item = 3860,  col = { 0.55, 0.85, 0.95 } },  -- mithril bar
    { item = 7910,  col = { 1, 0.22, 0.25 } },     -- star ruby
    { item = 12361, col = { 0.3, 0.5, 1 } },       -- blue sapphire
    { item = 12364, col = { 0.3, 0.9, 0.4 } },     -- huge emerald
}
local function Icon(k)
    local id = KINDS[k].item
    local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
    return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function Settings() return FG.Settings("gems") end
local function Records()
    local c = FG.Char("gems")
    if type(c.best) ~= "table" then c.best = {} end
    return c
end
local function Grouped(n)
    local s = tostring(math.floor(n or 0))
    return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

-- ---------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------
local win, board, hud = nil, nil, {}
local grid = {}                 -- grid[c][r] = piece
local pool = {}
local phase = "idle"            -- idle, swap, swapback, clear, fall, over
local timer, combo, score, moves = 0, 0, 0, 0
local timeLeft, paused = TIMED, false
local sel, drag, swapA, swapB
local idle, hintPiece = 0, nil
local banner, bannerUntil = nil, 0

local function Mode() return Settings().mode == "zen" and "zen" or "timed" end

local function Banner(text, secs)
    banner, bannerUntil = text, GetTime() + (secs or 1.4)
    if hud.banner then hud.banner:SetText(text); hud.banner:SetAlpha(1) end
end

-- ---------------------------------------------------------------------
-- Pieces
-- ---------------------------------------------------------------------
local function NewFrame()
    local f = tremove(pool)
    if f then f:Show(); return f end
    f = CreateFrame("Frame", nil, board)
    f:SetSize(S - 4, S - 4)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", 3, -3)
    f.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.edge = f:CreateTexture(nil, "BORDER")
    f.edge:SetPoint("TOPLEFT", 1, -1)
    f.edge:SetPoint("BOTTOMRIGHT", -1, 1)
    f.glow = f:CreateTexture(nil, "OVERLAY")
    f.glow:SetTexture(GLOW)
    f.glow:SetBlendMode("ADD")
    f.glow:SetPoint("TOPLEFT", -6, 6)
    f.glow:SetPoint("BOTTOMRIGHT", 6, -6)
    f.glow:SetAlpha(0)
    return f
end

local function SetKind(p, k)
    p.k = k
    local c = KINDS[k].col
    p.f.bg:SetColorTexture(c[1] * 0.22, c[2] * 0.22, c[3] * 0.22, 0.95)
    p.f.edge:SetColorTexture(c[1] * 0.5, c[2] * 0.5, c[3] * 0.5, 0.6)
    p.f.icon:SetTexture(Icon(k))
end

local function Place(p)
    p.f:ClearAllPoints()
    local sc = p.s or 1
    local inset = (S - (S - 4) * sc) / 2
    p.f:SetSize((S - 4) * sc, (S - 4) * sc)
    p.f:SetPoint("TOPLEFT", board, "TOPLEFT", p.x + inset, -(p.y + inset))
end

local function NewPiece(k, c, r, startRow)
    local p = { f = NewFrame(), a = 1, s = 1 }
    SetKind(p, k)
    p.tx, p.ty = (c - 1) * S, (r - 1) * S
    p.x, p.y = p.tx, ((startRow or r) - 1) * S
    p.f:SetAlpha(1)
    p.f.glow:SetAlpha(0)
    Place(p)
    return p
end

local function Release(p)
    p.f:Hide()
    pool[#pool + 1] = p.f
end

-- ---------------------------------------------------------------------
-- Rules
-- ---------------------------------------------------------------------
local function KindAt(c, r)
    local col = grid[c]
    local p = col and col[r]
    return p and not p.dying and p.k or nil
end

-- Marks of every run of three or more, and the length of each run.
local function FindMatches()
    local marks, runs, any = {}, {}, false
    for c = 1, N do marks[c] = {} end
    for r = 1, N do
        local c = 1
        while c <= N do
            local k, len = KindAt(c, r), 1
            while k and c + len <= N and KindAt(c + len, r) == k do len = len + 1 end
            if k and len >= 3 then
                for i = 0, len - 1 do marks[c + i][r] = true end
                runs[#runs + 1] = len; any = true
            end
            c = c + len
        end
    end
    for c = 1, N do
        local r = 1
        while r <= N do
            local k, len = KindAt(c, r), 1
            while k and r + len <= N and KindAt(c, r + len) == k do len = len + 1 end
            if k and len >= 3 then
                for i = 0, len - 1 do marks[c][r + i] = true end
                runs[#runs + 1] = len; any = true
            end
            r = r + len
        end
    end
    return any and marks or nil, runs
end

-- Would a swap of (c, r) with its right or lower neighbour line up three?
local function MakesLine(c, r)
    local k = KindAt(c, r)
    local h, v = 1, 1
    local i = c - 1 while i >= 1 and KindAt(i, r) == k do h = h + 1; i = i - 1 end
    i = c + 1 while i <= N and KindAt(i, r) == k do h = h + 1; i = i + 1 end
    i = r - 1 while i >= 1 and KindAt(c, i) == k do v = v + 1; i = i - 1 end
    i = r + 1 while i <= N and KindAt(c, i) == k do v = v + 1; i = i + 1 end
    return h >= 3 or v >= 3
end

local function Swap(c1, r1, c2, r2)
    grid[c1][r1], grid[c2][r2] = grid[c2][r2], grid[c1][r1]
end

-- A move that works, as two cells, or nil.
local function FindMove()
    for c = 1, N do
        for r = 1, N do
            for _, d in ipairs({ { 1, 0 }, { 0, 1 } }) do
                local c2, r2 = c + d[1], r + d[2]
                if c2 <= N and r2 <= N then
                    Swap(c, r, c2, r2)
                    local ok = MakesLine(c, r) or MakesLine(c2, r2)
                    Swap(c, r, c2, r2)
                    if ok then return c, r, c2, r2 end
                end
            end
        end
    end
end

-- A fresh layout of kinds with no line already made.
local function Kinds()
    local k = {}
    for c = 1, N do
        k[c] = {}
        for r = 1, N do
            local t
            repeat
                t = math.random(#KINDS)
            until not ((c > 2 and k[c - 1][r] == t and k[c - 2][r] == t) or (r > 2 and k[c][r - 1] == t and k[c][r - 2] == t))
            k[c][r] = t
        end
    end
    return k
end

local function HasMove() return FindMove() ~= nil end

local function NewBoard()
    for c = 1, N do
        for r = 1, N do if grid[c] and grid[c][r] then Release(grid[c][r]) end end
    end
    repeat
        local k = Kinds()
        for c = 1, N do
            grid[c] = {}
            for r = 1, N do grid[c][r] = NewPiece(k[c][r], c, r, r - N - 1) end
        end
        if HasMove() then break end
        for c = 1, N do for r = 1, N do Release(grid[c][r]) end end
    until false
    phase, combo, score, moves = "fall", 0, 0, 0
    timeLeft, paused = TIMED, false
    sel, drag, hintPiece, idle = nil, nil, nil, 0
    if hud.over then hud.over:Hide() end
end

local function Shuffle()
    local list = {}
    for c = 1, N do for r = 1, N do list[#list + 1] = grid[c][r] end end
    for _ = 1, 40 do
        local k = Kinds()
        for c = 1, N do for r = 1, N do SetKind(grid[c][r], k[c][r]) end end
        if HasMove() then break end
    end
    for _, p in ipairs(list) do p.flash = 0.5 end
    Banner(T("Plus de coups : mélange", "No moves left: shuffle"))
    FG.Sound("soft")
end

local function Points(runs)
    local pts = 0
    for _, len in ipairs(runs) do
        pts = pts + (len == 3 and 30 or len == 4 and 80 or 150 + (len - 5) * 60)
    end
    return pts * (combo + 1)
end

local function Clear(marks, runs)
    local gained = Points(runs)
    score = score + gained
    for c = 1, N do
        for r = 1, N do
            if marks[c][r] then grid[c][r].dying = true end
        end
    end
    local big = 0
    for _, len in ipairs(runs) do if len > big then big = len end end
    if combo >= 1 then
        Banner(string.format(T("Combo x%d", "Combo x%d"), combo + 1))
        FG.Sound("combo")
    elseif big >= 5 then
        Banner(T("Superbe !", "Superb!"))
        FG.Sound("combo")
    elseif big == 4 then
        Banner(T("Joli !", "Nice!"), 0.9)
        FG.Sound("match")
    else
        FG.Sound("match")
    end
    phase, timer = "clear", 0.24
end

local function Gravity()
    for c = 1, N do
        local col = grid[c]
        local keep = {}
        for r = N, 1, -1 do
            local p = col[r]
            if p and p.dying then Release(p) elseif p then keep[#keep + 1] = p end
        end
        local fresh = N - #keep
        for i, p in ipairs(keep) do
            local r = N - i + 1
            col[r] = p
            p.ty = (r - 1) * S
        end
        for r = 1, fresh do
            col[r] = NewPiece(math.random(#KINDS), c, r, r - fresh)
        end
    end
    phase = "fall"
end

local function GameOver()
    phase = "over"
    local rec = Records()
    rec.played = (rec.played or 0) + 1
    local best = rec.best.timed or 0
    local isBest = score > best
    if isBest then rec.best.timed = score end
    hud.overTitle:SetText(isBest and T("Nouveau record !", "New best!") or T("Temps écoulé", "Time is up"))
    hud.overScore:SetText(Grouped(score))
    hud.overSub:SetText(string.format(T("Record : %s   Clic pour rejouer", "Best: %s   Click to play again"), Grouped(math.max(best, score))))
    hud.over:Show()
    FG.Sound(isBest and "win" or "lose")
end

-- ---------------------------------------------------------------------
-- Frame step
-- ---------------------------------------------------------------------
local function Step(dt)
    if phase == "over" then return end
    if paused then return end
    if Mode() == "timed" then
        timeLeft = timeLeft - dt
        if timeLeft <= 0 then timeLeft = 0; GameOver() return end
    end

    local moving = false
    local stepPx = SPEED * dt
    for c = 1, N do
        for r = 1, N do
            local p = grid[c][r]
            if p then
                local changed = false
                if p.x ~= p.tx then
                    local d = p.tx - p.x
                    p.x = math.abs(d) <= stepPx and p.tx or p.x + (d > 0 and stepPx or -stepPx)
                    changed = true
                end
                if p.y ~= p.ty then
                    local d = p.ty - p.y
                    p.y = math.abs(d) <= stepPx and p.ty or p.y + (d > 0 and stepPx or -stepPx)
                    changed = true
                end
                if p.dying then
                    p.s = math.max(0.1, (p.s or 1) - dt * 3.2)
                    p.f:SetAlpha(math.max(0, p.s))
                    p.f.glow:SetAlpha(0.9)
                    changed = true
                elseif p.flash then
                    p.flash = p.flash - dt
                    p.f.glow:SetAlpha(math.max(0, p.flash * 1.6))
                    if p.flash <= 0 then p.flash = nil end
                end
                if changed then Place(p) end
                if p.x ~= p.tx or p.y ~= p.ty then moving = true end
            end
        end
    end

    if phase == "swap" and not moving then
        local marks, runs = FindMatches()
        if marks then
            combo = 0
            Clear(marks, runs)
        else
            Swap(swapA[1], swapA[2], swapB[1], swapB[2])
            local a, b = grid[swapA[1]][swapA[2]], grid[swapB[1]][swapB[2]]
            a.tx, a.ty, b.tx, b.ty = b.tx, b.ty, a.tx, a.ty
            phase = "swapback"
            FG.Sound("soft")
        end
    elseif phase == "swapback" and not moving then
        phase = "idle"
    elseif phase == "clear" then
        timer = timer - dt
        if timer <= 0 then Gravity() end
    elseif phase == "fall" and not moving then
        local marks, runs = FindMatches()
        if marks then
            combo = combo + 1
            Clear(marks, runs)
        else
            phase, combo, idle = "idle", 0, 0
            if not HasMove() then Shuffle() end
        end
    end

    -- A hint after a while without playing.
    if phase == "idle" then
        idle = idle + dt
        if idle > 7 and not hintPiece then
            local c, r = FindMove()
            hintPiece = c and grid[c][r]
        end
    else
        idle, hintPiece = 0, nil
    end
end

local function Draw()
    hud.score:SetText(Grouped(score))
    local rec = Records()
    if Mode() == "timed" then
        hud.timeBar:Show()
        hud.time:SetText(FG.Clock(math.ceil(timeLeft)))
        hud.timeFill:SetWidth(math.max(1, (BOARD - 2) * timeLeft / TIMED))
        local low = timeLeft < 10
        hud.timeFill:SetColorTexture(low and 1 or FG.GOLD[1], low and 0.35 or FG.GOLD[2], low and 0.25 or FG.GOLD[3], 0.9)
        hud.best:SetText(string.format(T("Record : %s", "Best: %s"), Grouped(rec.best.timed or 0)))
    else
        hud.timeBar:Hide()
        hud.time:SetText("")
        hud.best:SetText(string.format(T("%d coups", "%d moves"), moves))
    end
    hud.pause:SetShown(paused and phase ~= "over")
    -- Selection and hint glows.
    for c = 1, N do
        for r = 1, N do
            local p = grid[c][r]
            if p and not p.dying and not p.flash then
                local a = 0
                if sel and sel[1] == c and sel[2] == r then a = 0.85
                elseif hintPiece == p then a = 0.35 + 0.35 * math.sin(GetTime() * 6) end
                p.f.glow:SetAlpha(a)
            end
        end
    end
    if banner and GetTime() > bannerUntil then
        local fade = 1 - (GetTime() - bannerUntil) / 0.4
        if fade <= 0 then banner = nil; hud.banner:SetText("") else hud.banner:SetAlpha(fade) end
    end
end

-- ---------------------------------------------------------------------
-- Input
-- ---------------------------------------------------------------------
local function CellAt()
    local x, y = GetCursorPosition()
    local s = board:GetEffectiveScale()
    local left, top = board:GetLeft(), board:GetTop()
    if not left then return nil end
    local c = math.floor((x / s - left) / S) + 1
    local r = math.floor((top - y / s) / S) + 1
    if c < 1 or c > N or r < 1 or r > N then return nil end
    return { c, r }
end

local function Adjacent(a, b)
    return a and b and math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) == 1
end

local function TrySwap(a, b)
    Swap(a[1], a[2], b[1], b[2])
    local pa, pb = grid[a[1]][a[2]], grid[b[1]][b[2]]
    pa.tx, pa.ty, pb.tx, pb.ty = pb.tx, pb.ty, pa.tx, pa.ty
    swapA, swapB = a, b
    phase = "swap"
    moves = moves + 1
    sel, drag = nil, nil
    FG.Sound("click")
end

local function OnMouseDown(button)
    if button == "RightButton" then
        if phase ~= "over" and Mode() == "timed" then paused = not paused end
        return
    end
    if phase == "over" then NewBoard() return end
    if paused then paused = false return end
    if phase ~= "idle" then return end
    local cell = CellAt()
    if not cell then return end
    if sel and Adjacent(sel, cell) then
        TrySwap(sel, cell)
    elseif sel and sel[1] == cell[1] and sel[2] == cell[2] then
        sel = nil
    else
        sel, drag = cell, cell
    end
end

-- ---------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------
local function Build()
    if win then return end
    local W, H = BOARD + 20, BOARD + 96
    win = FG.Window({
        key = "gems", title = T("Gemmes", "Gems"), width = W, height = H,
        hint = T("Aligne trois pierres. Clic droit : pause.", "Line up three stones. Right click: pause."),
        onClose = function() GM.Close() end,
        onHide = function() if Mode() == "timed" and phase ~= "over" then paused = true end end,
    })
    local body = win.body

    hud.score = FG.Text(body, 22, FG.FONT, FG.GOLD)
    hud.score:SetPoint("TOPLEFT", 10, -6)
    hud.time = FG.Text(body, 18, FG.FONT, { 0.95, 0.92, 0.86 })
    hud.time:SetPoint("TOPRIGHT", -10, -8)
    hud.timeBar = CreateFrame("Frame", nil, body)
    hud.timeBar:SetPoint("TOPLEFT", 10, -40)
    hud.timeBar:SetSize(BOARD, 6)
    local tb = hud.timeBar:CreateTexture(nil, "BACKGROUND")
    tb:SetAllPoints()
    tb:SetColorTexture(1, 1, 1, 0.08)
    hud.timeFill = hud.timeBar:CreateTexture(nil, "ARTWORK")
    hud.timeFill:SetPoint("TOPLEFT", 1, -1)
    hud.timeFill:SetHeight(4)

    board = CreateFrame("Frame", nil, body)
    board:SetPoint("TOPLEFT", 10, -52)
    board:SetSize(BOARD, BOARD)
    board:SetClipsChildren(true)
    local bg = board:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.55)
    for c = 1, N do
        for r = 1, N do
            if (c + r) % 2 == 0 then
                local t = board:CreateTexture(nil, "BACKGROUND", nil, -7)
                t:SetColorTexture(1, 1, 1, 0.03)
                t:SetSize(S, S)
                t:SetPoint("TOPLEFT", (c - 1) * S, -(r - 1) * S)
            end
        end
    end
    board:EnableMouse(true)
    board:SetScript("OnMouseDown", function(_, b) OnMouseDown(b) end)
    board:SetScript("OnMouseUp", function() drag = nil end)

    hud.banner = FG.Text(board, 24, FG.FONT, FG.GOLD)
    hud.banner:SetFont(FG.FONT, 24, "OUTLINE")
    hud.banner:SetPoint("CENTER", 0, 20)
    hud.banner:SetDrawLayer("OVERLAY", 7)
    hud.pause = FG.Text(board, 22, FG.FONT, { 1, 1, 1 })
    hud.pause:SetFont(FG.FONT, 22, "OUTLINE")
    hud.pause:SetPoint("CENTER")
    hud.pause:SetText(T("Pause", "Paused"))

    hud.over = CreateFrame("Frame", nil, board)
    hud.over:SetAllPoints()
    hud.over:SetFrameLevel(board:GetFrameLevel() + 50)
    local ob = hud.over:CreateTexture(nil, "BACKGROUND")
    ob:SetAllPoints()
    ob:SetColorTexture(0, 0, 0, 0.72)
    hud.overTitle = FG.Text(hud.over, 20, FG.FONT, FG.GOLD)
    hud.overTitle:SetPoint("CENTER", 0, 40)
    hud.overScore = FG.Text(hud.over, 34, FG.FONT, { 1, 1, 1 })
    hud.overScore:SetPoint("CENTER", 0, 0)
    hud.overSub = FG.Text(hud.over, 12, FG.FONT_M, { 0.8, 0.78, 0.72 })
    hud.overSub:SetPoint("CENTER", 0, -36)
    hud.over:EnableMouse(true)
    hud.over:SetScript("OnMouseDown", function() NewBoard() end)
    hud.over:Hide()

    -- Bottom: record or moves, mode, new game.
    hud.best = FG.Text(body, 11, FG.FONT_M, { 0.72, 0.69, 0.62 })
    hud.best:SetPoint("BOTTOMLEFT", 10, 12)
    local new = FG.Button(body, 110, 22, T("Nouvelle partie", "New game"), function() NewBoard() end)
    new:SetPoint("BOTTOMRIGHT", -10, 8)
    local mode = FG.Button(body, 110, 22, "", nil)
    mode:SetPoint("RIGHT", new, "LEFT", -8, 0)
    local function ModeText()
        mode.t:SetText(Mode() == "zen" and T("Mode : Zen", "Mode: Zen") or T("Mode : Chrono", "Mode: Timed"))
    end
    mode:SetScript("OnClick", function()
        FG.Sound("click")
        Settings().mode = Mode() == "zen" and "timed" or "zen"
        ModeText()
        NewBoard()
    end)
    mode:SetScript("OnEnter", function(s)
        GameTooltip:SetOwner(s, "ANCHOR_TOP")
        GameTooltip:SetText(T("Chrono : 90 secondes pour le meilleur score. Zen : sans limite de temps.",
            "Timed: 90 seconds for the best score. Zen: no time limit."), 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    mode:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ModeText()

    body:SetScript("OnUpdate", function(_, dt)
        dt = math.min(dt, 0.05)
        if drag and phase == "idle" then
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
                drag = nil
            else
                local cur = CellAt()
                if cur and Adjacent(drag, cur) then TrySwap(drag, cur) end
            end
        end
        Step(dt)
        Draw()
    end)
    NewBoard()
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function GM.Open()
    Build()
    win:Show()
    win:Raise()
end

function GM.Close() if win then win:Hide() end end
function GM.IsOpen() return win and win:IsShown() or false end

FG.Register({
    key = "gems", order = 2, label = T("Gemmes", "Gems"),
    icon = function() return Icon(5) end,
    desc = T("Échange deux pierres voisines pour aligner trois minerais, barres ou gemmes. Chrono 90 s ou Zen.",
             "Swap two neighbouring stones to line up three ores, bars or gems. Timed 90 s or Zen."),
    Open = GM.Open, Close = GM.Close, IsOpen = GM.IsOpen,
    Record = function()
        local b = Records().best.timed
        return b and b > 0 and string.format(T("Record %s", "Best %s"), Grouped(b)) or T("Jamais joué", "Never played")
    end,
})

-- Test hooks.
function GM._State() return grid, phase, score, combo, timeLeft end
function GM._Step(dt) Step(dt) end
function GM._Swap(a, b) TrySwap(a, b) end
function GM._FindMove() return FindMove() end
function GM._Kinds() return Kinds() end
