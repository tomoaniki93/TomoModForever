-- =====================================================================
-- TomoMod Forge -- Edit (2.0 bridge)
-- ---------------------------------------------------------------------
-- 1.x had its own edit session here (grid, snap, overlays) for the spell
-- bars and the other "deep" elements. 2.0 has one edit mode for the whole
-- interface (Core/EditMode), so this file is now a bridge that keeps the
-- Forge API the modules call:
--
--   Providers  RegisterProvider(fn): fn(locked) still fires on every
--              open / close, so a module can lay out its dynamic set.
--   Overlays   AttachOverlay(f, onStop, onReset) turns `f` into an edit
--              mode element. onStop(x, y) still receives the CENTER
--              offset from UIParent's centre, as before.
--   Movables   RegisterMovable(frame, opts) likewise, for good.
--
-- The object AttachOverlay returns keeps the fields callers touched
-- (`_label:SetText`, `:Show()`, `:Hide()`), but the edit mode draws the
-- mover: Show / Hide only say whether the element takes part.
-- =====================================================================

local Forge = TomoMod_Forge
if not Forge then return end

local E = Forge.Edit or {}
Forge.Edit = E

local floor = math.floor

local providers = {}
local movables = {}
local counter = 0

local function TMF() return _G.TomoModForever end
local function EM()
    local t = TMF()
    return t and t.EditMode
end

-- Kept for callers: 2.0 snapping belongs to the edit mode.
function E.Snap(v) return v end

function E.CenterOffset(f)
    local hx, hy = f:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not hx or not ux then return end
    local r = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return floor(hx * r - ux + 0.5), floor(hy * r - uy + 0.5)
end

-- ---------------------------------------------------------------------
-- Element for a frame
-- ---------------------------------------------------------------------
local function KeyFor(f)
    if not f._forgeKey then
        counter = counter + 1
        f._forgeKey = "forge_" .. ((f.GetName and f:GetName()) or tostring(counter))
    end
    return f._forgeKey
end

local function Register(f, handle)
    local em = EM()
    if not em then return end
    local key = KeyFor(f)
    em.Register({
        key = key, group = "combat", order = 200 + (handle.order or 0),
        config = handle.config or "spellbars",
        label = function()
            local t = handle._label and handle._label:GetText()
            if t and t ~= "" then return t end
            return handle.labelText or "Element"
        end,
        frame = function() return f end,
        kind = "custom",
        active = function() return handle._wanted and true or false end,
        persist = function(frame)
            local x, y = E.CenterOffset(frame)
            if x and handle._onStop then handle._onStop(x, y) end
        end,
        snapshot = function()
            local x, y = E.CenterOffset(f)
            return x and { x = x, y = y } or nil
        end,
        restore = function(v)
            if v and v.x and handle._onStop then handle._onStop(v.x, v.y) end
        end,
        apply = function() end,
        reset = function()
            if handle._onReset then handle._onReset() elseif handle._onStop then handle._onStop(0, 0) end
        end,
    })
end

-- A stand-in for the 1.x overlay frame: callers set its label and show or
-- hide it; it never draws anything itself.
local function Handle(f)
    local h = f._forgeOverlay
    if h then return h end
    h = CreateFrame("Frame", nil, f)
    h:Hide()
    local label = h:CreateFontString(nil, "OVERLAY")
    label:SetFont(Forge.FONT, 11, "")
    h._label = label
    h.Show = function(self)
        self._wanted = true
        local em = EM()
        if em and em.active and em.RefreshMovers then em.RefreshMovers() end
    end
    h.Hide = function(self)
        self._wanted = false
        local em = EM()
        if em and em.active and em.RefreshMovers then em.RefreshMovers() end
    end
    h.IsShown = function(self) return self._wanted and true or false end
    f._forgeOverlay = h
    return h
end

function E.AttachOverlay(f, onStop, onReset)
    local h = Handle(f)
    h._onStop, h._onReset = onStop, onReset
    Register(f, h)
    return h
end

-- ---------------------------------------------------------------------
-- Registration
-- ---------------------------------------------------------------------
function E.RegisterProvider(fn)
    if type(fn) ~= "function" then return false end
    providers[#providers + 1] = fn
    local em = EM()
    if em and em.active then pcall(fn, false) end
    return true
end

-- opts = { label, onStop(x, y), onReset, minW, minH }
function E.RegisterMovable(frame, opts)
    if not frame or type(opts) ~= "table" or type(opts.onStop) ~= "function" then
        return false
    end
    for _, m in ipairs(movables) do
        if m.frame == frame then return false end
    end
    movables[#movables + 1] = { frame = frame, opts = opts }
    local h = E.AttachOverlay(frame, opts.onStop, opts.onReset)
    h.labelText = opts.label
    h._label:SetText(opts.label or "")
    h._minW, h._minH = opts.minW, opts.minH
    return true
end

-- ---------------------------------------------------------------------
-- Session: follows the edit mode
-- ---------------------------------------------------------------------
local function RunProviders(locked)
    for _, fn in ipairs(providers) do
        local ok, err = pcall(fn, locked)
        if not ok then
            print("|cffffd100TomoModForever|r Forge.Edit: provider error -- " .. tostring(err))
        end
    end
end

local function OnOpen()
    for _, m in ipairs(movables) do
        local h = m.frame._forgeOverlay
        local w, hh = m.frame:GetSize()
        if (w or 0) < (h and h._minW or 40) or (hh or 0) < (h and h._minH or 24) then
            m.frame:SetSize(math.max(w or 0, (h and h._minW) or 120), math.max(hh or 0, (h and h._minH) or 34))
        end
        m.frame:Show()
        if h then h._wanted = true end
    end
    RunProviders(false)
end

local function OnClose()
    RunProviders(true)
    for _, m in ipairs(movables) do
        local h = m.frame._forgeOverlay
        if h then h._wanted = false end
    end
end

local function Hook()
    local t = TMF()
    if not (t and t.Listen) then return false end
    t.Listen("EDITMODE_OPENED", OnOpen)
    t.Listen("EDITMODE_CLOSED", OnClose)
    return true
end
if not Hook() then
    -- Core/TMF.lua loads first; this only guards an unusual load order.
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self)
        if Hook() then self:UnregisterAllEvents() end
    end)
end

function E.IsLocked()
    local em = EM()
    return not (em and em.active)
end

function E.SetLocked(locked)
    local em = EM()
    if not em then return end
    if locked then
        if em.active then em.Close(true) end
    elseif not em.active then
        em.Open()
    end
end

function E.Toggle()
    local em = EM()
    if em then em.Toggle() end
end
