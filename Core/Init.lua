-- =====================================
-- Init.lua — Addon Initialization & Module System
-- =====================================

local addonName = ...
local mainFrame = CreateFrame("Frame")

-- =====================================
-- MODULE SYSTEM (backward compat)
-- =====================================
TomoMod_Modules = TomoMod_Modules or {}

function TomoMod_RegisterModule(name, module)
    TomoMod_Modules[name] = module
    -- Also hand the implementation to the manifest of the same name, so
    -- Core/ModuleRegistry.lua can reach a live module without every
    -- caller having to register twice. Modules with no manifest, and
    -- manifests no module ever registers against, both stay legal:
    -- Bind returns false and nothing else changes.
    if TomoMod_Registry and TomoMod_Registry.Bind then
        TomoMod_Registry.Bind(name, module)
    end
end

function TomoMod_EnableModule(name)
    if not TomoModForeverDB or not TomoModForeverDB[name] then return end
    if not TomoModForeverDB[name].enabled then return end
    local module = TomoMod_Modules[name]
    if module and module.Enable then
        module:Enable()
    end
end

local L = TomoMod_L

-- =====================================
-- STATIC POPUPS
-- =====================================
StaticPopupDialogs["TOMOMOD_SPEC_RELOAD"] = {
    text = "|cffffd100TomoModForever|r\n" .. (L and L["msg_spec_changed_reload"] or "Spec changed. Reload UI to apply profile?"),
    button1 = OKAY or "OK",
    button2 = CANCEL or "Cancel",
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["TOMOMOD_MODULE_RELOAD"] = {
    text = "|cffffd100TomoModForever|r\n" .. (L and L["msg_module_reload"] or "This change requires a UI reload to take effect.\nReload now?"),
    button1 = OKAY or "OK",
    button2 = CANCEL or "Cancel",
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- =====================================
-- SLASH COMMANDS
-- =====================================

-- /tmf since 1.2.6 (the addon's initials); /tm and /tomomod still work.
SLASH_TOMOMOD1 = "/tmf"
SLASH_TOMOMOD2 = "/tm"
SLASH_TOMOMOD3 = "/tomomod"
SlashCmdList["TOMOMOD"] = function(msg)
    -- Keep payloads and user labels intact; only command matching is folded.
    local rawMsg = (msg or ""):match("^%s*(.-)%s*$")
    msg = string.lower(rawMsg)

    if msg == "perf" or msg:match("^perf%s") then
        if TomoMod_Perf then TomoMod_Perf.Slash(msg:match("^perf%s+(%S+)")) end
        return
    elseif msg == "maplevels" or msg == "niveaux" then
        if TomoMod_MapReveal and TomoMod_MapReveal.DebugLevels then TomoMod_MapReveal.DebugLevels() end
        return
    elseif msg:match("^ranks") or msg:match("^rangs") then
        if TomoMod_SpellRanks and TomoMod_SpellRanks.Slash then
            TomoMod_SpellRanks.Slash(msg:match("^%a+%s+(.+)$"))
        end
        return
    elseif msg == "triage" or msg == "tri" then
        if TomoMod_Triage and TomoMod_Triage.Debug then TomoMod_Triage.Debug() end
        return
    elseif msg == "flight" or msg == "vol" then
        if TomoMod_FlightTimer and TomoMod_FlightTimer.Debug then TomoMod_FlightTimer.Debug() end
        return
    elseif msg == "camp" then
        if TomoMod_Campfire and TomoMod_Campfire.Debug then TomoMod_Campfire.Debug() end
        return
    elseif msg == "pethappy" then
        if TomoMod_UnitFrames and TomoMod_UnitFrames.DebugHappiness then
            TomoMod_UnitFrames.DebugHappiness()
        end
        return
    elseif msg == "install" or msg == "installer" then
        if TomoMod_OpenInstaller then
            TomoMod_OpenInstaller(true)
        elseif TomoMod_Installer then
            TomoMod_Installer.Show()
        end
        return
    elseif msg == "modules" or msg:match("^modules%s+") then
        -- [v4 lot 1] Inventory readout, and a toggle by key. The config
        -- UI grows its own view in lot 7; until then this is the only
        -- way to see what the lifecycle engine can actually do, which
        -- matters because "live" versus "reload" is per module and not
        -- guessable from the outside.
        local arg = msg:match("^modules%s+(.+)$")
        local LC, REG = TomoMod_Lifecycle, TomoMod_Registry
        if not LC or not REG then return end

        if arg then
            arg = arg:gsub("%s+$", "")
            -- Registry keys are camelCase; accept either spelling at the CLI.
            if not REG.Has(arg) then
                for _, m in ipairs(REG.ListAll()) do
                    if m.key:lower() == arg then arg = m.key; break end
                end
            end
            if not REG.Has(arg) then
                print("|cffffd100TomoModForever|r |cffff4040" .. tostring(arg) .. "|r ?")
                return
            end
            local rep = LC.Toggle(arg)
            if rep.unavailable then
                print("|cffffd100TomoModForever|r " .. arg .. " |cffffcc00"
                    .. (L["compat_unavailable"] or "unavailable on this client") .. "|r"
                    .. (rep.unavailableLabel and (" — " .. rep.unavailableLabel) or ""))
                return
            end
            local state = rep.value and "|cff00ff00ON|r" or "|cffff4040OFF|r"
            local how = rep.deferred and (" (" .. L["cli_after_combat"] .. ")")
                     or rep.needsReload and (" (" .. L["cli_reload_required"] .. ")")
                     or ""
            print("|cffffd100TomoModForever|r " .. arg .. " -> " .. state .. how)
            if #rep.cascade > 0 then
                print("  |cff888888" .. L["cli_dependents_off"] .. "|r " .. table.concat(rep.cascade, ", "))
            end
            if #rep.missingDeps > 0 then
                print("  |cffffcc00" .. L["cli_deps_off"] .. "|r " .. table.concat(rep.missingDeps, ", "))
            end
            -- La demande est déjà posée par SetEnabled ; elle sera
            -- regroupée avec les autres et présentée une seule fois.
            if rep.needsReload and TomoMod_ReloadUI then
                print(("  |cff888888" .. L["cli_pending_reload"] .. "|r"):format(tostring(LC.PendingReloadCount())))
            end
            return
        end

        local live, reload, none = LC.Summary()
        print(("|cffffd100TomoModForever|r modules : |cff00ff00" .. L["cli_mod_live"] .. "|r, "
            .. L["cli_mod_reload"] .. ", " .. L["cli_mod_none"]):format(live, reload, none))
        for _, g in ipairs(REG.Tree()) do
            print("|cffffd100" .. (L[g.label] or g.key) .. "|r")
            for _, m in ipairs(g.modules) do
                local on  = REG.IsEnabled(m.key)
                local cap = LC.Capability(m.key)
                local note = cap == "live" and "" or cap
                if REG.IsAvailable and not REG.IsAvailable(m.key) then
                    -- `a and f()` keeps only f's FIRST return value, so the
                    -- old `local _, label = TomoMod_Compat and ...` left
                    -- label nil every time. Take the second return explicitly.
                    local label
                    if TomoMod_Compat then
                        label = select(2, TomoMod_Compat.BlockingFeature(m.key))
                    end
                    note = L["compat_unavailable"] .. (label and (" (" .. label .. ")") or "")
                end
                print(("  %s %-22s |cff888888%s|r"):format(
                    on and "|cff00ff00[x]|r" or "|cff555555[ ]|r",
                    m.key,
                    note))
            end
        end
        print("|cff888888" .. L["cli_modules_hint"] .. "|r")

    elseif msg == "flavor" or msg == "client" then
        -- The whole Forever gate hangs off one detection, so the player
        -- has to be able to read what it decided without a debugger.
        if TomoMod_Compat then
            print("|cffffd100TomoModForever|r " .. TomoMod_Compat.Summary())
        end

    elseif msg == "backup" or msg:match("^backup%s+") then
        local safety = TomoMod_ProfileSafety
        if not safety then return end
        local arg = msg:match("^backup%s+(.+)$")
        if arg == "save" then
            local saved, err = safety.CreateBackup("manuelle", true)
            print("TomoMod : " .. (saved and L["cli_backup_created"] or tostring(err)))
        elseif arg == "restore" or (arg and arg:match("^restore%s+%d+$")) then
            safety.ConfirmRestore(tonumber(arg:match("^restore%s+(%d+)$")) or 1)
        else
            for _, row in ipairs(safety.ListBackups()) do
                print(("TomoMod #%d - %s - %s (%s)"):format(row.id, row.time or "", row.reason or "", row.profile or ""))
            end
            print(L["cli_backup_usage"])
        end

    elseif msg == "context" or msg:match("^context%s+") then
        -- [v4 lot 4] Inspection et bascule des profils par contenu. Le
        -- lot 7 en fera un panneau ; en attendant c'est le seul moyen de
        -- voir ce que la détection renvoie réellement, ce qui compte
        -- parce que « M+ » ne s'active qu'une fois la clé lancée.
        local CTX = TomoMod_Context
        if not CTX then return end
        local arg = msg:match("^context%s+(.+)$")

        if arg == "on" or arg == "off" then
            CTX.SetEnabled(arg == "on")
            print("|cffffd100TomoModForever|r " .. (L["ctx_title"] or "Content profiles") .. " : "
                .. (arg == "on" and "|cff00ff00ON|r" or "|cffff4040OFF|r"))
            return
        end

        print(("|cffffd100TomoModForever|r %s : %s | %s : |cffffcc00%s|r"):format(
            L["ctx_title"] or "Content profiles",
            CTX.IsEnabled() and "|cff00ff00ON|r" or "|cffff4040OFF|r",
            L["ctx_detected"] or "detected",
            tostring(CTX.Detect())))
        local rows = CTX.List()
        if #rows == 0 then
            print("  |cff888888" .. (L["ctx_none"] or "No assignment.") .. "|r")
        else
            for _, r in ipairs(rows) do
                print(("  %-12s %-6s -> |cffffcc00%s|r"):format(r.context, r.spec, r.profile))
            end
        end
        print("|cff888888/tmf context on|off|r")

    elseif msg == "layout" or msg:match("^layout%s+") then
        -- [v4] Partage de disposition. Une chaîne ne contient que les
        -- ancres et les tailles de police : ~800 caractères contre ~50 000
        -- pour un profil complet, et rien qui touche à la configuration.
        local LS = TomoMod_LayoutShare
        if not LS then return end
        local arg = msg:match("^layout%s+(.+)$")

        if arg and arg:match("^import%s+") then
            local str = rawMsg:match("^%S+%s+%S+%s+(.+)$")
            local payload, err = LS.Decode(str)
            if not payload then
                print("|cffff0000TomoMod|r " .. tostring(err))
                return
            end
            local rep = LS.Import(payload)
            if not rep.ok then
                print("|cffff0000TomoMod|r " .. (rep.err or L["lsh_import_empty"]))
                return
            end
            print(("|cffffd100TomoModForever|r " .. L["lsh_imported"]):format(
                rep.positions, rep.fonts))
            if payload.dropped and payload.dropped > 0 then
                print(("  |cff888888" .. L["lsh_dropped"] .. "|r"):format(payload.dropped))
            end
            if rep.ratio and math.abs(rep.ratio - 1) > 0.001 then
                print(("  |cff888888" .. L["lsh_font_ratio"] .. "|r"):format(
                    tostring(rep.fromTier), tostring(rep.tier), rep.ratio))
            end
            StaticPopup_Show("TOMOMOD_PROFILE_RELOAD")
            return
        end

        if arg == "export" or arg == nil or arg == "" then
            local str, rep = LS.Export()
            if not str then
                print("|cffff0000TomoMod|r " .. ((rep and rep.err) or "?"))
                return
            end
            print(("|cffffd100TomoModForever|r " .. L["lsh_exported"]):format(
                rep.positions, rep.fonts, rep.length))
            -- Réutilise le popup de copie des profils : même geste, même
            -- zone de texte sélectionnable.
            if TomoMod_Config and TomoMod_Config.ShowExportString then
                TomoMod_Config.ShowExportString(str)
            else
                print(str)
            end
            return
        end

        print("|cff888888" .. L["cli_layout_usage"] .. "|r")

    elseif msg == "resolution" or msg:match("^resolution%s+") then
        -- [v4 lot 5] Presets de résolution. La commande affiche d'abord
        -- les faits d'échelle, parce que le plancher client à 0.64 rend
        -- 1440p et 2160p identiques et que c'est contre-intuitif.
        local RES = TomoMod_Resolution
        if not RES then return end
        local arg = msg:match("^resolution%s+(.+)$")

        if arg == "capture" then
            local tier = RES.Detect()
            local okCap = RES.Capture(tier)
            print("|cffffd100TomoModForever|r " .. (okCap and ("capture -> " .. tier) or L["cli_capture_failed"]))
            return
        end
        if arg and RES.Get(arg) then
            local rep = RES.Apply(arg)
            print(("|cffffd100TomoModForever|r %s : |cffffcc00%s|r (%s, %s)"):format(
                L["res_title"] or "Resolution preset", arg,
                rep.fromCapture and (L["res_captured"] or "capture")
                               or (L["res_computed"] or "computed"),
                L["cli_res_counts"]:format(rep.fonts, rep.stamped)))
            if rep.floored then print("  |cff888888" .. (L["res_floored"] or "") .. "|r") end
            return
        end

        local pw, ph = RES.PhysicalSize()
        print(("|cffffd100TomoModForever|r %s : |cffffcc00%s|r  (%sx%s)"):format(
            L["res_detected"] or "detected", RES.Detect(),
            tostring(pw), tostring(ph)))
        for _, t in ipairs(RES.Tiers()) do
            local d = RES.DescribeTier(t.key)
            print(("  %-7s uiScale %.3f%s -> UIParent %d %s"):format(
                t.key, d.appliedScale,
                d.floored and " |cff888888(plancher)|r" or "         ",
                d.uiHeight,
                RES.HasCapture(t.key) and "|cff00ff00[capture]|r" or ""))
        end
        print("|cff888888/tmf resolution 1080p|1440p|2160p|capture|r")

    elseif msg:match("^import%s+") then
        -- [v4 lot 6] Inspection d'une chaîne d'import AVANT de l'accepter.
        -- Le panneau à cases arrive au lot 7 ; en attendant, voir ce
        -- qu'une chaîne contient réellement — et surtout ce qui diffère
        -- de la configuration actuelle — évite d'importer à l'aveugle.
        local SI = TomoMod_SelectiveImport
        if not SI then return end
        local str = msg:match("^import%s+(.+)$")
        local groups, meta, unknown, err = SI.InspectString(str)
        if not groups then
            print("|cffffd100TomoModForever|r |cffff4040" .. tostring(err) .. "|r")
            return
        end
        local total, changed, reloads = SI.Summarize(groups)
        print("|cffffd100TomoModForever|r " .. (L["imp_title"] or "Selective import"))
        print("  " .. string.format(L["imp_summary"] or "%d / %d / %d",
            total, changed, reloads))
        for _, g in ipairs(groups) do
            local names = {}
            for _, row in ipairs(g.modules) do
                names[#names + 1] = row.differs
                    and ("|cffffcc00" .. row.key .. "|r")
                    or  ("|cff555555" .. row.key .. "|r")
            end
            print(("  |cffffd100%s|r %s"):format(L[g.label] or g.key, table.concat(names, " ")))
        end
        if #unknown > 0 then
            print("  |cffff8800" .. (L["imp_unknown"] or "Unrecognised") .. "|r "
                .. table.concat(unknown, ", "))
        end
        print("|cff888888" .. (L["imp_changed"] or "changed") .. " / |cff555555"
            .. (L["imp_unchanged"] or "identical") .. "|r")

    elseif msg == "reset" then
        if TomoMod_ResetDatabase() then ReloadUI() end
    elseif msg == "minimap" then
        TomoMod_ResetModule("minimap")
        if TomoMod_Minimap then TomoMod_Minimap.ApplySettings() end
    elseif msg == "panel" then
        TomoMod_ResetModule("infoPanel")
        if TomoMod_InfoPanel then TomoMod_InfoPanel.Initialize() end
    elseif msg == "cursor" then
        TomoMod_ResetModule("cursorRing")
        if TomoMod_CursorRing then TomoMod_CursorRing.ApplySettings() end
    elseif msg == "clearcinema" then
        if TomoMod_CinematicSkip then
            TomoMod_CinematicSkip.ClearHistory()
        end
    elseif msg == "forge" or msg == "cdf" then
        if TomoMod_CooldownForge and TomoMod_CooldownForge.DumpAura then
            TomoMod_CooldownForge.DumpAura()
        end
    elseif msg == "dialogue" or msg == "dialog" then
        if TomoMod_Dialogue and TomoMod_Dialogue.Report then TomoMod_Dialogue.Report() end
    elseif msg == "groupe" or msg == "group" or msg == "party" then
        if TomoMod_PartyQuests and TomoMod_PartyQuests.Report then TomoMod_PartyQuests.Report() end
    elseif msg:sub(1, 3) == "way" then
        if TomoMod_Waypoint then
            local args = rawMsg:sub(5)  -- preserve a waypoint's user label
            TomoMod_Waypoint.HandleSlashCommand(args)
        end
    elseif msg == "layout" or msg == "l" then
        -- Nouveau système unifié — ouvre le mode Layout pour tout déplacer
        if TomoMod_Movers and TomoMod_Movers.Toggle then
            TomoMod_Movers.Toggle()
        end
    elseif msg == "sr" then
        -- Rétrocompat: sr active aussi le mode Layout complet
        if TomoMod_Movers and TomoMod_Movers.Toggle then
            TomoMod_Movers.Toggle()
        else
            -- Fallback legacy
            if TomoMod_FrameAnchors and TomoMod_FrameAnchors.ToggleLock then
                TomoMod_FrameAnchors.ToggleLock()
            end
        end
    elseif msg == "cdm" or msg == "ci" then
        if TomoMod_CooldownManager then
            local enabled = TomoModForeverDB and TomoModForeverDB.cooldownManager and TomoModForeverDB.cooldownManager.enabled
            print("|cffffd100TomoModForever CDM:|r " .. (enabled and L["msg_cdm_status"] or L["msg_cdm_disabled"]))
        end
    elseif msg == "uf" or msg == "unitframes" then
        -- Rétrocompat: redirige vers le Layout Mode unifié
        if TomoMod_Movers and TomoMod_Movers.Toggle then
            TomoMod_Movers.Toggle()
        else
            if TomoMod_UnitFrames and TomoMod_UnitFrames.ToggleLock then
                TomoMod_UnitFrames.ToggleLock()
            end
            if TomoMod_ResourceBars and TomoMod_ResourceBars.ToggleLock then
                TomoMod_ResourceBars.ToggleLock()
            end
        end
    elseif msg == "rb" or msg == "resource" then
        if TomoMod_ResourceBars and TomoMod_ResourceBars.ToggleLock then
            TomoMod_ResourceBars.ToggleLock()
        end
    elseif msg == "rb sync" then
        if TomoMod_ResourceBars and TomoMod_ResourceBars.SyncWidth then
            TomoMod_ResourceBars.SyncWidth()
        end
    elseif msg == "uf reset" then
        TomoMod_ResetModule("unitFrames")
        ReloadUI()
    elseif msg == "cr" then
        if TomoMod_CombatResTracker and TomoMod_CombatResTracker.ToggleLock then
            TomoMod_CombatResTracker.ToggleLock()
        end
    elseif msg == "debugbuffs" then
        if TomoMod_UFElements then
            TomoMod_UFElements._debugEnemyBuffs = not TomoMod_UFElements._debugEnemyBuffs
            print("|cffffd100TomoModForever|r Enemy buff debug: " .. (TomoMod_UFElements._debugEnemyBuffs and "|cff00ff00ON|r" or "|cffff0000OFF|r"))
            if TomoMod_UFElements._debugEnemyBuffs then
                print("|cffffd100TomoModForever|r Target an enemy with a buff, output will appear in chat.")
            end
        end
    elseif msg == "testbuff" then
        print("|cffffd100=== TomoMod Enemy Buff Diagnostic ===|r")

        -- Step 0: FORCE reset position to top-right
        local s = TomoModForeverDB and TomoModForeverDB.unitFrames and TomoModForeverDB.unitFrames.target
        if s and s.enemyBuffs then
            s.enemyBuffs.position = { point = "BOTTOMRIGHT", relativePoint = "TOPRIGHT", x = 0, y = 6 }
            print("  [0] |cff00ff00Position RESET to top-right|r")
        end

        -- Step 1: Check settings
        print("  [1] target.enemyBuffs: " .. (s and s.enemyBuffs and "OK enabled=" .. tostring(s.enemyBuffs.enabled) or "|cffff0000MISSING|r"))

        -- Step 2: Check frame
        local frame = _G["TomoMod_UF_target"]
        print("  [2] TomoMod_UF_target: " .. (frame and "EXISTS shown=" .. tostring(frame:IsShown()) or "|cffff0000NIL|r"))

        -- Step 3: Target info (both checks)
        print("  [3] UnitExists target: " .. tostring(UnitExists("target"))
            .. " isEnemy: " .. tostring(UnitExists("target") and UnitIsEnemy("player", "target"))
            .. " canAttack: " .. tostring(UnitExists("target") and UnitCanAttack("player", "target")))

        -- Step 4: Destroy old container, force recreate with new position
        if frame then
            frame.enemyBuffContainer = nil
        end
        if frame and s and s.enemyBuffs then
            frame.enemyBuffContainer = TomoMod_UFElements.CreateEnemyBuffContainer(frame, "target", s)
            if frame.enemyBuffContainer then
                local c = frame.enemyBuffContainer
                c:Show()
                local p, _, rp, px, py = c:GetPoint()
                print("  [4] container pos: " .. tostring(p) .. "->" .. tostring(rp)
                    .. " (" .. tostring(px) .. "," .. tostring(py) .. ")"
                    .. " fLevel=" .. c:GetFrameLevel()
                    -- [12.1] container.icons is gone: the aura engine owns the
                    -- buttons now. This read was unguarded, so the diagnostic
                    -- errored on the line meant to report the state.
                    .. " engine=" .. tostring(c.engine ~= nil))
            end
        end

        -- Step 5: Query auras
        if UnitExists("target") then
            local ok, err = pcall(function()
                local function testCollect(token, ...)
                    local n = select("#", ...)
                    print("  [5] HELPFUL slots: " .. n)
                    for i = 1, n do
                        local slot = select(i, ...)
                        local data = C_UnitAuras.GetAuraDataBySlot("target", slot)
                        print("      slot " .. i .. "=" .. tostring(slot) .. " data=" .. (data and "OK id=" .. tostring(data.auraInstanceID) or "NIL"))
                    end
                end
                testCollect(C_UnitAuras.GetAuraSlots("target", "HELPFUL"))
            end)
            if not ok then print("  [5] |cffff0000ERROR:|r " .. tostring(err)) end
        end

        -- Step 6: Enable debug
        TomoMod_UFElements._debugEnemyBuffs = true
        print("  [6] Debug ON — target a hostile mob, check chat. /tmf debugbuffs to disable")

        print("|cffffd100=== End Diagnostic ===|r")
    elseif msg == "np" or msg == "nameplates" then
        if TomoModForeverDB and TomoModForeverDB.nameplates then
            TomoModForeverDB.nameplates.enabled = not TomoModForeverDB.nameplates.enabled
            if TomoMod_Nameplates then
                if TomoModForeverDB.nameplates.enabled then
                    TomoMod_Nameplates.Enable()
                else
                    TomoMod_Nameplates.Disable()
                end
            end
            print("|cffffd100TomoModForever Nameplates:|r " .. (TomoModForeverDB.nameplates.enabled and L["msg_np_enabled"] or L["msg_np_disabled"]))
        end
    elseif msg == "tracker reset" or msg == "suivi reset" then
        -- Quest tracker back on screen (1.3.4): default place, 100 % scale.
        local OT = TomoMod_ObjectiveTracker
        if not (OT and OT.ResetPosition) then return end
        local when = OT.ResetPosition()
        print("|cffffd100TomoModForever|r " .. (when == "after_combat"
            and L["msg_tracker_reset_combat"] or L["msg_tracker_reset"]))
    elseif msg == "anim" or msg:match("^anim%s+") then
        -- Look "Animation" (AnimHUD, 1.3.2): move mode, demo fight.
        local AH = TomoMod_AnimHUD
        local arg = msg:match("^anim%s+(.+)$")
        if not AH then return end
        if arg == "debug" or arg == "diag" then
            AH.Debug()
        elseif arg == "test" or arg == "demo" then
            if AH.active then AH.Demo()
            else print("|cffffd100TomoModForever|r " .. L["msg_anim_off"]) end
        else
            AH.ToggleMover()
        end
    elseif msg == "help" or msg == "?" then
        print("|cffffd100TomoModForever|r " .. L["msg_help_title"])
        print("  |cffffd100/tmf install|r — " .. L["msg_help_install"])
        print("  |cffffd100/tmf layout|r — " .. L["msg_help_layout"])
        print("  |cffffd100/tmf|r — " .. L["msg_help_open"])
        print("  |cffffd100/tmf reset|r — " .. L["msg_help_reset"])
        print("  |cffffd100/tmf uf|r — " .. L["msg_help_uf"])
        print("  |cffffd100/tmf uf reset|r — " .. L["msg_help_uf_reset"])
        print("  |cffffd100/tmf tracker reset|r — " .. L["msg_help_tracker_reset"])
        print("  |cffffd100/tmf rb|r — " .. L["msg_help_rb"])
        print("  |cffffd100/tmf rb sync|r — " .. L["msg_help_rb_sync"])
        print("  |cffffd100/tmf np|r — " .. L["msg_help_np"])
        print("  |cffffd100/tmf minimap|r — " .. L["msg_help_minimap"])
        print("  |cffffd100/tmf panel|r — " .. L["msg_help_panel"])
        print("  |cffffd100/tmf cursor|r — " .. L["msg_help_cursor"])
        print("  |cffffd100/tmf clearcinema|r — " .. L["msg_help_clearcinema"])
        print("  |cffffd100/tmf sr|r — " .. L["msg_help_sr"])
        print("  |cffffd100/tmf way|r — " .. L["msg_help_way"])
        print("  |cffffd100/tmf way x y [name]|r — " .. L["msg_help_way_coords"])
        print("  |cffffd100/tmf way clear|r — " .. L["msg_help_way_clear"])
        print("  |cffffd100/tmf cr|r — " .. L["msg_help_cr"])
        print("  |cffffd100/tmf rangs|r — " .. L["msg_help_ranks"])
        print("  |cffffd100/tmf anim|r — " .. L["msg_help_anim"])
        print("  |cffffd100/tmf anim test|r — " .. L["msg_help_anim_test"])
        print("  |cffffd100/tmf groupe|r — " .. L["msg_help_groupe"])
        print("  |cffffd100/tmf dialogue|r — " .. L["msg_help_dialogue"])
        print("  |cffffd100/tmf help|r — " .. L["msg_help_help"])
    else
        -- Argument purement numérique : soit une macro tierce (ex : RareScanner
        -- « marqueur sur la cible » → « /tmf <1-8> »), soit une tentative d'utiliser
        -- la commande native « /tmf <0-8> » (marqueur de raid) que TomoMod masque en
        -- possédant « /tmf ».
        -- IMPORTANT : on ne peut PAS poser le marqueur ici — SetRaidTarget() est une
        -- fonction protégée et lève ADDON_ACTION_FORBIDDEN (taint) depuis du code
        -- addon. On ignore donc l'argument pour ne pas ouvrir la config par erreur.
        -- Pour poser un marqueur : commande native « /targetmarker <0-8> » (non
        -- interceptée par TomoMod).
        if msg:match("^%s*%d+%s*$") then
            return
        end
        -- Open config (/tmf seul, ou argument inconnu non numérique)
        if TomoMod_Config and TomoMod_Config.Toggle then
            TomoMod_Config.Toggle()
        end
    end
end

-- =====================================
-- CONVENIENCE SLASH COMMANDS
-- =====================================

SLASH_TOMOMOD_RL1 = "/rl"
SlashCmdList["TOMOMOD_RL"] = ReloadUI

SLASH_TOMOMOD_KB1 = "/kb"
SlashCmdList["TOMOMOD_KB"] = function()
    -- [1.4.1] Quick keybind mode first: hover a button, press a key. The
    -- buttons are Blizzard's, so it works on TMF's bars as well.
    local AB = TomoMod_ActionBars
    if AB and AB.OpenQuickKeybind and AB.OpenQuickKeybind() then return end
    Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID or BINDING_HEADER or "Keybindings")
end

-- =====================================
-- EVENT HANDLERS
-- =====================================

mainFrame:RegisterEvent("ADDON_LOADED")
mainFrame:RegisterEvent("PLAYER_LOGIN")
mainFrame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")

mainFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        -- TMF's files are all loaded: /tmf perf stops wrapping CreateFrame.
        if TomoMod_Perf then TomoMod_Perf.EndLoad() end
        TomoMod_InitDatabase()

    elseif event == "PLAYER_LOGIN" then
        if not TomoModForeverDB then return end

        -- Initialiser le tracking des profils par spec
        if TomoMod_Profiles then
            TomoMod_Profiles.EnsureProfilesDB()
            TomoMod_Profiles.InitSpecTracking()
            -- [v4 lot 4] Profils suivant le contenu. Initialize() amorce
            -- le contexte sans échanger quoi que ce soit : à la connexion
            -- le profil actif est celui qui a été sauvegardé, et traiter
            -- ça comme un changement échangerait à chaque /reload.
            if TomoMod_Context then
                TomoMod_Context.Initialize()
            end
            -- The options window installs its own save hook when it is created.
        end

        -- [SAFETY] Each Initialize() is wrapped so a single failing module
        -- (typically on a fresh install with missing DB fields) doesn't break
        -- the rest of the chain — notably TomoMod_Movers, which would leave
        -- the Layout button silently unresponsive.
        -- /tmf perf: frames and timers the modules make while they start
        -- are known by their module (only TMF code runs in this window).
        if TomoMod_Perf then TomoMod_Perf.Restore(); TomoMod_Perf.BeginInit() end

        local function safeInit(name, mod)
            -- Blocked by the client. The module file already returned at
            -- its own guard, so `mod` is normally nil here; the check is
            -- kept because a blocked module could still exist as a stale
            -- global left by another addon of the suite.
            if TomoMod_Compat and TomoMod_Compat.IsInitBlocked(name) then return end
            if not mod or not mod.Initialize then return end
            -- [fix] The handler used to be `debugstack` itself. Its first
            -- argument is a numeric START INDEX, not an error message, so the
            -- message xpcall handed it was silently discarded: "Init failed"
            -- reported a bare stack trace that said WHERE the xpcall was but
            -- never WHAT went wrong, which made these reports undiagnosable.
            -- Keep both, message first so it survives chat scrollback.
            local function run()
                return xpcall(mod.Initialize, function(msg)
                    -- level 2 = the error site (level 1 is this handler)
                    return tostring(msg) .. "\n" .. debugstack(2)
                end)
            end
            local ok, err
            if TomoMod_Perf then ok, err = TomoMod_Perf.Init(name, run) else ok, err = run() end
            if not ok then
                print("|cffffd100TomoModForever|r |cffff4040Init failed:|r " .. name .. " — " .. tostring(err))
                local handler = geterrorhandler and geterrorhandler()
                if handler then handler("TomoMod " .. name .. " Initialize: " .. tostring(err)) end
            end
        end

        -- QOL Modules
        safeInit("Minimap",            TomoMod_Minimap)
        safeInit("InfoPanel",          TomoMod_InfoPanel)
        safeInit("CursorRing",         TomoMod_CursorRing)
        safeInit("CinematicSkip",      TomoMod_CinematicSkip)
        safeInit("AutoQuest",          TomoMod_AutoQuest)
        safeInit("ObjectiveTracker",   TomoMod_ObjectiveTracker)
        safeInit("QuestTooltip",       TomoMod_QuestTooltip)
        safeInit("QuestReward",        TomoMod_QuestReward)
        safeInit("GatherTips",         TomoMod_GatherTips)
        safeInit("ManaBar",            TomoMod_ManaBar)
        safeInit("Fishing",            TomoMod_Fishing)
        safeInit("ResourceGlow",       TomoMod_ResourceGlow)
        safeInit("MapMarkers",         TomoMod_MapMarkers)
        safeInit("EdgeAlerts",         TomoMod_EdgeAlerts)
        safeInit("PartyQuests",        TomoMod_PartyQuests)
        safeInit("Dialogue",           TomoMod_Dialogue)
        safeInit("DialogueBook",       TomoMod_DialogueBook)
        safeInit("Campfire",           TomoMod_Campfire)
        safeInit("EdgeXP",             TomoMod_EdgeXP)
        safeInit("MissingBuffs",       TomoMod_MissingBuffs)
        safeInit("AdventureTweaks",    TomoMod_AdventureTweaks)
        safeInit("MapReveal",          TomoMod_MapReveal)
        safeInit("FlightTimer",        TomoMod_FlightTimer)
        safeInit("TransportTimes",     TomoMod_TransportTimes)
        safeInit("BagAlert",           TomoMod_BagAlert)
        safeInit("AltItems",           TomoMod_AltItems)
        safeInit("HunterKit",          TomoMod_HunterKit)
        safeInit("BGTimers",           TomoMod_BGTimers)
        safeInit("FlightGames",        TomoMod_FlightGames)
        safeInit("Curveball",          TomoMod_Curveball)
        safeInit("AuctionScan",        TomoMod_AuctionScan)
        safeInit("AuctionShop",        TomoMod_AuctionShop)
        safeInit("DotKill",            TomoMod_DotKill)
        safeInit("ThreatBar",          TomoMod_ThreatBar)
        safeInit("Toasts",             TomoMod_Toasts)
        safeInit("TrainerReminder",    TomoMod_TrainerReminder)
        safeInit("SpellRanks",         TomoMod_SpellRanks)
        safeInit("Bestiary",           TomoMod_Bestiary)
        safeInit("DungeonCodex",       TomoMod_DungeonCodex)
        safeInit("Mail",               TomoMod_Mail)
        safeInit("CVarOptimizer",      TomoMod_CVarOptimizer)
        safeInit("RareAlert",          TomoMod_RareAlert)
        safeInit("ReputationBar",      TomoMod_ReputationBar)
        safeInit("CooldownManager",    TomoMod_CooldownManager)
        safeInit("AddonDetect",        TomoMod_AddonDetect)
        safeInit("AutoAcceptInvite",   TomoMod_AutoAcceptInvite)
        safeInit("AutoSkipRole",       TomoMod_AutoSkipRole)
        safeInit("AutoSummon",         TomoMod_AutoSummon)

        safeInit("HideCastBar",        TomoMod_HideCastBar)
        safeInit("BagMicroMenu",       TomoMod_BagMicroMenu)
        safeInit("AutoFillDelete",     TomoMod_AutoFillDelete)
        safeInit("LustSound",          TomoMod_LustSound)
        safeInit("AFKDisplay",         TomoMod_AFKDisplay)

        safeInit("FrameAnchors",       TomoMod_FrameAnchors)
        safeInit("Waypoint",           TomoMod_Waypoint)
        safeInit("ChatFrameSkin",      TomoMod_ChatFrameSkin)
        safeInit("BagsV4",             TomoMod_BagSkin)
        safeInit("Triage",             TomoMod_Triage)
        safeInit("GameMenuSkin",       TomoMod_GameMenuSkin)
        safeInit("BlizzardAuraFrames", TomoMod_BlizzardAuraFrames)
        safeInit("ActionBarSkin",      TomoMod_ActionBarSkin)
        safeInit("ActionBars",         TomoMod_ActionBars)
        safeInit("TooltipSkin",        TomoMod_TooltipSkin)
        safeInit("GroupManagerSkin",   TomoMod_GroupManagerSkin)

        -- Interface Modules (new v2)
        safeInit("UnitFrames",         TomoMod_UnitFrames)
        safeInit("BossFrames",         TomoMod_BossFrames)
        safeInit("Nameplates",         TomoMod_Nameplates)
        safeInit("ResourceBars",       TomoMod_ResourceBars)
        safeInit("Castbar",            TomoMod_Castbar)
        safeInit("PartyFrames",        TomoMod_PartyFrames)
        safeInit("RaidFrames",         TomoMod_RaidFrames)
        safeInit("ResurrectTracker",   TomoMod_ResurrectTracker)

        -- Layout Mover System (doit être après tous les autres modules)
        safeInit("Movers",             TomoMod_Movers)

        -- [v4 lot 1] Binds every manifest to the global that implements
        -- it. Deliberately last: a module that failed its Initialize()
        -- still created its table, so it stays bound and reports its
        -- real state instead of silently vanishing from the inventory.
        if TomoMod_Lifecycle and TomoMod_Lifecycle.Resolve then
            TomoMod_Lifecycle.Resolve()
        end

        -- Welcome
        local r, g, b = TomoMod_Utils.GetClassColor()
        print("|cffffd100TomoModForever|r " .. string.format(L["msg_loaded"], TomoMod_Utils.ColorText("/tmf", r, g, b)))
        print("|cffffd100TomoModForever|r |cffff3333" .. L["msg_report_issue"] .. "|r")

        -- TomoMod and TomoModForever share their Lua globals: running both
        -- at once makes each overwrite the other. Say so once per login.
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("TomoMod") then
            print("|cffC8A24ETomoModForever|r |cffff4040" .. L["msg_forever_conflict"] .. "|r")
        end

        -- One-time notice for players who had hand-added spells to the
        -- removed aura tracker. Deferred to here rather than printed from
        -- the migration itself: migrations run before the chat frame is
        -- ready, so the message would go nowhere.
        local rescue = TomoModForeverDB._auraTrackerRescue
        if type(rescue) == "table" and #rescue > 0 then
            local parts = {}
            for _, spellID in ipairs(rescue) do
                local name
                if C_Spell and C_Spell.GetSpellName then
                    name = C_Spell.GetSpellName(spellID)
                end
                parts[#parts + 1] = name and (name .. " (" .. spellID .. ")") or tostring(spellID)
            end
            print("|cffffd100TomoModForever|r " .. L["at_rescue_header"])
            print("|cffffd100TomoModForever|r " .. string.format(L["at_rescue_list"], table.concat(parts, ", ")))
            print("|cffffd100TomoModForever|r " .. L["at_rescue_hint"])
            TomoModForeverDB._auraTrackerRescue = nil
        end

        -- What's New popup (after update)
        if TomoMod_WhatsNew then
            C_Timer.After(3, function() TomoMod_WhatsNew.TryShow() end)
        end

        if TomoMod_Perf then TomoMod_Perf.EndInit() end

    elseif event == "PLAYER_SPECIALIZATION_CHANGED" and arg1 == "player" then
        if TomoMod_Profiles then
            local newSpecID = TomoMod_Profiles.GetCurrentSpecID()
            local needReload = TomoMod_Profiles.OnSpecChanged(newSpecID)
            if needReload then
                StaticPopup_Show("TOMOMOD_SPEC_RELOAD")
            end
        end
    end
end)
