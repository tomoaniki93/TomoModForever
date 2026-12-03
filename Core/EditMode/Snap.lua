-- =====================================================================
-- Core/EditMode/Snap.lua -- magnetic snapping, alignment guides, grid
-- ---------------------------------------------------------------------
-- While a mover is dragged, its left edge, centre and right edge are
-- compared with:
--   * the screen edges and the screen centre
--   * the edges and centre of every other visible mover
--   * the grid lines, when the grid is on
-- The nearest candidate within the threshold wins, separately on each
-- axis, and a guide line shows what it aligned with. Holding Shift
-- drags freely; holding Ctrl locks the dominant axis.
-- =====================================================================

local TMF = _G.TomoModForever
local Theme = TMF.Theme
local EM = TMF.EditMode

local Snap = EM.Snap or {}
EM.Snap = Snap

local abs, floor, min, max = math.abs, math.floor, math.min, math.max

-- ---------------------------------------------------------------------
-- Math (pure: no frame is touched, the headless tests drive it)
-- ---------------------------------------------------------------------
-- rects: list of { l, b, w, h } of the other movers.
-- Returns the adjusted left, bottom and two guide descriptions (or nil).
function Snap.Compute(l, b, w, h, rects, opts)
    opts = opts or {}
    local thr = opts.threshold or 8
    local sw, sh = opts.screenW or 1920, opts.screenH or 1080
    local bestX, bestY

    local function TryX(selfOffset, target, guide)
        local d = target - (l + selfOffset)
        if abs(d) <= thr and (not bestX or abs(d) < abs(bestX.d)) then
            bestX = { d = d, at = target, guide = guide }
        end
    end
    local function TryY(selfOffset, target, guide)
        local d = target - (b + selfOffset)
        if abs(d) <= thr and (not bestY or abs(d) < abs(bestY.d)) then
            bestY = { d = d, at = target, guide = guide }
        end
    end

    if opts.screen ~= false then
        TryX(0, 0, { kind = "edge" })
        TryX(w, sw, { kind = "edge" })
        TryX(w / 2, sw / 2, { kind = "center" })
        TryY(0, 0, { kind = "edge" })
        TryY(h, sh, { kind = "edge" })
        TryY(h / 2, sh / 2, { kind = "center" })
    end

    if opts.elements ~= false and rects then
        for i = 1, #rects do
            local r = rects[i]
            local ol, ob, ow, oh = r[1], r[2], r[3], r[4]
            local g = { kind = "element", rect = r }
            -- left/right edges against left/right edges (aligned or touching)
            TryX(0, ol, g)
            TryX(0, ol + ow, g)
            TryX(w, ol, g)
            TryX(w, ol + ow, g)
            TryX(w / 2, ol + ow / 2, g)
            TryY(0, ob, g)
            TryY(0, ob + oh, g)
            TryY(h, ob, g)
            TryY(h, ob + oh, g)
            TryY(h / 2, ob + oh / 2, g)
        end
    end

    if opts.grid and opts.gridSize and opts.gridSize >= 4 then
        local gs = opts.gridSize
        local cx, cy = sw / 2, sh / 2
        local function Nearest(v, origin)
            return origin + floor((v - origin) / gs + 0.5) * gs
        end
        local gridGuide = { kind = "grid" }
        TryX(0, Nearest(l, cx), gridGuide)
        TryX(w, Nearest(l + w, cx), gridGuide)
        TryY(0, Nearest(b, cy), gridGuide)
        TryY(h, Nearest(b + h, cy), gridGuide)
    end

    local nl = l + (bestX and bestX.d or 0)
    local nb = b + (bestY and bestY.d or 0)
    return nl, nb, bestX, bestY
end

-- ---------------------------------------------------------------------
-- Guides
-- ---------------------------------------------------------------------
local guideV, guideH

local function EnsureGuides()
    if guideV then return end
    local root = EM.guideLayer
    local function Line()
        local t = root:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(Theme.WHITE)
        t:Hide()
        return t
    end
    guideV, guideH = Line(), Line()
end

local function GuideColor(kind)
    if kind == "center" then return Theme.C.info end
    if kind == "grid" then return Theme.C.textDim end
    return Theme.C.accentHi
end

--- gx / gy: the result entries returned by Compute (or nil to hide).
--- rect: the dragged mover's new rect, for the extent of the line.
function Snap.ShowGuides(gx, gy, l, b, w, h)
    if not EM.guideLayer then return end
    EnsureGuides()
    local px = Theme.Px(EM.guideLayer)
    local sw, sh = EM.ScreenSize()

    if gx and gx.guide and gx.guide.kind ~= "edge" then
        local g = gx.guide
        local y1, y2 = 0, sh
        if g.kind == "element" and g.rect then
            local r = g.rect
            y1 = min(b, r[2]) - 10
            y2 = max(b + h, r[2] + r[4]) + 10
        end
        guideV:ClearAllPoints()
        guideV:SetPoint("BOTTOMLEFT", EM.guideLayer, "BOTTOMLEFT", gx.at - px / 2, y1)
        guideV:SetSize(px, max(1, y2 - y1))
        Theme.SetColor(guideV, GuideColor(g.kind), 0.95)
        guideV:Show()
    else
        guideV:Hide()
    end

    if gy and gy.guide and gy.guide.kind ~= "edge" then
        local g = gy.guide
        local x1, x2 = 0, sw
        if g.kind == "element" and g.rect then
            local r = g.rect
            x1 = min(l, r[1]) - 10
            x2 = max(l + w, r[1] + r[3]) + 10
        end
        guideH:ClearAllPoints()
        guideH:SetPoint("BOTTOMLEFT", EM.guideLayer, "BOTTOMLEFT", x1, gy.at - px / 2)
        guideH:SetSize(max(1, x2 - x1), px)
        Theme.SetColor(guideH, GuideColor(g.kind), 0.95)
        guideH:Show()
    else
        guideH:Hide()
    end
end

function Snap.HideGuides()
    if guideV then guideV:Hide(); guideH:Hide() end
end

-- ---------------------------------------------------------------------
-- Grid
-- ---------------------------------------------------------------------
local gridLines = {}
local builtFor

function Snap.RefreshGrid()
    local layer = EM.gridLayer
    if not layer then return end
    local on = EM.active and EM.Setting("grid")
    if not on then layer:Hide() return end

    local size = tonumber(EM.Setting("gridSize")) or 32
    if size < 8 then size = 8 end
    local sw, sh = EM.ScreenSize()
    local px = Theme.Px(layer)
    local key = string.format("%d:%d:%d:%.4f", size, floor(sw), floor(sh), px)
    if builtFor ~= key then
        builtFor = key
        for _, t in ipairs(gridLines) do t:Hide() end
        local i = 0
        local function Line(vertical, pos, major, center)
            i = i + 1
            local t = gridLines[i]
            if not t then
                t = layer:CreateTexture(nil, "BACKGROUND", nil, 1)
                t:SetTexture(Theme.WHITE)
                gridLines[i] = t
            end
            t:ClearAllPoints()
            if vertical then
                t:SetPoint("BOTTOMLEFT", layer, "BOTTOMLEFT", pos - px / 2, 0)
                t:SetSize(px, sh)
            else
                t:SetPoint("BOTTOMLEFT", layer, "BOTTOMLEFT", 0, pos - px / 2)
                t:SetSize(sw, px)
            end
            if center then
                Theme.SetColor(t, Theme.C.accent, 0.55)
            elseif major then
                t:SetColorTexture(1, 1, 1, 0.11)
            else
                t:SetColorTexture(1, 1, 1, 0.05)
            end
            t:Show()
        end
        local cx, cy = sw / 2, sh / 2
        local n = 0
        local x = cx
        while x <= sw do
            if n > 0 then Line(true, x, n % 4 == 0) end
            x = x + size; n = n + 1
        end
        n = 1
        x = cx - size
        while x >= 0 do Line(true, x, n % 4 == 0); x = x - size; n = n + 1 end
        n = 0
        local y = cy
        while y <= sh do
            if n > 0 then Line(false, y, n % 4 == 0) end
            y = y + size; n = n + 1
        end
        n = 1
        y = cy - size
        while y >= 0 do Line(false, y, n % 4 == 0); y = y - size; n = n + 1 end
        Line(true, cx, true, true)
        Line(false, cy, true, true)
    end
    layer:Show()
end

function Snap.InvalidateGrid() builtFor = nil end
