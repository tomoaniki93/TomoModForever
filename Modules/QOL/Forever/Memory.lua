-- =====================================================================
-- Memory.lua -- pairs of class spells for long flights (1.4.4)
-- =====================================================================
-- Cards face down; turn two over, keep them if they show the same spell.
-- Spells of your class (or of every class), the spell's name in the
-- tooltip once seen. Three sizes: 4 x 4, 6 x 4, 6 x 6; best time and
-- fewest tries kept per size. Written for TMF.
-- =====================================================================

TomoMod_FlightMemory = TomoMod_FlightMemory or {}
local ME = TomoMod_FlightMemory
local FG = TomoMod_FlightGames
if not FG then return end
local T = FG.T

local CW, CH = 54, 72
local GAP = 8
local COLS_MAX, ROWS_MAX = 6, 6
local BW = COLS_MAX * CW + (COLS_MAX - 1) * GAP
local BH = ROWS_MAX * CH + (ROWS_MAX - 1) * GAP
local W, H = BW + 20, BH + 84
local FACE_TC = { 0, 1, 0, 178 / 256 }
local SIZES = {
    easy   = { cols = 4, rows = 4, fr = "Facile",    en = "Easy" },
    normal = { cols = 6, rows = 4, fr = "Normal",    en = "Normal" },
    hard   = { cols = 6, rows = 6, fr = "Difficile", en = "Hard" },
}
local SIZE_ORDER = { "easy", "normal", "hard" }

-- Spells of each class (first ranks, as Forever has them).
local SPELLS = {
    WARRIOR = { 78, 100, 772, 6343, 6673, 1715, 2565, 871, 12294, 1680, 18499, 355 },
    MAGE    = { 133, 116, 1459, 122, 118, 1953, 2136, 10, 120, 5143, 12051, 11426 },
    PRIEST  = { 2050, 17, 589, 139, 8092, 1243, 586, 8122, 2061, 15407, 10060, 2006 },
    ROGUE   = { 1752, 2098, 1784, 53, 1766, 2983, 1856, 2094, 6770, 5277, 1776, 703 },
    DRUID   = { 5176, 5185, 774, 8921, 1126, 467, 5487, 768, 783, 339, 20484, 5221 },
    HUNTER  = { 75, 1978, 3044, 1130, 13165, 5118, 1515, 883, 2973, 1499, 19434, 781 },
    WARLOCK = { 686, 172, 348, 980, 688, 697, 5782, 1454, 6201, 693, 5740, 1120 },
    PALADIN = { 635, 19740, 20271, 465, 853, 642, 19750, 1022, 633, 879, 7328, 20154 },
    SHAMAN  = { 403, 331, 8042, 324, 8071, 3599, 2484, 2645, 8017, 421, 2008, 5394 },
}
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local function SpellIcon(id)
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, id)
        if ok and t then return t end
    end
    if GetSpellTexture then return GetSpellTexture(id) end
end
local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, id)
        if ok and n then return n end
    end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function Settings() return FG.Settings("memory") end
local function Records()
    local c = FG.Char("memory")
    if type(c.best) ~= "table" then c.best = {} end
    return c
end
local function SizeKey() local s = Settings().size return SIZES[s] and s or "normal" end
local function ClassOnly() return Settings().classOnly ~= false end

local function ClassColor(class)
    local c = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[class]
    if c then return { c.r, c.g, c.b } end
    return { FG.GOLD[1], FG.GOLD[2], FG.GOLD[3] }
end

-- ---------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------
local win, board, hud = nil, nil, {}
local cardFrames = {}
local deck = {}                 -- deck[i] = { spell, icon, class, state = "down"|"up"|"done" }
local open = {}                 -- indexes face up, not yet matched
local hideAt                    -- time the two shown cards turn back
local tries, matched, elapsed, started, done = 0, 0, 0, false, false

-- Pairs for the game: spells with an icon, of the class or of all.
local function Pick(nPairs)
    local _, myClass = UnitClass("player")
    local pool, seen = {}, {}
    local function Add(class)
        for _, id in ipairs(SPELLS[class] or {}) do
            local icon = SpellIcon(id)
            if icon and not seen[icon] then
                seen[icon] = true
                pool[#pool + 1] = { spell = id, icon = icon, class = class }
            end
        end
    end
    local function Shuffle(t) for i = #t, 2, -1 do local j = math.random(i); t[i], t[j] = t[j], t[i] end end
    if ClassOnly() and SPELLS[myClass] then
        Add(myClass)
        Shuffle(pool)
        if #pool < nPairs then
            -- Not enough of the class: other classes fill in.
            local extra = {}
            for _, class in ipairs(CLASS_ORDER) do if class ~= myClass then
                for _, id in ipairs(SPELLS[class]) do
                    local icon = SpellIcon(id)
                    if icon and not seen[icon] then seen[icon] = true; extra[#extra + 1] = { spell = id, icon = icon, class = class } end
                end
            end end
            Shuffle(extra)
            for i = 1, nPairs - #pool do pool[#pool + 1] = extra[i] end
        end
    else
        for _, class in ipairs(CLASS_ORDER) do Add(class) end
        Shuffle(pool)
    end
    local list = {}
    for i = 1, math.min(nPairs, #pool) do list[#list + 1] = pool[i] end
    return list
end

-- ---------------------------------------------------------------------
-- Cards
-- ---------------------------------------------------------------------
local function CardFrame(i)
    local f = cardFrames[i]
    if f then return f end
    f = CreateFrame("Button", nil, board)
    f:SetSize(CW, CH)
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    f.back:SetTexture(FG.TEX .. "back")
    f.back:SetTexCoord(unpack(FACE_TC))
    f.face = f:CreateTexture(nil, "BACKGROUND")
    f.face:SetAllPoints()
    f.face:SetTexture(FG.TEX .. "card")
    f.face:SetTexCoord(unpack(FACE_TC))
    f.edge = f:CreateTexture(nil, "BORDER")
    f.edge:SetPoint("CENTER", 0, 4)
    f.edge:SetSize(42, 42)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("CENTER", 0, 4)
    f.icon:SetSize(38, 38)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.bar = f:CreateTexture(nil, "ARTWORK")
    f.bar:SetPoint("BOTTOMLEFT", 8, 7)
    f.bar:SetPoint("BOTTOMRIGHT", -8, 7)
    f.bar:SetHeight(3)
    f.glow = f:CreateTexture(nil, "OVERLAY")
    f.glow:SetTexture(FG.TEX .. "glow")
    f.glow:SetBlendMode("ADD")
    f.glow:SetPoint("TOPLEFT", -6, 6)
    f.glow:SetPoint("BOTTOMRIGHT", 6, -6)
    f.glow:SetVertexColor(FG.GOLD[1], FG.GOLD[2], FG.GOLD[3])
    f.glow:SetAlpha(0)
    f.index = i
    f:SetScript("OnClick", function(s) ME._Click(s.index) end)
    f:SetScript("OnEnter", function(s)
        local d = deck[s.index]
        if d and d.state ~= "down" then
            local name = SpellName(d.spell)
            if name then
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                local c = ClassColor(d.class)
                GameTooltip:SetText(name, c[1], c[2], c[3])
                GameTooltip:Show()
            end
        end
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cardFrames[i] = f
    return f
end

-- Face shown or not; the flip squeezes the card then opens it.
local function ShowFace(f, up)
    f.back:SetShown(not up)
    f.face:SetShown(up); f.icon:SetShown(up); f.edge:SetShown(up); f.bar:SetShown(up)
end

local function Flip(i, up)
    local f = cardFrames[i]
    f.flipT, f.flipUp = 0, up
end

local function Apply(i)
    local d, f = deck[i], cardFrames[i]
    f.icon:SetTexture(d.icon)
    local c = ClassColor(d.class)
    f.edge:SetColorTexture(c[1], c[2], c[3], 1)
    f.bar:SetColorTexture(c[1], c[2], c[3], 0.9)
end

local function NewGame()
    local size = SIZES[SizeKey()]
    local n = size.cols * size.rows
    local pairs_ = Pick(n / 2)
    deck = {}
    for _, p in ipairs(pairs_) do
        for _ = 1, 2 do deck[#deck + 1] = { spell = p.spell, icon = p.icon, class = p.class, state = "down" } end
    end
    for i = #deck, 2, -1 do local j = math.random(i); deck[i], deck[j] = deck[j], deck[i] end
    local cols = size.cols
    local rows = math.ceil(#deck / cols)
    local ox = (BW - (cols * CW + (cols - 1) * GAP)) / 2
    local oy = (BH - (rows * CH + (rows - 1) * GAP)) / 2
    for i, _ in ipairs(deck) do
        local f = CardFrame(i)
        local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
        f:ClearAllPoints()
        f:SetPoint("CENTER", board, "TOPLEFT", ox + c * (CW + GAP) + CW / 2, -(oy + r * (CH + GAP) + CH / 2))
        f:SetSize(CW, CH)
        f.flipT = nil
        f.glow:SetAlpha(0)
        f:SetAlpha(1)
        ShowFace(f, false)
        Apply(i)
        f:Show()
        -- Dealt one after the other.
        f.dealT = -i * 0.025
    end
    for i = #deck + 1, #cardFrames do cardFrames[i]:Hide() end
    open, hideAt = {}, nil
    tries, matched, elapsed, started, done = 0, 0, 0, false, false
    if hud.over then hud.over:Hide() end
end

local function Finish()
    done = true
    local r = Records()
    r.played = (r.played or 0) + 1
    local key = SizeKey()
    local b = r.best[key]
    local isBest = not b or elapsed < b.time
    if isBest then r.best[key] = { time = math.floor(elapsed), tries = tries } end
    hud.overTitle:SetText(isBest and T("Nouveau record !", "New best!") or T("Bravo !", "Well done!"))
    hud.overSub:SetText(string.format(T("%s en %d essais. Clic pour rejouer.", "%s in %d tries. Click to play again."), FG.Clock(elapsed), tries))
    hud.over:Show()
    FG.Sound("win")
end

local function TurnBack()
    for _, i in ipairs(open) do
        deck[i].state = "down"
        Flip(i, false)
    end
    open, hideAt = {}, nil
end

function ME._Click(i)
    if done then NewGame() return end
    local d = deck[i]
    if not d or d.state ~= "down" then return end
    if #open >= 2 then TurnBack() end
    started = true
    d.state = "up"
    Flip(i, true)
    FG.Sound("flip")
    open[#open + 1] = i
    if #open == 2 then
        tries = tries + 1
        local a, b = deck[open[1]], deck[open[2]]
        if a.spell == b.spell then
            a.state, b.state = "done", "done"
            cardFrames[open[1]].pulse, cardFrames[open[2]].pulse = 0.6, 0.6
            open = {}
            matched = matched + 1
            FG.Sound("match")
            if matched * 2 == #deck then C_Timer.After(0.5, Finish) end
        else
            hideAt = GetTime() + 0.9
        end
    end
end

local function Step(dt)
    if started and not done then elapsed = elapsed + dt end
    if hideAt and GetTime() >= hideAt then TurnBack() end
    for i, f in ipairs(cardFrames) do
        if f:IsShown() then
            if f.dealT then
                f.dealT = f.dealT + dt
                local a = math.max(0, math.min(1, f.dealT / 0.18))
                f:SetAlpha(a)
                if a >= 1 then f.dealT = nil end
            end
            if f.flipT then
                f.flipT = f.flipT + dt
                local p = math.min(1, f.flipT / 0.22)
                local w = math.abs(math.cos(p * math.pi))
                if p >= 0.5 then ShowFace(f, f.flipUp) end
                f:SetWidth(math.max(1, CW * w))
                if p >= 1 then f.flipT = nil; f:SetWidth(CW) end
            end
            if f.pulse then
                f.pulse = f.pulse - dt
                f.glow:SetAlpha(math.max(0, f.pulse / 0.6))
                if f.pulse <= 0 then f.pulse = nil; f:SetAlpha(0.75) end
            end
        end
    end
    hud.time:SetText(FG.Clock(elapsed))
    hud.tries:SetText(string.format(T("%d essais, %d / %d paires", "%d tries, %d / %d pairs"), tries, matched, #deck / 2))
end

-- ---------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------
local function Build()
    if win then return end
    win = FG.Window({
        key = "memory", title = T("Memory", "Memory"), width = W, height = H,
        hint = T("Retrouve les paires de sorts.", "Find the pairs of spells."),
        onClose = function() ME.Close() end,
    })
    local body = win.body
    hud.time = FG.Text(body, 16, FG.FONT, FG.GOLD)
    hud.time:SetPoint("TOPLEFT", 10, -8)
    hud.tries = FG.Text(body, 11, FG.FONT_M, { 0.8, 0.78, 0.72 })
    hud.tries:SetPoint("TOPRIGHT", -10, -12)

    board = CreateFrame("Frame", nil, body)
    board:SetPoint("TOPLEFT", 10, -36)
    board:SetSize(BW, BH)

    hud.over = CreateFrame("Frame", nil, body)
    hud.over:SetAllPoints(board)
    hud.over:SetFrameLevel(board:GetFrameLevel() + 40)
    local ob = hud.over:CreateTexture(nil, "BACKGROUND")
    ob:SetAllPoints()
    ob:SetColorTexture(0, 0, 0, 0.6)
    hud.overTitle = FG.Text(hud.over, 24, FG.FONT, FG.GOLD)
    hud.overTitle:SetFont(FG.FONT, 24, "OUTLINE")
    hud.overTitle:SetPoint("CENTER", 0, 16)
    hud.overSub = FG.Text(hud.over, 12, FG.FONT_M, { 0.92, 0.9, 0.85 })
    hud.overSub:SetPoint("CENTER", 0, -16)
    hud.over:EnableMouse(true)
    hud.over:SetScript("OnMouseDown", function() NewGame() end)
    hud.over:Hide()

    hud.best = FG.Text(body, 10, FG.FONT_M, { 0.7, 0.68, 0.62 })
    hud.best:SetPoint("BOTTOMLEFT", 10, 34)
    local new = FG.Button(body, 100, 22, T("Nouvelle partie", "New game"), function() NewGame() end)
    new:SetPoint("BOTTOMRIGHT", -10, 6)
    local size = FG.Button(body, 120, 22, "", nil)
    size:SetPoint("RIGHT", new, "LEFT", -6, 0)
    local who = FG.Button(body, 120, 22, "", nil)
    who:SetPoint("RIGHT", size, "LEFT", -6, 0)
    local function Texts()
        local s = SIZES[SizeKey()]
        size.t:SetText(string.format("%s (%dx%d)", T(s.fr, s.en), s.cols, s.rows))
        who.t:SetText(ClassOnly() and T("Ma classe", "My class") or T("Toutes classes", "All classes"))
        local b = Records().best[SizeKey()]
        hud.best:SetText(b and string.format(T("Record : %s en %d essais", "Best: %s in %d tries"), FG.Clock(b.time), b.tries)
            or T("Pas encore de record pour cette taille", "No best yet for this size"))
    end
    size:SetScript("OnClick", function()
        FG.Sound("click")
        local cur = SizeKey()
        for i, k in ipairs(SIZE_ORDER) do
            if k == cur then Settings().size = SIZE_ORDER[i % #SIZE_ORDER + 1] break end
        end
        Texts(); NewGame()
    end)
    who:SetScript("OnClick", function()
        FG.Sound("click")
        Settings().classOnly = not ClassOnly()
        Texts(); NewGame()
    end)
    hud.Texts = Texts
    Texts()
    body:SetScript("OnUpdate", function(_, dt) Step(math.min(dt, 0.05)) end)
    NewGame()
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function ME.Open()
    Build()
    hud.Texts()
    win:Show()
    win:Raise()
end

function ME.Close() if win then win:Hide() end end
function ME.IsOpen() return win and win:IsShown() or false end

local function TileIcon()
    local _, class = UnitClass("player")
    local list = SPELLS[class or ""] or SPELLS.MAGE
    return SpellIcon(list[1]) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

FG.Register({
    key = "memory", order = 4, label = T("Memory", "Memory"),
    icon = TileIcon,
    desc = T("Retourne les cartes deux par deux et retrouve les paires de sorts de ta classe (ou de toutes).",
             "Turn the cards two by two and find the pairs of your class's spells (or of all classes)."),
    Open = ME.Open, Close = ME.Close, IsOpen = ME.IsOpen,
    Record = function()
        local b = Records().best.normal or Records().best.easy or Records().best.hard
        return b and string.format(T("Record %s", "Best %s"), FG.Clock(b.time)) or T("Jamais joué", "Never played")
    end,
})

-- Test hooks.
function ME._State() return deck, open, tries, matched, done end
function ME._Step(dt) Step(dt) end
function ME._New() NewGame() end
