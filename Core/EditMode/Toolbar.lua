-- =====================================================================
-- Core/EditMode/Toolbar.lua -- toolbar and inspector of the edit mode
-- ---------------------------------------------------------------------
-- Toolbar (top of the screen, can be dragged):
--   title | Grid  Snap  Preview | grid size | Filter | Undo Redo |
--   Settings  Cancel  Done
-- Inspector (docked under it while an element is selected):
--   name | X  Y | anchor point | nudge | centre | settings reset hide
-- =====================================================================

local TMF = _G.TomoModForever
local Theme = TMF.Theme
local T = TMF.T
local EM = TMF.EditMode
local C = Theme.C

local floor, max, min = math.floor, math.max, math.min

local toolbar, inspector, hint

-- ---------------------------------------------------------------------
-- Small widgets
-- ---------------------------------------------------------------------
local function Sep(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(9, 24)
    local t = Theme.Divider(f, true, C.border)
    t:SetPoint("TOP", 0, 0)
    t:SetPoint("BOTTOM", 0, 0)
    return f
end

local function Toggle(parent, icon, text, tip, getter, setter)
    local b = Theme.Button(parent, text, "ghost", nil, 28)
    b:SetIcon(icon, 14)
    b._pad = 9
    b:SetText(text)
    b:SetScript("OnClick", function(self)
        setter(not getter())
        self:SetActive(getter())
    end)
    b.Sync = function(self) self:SetActive(getter()) end
    if tip then Theme.AttachTooltip(b, text, tip, "ANCHOR_BOTTOM") end
    b:Sync()
    return b
end

--- Numeric field: Enter or focus loss commits, Escape restores.
-- "12,5" and "12.5" both read as 12.5; anything else reads as nil.
local function ParseNumber(text)
    local s = (text or ""):gsub(",", ".")
    return tonumber(s)
end

local function NumberBox(parent, width, onCommit)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width or 56, 22)
    box:SetAutoFocus(false)
    box:SetFont(Theme.FONT_SEMI, 11, "")
    box:SetJustifyH("CENTER")
    box:SetTextInsets(4, 4, 0, 0)
    box:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
    Theme.Panel(box, C.control, C.border)
    box:SetScript("OnEditFocusGained", function(self)
        self._before = self:GetText()
        self._tmfBorder:SetColor(C.accent, 1)
        self:HighlightText()
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self._tmfBorder:SetColor(C.border, 1)
        self:HighlightText(0, 0)
        if self._commitOnBlur then
            self._commitOnBlur = nil
            local v = ParseNumber(self:GetText())
            if v then onCommit(v) else self:SetText(self._before or "") end
        end
    end)
    box:SetScript("OnTextChanged", function(self, user)
        if user then self._commitOnBlur = true end
    end)
    box:SetScript("OnEnterPressed", function(self)
        self._commitOnBlur = nil
        local v = ParseNumber(self:GetText())
        if v then onCommit(v) else self:SetText(self._before or "") end
        self:ClearFocus()
    end)
    box:SetScript("OnEscapePressed", function(self)
        self._commitOnBlur = nil
        self:SetText(self._before or "")
        self:ClearFocus()
    end)
    return box
end

local function Label(parent, text, color, size)
    local fs = Theme.Text(parent, size or 10, "semi", color or C.textDim)
    fs:SetText(text)
    return fs
end

-- Lays children out left to right inside `bar`, vertically centred.
local function Row(bar, items, padL, gap)
    local x = padL or 12
    for _, it in ipairs(items) do
        local f, extra = it[1], it[2] or 0
        f:ClearAllPoints()
        f:SetPoint("LEFT", bar, "LEFT", x + extra, 0)
        local w = f.GetStringWidth and (f:GetStringWidth() or 0) or (f:GetWidth() or 0)
        x = x + extra + w + (it[3] or gap or 6)
    end
    return x
end

-- ---------------------------------------------------------------------
-- Toolbar
-- ---------------------------------------------------------------------
local function FilterLabel()
    if EM.filter == "all" then return T("Tout", "All") end
    return EM.GroupLabel(EM.filter)
end

local function OpenFilterMenu(owner)
    local counts, total = {}, 0
    for _, def in ipairs(EM.list) do
        if EM.IsElementActive(def) then
            counts[def.group] = (counts[def.group] or 0) + 1
            total = total + 1
        end
    end
    local items = {
        { text = string.format("%s  (%d)", T("Tout afficher", "Show all"), total), icon = "layers",
          func = function() EM.SetFilter("all") end },
    }
    for _, g in ipairs(EM.GROUPS) do
        if (counts[g.key] or 0) > 0 then
            items[#items + 1] = { text = string.format("%s  (%d)", g.label, counts[g.key]), icon = g.icon,
                                  func = function() EM.SetFilter(g.key) end }
        end
    end
    local s = EM.Session()
    if s and next(s.hidden) then
        items[#items + 1] = { text = T("Réafficher les repères masqués", "Show hidden movers"), icon = "eye",
                              func = function() EM.ShowAllMovers() end }
    end
    EM.ShowMenu(owner, items, T("Afficher", "Show"))
end

local function SaveToolbarPos()
    local cx = toolbar:GetCenter()
    local top = toolbar:GetTop()
    if not (cx and top) then return end
    local sw, sh = EM.ScreenSize()
    TMF.EditDB().toolbarPos = { x = cx - sw / 2, y = top - sh }
end

local function PlaceToolbar()
    local p = TMF.EditDB().toolbarPos
    toolbar:ClearAllPoints()
    if type(p) == "table" and p.x and p.y then
        toolbar:SetPoint("TOP", UIParent, "TOP", p.x, p.y)
    else
        toolbar:SetPoint("TOP", UIParent, "TOP", 0, -14)
    end
end

function EM.BuildToolbar()
    if toolbar then return end

    toolbar = CreateFrame("Frame", "TomoModEditModeToolbar", UIParent)
    toolbar:SetFrameStrata("FULLSCREEN_DIALOG")
    toolbar:SetFrameLevel(50)
    toolbar:SetHeight(46)
    toolbar:SetClampedToScreen(true)
    toolbar:EnableMouse(true)
    toolbar:SetMovable(true)
    toolbar:RegisterForDrag("LeftButton")
    toolbar:SetScript("OnDragStart", function(self) self:StartMoving() end)
    toolbar:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveToolbarPos()
        PlaceToolbar()
    end)
    Theme.Panel(toolbar, C.panel, C.borderHi, 0.97)
    Theme.Shadow(toolbar, 14, 0.8)
    -- Accent line along the top edge.
    local accent = toolbar:CreateTexture(nil, "ARTWORK")
    accent:SetTexture(Theme.WHITE)
    Theme.SetColor(accent, C.accent)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)
    accent:SetHeight(2)
    toolbar:Hide()

    local icon = Theme.IconTexture(toolbar, "move", 18, C.accent)
    local title = Theme.Text(toolbar, 13, "semi", C.text)
    title:SetText(T("Mode édition", "Edit mode"))
    local count = Theme.Text(toolbar, 10, "regular", C.textDim)
    toolbar.count = count

    local gridBtn = Toggle(toolbar, "grid", T("Grille", "Grid"),
        T("Affiche une grille d'alignement. Ctrl + G.", "Shows an alignment grid. Ctrl + G."),
        function() return EM.Setting("grid") end,
        function(v) EM.SetSetting("grid", v) end)
    local snapBtn = Toggle(toolbar, "magnet", T("Aimant", "Snap"),
        T("Les éléments s'aimantent aux bords de l'écran, à son centre et aux autres éléments. Maintiens Maj pour déplacer librement.",
          "Elements snap to the screen edges, its centre and each other. Hold Shift to move freely."),
        function() return EM.Setting("snap") end,
        function(v) EM.SetSetting("snap", v) end)
    local previewBtn = Toggle(toolbar, "eye", T("Aperçu", "Preview"),
        T("Affiche les éléments normalement cachés (cible, focus, groupe, boss, incantation...) pour les placer.",
          "Shows elements that are normally hidden (target, focus, party, bosses, castbar...) so you can place them."),
        function() return EM.PreviewsOn() end,
        function(v) EM.SetSetting("previews", v); EM.SetPreviews(v) end)

    -- Grid size stepper
    local minus = Theme.IconButton(toolbar, "minus", 22, function()
        EM.SetSetting("gridSize", max(8, (tonumber(EM.Setting("gridSize")) or 32) - 8))
        EM.Snap.InvalidateGrid(); EM.Snap.RefreshGrid()
    end, T("Grille plus fine", "Finer grid"))
    local size = Theme.Text(toolbar, 10, "semi", C.text)
    size:SetJustifyH("CENTER")
    size:SetWidth(40)
    local plus = Theme.IconButton(toolbar, "plus", 22, function()
        EM.SetSetting("gridSize", min(128, (tonumber(EM.Setting("gridSize")) or 32) + 8))
        EM.Snap.InvalidateGrid(); EM.Snap.RefreshGrid()
    end, T("Grille plus large", "Wider grid"))
    toolbar.gridSize = size

    local filter = Theme.Button(toolbar, FilterLabel(), "secondary", nil, 28)
    filter:SetIcon("filter", 13)
    filter._pad = 10
    filter:SetScript("OnClick", function(self) OpenFilterMenu(self) end)
    Theme.AttachTooltip(filter, T("Filtre", "Filter"), T("N'affiche qu'une famille d'éléments.", "Shows only one family of elements."), "ANCHOR_BOTTOM")
    toolbar.filter = filter

    local undo = Theme.IconButton(toolbar, "undo", 28, function() EM.Undo() end,
        T("Annuler", "Undo"), "Ctrl + Z")
    local redo = Theme.IconButton(toolbar, "redo", 28, function() EM.Redo() end,
        T("Rétablir", "Redo"), "Ctrl + Y")
    toolbar.undo, toolbar.redo = undo, redo

    local settings = Theme.IconButton(toolbar, "gear", 28, function()
        TMF.OpenOptions("editmode")
    end, T("Réglages du mode édition", "Edit mode settings"))

    local reset = Theme.IconButton(toolbar, "reset", 28, function()
        StaticPopup_Show("TOMOMOD_EDITMODE_RESETALL")
    end, T("Tout remettre par défaut", "Reset everything"),
        T("Remet chaque élément affiché à sa position par défaut. Annulable.", "Puts every shown element back to its default place. Can be undone."))

    local cancel = Theme.Button(toolbar, T("Annuler", "Cancel"), "secondary", nil, 28, function()
        EM.Close(false)
    end)
    Theme.AttachTooltip(cancel, T("Annuler", "Cancel"), T("Ferme le mode édition et remet tout comme à l'ouverture.", "Closes the edit mode and puts everything back as it was."), "ANCHOR_BOTTOM")
    local done = Theme.Button(toolbar, T("Terminer", "Done"), "primary", nil, 28, function()
        EM.Close(true)
    end)
    done:SetIcon("check", 13)

    toolbar.items = {
        { icon, 0, 8 }, { title, 0, 8 }, { count, 0, 14 },
        { Sep(toolbar), 0, 6 },
        { gridBtn, 0, 2 }, { minus, 0, 0 }, { size, 0, 0 }, { plus, 0, 6 },
        { snapBtn, 0, 2 }, { previewBtn, 0, 6 },
        { Sep(toolbar), 0, 6 },
        { filter, 0, 6 },
        { Sep(toolbar), 0, 6 },
        { undo, 0, 2 }, { redo, 0, 6 },
        { Sep(toolbar), 0, 6 },
        { settings, 0, 2 }, { reset, 0, 10 }, { cancel, 0, 6 }, { done, 0, 12 },
    }
    toolbar.toggles = { gridBtn, snapBtn, previewBtn }

    -- Hint under the toolbar when nothing is selected.
    hint = CreateFrame("Frame", nil, toolbar)
    hint:SetHeight(24)
    hint:SetPoint("TOP", toolbar, "BOTTOM", 0, -6)
    Theme.Panel(hint, C.panel, C.border, 0.9)
    hint.text = Theme.Text(hint, 10, "regular", C.textDim)
    hint.text:SetPoint("CENTER")
    hint.text:SetText(T("Clique un élément pour le sélectionner, glisse-le pour le déplacer.  Échap ou Entrée : terminer.",
                        "Click an element to select it, drag it to move it.  Escape or Enter: done."))
    hint:SetWidth((hint.text:GetStringWidth() or 300) + 24)

    EM.BuildInspector()

    StaticPopupDialogs["TOMOMOD_EDITMODE_RESETALL"] = {
        text = T("Remettre tous les éléments affichés à leur position par défaut ?\n(Ctrl + Z pour annuler)",
                 "Put every shown element back to its default place?\n(Ctrl + Z to undo)"),
        button1 = YES or "Yes",
        button2 = NO or "No",
        OnAccept = function() EM.ResetAll() end,
        -- StaticPopup frames are shared with Blizzard: raised above the
        -- toolbar while shown, put back on their own layer afterwards.
        OnShow = function(self)
            local U = TomoMod_Utils
            if U and U.RaiseAboveTomoUI then U.RaiseAboveTomoUI(self) end
            if self:GetFrameLevel() < 120 then self:SetFrameLevel(120) end
        end,
        OnHide = function(self)
            local U = TomoMod_Utils
            if U and U.RestoreTomoUILayer then U.RestoreTomoUILayer(self) end
        end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end

function EM.UpdateToolbar()
    if not toolbar then return end
    toolbar.count:SetText(string.format(T("%d éléments", "%d elements"), EM.visibleCount or 0))
    toolbar.gridSize:SetText(string.format("%d px", tonumber(EM.Setting("gridSize")) or 32))
    toolbar.filter:SetText(FilterLabel())
    toolbar.filter:SetActive(EM.filter ~= "all")
    for _, b in ipairs(toolbar.toggles) do b:Sync() end
    toolbar.undo:SetEnabledState(EM.CanUndo())
    toolbar.redo:SetEnabledState(EM.CanRedo())
    local w = Row(toolbar, toolbar.items, 12, 6)
    toolbar:SetWidth(w)
    hint:SetShown(not EM.selected and EM.active)
end

function EM.ShowToolbar()
    if not toolbar then return end
    PlaceToolbar()
    EM.UpdateToolbar()
    Theme.FadeIn(toolbar, 0.18)
    EM.UpdateInspector()
end

function EM.HideToolbar()
    if not toolbar then return end
    toolbar:Hide()
    if inspector then inspector:Hide() end
end

TMF.Listen("EDITMODE_HISTORY", function() if EM.active then EM.UpdateToolbar() end end)
TMF.Listen("EDITMODE_FILTER", function() if EM.active then EM.UpdateToolbar() end end)
TMF.Listen("EDITMODE_PREVIEWS", function() if EM.active then EM.UpdateToolbar() end end)
TMF.Listen("EDITMODE_SETTINGS", function() if EM.active then EM.UpdateToolbar() end end)

-- ---------------------------------------------------------------------
-- Inspector
-- ---------------------------------------------------------------------
local function SelectedDef()
    return EM.selected and EM.elements[EM.selected]
end

local function CurrentRect()
    local def = SelectedDef()
    local m = def and EM.movers[def.key]
    if not (m and m:IsShown()) then return nil end
    local l, b, w, h = m:GetLeft(), m:GetBottom(), m:GetWidth(), m:GetHeight()
    if not l then return nil end
    return def, l, b, w, h
end

local function CurrentAnchor(def, l, b, w, h)
    return EM.PinnedAnchor(def) or EM.PickAnchor(l + w / 2, b + h / 2)
end

local function CommitXY(axis, value)
    local def, l, b, w, h = CurrentRect()
    if not def then return end
    local anchor = CurrentAnchor(def, l, b, w, h)
    local x, y = EM.OffsetsFor(anchor, l, b, w, h)
    if axis == "x" then x = value else y = value end
    local nl, nb = EM.RectFor(anchor, x, y, w, h)
    EM.MoveElement(def, nl, nb, { anchor = anchor })
end

function EM.BuildInspector()
    inspector = CreateFrame("Frame", "TomoModEditModeInspector", toolbar)
    inspector:SetFrameStrata("FULLSCREEN_DIALOG")
    inspector:SetFrameLevel(60)
    inspector:SetHeight(40)
    inspector:SetPoint("TOP", toolbar, "BOTTOM", 0, -6)
    inspector:EnableMouse(true)
    Theme.Panel(inspector, C.panel, C.borderHi, 0.97)
    Theme.Shadow(inspector, 12, 0.7)
    inspector:Hide()

    local dot = Theme.IconTexture(inspector, "dot", 10, C.accent)
    local name = Theme.Text(inspector, 12, "semi", C.text)
    local family = Theme.Badge(inspector, "", C.accent)
    inspector.dot, inspector.name, inspector.family = dot, name, family

    local xLabel = Label(inspector, "X")
    local xBox = NumberBox(inspector, 58, function(v) CommitXY("x", v) end)
    local yLabel = Label(inspector, "Y")
    local yBox = NumberBox(inspector, 58, function(v) CommitXY("y", v) end)
    inspector.xBox, inspector.yBox = xBox, yBox
    Theme.AttachTooltip(xBox, T("Position horizontale", "Horizontal position"),
        T("Décalage depuis le point d'ancrage choisi, en unités d'interface. Entrée pour valider.",
          "Offset from the chosen anchor point, in interface units. Enter to apply."), "ANCHOR_BOTTOM")
    Theme.AttachTooltip(yBox, T("Position verticale", "Vertical position"),
        T("Décalage depuis le point d'ancrage choisi, en unités d'interface. Entrée pour valider.",
          "Offset from the chosen anchor point, in interface units. Enter to apply."), "ANCHOR_BOTTOM")

    -- 3 x 3 anchor picker
    local picker = CreateFrame("Frame", nil, inspector)
    picker:SetSize(34, 34)
    picker.cells = {}
    for i, anchor in ipairs(EM.ANCHOR_ORDER) do
        local cell = CreateFrame("Button", nil, picker)
        cell:SetSize(10, 10)
        local col, row = (i - 1) % 3, floor((i - 1) / 3)
        cell:SetPoint("TOPLEFT", picker, "TOPLEFT", col * 12, -row * 12)
        cell.tex = Theme.Fill(cell, C.control, "ARTWORK", 0)
        cell.edge = Theme.Border(cell, C.border)
        cell.anchor = anchor
        cell:SetScript("OnClick", function(self)
            local def = SelectedDef()
            if not def then return end
            local pinned = EM.PinnedAnchor(def)
            if pinned == self.anchor then
                EM.SetPinnedAnchor(def, nil)
            else
                EM.SetPinnedAnchor(def, self.anchor)
            end
            -- Re-save at the same place with the new anchor.
            local _, l, b = CurrentRect()
            if l then EM.MoveElement(def, l, b, { anchor = EM.PinnedAnchor(def) }) end
            EM.UpdateInspector()
        end)
        Theme.AttachTooltip(cell, T("Point d'ancrage", "Anchor point"),
            T("Le coin ou le bord de l'écran dont l'élément garde la distance quand la résolution change. Clique pour le fixer, reclique pour revenir en automatique.",
              "The screen corner or edge the element keeps its distance to when the resolution changes. Click to pin it, click again to go back to automatic."), "ANCHOR_BOTTOM")
        picker.cells[i] = cell
    end
    inspector.picker = picker
    local anchorLabel = Label(inspector, "", C.textDim, 9)
    anchorLabel:SetWidth(78)
    inspector.anchorLabel = anchorLabel

    local function Nudge(icon, dx, dy, tip)
        return Theme.IconButton(inspector, icon, 24, function()
            local step = IsShiftKeyDown() and 10 or 1
            EM.Nudge(dx * step, dy * step)
        end, tip, T("Maj : 10 px", "Shift: 10 px"))
    end
    local left = Nudge("chev_left", -1, 0, T("Gauche", "Left"))
    local up = Nudge("chev_up", 0, 1, T("Haut", "Up"))
    local down = Nudge("chev_down", 0, -1, T("Bas", "Down"))
    local right = Nudge("chev_right", 1, 0, T("Droite", "Right"))

    local ch = Theme.IconButton(inspector, "center_h", 26, function()
        local def = SelectedDef(); if def then EM.CenterElement(def, true, false) end
    end, T("Centrer horizontalement", "Center horizontally"))
    local cv = Theme.IconButton(inspector, "center_v", 26, function()
        local def = SelectedDef(); if def then EM.CenterElement(def, false, true) end
    end, T("Centrer verticalement", "Center vertically"))

    local sizeText = Label(inspector, "", C.textFaint, 10)
    sizeText:SetWidth(70)
    inspector.sizeText = sizeText

    local gear = Theme.IconButton(inspector, "gear", 26, function()
        local def = SelectedDef(); if def then EM.OpenElementSettings(def) end
    end, T("Réglages de l'élément", "Element settings"))
    inspector.gear = gear
    local reset = Theme.IconButton(inspector, "reset", 26, function()
        local def = SelectedDef(); if def then EM.ResetElement(def) end
    end, T("Position par défaut", "Default position"))
    local hide = Theme.IconButton(inspector, "eyeoff", 26, function()
        local def = SelectedDef(); if def then EM.HideMover(def.key) end
    end, T("Masquer ce repère", "Hide this mover"), T("Jusqu'à la fin de la session. Filtre > Réafficher.", "Until the session ends. Filter > Show hidden."))
    local close = Theme.IconButton(inspector, "close", 24, function() EM.Select(nil) end,
        T("Désélectionner", "Deselect"), T("Échap", "Escape"))

    inspector.items = {
        { dot, 0, 6 }, { name, 0, 8 }, { family, 0, 14 },
        { Sep(inspector), 0, 6 },
        { xLabel, 0, 4 }, { xBox, 0, 10 }, { yLabel, 0, 4 }, { yBox, 0, 12 },
        { picker, 0, 6 }, { anchorLabel, 0, 6 },
        { Sep(inspector), 0, 6 },
        { left, 0, 1 }, { up, 0, 1 }, { down, 0, 1 }, { right, 0, 8 },
        { ch, 0, 1 }, { cv, 0, 8 },
        { Sep(inspector), 0, 6 },
        { sizeText, 0, 6 },
        { gear, 0, 1 }, { reset, 0, 1 }, { hide, 0, 8 }, { close, 0, 8 },
    }
end

local ANCHOR_NAMES = {
    TOPLEFT = T("Haut gauche", "Top left"), TOP = T("Haut", "Top"), TOPRIGHT = T("Haut droite", "Top right"),
    LEFT = T("Gauche", "Left"), CENTER = T("Centre", "Center"), RIGHT = T("Droite", "Right"),
    BOTTOMLEFT = T("Bas gauche", "Bottom left"), BOTTOM = T("Bas", "Bottom"), BOTTOMRIGHT = T("Bas droite", "Bottom right"),
}

function EM.UpdateInspector()
    if not inspector then return end
    local def, l, b, w, h = CurrentRect()
    if hint then hint:SetShown(EM.active and not def) end
    if not (EM.active and def) then inspector:Hide() return end

    local c = Theme.GroupColor(def.group)
    Theme.SetColor(inspector.dot, c)
    inspector.name:SetText(EM.Label(def))
    inspector.family:SetBadge(EM.GroupLabel(def.group), c)

    local pinned = EM.PinnedAnchor(def)
    local anchor = pinned or EM.PickAnchor(l + w / 2, b + h / 2)
    local x, y = EM.OffsetsFor(anchor, l, b, w, h)
    local function Fmt(v)
        local r = floor(v * 10 + 0.5) / 10
        if r == floor(r) then return tostring(floor(r)) end
        return string.format("%.1f", r)
    end
    if not inspector.xBox:HasFocus() then inspector.xBox:SetText(Fmt(x)) end
    if not inspector.yBox:HasFocus() then inspector.yBox:SetText(Fmt(y)) end
    for _, cell in ipairs(inspector.picker.cells) do
        local on = cell.anchor == anchor
        Theme.SetColor(cell.tex, on and C.accent or C.control)
        cell.edge:SetColor((on and pinned) and C.accentHi or C.border, 1)
    end
    inspector.anchorLabel:SetText((ANCHOR_NAMES[anchor] or anchor) .. "\n" ..
        (pinned and T("fixé", "pinned") or T("automatique", "automatic")))
    inspector.anchorLabel:SetWordWrap(true)
    inspector.sizeText:SetText(string.format("%d x %d", floor(w + 0.5), floor(h + 0.5)))
    inspector.gear:SetEnabledState(def.config ~= nil)

    local width = Row(inspector, inspector.items, 12, 6)
    inspector:SetWidth(width)
    inspector:Show()
end
