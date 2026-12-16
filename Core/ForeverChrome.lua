-- =====================================================================
-- Core/ForeverChrome.lua -- the WoW: Forever look, shared (1.3.9)
--
-- Bronze moulding, filigree corners with a gold gem, a crest, tiled dark
-- leather, golden title plates, bronze button settings and a glint that
-- runs along a border now and then. Used by the chat, the minimap and its
-- info panel, and the damage meter's "Forever" skin.
--
-- Textures: Assets/Textures/Forever/ (drawn for TMF, see tools in the repo
-- history). Every animation follows the global level (TomoMod_Utils.AnimLevel):
-- the glint only runs with full animations, pulses only when not "none".
-- Nothing here takes the mouse.
-- =====================================================================

TomoMod_ForeverChrome = TomoMod_ForeverChrome or {}
local FC = TomoMod_ForeverChrome

FC.TEX   = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Forever\\"
FC.WHITE = "Interface\\Buttons\\WHITE8X8"
FC.CODEX = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Codex\\"

-- ---------------------------------------------------------------------
-- [2.1.1] Two looks for the same pieces (chrome.style, Tools >
-- Preferences, after a reload):
--   "codex"   (default) the look of the codex and its loot window: plain
--             dark panel, a 1 px line, gold square corners, a soft shadow.
--   "forever" the 1.3.9 look: leather, bronze moulding, filigree, crest.
-- The colour choice of each group (Forever, gold, black, class) works in
-- both: in the codex look it colours the line and the corners.
-- ---------------------------------------------------------------------
function FC.Look()
    local db = TomoModForeverDB
    return (db and db.chrome and db.chrome.style == "forever") and "forever" or "codex"
end
function FC.IsCodex() return FC.Look() == "codex" end

-- Codex palette (same values as DungeonCodex.lua).
FC.K = {
    fill   = { 0.058, 0.048, 0.037 },   -- panel
    bar    = { 0.105, 0.080, 0.052 },   -- title bar, plates
    button = { 0.115, 0.092, 0.068 },   -- sockets
    line   = { 0.545, 0.420, 0.247 },   -- bronze line
}

--- Colour of a surface that used to be leather tinted with v (1 = as is,
-- below 1 = darker leather; "hover" = a lit button). Codex look: the
-- panel for 1, the bar colour for the surfaces drawn darker, a lighter
-- brown for "hover".
function FC.Shade(v)
    if not FC.IsCodex() then
        if v == "hover" then return 1, 1, 1 end
        return v, v, v
    end
    local k = (v == "hover") and { 0.160, 0.125, 0.085 } or (v >= 1 and FC.K.fill or FC.K.bar)
    return k[1], k[2], k[3]
end

--- Height of a divider line: the filigree in the Forever look, 1 px here.
function FC.DividerHeight(h) return FC.IsCodex() and 1 or h end

-- Palette (WoW: Forever): aged bronze, antique gold, golden titles,
-- off-white text, warm dark leather.
FC.C = {
    title      = { 1.000, 0.820, 0.000 },
    text       = { 0.949, 0.922, 0.859 },
    muted      = { 0.760, 0.700, 0.600 },
    dim        = { 0.520, 0.470, 0.400 },
    antique    = { 0.788, 0.635, 0.322 },
    bronze     = { 0.620, 0.420, 0.210 },
    bronzeDark = { 0.300, 0.190, 0.090 },
    fill       = { 0.072, 0.056, 0.040 },
    fillHover  = { 0.115, 0.088, 0.058 },
    red        = { 0.950, 0.300, 0.250 },
    yellow     = { 1.000, 0.780, 0.200 },
    green      = { 0.450, 0.900, 0.450 },
}

-- ---------------------------------------------------------------------
-- [1.4.0] Tints. The metal pieces exist twice: in Forever colours, and
-- in grey (name_g) to be tinted: gold, black or the class colour. Every
-- tinted piece belongs to a group ("chat", "minimap", "meter") and the
-- whole group is tinted again with FC.SetGroupTint(group, mode).
--   mode: "forever" (or nil) | "gold" | "black" | "class"
-- ---------------------------------------------------------------------
FC.TINTS = {
    gold  = { 1.00, 0.82, 0.45 },
    black = { 0.46, 0.46, 0.48 },
}
FC.MODES = { "forever", "gold", "black", "class" }

local groupMode = {}
local registry = {}   -- group -> { entries }

--- Colour of a mode, or nil for the Forever textures.
function FC.TintColor(mode)
    if mode == "class" then
        local U = TomoMod_Utils
        local r, g, b = 1, 1, 1
        if U and U.GetClassColor then r, g, b = U.GetClassColor() end
        return { r, g, b }
    end
    return FC.TINTS[mode]
end

--- Colour of the thin lines (button and panel edges) in a mode.
function FC.LineColor(mode)
    if mode == "gold" then return FC.C.antique end
    if (mode == nil or mode == "forever") and FC.IsCodex() then return FC.K.line end
    if mode == "black" then return { 0.30, 0.30, 0.32 } end
    if mode == "class" then return FC.TintColor("class") end
    return FC.C.bronze
end

function FC.GroupMode(group) return groupMode[group] or "forever" end
function FC.GroupLine(group) return FC.LineColor(FC.GroupMode(group)) end

local function Flip(tex, fx, fy)
    local l, r = fx and 1 or 0, fx and 0 or 1
    local t, b = fy and 1 or 0, fy and 0 or 1
    tex:SetTexCoord(l, r, t, b)
end

-- [2.1.1] What each piece becomes in the codex look:
--   file  = codex texture, coloured by the group (gold when "forever")
--   line  = 1 px solid line in the group's line colour
--   solid = fixed colour (no tint)
--   hide  = nothing
local CODEX_PIECE = {
    corner  = { file = "corner" },
    divider = { file = "fade_c", alpha = 0.9 },
    line    = { line = true },
    crest   = { hide = true },
    plate_l = { hide = true },
    plate_r = { hide = true },
    plate_m = { solid = FC.K.bar },
    socket  = { solid = FC.K.button },
}

local function PaintCodex(e, mode, p)
    local t = e.tex
    if p.hide then t:SetTexture(nil) t:SetAlpha(0) return end
    t:SetAlpha(1)
    if p.solid then
        t:SetTexture(FC.WHITE)
        t:SetVertexColor(p.solid[1], p.solid[2], p.solid[3], e.alpha or 1)
        return
    end
    if p.line then
        local c = FC.LineColor(mode)
        t:SetTexture(FC.WHITE)
        t:SetVertexColor(c[1], c[2], c[3], e.alpha or 1)
        return
    end
    t:SetTexture(FC.CODEX .. p.file)
    local c = FC.TintColor(mode) or FC.C.antique
    if mode == "gold" then c = FC.C.title end
    t:SetVertexColor(c[1], c[2], c[3], p.alpha or e.alpha or 1)
    if e.flip then Flip(t, e.flip[1], e.flip[2]) end
end

local function PaintTex(e, mode)
    local p = FC.IsCodex() and CODEX_PIECE[e.name]
    if p then PaintCodex(e, mode, p) return end
    local c = FC.TintColor(mode)
    if c then
        e.tex:SetTexture(FC.TEX .. e.name .. "_g")
        e.tex:SetVertexColor(c[1], c[2], c[3], e.alpha or 1)
    else
        e.tex:SetTexture(FC.TEX .. e.name)
        e.tex:SetVertexColor(1, 1, 1, e.alpha or 1)
    end
    if e.flip then Flip(e.tex, e.flip[1], e.flip[2]) end
end

local function PaintLine(e, mode)
    local c = FC.LineColor(mode)
    if e.frame.SetBackdropBorderColor then
        e.frame:SetBackdropBorderColor(c[1], c[2], c[3], e.alpha or 0.9)
    end
end

local function Register(group, e)
    group = group or "default"
    registry[group] = registry[group] or {}
    table.insert(registry[group], e)
    if e.tex then PaintTex(e, FC.GroupMode(group)) else PaintLine(e, FC.GroupMode(group)) end
    return e
end

--- A metal texture of the set (name without _g), tinted with its group.
function FC.Track(tex, name, group, alpha, fx, fy)
    return Register(group, { tex = tex, name = name, alpha = alpha, flip = (fx or fy) and { fx, fy } or nil })
end

--- A thin backdrop edge, coloured with its group.
function FC.TrackLine(frame, group, alpha)
    return Register(group, { frame = frame, alpha = alpha })
end

function FC.SetGroupTint(group, mode)
    if mode == "forever" then mode = nil end
    groupMode[group] = mode
    for _, e in ipairs(registry[group] or {}) do
        if e.tex then PaintTex(e, mode) else PaintLine(e, mode) end
    end
end

local function AnimLevel()
    local U = TomoMod_Utils
    return (U and U.AnimLevel and U.AnimLevel()) or "full"
end
FC.AnimLevel = AnimLevel

-- ---------------------------------------------------------------------
-- Fills
-- ---------------------------------------------------------------------

--- Tiled leather on a texture.
function FC.Fill(tex, alpha)
    if FC.IsCodex() then
        -- [2.1.1] Codex look: the plain dark panel.
        tex:SetTexture(FC.WHITE)
        if tex.SetHorizTile then tex:SetHorizTile(false) end
        if tex.SetVertTile then tex:SetVertTile(false) end
        local k = FC.K.fill
        tex:SetVertexColor(k[1], k[2], k[3], alpha or 1)
        return
    end
    tex:SetTexture(FC.TEX .. "fill", "REPEAT", "REPEAT")
    if tex.SetHorizTile then tex:SetHorizTile(true) end
    if tex.SetVertTile then tex:SetVertTile(true) end
    tex:SetVertexColor(1, 1, 1, alpha or 1)
end

--- Tiled leather as a frame's backdrop; edge: thin line in the colour
-- of `group` (bronze by default).
function FC.Backdrop(frame, alpha, edge, group)
    if not frame.SetBackdrop then return end
    local codex = FC.IsCodex()
    frame:SetBackdrop({
        bgFile = codex and FC.WHITE or (FC.TEX .. "fill"), tile = not codex, tileSize = 256,
        edgeFile = edge and FC.WHITE or nil, edgeSize = edge and 1 or nil,
    })
    if codex then
        local k = FC.K.fill
        frame:SetBackdropColor(k[1], k[2], k[3], alpha or 0.94)
    else
        frame:SetBackdropColor(1, 1, 1, alpha or 0.94)
    end
    if edge then
        if group then
            if frame.fcLine then PaintLine(frame.fcLine, FC.GroupMode(group))
            else frame.fcLine = FC.TrackLine(frame, group, 0.9) end
        else
            local b = FC.LineColor(nil)
            frame:SetBackdropBorderColor(b[1], b[2], b[3], 0.9)
        end
    end
end

-- ---------------------------------------------------------------------
-- Frame chrome: moulding, corners, crest, glint
-- ---------------------------------------------------------------------
local chromes = {}

local function LayoutGlint(ch)
    if not ch.glint then return end
    local w = ch:GetWidth()
    if type(w) ~= "number" or w <= 0 then return end
    local gw = ch.glint:GetWidth()
    ch.glintMove:SetOffset(math.max(0, w - gw - ch.opts.corner), 0)
end

local function PlayGlint(ch)
    if not ch.glintGroup then return end
    if ch.opts.glint and ch:IsShown() and AnimLevel() == "full" then
        LayoutGlint(ch)
        if not ch.glintGroup:IsPlaying() then ch.glintGroup:Play() end
    else
        ch.glintGroup:Stop()
        ch.glint:SetAlpha(0)
    end
end

--- Chrome around `host`.
-- opts: group (tint group), outset (4), edge (8), corner (30), crest (false), crestWidth (112),
--       crestY (centre on the top moulding),
--       vignette (true), fill (false), fillAlpha (0.92), glint (true),
--       strata, level.
-- [2.1.1] Codex look: the line, gold corners and a soft shadow, hugging
-- the host (no moulding, crest, vignette or glint).
local function CodexFrame(host, opts)
    local ch = CreateFrame("Frame", nil, host)
    ch.opts, ch.host = opts, host
    local o = math.max(0, math.floor((opts.outset or 4) - (opts.edge or 8) / 2 + 0.5))
    ch:SetPoint("TOPLEFT", host, "TOPLEFT", -o, o)
    ch:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", o, -o)
    if opts.strata then ch:SetFrameStrata(opts.strata) end
    ch:SetFrameLevel(opts.level or (host:GetFrameLevel() + 10))
    ch:EnableMouse(false)
    local group = opts.group

    if opts.fill then
        ch.fill = host:CreateTexture(nil, "BACKGROUND", nil, -7)
        ch.fill:SetAllPoints(host)
        FC.Fill(ch.fill, opts.fillAlpha or 0.92)
    end

    -- Shadow, nine slices: 28 px corners of a 64 px texture, 20 px outside.
    local c = 28 / 64
    ch.shadow = {}
    local function Part(l, r, t, b)
        local p = host:CreateTexture(nil, "BACKGROUND", nil, -8)
        p:SetTexture(FC.CODEX .. "shadow")
        p:SetTexCoord(l, r, t, b)
        ch.shadow[#ch.shadow + 1] = p
        return p
    end
    -- Anchored on the chrome, not the host: a chrome moved to wrap more
    -- (the minimap with its zone and clock bars) takes its shadow along.
    local S = 20
    local tl = Part(0, c, 0, c);          tl:SetSize(28, 28); tl:SetPoint("TOPLEFT", ch, "TOPLEFT", -S, S)
    local tr = Part(1 - c, 1, 0, c);      tr:SetSize(28, 28); tr:SetPoint("TOPRIGHT", ch, "TOPRIGHT", S, S)
    local bl = Part(0, c, 1 - c, 1);      bl:SetSize(28, 28); bl:SetPoint("BOTTOMLEFT", ch, "BOTTOMLEFT", -S, -S)
    local br = Part(1 - c, 1, 1 - c, 1);  br:SetSize(28, 28); br:SetPoint("BOTTOMRIGHT", ch, "BOTTOMRIGHT", S, -S)
    local top = Part(c, 1 - c, 0, c);     top:SetPoint("TOPLEFT", tl, "TOPRIGHT"); top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
    local bot = Part(c, 1 - c, 1 - c, 1); bot:SetPoint("TOPLEFT", bl, "TOPRIGHT"); bot:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    local lef = Part(0, c, c, 1 - c);     lef:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); lef:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
    local rig = Part(1 - c, 1, c, 1 - c); rig:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); rig:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")

    local function Line(p1, p2, horiz)
        local t = ch:CreateTexture(nil, "BORDER")
        FC.Track(t, "line", group)
        t:SetPoint(p1); t:SetPoint(p2)
        if horiz then t:SetHeight(1) else t:SetWidth(1) end
        return t
    end
    ch.top    = Line("TOPLEFT",    "TOPRIGHT",    true)
    ch.bottom = Line("BOTTOMLEFT", "BOTTOMRIGHT", true)
    ch.left   = Line("TOPLEFT",    "BOTTOMLEFT",  false)
    ch.right  = Line("TOPRIGHT",   "BOTTOMRIGHT", false)

    local function Corner(point, fx, fy)
        local t = ch:CreateTexture(nil, "ARTWORK")
        FC.Track(t, "corner", group, nil, fx, fy)
        t:SetSize(16, 16)
        t:SetPoint(point, ch, point, 0, 0)
        return t
    end
    ch.corners = {
        Corner("TOPLEFT",     false, false),
        Corner("TOPRIGHT",    true,  false),
        Corner("BOTTOMLEFT",  false, true),
        Corner("BOTTOMRIGHT", true,  true),
    }

    function ch:Toggle(on)
        on = on and true or false
        self:SetShown(on)
        if self.fill then self.fill:SetShown(on) end
        for _, p in ipairs(self.shadow) do p:SetShown(on) end
    end
    return ch
end

function FC.Frame(host, opts)
    opts = opts or {}
    if FC.IsCodex() then return CodexFrame(host, opts) end
    opts.outset   = opts.outset or 4
    opts.edge     = opts.edge or 8
    opts.corner   = opts.corner or 30
    if opts.vignette == nil then opts.vignette = true end
    if opts.glint == nil then opts.glint = true end

    local ch = CreateFrame("Frame", nil, host)
    ch.opts, ch.host = opts, host
    local o = opts.outset
    ch:SetPoint("TOPLEFT", host, "TOPLEFT", -o, o)
    ch:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", o, -o)
    if opts.strata then ch:SetFrameStrata(opts.strata) end
    ch:SetFrameLevel(opts.level or (host:GetFrameLevel() + 10))
    ch:EnableMouse(false)

    -- Back layers live on the host so they stay under its content.
    if opts.fill then
        ch.fill = host:CreateTexture(nil, "BACKGROUND", nil, -8)
        ch.fill:SetAllPoints(host)
        FC.Fill(ch.fill, opts.fillAlpha or 0.92)
    end
    if opts.vignette then
        ch.vignette = host:CreateTexture(nil, "BACKGROUND", nil, -6)
        ch.vignette:SetAllPoints(host)
        ch.vignette:SetTexture(FC.TEX .. "vignette")
    end

    local e = opts.edge
    local group = opts.group
    local function Edge(file, p1, p2, horiz)
        local t = ch:CreateTexture(nil, "BORDER")
        FC.Track(t, file, group)
        t:SetPoint(p1)
        t:SetPoint(p2)
        if horiz then t:SetHeight(e) else t:SetWidth(e) end
        return t
    end
    ch.top    = Edge("edge_h",  "TOPLEFT",    "TOPRIGHT",    true)
    ch.bottom = Edge("edge_hb", "BOTTOMLEFT", "BOTTOMRIGHT", true)
    ch.left   = Edge("edge_v",  "TOPLEFT",    "BOTTOMLEFT",  false)
    ch.right  = Edge("edge_vr", "TOPRIGHT",   "BOTTOMRIGHT", false)

    local c, n = opts.corner, -3
    local function Corner(point, fx, fy, x, y)
        local t = ch:CreateTexture(nil, "ARTWORK")
        FC.Track(t, "corner", group, nil, fx, fy)
        t:SetSize(c, c)
        t:SetPoint(point, ch, point, x, y)
        return t
    end
    ch.corners = {
        Corner("TOPLEFT",     false, false,  n, -n),
        Corner("TOPRIGHT",    true,  false, -n, -n),
        Corner("BOTTOMLEFT",  false, true,   n,  n),
        Corner("BOTTOMRIGHT", true,  true,  -n,  n),
    }

    if opts.crest then
        local cw = opts.crestWidth or 112
        ch.crest = ch:CreateTexture(nil, "OVERLAY")
        FC.Track(ch.crest, "crest", group)
        ch.crest:SetSize(cw, cw / 4)
        ch.crest:SetPoint("CENTER", ch, "TOP", 0, opts.crestY or (-e / 2))
    end

    -- Glint: a soft light that runs along the top moulding every few seconds.
    if opts.glint then
        local g = ch:CreateTexture(nil, "OVERLAY", nil, 2)
        g:SetTexture(FC.TEX .. "glint")
        g:SetBlendMode("ADD")
        g:SetSize(56, 22)
        g:SetPoint("CENTER", ch, "TOPLEFT", opts.corner, -e / 2)
        g:SetAlpha(0)
        ch.glint = g
        local ag = g:CreateAnimationGroup()
        ag:SetLooping("REPEAT")
        local move = ag:CreateAnimation("Translation")
        move:SetDuration(2.2)
        move:SetSmoothing("IN_OUT")
        move:SetStartDelay(opts.glintDelay or 9)
        local fadeIn = ag:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0); fadeIn:SetToAlpha(0.85)
        fadeIn:SetDuration(0.5)
        fadeIn:SetStartDelay(opts.glintDelay or 9)
        local fadeOut = ag:CreateAnimation("Alpha")
        fadeOut:SetFromAlpha(0.85); fadeOut:SetToAlpha(0)
        fadeOut:SetDuration(0.6)
        fadeOut:SetStartDelay((opts.glintDelay or 9) + 1.6)
        ch.glintGroup, ch.glintMove = ag, move
        ch:SetScript("OnSizeChanged", LayoutGlint)
        ch:SetScript("OnShow", PlayGlint)
        ch:SetScript("OnHide", function(self) if self.glintGroup then self.glintGroup:Stop() end end)
    end

    function ch:Toggle(on)
        self:SetShown(on and true or false)
        if self.fill then self.fill:SetShown(on and true or false) end
        if self.vignette then self.vignette:SetShown(on and true or false) end
        PlayGlint(self)
    end

    chromes[#chromes + 1] = ch
    PlayGlint(ch)
    return ch
end

--- Re-read the animation level for every chrome (after the option changed).
function FC.RefreshAnimations()
    for _, ch in ipairs(chromes) do PlayGlint(ch) end
end

-- ---------------------------------------------------------------------
-- Title plate (3-slice): the frame's whole area is the plate.
-- ---------------------------------------------------------------------
function FC.Plate(frame, layer, sub, group)
    layer = layer or "BACKGROUND"
    local p = {}
    p.l = frame:CreateTexture(nil, layer, nil, sub)
    p.m = frame:CreateTexture(nil, layer, nil, sub)
    p.r = frame:CreateTexture(nil, layer, nil, sub)
    FC.Track(p.l, "plate_l", group)
    FC.Track(p.m, "plate_m", group)
    FC.Track(p.r, "plate_r", group)
    p.l:SetPoint("TOPLEFT"); p.l:SetPoint("BOTTOMLEFT")
    p.r:SetPoint("TOPRIGHT"); p.r:SetPoint("BOTTOMRIGHT")
    p.m:SetPoint("TOPLEFT", p.l, "TOPRIGHT")
    p.m:SetPoint("BOTTOMRIGHT", p.r, "BOTTOMLEFT")
    local function Size()
        local h = frame:GetHeight()
        if type(h) ~= "number" or h <= 0 then h = 24 end
        local w = frame:GetWidth()
        local cap = h * 0.5
        if type(w) == "number" and w > 0 then cap = math.min(cap, w * 0.4) end
        p.l:SetWidth(cap); p.r:SetWidth(cap)
    end
    if FC.IsCodex() then
        -- [2.1.1] Codex look: the title bar of the codex, whole width,
        -- light from above, a line under it.
        p.m:ClearAllPoints()
        p.m:SetAllPoints(frame)
        p.sheen = frame:CreateTexture(nil, layer, nil, math.min(7, (sub or 0) + 1))
        p.sheen:SetAllPoints(frame)
        p.sheen:SetTexture(FC.CODEX .. "fade_v")
        local a = FC.C.antique
        p.sheen:SetVertexColor(a[1], a[2], a[3], 0.16)
        p.under = frame:CreateTexture(nil, layer, nil, math.min(7, (sub or 0) + 1))
        p.under:SetHeight(1)
        p.under:SetPoint("BOTTOMLEFT"); p.under:SetPoint("BOTTOMRIGHT")
        FC.Track(p.under, "line", group, 0.8)
        function p:SetShown(on)
            self.l:SetShown(false); self.r:SetShown(false)
            self.m:SetShown(on); self.sheen:SetShown(on); self.under:SetShown(on)
        end
        return p
    end
    frame:HookScript("OnSizeChanged", Size)
    Size()
    function p:SetShown(on)
        self.l:SetShown(on); self.m:SetShown(on); self.r:SetShown(on)
    end
    return p
end

-- ---------------------------------------------------------------------
-- Button setting: bronze socket behind an icon, gold glow for states.
-- ---------------------------------------------------------------------
local STATE_COLOR = {
    active  = FC.C.title,
    danger  = FC.C.red,
    warning = FC.C.yellow,
    good    = FC.C.green,
}

function FC.Socket(button, inset, group)
    if button.fcSocket then return button.fcSocket end
    local s = button:CreateTexture(nil, "BACKGROUND", nil, 2)
    FC.Track(s, "socket", group)
    local i = inset or -1
    s:SetPoint("TOPLEFT", -i, i)
    s:SetPoint("BOTTOMRIGHT", i, -i)
    local hl = button:CreateTexture(nil, "OVERLAY", nil, 6)
    hl:SetTexture(FC.TEX .. "socket_hl")
    hl:SetBlendMode("ADD")
    hl:SetPoint("TOPLEFT", s, "TOPLEFT", -3, 3)
    hl:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 3, -3)
    hl:Hide()
    button.fcSocket, button.fcGlow = s, hl
    if FC.IsCodex() then
        -- [2.1.1] Codex look: a dark square with a thin line, like its buttons.
        local lines = {}
        for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local t = button:CreateTexture(nil, "BACKGROUND", nil, 3)
            FC.Track(t, "line", group, 0.85)
            if side == "TOP" or side == "BOTTOM" then
                t:SetPoint(side .. "LEFT", s, side .. "LEFT"); t:SetPoint(side .. "RIGHT", s, side .. "RIGHT"); t:SetHeight(1)
            else
                t:SetPoint("TOP" .. side, s, "TOP" .. side); t:SetPoint("BOTTOM" .. side, s, "BOTTOM" .. side); t:SetWidth(1)
            end
            lines[#lines + 1] = t
        end
        -- Shown and hidden with the socket (Minimap.lua does both).
        local show, hide = s.Show, s.Hide
        function s:Show() show(self); for _, t in ipairs(lines) do t:Show() end end
        function s:Hide() hide(self); for _, t in ipairs(lines) do t:Hide() end end
    end
    return s
end

--- mode: "active" | "danger" | "warning" | "good" | "hover" | nil (rest)
function FC.SocketState(button, mode)
    local hl = button.fcGlow
    if not hl then return end
    local c = STATE_COLOR[mode]
    if c then
        hl:SetVertexColor(c[1], c[2], c[3])
        hl:SetAlpha(0.95)
        hl:Show()
    elseif mode == "hover" then
        local a = FC.C.antique
        hl:SetVertexColor(a[1], a[2], a[3])
        hl:SetAlpha(0.55)
        hl:Show()
    else
        hl:Hide()
    end
end

-- ---------------------------------------------------------------------
-- Small animations
-- ---------------------------------------------------------------------

--- Slow alpha breathing on a region (unread markers). Stops at level "none".
function FC.Pulse(region, low, period)
    if region.fcPulse then return region.fcPulse end
    local ag = region:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(low or 0.35)
    a:SetDuration(period or 0.9)
    a:SetSmoothing("IN_OUT")
    region.fcPulse = ag
    region:HookScript("OnShow", function(self)
        if AnimLevel() ~= "none" then self.fcPulse:Play() end
    end)
    region:HookScript("OnHide", function(self) self.fcPulse:Stop() end)
    if region:IsShown() and AnimLevel() ~= "none" then ag:Play() end
    return ag
end

--- One soft flash of a region (text change, zone change).
function FC.Flash(region, from)
    if AnimLevel() == "none" then return end
    if not region.fcFlash then
        local ag = region:CreateAnimationGroup()
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(from or 0.15)
        a:SetToAlpha(1)
        a:SetDuration(AnimLevel() == "full" and 0.7 or 0.3)
        a:SetSmoothing("OUT")
        region.fcFlash = ag
    end
    region.fcFlash:Stop()
    region.fcFlash:Play()
end
