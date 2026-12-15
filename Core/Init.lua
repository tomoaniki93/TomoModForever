-- =====================================================================
-- Core/Init.lua -- start-up
-- ---------------------------------------------------------------------
--   ADDON_LOADED   settings loaded, defaults merged, migrations run
--   PLAYER_LOGIN   profiles, then every module in BOOT order, each one
--                  isolated (a module that fails cannot stop the others)
--
-- The slash commands live in Core/Slash.lua, the edit mode in
-- Core/EditMode, the settings window in the TomoModForever_Options addon.
-- =====================================================================

local addonName = ...
local TMF = _G.TomoModForever
local T = TMF.T
local L = TomoMod_L

-- =====================================================================
-- 1.x module registry (kept: modules still call it)
-- =====================================================================
TomoMod_Modules = TomoMod_Modules or {}

function TomoMod_RegisterModule(name, module)
    TomoMod_Modules[name] = module
    if TomoMod_Registry and TomoMod_Registry.Bind then
        TomoMod_Registry.Bind(name, module)
    end
end

function TomoMod_EnableModule(name)
    if not TomoModForeverDB or not TomoModForeverDB[name] then return end
    if not TomoModForeverDB[name].enabled then return end
    local module = TomoMod_Modules[name]
    if module and module.Enable then module:Enable() end
end

-- =====================================================================
-- Popups
-- =====================================================================
StaticPopupDialogs["TOMOMOD_SPEC_RELOAD"] = TomoMod_SecureReload.HookPopup({
    text = "|cffffd100TomoModForever|r\n" .. (L and L["msg_spec_changed_reload"] or "Spec changed. Reload UI to apply profile?"),
    button1 = OKAY or "OK",
    button2 = CANCEL or "Cancel",
    OnAccept = function() TomoMod_SecureReload.Reload() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
})

StaticPopupDialogs["TOMOMOD_MODULE_RELOAD"] = StaticPopupDialogs["TOMOMOD_MODULE_RELOAD"] or TomoMod_SecureReload.HookPopup({
    text = "|cffffd100TomoModForever|r\n" .. (L and L["msg_module_reload"] or "This change requires a UI reload to take effect.\nReload now?"),
    button1 = OKAY or "OK",
    button2 = CANCEL or "Cancel",
    OnAccept = function() TomoMod_SecureReload.Reload() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
})

-- =====================================================================
-- Boot order
-- =====================================================================
-- { name shown in /tmf perf and error reports, module global }
-- Order matters for a few pairs (the info panel after the minimap, the
-- quest dialogue before its book, unit frames before boss frames and the
-- castbars that hang under them).
local BOOT = {
    -- comfort and world
    { "Minimap", "TomoMod_Minimap" }, { "InfoPanel", "TomoMod_InfoPanel" },
    { "CursorRing", "TomoMod_CursorRing" }, { "CinematicSkip", "TomoMod_CinematicSkip" },
    { "AutoQuest", "TomoMod_AutoQuest" }, { "ObjectiveTracker", "TomoMod_ObjectiveTracker" },
    { "QuestTooltip", "TomoMod_QuestTooltip" }, { "QuestReward", "TomoMod_QuestReward" },
    { "GatherTips", "TomoMod_GatherTips" }, { "ManaBar", "TomoMod_ManaBar" },
    { "Fishing", "TomoMod_Fishing" }, { "ResourceGlow", "TomoMod_ResourceGlow" },
    { "MapMarkers", "TomoMod_MapMarkers" }, { "EdgeAlerts", "TomoMod_EdgeAlerts" },
    { "PartyQuests", "TomoMod_PartyQuests" }, { "Dialogue", "TomoMod_Dialogue" },
    { "DialogueBook", "TomoMod_DialogueBook" },
    -- WoW: Forever adventure tools
    { "Campfire", "TomoMod_Campfire" }, { "EdgeXP", "TomoMod_EdgeXP" },
    { "MissingBuffs", "TomoMod_MissingBuffs" }, { "AdventureTweaks", "TomoMod_AdventureTweaks" },
    { "MapReveal", "TomoMod_MapReveal" }, { "FlightTimer", "TomoMod_FlightTimer" },
    { "TransportTimes", "TomoMod_TransportTimes" }, { "BagAlert", "TomoMod_BagAlert" },
    { "AltItems", "TomoMod_AltItems" }, { "HunterKit", "TomoMod_HunterKit" },
    { "BGTimers", "TomoMod_BGTimers" }, { "FlightGames", "TomoMod_FlightGames" },
    { "Curveball", "TomoMod_Curveball" }, { "AuctionScan", "TomoMod_AuctionScan" },
    { "AuctionShop", "TomoMod_AuctionShop" }, { "AuctionSell", "TomoMod_AuctionSell" }, { "DotKill", "TomoMod_DotKill" },
    { "ThreatBar", "TomoMod_ThreatBar" }, { "Toasts", "TomoMod_Toasts" },
    { "TrainerReminder", "TomoMod_TrainerReminder" }, { "SpellRanks", "TomoMod_SpellRanks" },
    { "Bestiary", "TomoMod_Bestiary" }, { "HuntFeats", "TomoMod_HuntFeats" }, { "DungeonCodex", "TomoMod_DungeonCodex" },
    { "LootRoll", "TomoMod_LootRoll" }, { "Restock", "TomoMod_Restock" }, { "QuickBar", "TomoMod_QuickBar" },
    { "Mail", "TomoMod_Mail" }, { "CVarOptimizer", "TomoMod_CVarOptimizer" },
    { "RareAlert", "TomoMod_RareAlert" }, { "ReputationBar", "TomoMod_ReputationBar" },
    { "CooldownManager", "TomoMod_CooldownManager" },
    -- automations
    { "AddonDetect", "TomoMod_AddonDetect" }, { "AutoAcceptInvite", "TomoMod_AutoAcceptInvite" },
    { "AutoSkipRole", "TomoMod_AutoSkipRole" }, { "AutoSummon", "TomoMod_AutoSummon" },
    { "HideCastBar", "TomoMod_HideCastBar" }, { "BagMicroMenu", "TomoMod_BagMicroMenu" },
    { "AutoFillDelete", "TomoMod_AutoFillDelete" }, { "LustSound", "TomoMod_LustSound" },
    { "AFKDisplay", "TomoMod_AFKDisplay" }, { "FrameAnchors", "TomoMod_FrameAnchors" },
    { "Waypoint", "TomoMod_Waypoint" },
    -- interface skins
    { "ChatFrameSkin", "TomoMod_ChatFrameSkin" }, { "BagsV4", "TomoMod_BagSkin" },
    { "Triage", "TomoMod_Triage" }, { "GameMenuSkin", "TomoMod_GameMenuSkin" },
    { "BlizzardAuraFrames", "TomoMod_BlizzardAuraFrames" }, { "ActionBarSkin", "TomoMod_ActionBarSkin" },
    { "ActionBars", "TomoMod_ActionBars" }, { "TooltipSkin", "TomoMod_TooltipSkin" },
    { "GroupManagerSkin", "TomoMod_GroupManagerSkin" },
    -- frames
    { "UnitFrames", "TomoMod_UnitFrames" }, { "BossFrames", "TomoMod_BossFrames" },
    { "Nameplates", "TomoMod_Nameplates" }, { "ResourceBars", "TomoMod_ResourceBars" },
    { "Castbar", "TomoMod_Castbar" }, { "PartyFrames", "TomoMod_PartyFrames" },
    { "RaidFrames", "TomoMod_RaidFrames" }, { "ResurrectTracker", "TomoMod_ResurrectTracker" },
}
TMF.BOOT = BOOT

local failures = {}
TMF.bootFailures = failures

local function SafeInit(name, globalName)
    -- Blocked by the client: the module file already stood down.
    if TomoMod_Compat and TomoMod_Compat.IsInitBlocked(name) then return end
    local mod = _G[globalName]
    if type(mod) ~= "table" or type(mod.Initialize) ~= "function" then return end
    local function run()
        return xpcall(mod.Initialize, function(msg)
            return tostring(msg) .. "\n" .. debugstack(2)
        end)
    end
    local ok, err
    if TomoMod_Perf then ok, err = TomoMod_Perf.Init(name, run) else ok, err = run() end
    if not ok then
        failures[#failures + 1] = name
        TMF.Warn(T("Le module %s n'a pas pu démarrer : %s", "Module %s failed to start: %s"), name,
            tostring(err):match("^[^\n]*") or "?")
        local handler = geterrorhandler and geterrorhandler()
        if handler then handler("TomoModForever " .. name .. " Initialize: " .. tostring(err)) end
    end
end

-- =====================================================================
-- Login
-- =====================================================================
local function OnLogin()
    if not TomoModForeverDB then return end

    if TomoMod_Profiles then
        TomoMod_Profiles.EnsureProfilesDB()
        TomoMod_Profiles.InitSpecTracking()
        -- Content profiles prime their state without swapping anything:
        -- at login the active profile is the one that was saved.
        if TomoMod_Context then TomoMod_Context.Initialize() end
    end

    if TomoMod_Perf then TomoMod_Perf.Restore(); TomoMod_Perf.BeginInit() end
    for _, entry in ipairs(BOOT) do SafeInit(entry[1], entry[2]) end

    -- Binds every manifest to the global that implements it. Last on
    -- purpose: a module whose Initialize failed still reports its state.
    if TomoMod_Lifecycle and TomoMod_Lifecycle.Resolve then TomoMod_Lifecycle.Resolve() end

    -- One quiet line. The second one (where to report problems) only
    -- shows the first time a version is seen.
    local gui = TMF.GuiDB()
    if not gui.quietLogin then
        TMF.Print(T("%s chargé.  %s /tmf|r réglages   %s /tmf edit|r mode édition",
                    "%s loaded.  %s /tmf|r settings   %s /tmf edit|r edit mode"),
            TMF.version, "|cffffd100", "|cffffd100")
    end
    if gui.lastLoginVersion ~= TMF.version then
        gui.lastLoginVersion = TMF.version
        print("|cff8f8778" .. L["msg_report_issue"] .. "|r")
    end

    -- TomoMod and TomoModForever share Lua globals: running both makes
    -- each overwrite the other.
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("TomoMod") then
        TMF.Warn(L["msg_forever_conflict"])
    end

    -- Spells a player once added to the removed 1.x aura tracker.
    local rescue = TomoModForeverDB._auraTrackerRescue
    if type(rescue) == "table" and #rescue > 0 then
        local parts = {}
        for _, spellID in ipairs(rescue) do
            local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
            parts[#parts + 1] = name and (name .. " (" .. spellID .. ")") or tostring(spellID)
        end
        TMF.Print(L["at_rescue_header"])
        TMF.Print(L["at_rescue_list"], table.concat(parts, ", "))
        TMF.Print(L["at_rescue_hint"])
        TomoModForeverDB._auraTrackerRescue = nil
    end

    if TomoMod_WhatsNew then
        C_Timer.After(3, function() TomoMod_WhatsNew.TryShow() end)
    end

    if TomoMod_Perf then TomoMod_Perf.EndInit() end
    TMF.Fire("TMF_READY")
end

TMF.On("ADDON_LOADED", function(_, name)
    if name ~= addonName then return end
    -- TMF's files are all loaded: /tmf perf stops wrapping CreateFrame.
    if TomoMod_Perf then TomoMod_Perf.EndLoad() end
    TomoMod_InitDatabase()
end)

TMF.On("PLAYER_LOGIN", function() TMF.SafeCall("login", OnLogin) end)

TMF.On("PLAYER_SPECIALIZATION_CHANGED", function(_, unit)
    if unit ~= "player" or not TomoMod_Profiles then return end
    local newSpecID = TomoMod_Profiles.GetCurrentSpecID()
    if TomoMod_Profiles.OnSpecChanged(newSpecID) then
        StaticPopup_Show("TOMOMOD_SPEC_RELOAD")
    end
end)
