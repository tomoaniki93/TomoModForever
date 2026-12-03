-- =====================================================================
-- Core/EditMode/EditMode.lua -- TomoModForever 2.0 edit mode
-- ---------------------------------------------------------------------
-- One edit mode for the whole interface, in the spirit of ElvUI's movers
-- and EllesmereUI's Unlock Mode. It replaces the four systems 1.x had
-- grown (Movers.lua, LayoutV41, Forge.Edit and each module's own lock):
--
--   * every movable element gets the same mover, tinted by family
--   * drag with magnetic snapping to the screen, its centre and the
--     other elements, with alignment guides
--   * optional grid, pixel-perfect rounding, arrow-key nudging
--   * an inspector for the selected element: exact X / Y, anchor point,
--     centring, reset, its settings page
--   * undo / redo, and "Cancel" puts everything back as it was
--   * combat safe: the session closes before lockdown and comes back
--     after the fight
--
-- Elements are described by data (Core/EditMode/Catalog.lua): where the
-- frame is, where its position is saved and how the module applies it.
-- The modules themselves are unchanged.
-- =====================================================================

local TMF = _G.TomoModForever
local Theme = TMF.Theme
local T = TMF.T

local EM = TMF.EditMode or {}
TMF.EditMode = EM
_G.TomoMod_EditMode = EM

EM.elements = EM.elements or {}
EM.list = EM.list or {}
EM.movers = EM.movers or {}
EM.active = false
EM.selected = nil

local session   -- the open session (nil when the edit mode is closed)

local Layout -- TomoMod_Layout, resolved lazily (loaded before us, kept lazy for tests)
local function LayoutEngine()
    Layout = Layout or _G.TomoMod_Layout
    return Layout
end

-- ---------------------------------------------------------------------
-- Settings
-- ---------------------------------------------------------------------
EM.DEFAULTS = {
    grid          = false,
    gridSize      = 32,
    snap          = true,
    snapElements  = true,
    snapScreen    = true,
    snapGrid      = true,
    threshold     = 8,
    pixelSnap     = true,
    dim           = 0.35,
    labels        = true,
    previews      = true,
    hideOptions   = true,
    reopenAfterCombat = true,
}

function EM.Setting(key)
    local db = TMF.EditDB()
    local v = db[key]
    if v == nil then return EM.DEFAULTS[key] end
    return v
end

function EM.SetSetting(key, value)
    TMF.EditDB()[key] = value
    if EM.active then EM.RefreshVisuals() end
    TMF.Fire("EDITMODE_SETTINGS")
end

-- Families, in the order the filter lists them.
EM.GROUPS = {
    { key = "frames",    label = T("Cadres d'unité", "Unit frames"), icon = "frames" },
    { key = "group",     label = T("Groupe & raid", "Party & raid"), icon = "group" },
    { key = "combat",    label = T("Combat", "Combat"),              icon = "combat" },
    { key = "interface", label = T("Interface", "Interface"),        icon = "interface" },
    { key = "adventure", label = T("Aventure", "Adventure"),         icon = "adventure" },
    { key = "misc",      label = T("Divers", "Other"),               icon = "layers" },
}
local GROUP_RANK = {}
for i, g in ipairs(EM.GROUPS) do GROUP_RANK[g.key] = i end
function EM.GroupLabel(key)
    for _, g in ipairs(EM.GROUPS) do if g.key == key then return g.label end end
    return key
end

-- ---------------------------------------------------------------------
-- Registry
-- ---------------------------------------------------------------------
local function SortList()
    table.sort(EM.list, function(a, b)
        local ra, rb = GROUP_RANK[a.group] or 99, GROUP_RANK[b.group] or 99
        if ra ~= rb then return ra < rb end
        if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
        return a.key < b.key
    end)
end

--- def: see Catalog.lua for the full field list.
function EM.Register(def)
    if type(def) ~= "table" or type(def.key) ~= "string" then return end
    def.group = def.group or "misc"
    def.kind = def.kind or "layout"
    local old = EM.elements[def.key]
    if old then
        for i, d in ipairs(EM.list) do if d == old then table.remove(EM.list, i) break end end
    end
    EM.elements[def.key] = def
    EM.list[#EM.list + 1] = def
    SortList()
    if EM.active and session then
        -- Registered while editing (dynamic sets: spell bars...): it still
        -- needs its "before" state for Cancel.
        if session.snapshot[def.key] == nil and EM.IsElementActive(def) then
            session.snapshot[def.key] = EM.Snapshot(def) or false
        end
        if EM.RefreshMovers then EM.RefreshMovers() end
    end
    return def
end

function EM.Unregister(key)
    local def = EM.elements[key]
    if not def then return end
    EM.elements[key] = nil
    for i, d in ipairs(EM.list) do if d == def then table.remove(EM.list, i) break end end
    local m = EM.movers[key]
    if m then m:Hide() end
    if EM.selected == key then EM.Select(nil) end
end

function EM.Get(key) return EM.elements[key] end

-- ---------------------------------------------------------------------
-- Element helpers
-- ---------------------------------------------------------------------
local function Call(v, ...)
    if type(v) == "function" then
        local ok, a, b, c, d = pcall(v, ...)
        if ok then return a, b, c, d end
        return nil
    end
    return v
end

function EM.Label(def)
    local l = Call(def.label)
    return l or def.key
end

function EM.IsElementActive(def)
    if not def then return false end
    if def.feature and _G.TomoMod_Compat and _G.TomoMod_Compat.Blocked
        and _G.TomoMod_Compat.Blocked(def.feature) then
        return false
    end
    if def.active == nil then return true end
    return Call(def.active) and true or false
end

function EM.Frame(def)
    local f = def.frame
    if type(f) == "string" then return _G[f] end
    if type(f) == "function" then return Call(f) end
    return f
end

--- parent table and key of the position store. `create` builds the
--- missing tables on the way.
function EM.StoreSlot(def, create)
    local s = def.store
    if type(s) == "function" then return Call(s, create) end
    if type(s) ~= "string" then return nil end
    local db = _G.TomoModForeverDB
    if type(db) ~= "table" then return nil end
    local parts = TMF.SplitPath(s)
    local node = db
    for i = 1, #parts - 1 do
        local k = parts[i]
        local nxt = node[k]
        if type(nxt) ~= "table" then
            if not create then return nil end
            nxt = {}
            node[k] = nxt
        end
        node = nxt
    end
    return node, parts[#parts]
end

function EM.Store(def, create)
    local parent, key = EM.StoreSlot(def, create)
    if not parent then return nil end
    local v = parent[key]
    if v == nil and create then
        v = {}
        parent[key] = v
    end
    return v
end

function EM.DefaultStore(def)
    local d = def.default
    if type(d) == "function" then return Call(d) end
    if type(d) == "table" then return d end
    local path = (type(d) == "string" and d) or (type(def.store) == "string" and def.store) or nil
    if path then return TMF.Get(path, _G.TomoMod_Defaults) end
    return nil
end

-- Deep copy of the store, for undo and cancel.
function EM.Snapshot(def)
    if def.snapshot then return Call(def.snapshot) end
    local parent, key = EM.StoreSlot(def, false)
    if not parent then return nil end
    return TMF.Copy(parent[key])
end

--- Writes `value` back into the store in place (modules may hold a
--- reference to the table) and lets the element re-place its frame.
function EM.Restore(def, value)
    if def.restore then
        Call(def.restore, value)
    else
        local parent, key = EM.StoreSlot(def, true)
        if parent then
            if value == nil then
                local d = EM.DefaultStore(def)
                value = d and TMF.Copy(d) or nil
            end
            if value == nil then
                parent[key] = nil
            else
                local cur = parent[key]
                if type(cur) ~= "table" then cur = {}; parent[key] = cur end
                for k in pairs(cur) do cur[k] = nil end
                for k, v in pairs(value) do cur[k] = TMF.Copy(v) end
            end
        end
    end
    EM.ApplyElement(def)
end

-- ---------------------------------------------------------------------
-- Geometry
-- ---------------------------------------------------------------------
local ANCHORS = {
    BOTTOMLEFT  = { 0.0, 0.0 }, BOTTOM = { 0.5, 0.0 }, BOTTOMRIGHT = { 1.0, 0.0 },
    LEFT        = { 0.0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT       = { 1.0, 0.5 },
    TOPLEFT     = { 0.0, 1.0 }, TOP    = { 0.5, 1.0 }, TOPRIGHT    = { 1.0, 1.0 },
}
EM.ANCHORS = ANCHORS
EM.ANCHOR_ORDER = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }

function EM.ScreenSize()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if not w or w <= 0 then w = 1920 end
    if not h or h <= 0 then h = 1080 end
    return w, h
end

--- Nearest of the nine points, in thirds (same rule as LayoutEngine).
function EM.PickAnchor(cx, cy)
    local w, h = EM.ScreenSize()
    local horiz = (cx < w / 3) and "LEFT" or (cx > w * 2 / 3) and "RIGHT" or ""
    local vert  = (cy < h / 3) and "BOTTOM" or (cy > h * 2 / 3) and "TOP" or ""
    local name = vert .. horiz
    if name == "" then return "CENTER" end
    return name
end

function EM.ScaleRatio(frame)
    if not (frame and frame.GetEffectiveScale) then return 1 end
    local fs, us = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if fs and us and fs > 0 and us > 0 then return fs / us end
    return 1
end

--- Rect of a frame in UIParent units, or nil when it has no layout.
function EM.FrameRect(frame)
    if not (frame and frame.GetLeft) then return nil end
    local ok, l, b, w, h = pcall(function()
        return frame:GetLeft(), frame:GetBottom(), frame:GetWidth(), frame:GetHeight()
    end)
    if not ok or not l or not b or not w or not h then return nil end
    local r = EM.ScaleRatio(frame)
    return l * r, b * r, w * r, h * r
end

-- Offsets of a rect from a screen anchor, both measured at the same point.
function EM.OffsetsFor(anchor, l, b, w, h)
    local sw, sh = EM.ScreenSize()
    local a = ANCHORS[anchor] or ANCHORS.CENTER
    local fx, fy = l + w * a[1], b + h * a[2]
    return fx - sw * a[1], fy - sh * a[2]
end

function EM.RectFor(anchor, x, y, w, h)
    local sw, sh = EM.ScreenSize()
    local a = ANCHORS[anchor] or ANCHORS.CENTER
    local fx, fy = sw * a[1] + x, sh * a[2] + y
    return fx - w * a[1], fy - h * a[2]
end

function EM.PixelRound(v)
    if not EM.Setting("pixelSnap") then return v end
    local px = Theme.Px(UIParent)
    if px <= 0 then return v end
    return math.floor(v / px + 0.5) * px
end

-- Anchor pinned by the player in the inspector, per element and profile.
function EM.PinnedAnchor(def)
    local pins = TMF.EditDB().anchors
    return type(pins) == "table" and pins[def.key] or nil
end

function EM.SetPinnedAnchor(def, anchor)
    local db = TMF.EditDB()
    db.anchors = type(db.anchors) == "table" and db.anchors or {}
    db.anchors[def.key] = anchor
end

--- Places `frame` so its rect starts at (left, bottom), in UIParent
--- units, anchored to the nearest screen point (or the pinned one).
--- Returns the anchor and the offsets in UIParent units.
function EM.PlaceFrame(frame, left, bottom, anchor)
    if not (frame and frame.SetPoint) then return nil end
    local ratio = EM.ScaleRatio(frame)
    local w = (frame:GetWidth() or 0) * ratio
    local h = (frame:GetHeight() or 0) * ratio
    anchor = anchor or EM.PickAnchor(left + w / 2, bottom + h / 2)
    local x, y = EM.OffsetsFor(anchor, left, bottom, w, h)
    frame:ClearAllPoints()
    frame:SetPoint(anchor, UIParent, anchor, x / ratio, y / ratio)
    return anchor, x, y
end

-- ---------------------------------------------------------------------
-- Persisting and applying
-- ---------------------------------------------------------------------
-- Target: the real frame, or an invisible stand-in when the module has
-- not created it (yet). The stand-in carries the element's size and is
-- placed from the store, so the element can still be moved.
local proxies = {}

local function Proxy(def)
    local p = proxies[def.key]
    if not p then
        p = CreateFrame("Frame", nil, UIParent)
        p:SetSize(1, 1)
        p._tmfProxy = true
        proxies[def.key] = p
    end
    local w, h = Call(def.size)
    p:SetSize(math.max(8, tonumber(w) or 160), math.max(8, tonumber(h) or 24))
    return p
end

function EM.Target(def)
    local f = EM.Frame(def)
    if f and EM.FrameRect(f) then return f, false end
    if f and not f._tmfProxy then
        -- A frame that exists but has no layout yet: give it one from the
        -- store so the mover has something to follow.
        EM.ApplyToFrame(def, f)
        if EM.FrameRect(f) then return f, false end
    end
    local p = Proxy(def)
    EM.ApplyToFrame(def, p)
    return p, true
end

--- Puts `frame` where the store says, following the element's kind.
function EM.ApplyToFrame(def, frame)
    if not frame then return end
    if def.applyTo then
        TMF.SafeCall("edit apply " .. def.key, def.applyTo, frame)
        return
    end
    local store = EM.Store(def, false)
    local default = EM.DefaultStore(def)
    if def.kind == "point" then
        local p = (type(store) == "table" and store.point) and store or default
        if type(p) ~= "table" then return end
        local point = p.point or "CENTER"
        local rel = p.relativePoint or p.anchor or point
        frame:ClearAllPoints()
        frame:SetPoint(point, UIParent, rel, tonumber(p.x) or 0, tonumber(p.y) or 0)
    else
        local L = LayoutEngine()
        if L and L.Apply then
            L.Apply(store, frame, default)
        end
    end
end

--- Re-places the real frame from the store (undo, reset, typed values).
function EM.ApplyElement(def)
    if def.apply then
        TMF.SafeCall("edit apply " .. def.key, def.apply)
    else
        local f = EM.Frame(def)
        if f and not (f.IsProtected and f:IsProtected() and TMF.InCombat()) then
            EM.ApplyToFrame(def, f)
        end
    end
    local p = proxies[def.key]
    if p then EM.ApplyToFrame(def, p) end
    if EM.active and EM.AttachMover then EM.AttachMover(def) end
end

--- Writes a position into the element's store, in the element's shape.
--- x, y are offsets in UIParent units from `anchor` (same point on the
--- frame and on the screen).
function EM.WriteStore(def, anchor, x, y, target)
    if def.write then
        TMF.SafeCall("edit save " .. def.key, def.write, anchor, x, y, target)
        return
    end
    local store = EM.Store(def, true)
    if not store then return end
    if def.kind == "point" then
        -- Legacy shape read by the module with SetPoint(point, UIParent,
        -- relativePoint, x, y): offsets in the frame's own units.
        local ratio = target and EM.ScaleRatio(target) or 1
        store.point, store.relativePoint = anchor, anchor
        store.x, store.y = x / ratio, y / ratio
        store.v, store.anchor, store.refW, store.refH, store.relTo, store.relPoint = nil, nil, nil, nil, nil, nil
    else
        local sw, sh = EM.ScreenSize()
        local L = LayoutEngine()
        store.v = (L and L.SCHEMA_VERSION) or 2
        store.point, store.anchor = anchor, anchor
        store.x, store.y = x, y
        store.refW, store.refH = sw, sh
        store.relativePoint, store.relPoint, store.relTo = nil, nil, nil
    end
end

--- Writes the current position of `target` (used after a module-owned
--- placement).
function EM.Persist(def, target, anchor)
    local l, b, w, h = EM.FrameRect(target)
    if not l then return end
    anchor = anchor or EM.PinnedAnchor(def) or EM.PickAnchor(l + w / 2, b + h / 2)
    local x, y = EM.OffsetsFor(anchor, l, b, w, h)
    EM.WriteStore(def, anchor, x, y, target)
end

-- ---------------------------------------------------------------------
-- Session, history
-- ---------------------------------------------------------------------
function EM.IsActive() return EM.active end
function EM.Session() return session end

local function RecordChange(def, before)
    if not session then return end
    local after = EM.Snapshot(def)
    if TMF.SameFlat(before, after) then return end
    session.undo[#session.undo + 1] = { key = def.key, before = before, after = after }
    if #session.undo > 100 then table.remove(session.undo, 1) end
    session.redo = {}
    session.changed[def.key] = true
    TMF.Fire("EDITMODE_HISTORY")
end

--- Moves an element to (left, bottom) of its mover rect and saves it.
--- The single path every move takes: drag, nudge, typed values, centre.
---
--- The store is written first and the frame is placed FROM it, the same
--- way the module will place it at the next login. Modules that guard
--- their frame (the minimap puts itself back unless it sits where its
--- store says) then see nothing to correct.
function EM.MoveElement(def, left, bottom, opts)
    opts = opts or {}
    if TMF.InCombat() then return false end
    local target, isProxy = EM.Target(def)
    if not target then return false end
    local before = opts.noHistory and nil or EM.Snapshot(def)
    left, bottom = EM.PixelRound(left), EM.PixelRound(bottom)
    local anchor = opts.anchor or EM.PinnedAnchor(def)

    if def.place then
        -- The element writes its own record from the mover rect; the frame
        -- (and its stand-in) are then placed from that record.
        TMF.SafeCall("edit place " .. def.key, def.place, left, bottom, anchor, target)
        EM.ApplyElement(def)
    else
        -- Mover rect -> frame rect (they differ when the mover covers a
        -- whole group drawn from a small anchor).
        local fl, fb, fw, fh = EM.FrameRect(target)
        local rl, rb = left, bottom
        if def.rect then
            local ok, ml, mb = pcall(def.rect)
            if ok and ml and fl then rl, rb = left + (fl - ml), bottom + (fb - mb) end
        end
        fw, fh = fw or 0, fh or 0
        anchor = anchor or EM.PickAnchor(rl + fw / 2, rb + fh / 2)
        if def.persist then
            -- The module computes its own record from where the frame is
            -- (unit frames tied to another frame, action bars...).
            EM.PlaceFrame(target, rl, rb, anchor)
            TMF.SafeCall("edit save " .. def.key, def.persist, target, anchor)
        else
            local x, y = EM.OffsetsFor(anchor, rl, rb, fw, fh)
            EM.WriteStore(def, anchor, x, y, target)
            if def.apply then
                TMF.SafeCall("edit apply " .. def.key, def.apply)
                if isProxy then EM.ApplyToFrame(def, target) end
            else
                EM.ApplyToFrame(def, target)
                if isProxy then
                    local real = EM.Frame(def)
                    if real and real ~= target then EM.ApplyToFrame(def, real) end
                end
            end
        end
    end
    if not opts.noHistory then RecordChange(def, before) end
    if EM.AttachMover then EM.AttachMover(def) end
    if EM.UpdateInspector then EM.UpdateInspector() end
    return true
end

function EM.ResetElement(def)
    if TMF.InCombat() then return end
    local before = EM.Snapshot(def)
    local d = EM.DefaultStore(def)
    if def.reset then
        TMF.SafeCall("edit reset " .. def.key, def.reset)
        EM.ApplyElement(def)
    else
        EM.Restore(def, d and TMF.Copy(d) or nil)
    end
    if EM.PinnedAnchor(def) then EM.SetPinnedAnchor(def, nil) end
    RecordChange(def, before)
    if EM.UpdateInspector then EM.UpdateInspector() end
end

function EM.Undo()
    if not session or #session.undo == 0 or TMF.InCombat() then return end
    local rec = table.remove(session.undo)
    local def = EM.elements[rec.key]
    if def then EM.Restore(def, rec.before) end
    session.redo[#session.redo + 1] = rec
    TMF.Fire("EDITMODE_HISTORY")
    if EM.UpdateInspector then EM.UpdateInspector() end
end

function EM.Redo()
    if not session or #session.redo == 0 or TMF.InCombat() then return end
    local rec = table.remove(session.redo)
    local def = EM.elements[rec.key]
    if def then EM.Restore(def, rec.after) end
    session.undo[#session.undo + 1] = rec
    TMF.Fire("EDITMODE_HISTORY")
    if EM.UpdateInspector then EM.UpdateInspector() end
end

function EM.CanUndo() return session and #session.undo > 0 or false end
function EM.CanRedo() return session and #session.redo > 0 or false end
function EM.ChangedCount()
    if not session then return 0 end
    local n = 0
    for _ in pairs(session.changed) do n = n + 1 end
    return n
end

--- Every element back to the defaults (one undo step per element).
function EM.ResetAll()
    if TMF.InCombat() then return end
    for _, def in ipairs(EM.list) do
        if EM.IsElementActive(def) and EM.ElementVisible(def) then EM.ResetElement(def) end
    end
end

-- ---------------------------------------------------------------------
-- Filter, selection
-- ---------------------------------------------------------------------
EM.filter = "all"

function EM.SetFilter(key)
    EM.filter = key or "all"
    if EM.selected then
        local def = EM.elements[EM.selected]
        if def and not EM.ElementVisible(def) then EM.Select(nil) end
    end
    if EM.RefreshMovers then EM.RefreshMovers() end
    TMF.Fire("EDITMODE_FILTER")
end

function EM.ElementVisible(def)
    if session and session.hidden[def.key] then return false end
    return EM.filter == "all" or def.group == EM.filter
end

function EM.HideMover(key)
    if not session then return end
    session.hidden[key] = true
    if EM.selected == key then EM.Select(nil) end
    if EM.RefreshMovers then EM.RefreshMovers() end
end

function EM.ShowAllMovers()
    if not session then return end
    session.hidden = {}
    if EM.RefreshMovers then EM.RefreshMovers() end
end

function EM.Select(key)
    if key and not EM.elements[key] then key = nil end
    EM.selected = key
    if EM.PaintMovers then EM.PaintMovers() end
    if EM.UpdateInspector then EM.UpdateInspector() end
    TMF.Fire("EDITMODE_SELECTION", key)
end

-- ---------------------------------------------------------------------
-- Previews and per-element hooks
-- ---------------------------------------------------------------------
local function RunHook(def, name)
    local fn = def[name]
    if fn then TMF.SafeCall("edit " .. name .. " " .. def.key, fn) end
end

-- Shared previews: one switch serving several elements (every unit
-- frame shows when the unit frames are unlocked, for instance).
EM.previewHooks = EM.previewHooks or {}

function EM.RegisterPreview(name, active, fn)
    EM.previewHooks[#EM.previewHooks + 1] = { name = name, active = active, fn = fn }
end

function EM.SetPreviews(on)
    if not session then return end
    on = on and true or false
    if session.previews == on then return end
    session.previews = on
    for _, hook in ipairs(EM.previewHooks) do
        local okA, isOn = true, true
        if hook.active then okA, isOn = pcall(hook.active) end
        -- Turning off always runs (the state may have changed meanwhile).
        if not on or (okA and isOn) then
            TMF.SafeCall("edit preview " .. hook.name, hook.fn, on)
        end
    end
    for _, def in ipairs(EM.list) do
        if def.preview then
            if on and EM.IsElementActive(def) then
                session.previewed = session.previewed or {}
                session.previewed[def.key] = true
                TMF.SafeCall("edit preview " .. def.key, def.preview, true)
            elseif not on and session.previewed and session.previewed[def.key] then
                session.previewed[def.key] = nil
                TMF.SafeCall("edit preview " .. def.key, def.preview, false)
            end
        end
    end
    -- Previews show frames whose own 1.x handles come up with them.
    if on and EM.Compat and EM.Compat.Suppress then EM.Compat.Suppress(true) end
    if EM.RefreshMovers then C_Timer.After(0.05, function() if EM.active then EM.RefreshMovers() end end) end
    TMF.Fire("EDITMODE_PREVIEWS", on)
end

function EM.PreviewsOn() return session and session.previews or false end

-- ---------------------------------------------------------------------
-- Open / close
-- ---------------------------------------------------------------------
local pendingOpen, reopenAfterCombat = false, false

function EM.Open()
    if EM.active then return end
    if TMF.InCombat() then
        pendingOpen = true
        TMF.Print(T("Le mode édition s'ouvrira à la fin du combat.", "Edit mode will open when combat ends."))
        return
    end
    pendingOpen = false
    if EM.EnsureUI then EM.EnsureUI() end

    session = {
        snapshot = {}, undo = {}, redo = {}, hidden = {}, changed = {},
        entered = {}, previews = false,
    }
    EM.active = true
    EM.selected = nil

    -- The settings window covers half the screen: it steps aside while
    -- editing and comes back afterwards.
    local cfg = _G.TomoModConfigFrame
    session.optionsWasOpen = cfg and cfg:IsShown() or false
    if session.optionsWasOpen and EM.Setting("hideOptions") then cfg:Hide() end

    for _, def in ipairs(EM.list) do
        if EM.IsElementActive(def) then
            session.snapshot[def.key] = EM.Snapshot(def)
            if def.enter then
                RunHook(def, "enter")
                session.entered[def.key] = true
            end
        end
    end

    if EM.Compat and EM.Compat.Enter then EM.Compat.Enter() end
    if EM.Setting("previews") then EM.SetPreviews(true) end

    if EM.ShowUI then EM.ShowUI() end
    if EM.RefreshMovers then EM.RefreshMovers() end
    -- Some modules lay their frames out on the next frame (previews,
    -- unlocked unit frames): follow them once they have settled.
    C_Timer.After(0.1, function() if EM.active and EM.RefreshMovers then EM.RefreshMovers() end end)

    TMF.Fire("EDITMODE_OPENED")
end

function EM.Close(commit)
    if not EM.active then return end
    if EM.EndDrag then EM.EndDrag(true) end

    if commit == false then
        for _, def in ipairs(EM.list) do
            if session.changed[def.key] then
                local snap = session.snapshot[def.key]
                if snap == false then snap = nil end
                EM.Restore(def, snap)
            end
        end
    end

    EM.Select(nil)
    EM.SetPreviews(false)
    for _, def in ipairs(EM.list) do
        if session.entered[def.key] and def.leave then RunHook(def, "leave") end
    end
    if EM.Compat and EM.Compat.Leave then EM.Compat.Leave() end
    if EM.HideUI then EM.HideUI() end

    local changed = EM.ChangedCount()
    local reopenOptions = session.optionsWasOpen and EM.Setting("hideOptions")
    session = nil
    EM.active = false

    if commit == false then
        TMF.Print(T("Mode édition fermé, modifications annulées.", "Edit mode closed, changes discarded."))
    elseif changed > 0 then
        TMF.Print(T("Disposition enregistrée (%d élément(s) déplacé(s)).", "Layout saved (%d element(s) moved)."), changed)
    end
    if reopenOptions then TMF.OpenOptions() end
    TMF.Fire("EDITMODE_CLOSED", commit ~= false)
end

function EM.Toggle()
    if EM.active then EM.Close(true) else EM.Open() end
end

-- Combat: PLAYER_REGEN_DISABLED fires before the lockdown starts, which is
-- the last moment protected frames can be touched. Close cleanly there
-- (previews off, unit watches back), then come back after the fight.
TMF.On("PLAYER_REGEN_DISABLED", function()
    if EM.active then
        reopenAfterCombat = EM.Setting("reopenAfterCombat") and true or false
        EM.Close(true)
        TMF.Print(T("Combat : mode édition mis en pause.", "Combat: edit mode paused."))
    end
end)

TMF.On("PLAYER_REGEN_ENABLED", function()
    if pendingOpen or reopenAfterCombat then
        reopenAfterCombat = false
        pendingOpen = false
        C_Timer.After(0.2, function()
            if not TMF.InCombat() and not EM.active then EM.Open() end
        end)
    end
end)

-- A loading screen rebuilds a lot of frames: close rather than track them.
TMF.On("PLAYER_LEAVING_WORLD", function()
    if EM.active then EM.Close(true) end
end)
