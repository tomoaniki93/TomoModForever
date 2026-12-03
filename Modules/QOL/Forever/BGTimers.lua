-- =====================================================================
-- BGTimers.lua -- battleground timers, in battlegrounds only (1.4.3)
-- =====================================================================
-- Idea from Capping (BigWigsMods, "All Rights Reserved: free to fork and
-- modify on GitHub, please ask us about anything else"): no code taken.
-- The game facts it documents (POI icon numbers, capture times, Forever's
-- Arathi Basin ticks, widget IDs) are used, the code is TMF's own.
--
-- Nothing runs outside a battleground: on entering one (instance type
-- "pvp") the events are registered, on leaving they are dropped and the
-- bars cleared.
--
--   Captures   a node being assaulted (Arathi Basin farm, Alterac Valley
--              tower or graveyard, Darkspear Islands camp...) gets a bar
--              counting down to its capture, in the colour of the side
--              taking it. The map's POI changes to its "contested" icon
--              (AREA_POIS_UPDATED); the bar goes when the icon changes
--              again (taken, or defended). 60 s in Arathi Basin and
--              Darkspear Islands, 300 s in Alterac Valley on Forever.
--   Flag       Warsong Gulch (12 s) and Darkspear Islands (23 s): after a
--              flag is captured, the time before the flags come back.
--   Final      Arathi Basin and Darkspear Islands: who wins, with what
--              score, and when, from the score widget. Forever's Arathi
--              Basin ticks each side on its own: +10 every 12, 9, 6, 3 s
--              for 1 to 4 bases, +30 every second for 5.
--
-- A click on a bar says it in the battleground chat ("Farm: 0:23").
-- =====================================================================

TomoMod_BGTimers = TomoMod_BGTimers or {}
local BG = TomoMod_BGTimers

local FONT  = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local POI_TEXTURE = 136441          -- Interface\Minimap\POIIcons
local IS_FR = GetLocale() == "frFR"

local function DB() return TomoModForeverDB and TomoModForeverDB.bgTimers end
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local function Secret(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s == true
end

local COLORS = {
    Alliance = { 0.25, 0.5, 1 },
    Horde    = { 0.95, 0.25, 0.2 },
    Other    = { 0.85, 0.7, 0.35 },
}

-- ---------------------------------------------------------------------
-- Battlegrounds (instance IDs)
-- ---------------------------------------------------------------------
local ZONES = {
    [529]  = { kind = "ab",  cap = 60 },          -- Arathi Basin
    [2107] = { kind = "ab",  cap = 60 },          -- Arathi Basin (new map)
    [30]   = { kind = "av",  cap = 300 },         -- Alterac Valley (300 s on Forever)
    [489]  = { kind = "wsg", flag = 12 },         -- Warsong Gulch
    [2106] = { kind = "wsg", flag = 12 },         -- Warsong Gulch (new map)
    [2997] = { kind = "dsi", cap = 60, flag = 23 }, -- Darkspear Islands (Forever)
}

-- Map POI icons showing a node under assault, and by whom.
local CONTESTED = {
    [4] = "Alliance",   [14] = "Horde",          -- graveyard
    [9] = "Alliance",   [12] = "Horde",          -- tower
    [17] = "Alliance",  [19] = "Horde",          -- mine
    [22] = "Alliance",  [24] = "Horde",          -- lumber mill
    [27] = "Alliance",  [29] = "Horde",          -- blacksmith
    [32] = "Alliance",  [34] = "Horde",          -- farm
    [37] = "Alliance",  [39] = "Horde",          -- stables
    [208] = "Alliance", [209] = "Horde",         -- market
    [213] = "Alliance", [214] = "Horde",         -- ruins
    [218] = "Alliance", [219] = "Horde",         -- shrine
}

-- "<player> captured the <faction> flag!" in the client's language.
local CAPTURED = { "captured the", "a pris le drapeau", "errungen!", "capturado", "capturou", "conquistato", "catturato" }

-- ---------------------------------------------------------------------
-- Bars
-- ---------------------------------------------------------------------
local anchor
local bars, pool = {}, {}

local function Fmt(t)
    t = math.max(0, math.floor(t + 0.5))
    return string.format("%d:%02d", math.floor(t / 60), t % 60)
end

local function Layout()
    local db = DB()
    table.sort(bars, function(a, b) return a.ends < b.ends end)
    local h, gap = db.height or 18, 2
    local up = db.growUp
    for i, b in ipairs(bars) do
        b:ClearAllPoints()
        local off = (i - 1) * (h + gap)
        if up then b:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", h + 2, off)
        else b:SetPoint("TOPLEFT", anchor, "TOPLEFT", h + 2, -off) end
    end
end

local function Release(b)
    b:Hide()
    b:SetScript("OnUpdate", nil)
    for i, x in ipairs(bars) do if x == b then table.remove(bars, i) break end end
    pool[#pool + 1] = b
    Layout()
end

local function Say(b)
    if not IsInInstance() then return end
    local msg = b.label .. " : " .. Fmt(b.ends - GetTime())
    if not pcall(SendChatMessage, msg, "INSTANCE_CHAT") then pcall(SendChatMessage, msg, "BATTLEGROUND") end
end

local function NewBar()
    local b = table.remove(pool)
    if b then return b end
    local db = DB()
    b = CreateFrame("StatusBar", nil, anchor)
    b:SetStatusBarTexture(WHITE)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(0, 0, 0, 0.6)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("RIGHT", b, "LEFT", -2, 0)
    b.name = b:CreateFontString(nil, "OVERLAY")
    b.name:SetFont(FONT, 11, "OUTLINE")
    b.name:SetPoint("LEFT", 4, 0)
    b.name:SetJustifyH("LEFT")
    b.time = b:CreateFontString(nil, "OVERLAY")
    b.time:SetFont(FONT, 11, "OUTLINE")
    b.time:SetPoint("RIGHT", -4, 0)
    b.name:SetPoint("RIGHT", b.time, "LEFT", -4, 0)
    b:EnableMouse(true)
    b:SetScript("OnMouseUp", function(self, btn) if btn == "LeftButton" then Say(self) end end)
    return b
end

local function OnUpdate(b)
    local left = b.ends - GetTime()
    if left <= 0 then Release(b) return end
    b:SetValue(left)
    b.time:SetText(Fmt(left))
end

local function Find(key)
    for _, b in ipairs(bars) do if b.key == key then return b end end
end

--- Starts (or restarts) the bar named key.
local function Start(key, label, duration, side, icon, coords)
    local db = DB()
    local b = Find(key)
    if not b then
        b = NewBar()
        bars[#bars + 1] = b
    end
    local w, h = db.width or 200, db.height or 18
    b:SetSize(w, h)
    b.icon:SetSize(h, h)
    b.key, b.label = key, label
    b.ends = GetTime() + duration
    b:SetMinMaxValues(0, duration)
    local c = COLORS[side] or COLORS.Other
    b:SetStatusBarColor(c[1], c[2], c[3], 0.85)
    b.name:SetText(label)
    b.icon:SetTexture(icon or POI_TEXTURE)
    if coords then b.icon:SetTexCoord(unpack(coords)) else b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    b:SetScript("OnUpdate", OnUpdate)
    b:Show()
    OnUpdate(b)
    Layout()
    return b
end

local function Stop(key)
    local b = Find(key)
    if b then Release(b) end
end

local function StopAll()
    for i = #bars, 1, -1 do Release(bars[i]) end
end

-- ---------------------------------------------------------------------
-- Captures (map POIs)
-- ---------------------------------------------------------------------
local zone
local lastIcon = {}

local function POICoords(icon)
    if not (C_Minimap and C_Minimap.GetPOITextureCoords) then return nil end
    local ok, l, r, t, b = pcall(C_Minimap.GetPOITextureCoords, icon)
    if ok and l then return { l, r, t, b } end
end

local function UpdatePOIs()
    local db = DB()
    if not (zone and zone.cap and db.captures ~= false) then return end
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return end
    local ok, ids = pcall(C_AreaPoiInfo.GetAreaPOIForMap, map)
    if not ok or type(ids) ~= "table" then return end
    for _, id in ipairs(ids) do
        local info = C_AreaPoiInfo.GetAreaPOIInfo(map, id)
        local name, icon = info and info.name, info and info.textureIndex
        if name and icon and not Secret(name) and not Secret(icon) then
            local prev = lastIcon[name]
            if prev ~= icon then
                lastIcon[name] = icon
                local side = CONTESTED[icon]
                -- The first look on entering only learns the map: a node
                -- already contested then has an unknown time left.
                if side and prev ~= nil then
                    Start("poi:" .. name, name, zone.cap, side, POI_TEXTURE, POICoords(icon))
                elseif not side then
                    Stop("poi:" .. name)
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------
-- Flag respawn
-- ---------------------------------------------------------------------
local function OnBGMessage(msg)
    local db = DB()
    if not (zone and zone.flag and db.flags ~= false) or type(msg) ~= "string" or Secret(msg) then return end
    local low = msg:lower()
    for _, w in ipairs(CAPTURED) do
        if low:find(w, 1, true) then
            Start("flag", T("Retour des drapeaux", "Flags back"), zone.flag, "Other", POI_TEXTURE, POICoords(45))
            return
        end
    end
end

-- ---------------------------------------------------------------------
-- Final score
-- ---------------------------------------------------------------------
-- Forever's Arathi Basin: points per second for 1 to 5 bases.
local AB_RATE = { 10 / 12, 10 / 9, 10 / 6, 10 / 3, 30 }
local SCORE_WIDGET, BASES_WIDGET = 7467, 1645

local sc = {}
local function ResetScore() sc = { aTime = 0, hTime = 0, aBases = -1, hBases = -1, prevA = -1, prevH = -1, last = nil } end
ResetScore()

local function ShowFinal(winner, aFinal, hFinal, secs)
    local key = "final"
    if secs <= 0 or secs >= 10000 then Stop(key) return end
    local label = string.format(T("Final : %d - %d", "Final: %d - %d"), aFinal, hFinal)
    local b = Find(key)
    -- Keep the bar when the forecast moves by a second or two.
    if b and b.label == label and math.abs((b.ends - GetTime()) - secs) < 3 then return end
    local icon = winner == "Horde" and 132485 or winner == "Alliance" and 132486 or 136001
    Start(key, label, secs, winner, icon)
end

local function Bases(t)
    local n = 0
    for _, ic in ipairs(t or {}) do if ic.iconState == 2 then n = n + 1 end end
    return n
end

-- Arathi Basin on Forever: each side ticks on its own.
local function ScoreAB()
    local W = C_UIWidgetManager
    local s = W.GetDoubleStatusBarWidgetVisualizationInfo and W.GetDoubleStatusBarWidgetVisualizationInfo(SCORE_WIDGET)
    local r = W.GetDoubleStateIconRowVisualizationInfo and W.GetDoubleStateIconRowVisualizationInfo(BASES_WIDGET)
    if not (s and r and s.leftBarMax and s.leftBarMax > 0 and r.leftIcons and r.rightIcons) then return end
    if Secret(s.leftBarValue) or Secret(s.rightBarValue) then return end
    local now, max = GetTime(), s.leftBarMax
    local a, h = s.leftBarValue, s.rightBarValue
    local aB, hB = Bases(r.leftIcons), Bases(r.rightIcons)
    -- When did each side last tick (or change its bases)?
    if aB == 0 then sc.aTime = 0 elseif a ~= sc.prevA or aB ~= sc.aBases then sc.aTime = now end
    if hB == 0 then sc.hTime = 0 elseif h ~= sc.prevH or hB ~= sc.hBases then sc.hTime = now end
    sc.prevA, sc.prevH, sc.aBases, sc.hBases = a, h, aB, hB
    local ar, hr = AB_RATE[aB] or 0, AB_RATE[hB] or 0
    local aLeft = ar > 0 and ((max - a) / ar - (sc.aTime > 0 and now - sc.aTime or 0)) or 10000
    local hLeft = hr > 0 and ((max - h) / hr - (sc.hTime > 0 and now - sc.hTime or 0)) or 10000
    aLeft, hLeft = math.max(0, math.min(10000, aLeft)), math.max(0, math.min(10000, hLeft))
    local function Round(v) return math.max(0, math.min(max - 10, 10 * math.floor((v + 5) / 10))) end
    if hLeft < aLeft then
        ShowFinal("Horde", Round(a + hLeft * ar), max, hLeft)
    elseif aLeft < hLeft then
        ShowFinal("Alliance", max, Round(h + aLeft * hr), aLeft)
    else
        ShowFinal("Other", max, max, aLeft)
    end
end

-- Other score widgets: the gain between two updates, and how often.
local function ScoreTicks()
    local W = C_UIWidgetManager
    local s = W.GetDoubleStatusBarWidgetVisualizationInfo and W.GetDoubleStatusBarWidgetVisualizationInfo(SCORE_WIDGET)
    if not (s and s.leftBarMax and s.leftBarMax > 0) or Secret(s.leftBarValue) or Secret(s.rightBarValue) then return end
    local now, max, a, h = GetTime(), s.leftBarMax, s.leftBarValue, s.rightBarValue
    if not sc.last then sc.last, sc.prevA, sc.prevH = now, a, h return end
    local dt = now - sc.last
    if dt < 0.5 then
        -- Second update of the same tick: the other side.
        if a ~= sc.prevA then sc.aInc = a - sc.prevA; sc.prevA = a end
        if h ~= sc.prevH then sc.hInc = h - sc.prevH; sc.prevH = h end
    else
        sc.every = math.floor(dt + 0.5)
        sc.aInc, sc.hInc = a - sc.prevA, h - sc.prevH
        sc.prevA, sc.prevH, sc.last = a, h, now
    end
    local ai, hi, ev = sc.aInc or 0, sc.hInc or 0, sc.every or 0
    -- A flag capture jumps the score: no forecast on that tick.
    if ai < 0 or hi < 0 or ai > 65 or hi > 65 or ev <= 0 then return end
    local aT = ai > 0 and math.ceil((max - a) / ai) or 10000
    local hT = hi > 0 and math.ceil((max - h) / hi) or 10000
    if hT < aT then ShowFinal("Horde", math.min(max, a + hT * ai), max, hT * ev)
    elseif aT < hT then ShowFinal("Alliance", max, math.min(max, h + aT * hi), aT * ev)
    else ShowFinal("Other", max, max, aT * ev) end
end

local function OnWidget(info)
    local db = DB()
    if not (zone and db.final ~= false and info) then return end
    local id = info.widgetID
    if Secret(id) then return end
    if zone.kind == "ab" and (id == SCORE_WIDGET or id == BASES_WIDGET) then ScoreAB()
    elseif zone.kind == "dsi" and id == SCORE_WIDGET then ScoreTicks() end
end

-- ---------------------------------------------------------------------
-- Entering and leaving battlegrounds
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
local inside = false

local BG_EVENTS = { "AREA_POIS_UPDATED", "UPDATE_UI_WIDGET", "CHAT_MSG_BG_SYSTEM_HORDE",
                    "CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_NEUTRAL" }

local function Leave()
    if not inside then return end
    inside, zone = false, nil
    for _, e in ipairs(BG_EVENTS) do ev:UnregisterEvent(e) end
    StopAll()
    wipe(lastIcon)
    ResetScore()
    if anchor then anchor:Hide() end
end

local function Enter()
    local db = DB()
    local _, kind = IsInInstance()
    local id = select(8, GetInstanceInfo())
    if not (db and db.enabled) or kind ~= "pvp" then Leave() return end
    local z = ZONES[id]
    if inside and zone == z then return end
    Leave()
    if not z then return end
    inside, zone = true, z
    for _, e in ipairs(BG_EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    anchor:Show()
    UpdatePOIs()
end

ev:SetScript("OnEvent", function(_, event, a1)
    if event == "AREA_POIS_UPDATED" then UpdatePOIs()
    elseif event == "UPDATE_UI_WIDGET" then OnWidget(a1)
    elseif event:find("^CHAT_MSG_BG_SYSTEM") then OnBGMessage(a1)
    else C_Timer.After(1, Enter) end    -- zone changes
end)

-- ---------------------------------------------------------------------
-- Anchor
-- ---------------------------------------------------------------------
local unlocked = false

local function Place()
    local db = DB()
    local p = db.position or {}
    anchor:ClearAllPoints()
    anchor:SetPoint(p.point or "TOPLEFT", UIParent, p.relativePoint or "TOPLEFT", p.x or 40, p.y or -260)
    anchor:SetScale(db.scale or 1)
    anchor:SetSize((db.width or 200) + (db.height or 18) + 2, db.height or 18)
end

local function Build()
    if anchor then return end
    anchor = CreateFrame("Frame", "TomoMod_BGTimersFrame", UIParent)   -- not the module's own global name
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor:RegisterForDrag("LeftButton")
    anchor:SetScript("OnDragStart", function(self) if unlocked then self:StartMoving() end end)
    anchor:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint(1)
        DB().position = { point = point, relativePoint = rel, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
    end)
    anchor.mover = anchor:CreateTexture(nil, "OVERLAY")
    anchor.mover:SetAllPoints()
    anchor.mover:SetColorTexture(0.78, 0.6, 0.3, 0.3)
    anchor.mover:Hide()
    Place()
    anchor:Hide()
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
--- Sample bars, for the layout mode and the options page.
function BG.Preview(on)
    Build()
    if on then
        anchor:Show()
        Start("poi:prev1", T("Ferme", "Farm"), 60, "Alliance", POI_TEXTURE, POICoords(32))
        Start("poi:prev2", T("Scierie", "Lumber Mill"), 42, "Horde", POI_TEXTURE, POICoords(24))
        Start("final", string.format(T("Final : %d - %d", "Final: %d - %d"), 2000, 1640), 185, "Alliance", 132486)
    else
        Stop("poi:prev1"); Stop("poi:prev2")
        if not inside then StopAll(); anchor:Hide() else Stop("final") end
    end
end

function BG.SetLocked(locked)
    Build()
    unlocked = not locked
    anchor:EnableMouse(unlocked)
    anchor.mover:SetShown(unlocked)
    BG.Preview(unlocked)
end

function BG.ApplySettings()
    local db = DB()
    if not db then return end
    Build()
    Place()
    for _, b in ipairs(bars) do
        b:SetSize(db.width or 200, db.height or 18)
        b.icon:SetSize(db.height or 18, db.height or 18)
    end
    Layout()
    if db.enabled then
        ev:RegisterEvent("PLAYER_ENTERING_WORLD")
        ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        Enter()
    else
        ev:UnregisterAllEvents()
        Leave()
    end
end

function BG.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    BG.ApplySettings()
end

function BG.Initialize()
    local db = DB()
    if not db then return end
    Build()
    if TomoMod_Movers and TomoMod_Movers.RegisterEntry then
        TomoMod_Movers.RegisterEntry({
            id       = "bgTimers",   -- 2.0 edit mode: native element of the same id
            label    = T("Minuteurs de champ de bataille", "Battleground timers"),
            unlock   = function() BG.SetLocked(false) end,
            lock     = function() BG.SetLocked(true) end,
            isActive = function() local d = DB(); return d and d.enabled end,
        })
    end
    BG.ApplySettings()
end
