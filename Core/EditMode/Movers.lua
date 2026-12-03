-- =====================================================================
-- Core/EditMode/Movers.lua -- the movers, dragging, keyboard, menu
-- ---------------------------------------------------------------------
-- A mover is a box drawn over an element. It follows the element (it is
-- anchored to it), and while it is dragged it is the element that
-- follows the mover. Movers never take part in secure code: they anchor
-- TO the frames, the frames are only ever anchored to UIParent.
--
-- Layers (bottom to top):
--   dim       BACKGROUND   darkens the 3D world, catches clicks (deselect)
--   grid      BACKGROUND   optional alignment grid
--   root      FULLSCREEN   the movers, the guides, the readout
--   toolbar   FULLSCREEN_DIALOG   toolbar, inspector, context menu
-- =====================================================================

local TMF = _G.TomoModForever
local Theme = TMF.Theme
local T = TMF.T
local EM = TMF.EditMode
local Snap = EM.Snap

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

local function Cursor()
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    if not s or s <= 0 then s = 1 end
    return x / s, y / s
end

-- ---------------------------------------------------------------------
-- Root layers
-- ---------------------------------------------------------------------
local built = false

function EM.EnsureUI()
    if built then return end
    built = true

    local dim = CreateFrame("Frame", "TomoModEditModeDim", UIParent)
    dim:SetAllPoints(UIParent)
    dim:SetFrameStrata("BACKGROUND")
    dim:SetFrameLevel(0)
    dim:EnableMouse(true)
    dim.tex = dim:CreateTexture(nil, "BACKGROUND", nil, -8)
    dim.tex:SetAllPoints()
    dim.tex:SetColorTexture(0, 0, 0, 1)
    dim:SetScript("OnMouseDown", function()
        EM.HideMenu()
        EM.Select(nil)
    end)
    dim:Hide()
    EM.dim = dim

    local grid = CreateFrame("Frame", "TomoModEditModeGrid", UIParent)
    grid:SetAllPoints(UIParent)
    grid:SetFrameStrata("BACKGROUND")
    grid:SetFrameLevel(4)
    grid:Hide()
    EM.gridLayer = grid

    local root = CreateFrame("Frame", "TomoModEditModeRoot", UIParent)
    root:SetAllPoints(UIParent)
    root:SetFrameStrata("FULLSCREEN")
    root:SetFrameLevel(10)
    root:Hide()
    EM.root = root

    local guides = CreateFrame("Frame", nil, root)
    guides:SetAllPoints(root)
    guides:SetFrameLevel(400)
    EM.guideLayer = guides

    -- Coordinates shown next to the cursor while dragging.
    local readout = CreateFrame("Frame", nil, root)
    readout:SetFrameLevel(420)
    readout:SetSize(10, 20)
    Theme.Panel(readout, Theme.C.panel, Theme.C.border, 0.95)
    readout.text = Theme.Text(readout, 10, "semi", Theme.C.text)
    readout.text:SetPoint("CENTER")
    readout:Hide()
    EM.readout = readout

    -- Keyboard: arrows nudge, Escape deselects / closes, Ctrl+Z / Ctrl+Y.
    -- Every other key propagates, so the game keeps working. The frame is
    -- only keyboard-enabled while the edit mode is open, and the edit mode
    -- is never open in combat (SetPropagateKeyboardInput is protected).
    local keys = CreateFrame("Frame", "TomoModEditModeKeys", root)
    keys:SetAllPoints(root)
    keys:EnableKeyboard(false)
    keys:SetScript("OnKeyDown", function(self, key)
        if TMF.InCombat() then return end
        local consumed = EM.HandleKey(key)
        self:SetPropagateKeyboardInput(not consumed)
    end)
    EM.keys = keys

    if EM.BuildToolbar then EM.BuildToolbar() end
end

function EM.RefreshVisuals()
    if not built then return end
    if EM.dim then EM.dim.tex:SetAlpha(EM.Setting("dim") or 0.35) end
    Snap.RefreshGrid()
    EM.PaintMovers()
    if EM.UpdateToolbar then EM.UpdateToolbar() end
end

function EM.ShowUI()
    EM.EnsureUI()
    EM.dim.tex:SetAlpha(EM.Setting("dim") or 0.35)
    Theme.FadeIn(EM.dim, 0.2)
    EM.root:Show()
    EM.keys:EnableKeyboard(true)
    Snap.RefreshGrid()
    if EM.ShowToolbar then EM.ShowToolbar() end
end

function EM.HideUI()
    if not built then return end
    EM.HideMenu()
    Snap.HideGuides()
    EM.readout:Hide()
    EM.keys:EnableKeyboard(false)
    EM.root:Hide()
    EM.dim:Hide()
    EM.gridLayer:Hide()
    for _, m in pairs(EM.movers) do m:Hide() end
    if EM.HideToolbar then EM.HideToolbar() end
end

-- ---------------------------------------------------------------------
-- Painting
-- ---------------------------------------------------------------------
local drag   -- the drag in progress

local function PaintMover(m)
    local def = EM.elements[m.key]
    if not def then return end
    local c = Theme.GroupColor(def.group)
    local selected = EM.selected == m.key
    local dragging = drag and drag.m == m
    local over = m._over and not drag

    local fillA = 0.16
    if over then fillA = 0.30 end
    if selected then fillA = 0.24 end
    if dragging then fillA = 0.34 end
    if selected then
        Theme.SetColor(m.fill, Theme.C.accent, fillA)
        m.edge:SetColor(Theme.C.accentHi, 1)
        m.edge:SetThickness(2)
    else
        Theme.SetColor(m.fill, c, fillA)
        if over then
            m.edge:SetColor({ 1, 1, 1 }, 1)
        else
            m.edge:SetColor(c, 0.9)
        end
        m.edge:SetThickness(1)
    end

    -- Label: inside when it fits, above the box otherwise.
    local showLabel = EM.Setting("labels") or selected or over or dragging
    local w, h = m:GetWidth() or 0, m:GetHeight() or 0
    local tw = (m.label:GetStringWidth() or 0) + 12
    m.label:ClearAllPoints()
    if tw <= w and h >= 16 then
        m.label:SetPoint("CENTER", m, "CENTER", 0, 0)
        m.labelBg:Hide()
    else
        m.label:SetPoint("BOTTOM", m, "TOP", 0, 5)
        m.labelBg:ClearAllPoints()
        m.labelBg:SetPoint("TOPLEFT", m.label, "TOPLEFT", -6, 3)
        m.labelBg:SetPoint("BOTTOMRIGHT", m.label, "BOTTOMRIGHT", 6, -3)
        m.labelBg:SetShown(showLabel)
    end
    m.label:SetShown(showLabel)
    Theme.SetColor(m.label, selected and Theme.C.accentHi or Theme.C.text)
end

function EM.PaintMovers()
    for _, m in pairs(EM.movers) do
        if m:IsShown() then PaintMover(m) end
    end
end

-- ---------------------------------------------------------------------
-- Dragging
-- ---------------------------------------------------------------------
local driver = CreateFrame("Frame")
driver:Hide()

local function OtherRects(exceptKey)
    local out = {}
    for key, m in pairs(EM.movers) do
        if key ~= exceptKey and m:IsShown() then
            local l, b = m:GetLeft(), m:GetBottom()
            local w, h = m:GetWidth(), m:GetHeight()
            if l and b and w and h then out[#out + 1] = { l, b, w, h } end
        end
    end
    return out
end

local function UpdateReadout(def, l, b, w, h)
    local r = EM.readout
    local anchor = EM.PinnedAnchor(def) or EM.PickAnchor(l + w / 2, b + h / 2)
    local x, y = EM.OffsetsFor(anchor, l, b, w, h)
    r.text:SetText(string.format("X %d   Y %d", floor(x + 0.5), floor(y + 0.5)))
    r:SetWidth((r.text:GetStringWidth() or 60) + 16)
    r:ClearAllPoints()
    local sw = EM.ScreenSize()
    if b + h + 34 > select(2, EM.ScreenSize()) then
        r:SetPoint("TOP", EM.root, "BOTTOMLEFT", min(max(l + w / 2, 60), sw - 60), b - 6)
    else
        r:SetPoint("BOTTOM", EM.root, "BOTTOMLEFT", min(max(l + w / 2, 60), sw - 60), b + h + 6)
    end
    r:Show()
end

driver:SetScript("OnUpdate", function()
    if not drag then driver:Hide() return end
    if not IsMouseButtonDown("LeftButton") then
        EM.EndDrag(false)
        return
    end
    local cx, cy = Cursor()
    local dx, dy = cx - drag.cx, cy - drag.cy
    if not drag.moved then
        if abs(dx) + abs(dy) < 3 then return end
        drag.moved = true
        PaintMover(drag.m)
        if GameTooltip then GameTooltip:Hide() end
    end
    if IsControlKeyDown() then
        if abs(dx) >= abs(dy) then dy = 0 else dx = 0 end
    end
    local l, b, w, h = drag.l + dx, drag.b + dy, drag.w, drag.h
    local gx, gy
    if EM.Setting("snap") and not IsShiftKeyDown() then
        local sw, sh = EM.ScreenSize()
        l, b, gx, gy = Snap.Compute(l, b, w, h, drag.rects, {
            threshold = tonumber(EM.Setting("threshold")) or 8,
            screenW = sw, screenH = sh,
            screen = EM.Setting("snapScreen"),
            elements = EM.Setting("snapElements"),
            grid = EM.Setting("grid") and EM.Setting("snapGrid"),
            gridSize = tonumber(EM.Setting("gridSize")) or 32,
        })
    end
    local sw, sh = EM.ScreenSize()
    l = min(max(l, 0), max(0, sw - w))
    b = min(max(b, 0), max(0, sh - h))
    drag.nl, drag.nb = l, b
    drag.m:ClearAllPoints()
    drag.m:SetPoint("BOTTOMLEFT", EM.root, "BOTTOMLEFT", l, b)
    Snap.ShowGuides(gx, gy, l, b, w, h)
    UpdateReadout(drag.def, l, b, w, h)

    -- The element follows live when that is a plain re-anchor.
    if drag.live and drag.target and not TMF.InCombat() then
        local rl, rb = l, b
        if drag.offL then rl, rb = l + drag.offL, b + drag.offB end
        pcall(EM.PlaceFrame, drag.target, rl, rb, EM.PinnedAnchor(drag.def))
        if drag.def.onLive then pcall(drag.def.onLive, drag.target) end
    end
end)

local function StartDrag(m)
    if TMF.InCombat() then return end
    local def = EM.elements[m.key]
    if not def then return end
    EM.HideMenu()
    local l, b, w, h = m:GetLeft(), m:GetBottom(), m:GetWidth(), m:GetHeight()
    if not (l and b and w and h) then return end
    local cx, cy = Cursor()
    local target = EM.Target(def)
    drag = {
        m = m, def = def, cx = cx, cy = cy, l = l, b = b, w = w, h = h,
        moved = false, rects = OtherRects(m.key), target = target,
        live = (def.place == nil and def.live ~= false),
    }
    if def.rect and target then
        local fl, fb = EM.FrameRect(target)
        if fl then drag.offL, drag.offB = fl - l, fb - b end
    end
    m:ClearAllPoints()
    m:SetPoint("BOTTOMLEFT", EM.root, "BOTTOMLEFT", l, b)
    m:SetFrameLevel(390)
    EM.Select(m.key)
    driver:Show()
end

--- Ends the drag in progress. `aborted` puts the element back.
function EM.EndDrag(aborted)
    if not drag then return end
    local d = drag
    drag = nil
    driver:Hide()
    Snap.HideGuides()
    if EM.readout then EM.readout:Hide() end
    if d.moved and d.nl and not aborted then
        EM.MoveElement(d.def, d.nl, d.nb)
    else
        -- A click, or an aborted drag: the frame goes back where the store
        -- says (a live drag may have moved it).
        if d.moved then EM.ApplyElement(d.def) end
        EM.AttachMover(d.def)
    end
    EM.RefreshLevels()
    PaintMover(d.m)
end

function EM.IsDragging() return drag ~= nil end

-- ---------------------------------------------------------------------
-- Movers
-- ---------------------------------------------------------------------
local function OnEnter(self)
    self._over = true
    PaintMover(self)
    if drag then return end
    local def = EM.elements[self.key]
    if not def then return end
    local hint = T("Glisser : déplacer   |   Clic droit : options\nMaj : sans aimant   |   Ctrl : un seul axe\nFlèches : 1 px   |   Maj + flèches : 10 px",
                   "Drag: move   |   Right-click: options\nShift: no snapping   |   Ctrl: one axis\nArrows: 1 px   |   Shift + arrows: 10 px")
    if def.scale then
        hint = hint .. "\n" .. T("Molette : échelle", "Mouse wheel: scale")
    end
    Theme.Tooltip(self, EM.Label(def), EM.GroupLabel(def.group) .. "\n\n" .. hint, "ANCHOR_TOP")
end

local function OnLeave(self)
    self._over = false
    PaintMover(self)
    if GameTooltip then GameTooltip:Hide() end
end

local function CreateMover(def)
    local m = CreateFrame("Button", nil, EM.root)
    m.key = def.key
    m:SetFrameStrata("FULLSCREEN")
    m:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    m.fill = Theme.Fill(m, Theme.C.accent, "BACKGROUND", -6, 0.18)
    m.edge = Theme.Border(m, Theme.C.accent, 0.9, "BORDER")
    m.labelBg = m:CreateTexture(nil, "ARTWORK", nil, 1)
    m.labelBg:SetTexture(Theme.WHITE)
    Theme.SetColor(m.labelBg, Theme.C.panel, 0.92)
    m.labelBg:Hide()
    m.label = Theme.Text(m, 10, "semi", Theme.C.text, "OVERLAY")
    m.label:SetText(EM.Label(def))
    m:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then StartDrag(self) end
    end)
    m:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            EM.Select(self.key)
            EM.ShowElementMenu(self)
        end
    end)
    m:SetScript("OnEnter", OnEnter)
    m:SetScript("OnLeave", OnLeave)
    m:SetScript("OnSizeChanged", function(self) PaintMover(self) end)
    -- Mouse wheel: scale, for the elements that have one (quest tracker,
    -- notifications...). Shown in the tooltip.
    if def.scale then
        m:EnableMouseWheel(true)
        m:SetScript("OnMouseWheel", function(self, delta)
            local d = EM.elements[self.key]
            local sc = d and d.scale
            if not sc or TMF.InCombat() then return end
            local ok, cur = pcall(sc.get)
            cur = (ok and tonumber(cur)) or 1
            local step = sc.step or 0.05
            if IsShiftKeyDown() then step = step * 2 end
            local nv = math.min(sc.max or 2, math.max(sc.min or 0.5, cur + (delta > 0 and step or -step)))
            nv = math.floor(nv * 100 + 0.5) / 100
            TMF.SafeCall("edit scale " .. d.key, sc.set, nv)
            EM.AttachMover(d)
            if EM.UpdateInspector then EM.UpdateInspector() end
            Theme.Tooltip(self, EM.Label(d), string.format(T("Échelle : %d %%", "Scale: %d %%"), math.floor(nv * 100 + 0.5)), "ANCHOR_TOP")
        end)
    end
    EM.movers[def.key] = m
    return m
end

--- Anchors the mover to its element (or to the element's custom rect).
function EM.AttachMover(def)
    local m = EM.movers[def.key]
    if not m or (drag and drag.m == m) then return end
    if def.rect then
        local ok, l, b, w, h = pcall(def.rect)
        if ok and l and b and w and h then
            m:ClearAllPoints()
            m:SetPoint("BOTTOMLEFT", EM.root, "BOTTOMLEFT", l, b)
            m:SetSize(max(w, 12), max(h, 12))
            return
        end
    end
    local target = EM.Target(def)
    if not target then m:Hide() return end
    m:ClearAllPoints()
    local _, _, w, h = EM.FrameRect(target)
    if w and (w < 12 or h < 12) then
        -- A sliver (a thin bar, an anchor): keep a box big enough to grab.
        m:SetPoint("CENTER", target, "CENTER", 0, 0)
        m:SetSize(max(w, 12), max(h, 12))
    else
        m:SetAllPoints(target)
    end
end

--- Smaller movers sit above bigger ones, so a buff bar sitting on top of
--- the player frame can still be grabbed.
function EM.RefreshLevels()
    local shown = {}
    for _, m in pairs(EM.movers) do
        if m:IsShown() then shown[#shown + 1] = m end
    end
    table.sort(shown, function(a, b)
        local aa = (a:GetWidth() or 0) * (a:GetHeight() or 0)
        local bb = (b:GetWidth() or 0) * (b:GetHeight() or 0)
        return aa > bb
    end)
    for i, m in ipairs(shown) do m:SetFrameLevel(20 + i * 3) end
    if EM.selected and EM.movers[EM.selected] and EM.movers[EM.selected]:IsShown() then
        EM.movers[EM.selected]:SetFrameLevel(20 + (#shown + 1) * 3)
    end
end

function EM.RefreshMovers()
    if not (EM.active and built) then return end
    local count = 0
    for _, def in ipairs(EM.list) do
        local m = EM.movers[def.key]
        if EM.IsElementActive(def) and EM.ElementVisible(def) then
            m = m or CreateMover(def)
            m.label:SetText(EM.Label(def))
            EM.AttachMover(def)
            m:Show()
            count = count + 1
        elseif m then
            m:Hide()
        end
    end
    EM.visibleCount = count
    EM.RefreshLevels()
    EM.PaintMovers()
    if EM.UpdateToolbar then EM.UpdateToolbar() end
end

-- ---------------------------------------------------------------------
-- Keyboard
-- ---------------------------------------------------------------------
local NUDGE = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }

function EM.Nudge(dx, dy)
    local def = EM.selected and EM.elements[EM.selected]
    local m = def and EM.movers[def.key]
    if not (m and m:IsShown()) then return end
    local l, b = m:GetLeft(), m:GetBottom()
    if not (l and b) then return end
    local sw, sh = EM.ScreenSize()
    local w, h = m:GetWidth(), m:GetHeight()
    l = min(max(l + dx, 0), max(0, sw - w))
    b = min(max(b + dy, 0), max(0, sh - h))
    EM.MoveElement(def, l, b)
end

function EM.HandleKey(key)
    if key == "ESCAPE" then
        if EM.menu and EM.menu:IsShown() then EM.HideMenu() return true end
        if drag then EM.EndDrag(true) return true end
        if EM.selected then EM.Select(nil) return true end
        EM.Close(true)
        return true
    end
    local ctrl = IsControlKeyDown()
    if ctrl and key == "Z" then
        if IsShiftKeyDown() then EM.Redo() else EM.Undo() end
        return true
    end
    if ctrl and key == "Y" then EM.Redo() return true end
    if ctrl and key == "G" then EM.SetSetting("grid", not EM.Setting("grid")) return true end
    local n = NUDGE[key]
    if n and EM.selected then
        local step = IsShiftKeyDown() and 10 or 1
        if ctrl then step = tonumber(EM.Setting("gridSize")) or 32 end
        EM.Nudge(n[1] * step, n[2] * step)
        return true
    end
    if (key == "ENTER" or key == "NUMPADENTER") and not EM.selected then
        EM.Close(true)
        return true
    end
    return false
end

-- ---------------------------------------------------------------------
-- Context menu
-- ---------------------------------------------------------------------
local menuRows = {}

function EM.HideMenu()
    if EM.menu then EM.menu:Hide() end
end

--- items: { { text, icon, func, disabled, danger, separator } ... }
function EM.ShowMenu(owner, items, title)
    local menu = EM.menu
    if not menu then
        menu = CreateFrame("Frame", "TomoModEditModeMenu", UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetFrameLevel(200)
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        Theme.Panel(menu, Theme.C.panel, Theme.C.borderHi)
        Theme.Shadow(menu, 10, 0.7)
        menu.title = Theme.Text(menu, 10, "semi", Theme.C.accentHi)
        menu.title:SetPoint("TOPLEFT", 10, -8)
        menu:Hide()
        EM.menu = menu
    end
    for _, r in ipairs(menuRows) do r:Hide() end
    local y = -6
    if title then
        menu.title:SetText(title)
        menu.title:Show()
        y = -26
    else
        menu.title:Hide()
    end
    local width = 200
    for i, it in ipairs(items) do
        local row = menuRows[i]
        if not row then
            row = Theme.Button(menu, "", "ghost", nil, 24)
            row._label:SetJustifyH("LEFT")
            menuRows[i] = row
        end
        row._fixedW = width - 8
        row:SetWidth(width - 8)
        row:SetText(it.text)
        row:SetIcon(it.icon, 13)
        -- Left-aligned rows: re-anchor what LayoutButton centred.
        if row._icon and it.icon then
            row._icon:ClearAllPoints()
            row._icon:SetPoint("LEFT", row, "LEFT", 8, 0)
            row._label:ClearAllPoints()
            row._label:SetPoint("LEFT", row._icon, "RIGHT", 8, 0)
        else
            row._label:ClearAllPoints()
            row._label:SetPoint("LEFT", row, "LEFT", 29, 0)
        end
        row:SetEnabledState(not it.disabled)
        if it.danger then
            Theme.SetColor(row._label, Theme.C.bad)
            if row._icon then Theme.SetColor(row._icon, Theme.C.bad) end
        end
        row:SetScript("OnClick", function()
            EM.HideMenu()
            if it.func then TMF.SafeCall("edit menu", it.func) end
        end)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, y)
        row:Show()
        y = y - 24
    end
    menu:SetSize(width, -y + 6)
    menu:ClearAllPoints()
    local cx, cy = Cursor()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx + 4, cy - 4)
    -- A click anywhere else closes the menu (the owner's own click is the
    -- one that opened it, so it does not count).
    menu._owner = owner
    menu._armed = false
    menu:SetScript("OnUpdate", function(self)
        local down = IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
        if not down then self._armed = true return end
        if self._armed and not self:IsMouseOver()
            and not (self._owner and self._owner.IsMouseOver and self._owner:IsMouseOver()) then
            self:Hide()
        end
    end)
    menu:Show()
    menu:Raise()
end

function EM.CenterElement(def, horizontal, vertical)
    local m = EM.movers[def.key]
    if not m then return end
    local l, b, w, h = m:GetLeft(), m:GetBottom(), m:GetWidth(), m:GetHeight()
    if not l then return end
    local sw, sh = EM.ScreenSize()
    if horizontal then l = (sw - w) / 2 end
    if vertical then b = (sh - h) / 2 end
    EM.MoveElement(def, l, b)
end

function EM.OpenElementSettings(def)
    if not def or not def.config then return end
    TMF.OpenOptions(def.config)
    local cfg = _G.TomoModConfigFrame
    if cfg then cfg:Raise() end
end

function EM.ShowElementMenu(m)
    local def = EM.elements[m.key]
    if not def then return end
    EM.ShowMenu(m, {
        { text = T("Réglages de l'élément", "Element settings"), icon = "gear",
          disabled = not def.config, func = function() EM.OpenElementSettings(def) end },
        { text = T("Centrer horizontalement", "Center horizontally"), icon = "center_h",
          func = function() EM.CenterElement(def, true, false) end },
        { text = T("Centrer verticalement", "Center vertically"), icon = "center_v",
          func = function() EM.CenterElement(def, false, true) end },
        { text = T("Masquer ce repère", "Hide this mover"), icon = "eyeoff",
          func = function() EM.HideMover(def.key) end },
        { text = T("Position par défaut", "Default position"), icon = "reset", danger = true,
          func = function() EM.ResetElement(def) end },
    }, EM.Label(def))
end
