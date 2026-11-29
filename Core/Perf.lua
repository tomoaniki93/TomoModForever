-- =====================================================================
-- Perf.lua -- which part of TMF costs what (/tmf perf), 1.4.3
-- =====================================================================
-- The game's profiler gives one figure for the whole addon. This tells
-- the modules apart, and lists the worst spikes with the module, the
-- script (OnEvent, OnUpdate, a timer) and the event that caused them.
--
-- How. Each module's Initialize is timed (Init.lua), and a module can
-- time any function of its own with PF.Wrap(module, label, fn). No global
-- of the game is ever replaced, not even for a moment: a global written
-- by addon code stays tainted for the session (see below).
-- While the measure is off, a wrapped function costs one extra call and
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
-- No global is ever replaced
-- ---------------------------------------------------------------------
-- The first builds swapped CreateFrame, hooksecurefunc, C_Timer.*,
-- TooltipDataProcessor.AddTooltipPostCall and LoadAddOn while TMF's files
-- loaded, then put the originals back. Putting them back is not enough: a
-- global written by addon code stays tainted for the whole session, and
-- the game's secure code that calls it afterwards is tainted too
-- (reports: SetPreferredGamepadInteractTarget, combat log
-- ClearEventFilters / AddEventFilter, CompactUnitFrame "secret number
-- while execution tainted by TomoModForever"). So there are no windows
-- any more: what is measured is each module's Initialize (Init.lua) and
-- whatever a module wraps itself with PF.Wrap.
local function Noop() end
PF.EndLoad, PF.BeginInit, PF.EndInit = Noop, Noop, Noop
PF._Install, PF._Uninstall = Noop, Noop

--- Initialize timing, called by Init.lua's safeInit.
function PF.Init(module, fn)
    local t = profile()
    local ok, err = fn()
    inits[module] = profile() - t
    return ok, err
end

-- ---------------------------------------------------------------------
-- Opening the settings window (always recorded, measure on or off)
-- ---------------------------------------------------------------------
-- The sub-addon load, the window and each page built, with the Lua memory
-- they added: a heavy page (many characters, profiles, a long list) or a
-- slow load shows here. collectgarbage("count") is cheap (no addon scan).
local menu = {}             -- { label, ms, kb, at }, last 30
local loads = {}            -- the sub-addon load: never pushed out

function PF.Note(label, msTaken, kb)
    local e = { label = label, ms = msTaken, kb = kb, at = GetTime() }
    if label:find("^load ") then loads[#loads + 1] = e return end
    menu[#menu + 1] = e
    if #menu > 30 then table.remove(menu, 1) end
end

--- Runs fn(...) and notes its time and memory under label; returns fn's
--- first two results.
function PF.Measure(label, fn, ...)
    local kb0 = collectgarbage("count")
    local t = profile()
    local a, b = fn(...)
    PF.Note(label, profile() - t, collectgarbage("count") - kb0)
    return a, b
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
    -- Entries are tables sorted by field, or plain numbers (inits):
    -- indexing a number threw "attempt to index field 'v'".
    local function val(v) if type(v) == "table" then return v[field] or 0 end return tonumber(v) or 0 end
    table.sort(list, function(a, b) return val(a.v) > val(b.v) end)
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
    if #menu > 0 or #loads > 0 then
        print(P .. T("Fenêtre d'options et mode Disposition (temps, mémoire Lua ajoutée) :",
                     "Settings window and Layout mode (time, Lua memory added):"))
        local all = {}
        for _, e in ipairs(loads) do all[#all + 1] = e end
        for _, e in ipairs(menu) do all[#all + 1] = e end
        for _, e in ipairs(all) do
            local kb = e.kb or 0
            local mem = e.kb == nil and "" or math.abs(kb) >= 1024 and string.format("%+.1f MB", kb / 1024) or string.format("%+d KB", math.floor(kb + 0.5))
            print(string.format("  %s  %s  %s  (%s)", ms(e.ms), mem, e.label,
                string.format(T("il y a %d s", "%d s ago"), math.floor(GetTime() - e.at))))
        end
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
