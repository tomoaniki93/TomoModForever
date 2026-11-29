-- =====================================================================
-- Modules/QOL/Forever/Fishing.lua -- fishing helpers (1.3.6)
--
--   Fishing key   one key for everything (Key Bindings > AddOns >
--                 TomoMod Forever): it equips a fishing pole from your bags
--                 when none is in hand, applies a lure when the pole has
--                 none (option), and casts. With Reel In (option), while the
--                 line is out the same key interacts with the bobber, which
--                 the game's soft targeting picks up: press it when it bites.
--   Double-click  pole in hand: a quick second right click on the world
--                 casts, or reels in while the line is out (out of combat).
--                 Soft interact is widened while fishing (60 yards, wide
--                 arc, hand icon on the bobber), given back afterwards.
--   Weapons back  (1.4.3) the weapons held before the pole are equipped
--                 again once you walk away from your fishing spot, or
--                 when a fight starts.
--   Sounds        while fishing, effects up, music and ambience down, so the
--                 splash is heard; everything goes back 20 seconds after the
--                 last cast, and at logout.
--
-- The key is a SecureActionButton (macro): its macro text is written out of
-- combat only (on bag / gear changes and right before each press). Override
-- bindings (Reel In, double-click) and the sound CVars are only touched out
-- of combat too, and always given back.
-- =====================================================================

TomoMod_Fishing = TomoMod_Fishing or {}
local FI = TomoMod_Fishing

local BUTTON_NAME = "TomoMod_FishingButton"
local BINDING     = "CLICK " .. BUTTON_NAME .. ":LeftButton"
local FISHING_ID  = 7620
local LURES = { 6533, 6811, 7307, 6532, 6530, 6529 }   -- best first
local SOUND_CVARS = { "Sound_EnableSFX", "Sound_SFXVolume", "Sound_MusicVolume", "Sound_AmbienceVolume" }
local SOUND_SET   = { Sound_EnableSFX = "1", Sound_SFXVolume = "1.0", Sound_MusicVolume = "0", Sound_AmbienceVolume = "0" }
local IDLE_RESTORE = 20

local IS_FR = GetLocale() == "frFR"
_G.BINDING_HEADER_TOMOMODFOREVER = "TomoMod Forever"
_G["BINDING_NAME_" .. BINDING] = IS_FR and "Pêche : équiper, appâter, lancer, ramener" or "Fishing: equip, lure, cast, reel in"

local function DB() return TomoModForeverDB and TomoModForeverDB.fishing end

local function Readable(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
end

local function FishingName()
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(FISHING_ID) end
    return GetSpellInfo and (GetSpellInfo(FISHING_ID)) or "Fishing"
end

local function ItemName(id)
    if C_Item and C_Item.GetItemNameByID then
        local n = C_Item.GetItemNameByID(id)
        if n then return n end
    end
    return GetItemInfo and (GetItemInfo(id)) or nil
end

local function IsPole(itemID)
    if not itemID then return false end
    local classID, subID
    if C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, _, _, c, s = C_Item.GetItemInfoInstant(itemID)
        classID, subID = c, s
    end
    return classID == 2 and subID == 20
end

local function PoleEquipped() return IsPole(GetInventoryItemID("player", 16)) end

local function BagItems()
    local list = {}
    local num = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    local get = C_Container and C_Container.GetContainerItemID or GetContainerItemID
    if not (num and get) then return list end
    for bag = 0, 4 do
        for slot = 1, (num(bag) or 0) do
            local id = get(bag, slot)
            if id then list[id] = true end
        end
    end
    return list
end

local function LureActive()
    local has = GetWeaponEnchantInfo and GetWeaponEnchantInfo()
    return has and true or false
end

-- ---------------------------------------------------------------------
-- The key
-- ---------------------------------------------------------------------
local button = CreateFrame("Button", BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
-- Both down and up: since the modern client, a binding click only acts on
-- the edge the "ActionButtonUseKeyDown" option picks (down by default), so a
-- button registered for one edge alone can do nothing. Exactly one of the
-- two runs the macro.
button:RegisterForClicks("AnyUp", "AnyDown")
button:Hide()

local function MacroText()
    local db = DB()
    local cast = "/cast " .. (FishingName() or "Fishing")
    if not PoleEquipped() then
        local items = BagItems()
        for id in pairs(items) do
            if IsPole(id) then
                local name = ItemName(id)
                if name then return "/equip " .. name end
            end
        end
        return cast
    end
    if db and db.lure and not LureActive() then
        local items = BagItems()
        for _, id in ipairs(LURES) do
            if items[id] then
                local name = ItemName(id)
                if name then return "/use " .. name .. "\n/use 16" end
            end
        end
    end
    return cast
end

local function Refresh()
    if InCombatLockdown() then return end
    if button:GetAttribute("type") ~= "macro" then button:SetAttribute("type", "macro") end
    button:SetAttribute("macrotext", MacroText())
end
button:SetScript("PreClick", Refresh)

-- ---------------------------------------------------------------------
-- Reel In: the key interacts while the line is out
-- ---------------------------------------------------------------------
local reelOwner = CreateFrame("Frame")
local reeling = false
-- Soft interact must reach the bobber: it lands well past the default
-- 10 yards and not always straight ahead.
-- The hand icon over the bobber shows it is targeted.
local INTERACT_SET = {
    SoftTargetInteract = "3", SoftTargetInteractArc = "2", SoftTargetInteractRange = "60",
    SoftTargetIconGameObject = "1", SoftTargetIconInteract = "1",
}

local function KeysOf(binding)
    local keys = { GetBindingKey(binding) }
    return keys
end

local function StartReel()
    local db = DB()
    if not (db and (db.reelIn or db.doubleClick)) or InCombatLockdown() then return end
    if GetCVar and SetCVar then
        if not db.savedInteract then
            db.savedInteract = {}
            for k in pairs(INTERACT_SET) do db.savedInteract[k] = GetCVar(k) end
        end
        for k, v in pairs(INTERACT_SET) do SetCVar(k, v) end
    end
    if db.reelIn then
        for _, key in ipairs(KeysOf(BINDING)) do SetOverrideBinding(reelOwner, true, key, "INTERACTTARGET") end
    end
    reeling = true
end

local pendingClear = false
local function StopReel()
    if not reeling then return end
    if InCombatLockdown() then pendingClear = true return end
    ClearOverrideBindings(reelOwner)
    reeling = false
end

-- ---------------------------------------------------------------------
-- Sounds
-- ---------------------------------------------------------------------
local restoreTimer

local function RestoreSession()
    local db = DB()
    if db and type(db.savedSound) == "table" and SetCVar then
        for k, v in pairs(db.savedSound) do SetCVar(k, v) end
        db.savedSound = nil
    end
    if db and type(db.savedInteract) == "table" and SetCVar and not InCombatLockdown() then
        for k, v in pairs(db.savedInteract) do SetCVar(k, v) end
        db.savedInteract = nil
    end
end

local function StartSounds()
    local db = DB()
    if not (db and db.sounds and GetCVar and SetCVar) then return end
    if not db.savedSound then
        db.savedSound = {}
        for _, k in ipairs(SOUND_CVARS) do db.savedSound[k] = GetCVar(k) end
    end
    for k, v in pairs(SOUND_SET) do SetCVar(k, v) end
end

local function ArmRestore()
    if restoreTimer then restoreTimer:Cancel() end
    restoreTimer = C_Timer.NewTimer(IDLE_RESTORE, function()
        restoreTimer = nil
        RestoreSession()
    end)
end

-- ---------------------------------------------------------------------
-- Double-click to cast
-- ---------------------------------------------------------------------
local dcOwner = CreateFrame("Frame")
local rightDownAt = 0
local dcSet = false

local function ClearDoubleClick()
    if dcSet and not InCombatLockdown() then
        ClearOverrideBindings(dcOwner)
        dcSet = false
    end
end

-- Clicks on the world only: no frame under the mouse.
local function OnWorld()
    if GetMouseFoci then
        local f = GetMouseFoci()[1]
        return f == nil or f == WorldFrame
    end
    local f = GetMouseFocus and GetMouseFocus()
    return f == nil or f == WorldFrame
end

local function OnMouseDown(mouse)
    if mouse == "RightButton" then rightDownAt = GetTime() end
end

-- A short right click on the world (not a camera drag) arms the next right
-- click for 0.4 s. Line out: that click interacts (reels in). Otherwise it
-- goes to the fishing key, down and up, so it acts whatever edge the client
-- uses.
local function OnMouseUp(mouse)
    local db = DB()
    if not (db and db.enabled and db.doubleClick) or mouse ~= "RightButton" then return end
    if dcSet or InCombatLockdown() or not PoleEquipped() then return end
    if GetTime() - rightDownAt > 0.25 or (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then return end
    if not OnWorld() then return end
    if reeling then
        SetOverrideBinding(dcOwner, true, "BUTTON2", "INTERACTTARGET")
    else
        Refresh()
        SetOverrideBindingClick(dcOwner, true, "BUTTON2", BUTTON_NAME)
    end
    dcSet = true
    C_Timer.After(0.4, ClearDoubleClick)
end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
local function IsFishingSpell(spellID)
    spellID = Readable(spellID)
    if not spellID then return false end
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
    return name ~= nil and name == FishingName()
end

-- ---------------------------------------------------------------------
-- [1.4.3] Weapons back after fishing
-- ---------------------------------------------------------------------
-- The weapons held before the pole (main hand, off hand) are kept per
-- character (TomoModForeverCharDB.fishingWeapons). Once the line is in,
-- they come back when you walk away from the spot where you last cast
-- (rearmDistance yards, for rearmDelay seconds), at once when a fight
-- starts (weapons can be swapped in combat), or after two idle minutes
-- when the game gives no position. A weapon you equip yourself in the
-- meantime cancels it.
local IDLE_REARM = 120
local castX, castY, lastCast = nil, nil, 0
local awaySince
local channeling = false

local function CharDB()
    if type(TomoModForeverCharDB) ~= "table" then TomoModForeverCharDB = {} end
    return TomoModForeverCharDB
end

local lastMH, lastOH   -- weapons in hand while no pole is

local function NoteWeapons()
    local mh = GetInventoryItemLink("player", 16)
    local mhID = GetInventoryItemID("player", 16)
    if mhID and IsPole(mhID) then
        local c = CharDB()
        if not c.fishingWeapons and (lastMH or lastOH) then
            c.fishingWeapons = { mh = lastMH, oh = lastOH }
        end
        return
    end
    lastMH, lastOH = mh, GetInventoryItemLink("player", 17)
    -- A weapon in hand that is not the pole: nothing to give back.
    CharDB().fishingWeapons = nil
end

local function LinkID(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

local function InBags(link)
    local id = LinkID(link)
    return id and BagItems()[id] and true or false
end

-- The global EquipItemByName is gone on this client: C_Item's. By item ID,
-- not by link: a link saved before the item was cached reads "[]" (no
-- name) and is not found by name.
local function Equip(link, slot)
    local fn = (C_Item and C_Item.EquipItemByName) or _G.EquipItemByName
    local id = LinkID(link)
    if not (fn and id) then return end
    pcall(fn, id, slot)
end

local function Rearm(reason)
    local saved = CharDB().fishingWeapons
    if not saved or not PoleEquipped() or channeling then return end
    if CursorHasItem and CursorHasItem() then return end
    awaySince = nil
    if saved.mh and InBags(saved.mh) then
        Equip(saved.mh, 16)
        if saved.oh then
            -- The off hand once the main hand is in place.
            C_Timer.After(0.4, function()
                if InBags(saved.oh) then Equip(saved.oh, 17) end
            end)
        end
    elseif saved.oh and InBags(saved.oh) then
        Equip(saved.oh, 17)
    end
    CharDB().fishingWeapons = nil
end
FI.Rearm = Rearm

local function Position()
    if not UnitPosition then return nil end
    local ok, y, x, _, instance = pcall(UnitPosition, "player")
    if ok and Readable(x) and Readable(y) then return x, y, instance end
end

local function NoteCastSpot()
    castX, castY = Position()
    lastCast = GetTime()
    awaySince = nil
end

local watch = CreateFrame("Frame")
local acc = 0
watch:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.5 then return end
    acc = 0
    local db = DB()
    if not (db and db.enabled and db.rearm ~= false) or channeling then return end
    if not CharDB().fishingWeapons or not PoleEquipped() then return end
    local x, y = Position()
    if x and castX then
        local d = math.sqrt((x - castX) ^ 2 + (y - castY) ^ 2)
        if d > (tonumber(db.rearmDistance) or 10) then
            awaySince = awaySince or GetTime()
            if GetTime() - awaySince >= (tonumber(db.rearmDelay) or 3) then Rearm("away") end
        else
            awaySince = nil
        end
    elseif lastCast > 0 and GetTime() - lastCast > IDLE_REARM then
        Rearm("idle")
    end
end)

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, a1, _, spellID)
    local db = DB()
    if event == "GLOBAL_MOUSE_DOWN" then OnMouseDown(a1) return end
    if event == "GLOBAL_MOUSE_UP" then OnMouseUp(a1) return end
    if event == "PLAYER_LOGOUT" then
        RestoreSession()
        return
    elseif event == "PLAYER_REGEN_DISABLED" then
        if db and db.enabled and db.rearm ~= false and db.rearmCombat ~= false then Rearm("combat") end
        return
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        NoteWeapons()
        Refresh()
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingClear then pendingClear = false; StopReel() end
        ClearDoubleClick()
        Refresh()
        return
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
        if not (db and db.enabled) or not IsFishingSpell(spellID) then return end
        if restoreTimer then restoreTimer:Cancel(); restoreTimer = nil end
        channeling = true
        NoteCastSpot()
        StartSounds()
        StartReel()
        ClearDoubleClick()
        return
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if not IsFishingSpell(spellID) then return end
        channeling = false
        lastCast = GetTime()
        -- Cast broken by an attack: the fight began while the line was out.
        if db and db.enabled and db.rearm ~= false and db.rearmCombat ~= false
           and UnitAffectingCombat and UnitAffectingCombat("player") then
            C_Timer.After(0.2, function() Rearm("combat") end)
        end
        -- Let the interact go through before the key casts again.
        C_Timer.After(0.3, function() StopReel(); Refresh() end)
        ArmRestore()
        return
    end
    Refresh()
end)

function FI.ApplySettings()
    local db = DB()
    if not (db and db.enabled) then
        StopReel()
        ClearDoubleClick()
        RestoreSession()
    end
    Refresh()
end

function FI.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    FI.ApplySettings()
end

-- ---------------------------------------------------------------------
-- [1.4.3] Where to fish for your skill (Tomo's table)
-- ---------------------------------------------------------------------
-- Four tiers by fishing skill, with the zones (uiMapID) that suit each.
-- The world map label of a zone gets a "Fishing 150-225 (Expert)" line
-- when you know Fishing (MapReveal.lua asks FI.ZoneHint), coloured for
-- your skill: red too low (catches get away), yellow right for you, grey
-- outgrown. The options page lists the zones advised for your skill.
local FISHING_LINE = 356
local FISHING_NAMES = { "fishing", "pêche", "angeln", "pesca", "pesca", "pesca" }

local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end

local TIERS = {
    { lo = 1,   hi = 75,  fr = "Apprenti",  en = "Apprentice",
      maps = { 1429, 1426, 1438, 1411, 1412, 1420, 2521 } },
    { lo = 75,  hi = 150, fr = "Compagnon", en = "Journeyman",
      maps = { 1453, 1455, 1457, 1454, 1456, 1458, 1413, 1432, 1439, 1436 } },
    { lo = 150, hi = 225, fr = "Expert",    en = "Expert",
      maps = { 1442, 1440, 1445 },
      notes = { [1440] = { "Lac Mystral", "Mystral Lake" } },
      tip = { "Appâts conseillés dès 150, sinon les prises s'échappent.", "Use lures from 150 on, or catches get away." } },
    { lo = 225, hi = 300, fr = "Artisan",   en = "Artisan",
      maps = { 1446, 1444, 1448, 1425, 1449, 1422, 1423 },
      notes = { [1446] = { "après la quête de Nat Pagle", "after Nat Pagle's quest" },
                [1444] = { "après la quête de Nat Pagle", "after Nat Pagle's quest" } },
      tip = { "Artisan s'apprend par la quête de Nat Pagle, au Marécage d'Âprefange.", "Artisan comes from Nat Pagle's quest, in Dustwallow Marsh." } },
}
FI.TIERS = TIERS

local tierOf = {}
for _, t in ipairs(TIERS) do
    for _, id in ipairs(t.maps) do tierOf[id] = t end
end

--- Fishing skill (rank, max), nil when not learned.
function FI.Skill()
    if GetProfessions and GetProfessionInfo then
        for _, idx in pairs({ GetProfessions() }) do
            if idx then
                local ok, _, _, rank, max, _, _, line = pcall(GetProfessionInfo, idx)
                if ok and line == FISHING_LINE and Readable(rank) then return rank, Readable(max) end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header, _, rank, _, _, max = GetSkillLineInfo(i)
            if type(name) == "string" and not header and Readable(rank) then
                local low = name:lower()
                for _, w in ipairs(FISHING_NAMES) do
                    if low == w then return rank, Readable(max) end
                end
            end
        end
    end
    return nil
end

function FI.TierName(t) return T(t.fr, t.en) end

function FI.ZoneName(id)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
    return info and info.name or tostring(id)
end

local function Note(t, id)
    local n = t.notes and t.notes[id]
    return n and T(n[1], n[2]) or nil
end

-- Colour of a tier for your skill.
local function TierColor(t, skill)
    if not skill then return "|cff8fd3ff" end
    if skill < t.lo then return "|cffff4040" end
    if skill >= t.hi then return "|cff9d9d9d" end
    return "|cffffd100"
end

--- Text for the world map label of a zone, nil when nothing to say.
function FI.ZoneHint(mapID)
    local db = DB()
    if not (db and db.zoneHints ~= false) then return nil end
    local t = tierOf[mapID]
    if not t then return nil end
    local skill = FI.Skill()
    if not skill then return nil end
    local note = Note(t, mapID)
    return string.format("%s%s %d-%d (%s)%s|r", TierColor(t, skill), T("Pêche", "Fishing"), t.lo, t.hi,
        FI.TierName(t), note and (" : " .. note) or "")
end

--- The tier for a skill (the last tier past 300).
function FI.TierFor(skill)
    skill = tonumber(skill) or 0
    for _, t in ipairs(TIERS) do
        if skill < t.hi then return t end
    end
    return TIERS[#TIERS]
end

--- "Zone, Zone (note), ..." for a tier.
function FI.TierZones(t)
    local out = {}
    for _, id in ipairs(t.maps) do
        local note = Note(t, id)
        out[#out + 1] = FI.ZoneName(id) .. (note and (" (" .. note .. ")") or "")
    end
    return table.concat(out, ", ")
end

function FI.TierTip(t) return t.tip and T(t.tip[1], t.tip[2]) or nil end

--- The key(s) bound to the fishing key, for the options page.
function FI.BoundKeys()
    local keys = KeysOf(BINDING)
    return #keys > 0 and table.concat(keys, ", ") or nil
end

function FI.Initialize()
    local db = DB()
    if not db then return end
    -- Sounds left changed by a crash: put them back.
    if db.savedSound or db.savedInteract then RestoreSession() end
    NoteWeapons()
    ev:RegisterEvent("PLAYER_LOGOUT")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("BAG_UPDATE_DELAYED")
    ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    ev:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
    ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
    ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
    -- The world frame does not get right clicks (camera): global mouse events.
    ev:RegisterEvent("GLOBAL_MOUSE_DOWN")
    ev:RegisterEvent("GLOBAL_MOUSE_UP")
    Refresh()
end
