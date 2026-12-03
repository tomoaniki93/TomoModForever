-- =====================================================================
-- Modules/QOL/Forever/TransportTimes.lua -- boat, zeppelin and airship
-- departure times (1.4.2)
--
-- The timetable (TransportTimesData.lua, from ShortestPathForever) gives,
-- for each route, its loop length and when it calls at each dock. Where
-- the loop is NOW has to be learnt once: while the player rides, their
-- position is matched to the route's path every second, and the moment
-- of the loop it gives, set against the server clock, fixes the route's
-- "epoch" (server ms at the loop's start). From then on every departure
-- of that route is known, account-wide (TomoModForeverFlightDB.transport).
-- Same method as ShortestPathForever (cjber), written for TMF.
--
-- Also learnt from the group (addon messages, prefix "TMFT") and read
-- from ShortestPathForever's own save when it is installed: the newest
-- sighting wins. A server restart restarts the boats, so a sighting says
-- how old it is.
--
-- Shown in the map tooltip of each dock (MapMarkers.lua), and in a small
-- bar when the player stands near a dock (movable with /tmf layout).
-- /tmfboat prints what is known.
-- =====================================================================

TomoMod_TransportTimes = TomoMod_TransportTimes or {}
local TT = TomoMod_TransportTimes

local IS_FR = GetLocale and GetLocale() == "frFR"
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end

local PREFIX_CHAT = "|cffffd100TomoModForever|r "
local MSG = "TMFT"

-- Matching a ride (values of ShortestPathForever's model).
local NEAR        = 40      -- yd from the route's path
local AGREE       = 8000    -- ms: samples agreeing on one epoch
local MIN_SAMPLES = 10
local MIN_SPAN    = 30000   -- ms the agreeing samples must cover (a rider, not a passer-by)
local MIN_SPEED   = 12      -- yd/s: boats sail at 30, a running player makes 7
local CLEAR_LEAD  = 1.25    -- the winning route must beat the next one by this much
local RIDE_GAP    = 30000   -- ms without moving on a route: the ride is over
local FIT_EVERY   = 10
local MAX_SAMPLES = 300
local QUIET       = 600     -- s: a repeat ride this soon says nothing in the chat
-- Docks
local DOCK_MATCH  = 100     -- yd: a timetable stop belongs to a map dock
local BAR_RANGE   = 90      -- yd: near a dock, the bar shows
local OLD         = 86400   -- s: past a day, a time is marked as maybe off

local SOLID  = "Interface\\Buttons\\WHITE8X8"
local FONT   = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local FONT_B = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local BRONZE = { 0.545, 0.420, 0.247 }
local GOLD   = { 0.788, 0.635, 0.322 }
local YELLOW = { 1.000, 0.820, 0.000 }
local TEXT   = { 0.949, 0.922, 0.859 }
local DIM    = { 0.660, 0.620, 0.540 }
local GREEN  = { 0.550, 0.850, 0.400 }

local function Data() return TomoMod_TransportTimesData end
local function Opt() return TomoModForeverDB and TomoModForeverDB.flightTimer end
local function On(key)
    local o = Opt()
    return o ~= nil and o[key] ~= false
end
local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end

-- ---------------------------------------------------------------------
-- Clock: server time in ms. GetServerTime has whole seconds; GetTime
-- gives the fraction. The offset follows the server's second ticks.
-- ---------------------------------------------------------------------
local clockOffset
local function NowMs()
    local lead = GetServerTime() - GetTime()
    if not clockOffset or lead > clockOffset or clockOffset - lead > 2 then clockOffset = lead end
    return (GetTime() + clockOffset) * 1000
end
TT.NowMs = NowMs

-- ---------------------------------------------------------------------
-- Sightings: [route] = { epoch = server ms at loop start, seen = server s,
-- src = "ride" | "party" | "spf" }
-- ---------------------------------------------------------------------
local function Store()
    TomoModForeverFlightDB = TomoModForeverFlightDB or {}
    local db = TomoModForeverFlightDB
    if type(db.transport) ~= "table" then db.transport = {} end
    return db.transport
end

local listeners = {}
local function Changed() for _, fn in ipairs(listeners) do pcall(fn) end end
function TT.OnChange(fn) listeners[#listeners + 1] = fn end

-- The newest sighting of a route: TMF's, or ShortestPathForever's.
function TT.Anchor(route)
    local own = Store()[route]
    local spf = ShortestPathForeverDB and type(ShortestPathForeverDB.anchors) == "table" and ShortestPathForeverDB.anchors[route]
    if type(spf) == "table" and type(spf.epoch) == "number" and type(spf.seen) == "number"
        and (not own or spf.seen > own.seen) then
        return { epoch = spf.epoch, seen = spf.seen, src = "spf" }
    end
    return own
end

-- Keep a sighting if it is newer than the one held.
local Broadcast
local function Sighted(route, epoch, seen, src)
    if not (Data() and Data()[route]) or type(epoch) ~= "number" or type(seen) ~= "number" then return false end
    local held = Store()[route]
    if held and held.seen >= seen then return false end
    Store()[route] = { epoch = epoch, seen = seen, src = src }
    Changed()
    return true
end
TT.Sighted = Sighted

-- ---------------------------------------------------------------------
-- Timetable arithmetic
-- ---------------------------------------------------------------------
-- Next call of `stop` (a stops entry) at loop moment `phase`: docked now
-- (true, nil, departIn) or arriving (false, arriveIn, departIn), in ms.
local function Visit(r, stop, phase)
    local period = r.period
    local stay = (stop[5] - stop[4]) % period
    local since = (phase - stop[4]) % period
    if since < stay then return true, nil, stay - since end
    local arriveIn = (stop[4] - phase) % period
    return false, arriveIn, arriveIn + stay
end
TT.Visit = Visit

function TT.Format(ms)
    local s = math.max(0, math.ceil(ms / 1000))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function Near(c1, x1, y1, c2, x2, y2, r)
    return c1 == c2 and math.abs(x1 - x2) <= r and math.abs(y1 - y2) <= r
end

-- Every call made at the dock (continent c, world x / y): one entry per
-- route stopping there, with the stops it goes on to, and its times now.
function TT.Departures(c, x, y)
    local out, data = {}, Data()
    if not data then return out end
    local now, nowS = NowMs(), GetServerTime()
    for route, r in pairs(data) do
        for i, stop in ipairs(r.stops) do
            if Near(stop[1], stop[2], stop[3], c, x, y, DOCK_MATCH) then
                local to, seen = {}, { [i] = true }
                for k = 1, #r.stops - 1 do
                    local j = (i + k - 1) % #r.stops + 1
                    local s = r.stops[j]
                    if not Near(s[1], s[2], s[3], c, x, y, DOCK_MATCH) and not seen[j] then
                        seen[j] = true
                        to[#to + 1] = { s[1], s[2], s[3] }
                    end
                end
                local e = { route = route, kind = r.kind, faction = r.faction, to = to }
                local a = TT.Anchor(route)
                if a then
                    e.known = true
                    e.age = nowS - a.seen
                    e.docked, e.arriveIn, e.departIn = Visit(r, stop, (now - a.epoch) % r.period)
                end
                out[#out + 1] = e
                break
            end
        end
    end
    table.sort(out, function(a, b)
        if a.known ~= b.known then return a.known and true or false end
        return (a.departIn or 0) < (b.departIn or 0) or (a.departIn == b.departIn and a.route < b.route)
    end)
    return out
end

local KIND = {
    boat     = function() return T("Bateau", "Boat") end,
    zeppelin = function() return T("Zeppelin", "Zeppelin") end,
}
local function KindName(r) return (KIND[r.kind] or KIND.boat)() end

local function DestName(e)
    local MM = TomoMod_MapMarkers
    local names = {}
    for _, st in ipairs(e.to) do
        local n = MM and MM.ZoneName and MM.ZoneName(st)
        names[#names + 1] = n or "?"
    end
    return table.concat(names, ", ")
end
TT.DestName = DestName

local function Age(s)
    if s < 3600 then return string.format(T("%d min", "%d min"), math.max(1, math.floor(s / 60))) end
    if s < 86400 then return string.format(T("%d h", "%d h"), math.floor(s / 3600)) end
    return string.format(T("%d j", "%d d"), math.floor(s / 86400))
end

-- One line of text for a departure, and its colour.
function TT.Line(e)
    local dest = string.format(T("Vers %s", "To %s"), DestName(e))
    if not e.known then
        return dest, T("horaire inconnu", "time unknown"), DIM
    end
    local mark = e.age > OLD and "~" or ""
    if e.docked then
        return dest, mark .. string.format(T("à quai, part dans %s", "docked, leaves in %s"), TT.Format(e.departIn)), GREEN
    end
    return dest, mark .. string.format(T("arrive dans %s", "arrives in %s"), TT.Format(e.arriveIn)), YELLOW
end

-- Lines for the map tooltip of a dock (MapMarkers).
function TT.AddTooltip(tip, c, x, y)
    if not (On("transportTimes") and Data()) then return end
    local deps = TT.Departures(c, x, y)
    if #deps == 0 then return end
    tip:AddLine(" ")
    local unknown, old = false, false
    for _, e in ipairs(deps) do
        local left, right, col = TT.Line(e)
        local fac = e.faction == "A" and T(" (Alliance)", " (Alliance)") or e.faction == "H" and T(" (Horde)", " (Horde)") or ""
        tip:AddDoubleLine(left .. fac, right, TEXT[1], TEXT[2], TEXT[3], col[1], col[2], col[3])
        if not e.known then unknown = true elseif e.age > OLD then old = true end
    end
    if unknown then
        tip:AddLine(T("Horaire inconnu : prends ce trajet une fois, TMF l'apprend.", "Time unknown: ride it once and TMF learns it."), DIM[1], DIM[2], DIM[3], true)
    end
    if old then
        tip:AddLine(T("~ : horaire de plus d'un jour, un redémarrage du serveur a pu le décaler.", "~: time over a day old, a server restart may have shifted it."), DIM[1], DIM[2], DIM[3], true)
    end
end

-- ---------------------------------------------------------------------
-- Learning from a ride
-- ---------------------------------------------------------------------
local ride          -- { samples = { [route] = { {now, phases} } }, count, last, recorded }
local prev = {}

-- Moments of the loop at which the route passes within NEAR yd of the
-- point while sailing (a docked boat is still: its stop gives none).
local function Phases(r, c, x, y)
    local out
    local f = r.frames
    for i = 1, #f - 1 do
        local a, b = f[i], f[i + 1]
        if a[3] == c and not a[6] then
            local dx, dy = b[4] - a[4], b[5] - a[5]
            local len = dx * dx + dy * dy
            if len > 0 then
                local t = ((x - a[4]) * dx + (y - a[5]) * dy) / len
                if t > 0 and t < 1 then
                    local px, py = a[4] + t * dx - x, a[5] + t * dy - y
                    if px * px + py * py <= NEAR * NEAR then
                        out = out or {}
                        out[#out + 1] = a[2] + t * (b[1] - a[2])
                    end
                end
            end
        end
    end
    return out
end

-- The epoch most samples agree on, and how many do.
local function Fit(r, samples)
    local period, offs = r.period, {}
    for _, s in ipairs(samples) do
        for _, ph in ipairs(s.phases) do offs[#offs + 1] = { o = (s.now - ph) % period, now = s.now } end
    end
    local best, support = nil, 0
    for _, c in ipairs(offs) do
        local n, sum, first, last = 0, 0, math.huge, -math.huge
        for _, o in ipairs(offs) do
            local d = (o.o - c.o + period / 2) % period - period / 2
            if math.abs(d) <= AGREE / 2 then
                n, sum = n + 1, sum + d
                if o.now < first then first = o.now end
                if o.now > last then last = o.now end
            end
        end
        if n > support and last - first >= MIN_SPAN then best, support = (c.o + sum / n) % period, n end
    end
    if support < MIN_SAMPLES then return nil, support end
    return best, support
end

-- The route of the ride: the best fit, clearly ahead of the others
-- (Menethil's two Auberdine boats share their first leg).
local function Record(final)
    if not ride then return end
    local data, fits = Data(), {}
    for route, samples in pairs(ride.samples) do
        local epoch, support = Fit(data[route], samples)
        if epoch then fits[route] = { epoch = epoch, support = support } end
    end
    local best, runner
    for route, f in pairs(fits) do
        if not best or f.support > fits[best].support then
            runner = best and fits[best].support or runner
            best = route
        elseif not runner or f.support > runner then
            runner = f.support
        end
    end
    if not best or (runner and fits[best].support < CLEAR_LEAD * runner) then return end
    local now = GetServerTime()
    local held = Store()[best]
    local routine = held and now - held.seen < QUIET
    local first = ride.recorded ~= best
    ride.recorded = best
    local kept = Sighted(best, fits[best].epoch, now, "ride")
    -- The group hears it once found and once refined at the ride's end.
    if kept and (first or final) and Broadcast then Broadcast(best) end
    if kept and first and not routine then
        local r = data[best]
        local names = {}
        for _, s in ipairs(r.stops) do
            local MM = TomoMod_MapMarkers
            names[#names + 1] = (MM and MM.ZoneName and MM.ZoneName({ s[1], s[2], s[3] })) or "?"
        end
        print(PREFIX_CHAT .. string.format(T("Horaire appris : %s %s.", "Timetable learnt: %s %s."),
            KindName(r):lower(), table.concat(names, " - ")))
    end
end

local function Sample()
    local x, y, _, c = UnitPosition("player")
    if not (x and y and c) or Secret(x) or Secret(c) then return end
    local now = NowMs()
    local speed = 0
    if prev.c == c and prev.now and now > prev.now then
        speed = math.sqrt((x - prev.x) ^ 2 + (y - prev.y) ^ 2) * 1000 / (now - prev.now)
    end
    prev.now, prev.x, prev.y, prev.c = now, x, y, c
    local onTaxi = UnitOnTaxi and UnitOnTaxi("player")
    if speed >= MIN_SPEED and not onTaxi then
        local data, moved = Data(), false
        for route, r in pairs(data) do
            local ph = Phases(r, c, x, y)
            if ph then
                ride = ride or { samples = {}, count = 0 }
                local list = ride.samples[route] or {}
                ride.samples[route] = list
                list[#list + 1] = { now = now, phases = ph }
                if #list > MAX_SAMPLES then table.remove(list, 1) end
                moved = true
            end
        end
        if moved then
            ride.last = now
            ride.count = ride.count + 1
            if ride.count % FIT_EVERY == 0 then Record() end
        end
    end
    if ride and ride.last and now - ride.last > RIDE_GAP then
        Record(true)
        ride = nil
    end
end

-- ---------------------------------------------------------------------
-- Group sharing: "1A|route|epoch|seen"
-- ---------------------------------------------------------------------
local function Channel()
    if not (IsInGroup and IsInGroup()) then return nil end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
        and not (LE_PARTY_CATEGORY_HOME and IsInGroup(LE_PARTY_CATEGORY_HOME)) then
        return "INSTANCE_CHAT"
    end
    return IsInRaid and IsInRaid() and "RAID" or "PARTY"
end

local function Send(route)
    local a = Store()[route]
    local ch = Channel()
    if not (a and ch and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    pcall(C_ChatInfo.SendAddonMessage, MSG, string.format("1A|%d|%d|%d", route, math.floor(a.epoch + 0.5), a.seen), ch)
end

Broadcast = function(route)
    if On("transportShare") then Send(route) end
end

-- Everything known from rides and the group, one message apart.
local sharing = false
local function ShareAll()
    if sharing or not On("transportShare") or not Channel() then return end
    sharing = true
    local list, now = {}, GetServerTime()
    for route, a in pairs(Store()) do
        if now - a.seen < 7 * 86400 then list[#list + 1] = route end
    end
    for i, route in ipairs(list) do C_Timer.After(i * 0.4, function() Send(route) end) end
    C_Timer.After(#list * 0.4 + 1, function() sharing = false end)
end

local function OnMessage(prefix, msg, _, sender)
    if prefix ~= MSG or type(msg) ~= "string" or not On("transportShare") then return end
    local me = UnitName("player")
    if sender and me and Ambiguate and Ambiguate(sender, "short") == me then return end
    local route, epoch, seen = msg:match("^1A|(%d+)|(%d+)|(%d+)$")
    route, epoch, seen = tonumber(route), tonumber(epoch), tonumber(seen)
    if not (route and epoch and seen) or seen > GetServerTime() + 60 then return end
    Sighted(route, epoch, seen, "party")
end

-- ---------------------------------------------------------------------
-- Bar near a dock
-- ---------------------------------------------------------------------
local bar
local BAR_W, ROW_H = 300, 30

local function Edge(f, c, a)
    local t = f:CreateTexture(nil, "BORDER")
    t:SetTexture(SOLID)
    t:SetVertexColor(c[1], c[2], c[3], a or 1)
    return t
end

local function FS(parent, font, size, color, justify)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(font, size, "")
    f:SetShadowColor(0, 0, 0, 0.85)
    f:SetShadowOffset(1, -1)
    f:SetTextColor(color[1], color[2], color[3])
    if justify then f:SetJustifyH(justify) end
    return f
end

local function CreateBar()
    if bar then return bar end
    bar = CreateFrame("Frame", "TomoMod_TransportBar", UIParent)
    bar:SetSize(BAR_W, 40)
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:Hide()
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(SOLID)
    bg:SetVertexColor(0.06, 0.05, 0.04, 0.88)
    local top, bot, left, right = Edge(bar, BRONZE), Edge(bar, BRONZE), Edge(bar, BRONZE), Edge(bar, BRONZE)
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(1)
    bot:SetPoint("BOTTOMLEFT"); bot:SetPoint("BOTTOMRIGHT"); bot:SetHeight(1)
    left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(1)
    right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(1)
    bar.title = FS(bar, FONT_B, 11, YELLOW, "LEFT")
    bar.title:SetPoint("TOPLEFT", 8, -6)
    bar.title:SetPoint("TOPRIGHT", -8, -6)
    bar.rows = {}
    for i = 1, 4 do
        local r = CreateFrame("Frame", nil, bar)
        r:SetHeight(ROW_H)
        r:SetPoint("TOPLEFT", 6, -22 - (i - 1) * ROW_H)
        r:SetPoint("TOPRIGHT", -6, -22 - (i - 1) * ROW_H)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("TOPLEFT", 2, -2)
        r.left = FS(r, FONT, 10, TEXT, "LEFT")
        r.left:SetPoint("TOPLEFT", 22, -3)
        r.left:SetPoint("RIGHT", r, "CENTER", 20, 0)
        r.left:SetWordWrap(false)
        r.right = FS(r, FONT_B, 10, YELLOW, "RIGHT")
        r.right:SetPoint("TOPRIGHT", -2, -3)
        local sb = CreateFrame("StatusBar", nil, r)
        sb:SetPoint("BOTTOMLEFT", 22, 6)
        sb:SetPoint("BOTTOMRIGHT", -2, 6)
        sb:SetHeight(4)
        sb:SetStatusBarTexture(SOLID)
        sb:SetMinMaxValues(0, 1)
        local sbBg = sb:CreateTexture(nil, "BACKGROUND")
        sbBg:SetAllPoints()
        sbBg:SetTexture(SOLID)
        sbBg:SetVertexColor(BRONZE[1], BRONZE[2], BRONZE[3], 0.25)
        r.sb = sb
        bar.rows[i] = r
    end
    local U = TomoMod_Utils
    if U and U.SetupDraggable then
        U.SetupDraggable(bar, function()
            local o = Opt()
            if o and U.SaveFramePosition then
                o.transportPos = o.transportPos or {}
                U.SaveFramePosition(bar, o.transportPos)
            end
        end, T("Horaires des bateaux", "Boat times"))
    end
    return bar
end

local function PlaceBar()
    local o = Opt()
    local p = o and o.transportPos
    bar:ClearAllPoints()
    if p and p.point then
        bar:SetPoint(p.point, UIParent, p.relativePoint or p.point, p.x or 0, p.y or 0)
    else
        bar:SetPoint("TOP", UIParent, "TOP", 0, -200)
    end
end

-- Same pins as the map (MapMarkers), fallback the flight master icon.
local ICONS = { boat = "flightmasterferry", zeppelin = "vehicle-air-horde" }
local function SetIcon(tex, kind)
    local a = ICONS[kind] or ICONS.boat
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(a) then
        tex:SetAtlas(a)
    else
        tex:SetTexture("Interface\\Minimap\\Tracking\\FlightMaster")
    end
end

local nearDock     -- { c, x, y } while the player stands by a dock
local unlocked = false

local function FillBar()
    if not bar then return end
    local dock = nearDock
    if not dock and unlocked then
        bar.title:SetText(T("Horaires des bateaux", "Boat times"))
        for _, r in ipairs(bar.rows) do r:Hide() end
        bar:SetHeight(26 + ROW_H)
        return
    end
    if not dock then return end
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    mine = mine == "Alliance" and "A" or mine == "Horde" and "H" or nil
    local deps, shown = {}, 0
    for _, e in ipairs(TT.Departures(dock[1], dock[2], dock[3])) do
        if not e.faction or e.faction == mine then deps[#deps + 1] = e end
    end
    local MM = TomoMod_MapMarkers
    local here = MM and MM.ZoneName and MM.ZoneName({ dock[1], dock[2], dock[3] })
    bar.title:SetText(here and string.format(T("Départs : %s", "Departures: %s"), here) or T("Départs", "Departures"))
    local data = Data()
    for i, r in ipairs(bar.rows) do
        local e = deps[i]
        if e then
            shown = i
            local left, right, col = TT.Line(e)
            SetIcon(r.icon, e.kind)
            r.left:SetText(left)
            r.right:SetText(right)
            r.right:SetTextColor(col[1], col[2], col[3])
            -- The bar: the dwell running out at the dock, the boat coming otherwise.
            local period = data[e.route].period
            if e.known and e.docked then
                local stop
                for _, s in ipairs(data[e.route].stops) do
                    if Near(s[1], s[2], s[3], dock[1], dock[2], dock[3], DOCK_MATCH) then stop = s end
                end
                local stay = stop and (stop[5] - stop[4]) % period or 60000
                r.sb:SetValue(stay > 0 and e.departIn / stay or 0)
                r.sb:SetStatusBarColor(GREEN[1], GREEN[2], GREEN[3], 1)
            elseif e.known then
                r.sb:SetValue(1 - e.arriveIn / period)
                r.sb:SetStatusBarColor(GOLD[1], GOLD[2], GOLD[3], 1)
            else
                r.sb:SetValue(0)
            end
            r:Show()
        else
            r:Hide()
        end
    end
    bar:SetHeight(26 + math.max(1, shown) * ROW_H)
    if shown == 0 then bar:Hide() end
end

-- Which dock the player stands by, if any (world position).
local function DockHere()
    local x, y, _, c = UnitPosition("player")
    if not (x and c) or Secret(x) or Secret(c) then return nil end
    local data = Data()
    for _, r in pairs(data) do
        for _, s in ipairs(r.stops) do
            if Near(s[1], s[2], s[3], c, x, y, BAR_RANGE)
                and (s[2] - x) ^ 2 + (s[3] - y) ^ 2 <= BAR_RANGE * BAR_RANGE then
                return { s[1], s[2], s[3] }
            end
        end
    end
end

local function UpdateBar()
    if not On("transportBar") or not On("transportTimes") then
        if bar and not unlocked then bar:Hide() end
        return
    end
    local inInstance = IsInInstance and IsInInstance()
    nearDock = (not inInstance and not (UnitOnTaxi and UnitOnTaxi("player"))) and DockHere() or nil
    if nearDock or unlocked then
        CreateBar()
        if not bar:IsShown() then PlaceBar() end
        bar:Show()
        FillBar()
    elseif bar then
        bar:Hide()
    end
end

-- ---------------------------------------------------------------------
-- /tmfboat
-- ---------------------------------------------------------------------
local function Report()
    local data = Data()
    if not data then return end
    print(PREFIX_CHAT .. T("Horaires des bateaux et zeppelins :", "Boat and zeppelin times:"))
    local routes = {}
    for route in pairs(data) do routes[#routes + 1] = route end
    table.sort(routes)
    local now, nowS = NowMs(), GetServerTime()
    for _, route in ipairs(routes) do
        local r, a = data[route], TT.Anchor(route)
        local names = {}
        local MM = TomoMod_MapMarkers
        for _, s in ipairs(r.stops) do names[#names + 1] = (MM and MM.ZoneName and MM.ZoneName({ s[1], s[2], s[3] })) or "?" end
        local state
        if a then
            local docked, arriveIn, departIn = Visit(r, r.stops[1], (now - a.epoch) % r.period)
            state = string.format("|cff8cd966%s|r (%s, %s)  %s : %s", T("connu", "known"), a.src or "?", Age(nowS - a.seen),
                names[1], docked and string.format(T("à quai, part dans %s", "docked, leaves in %s"), TT.Format(departIn))
                    or string.format(T("arrive dans %s", "arrives in %s"), TT.Format(arriveIn)))
        else
            state = "|cff888888" .. T("inconnu : prends-le une fois", "unknown: ride it once") .. "|r"
        end
        print(string.format("  |cffffd100%d|r %s %s : %s", route, KindName(r), table.concat(names, " - "), state))
    end
    if ride then
        local parts = {}
        for route, samples in pairs(ride.samples) do parts[#parts + 1] = route .. " x" .. #samples end
        print("  " .. T("Traversée en cours : ", "Ride in progress: ") .. table.concat(parts, ", "))
    end
end
TT.Report = Report

-- ---------------------------------------------------------------------
-- Init
-- ---------------------------------------------------------------------
local ticker

function TT.ApplySettings()
    if not Data() then return end
    if On("transportTimes") then
        if not ticker then
            ticker = C_Timer.NewTicker(1, function()
                if not (IsInInstance and IsInInstance()) then pcall(Sample) end
                pcall(UpdateBar)
            end)
        end
    elseif ticker then
        ticker:Cancel()
        ticker = nil
        if bar and not unlocked then bar:Hide() end
    end
    if bar and bar:IsShown() then PlaceBar() end
end

function TT.Initialize()
    if not Data() then return end
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, MSG) end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("CHAT_MSG_ADDON")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:RegisterEvent("PLAYER_LEAVING_WORLD")
    local size = 0
    ev:SetScript("OnEvent", function(_, event, ...)
        if event == "CHAT_MSG_ADDON" then
            OnMessage(...)
        elseif event == "GROUP_ROSTER_UPDATE" then
            local n = GetNumGroupMembers and GetNumGroupMembers() or 0
            if n > size then C_Timer.After(3, ShareAll) end   -- someone joined: share what we know
            size = n
        elseif event == "PLAYER_LEAVING_WORLD" then
            if ride then Record(true) end                      -- a /reload or loading screen on board
        end
    end)
    local M = TomoMod_Movers
    if M and M.RegisterEntry then
        M.RegisterEntry({
            id       = "transport",   -- 2.0 edit mode: native element of the same id
            label    = T("Horaires des bateaux", "Boat times"),
            unlock   = function() unlocked = true; CreateBar(); PlaceBar(); bar:Show(); FillBar(); if bar.SetLocked then bar:SetLocked(false) end end,
            lock     = function() unlocked = false; if bar then if bar.SetLocked then bar:SetLocked(true) end; UpdateBar() end end,
            isActive = function() return On("transportTimes") and On("transportBar") end,
        })
    end
    SLASH_TOMOMODBOAT1 = "/tmfboat"
    SlashCmdList.TOMOMODBOAT = Report
    TT.ApplySettings()
end

-- Internals for the headless tests.
TT._Phases, TT._Fit, TT._Sample, TT._Record, TT._UpdateBar = Phases, Fit, Sample, Record, UpdateBar
function TT._Ride() return ride end
