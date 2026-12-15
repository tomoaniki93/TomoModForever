-- =====================================================================
-- Config/Ornate.lua -- the look of the Grimoire and the Campfire (2.1.0)
-- ---------------------------------------------------------------------
-- What sets TMF apart from the flat dark settings windows of the other
-- interfaces: a book you keep open on the edge of the screen. Leather
-- spine, dark vellum page, gold filigree corners, ribbons for chapters,
-- round sockets for the icons and a wax-seal rune for every switch.
-- Titles in the game's own font (Friz Quadrata: home for players coming
-- from Classic), body text in Poppins (clean, for players coming from
-- Retail).
--
-- Every texture lives in Assets\Textures\Grimoire (generated for TMF,
-- RLE TGA, ~600 KB together).
-- =====================================================================

local Theme = TomoMod_Theme
local TC = Theme.C
local TMF = TomoModForever

TomoMod_Ornate = TomoMod_Ornate or {}
local O = TomoMod_Ornate

local ROOT = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Grimoire\\"
local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
O.TITLE_FONT = "Fonts\\FRIZQT__.TTF"

function O.Tex(name) return ROOT .. name .. ".tga" end

O.GOLD    = { 0.902, 0.776, 0.475, 1 }
O.GOLD_D  = { 0.788, 0.635, 0.322, 1 }
O.BRONZE  = { 0.545, 0.420, 0.247, 1 }

local function Animated() return Theme.Animated() end

-- ---------------------------------------------------------------------
-- Text
-- ---------------------------------------------------------------------
--- A title in the game's font, gold by default.
function O.Title(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(O.TITLE_FONT, size or 16, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.85)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    Theme.SetColor(fs, color or TC.title)
    return fs
end

-- ---------------------------------------------------------------------
-- Surfaces
-- ---------------------------------------------------------------------
--- A tiled texture filling `frame`.
function O.Tile(frame, name, layer, sublevel, r, g, b, a)
    local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or -8)
    t:SetAllPoints(frame)
    t:SetTexture(O.Tex(name), "REPEAT", "REPEAT")
    if t.SetHorizTile then t:SetHorizTile(true); t:SetVertTile(true) end
    if r then t:SetVertexColor(r, g, b, a or 1) end
    return t
end

--- Gold double edge and four filigree corners around `frame`.
--- Returns a table with :SetAlpha(a) to dim the whole ornament.
function O.Frame(frame, opts)
    opts = opts or {}
    local o = {}
    local size = opts.corner or 40
    local inset = opts.inset or 0
    local level = opts.layer or "OVERLAY"
    local function Edge(horizontal)
        local t = frame:CreateTexture(nil, level, nil, 5)
        t:SetTexture(O.Tex(horizontal and "edge_h" or "edge_v"), "REPEAT", "REPEAT")
        if horizontal then
            if t.SetHorizTile then t:SetHorizTile(true) end
            t:SetHeight(8)
        else
            if t.SetVertTile then t:SetVertTile(true) end
            t:SetWidth(8)
        end
        o[#o + 1] = t
        return t
    end
    local top = Edge(true)
    top:SetPoint("TOPLEFT", inset, -inset); top:SetPoint("TOPRIGHT", -inset, -inset)
    local bottom = Edge(true)
    bottom:SetPoint("BOTTOMLEFT", inset, inset); bottom:SetPoint("BOTTOMRIGHT", -inset, inset)
    bottom:SetTexCoord(0, 1, 1, 0)
    local left = Edge(false)
    left:SetPoint("TOPLEFT", inset, -inset); left:SetPoint("BOTTOMLEFT", inset, inset)
    left:SetTexCoord(1, 0, 0, 1)
    local right = Edge(false)
    right:SetPoint("TOPRIGHT", -inset, -inset); right:SetPoint("BOTTOMRIGHT", -inset, inset)
    if opts.corners ~= false then
        local coords = {
            TOPLEFT = { 0, 1, 0, 1 }, TOPRIGHT = { 1, 0, 0, 1 },
            BOTTOMLEFT = { 0, 1, 1, 0 }, BOTTOMRIGHT = { 1, 0, 1, 0 },
        }
        for point, tc in pairs(coords) do
            local t = frame:CreateTexture(nil, level, nil, 6)
            t:SetTexture(O.Tex("corner"))
            t:SetSize(size, size)
            t:SetPoint(point, (point:find("LEFT") and inset or -inset) - (point:find("LEFT") and 2 or -2),
                (point:find("TOP") and -inset or inset) + (point:find("TOP") and 2 or -2))
            t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
            o[#o + 1] = t
        end
    end
    function o:SetAlpha(a) for i = 1, #self do self[i]:SetAlpha(a) end end
    function o:SetShown(on) for i = 1, #self do self[i]:SetShown(on) end end
    return o
end

--- The ornamental divider (line with a centre diamond).
function O.Divider(parent, width)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(O.Tex("divider"))
    t:SetSize(width or 240, 12)
    return t
end

--- A soft additive glow.
function O.Glow(parent, size, color, layer, sublevel)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 1)
    t:SetTexture(O.Tex("glow"))
    t:SetBlendMode("ADD")
    t:SetSize(size or 64, size or 64)
    local c = color or O.GOLD
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    return t
end

-- ---------------------------------------------------------------------
-- Socket: a round icon in a gold ring
-- ---------------------------------------------------------------------
function O.Socket(parent, size)
    size = size or 40
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    icon:SetSize(size * 0.80, size * 0.80)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = f:CreateMaskTexture()
    mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local ring = f:CreateTexture(nil, "OVERLAY", nil, 2)
    ring:SetAllPoints()
    ring:SetTexture(O.Tex("socket"))
    f.icon, f.ring = icon, ring
    function f:SetIcon(path) self.icon:SetTexture(path or "Interface\\Icons\\INV_Misc_QuestionMark") end
    function f:SetDim(dim)
        self.icon:SetDesaturated(dim and true or false)
        self.icon:SetAlpha(dim and 0.55 or 1)
        self.ring:SetVertexColor(dim and 0.62 or 1, dim and 0.58 or 1, dim and 0.52 or 1)
    end
    return f
end

-- ---------------------------------------------------------------------
-- Seal: the switch of every element
-- ---------------------------------------------------------------------
-- Off: a dark bronze socket, the rune faintly carved. On: the rune lit
-- in gold with a glow; switching on stamps it (it drops in and a ring of
-- light spreads), switching off lets the light go out.
function O.Seal(parent, size, onToggle)
    size = size or 34
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b:RegisterForClicks("LeftButtonUp")
    local glow = O.Glow(b, size * 1.9, O.GOLD, "BACKGROUND", 1)
    glow:SetPoint("CENTER")
    local ring = b:CreateTexture(nil, "ARTWORK", nil, 1)
    ring:SetAllPoints()
    ring:SetTexture(O.Tex("seal_ring"))
    local rune = b:CreateTexture(nil, "ARTWORK", nil, 3)
    rune:SetPoint("CENTER")
    rune:SetSize(size * 0.86, size * 0.86)
    rune:SetTexture(O.Tex("seal_rune"))
    local wave = b:CreateTexture(nil, "OVERLAY", nil, 4)
    wave:SetTexture(O.Tex("glow"))
    wave:SetBlendMode("ADD")
    wave:SetPoint("CENTER")
    wave:SetSize(size * 2.2, size * 2.2)
    wave:SetVertexColor(O.GOLD[1], O.GOLD[2], O.GOLD[3], 1)
    wave:SetAlpha(0)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetTexture(O.Tex("glow"))
    hover:SetBlendMode("ADD")
    hover:SetPoint("CENTER")
    hover:SetSize(size * 1.3, size * 1.3)
    hover:SetVertexColor(1, 0.9, 0.6, 0.35)

    -- stamp: the rune drops in, a ring of light spreads
    local stamp = rune:CreateAnimationGroup()
    local sc = stamp:CreateAnimation("Scale")
    sc:SetScaleFrom(1.7, 1.7); sc:SetScaleTo(1, 1); sc:SetDuration(0.22); sc:SetSmoothing("IN")
    local fa = stamp:CreateAnimation("Alpha")
    fa:SetFromAlpha(0); fa:SetToAlpha(1); fa:SetDuration(0.16)
    local burst = wave:CreateAnimationGroup()
    local ws = burst:CreateAnimation("Scale")
    ws:SetScaleFrom(0.4, 0.4); ws:SetScaleTo(1.25, 1.25); ws:SetDuration(0.45); ws:SetStartDelay(0.16); ws:SetSmoothing("OUT")
    local wa1 = burst:CreateAnimation("Alpha")
    wa1:SetFromAlpha(0); wa1:SetToAlpha(0.9); wa1:SetDuration(0.08); wa1:SetStartDelay(0.16)
    local wa2 = burst:CreateAnimation("Alpha")
    wa2:SetFromAlpha(0.9); wa2:SetToAlpha(0); wa2:SetDuration(0.4); wa2:SetStartDelay(0.24)
    burst:SetScript("OnFinished", function() wave:SetAlpha(0) end)
    -- lit seals breathe softly
    local breathe = glow:CreateAnimationGroup()
    breathe:SetLooping("BOUNCE")
    local br = breathe:CreateAnimation("Alpha")
    br:SetFromAlpha(0.35); br:SetToAlpha(0.7); br:SetDuration(1.6); br:SetSmoothing("IN_OUT")

    b.on = false
    function b:SetOn(on, animate)
        on = on and true or false
        self.on = on
        if on then
            rune:SetVertexColor(1, 0.86, 0.45, 1)
            ring:SetVertexColor(1, 1, 1, 1)
            glow:Show()
            if Animated() then
                if animate then stamp:Stop(); stamp:Play(); burst:Stop(); burst:Play() end
                if not breathe:IsPlaying() then breathe:Play() end
            else
                breathe:Stop(); glow:SetAlpha(0.55)
            end
        else
            stamp:Stop(); burst:Stop(); breathe:Stop()
            wave:SetAlpha(0)
            glow:Hide()
            rune:SetAlpha(1)
            rune:SetVertexColor(0.36, 0.30, 0.22, 1)
            ring:SetVertexColor(0.75, 0.72, 0.66, 1)
        end
    end
    function b:SetLocked(locked)
        self.locked = locked
        self:SetAlpha(locked and 0.45 or 1)
    end
    b:SetScript("OnClick", function(self)
        if self.locked then return end
        local want = not self.on
        local ok = true
        if onToggle then ok = onToggle(want, self) ~= false end
        if ok then
            self:SetOn(want, true)
            if PlaySound and SOUNDKIT then
                PlaySound(want and (SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856) or (SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or 857))
            end
        end
    end)
    b:SetOn(false)
    return b
end

-- ---------------------------------------------------------------------
-- Embers: little sparks rising (Campfire, Home)
-- ---------------------------------------------------------------------
local EMBER = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Animation\\Ember.tga"

function O.Embers(parent, count, width, height, color)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width or 200, height or 200)
    local c = color or { 1, 0.62, 0.22 }
    f.sparks = {}
    for i = 1, count or 18 do
        local t = f:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetTexture(EMBER)
        t:SetBlendMode("ADD")
        t:SetVertexColor(c[1], c[2], c[3], 1)
        local s = { tex = t, t = math.random() * 3 }
        f.sparks[i] = s
    end
    local function Reset(s)
        s.x = (math.random() - 0.5) * (f:GetWidth() * 0.45)
        s.drift = (math.random() - 0.5) * 30
        s.speed = 30 + math.random() * 55
        s.life = 1.8 + math.random() * 2.2
        s.size = 3 + math.random() * 6
        s.t = 0
    end
    for _, s in ipairs(f.sparks) do Reset(s); s.t = math.random() * s.life end
    f:SetScript("OnUpdate", function(self, el)
        if not Animated() then
            for _, s in ipairs(self.sparks) do s.tex:Hide() end
            return
        end
        local h = self:GetHeight()
        for _, s in ipairs(self.sparks) do
            s.t = s.t + el
            if s.t >= s.life then Reset(s) end
            local p = s.t / s.life
            local y = p * h * (s.speed / 60)
            local x = s.x + s.drift * p + math.sin((s.t + s.x) * 3) * 4
            s.tex:ClearAllPoints()
            s.tex:SetPoint("CENTER", self, "BOTTOM", x, y)
            local sz = s.size * (1 - p * 0.6)
            s.tex:SetSize(sz, sz)
            s.tex:SetAlpha((p < 0.15 and p / 0.15 or 1) * (1 - p))
            s.tex:Show()
        end
    end)
    return f
end

-- ---------------------------------------------------------------------
-- On-screen highlight: gold brackets around the real element
-- ---------------------------------------------------------------------
-- Shown while a card is hovered: the player sees at once what the switch
-- changes. Brackets breathe; a label names the element.
local hl
local function EnsureHighlight()
    if hl then return hl end
    local f = CreateFrame("Frame", "TomoModGrimoireHighlight", UIParent)
    f:SetFrameStrata("TOOLTIP")
    f:Hide()
    local fill = f:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(O.GOLD[1], O.GOLD[2], O.GOLD[3], 0.10)
    f.fill = fill
    local coords = {
        TOPLEFT = { 0, 1, 0, 1 }, TOPRIGHT = { 1, 0, 0, 1 },
        BOTTOMLEFT = { 0, 1, 1, 0 }, BOTTOMRIGHT = { 1, 0, 1, 0 },
    }
    f.br = {}
    for point, tc in pairs(coords) do
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetTexture(O.Tex("bracket"))
        t:SetSize(20, 20)
        t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        t:SetVertexColor(1, 0.84, 0.35, 1)
        t._point = point
        f.br[#f.br + 1] = t
    end
    local label = f:CreateFontString(nil, "OVERLAY")
    label:SetFont(O.TITLE_FONT, 13, "OUTLINE")
    label:SetTextColor(1, 0.84, 0.35, 1)
    label:SetPoint("BOTTOM", f, "TOP", 0, 8)
    f.label = label
    f:SetScript("OnUpdate", function(self)
        local e = GetTime() - (self.t0 or 0)
        local o = Animated() and (3 + 2 * math.sin(e * 5)) or 3
        for _, t in ipairs(self.br) do
            local p = t._point
            t:ClearAllPoints()
            t:SetPoint(p, self, p, p:find("LEFT") and -o or o, p:find("TOP") and o or -o)
        end
        self.fill:SetAlpha(Animated() and (0.07 + 0.05 * math.sin(e * 5)) or 0.1)
    end)
    hl = f
    return f
end

local function Resolve(target)
    if type(target) == "function" then
        local ok, f = pcall(target)
        return ok and f or nil
    elseif type(target) == "string" then
        return _G[target]
    end
    return target
end

--- Returns true when the element is on screen and lit.
function O.Highlight(target, text)
    local frame = Resolve(target)
    if not (frame and frame.IsVisible and frame:IsVisible()) then
        O.ClearHighlight()
        return false
    end
    local ok, w = pcall(frame.GetWidth, frame)
    if not ok or type(w) ~= "number" or (issecretvalue and issecretvalue(w)) or w <= 1 then
        O.ClearHighlight()
        return false
    end
    local f = EnsureHighlight()
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 2)
    f:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)
    f.label:SetText(text or "")
    f.t0 = GetTime()
    f:Show()
    return true
end

function O.ClearHighlight()
    if hl then hl:Hide() end
end
