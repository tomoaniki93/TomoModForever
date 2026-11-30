-- =====================================================================
-- Solitaire.lua -- Klondike patience for long flights (1.4.4)
-- =====================================================================
-- The classic patience: seven columns, a stock, four foundations to fill
-- from Ace to King by suit. Columns go down in alternating colours, a
-- King on an empty column. Drag cards (or runs) with the mouse; a double
-- click or a right click sends a card to its foundation; the stock deals
-- one or three cards. Undo as far back as wanted; once everything is
-- face up, "Finish" plays the rest. The game is kept when the window
-- closes (landing). Cards drawn for TMF (Assets/Textures/FlightGames).
-- =====================================================================

TomoMod_FlightSolitaire = TomoMod_FlightSolitaire or {}
local SO = TomoMod_FlightSolitaire
local FG = TomoMod_FlightGames
if not FG then return end
local T = FG.T

local CW, CH = 62, 86           -- card size
local GAP = 10
local M = 10                    -- margin
local DOWN_DY, UP_DY = 8, 20    -- column offsets, face down / up
local TOP_Y = 8
local TAB_Y = TOP_Y + CH + 16
local W = 7 * CW + 6 * GAP + 2 * M
local H = 560
local FACE_TC = { 0, 1, 0, 178 / 256 }
local SUITS = { "spade", "heart", "diamond", "club" }
local RED = { 0.78, 0.1, 0.1 }
local BLACK = { 0.08, 0.07, 0.06 }

local function Settings() return FG.Settings("solitaire") end
local function Records()
    local c = FG.Char("solitaire")
    if type(c.best) ~= "table" then c.best = {} end
    return c
end
local function DrawCount() return Settings().draw == 3 and 3 or 1 end

local function RankText(r)
    if r == 1 then return "A" end
    if r <= 10 then return tostring(r) end
    local fr = { "V", "D", "R" }
    local en = { "J", "Q", "K" }
    return T(fr[r - 10], en[r - 10])
end

-- ---------------------------------------------------------------------
-- State: piles of card ids; cards[id] = { suit, rank, up }
-- ---------------------------------------------------------------------
local cards = {}
for id = 1, 52 do cards[id] = { suit = math.ceil(id / 13), rank = (id - 1) % 13 + 1, up = false } end
local function IsRed(id) local s = cards[id].suit return s == 2 or s == 3 end

local stock, waste, found, tab = {}, {}, { {}, {}, {}, {} }, { {}, {}, {}, {}, {}, {}, {} }
local history = {}
local moves, elapsed, started, won = 0, 0, false, false
local autoTimer

local win, body, frames, slots, hud = nil, nil, {}, {}, {}
local dragging                  -- { ids, from, start x/y, offsets, moved }
local lastClick, lastClickAt = nil, 0

local function Top(p) return p[#p] end

local function Snapshot()
    local s = { stock = {}, waste = {}, found = {}, tab = {}, up = {}, moves = moves }
    for i, v in ipairs(stock) do s.stock[i] = v end
    for i, v in ipairs(waste) do s.waste[i] = v end
    for f = 1, 4 do s.found[f] = {} for i, v in ipairs(found[f]) do s.found[f][i] = v end end
    for t = 1, 7 do s.tab[t] = {} for i, v in ipairs(tab[t]) do s.tab[t][i] = v end end
    for id = 1, 52 do s.up[id] = cards[id].up end
    return s
end

local function Restore(s)
    stock, waste = s.stock, s.waste
    found, tab = s.found, s.tab
    for id = 1, 52 do cards[id].up = s.up[id] end
    moves = s.moves
end

local function Save()
    history[#history + 1] = Snapshot()
    if #history > 300 then table.remove(history, 1) end
    started = true
end

local Layout                    -- defined below

local function Deal()
    if started and not won then
        local r = Records(); r.played = (r.played or 0) + 1
    end
    local deck = {}
    for id = 1, 52 do deck[id] = id; cards[id].up = false end
    for i = 52, 2, -1 do local j = math.random(i); deck[i], deck[j] = deck[j], deck[i] end
    stock, waste, found, tab = {}, {}, { {}, {}, {}, {} }, { {}, {}, {}, {}, {}, {}, {} }
    local n = 1
    for t = 1, 7 do
        for i = 1, t do
            tab[t][i] = deck[n]; n = n + 1
        end
        cards[tab[t][t]].up = true
    end
    for i = n, 52 do stock[#stock + 1] = deck[i] end
    history, moves, elapsed, started, won, autoTimer = {}, 0, 0, false, false, nil
    if hud.win then hud.win:Hide() end
    if frames[1] then
        -- Deal from the stock position.
        for id = 1, 52 do local f = frames[id]; f.x, f.y = M, TOP_Y end
        Layout()
    end
end

-- ---------------------------------------------------------------------
-- Rules
-- ---------------------------------------------------------------------
local function CanFound(id, f)
    local p = found[f]
    local top = Top(p)
    if not top then return cards[id].rank == 1 end
    return cards[top].suit == cards[id].suit and cards[id].rank == cards[top].rank + 1
end

local function CanTab(id, t)
    local top = Top(tab[t])
    if not top then return cards[id].rank == 13 end
    return cards[top].up and IsRed(top) ~= IsRed(id) and cards[id].rank == cards[top].rank - 1
end

-- Where a card is: pile kind, pile index, position.
local function Where(id)
    for i, v in ipairs(stock) do if v == id then return "stock", 0, i end end
    for i, v in ipairs(waste) do if v == id then return "waste", 0, i end end
    for f = 1, 4 do for i, v in ipairs(found[f]) do if v == id then return "found", f, i end end end
    for t = 1, 7 do for i, v in ipairs(tab[t]) do if v == id then return "tab", t, i end end end
end

local function PileOf(kind, n)
    if kind == "waste" then return waste elseif kind == "stock" then return stock
    elseif kind == "found" then return found[n] else return tab[n] end
end

-- The cards that move when this one is picked up (nil: not movable).
local function Pickable(id)
    local kind, n, i = Where(id)
    if not kind or kind == "stock" or not cards[id].up then return nil end
    local p = PileOf(kind, n)
    if kind ~= "tab" then
        return i == #p and { id } or nil, kind, n
    end
    local run = {}
    for k = i, #p do
        local c = p[k]
        if k > i then
            local prev = p[k - 1]
            if not cards[c].up or IsRed(c) == IsRed(prev) or cards[c].rank ~= cards[prev].rank - 1 then return nil end
        end
        run[#run + 1] = c
    end
    return run, kind, n
end

local function FlipTops()
    for t = 1, 7 do
        local top = Top(tab[t])
        if top and not cards[top].up then cards[top].up = true end
    end
end

local function CheckWin()
    for f = 1, 4 do if #found[f] < 13 then return end end
    won = true
    local r = Records()
    r.wins = (r.wins or 0) + 1
    r.played = (r.played or 0) + 1
    local key = "d" .. DrawCount()
    local best = r.best[key]
    local isBest = not best or elapsed < best
    if isBest then r.best[key] = math.floor(elapsed) end
    hud.winTitle:SetText(isBest and T("Gagné ! Nouveau record", "Won! New best") or T("Gagné !", "Won!"))
    hud.winSub:SetText(string.format(T("%s, %d coups. Clic pour une nouvelle donne.", "%s, %d moves. Click for a new deal."), FG.Clock(elapsed), moves))
    hud.win:Show()
    FG.Sound("win")
end

-- Moves the run (ids, top of the source pile) to a pile.
local function MoveTo(ids, fromKind, fromN, toKind, toN)
    Save()
    local src = PileOf(fromKind, fromN)
    for _ = 1, #ids do table.remove(src) end
    local dst = PileOf(toKind, toN)
    for _, id in ipairs(ids) do dst[#dst + 1] = id end
    moves = moves + 1
    FlipTops()
    FG.Sound(toKind == "found" and "match" or "flip")
    Layout()
    CheckWin()
end

local function TryDrop(ids, fromKind, fromN, toKind, toN)
    if toKind == fromKind and toN == fromN then return false end
    if toKind == "found" then
        if #ids == 1 and CanFound(ids[1], toN) then MoveTo(ids, fromKind, fromN, "found", toN) return true end
    elseif toKind == "tab" then
        if CanTab(ids[1], toN) then MoveTo(ids, fromKind, fromN, "tab", toN) return true end
    end
    return false
end

local function ToFoundation(id)
    local run, kind, n = Pickable(id)
    if not run or #run ~= 1 or kind == "found" then return false end
    for f = 1, 4 do
        if CanFound(id, f) then MoveTo(run, kind, n, "found", f) return true end
    end
    return false
end

local function DrawStock()
    if won then return end
    if #stock == 0 then
        if #waste == 0 then return end
        Save()
        for i = #waste, 1, -1 do local id = waste[i]; cards[id].up = false; stock[#stock + 1] = id end
        waste = {}
        FG.Sound("soft")
    else
        Save()
        for _ = 1, math.min(DrawCount(), #stock) do
            local id = table.remove(stock)
            cards[id].up = true
            waste[#waste + 1] = id
        end
        FG.Sound("flip")
    end
    moves = moves + 1
    Layout()
end

local function Undo()
    local s = table.remove(history)
    if not s then return end
    Restore(s)
    won = false
    hud.win:Hide()
    FG.Sound("soft")
    Layout()
end

local function CanFinish()
    if won or #stock > 0 or #waste > 0 then return false end
    for t = 1, 7 do for _, id in ipairs(tab[t]) do if not cards[id].up then return false end end end
    return true
end

-- One card to its foundation, the lowest first.
local function FinishStep()
    local best, bestT
    for t = 1, 7 do
        local id = Top(tab[t])
        if id and (not best or cards[id].rank < cards[best].rank) then best, bestT = id, t end
    end
    if not best then autoTimer = nil return end
    for f = 1, 4 do
        if CanFound(best, f) then MoveTo({ best }, "tab", bestT, "found", f) return end
    end
    autoTimer = nil
end

-- ---------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------
local function ColX(i) return M + (i - 1) * (CW + GAP) end

local function SetFace(f)
    local c = cards[f.id]
    local up = c.up
    f.face:SetShown(up)
    f.back:SetShown(not up)
    f.rank:SetShown(up); f.small:SetShown(up); f.big:SetShown(up); f.letter:SetShown(up); f.rank2:SetShown(up)
    if not up then return end
    local col = IsRed(f.id) and RED or BLACK
    f.rank:SetText(RankText(c.rank)); f.rank:SetTextColor(col[1], col[2], col[3])
    f.rank2:SetText(RankText(c.rank)); f.rank2:SetTextColor(col[1], col[2], col[3])
    local tex = FG.TEX .. SUITS[c.suit]
    f.small:SetTexture(tex); f.small:SetVertexColor(col[1], col[2], col[3])
    f.big:SetTexture(tex); f.big:SetVertexColor(col[1], col[2], col[3])
    if c.rank > 10 then
        f.letter:SetText(RankText(c.rank)); f.letter:SetTextColor(col[1], col[2], col[3])
        f.big:SetSize(18, 18); f.big:ClearAllPoints(); f.big:SetPoint("CENTER", 0, -18)
        f.letter:Show()
    else
        f.letter:Hide()
        local sz = c.rank == 1 and 36 or 28
        f.big:SetSize(sz, sz); f.big:ClearAllPoints(); f.big:SetPoint("CENTER", 0, -6)
    end
end

-- Targets and stacking of every card from the piles.
Layout = function()
    if not body then return end
    local z = 0
    local base = body:GetFrameLevel() + 3
    local function Put(id, x, y)
        local f = frames[id]
        f.tx, f.ty = x, y
        z = z + 1
        f.z = z
        if not (dragging and dragging.set[id]) then f:SetFrameLevel(base + z) end
        SetFace(f)
    end
    for _, id in ipairs(stock) do Put(id, ColX(1), TOP_Y) end
    local n = #waste
    for i, id in ipairs(waste) do
        local fan = DrawCount() == 3 and math.max(0, i - (n - 3)) or 0
        Put(id, ColX(2) + math.max(0, fan - 1) * 14, TOP_Y)
    end
    for f = 1, 4 do for _, id in ipairs(found[f]) do Put(id, ColX(3 + f), TOP_Y) end end
    local avail = H - TAB_Y - 44 - CH
    for t = 1, 7 do
        local p = tab[t]
        local need = 0
        for i = 1, #p - 1 do need = need + (cards[p[i]].up and UP_DY or DOWN_DY) end
        local k = need > avail and avail / need or 1
        local y = TAB_Y
        for i, id in ipairs(p) do
            Put(id, ColX(t), y)
            y = y + (cards[id].up and UP_DY or DOWN_DY) * k
        end
    end
    hud.finish:SetShown(CanFinish() and not autoTimer)
    hud.undo:SetEnabled(#history > 0)
    hud.stockCount:SetText(#stock > 0 and tostring(#stock) or "")
end

local function CursorXY()
    local x, y = GetCursorPosition()
    local s = body:GetEffectiveScale()
    return x / s - body:GetLeft(), body:GetTop() - y / s
end

-- The pile under a point of the body.
local function PileAt(x, y)
    if y >= TOP_Y and y <= TOP_Y + CH then
        for f = 1, 4 do
            local cx = ColX(3 + f)
            if x >= cx - 4 and x <= cx + CW + 4 then return "found", f end
        end
    elseif y > TAB_Y - 6 then
        for t = 1, 7 do
            local cx = ColX(t)
            if x >= cx - GAP / 2 and x <= cx + CW + GAP / 2 then return "tab", t end
        end
    end
end

local function Step(dt)
    if started and not won then elapsed = elapsed + dt end
    if autoTimer then
        autoTimer = autoTimer - dt
        if autoTimer <= 0 then autoTimer = 0.09; FinishStep() end
    end
    local k = math.min(1, dt * 16)
    for id = 1, 52 do
        local f = frames[id]
        if dragging and dragging.set[id] then
            local x, y = CursorXY()
            local o = dragging.off[id]
            f.x, f.y = x - o[1], y - o[2]
        else
            local dx, dy = f.tx - f.x, f.ty - f.y
            if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then f.x, f.y = f.tx, f.ty
            else f.x, f.y = f.x + dx * k, f.y + dy * k end
        end
        if f.px ~= f.x or f.py ~= f.y then
            f.px, f.py = f.x, f.y
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", body, "TOPLEFT", f.x, -f.y)
        end
    end
    hud.time:SetText(FG.Clock(elapsed))
    hud.moves:SetText(string.format(T("%d coups", "%d moves"), moves))
end

-- ---------------------------------------------------------------------
-- Input
-- ---------------------------------------------------------------------
local function OnCardDown(f, button)
    if won then Deal() return end
    local id = f.id
    if button == "RightButton" then ToFoundation(id) return end
    local kind = Where(id)
    if kind == "stock" then DrawStock() return end
    local run, from, n = Pickable(id)
    if not run then return end
    local x, y = CursorXY()
    local set, off = {}, {}
    for i, c in ipairs(run) do
        set[c] = true
        off[c] = { x - frames[c].x, y - frames[c].y }
        frames[c]:SetFrameLevel(body:GetFrameLevel() + 120 + i)
    end
    dragging = { ids = run, from = from, n = n, set = set, off = off, sx = x, sy = y, moved = false, id = id }
end

local function OnCardUp(f)
    local d = dragging
    if not d then return end
    local x, y = CursorXY()
    local moved = math.abs(x - d.sx) + math.abs(y - d.sy) > 4
    dragging = nil
    if moved then
        local kind, n = PileAt(x, y)
        if not (kind and TryDrop(d.ids, d.from, d.n, kind, n)) then Layout() end
    else
        local now = GetTime()
        if lastClick == d.id and now - lastClickAt < 0.4 then
            lastClick = nil
            if not ToFoundation(d.id) then Layout() end
        else
            lastClick, lastClickAt = d.id, now
            Layout()
        end
    end
end

-- ---------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------
local function NewSlot(x, y, label)
    local s = CreateFrame("Frame", nil, body)
    s:SetSize(CW, CH)
    s:SetPoint("TOPLEFT", x, -y)
    local t = s:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints()
    t:SetTexture(FG.TEX .. "slot")
    t:SetTexCoord(unpack(FACE_TC))
    t:SetVertexColor(FG.BRONZE[1], FG.BRONZE[2], FG.BRONZE[3], 0.7)
    if label then
        local l = FG.Text(s, 20, FG.FONT, { FG.BRONZE[1], FG.BRONZE[2], FG.BRONZE[3] })
        l:SetPoint("CENTER")
        l:SetText(label)
        l:SetAlpha(0.7)
    end
    return s
end

local function NewCard(id)
    local f = CreateFrame("Frame", nil, body)
    f:SetSize(CW, CH)
    f.id = id
    f.x, f.y, f.tx, f.ty = M, TOP_Y, M, TOP_Y
    f.face = f:CreateTexture(nil, "BACKGROUND")
    f.face:SetAllPoints()
    f.face:SetTexture(FG.TEX .. "card")
    f.face:SetTexCoord(unpack(FACE_TC))
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    f.back:SetTexture(FG.TEX .. "back")
    f.back:SetTexCoord(unpack(FACE_TC))
    f.rank = FG.Text(f, 14, FG.FONT)
    f.rank:SetPoint("TOPLEFT", 6, -4)
    f.small = f:CreateTexture(nil, "ARTWORK")
    f.small:SetSize(13, 13)
    f.small:SetPoint("TOPRIGHT", -6, -6)
    f.big = f:CreateTexture(nil, "ARTWORK")
    f.letter = FG.Text(f, 26, FG.FONT)
    f.letter:SetPoint("CENTER", 0, 6)
    f.rank2 = FG.Text(f, 11, FG.FONT)
    f.rank2:SetPoint("BOTTOMRIGHT", -6, 5)
    f:EnableMouse(true)
    f:SetScript("OnMouseDown", OnCardDown)
    f:SetScript("OnMouseUp", OnCardUp)
    frames[id] = f
end

local function Build()
    if win then return end
    win = FG.Window({
        key = "solitaire", title = T("Solitaire", "Solitaire"), width = W, height = H,
        hint = T("Double clic ou clic droit : vers les fondations.", "Double or right click: to the foundations."),
        onClose = function() SO.Close() end,
        onHide = function() dragging = nil end,
    })
    body = win.body
    local felt = body:CreateTexture(nil, "BACKGROUND", nil, -8)
    felt:SetAllPoints()
    felt:SetColorTexture(0.07, 0.09, 0.06, 0.6)

    -- Stock slot: a click on it when empty turns the waste over.
    local st = NewSlot(ColX(1), TOP_Y, nil)
    st:EnableMouse(true)
    st:SetScript("OnMouseDown", function() DrawStock() end)
    local again = FG.Text(st, 24, FG.FONT, FG.BRONZE)
    again:SetPoint("CENTER")
    again:SetText("O")
    again:SetAlpha(0.6)
    slots.stock = st
    NewSlot(ColX(2), TOP_Y, nil)
    for f = 1, 4 do NewSlot(ColX(3 + f), TOP_Y, "A") end
    for t = 1, 7 do NewSlot(ColX(t), TAB_Y, RankText(13)) end
    for id = 1, 52 do NewCard(id) end

    hud.stockCount = FG.Text(body, 10, FG.FONT_M, { 0.75, 0.72, 0.65 })
    hud.stockCount:SetPoint("TOP", body, "TOPLEFT", ColX(1) + CW / 2, -(TOP_Y + CH + 2))

    -- Bottom bar.
    hud.time = FG.Text(body, 13, FG.FONT, FG.GOLD)
    hud.time:SetPoint("BOTTOMLEFT", 10, 12)
    hud.moves = FG.Text(body, 11, FG.FONT_M, { 0.8, 0.78, 0.72 })
    hud.moves:SetPoint("LEFT", hud.time, "RIGHT", 12, 0)
    local new = FG.Button(body, 96, 22, T("Nouvelle donne", "New deal"), function() Deal() end)
    new:SetPoint("BOTTOMRIGHT", -10, 8)
    hud.undo = FG.Button(body, 70, 22, T("Annuler", "Undo"), function() Undo() end)
    hud.undo:SetPoint("RIGHT", new, "LEFT", -6, 0)
    local draw = FG.Button(body, 84, 22, "", nil)
    draw:SetPoint("RIGHT", hud.undo, "LEFT", -6, 0)
    local function DrawText()
        draw.t:SetText(DrawCount() == 3 and T("Tirer 3", "Draw 3") or T("Tirer 1", "Draw 1"))
    end
    draw:SetScript("OnClick", function()
        FG.Sound("click")
        Settings().draw = DrawCount() == 3 and 1 or 3
        DrawText()
        Deal()
    end)
    DrawText()
    hud.finish = FG.Button(body, 84, 22, T("Terminer", "Finish"), function() autoTimer = 0.01; Layout() end)
    hud.finish:SetPoint("RIGHT", draw, "LEFT", -6, 0)

    hud.win = CreateFrame("Frame", nil, body)
    hud.win:SetAllPoints()
    hud.win:SetFrameLevel(body:GetFrameLevel() + 200)
    local wb = hud.win:CreateTexture(nil, "BACKGROUND")
    wb:SetAllPoints()
    wb:SetColorTexture(0, 0, 0, 0.55)
    hud.winTitle = FG.Text(hud.win, 26, FG.FONT, FG.GOLD)
    hud.winTitle:SetFont(FG.FONT, 26, "OUTLINE")
    hud.winTitle:SetPoint("CENTER", 0, 18)
    hud.winSub = FG.Text(hud.win, 12, FG.FONT_M, { 0.92, 0.9, 0.85 })
    hud.winSub:SetPoint("CENTER", 0, -16)
    hud.win:EnableMouse(true)
    hud.win:SetScript("OnMouseDown", function() Deal() end)
    hud.win:Hide()

    body:SetScript("OnUpdate", function(_, dt) Step(math.min(dt, 0.05)) end)
    Deal()
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function SO.Open()
    Build()
    win:Show()
    win:Raise()
    Layout()
end

function SO.Close() if win then win:Hide() end end
function SO.IsOpen() return win and win:IsShown() or false end

FG.Register({
    key = "solitaire", order = 3, label = T("Solitaire", "Solitaire"),
    icon = FG.TEX .. "back", iconCoords = { 0.1, 0.9, 0.06, 0.64 },
    desc = T("La patience classique (Klondike) : remplis les quatre fondations de l'As au Roi.",
             "The classic patience (Klondike): fill the four foundations from Ace to King."),
    Open = SO.Open, Close = SO.Close, IsOpen = SO.IsOpen,
    Record = function()
        local r = Records()
        if (r.wins or 0) == 0 then return (r.played or 0) > 0 and T("Pas encore gagné", "Not won yet") or T("Jamais joué", "Never played") end
        local b = r.best.d1 or r.best.d3
        return string.format(T("%d gagnées, record %s", "%d won, best %s"), r.wins, FG.Clock(b))
    end,
})

-- Test hooks.
function SO._State() return stock, waste, found, tab, cards, moves, won end
function SO._Draw() DrawStock() end
function SO._Drop(ids, fk, fn, tk, tn) return TryDrop(ids, fk, fn, tk, tn) end
function SO._ToFoundation(id) return ToFoundation(id) end
function SO._Undo() Undo() end
function SO._Pick(id) return Pickable(id) end
function SO._Set(s) Restore(s); Layout() end
function SO._Finish() autoTimer = 0.01 end
function SO._Step(dt) Step(dt) end
function SO._CanFinish() return CanFinish() end
