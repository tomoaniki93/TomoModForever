-- =====================================
-- RareAlert.lua — Rares de WoW Forever (refonte 1.4.3)
-- =====================================
-- L'ancienne version venait de TomoMod (retail) et ne lisait que les
-- vignettes de la minimap : les rares de Forever n'en ont presque pas.
-- Comme RareScanner, TMF reconnaît maintenant un rare par l'identifiant de
-- la créature (GUID) :
--   • barres de nom (NAME_PLATE_UNIT_ADDED), survol, cible ;
--   • vignettes, quand le jeu en montre une ;
--   • base de données RareData.lua (482 rares de Forever, tirés de
--     RareScanner), et en secours la classification du jeu
--     (UnitClassification « rare » / « rareelite »).
-- Une alerte par rare et par apparition : bannière (clic gauche : cible,
-- Tête de mort, point de route ; clic droit : ferme), son, ligne de chat
-- en option. Les rares vus et tués sont notés pour tout le compte, par
-- royaume (TomoModForeverFlightDB.rares), avec la fenêtre de réapparition
-- quand elle est connue. La carte (MapMarkers.lua) les affiche.
--
-- Notes :
--   • Bouton sécurisé (SecureActionButtonTemplate) : la macro de ciblage ne
--     peut être posée qu'HORS combat ; en combat, elle est posée à la sortie.
--   • Aucun OnUpdate : piloté par événements.
--   • Aucune arithmétique sur des valeurs secrètes.
-- =====================================

TomoMod_RareAlert = TomoMod_RareAlert or {}
local RA = TomoMod_RareAlert
local L  = TomoMod_L

local IS_FR = GetLocale and GetLocale() == "frFR"
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end

local SKULL    = 8        -- index du marqueur Tête de mort
local REALERT  = 300      -- s : un même rare ne re-sonne pas avant 5 min (sauf mort entre-temps)
local PREFIX   = "|cffffd100TomoModForever|r "

-- Atlas de vignettes « PNJ à tuer » (casse variable côté API).
local function IsRareAtlas(atlas)
    return type(atlas) == "string" and atlas:lower():find("vignettekill", 1, true) ~= nil
end

local function DB() return TomoModForeverDB and TomoModForeverDB.rareAlert end
local function Data() return TomoMod_RareData or {} end
local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end

-- État du module
local banner
local alerted = {}        -- npcID -> heure serveur de la dernière alerte
local pendingName, hideTimer, pendingHide, pendingShow
local current             -- { npc, guid, vignette } du rare affiché

local FONT = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"

local function BuildTargetMacro(name)
    return "/cleartarget\n/targetexact " .. (name or "") .. "\n/targetmarker " .. SKULL
end

-- =====================================
-- DONNÉES : identifiants, noms, mémoire des rares
-- =====================================
local function NpcID(guid)
    if type(guid) ~= "string" or Secret(guid) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end
RA.NpcID = NpcID

-- Nom localisé : celui que le client connaît (infobulle du PNJ), sinon
-- le nom anglais de la base.
local names = {}
function RA.Name(npc)
    if names[npc] then return names[npc] end
    local n
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, "unit:Creature-0-0-0-0-" .. npc .. "-0000000000")
        local line = ok and data and data.lines and data.lines[1]
        local text = line and line.leftText
        if type(text) == "string" and not Secret(text) and text ~= "" then n = text end
    end
    if n then names[npc] = n end
    local d = Data()[npc]
    return n or (d and d.n) or ("#" .. npc)
end

-- Mémoire par royaume : [npc] = { seen, killed, map, x, y }
local function Memory()
    TomoModForeverFlightDB = TomoModForeverFlightDB or {}
    local db = TomoModForeverFlightDB
    if type(db.rares) ~= "table" then db.rares = {} end
    local realm = (GetRealmName and GetRealmName()) or "?"
    if type(db.rares[realm]) ~= "table" then db.rares[realm] = {} end
    return db.rares[realm]
end

function RA.Record(npc) return Memory()[npc] end

local function MarkKilled(npc)
    if not npc then return end
    local m = Memory()
    local rec = m[npc] or {}
    local now = GetServerTime()
    if rec.killed and now - rec.killed < 60 then return end
    rec.killed = now
    m[npc] = rec
    alerted[npc] = nil
    if current and current.npc == npc then RA.HideAlert() end
    if TomoMod_MapMarkers and TomoMod_MapMarkers.Draw then pcall(TomoMod_MapMarkers.Draw) end
end
RA.MarkKilled = MarkKilled

local function Ago(s)
    if s < 120 then return T("à l'instant", "just now") end
    if s < 3600 then return string.format(T("il y a %d min", "%d min ago"), math.floor(s / 60)) end
    if s < 86400 then return string.format(T("il y a %d h", "%d h ago"), math.floor(s / 3600)) end
    return string.format(T("il y a %d j", "%d d ago"), math.floor(s / 86400))
end

--- Réapparition après la dernière mort connue : texte, et « encore mort ».
function RA.RespawnText(npc)
    local d, rec = Data()[npc], Memory()[npc]
    if not (rec and rec.killed) then return nil, false end
    local since = GetServerTime() - rec.killed
    local r = d and d.r
    if not r then
        if since < 300 then return T("tué à l'instant", "killed just now"), true end
        return nil, false
    end
    local lo, hi = r[1] - since, r[2] - since
    if hi <= 0 then return nil, false end
    if lo > 0 then
        local a, b = math.ceil(lo / 60), math.ceil(hi / 60)
        if a == b then return string.format(T("réapparaît dans %d min", "respawns in %d min"), a), true end
        return string.format(T("réapparaît dans %d à %d min", "respawns in %d to %d min"), a, b), true
    end
    return string.format(T("peut être revenu (au plus tard dans %d min)", "may be back (at the latest in %d min)"), math.ceil(hi / 60)), false
end

-- Lignes d'infobulle d'un rare (carte).
function RA.AddTooltip(tip, npc)
    local d = Data()[npc]
    local rec = Memory()[npc]
    local now = GetServerTime()
    if d and d.l then tip:AddLine(string.format(T("Niveau %d", "Level %d"), d.l), 0.9, 0.9, 0.9) end
    local resp, down = RA.RespawnText(npc)
    if rec and rec.killed then
        tip:AddLine(string.format(T("Tué %s", "Killed %s"), Ago(now - rec.killed)), 0.85, 0.45, 0.4)
    end
    if resp then
        local c = down and { 0.85, 0.45, 0.4 } or { 0.55, 0.85, 0.4 }
        tip:AddLine(resp, c[1], c[2], c[3], true)
    end
    if rec and rec.seen then tip:AddLine(string.format(T("Vu %s", "Seen %s"), Ago(now - rec.seen)), 0.75, 0.75, 0.75) end
    if d and d.r and not (rec and rec.killed) then
        local a, b = math.floor(d.r[1] / 60), math.floor(d.r[2] / 60)
        tip:AddLine(a == b and string.format(T("Réapparition : %d min", "Respawn: %d min"), a)
            or string.format(T("Réapparition : %d à %d min", "Respawn: %d to %d min"), a, b), 0.75, 0.75, 0.75)
    end
    if d and d.ev then tip:AddLine(T("Apparaît sur un événement ou une invocation.", "Brought by an event or a summon."), 0.75, 0.75, 0.75, true) end
    local n = d and d.z and RA.SpotCount(npc) or 0
    -- RareScanner note l'endroit où le rare a été repéré : souvent la
    -- position du JOUEUR (rare vu par sa barre de nom), pas celle du PNJ.
    -- Un rare qui patrouille (Bête des égouts dans les canaux) donne donc
    -- des points sur les quais, à portée de vue : ce ne sont pas des
    -- points d'apparition.
    if n > 1 then tip:AddLine(string.format(T("Repéré depuis %d endroits (survol)", "Spotted from %d places (hover)"), n), 0.6, 0.6, 0.6) end
end

-- Rares d'une carte de zone : { npc, x, y } (0-1), pour MapMarkers.
function RA.ForMap(mapID)
    local out = {}
    for npc, d in pairs(Data()) do
        local z = d.z and d.z[mapID]
        if z and z[1] and z[1] > 0 then out[#out + 1] = { npc = npc, x = z[1] / 10000, y = z[2] / 10000 } end
    end
    return out
end

function RA.Spots(npc, mapID)
    local d = Data()[npc]
    local z = d and d.z and d.z[mapID]
    local out = {}
    if z and type(z[3]) == "string" then
        for xs, ys in z[3]:gmatch("(%d%d%d%d)(%d%d%d%d)") do
            out[#out + 1] = { tonumber(xs) / 10000, tonumber(ys) / 10000 }
        end
    end
    return out
end

function RA.SpotCount(npc)
    local d = Data()[npc]
    local n = 0
    for _, z in pairs(d and d.z or {}) do n = n + math.floor(#(z[3] or "") / 8) end
    return n
end

--- Mort récemment (pas encore réapparu) : la carte l'affiche en gris.
function RA.IsDown(npc)
    local _, down = RA.RespawnText(npc)
    return down
end

-- =====================================
-- POSITION
-- =====================================
function RA.PositionBanner()
    if not banner then return end
    banner:ClearAllPoints()
    local d = DB()
    if d and d.position then
        banner:SetPoint(d.position.point or "CENTER", UIParent,
            d.position.relativePoint or "CENTER", d.position.x or 0, d.position.y or 0)
    else
        banner:SetPoint("TOP", UIParent, "TOP", 0, -220)
    end
    banner:SetScale((d and d.scale) or 1.0)
end

-- =====================================
-- BANNIÈRE
-- =====================================
local function CreateBanner()
    if banner then return banner end

    banner = CreateFrame("Button", "TomoMod_RareAlertBanner", UIParent,
        "SecureActionButtonTemplate, BackdropTemplate")
    banner:SetSize(290, 50)
    banner:SetFrameStrata("HIGH")
    banner:SetFrameLevel(200)
    banner:SetClampedToScreen(true)
    banner:SetMovable(true)
    banner:RegisterForDrag("LeftButton")
    banner:RegisterForClicks("AnyUp", "AnyDown")
    banner:Hide()

    banner:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 2,
    })
    banner:SetBackdropColor(0.075, 0.063, 0.050, 0.95)
    banner:SetBackdropBorderColor(0.788, 0.635, 0.322, 1)

    local icon = banner:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
    icon:SetSize(30, 30)
    icon:SetPoint("LEFT", banner, "LEFT", 9, 0)
    banner.icon = icon

    local title = banner:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT, 14, "OUTLINE")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 9, 1)
    title:SetPoint("RIGHT", banner, "RIGHT", -8, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    title:SetTextColor(0.949, 0.922, 0.859, 1)
    banner.title = title

    local sub = banner:CreateFontString(nil, "OVERLAY")
    sub:SetFont(FONT, 10, "")
    sub:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 9, 0)
    sub:SetPoint("RIGHT", banner, "RIGHT", -8, 0)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    sub:SetTextColor(0.788, 0.635, 0.322, 1)
    banner.sub = sub

    banner:SetAttribute("type1", "macro")
    banner:SetAttribute("type2", "closebanner")
    banner.closebanner = function() RA.HideAlert() end

    banner:SetScript("OnDragStart", function(self)
        if not InCombatLockdown() then self:StartMoving() end
    end)
    banner:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local d = DB(); if not d then return end
        local sx, sy = self:GetCenter()
        local px, py = UIParent:GetCenter()
        if sx and sy and px and py then
            d.position = { point = "CENTER", relativePoint = "CENTER", x = sx - px, y = sy - py }
        end
    end)

    banner:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.82, 0, 1)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM", 0, -4)
        GameTooltip:ClearLines()
        GameTooltip:AddLine(self.rareName or "Rare", 0.788, 0.635, 0.322)
        if self.npc then RA.AddTooltip(GameTooltip, self.npc) end
        GameTooltip:AddLine(L["rare_alert_tooltip"], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    banner:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.788, 0.635, 0.322, 1)
        GameTooltip:Hide()
    end)

    -- La cible ET le marqueur sont posés par la macro ; ici, seulement le
    -- point de route (non protégé). NE PAS appeler SetRaidTarget() → taint.
    banner:SetScript("PostClick", function(self, button)
        if button == "RightButton" then return end
        if not self.rareName then return end
        if self.mapID and self.x and self.y
           and TomoMod_Waypoint and TomoMod_Waypoint.NewWaypoint then
            TomoMod_Waypoint.NewWaypoint(self.rareName, self.mapID, self.x * 100, self.y * 100)
        end
    end)

    RA.PositionBanner()
    return banner
end

-- =====================================
-- AFFICHER / MASQUER
-- =====================================
local function StartHideTimer(d)
    if hideTimer then hideTimer:Cancel() end
    local dur = (d and d.duration) or 20
    hideTimer = C_Timer.NewTimer(dur, function()
        hideTimer = nil
        RA.HideAlert()
    end)
end

-- Position de l'alerte : celle de la vignette, sinon celle du joueur (le
-- rare est à portée de barre de nom), sur la carte de la zone.
local function WhereNow(vignetteGUID)
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    if vignetteGUID and C_VignetteInfo and C_VignetteInfo.GetVignettePosition then
        local pos = C_VignetteInfo.GetVignettePosition(vignetteGUID, mapID)
        if pos and pos.x and pos.y then return mapID, pos.x, pos.y end
    end
    local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
    if pos then
        local x, y = pos.x, pos.y
        if pos.GetXY then x, y = pos:GetXY() end
        if x and not Secret(x) then return mapID, x, y end
    end
    return mapID
end

--- info = { npc, name, level, elite, guid, vignette }
function RA.ShowAlert(info)
    local d = DB(); if not d then return end
    if not banner then CreateBanner() end

    current = { npc = info.npc, guid = info.guid, vignette = info.vignette }
    pendingHide = nil
    banner.npc = info.npc
    banner.rareName = info.name or (info.npc and RA.Name(info.npc)) or "Rare"
    banner.mapID, banner.x, banner.y = WhereNow(info.vignette)

    local parts = {}
    local lvl = info.level
    if (not lvl or lvl <= 0) and info.npc and Data()[info.npc] then lvl = Data()[info.npc].l end
    if lvl and lvl > 0 then parts[#parts + 1] = string.format(T("Niveau %d", "Level %d"), lvl) end
    parts[#parts + 1] = info.elite and T("Rare élite", "Rare elite") or "Rare"
    banner.title:SetText(banner.rareName)
    banner.sub:SetText(table.concat(parts, "  -  "))

    if d.sound ~= false then
        PlaySound((SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
    end
    if d.chat then
        local zone = banner.mapID and C_Map.GetMapInfo and C_Map.GetMapInfo(banner.mapID)
        local where = banner.x and string.format(" (%s %.1f, %.1f)", zone and zone.name or "", banner.x * 100, banner.y * 100) or ""
        print(PREFIX .. string.format(T("Rare repéré : %s%s", "Rare spotted: %s%s"), banner.rareName, where))
    end

    -- Frame sécurisée : Show() et SetAttribute interdits en combat.
    if InCombatLockdown() then
        pendingName = banner.rareName
        pendingShow = true
        return
    end
    banner:SetAttribute("macrotext", BuildTargetMacro(banner.rareName))
    pendingName = nil
    banner:Show()
    StartHideTimer(d)
end

function RA.HideAlert()
    if hideTimer then hideTimer:Cancel(); hideTimer = nil end
    if InCombatLockdown() then
        pendingHide = true
        return
    end
    pendingHide, pendingShow, current = nil, nil, nil
    if banner then banner:Hide() end
end

-- =====================================
-- DÉTECTION
-- =====================================
local function InDungeonOrRaid()
    local _, instanceType = IsInInstance()
    return instanceType == "party" or instanceType == "raid"
end

-- Un rare repéré (vivant) : note, et alerte si pas déjà fait récemment.
local function Spotted(info)
    local d = DB(); if not (d and d.enabled) then return end
    local npc = info.npc
    local m = Memory()
    local rec = m[npc] or {}
    local now = GetServerTime()
    rec.seen = now
    local mapID, x, y = WhereNow(info.vignette)
    if mapID and x then rec.map, rec.x, rec.y = mapID, math.floor(x * 1000 + 0.5) / 1000, math.floor(y * 1000 + 0.5) / 1000 end
    if rec.killed and now - rec.killed < 30 then return end   -- le corps encore là
    m[npc] = rec
    if alerted[npc] and now - alerted[npc] < REALERT then return end
    if current and current.npc == npc then return end
    alerted[npc] = now
    RA.ShowAlert(info)
end

-- Barre de nom, survol, cible.
local function CheckUnit(unit)
    if not (unit and UnitExists(unit)) then return end
    local isPlayer = UnitIsPlayer(unit)
    if Secret(isPlayer) or isPlayer then return end
    local npc = NpcID(UnitGUID(unit))
    if not npc then return end
    local known = Data()[npc] ~= nil
    local cls = UnitClassification(unit)
    if Secret(cls) then cls = nil end
    local rareCls = cls == "rare" or cls == "rareelite"
    if not (known or rareCls) then return end
    local dead = UnitIsDead(unit)
    if not Secret(dead) and dead then
        if known then MarkKilled(npc) end
        return
    end
    if not known then
        -- Hors base : seulement les rares hostiles du monde ouvert.
        local friend = UnitIsFriend("player", unit)
        if (not Secret(friend) and friend) or InDungeonOrRaid() then return end
    end
    local name = UnitName(unit)
    if Secret(name) then name = nil end
    local level = UnitLevel(unit)
    if Secret(level) then level = nil end
    Spotted({ npc = npc, name = name, level = level, elite = cls == "rareelite", guid = UnitGUID(unit) })
end
RA.CheckUnit = CheckUnit

local function OnVignette(vignetteGUID, onMinimap)
    if not (vignetteGUID and C_VignetteInfo and C_VignetteInfo.GetVignetteInfo) then return end
    if current and current.vignette == vignetteGUID and not onMinimap then RA.HideAlert(); return end
    if not onMinimap then return end
    local info = C_VignetteInfo.GetVignetteInfo(vignetteGUID)
    if not info then return end
    local npc = NpcID(info.objectGUID)
    if not npc then return end
    if not (Data()[npc] or (IsRareAtlas(info.atlasName) and not InDungeonOrRaid())) then return end
    Spotted({ npc = npc, name = info.name, vignette = vignetteGUID, guid = info.objectGUID })
end

-- =====================================
-- CONFIG HOOKS
-- =====================================
function RA.SetEnabled(enabled)
    if not enabled then RA.HideAlert() end
end

function RA.ApplySettings()
    if banner then RA.PositionBanner() end
    local d = DB()
    if d and not d.enabled then RA.HideAlert() end
    if TomoMod_MapMarkers and TomoMod_MapMarkers.Draw then pcall(TomoMod_MapMarkers.Draw) end
end

--- Aperçu (réglages) : la bannière avec un rare de la base.
function RA.Preview()
    local npc = 5830
    if not Data()[npc] then npc = next(Data()) end
    if not npc then return end
    RA.ShowAlert({ npc = npc, name = RA.Name(npc), elite = false })
end

-- =====================================
-- ÉVÉNEMENTS
-- =====================================
local function OnEvent(_, event, arg1, arg2)
    local d = DB()
    if event == "PLAYER_REGEN_ENABLED" then
        if pendingHide then RA.HideAlert(); return end
        if pendingShow and banner then
            pendingShow = nil
            banner:SetAttribute("macrotext", BuildTargetMacro(pendingName or banner.rareName))
            pendingName = nil
            banner:Show()
            StartHideTimer(d)
        end
        return
    end
    if event == "UNIT_HEALTH" then
        -- Mort d'un rare vue sur une unité suivie (cible, barre de nom...).
        -- Remplace le journal de combat : s'abonner à
        -- COMBAT_LOG_EVENT_UNFILTERED est protégé sur ce client
        -- (ADDON_ACTION_FORBIDDEN, même sous pcall).
        if not arg1 or Secret(arg1) then return end
        local dead = UnitIsDead(arg1)
        if Secret(dead) or not dead then return end
        local npc = NpcID(UnitGUID(arg1))
        if npc and Data()[npc] then MarkKilled(npc) end
        return
    end
    if not (d and d.enabled) then return end
    if event == "NAME_PLATE_UNIT_ADDED" then
        CheckUnit(arg1)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        CheckUnit("mouseover")
    elseif event == "PLAYER_TARGET_CHANGED" then
        CheckUnit("target")
    elseif event == "VIGNETTE_MINIMAP_UPDATED" then
        OnVignette(arg1, arg2)
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
        RA.HideAlert()
    end
end

-- /tmfrare : les rares de la zone et ce qu'on en sait.
local function Report()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local list = mapID and RA.ForMap(mapID) or {}
    local info = mapID and C_Map.GetMapInfo(mapID)
    print(PREFIX .. string.format(T("%d rare(s) connu(s) dans %s :", "%d known rare(s) in %s:"), #list, info and info.name or "?"))
    table.sort(list, function(a, b) return (Data()[a.npc].l or 0) < (Data()[b.npc].l or 0) end)
    local now = GetServerTime()
    for _, r in ipairs(list) do
        local d, rec = Data()[r.npc], Memory()[r.npc]
        local resp = RA.RespawnText(r.npc)
        local state = resp or (rec and rec.seen and string.format(T("vu %s", "seen %s"), Ago(now - rec.seen))) or ""
        print(string.format("  |cffffd100%s|r (%s)  %.1f, %.1f  %s", RA.Name(r.npc), d.l or "?", r.x * 100, r.y * 100, state))
    end
end

function RA.Initialize()
    if RA._ev then return end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED",
                         "VIGNETTE_MINIMAP_UPDATED", "UNIT_HEALTH",
                         "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED" }) do
        pcall(ev.RegisterEvent, ev, e)   -- un événement absent du client est ignoré
    end
    ev:SetScript("OnEvent", OnEvent)
    RA._ev = ev
    SLASH_TOMOMODRARE1 = "/tmfrare"
    SlashCmdList.TOMOMODRARE = Report
end
