-- =====================================================================
-- Core/EditMode/Compat.lua -- bridges from 1.x to the 2.0 edit mode
-- ---------------------------------------------------------------------
-- * TomoMod_Movers keeps its 1.x API (RegisterEntry, Toggle,
--   IsUnlocked, SetUnlocked...): modules and other files of the suite
--   call it, and the chat and action bars hook it.
-- * A module's entry is "claimed" when the catalog describes the same
--   element natively: its unlock / lock then only serve as a preview.
--   Unclaimed entries (none in TMF itself, kept for the suite) are
--   unlocked with the session and keep their own movers.
-- * The 1.x drag overlays drawn by the modules are kept out of sight
--   while the 2.0 movers are shown, so every element looks the same.
-- =====================================================================

local TMF = _G.TomoModForever
local EM = TMF.EditMode
local U = _G.TomoMod_Utils

local Compat = EM.Compat or {}
EM.Compat = Compat

Compat.entries = Compat.entries or {}   -- id -> entry
Compat.order = Compat.order or {}
Compat.claimed = Compat.claimed or {}   -- id -> true
Compat.unlocked = {}                    -- id -> true for this session

-- Owners whose own movers stay visible (they do more than move: the TMF
-- action bars attach to each other, the animated HUD moves its parts).
Compat.keepOverlays = { "^TomoMod_ActionBar_", "^TomoMod_AnimHUD" }

local function EntryId(entry)
    return entry.id or tostring(entry.label or entry)
end

function Compat.Claim(id) Compat.claimed[id] = true end

function Compat.Entry(id) return Compat.entries[id] end

function Compat.Unlock(id)
    local e = Compat.entries[id]
    if e and e.unlock then TMF.SafeCall("unlock " .. id, e.unlock) end
end

function Compat.Lock(id)
    local e = Compat.entries[id]
    if e and e.lock then TMF.SafeCall("lock " .. id, e.lock) end
end

--- preview(on) built from a module's own unlock / lock.
function Compat.Preview(id, after)
    return function(on)
        if on then Compat.Unlock(id) else Compat.Lock(id) end
        if after then after(on) end
        if on then C_Timer.After(0, function() Compat.Suppress(true) end) end
    end
end

local function EntryActive(e)
    if e.feature and _G.TomoMod_Compat and _G.TomoMod_Compat.Blocked
        and _G.TomoMod_Compat.Blocked(e.feature) then
        return false
    end
    if not e.isActive then return true end
    local ok, v = pcall(e.isActive)
    return ok and v and true or false
end

-- ---------------------------------------------------------------------
-- 1.x API
-- ---------------------------------------------------------------------
local M = _G.TomoMod_Movers or {}
_G.TomoMod_Movers = M

function M.RegisterEntry(entry)
    if type(entry) ~= "table" then return end
    local id = EntryId(entry)
    if not Compat.entries[id] then Compat.order[#Compat.order + 1] = id end
    Compat.entries[id] = entry
    -- Registered while a session is open (a module initialised late).
    if EM.active and not Compat.claimed[id] and EntryActive(entry) and not Compat.unlocked[id] then
        Compat.unlocked[id] = true
        Compat.Unlock(id)
    end
end

function M.Toggle() EM.Toggle() end
function M.IsUnlocked() return EM.active and true or false end
function M.SetUnlocked(on)
    if on and not EM.active then EM.Open()
    elseif not on and EM.active then EM.Close(true) end
end
function M.Initialize() end
function M.GetGrid()
    return tonumber(EM.Setting("gridSize")) or 32, EM.Setting("grid") and "dimmed" or "disabled"
end
M.LAYOUT_ROUTES = M.LAYOUT_ROUTES or {}

-- Files that hooksecurefunc'd SetUnlocked (chat, TUI bridges) still hear
-- about every open and close, whatever started it.
TMF.Listen("EDITMODE_OPENED", function() pcall(M.SetUnlocked, true) end)
TMF.Listen("EDITMODE_CLOSED", function() pcall(M.SetUnlocked, false) end)

-- ---------------------------------------------------------------------
-- Session
-- ---------------------------------------------------------------------
function Compat.Enter()
    Compat.unlocked = {}
    for _, id in ipairs(Compat.order) do
        local e = Compat.entries[id]
        if e and not Compat.claimed[id] and EntryActive(e) then
            Compat.unlocked[id] = true
            Compat.Unlock(id)
        end
    end
    Compat.Suppress(true)
end

function Compat.Leave()
    for id in pairs(Compat.unlocked) do Compat.Lock(id) end
    Compat.unlocked = {}
    Compat.Suppress(false)
end

function Compat.LegacyCount()
    local n = 0
    for _ in pairs(Compat.unlocked) do n = n + 1 end
    return n
end

-- ---------------------------------------------------------------------
-- 1.x overlays kept out of sight
-- ---------------------------------------------------------------------
local suppressing = false

local function Kept(overlay)
    local owner = overlay._tmMoverLayerOwner or (overlay.GetParent and overlay:GetParent())
    for depth = 1, 3 do
        if not owner or owner == UIParent then break end
        local name = owner.GetName and owner:GetName()
        if name then
            for _, pattern in ipairs(Compat.keepOverlays) do
                if name:find(pattern) then return true end
            end
        end
        owner = owner.GetParent and owner:GetParent()
    end
    return false
end

local function Quiet(overlay)
    if not overlay then return end
    overlay._tmfQuiet = true
    if overlay.Hide then overlay:Hide() end
    if not overlay._tmfQuietHooked and overlay.HookScript then
        overlay._tmfQuietHooked = true
        overlay:HookScript("OnShow", function(self)
            if self._tmfQuiet and suppressing then self:Hide() end
        end)
    end
end

function Compat.Suppress(on)
    suppressing = on and true or false
    if not (U and U.ForEachMoverOverlay) then return end
    U.ForEachMoverOverlay(function(overlay)
        if suppressing then
            if not Kept(overlay) then Quiet(overlay) end
        else
            overlay._tmfQuiet = nil
        end
    end)
end

--- Hides the handles a module draws without registering them anywhere
--- (a tint texture called "mover", an "unlockBorder"...).
local FIELDS = { "dragFrame", "mover", "moverOverlay", "_moverOverlay", "unlockBorder", "_forgeOverlay" }
function Compat.QuietFields(frame)
    if not frame then return end
    for _, k in ipairs(FIELDS) do
        local o = frame[k]
        if type(o) == "table" and o.Hide then
            if o.HookScript then Quiet(o) else o:Hide() end
        end
    end
end

-- ---------------------------------------------------------------------
-- LayoutV41 (1.x precision layer) is gone: the edit mode owns pixel
-- snapping and nudging now. Modules only ever called it behind a guard.
-- ---------------------------------------------------------------------
_G.TomoMod_LayoutV41 = nil
