-- =====================================================================
-- Core/TMF.lua -- TomoModForever 2.0 namespace
-- ---------------------------------------------------------------------
-- One table for everything the 2.0 shell shares: the settings window,
-- the edit mode, the installer and the slash commands.
--
--   TomoModForever            the namespace (global, one name)
--   TomoModForever.T(fr, en)  bilingual label, translated for the other
--                             locales by Locales/Locale_GUI.lua
--   .Print / .Warn            chat output with the addon prefix
--   .SafeCall(tag, fn, ...)   xpcall that reports WHAT failed and where
--   .AfterCombat(key, fn)     runs now, or once combat ends (deduplicated)
--   .On / .Off                one event frame for the whole shell
--   .Listen / .Fire           internal messages (EDITMODE_OPENED...)
--   .Get / .Set / .Default    dotted paths into TomoModForeverDB
--
-- The 1.x modules keep their own globals (TomoMod_*). Nothing here
-- replaces them: the shell talks to the modules, never the other way
-- round, so a module written for 1.x runs unchanged.
-- =====================================================================

local ADDON_NAME = ...

local TMF = _G.TomoModForever or {}
_G.TomoModForever = TMF

TMF.name = ADDON_NAME or "TomoModForever"

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
TMF.version = (GetMeta and GetMeta(TMF.name, "Version")) or "2.0.1"

local LOCALE = (GetLocale and GetLocale()) or "enUS"
TMF.locale = LOCALE
TMF.isFR = LOCALE == "frFR"

-- ---------------------------------------------------------------------
-- Text
-- ---------------------------------------------------------------------
-- French is written inline, English is the key the other four locales
-- translate (TomoMod_GUIL in Locales/Locale_GUI.lua and Locale_200.lua).
function TMF.T(fr, en)
    if _G.TomoMod_GUIT then return _G.TomoMod_GUIT(fr, en) end
    if TMF.isFR then return fr end
    return en or fr
end

TMF.PREFIX = "|cffffd100Tomo|r|cfff2ebdbMod|r |cffc9a252Forever|r"

function TMF.Print(msg, ...)
    if select("#", ...) > 0 then msg = string.format(msg, ...) end
    print(TMF.PREFIX .. "  " .. tostring(msg))
end

function TMF.Warn(msg, ...)
    if select("#", ...) > 0 then msg = string.format(msg, ...) end
    print(TMF.PREFIX .. "  |cffff7a5c" .. tostring(msg) .. "|r")
end

-- ---------------------------------------------------------------------
-- Errors
-- ---------------------------------------------------------------------
-- The handler receives the message first: debugstack() alone would say
-- where the xpcall was, never what went wrong (see the 1.x Init notes).
local function Handler(msg)
    local stack = debugstack and debugstack(2) or ""
    return tostring(msg) .. "\n" .. stack
end

function TMF.SafeCall(tag, fn, ...)
    if type(fn) ~= "function" then return false end
    -- Arguments go through a closure: plain Lua 5.1 xpcall takes none.
    local n, args = select("#", ...), { ... }
    local ok, a, b, c, d = xpcall(function() return fn(unpack(args, 1, n)) end, Handler)
    if not ok then
        TMF.Warn("%s : %s", tostring(tag), tostring(a):match("^[^\n]*") or "?")
        local h = geterrorhandler and geterrorhandler()
        if h then pcall(h, "TomoModForever " .. tostring(tag) .. ": " .. tostring(a)) end
        return false
    end
    return true, a, b, c, d
end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    -- Copy: a handler may unregister itself while the list is walked.
    local n = #list
    local snapshot = {}
    for i = 1, n do snapshot[i] = list[i] end
    for i = 1, n do
        local fn = snapshot[i]
        local ok, err = pcall(fn, event, ...)
        if not ok then
            local h = geterrorhandler and geterrorhandler()
            if h then pcall(h, "TomoModForever " .. event .. ": " .. tostring(err)) end
        end
    end
end)

function TMF.On(event, fn)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    end
    for i = 1, #list do if list[i] == fn then return fn end end
    list[#list + 1] = fn
    return fn
end

function TMF.Off(event, fn)
    local list = handlers[event]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == fn then table.remove(list, i) end
    end
    if #list == 0 then
        handlers[event] = nil
        pcall(eventFrame.UnregisterEvent, eventFrame, event)
    end
end

-- ---------------------------------------------------------------------
-- Internal messages
-- ---------------------------------------------------------------------
local listeners = {}

function TMF.Listen(message, fn)
    local list = listeners[message]
    if not list then list = {}; listeners[message] = list end
    list[#list + 1] = fn
    return fn
end

function TMF.Fire(message, ...)
    local list = listeners[message]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], message, ...)
        if not ok then
            local h = geterrorhandler and geterrorhandler()
            if h then pcall(h, "TomoModForever " .. message .. ": " .. tostring(err)) end
        end
    end
end

-- ---------------------------------------------------------------------
-- Combat gate
-- ---------------------------------------------------------------------
-- Protected frames refuse SetPoint, SetSize and Show in combat. Anything
-- that touches them goes through here: it runs now when it can, or once
-- PLAYER_REGEN_ENABLED fires. A key deduplicates repeated requests (a
-- slider dragged in combat queues one apply, not two hundred).
local queued, queueOrder = {}, {}

function TMF.InCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

function TMF.AfterCombat(key, fn)
    if not TMF.InCombat() then
        fn()
        return true
    end
    key = key or tostring(fn)
    if not queued[key] then queueOrder[#queueOrder + 1] = key end
    queued[key] = fn
    return false
end

TMF.On("PLAYER_REGEN_ENABLED", function()
    if #queueOrder == 0 then return end
    local order = queueOrder
    queueOrder = {}
    for _, key in ipairs(order) do
        local fn = queued[key]
        queued[key] = nil
        if fn then TMF.SafeCall("after combat " .. tostring(key), fn) end
    end
end)

-- ---------------------------------------------------------------------
-- Settings paths
-- ---------------------------------------------------------------------
local splitCache = {}
local function Split(path)
    local parts = splitCache[path]
    if parts then return parts end
    parts = {}
    for seg in string.gmatch(path, "[^%.]+") do
        parts[#parts + 1] = tonumber(seg) or seg
    end
    splitCache[path] = parts
    return parts
end
TMF.SplitPath = Split

local function Walk(root, path, create)
    if type(root) ~= "table" or type(path) ~= "string" then return nil end
    local parts = Split(path)
    local node = root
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

function TMF.DB() return _G.TomoModForeverDB end

function TMF.Get(path, root)
    local node, key = Walk(root or _G.TomoModForeverDB, path, false)
    if node == nil then return nil end
    return node[key]
end

function TMF.Set(path, value, root)
    local node, key = Walk(root or _G.TomoModForeverDB, path, true)
    if node then node[key] = value end
end

function TMF.Default(path)
    return TMF.Get(path, _G.TomoMod_Defaults)
end

function TMF.Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = TMF.Copy(x) end
    return out
end

-- Shallow equality for flat position tables (point, anchor, x, y...).
function TMF.SameFlat(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k, v in pairs(b) do if a[k] ~= v then return false end end
    return true
end

-- The shell's own settings: one table, created on first use.
function TMF.EditDB()
    local db = _G.TomoModForeverDB
    if type(db) ~= "table" then return {} end
    if type(db.editMode) ~= "table" then db.editMode = {} end
    return db.editMode
end

function TMF.GuiDB()
    local db = _G.TomoModForeverDB
    if type(db) ~= "table" then return {} end
    if type(db.configGUI) ~= "table" then db.configGUI = {} end
    return db.configGUI
end

-- ---------------------------------------------------------------------
-- Settings window entry points (the window lives in the LoadOnDemand
-- TomoModForever_Options addon; Core/OptionsLoader.lua loads it).
-- ---------------------------------------------------------------------
function TMF.OpenOptions(page)
    local C = _G.TomoMod_Config
    if not C then return end
    if page and C.OpenCategory then
        C.OpenCategory(page)
    elseif C.Show then
        C.Show()
    elseif C.Toggle then
        C.Toggle()
    end
end

function TMF.ToggleOptions()
    local C = _G.TomoMod_Config
    if C and C.Toggle then C.Toggle() end
end

function TMF.OpenInstaller(force)
    if _G.TomoMod_OpenInstaller then
        _G.TomoMod_OpenInstaller(force)
    elseif _G.TomoMod_Installer and _G.TomoMod_Installer.Show then
        _G.TomoMod_Installer.Show()
    end
end
