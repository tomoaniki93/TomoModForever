-- =====================================================================
-- Core/Theme.lua -- the TomoModForever 2.0 design system
-- ---------------------------------------------------------------------
-- One source for every colour, font, icon and building block of the
-- shell (settings window, edit mode, installer, popups). Before 2.0 each
-- window carried its own copy of the palette and its own way of drawing
-- a border; they drifted apart. Everything now asks this file.
--
-- Look: flat surfaces with 1-pixel borders (pixel perfect at any UI
-- scale), warm near-black backgrounds, WoW: Forever's antique gold as the
-- single accent, off-white text. Square corners, generous spacing, one
-- typeface (Poppins) in three weights.
--
-- Public table: TomoModForever.Theme, also TomoMod_Theme for the
-- LoadOnDemand options addon.
-- =====================================================================

local TMF = _G.TomoModForever
local Theme = TMF.Theme or {}
TMF.Theme = Theme
_G.TomoMod_Theme = Theme

local ROOT = "Interface\\AddOns\\TomoModForever\\Assets\\"
Theme.FONT      = ROOT .. "Fonts\\Poppins-Medium.ttf"
Theme.FONT_SEMI = ROOT .. "Fonts\\Poppins-SemiBold.ttf"
Theme.FONT_BOLD = ROOT .. "Fonts\\Poppins-Bold.ttf"
Theme.WHITE     = "Interface\\Buttons\\WHITE8x8"
Theme.LOGO      = ROOT .. "Textures\\Logo64.tga"
Theme.LOGO_BIG  = ROOT .. "Textures\\Logo.tga"
Theme.SHADOW    = ROOT .. "Textures\\Codex\\shadow.tga"

function Theme.Icon(name)
    return ROOT .. "Textures\\UI\\" .. name .. ".tga"
end

-- ---------------------------------------------------------------------
-- Palette
-- ---------------------------------------------------------------------
local U = _G.TomoMod_Utils or {}
local BRAND = U.BRAND or { 0.788, 0.635, 0.322 }

Theme.C = {
    -- surfaces, darkest to lightest
    bg        = { 0.047, 0.043, 0.039, 0.97 },
    panel     = { 0.066, 0.060, 0.054, 1 },
    surface   = { 0.086, 0.079, 0.070, 1 },
    control   = { 0.118, 0.107, 0.094, 1 },
    hover     = { 0.155, 0.141, 0.122, 1 },
    border    = { 0.205, 0.184, 0.153, 1 },
    borderHi  = { 0.340, 0.298, 0.232, 1 },
    -- brand
    accent    = { BRAND[1], BRAND[2], BRAND[3], 1 },
    accentHi  = { 0.902, 0.776, 0.475, 1 },
    accentLo  = { 0.545, 0.420, 0.247, 1 },
    title     = { 1.000, 0.820, 0.000, 1 },
    -- text
    text      = { 0.949, 0.922, 0.859, 1 },
    textDim   = { 0.700, 0.665, 0.600, 1 },
    textFaint = { 0.500, 0.474, 0.430, 1 },
    onAccent  = { 0.090, 0.075, 0.055, 1 },
    -- meaning
    good      = { 0.420, 0.800, 0.500, 1 },
    warn      = { 0.960, 0.660, 0.260, 1 },
    bad       = { 0.910, 0.340, 0.300, 1 },
    info      = { 0.400, 0.680, 0.940, 1 },
    shadow    = { 0, 0, 0, 0.55 },
}

-- Families of elements. The edit mode tints its movers with them and the
-- settings window its section icons, so a colour means the same thing in
-- both places.
Theme.GROUP = {
    frames    = { BRAND[1], BRAND[2], BRAND[3] },
    group     = { 0.420, 0.800, 0.500 },
    combat    = { 0.920, 0.450, 0.340 },
    interface = { 0.400, 0.680, 0.940 },
    adventure = { 0.700, 0.560, 0.920 },
    misc      = { 0.640, 0.615, 0.570 },
}

function Theme.GroupColor(key)
    return Theme.GROUP[key or "misc"] or Theme.GROUP.misc
end

-- ---------------------------------------------------------------------
-- Colour helpers
-- ---------------------------------------------------------------------
function Theme.SetColor(obj, c, alpha)
    if not (obj and c) then return end
    local a = alpha or c[4] or 1
    if obj.SetColorTexture and obj.GetObjectType and obj:GetObjectType() == "Texture" and not obj._tmfIcon then
        obj:SetColorTexture(c[1], c[2], c[3], a)
    elseif obj.SetVertexColor and obj._tmfIcon then
        obj:SetVertexColor(c[1], c[2], c[3], a)
    elseif obj.SetTextColor then
        obj:SetTextColor(c[1], c[2], c[3], a)
    elseif obj.SetVertexColor then
        obj:SetVertexColor(c[1], c[2], c[3], a)
    end
end

function Theme.Hex(c)
    local function b(x) return math.floor(math.max(0, math.min(1, x or 0)) * 255 + 0.5) end
    return string.format("ff%02x%02x%02x", b(c[1]), b(c[2]), b(c[3]))
end

function Theme.Colorize(text, c)
    return "|c" .. Theme.Hex(c) .. tostring(text) .. "|r"
end

function Theme.Mix(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, (a[4] or 1) + ((b[4] or 1) - (a[4] or 1)) * t }
end

-- ---------------------------------------------------------------------
-- Pixel perfection
-- ---------------------------------------------------------------------
-- One physical pixel, in the coordinate units of `region`. Borders are
-- this thick, so they stay exactly one pixel at any UI scale and any
-- window scale. Recomputed on scale changes (Theme.RefreshPixels).
function Theme.Px(region)
    local factor
    if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
        factor = PixelUtil.GetPixelToUIUnitFactor()
    elseif GetPhysicalScreenSize then
        local _, h = GetPhysicalScreenSize()
        factor = (h and h > 0) and (768 / h) or 1
    else
        factor = 1
    end
    local scale = 1
    if region and region.GetEffectiveScale then
        scale = region:GetEffectiveScale() or 1
    elseif UIParent and UIParent.GetEffectiveScale then
        scale = UIParent:GetEffectiveScale() or 1
    end
    if scale <= 0 then scale = 1 end
    return factor / scale
end

local borders = setmetatable({}, { __mode = "k" })

local BorderMethods = {}
BorderMethods.__index = BorderMethods

function BorderMethods:SetColor(c, alpha)
    for i = 1, 4 do Theme.SetColor(self[i], c, alpha) end
    self.color, self.alpha = c, alpha
end

function BorderMethods:SetShown(on)
    for i = 1, 4 do self[i]:SetShown(on) end
end

function BorderMethods:SetThickness(n)
    self.mult = n or 1
    self:Refresh()
end

function BorderMethods:Refresh()
    local px = Theme.Px(self.owner) * (self.mult or 1)
    self[1]:SetHeight(px)
    self[2]:SetHeight(px)
    self[3]:SetWidth(px)
    self[4]:SetWidth(px)
    -- Left and right stop short of the top and bottom lines so a
    -- translucent border does not double up in the corners.
    self[3]:SetPoint("TOPLEFT", self.owner, "TOPLEFT", 0, -px)
    self[3]:SetPoint("BOTTOMLEFT", self.owner, "BOTTOMLEFT", 0, px)
    self[4]:SetPoint("TOPRIGHT", self.owner, "TOPRIGHT", 0, -px)
    self[4]:SetPoint("BOTTOMRIGHT", self.owner, "BOTTOMRIGHT", 0, px)
end

--- Four textures drawn exactly one physical pixel thick.
function Theme.Border(frame, c, alpha, layer, sublevel)
    local b = setmetatable({ owner = frame, mult = 1 }, BorderMethods)
    layer = layer or "BORDER"
    for i = 1, 4 do
        local t = frame:CreateTexture(nil, layer, nil, sublevel or 7)
        t:SetTexture(Theme.WHITE)
        b[i] = t
    end
    b[1]:SetPoint("TOPLEFT"); b[1]:SetPoint("TOPRIGHT")
    b[2]:SetPoint("BOTTOMLEFT"); b[2]:SetPoint("BOTTOMRIGHT")
    b:Refresh()
    b:SetColor(c or Theme.C.border, alpha)
    borders[b] = true
    return b
end

function Theme.RefreshPixels()
    for b in pairs(borders) do
        if b.owner then pcall(b.Refresh, b) end
    end
end

TMF.On("UI_SCALE_CHANGED", function() C_Timer.After(0, Theme.RefreshPixels) end)
TMF.On("DISPLAY_SIZE_CHANGED", function() C_Timer.After(0, Theme.RefreshPixels) end)

-- ---------------------------------------------------------------------
-- Surfaces
-- ---------------------------------------------------------------------
function Theme.Fill(frame, c, layer, sublevel, alpha)
    local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or -8)
    t:SetAllPoints(frame)
    t:SetTexture(Theme.WHITE)
    Theme.SetColor(t, c or Theme.C.surface, alpha)
    return t
end

--- Background plus pixel border. Returns fill, border; also stored on the
--- frame as _tmfFill / _tmfBorder so restyling code can find them.
function Theme.Panel(frame, bg, border, bgAlpha, borderAlpha)
    local fill = Theme.Fill(frame, bg or Theme.C.surface, "BACKGROUND", -8, bgAlpha)
    local edge = Theme.Border(frame, border or Theme.C.border, borderAlpha)
    frame._tmfFill, frame._tmfBorder = fill, edge
    return fill, edge
end

--- Soft drop shadow around a window.
function Theme.Shadow(frame, size, alpha)
    size = size or 14
    local s = CreateFrame("Frame", nil, frame)
    s:SetPoint("TOPLEFT", -size, size)
    s:SetPoint("BOTTOMRIGHT", size, -size)
    s:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    local t = s:CreateTexture(nil, "BACKGROUND", nil, -8)
    t:SetAllPoints()
    t:SetTexture(Theme.SHADOW)
    t:SetVertexColor(0, 0, 0, alpha or 0.85)
    frame._tmfShadow = s
    return s
end

function Theme.Divider(parent, vertical, c, alpha)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(Theme.WHITE)
    Theme.SetColor(t, c or Theme.C.border, alpha)
    local px = Theme.Px(parent)
    if vertical then t:SetWidth(px) else t:SetHeight(px) end
    return t
end

-- ---------------------------------------------------------------------
-- Text
-- ---------------------------------------------------------------------
local WEIGHT = { regular = "FONT", semi = "FONT_SEMI", bold = "FONT_BOLD" }

function Theme.Text(parent, size, weight, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(Theme[WEIGHT[weight or "regular"] or "FONT"], size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.65)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("MIDDLE")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    Theme.SetColor(fs, color or Theme.C.text)
    return fs
end

function Theme.SetFont(fs, size, weight)
    fs:SetFont(Theme[WEIGHT[weight or "regular"] or "FONT"], size or 11, "")
end

-- ---------------------------------------------------------------------
-- Icons
-- ---------------------------------------------------------------------
function Theme.IconTexture(parent, name, size, color, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t._tmfIcon = true
    t:SetSize(size or 16, size or 16)
    t:SetTexture(name and (name:find("\\", 1, true) and name or Theme.Icon(name)) or nil)
    Theme.SetColor(t, color or Theme.C.text)
    return t
end

-- ---------------------------------------------------------------------
-- Tooltip
-- ---------------------------------------------------------------------
function Theme.Tooltip(owner, title, body, anchor)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    if title and title ~= "" then
        local c = Theme.C.accentHi
        GameTooltip:SetText(title, c[1], c[2], c[3], 1, true)
    end
    if body and body ~= "" then
        local c = Theme.C.text
        if title and title ~= "" then
            GameTooltip:AddLine(body, c[1], c[2], c[3], true)
        else
            GameTooltip:SetText(body, c[1], c[2], c[3], 1, true)
        end
    end
    GameTooltip:Show()
end

function Theme.AttachTooltip(frame, title, body, anchor)
    frame._tmfTipTitle, frame._tmfTipBody = title, body
    frame:HookScript("OnEnter", function(self)
        local t, b = self._tmfTipTitle, self._tmfTipBody
        if type(t) == "function" then t = t(self) end
        if type(b) == "function" then b = b(self) end
        if (t and t ~= "") or (b and b ~= "") then Theme.Tooltip(self, t, b, anchor) end
    end)
    frame:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- ---------------------------------------------------------------------
-- Motion
-- ---------------------------------------------------------------------
-- Every animation of the shell asks here first: the global level
-- (Home > Animations) and the window's own switch both apply.
function Theme.Animated()
    if U.AnimAny and not U.AnimAny() then return false end
    local gui = TMF.GuiDB and TMF.GuiDB() or {}
    return gui.animations ~= false
end

local tweens = {}
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self)
    local now = GetTime()
    local any = false
    for key, tw in pairs(tweens) do
        local t = (now - tw.t0) / tw.dur
        if t >= 1 then
            tweens[key] = nil
            pcall(tw.step, 1)
            if tw.done then pcall(tw.done) end
        else
            any = true
            -- ease out cubic
            local e = 1 - (1 - t) ^ 3
            pcall(tw.step, e)
        end
    end
    if not any and not next(tweens) then self:Hide() end
end)

--- step(e) receives 0..1 eased progress. A new tween with the same key
--- replaces the running one (hovering in and out quickly never stacks).
function Theme.Tween(key, duration, step, done)
    if not Theme.Animated() or not duration or duration <= 0 then
        pcall(step, 1)
        if done then pcall(done) end
        tweens[key] = nil
        return
    end
    tweens[key] = { t0 = GetTime(), dur = duration, step = step, done = done }
    driver:Show()
end

function Theme.StopTween(key) tweens[key] = nil end

function Theme.FadeTo(frame, to, duration, done)
    local from = frame:GetAlpha() or 1
    Theme.Tween(frame, duration or 0.15, function(e)
        frame:SetAlpha(from + (to - from) * e)
    end, done)
end

function Theme.FadeIn(frame, duration)
    frame:SetAlpha(Theme.Animated() and 0 or 1)
    frame:Show()
    Theme.FadeTo(frame, 1, duration or 0.16)
end

function Theme.FadeOut(frame, duration, hide)
    Theme.FadeTo(frame, 0, duration or 0.12, function()
        if hide ~= false then frame:Hide() end
        frame:SetAlpha(1)
    end)
end

-- ---------------------------------------------------------------------
-- Buttons
-- ---------------------------------------------------------------------
-- kind: "primary" (gold), "secondary" (outlined), "ghost" (text only),
-- "danger" (red). Optional icon on the left. Width follows the text
-- when none is given.
local KINDS = {
    primary   = { fill = "accent",  fillA = 1,    edge = "accent",   text = "onAccent", hover = "accentHi" },
    secondary = { fill = "control", fillA = 1,    edge = "border",   text = "text",     hover = "hover" },
    ghost     = { fill = "hover",   fillA = 0,    edge = nil,        text = "textDim",  hover = "hover" },
    danger    = { fill = "bad",     fillA = 0.16, edge = "bad",      text = "bad",      hover = "bad" },
}

local function PaintButton(b)
    local C = Theme.C
    local k = KINDS[b._kind] or KINDS.secondary
    local enabled = b._enabled ~= false
    local over = enabled and b._over
    local down = enabled and b._down
    local fillC = C[k.fill]
    local fillA = k.fillA
    if over then
        if b._kind == "ghost" then fillA = 0.85
        elseif b._kind == "danger" then fillA = 0.30
        else fillC = C[k.hover] end
    end
    if down and b._kind ~= "ghost" then fillC = Theme.Mix(fillC, { 0, 0, 0, 1 }, 0.18) end
    if b._active then
        fillC, fillA = C.accent, (b._kind == "primary") and 1 or 0.18
    end
    if not enabled then fillC, fillA = C.control, (b._kind == "ghost") and 0 or 0.6 end
    Theme.SetColor(b._fill, fillC, fillA)
    if b._edge then
        local ec = k.edge and C[k.edge] or C.border
        if b._active then ec = C.accent end
        if over and b._kind == "secondary" then ec = C.borderHi end
        if not enabled then ec = C.border end
        b._edge:SetColor(ec, (k.edge or b._active) and 1 or 0)
    end
    local tc = C[k.text]
    if b._kind == "ghost" and (over or b._active) then tc = C.text end
    if b._active and b._kind ~= "primary" then tc = C.accentHi end
    if not enabled then tc = C.textFaint end
    if b._label then Theme.SetColor(b._label, tc) end
    if b._icon then Theme.SetColor(b._icon, tc) end
end

local function LayoutButton(b)
    local w = b._fixedW
    local pad = b._pad or 12
    local iconW = b._icon and b._icon:IsShown() and ((b._iconSize or 14) + ((b._label and b._label:GetText() ~= "") and 6 or 0)) or 0
    local textW = 0
    if b._label and b._label:GetText() and b._label:GetText() ~= "" then
        textW = math.ceil(b._label:GetStringWidth() or 0)
    end
    if not w then
        w = pad * 2 + iconW + textW
        b:SetWidth(math.max(w, b._minW or 0))
    end
    local total = iconW + textW
    local x = -total / 2
    if b._icon and b._icon:IsShown() then
        b._icon:ClearAllPoints()
        b._icon:SetPoint("LEFT", b, "CENTER", x, 0)
        x = x + iconW
    end
    if b._label then
        b._label:ClearAllPoints()
        b._label:SetPoint("LEFT", b, "CENTER", x, 0)
    end
end

function Theme.Button(parent, text, kind, width, height, onClick, template)
    local b = CreateFrame("Button", nil, parent, template)
    b:SetHeight(height or 26)
    b._kind = kind or "secondary"
    b._fixedW = width
    if width then b:SetWidth(width) end
    b._fill = Theme.Fill(b, Theme.C.control, "BACKGROUND", -6)
    if b._kind ~= "ghost" then
        b._edge = Theme.Border(b, Theme.C.border)
    end
    b._label = Theme.Text(b, 11, "semi")
    b._label:SetText(text or "")

    function b:SetText(t)
        self._label:SetText(t or "")
        LayoutButton(self)
    end
    function b:GetText() return self._label:GetText() end
    function b:SetIcon(name, size)
        if not name then
            if self._icon then self._icon:Hide() end
        else
            if not self._icon then
                self._icon = Theme.IconTexture(self, name, size or 14)
            else
                self._icon:SetTexture(name:find("\\", 1, true) and name or Theme.Icon(name))
                self._icon:Show()
            end
            self._iconSize = size or 14
            self._icon:SetSize(self._iconSize, self._iconSize)
        end
        LayoutButton(self)
        PaintButton(self)
    end
    function b:SetKind(k) self._kind = k; PaintButton(self) end
    function b:SetEnabledState(on)
        self._enabled = on and true or false
        if on then self:Enable() else self:Disable() end
        PaintButton(self)
    end
    function b:SetActive(on) self._active = on and true or false; PaintButton(self) end
    function b:Repaint() PaintButton(self) end

    b:SetScript("OnEnter", function(self) self._over = true; PaintButton(self) end)
    b:SetScript("OnLeave", function(self) self._over = false; self._down = false; PaintButton(self) end)
    b:SetScript("OnMouseDown", function(self) self._down = true; PaintButton(self) end)
    b:SetScript("OnMouseUp", function(self) self._down = false; PaintButton(self) end)
    if onClick then
        b:SetScript("OnClick", function(self, button)
            if PlaySound and SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON then
                PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
            end
            onClick(self, button)
        end)
    end
    LayoutButton(b)
    PaintButton(b)
    return b
end

--- Square button holding one icon. Ghost style unless told otherwise.
function Theme.IconButton(parent, icon, size, onClick, tipTitle, tipBody, kind)
    local b = Theme.Button(parent, "", kind or "ghost", size or 24, size or 24, onClick)
    b:SetIcon(icon, math.floor((size or 24) * 0.58 + 0.5))
    if tipTitle or tipBody then Theme.AttachTooltip(b, tipTitle, tipBody, "ANCHOR_BOTTOM") end
    return b
end

-- ---------------------------------------------------------------------
-- Small pieces
-- ---------------------------------------------------------------------
--- A rounded-looking pill with a short label ("Expert", "Nouveau"...).
function Theme.Badge(parent, text, c)
    c = c or Theme.C.accent
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(16)
    local fill = Theme.Fill(f, c, "BACKGROUND", -6, 0.16)
    local edge = Theme.Border(f, c, 0.55)
    local t = Theme.Text(f, 9, "semi", c)
    t:SetPoint("CENTER", 0, 0)
    t:SetText(string.upper(text or ""))
    f:SetWidth(math.ceil(t:GetStringWidth() or 20) + 12)
    f.label, f.fill, f.edge = t, fill, edge
    function f:SetBadge(txt, col)
        col = col or c
        self.label:SetText(string.upper(txt or ""))
        Theme.SetColor(self.label, col)
        Theme.SetColor(self.fill, col, 0.16)
        self.edge:SetColor(col, 0.55)
        self:SetWidth(math.ceil(self.label:GetStringWidth() or 20) + 12)
    end
    return f
end

--- A window frame: background, border, shadow, optional title bar that
--- drags it. Escape closes it through TomoMod_Utils.CloseOnEscape (never
--- UISpecialFrames, see Core/Utils.lua for the taint story).
function Theme.Window(name, parent, w, h, opts)
    opts = opts or {}
    local f = CreateFrame("Frame", name, parent or UIParent)
    f:SetSize(w or 600, h or 400)
    f:SetFrameStrata(opts.strata or "DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    Theme.Panel(f, Theme.C.bg, Theme.C.border)
    if opts.shadow ~= false then Theme.Shadow(f, 18) end
    if opts.movable ~= false then
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function(self) self:StartMoving() end)
        f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    end
    if opts.escape ~= false and U.CloseOnEscape then
        U.CloseOnEscape(f, opts.onEscape)
    end
    return f
end
