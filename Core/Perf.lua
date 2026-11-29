-- =====================================================================
-- Perf.lua -- which part of TMF costs what (/tmf perf), 1.4.3
-- =====================================================================
-- The game's profiler gives one figure for the whole addon. This tells
-- the modules apart, and lists the worst spikes with the module, the
-- script (OnEvent, OnUpdate, a timer) and the event that caused them.
--
-- How. Only TMF's own code is ever wrapped:
--   * while TMF's files load, and while its modules initialise at login,
--     CreateFrame, C_Timer.After / NewTimer / NewTicker, hooksecurefunc
--     and TooltipDataProcessor.AddTooltipPostCall are wrapped.
--     Only TMF code runs during these two windows; the originals are put
--     back as soon as each window closes, so nothing of the game or of
--     other addons ever goes through these wrappers.
--   * a plain frame (no template) created directly by a TMF file in
--     those windows gets its own SetScript / HookScript: OnEvent and
--     OnUpdate handlers are wrapped, the module being the file that
--     created the frame. Frames from game templates, protected frames,
--     and anything the game itself makes (even when TMF called it) are
--     left alone; a game addon loading in a window sees the originals.
--   * the login window opens only when the measure is on.
--   * each module's Initialize is timed too (Init.lua).
-- While the measure is off, a wrapped handler costs one extra call and
-- one test. On: debugprofilestop() before and after each call.
--
-- /tmf perf          the report (top modules, worst spikes, slow inits)
-- /tmf perf on|off   start / stop measuring (no reload needed)
-- /tmf perf reset    clear the figures
-- =====================================================================

TomoMod_Perf = TomoMod_Perf or {}
local PF = TomoMod_Perf

local on = false
local stats = {}            -- [key] = { n, total, max, module }
local modules = {}          -- [module] = { n, total, max }
local spikes = {}           -- worst calls { ms, key, at }
local inits = {}            -- [module] = ms
local startedAt
local SPIKE_MIN, SPIKE_KEEP = 2, 15

local profile = debugprofilestop

-- ---------------------------------------------------------------------
-- Recording
-- ---------------------------------------------------------------------
local function Record(module, what, ms)
    local key = module .. "  " .. what
    local s = stats[key]
    if not s then s = { n = 0, total = 0, max = 0, module = module }; stats[key] = s end
    s.n, s.total = s.n + 1, s.total + ms
    if ms > s.max then s.max = ms end
    local m = modules[module]
    if not m then m = { n = 0, total = 0, max = 0 }; modules[module] = m end
    m.n, m.total = m.n + 1, m.total + ms
    if ms > m.max then m.max = ms end
    if ms >= SPIKE_MIN then
        local n = #spikes
        if n < SPIKE_KEEP or ms > spikes[n].ms then
            if n >= SPIKE_KEEP then spikes[n] = nil end
            spikes[#spikes + 1] = { ms = ms, key = key, at = GetTime() }
            table.sort(spikes, function(a, b) return a.ms > b.ms end)
        end
    end
end

local function Timed(module, script, fn)
    if type(fn) ~= "function" then return fn end
    if script == "OnEvent" then
        return function(self, event, ...)
            if not on then return fn(self, event, ...) end
            local t = profile()
            fn(self, event, ...)
            Record(module, "OnEvent " .. tostring(event), profile() - t)
        end
    end
    return function(...)
        if not on then return fn(...) end
        local t = profile()
        fn(...)
        Record(module, script, profile() - t)
    end
end

-- ---------------------------------------------------------------------
-- Which TMF file is calling
-- ---------------------------------------------------------------------
-- Shared helpers make frames for others: the module is the first file
-- up the stack that is not one of them.
local HELPERS = { Utils = true, Widgets = true, ForeverChrome = true, Perf = true }

-- The direct caller must be TMF code: a game function TMF called that
-- makes a frame or a timer of its own is never touched (wrapping the
-- game's callbacks would taint them).
local function Caller()
    local stack = debugstack(3, 8, 0) or ""
    local first, direct
    for line in stack:gmatch("[^\n]+") do
        if not line:find("Core[\\/]Perf%.lua") then
            local path = line:match("TomoModForever[\\/](.-)%.lua")
            local file = path and path:match("([^\\/]+)$")
            if direct == nil then
                direct = file and true or false
                if not direct then return nil end
            end
            if file and not file:find("^Forge") then
                if not HELPERS[file] then return file end
                first = first or file
            end
        end
    end
    return first
end

-- ---------------------------------------------------------------------
-- Wrappers (installed only during TMF's windows)
-- ---------------------------------------------------------------------
local origCreateFrame = CreateFrame
local origAfter, origNewTimer, origNewTicker

local function Instrument(frame, module)
    if type(frame) ~= "table" then return end
    local okP, protected = pcall(frame.IsProtected, frame)
    if okP and protected then return end
    local set, hook = frame.SetScript, frame.HookScript
    if set then
        frame.SetScript = function(self, script, fn, ...)
            if script == "OnEvent" or script == "OnUpdate" then fn = Timed(module, script, fn) end
            return set(self, script, fn, ...)
        end
    end
    if hook then
        frame.HookScript = function(self, script, fn, ...)
            if script == "OnEvent" or script == "OnUpdate" then fn = Timed(module, script, fn) end
            return hook(self, script, fn, ...)
        end
    end
end

local installed = false

-- A file that kept CreateFrame in a local during the window keeps this
-- wrapper: outside the windows it goes straight to the original.
local function WrappedCreateFrame(kind, name, parent, template, ...)
    local f = origCreateFrame(kind, name, parent, template, ...)
    -- Plain frames only: a frame from a game template is driven by the
    -- game's own code too, which must never call an addon's SetScript.
    if installed and template == nil then
        local module = Caller()
        if module then Instrument(f, module) end
    end
    return f
end

local function WrapTimer(orig, label)
    return function(duration, fn, ...)
        if not installed then return orig(duration, fn, ...) end
        local module = Caller()
        if module and type(fn) == "function" then fn = Timed(module, label, fn) end
        return orig(duration, fn, ...)
    end
end

local origHook, origPostCall

-- hooksecurefunc(name, fn) or hooksecurefunc(table, name, fn).
local function WrappedHook(a, b, c)
    local module = installed and Caller()
    if module then
        if c ~= nil then c = Timed(module, "hook " .. tostring(b), c)
        else b = Timed(module, "hook " .. tostring(a), b) end
    end
    if c ~= nil then return origHook(a, b, c) end
    return origHook(a, b)
end

local function WrappedPostCall(kind, fn, ...)
    local module = installed and Caller()
    if module then fn = Timed(module, "tooltip", fn) end
    return origPostCall(kind, fn, ...)
end

local origLoadAddOn, origGlobalLoad

-- A game addon loaded during a window must see the real functions: the
-- wrappers are taken off while it loads, then put back.
local function Uninstall() end   -- defined below
local function Guarded(orig)
    return function(...)
        PF._Uninstall()
        local a, b = orig(...)
        PF._Install()
        return a, b
    end
end

local function Install()
    if installed then return end
    installed = true
    if C_AddOns and C_AddOns.LoadAddOn then
        origLoadAddOn = C_AddOns.LoadAddOn
        C_AddOns.LoadAddOn = Guarded(origLoadAddOn)
    end
    if LoadAddOn then
        origGlobalLoad = LoadAddOn
        LoadAddOn = Guarded(origGlobalLoad)
    end
    origCreateFrame = CreateFrame
    CreateFrame = WrappedCreateFrame
    origHook = hooksecurefunc
    hooksecurefunc = WrappedHook
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
        origPostCall = TooltipDataProcessor.AddTooltipPostCall
        TooltipDataProcessor.AddTooltipPostCall = WrappedPostCall
    end
    if C_Timer then
        origAfter, origNewTimer, origNewTicker = C_Timer.After, C_Timer.NewTimer, C_Timer.NewTicker
        C_Timer.After = WrapTimer(origAfter, "timer")
        if origNewTimer then C_Timer.NewTimer = WrapTimer(origNewTimer, "timer") end
        if origNewTicker then C_Timer.NewTicker = WrapTimer(origNewTicker, "ticker") end
    end
end

Uninstall = function()
    if not installed then return end
    installed = false
    if origLoadAddOn then C_AddOns.LoadAddOn = origLoadAddOn; origLoadAddOn = nil end
    if origGlobalLoad then LoadAddOn = origGlobalLoad; origGlobalLoad = nil end
    CreateFrame = origCreateFrame
    hooksecurefunc = origHook
    if origPostCall then TooltipDataProcessor.AddTooltipPostCall = origPostCall end
    if C_Timer and origAfter then
        C_Timer.After, C_Timer.NewTimer, C_Timer.NewTicker = origAfter, origNewTimer, origNewTicker
    end
end

PF._Install, PF._Uninstall = Install, Uninstall

-- Window 1: TMF's files. Closed on TMF's ADDON_LOADED (Init.lua, and
-- here as a safety net).
Install()
PF.EndLoad = Uninstall
do
    local guard = origCreateFrame("Frame")
    guard:RegisterEvent("ADDON_LOADED")
    guard:SetScript("OnEvent", function(self, _, name)
        if name == "TomoModForever" then Uninstall(); self:UnregisterAllEvents() end
    end)
end
-- Window 2: the modules' Initialize at login (Init.lua). Whatever
-- happens in between, the originals are back on the next frame.
function PF.BeginInit()
    -- Only when the measure is on: no wrapper at all at login otherwise.
    if not on then return end
    Install()
    if origAfter then origAfter(0, Uninstall) end
end
PF.EndInit = Uninstall

--- Initialize timing, called by Init.lua's safeInit.
function PF.Init(module, fn)
    local t = profile()
    local ok, err = fn()
    inits[module] = profile() - t
    return ok, err
end

--- Wraps a function of TMF's that is not a frame script (tooltip hooks).
function PF.Wrap(module, label, fn) return Timed(module, label, fn) end

-- ---------------------------------------------------------------------
-- Report
-- ---------------------------------------------------------------------
local P = "|cffffd100TomoModForever|r "
local function T(fr, en) return GetLocale() == "frFR" and fr or en end
local function ms(v) return string.format("%.2f ms", v) end

local function Sorted(t, field, limit)
    local list = {}
    for k, v in pairs(t) do list[#list + 1] = { k = k, v = v } end
    table.sort(list, function(a, b) return (a.v[field] or a.v) > (b.v[field] or b.v) end)
    while #list > limit do list[#list] = nil end
    return list
end

function PF.Report()
    local span = startedAt and (GetTime() - startedAt) or 0
    print(P .. (on and T("Mesure en cours depuis ", "Measuring for ") .. string.format("%d s", span)
        or T("Mesure arrêtée. /tmf perf on pour la lancer.", "Not measuring. /tmf perf on to start.")))
    if next(modules) then
        print(P .. T("Modules les plus coûteux (total, appels, pire) :", "Costliest modules (total, calls, worst):"))
        for i, e in ipairs(Sorted(modules, "total", 10)) do
            print(string.format("  %d. %s  %s  x%d  %s", i, e.k, ms(e.v.total), e.v.n, ms(e.v.max)))
        end
        print(P .. T("Pires pics :", "Worst spikes:"))
        for i, s in ipairs(spikes) do
            if i > 10 then break end
            print(string.format("  %s  %s  (%s)", ms(s.ms), s.key,
                string.format(T("il y a %d s", "%d s ago"), math.floor(GetTime() - s.at))))
        end
        print(P .. T("Handlers les plus coûteux :", "Costliest handlers:"))
        for i, e in ipairs(Sorted(stats, "total", 8)) do
            print(string.format("  %d. %s  %s  x%d", i, e.k, ms(e.v.total), e.v.n))
        end
    end
    local slow = Sorted(inits, nil, 5)
    if #slow > 0 then
        local parts = {}
        for _, e in ipairs(slow) do parts[#parts + 1] = e.k .. " " .. ms(e.v) end
        print(P .. T("Initialisations les plus lentes : ", "Slowest initialisations: ") .. table.concat(parts, ", "))
    end
end

function PF.Reset()
    wipe(stats); wipe(modules); wipe(spikes)
    startedAt = on and GetTime() or nil
end

function PF.SetOn(v)
    on = v and true or false
    if TomoModForeverDB then TomoModForeverDB.perfOn = on end
    PF.Reset()
end

function PF.IsOn() return on end

--- /tmf perf [on|off|reset]
function PF.Slash(arg)
    arg = (arg or ""):lower()
    if arg == "on" then
        PF.SetOn(true)
        print(P .. T("Mesure lancée. Joue normalement, puis /tmf perf.", "Measuring. Play as usual, then /tmf perf."))
    elseif arg == "off" then
        PF.SetOn(false)
        print(P .. T("Mesure arrêtée.", "Measure stopped."))
    elseif arg == "reset" then
        PF.Reset()
        print(P .. T("Chiffres remis à zéro.", "Figures cleared."))
    else
        PF.Report()
    end
end

--- Picks the measure back up after a /reload when it was left on.
function PF.Restore()
    if TomoModForeverDB and TomoModForeverDB.perfOn then
        on = true
        startedAt = GetTime()
    end
end
