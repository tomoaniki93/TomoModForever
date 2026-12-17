-- =====================================================================
-- Core/Slash.lua -- /tmf and friends
-- ---------------------------------------------------------------------
-- A table of commands instead of one long if / elseif chain: each entry
-- names its words, its help line and its family, and /tmf help is built
-- from the table, so it can never fall behind the commands again.
--
-- Every 1.x command still works. New in 2.0:
--   /tmf edit (also layout, move, unlock, l)   the edit mode
--   /tmf layout export | import <text>         share a layout
-- =====================================================================

local TMF = _G.TomoModForever
local T = TMF.T
local L = _G.TomoMod_L

local Slash = TMF.Slash or {}
TMF.Slash = Slash
Slash.commands = {}
Slash.byWord = {}

local GOLD = "|cffffd100"
local DIM = "|cff8f8778"

-- family: "main", "profiles", "modules", "debug" (only in /tmf help all)
function Slash.Add(def)
    Slash.commands[#Slash.commands + 1] = def
    for _, w in ipairs(def.words) do Slash.byWord[w] = def end
end

local FAMILIES = {
    { key = "main",     label = T("Essentiel", "Essentials") },
    { key = "profiles", label = T("Profils et disposition", "Profiles and layout") },
    { key = "modules",  label = T("Modules", "Modules") },
    { key = "debug",    label = T("Diagnostic", "Diagnostics") },
}

function Slash.Help(all)
    TMF.Print(T("Commandes", "Commands") .. "  " .. DIM .. "(/tmf help all : " .. T("toutes", "all") .. ")|r")
    for _, fam in ipairs(FAMILIES) do
        if all or fam.key ~= "debug" then
            local lines = {}
            for _, c in ipairs(Slash.commands) do
                if c.family == fam.key and c.desc then
                    local usage = "/tmf " .. c.words[1] .. (c.args and (" " .. c.args) or "")
                    if c.words[1] == "" then usage = "/tmf" end
                    lines[#lines + 1] = "  " .. GOLD .. usage .. "|r  " .. c.desc
                end
            end
            if #lines > 0 then
                print("|cffc9a252" .. fam.label .. "|r")
                for _, l in ipairs(lines) do print(l) end
            end
        end
    end
    print("  " .. GOLD .. "/codex /tdm /tml /tmfgame /tmfboat /tmfrare /tmfalts /cs /kb /rl|r")
end

function Slash.Dispatch(msg)
    local raw = (msg or ""):match("^%s*(.-)%s*$")
    local lower = raw:lower()
    local word, rest = lower:match("^(%S+)%s*(.-)$")
    word = word or ""
    local rawRest = raw:match("^%S+%s+(.+)$") or ""

    local cmd = Slash.byWord[word]
    if cmd then
        TMF.SafeCall("/tmf " .. word, cmd.run, rest or "", rawRest)
        return
    end
    -- A number alone: a raid marker macro written for Blizzard's own
    -- /tmf. TMF owns the word, and SetRaidTarget is protected: ignore it
    -- rather than open the settings by surprise (/targetmarker works).
    if lower:match("^%d+$") then return end
    TMF.ToggleOptions()
end

SLASH_TOMOMOD1 = "/tmf"
SLASH_TOMOMOD2 = "/tm"
SLASH_TOMOMOD3 = "/tomomod"
SlashCmdList["TOMOMOD"] = Slash.Dispatch

SLASH_TOMOMOD_RL1 = "/rl"
SlashCmdList["TOMOMOD_RL"] = ReloadUI

SLASH_TOMOMODEDIT1 = "/tmfedit"
SlashCmdList["TOMOMODEDIT"] = function() TMF.EditMode.Toggle() end

SLASH_TOMOMOD_KB1 = "/kb"
SlashCmdList["TOMOMOD_KB"] = function()
    -- Quick keybind first: hover a button, press a key (TMF action bars).
    local AB = _G.TomoMod_ActionBars
    if AB and AB.OpenQuickKeybind and AB.OpenQuickKeybind() then return end
    if Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID or BINDING_HEADER or "Keybindings")
    end
end

_G.BINDING_HEADER_TOMOMODFOREVER = "TomoMod Forever"
_G.BINDING_NAME_TOMOMODFOREVER_OPTIONS = T("Ouvrir les réglages", "Open the settings")
_G.BINDING_NAME_TOMOMODFOREVER_EDITMODE = T("Mode édition", "Edit mode")

local function Call(global, fn, ...)
    local m = _G[global]
    if m and m[fn] then return m[fn](...) end
end

-- =====================================================================
-- ESSENTIALS
-- =====================================================================
Slash.Add({ words = { "help", "?", "aide" }, family = "main", desc = T("cette liste", "this list"),
    run = function(rest) Slash.Help(rest == "all" or rest == "tout") end })

Slash.Add({ words = { "options", "config", "settings" }, family = "main",
    desc = T("ouvre les réglages (aussi /tmf seul)", "opens the settings (also /tmf alone)"),
    run = function(_, rawRest) TMF.OpenOptions(rawRest ~= "" and rawRest or nil) end })

Slash.Add({ words = { "edit", "layout", "move", "unlock", "l", "sr", "uf" }, family = "main", args = nil,
    desc = T("mode édition : déplacer et aligner chaque élément", "edit mode: move and align every element"),
    run = function(rest, rawRest)
        -- 1.x: /tmf layout export | import <text> shared a layout.
        if rest == "export" or rest:match("^import%s") or rest == "import" then
            return Slash.LayoutShare(rest, rawRest)
        end
        if rest == "reset" then
            -- /tmf uf reset (1.x)
            TomoMod_ResetModule("unitFrames")
            TomoMod_SecureReload.Reload()
            return
        end
        TMF.EditMode.Toggle()
    end })

Slash.Add({ words = { "install", "installer", "assistant", "setup" }, family = "main",
    desc = T("relance l'assistant d'installation", "runs the setup wizard again"),
    run = function() TMF.OpenInstaller(true) end })

Slash.Add({ words = { "reset" }, family = "main",
    desc = T("remet tous les réglages par défaut (avec sauvegarde)", "resets every setting (a backup is made first)"),
    run = function() if TomoMod_ResetDatabase() then TomoMod_SecureReload.Reload() end end })

-- =====================================================================
-- PROFILES AND LAYOUT
-- =====================================================================
Slash.Add({ words = { "backup", "backups" }, family = "profiles", args = "[save | restore N]",
    desc = T("sauvegardes des profils", "profile backups"),
    run = function(rest)
        local safety = _G.TomoMod_ProfileSafety
        if not safety then return end
        if rest == "save" then
            local saved, err = safety.CreateBackup("manuelle", true)
            TMF.Print(saved and L["cli_backup_created"] or tostring(err))
        elseif rest == "restore" or rest:match("^restore%s+%d+$") then
            safety.ConfirmRestore(tonumber(rest:match("^restore%s+(%d+)$")) or 1)
        else
            for _, row in ipairs(safety.ListBackups()) do
                print(("  #%d - %s - %s (%s)"):format(row.id, row.time or "", row.reason or "", row.profile or ""))
            end
            print(DIM .. L["cli_backup_usage"] .. "|r")
        end
    end })

function Slash.LayoutShare(rest, rawRest)
    local LS = _G.TomoMod_LayoutShare
    if not LS then return end
    if rest:match("^import") then
        local str = rawRest:match("^%S+%s+(.+)$")
        local payload, err = LS.Decode(str)
        if not payload then TMF.Warn(tostring(err)) return end
        local rep = LS.Import(payload)
        if not rep.ok then TMF.Warn(rep.err or L["lsh_import_empty"]) return end
        TMF.Print(L["lsh_imported"], rep.positions, rep.fonts)
        if payload.dropped and payload.dropped > 0 then print(("  " .. DIM .. L["lsh_dropped"] .. "|r"):format(payload.dropped)) end
        if rep.ratio and math.abs(rep.ratio - 1) > 0.001 then
            print(("  " .. DIM .. L["lsh_font_ratio"] .. "|r"):format(tostring(rep.fromTier), tostring(rep.tier), rep.ratio))
        end
        StaticPopup_Show("TOMOMOD_PROFILE_RELOAD")
        return
    end
    local str, rep = LS.Export()
    if not str then TMF.Warn((rep and rep.err) or "?") return end
    TMF.Print(L["lsh_exported"], rep.positions, rep.fonts, rep.length)
    local C = _G.TomoMod_Config
    if C and C.ShowExportString then C.ShowExportString(str) else print(str) end
end

Slash.Add({ words = { "share" }, family = "profiles", args = "[export | import ...]",
    desc = T("partager une disposition (positions seules)", "share a layout (positions only)"),
    run = function(rest, rawRest)
        if rest == "" then rest = "export" end
        Slash.LayoutShare(rest, rawRest)
    end })

Slash.Add({ words = { "context" }, family = "profiles", args = "[on | off]",
    desc = T("profils selon le contenu", "profiles by content"),
    run = function(rest)
        local CTX = _G.TomoMod_Context
        if not CTX then return end
        if rest == "on" or rest == "off" then
            CTX.SetEnabled(rest == "on")
            TMF.Print("%s : %s", L["ctx_title"] or "Content profiles", rest == "on" and "|cff00ff00ON|r" or "|cffff4040OFF|r")
            return
        end
        TMF.Print("%s : %s | %s : |cffffcc00%s|r", L["ctx_title"] or "Content profiles",
            CTX.IsEnabled() and "|cff00ff00ON|r" or "|cffff4040OFF|r",
            L["ctx_detected"] or "detected", tostring(CTX.Detect()))
        local rows = CTX.List()
        if #rows == 0 then
            print("  " .. DIM .. (L["ctx_none"] or "No assignment.") .. "|r")
        else
            for _, r in ipairs(rows) do print(("  %-12s %-6s -> |cffffcc00%s|r"):format(r.context, r.spec, r.profile)) end
        end
    end })

Slash.Add({ words = { "resolution" }, family = "profiles", args = "[1080p | 1440p | 2160p | capture]",
    desc = T("préréglages par résolution", "resolution presets"),
    run = function(rest)
        local RES = _G.TomoMod_Resolution
        if not RES then return end
        if rest == "capture" then
            local tier = RES.Detect()
            local okCap = RES.Capture(tier)
            TMF.Print(okCap and ("capture -> " .. tier) or L["cli_capture_failed"])
            return
        end
        if rest ~= "" and RES.Get(rest) then
            local rep = RES.Apply(rest)
            TMF.Print("%s : |cffffcc00%s|r (%s, %s)", L["res_title"] or "Resolution preset", rest,
                rep.fromCapture and (L["res_captured"] or "capture") or (L["res_computed"] or "computed"),
                L["cli_res_counts"]:format(rep.fonts, rep.stamped))
            if rep.floored then print("  " .. DIM .. (L["res_floored"] or "") .. "|r") end
            return
        end
        local pw, ph = RES.PhysicalSize()
        TMF.Print("%s : |cffffcc00%s|r  (%sx%s)", L["res_detected"] or "detected", RES.Detect(), tostring(pw), tostring(ph))
        for _, t in ipairs(RES.Tiers()) do
            local d = RES.DescribeTier(t.key)
            print(("  %-7s uiScale %.3f%s -> UIParent %d %s"):format(t.key, d.appliedScale,
                d.floored and " " .. DIM .. "(min)|r" or "      ", d.uiHeight,
                RES.HasCapture(t.key) and "|cff00ff00[capture]|r" or ""))
        end
    end })

Slash.Add({ words = { "import" }, family = "profiles", args = "<text>",
    desc = T("inspecte une chaîne d'import avant de l'accepter", "inspects an import string before accepting it"),
    run = function(_, rawRest)
        local SI = _G.TomoMod_SelectiveImport
        if not SI then return end
        local groups, _, unknown, err = SI.InspectString(rawRest)
        if not groups then TMF.Warn(tostring(err)) return end
        local total, changed, reloads = SI.Summarize(groups)
        TMF.Print(L["imp_title"] or "Selective import")
        print("  " .. string.format(L["imp_summary"] or "%d / %d / %d", total, changed, reloads))
        for _, g in ipairs(groups) do
            local names = {}
            for _, row in ipairs(g.modules) do
                names[#names + 1] = row.differs and ("|cffffcc00" .. row.key .. "|r") or (DIM .. row.key .. "|r")
            end
            print(("  |cffffd100%s|r %s"):format(L[g.label] or g.key, table.concat(names, " ")))
        end
        if #unknown > 0 then print("  |cffff8800" .. (L["imp_unknown"] or "Unrecognised") .. "|r " .. table.concat(unknown, ", ")) end
    end })

-- =====================================================================
-- MODULES
-- =====================================================================
Slash.Add({ words = { "modules" }, family = "modules", args = "[key]",
    desc = T("liste les modules, ou en allume / éteint un", "lists the modules, or turns one on / off"),
    run = function(rest)
        local LC, REG = _G.TomoMod_Lifecycle, _G.TomoMod_Registry
        if not LC or not REG then return end
        if rest ~= "" then
            local arg = rest
            if not REG.Has(arg) then
                for _, m in ipairs(REG.ListAll()) do
                    if m.key:lower() == arg then arg = m.key break end
                end
            end
            if not REG.Has(arg) then TMF.Warn("%s ?", tostring(arg)) return end
            local rep = LC.Toggle(arg)
            if rep.unavailable then
                TMF.Print("%s |cffffcc00%s|r%s", arg, L["compat_unavailable"] or "unavailable on this client",
                    rep.unavailableLabel and (" - " .. rep.unavailableLabel) or "")
                return
            end
            local how = rep.deferred and (" (" .. L["cli_after_combat"] .. ")")
                     or rep.needsReload and (" (" .. L["cli_reload_required"] .. ")") or ""
            TMF.Print("%s -> %s%s", arg, rep.value and "|cff00ff00ON|r" or "|cffff4040OFF|r", how)
            if #rep.cascade > 0 then print("  " .. DIM .. L["cli_dependents_off"] .. "|r " .. table.concat(rep.cascade, ", ")) end
            if #rep.missingDeps > 0 then print("  |cffffcc00" .. L["cli_deps_off"] .. "|r " .. table.concat(rep.missingDeps, ", ")) end
            if rep.needsReload and _G.TomoMod_ReloadUI then
                print(("  " .. DIM .. L["cli_pending_reload"] .. "|r"):format(tostring(LC.PendingReloadCount())))
            end
            return
        end
        local live, reload, none = LC.Summary()
        TMF.Print(("modules : |cff00ff00" .. L["cli_mod_live"] .. "|r, " .. L["cli_mod_reload"] .. ", " .. L["cli_mod_none"]):format(live, reload, none))
        for _, g in ipairs(REG.Tree()) do
            print("|cffffd100" .. (L[g.label] or g.key) .. "|r")
            for _, m in ipairs(g.modules) do
                local on = REG.IsEnabled(m.key)
                local cap = LC.Capability(m.key)
                local note = cap == "live" and "" or cap
                if REG.IsAvailable and not REG.IsAvailable(m.key) then
                    local label
                    if _G.TomoMod_Compat then label = select(2, _G.TomoMod_Compat.BlockingFeature(m.key)) end
                    note = L["compat_unavailable"] .. (label and (" (" .. label .. ")") or "")
                end
                print(("  %s %-22s " .. DIM .. "%s|r"):format(on and "|cff00ff00[x]|r" or "|cff555555[ ]|r", m.key, note))
            end
        end
        print(DIM .. L["cli_modules_hint"] .. "|r")
    end })

Slash.Add({ words = { "np", "nameplates" }, family = "modules",
    desc = T("allume / éteint les barres de nom", "turns the nameplates on / off"),
    run = function()
        local db = TomoModForeverDB and TomoModForeverDB.nameplates
        if not db then return end
        db.enabled = not db.enabled
        local NP = _G.TomoMod_Nameplates
        if NP then if db.enabled then NP.Enable() else NP.Disable() end end
        TMF.Print(db.enabled and L["msg_np_enabled"] or L["msg_np_disabled"])
    end })

Slash.Add({ words = { "rb", "resource" }, family = "modules", args = "[sync]",
    desc = T("barres de ressources (sync : largeur des recharges)", "resource bars (sync: cooldowns width)"),
    run = function(rest)
        if rest == "sync" then Call("TomoMod_ResourceBars", "SyncWidth") return end
        TMF.EditMode.Toggle()
    end })

Slash.Add({ words = { "tracker", "suivi" }, family = "modules", args = "reset",
    desc = T("ramène le suivi des quêtes à l'écran", "brings the quest tracker back on screen"),
    run = function(rest)
        if rest ~= "reset" then return end
        local OT = _G.TomoMod_ObjectiveTracker
        if not (OT and OT.ResetPosition) then return end
        local when = OT.ResetPosition()
        TMF.Print(when == "after_combat" and L["msg_tracker_reset_combat"] or L["msg_tracker_reset"])
    end })

Slash.Add({ words = { "minimap" }, family = "modules", desc = T("minicarte par défaut", "default minimap"),
    run = function() TomoMod_ResetModule("minimap"); Call("TomoMod_Minimap", "ApplySettings") end })
Slash.Add({ words = { "panel" }, family = "modules", desc = T("panneau d'infos par défaut", "default info panel"),
    run = function() TomoMod_ResetModule("infoPanel"); Call("TomoMod_InfoPanel", "Initialize") end })
Slash.Add({ words = { "cursor" }, family = "modules", desc = T("anneau du curseur par défaut", "default cursor ring"),
    run = function() TomoMod_ResetModule("cursorRing"); Call("TomoMod_CursorRing", "ApplySettings") end })
Slash.Add({ words = { "clearcinema" }, family = "modules", desc = T("oublie les cinématiques déjà vues", "forgets the cinematics already seen"),
    run = function() Call("TomoMod_CinematicSkip", "ClearHistory") end })

Slash.Add({ words = { "way" }, family = "modules", args = "[x y [name] | clear]",
    desc = T("point de route", "waypoint"),
    run = function(_, rawRest)
        local WP = _G.TomoMod_Waypoint
        if WP and WP.HandleSlashCommand then WP.HandleSlashCommand(rawRest) end
    end })


Slash.Add({ words = { "ranks", "rangs" }, family = "modules", desc = T("nouveaux rangs de sorts", "new spell ranks"),
    run = function(rest) Call("TomoMod_SpellRanks", "Slash", rest ~= "" and rest or nil) end })
-- [2.0.1] quick bar
Slash.Add({ words = { "barre", "quickbar", "qb" }, family = "modules", desc = T("barre rapide TMF (afficher / masquer)", "TMF quick bar (show / hide)"),
    run = function()
        local db = TomoModForeverDB and TomoModForeverDB.quickBar
        if db then Call("TomoMod_QuickBar", "SetEnabled", not db.enabled) end
    end })
-- [2.0.1] hunting ranks and feats
Slash.Add({ words = { "hautsfaits", "hf", "feats" }, family = "modules", desc = T("rangs et hauts faits de chasse (test : notifications d'exemple)", "hunting ranks and feats (test: sample notifications)"),
    run = function(rest)
        if rest == "test" then Call("TomoMod_HuntFeats", "Test") else Call("TomoMod_HuntFeats", "Toggle") end
    end })
-- [2.0.1] loot rolls, restock, keys and attunements
Slash.Add({ words = { "rolltest", "tirage" }, family = "modules", desc = T("barres de tirage d'exemple", "sample loot roll bars"),
    run = function() Call("TomoMod_LootRoll", "Test") end })
Slash.Add({ words = { "restock", "reassort" }, family = "modules", desc = T("liste de réassort (vider : la vide)", "restock list (clear: empties it)"),
    run = function(rest) Call("TomoMod_Restock", "Slash", rest) end })
Slash.Add({ words = { "cles", "attune" }, family = "modules", desc = T("clés et harmonisations (onglet du codex ; liste : liste dans le chat)", "keys and attunements (codex tab; list: in the chat)"),
    run = function(rest)
        if rest == "liste" or rest == "list" then Call("TomoMod_Attunements", "Report")
        else Call("TomoMod_DungeonCodex", "OpenKeys", rest ~= "" and rest or nil) end
    end })
Slash.Add({ words = { "triage", "tri" }, family = "modules", desc = T("tri des sacs", "bag triage"),
    run = function() Call("TomoMod_Triage", "Debug") end })
Slash.Add({ words = { "flight", "vol" }, family = "modules", desc = T("temps de vol appris", "learnt flight times"),
    run = function() Call("TomoMod_FlightTimer", "Debug") end })
Slash.Add({ words = { "camp" }, family = "modules", desc = T("HUD de campement", "camp HUD"),
    run = function() Call("TomoMod_Campfire", "Debug") end })
Slash.Add({ words = { "maplevels", "niveaux" }, family = "modules", desc = T("niveaux des zones sur la carte", "zone levels on the map"),
    run = function() Call("TomoMod_MapReveal", "DebugLevels") end })
Slash.Add({ words = { "groupe", "group", "party" }, family = "modules", desc = T("quêtes du groupe", "party quests"),
    run = function() Call("TomoMod_PartyQuests", "Report") end })
Slash.Add({ words = { "dialogue", "dialog" }, family = "modules", desc = T("état du dialogue de quête", "quest dialogue state"),
    run = function() Call("TomoMod_Dialogue", "Report") end })
Slash.Add({ words = { "cdm", "ci" }, family = "modules", desc = T("état du gestionnaire de recharges", "cooldown manager state"),
    run = function()
        local enabled = TomoModForeverDB and TomoModForeverDB.cooldownManager and TomoModForeverDB.cooldownManager.enabled
        TMF.Print(enabled and L["msg_cdm_status"] or L["msg_cdm_disabled"])
    end })

-- =====================================================================
-- DIAGNOSTICS
-- =====================================================================
Slash.Add({ words = { "perf" }, family = "debug", args = "[reset]", desc = T("coût de chaque module", "what each module costs"),
    run = function(rest) Call("TomoMod_Perf", "Slash", rest ~= "" and rest or nil) end })
Slash.Add({ words = { "flavor", "client" }, family = "debug", desc = T("client détecté", "detected client"),
    run = function() if _G.TomoMod_Compat then TMF.Print(_G.TomoMod_Compat.Summary()) end end })
Slash.Add({ words = { "pethappy" }, family = "debug", desc = T("humeur du familier", "pet happiness"),
    run = function() Call("TomoMod_UnitFrames", "DebugHappiness") end })
Slash.Add({ words = { "forge", "cdf" }, family = "debug", desc = T("auras des barres de sorts", "spell bar auras"),
    run = function() Call("TomoMod_CooldownForge", "DumpAura") end })
-- [2.1.0] What the client answers to the spell bars (CDF_IO.lua).
Slash.Add({ words = { "cdtest" }, family = "debug", args = "[combat] [<sort> | aura <effet>]",
    desc = T("ce que le client répond aux barres de sorts", "what the client answers to the spell bars"),
    run = function(rest, rawRest) Call("TomoMod_CooldownForge", "Probe", rawRest or rest) end })
Slash.Add({ words = { "cr" }, family = "debug", desc = T("compteur de résurrections", "battle res counter"),
    run = function() TMF.EditMode.Toggle() end })
Slash.Add({ words = { "debugbuffs" }, family = "debug", desc = T("trace des buffs ennemis", "enemy buff trace"),
    run = function()
        local UFE = _G.TomoMod_UFElements
        if not UFE then return end
        UFE._debugEnemyBuffs = not UFE._debugEnemyBuffs
        TMF.Print("Enemy buff debug: %s", UFE._debugEnemyBuffs and "|cff00ff00ON|r" or "|cffff0000OFF|r")
    end })
-- What takes the clicks meant for the 3D world (camera, click-to-move):
-- the frames under the cursor, and every visible mouse-enabled frame that
-- covers a large part of the screen. "fix" turns the mouse off on those
-- large frames (unprotected ones only), so play goes on without /reload.
local function MouseLabel(f)
    local name = f.GetName and f:GetName()
    if name then return name end
    local p, depth = f, 0
    while p and depth < 8 do
        p = p.GetParent and p:GetParent()
        depth = depth + 1
        local n = p and p.GetName and p:GetName()
        if n then return ("%s(anonyme, %d niveau(x) sous)|r %s"):format(DIM, depth, n) end
    end
    return DIM .. tostring(f) .. "|r"
end

-- Frames of the newer clients may answer with secret values (nameplates,
-- unit frames in combat...): such a value is never tested, it counts as
-- "unknown" and the frame is skipped.
local function Known(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

local function Ask(f, method)
    local fn = f[method]
    if not fn then return nil end
    local ok, v = pcall(fn, f)
    if not ok then return nil end
    return Known(v)
end

local function MouseOn(f)
    if f.IsMouseClickEnabled then return Ask(f, "IsMouseClickEnabled") == true end
    return Ask(f, "IsMouseEnabled") == true
end

local function MouseDescribe(f)
    local ok, text = pcall(function()
        local alpha = Ask(f, "GetEffectiveAlpha") or Ask(f, "GetAlpha") or -1
        return ("%s  %s/%d  %dx%d  alpha %.2f"):format(MouseLabel(f), tostring(Ask(f, "GetFrameStrata") or "?"),
            Ask(f, "GetFrameLevel") or 0, Ask(f, "GetWidth") or 0, Ask(f, "GetHeight") or 0, alpha)
    end)
    return ok and text or (DIM .. tostring(f) .. "|r")
end

-- One frame: covers at least 30 % of the screen, visible, mouse on.
local function MouseBig(f, screen)
    if f.IsForbidden and Ask(f, "IsForbidden") ~= false then return false end
    if f == UIParent or f == WorldFrame then return false end
    if Ask(f, "IsVisible") ~= true or not MouseOn(f) then return false end
    local s, w, h = Ask(f, "GetEffectiveScale"), Ask(f, "GetWidth"), Ask(f, "GetHeight")
    if not (s and w and h) then return false end
    return (w * s) * (h * s) / screen >= 0.3
end

local function MouseBigFrames()
    local list = {}
    local us = UIParent:GetEffectiveScale()
    local screen = (UIParent:GetWidth() * us) * (UIParent:GetHeight() * us)
    if screen <= 0 then return list end
    local f = EnumerateFrames()
    while f do
        local ok, big = pcall(MouseBig, f, screen)
        if ok and big then list[#list + 1] = f end
        f = EnumerateFrames(f)
    end
    return list
end

Slash.Add({ words = { "souris", "mouse" }, family = "debug", args = "[fix]",
    desc = T("ce qui bloque les clics sur le monde (fix : les débloque)", "what blocks clicks on the world (fix: unblocks)"),
    run = function(rest)
        local foci = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
        TMF.Print(T("Sous le curseur :", "Under the cursor:"))
        local any = false
        for _, f in ipairs(foci) do
            if f and not (f.IsForbidden and Ask(f, "IsForbidden") ~= false) then
                any = true
                print("  " .. (f == WorldFrame and "|cff00ff00WorldFrame (OK)|r" or MouseDescribe(f)))
            end
        end
        if not any then print("  " .. DIM .. T("rien (le monde)", "nothing (the world)") .. "|r") end

        local big = MouseBigFrames()
        TMF.Print(T("Cadres visibles qui captent la souris sur 30 %% de l'écran ou plus : %d",
            "Visible mouse-enabled frames covering 30%% of the screen or more: %d"), #big)
        for _, f in ipairs(big) do print("  " .. MouseDescribe(f)) end

        if rest == "fix" then
            -- [2.1.0] The frame under the cursor counts too, whatever its
            -- size: an invisible block smaller than 30 %% of the screen (the
            -- game's GroupLootContainer after a boss loot) escaped the fix.
            local targets, seen = {}, {}
            for _, f in ipairs(big) do seen[f] = true; targets[#targets + 1] = f end
            for _, f in ipairs(foci) do
                if f and f ~= WorldFrame and not seen[f] and f.EnableMouse
                   and not (f.IsForbidden and Ask(f, "IsForbidden") ~= false) then
                    seen[f] = true; targets[#targets + 1] = f
                end
            end
            local n = 0
            for _, f in ipairs(targets) do
                local protected = f.IsProtected and Ask(f, "IsProtected") ~= false
                if not (protected and TMF.InCombat()) and pcall(f.EnableMouse, f, false) then
                    n = n + 1
                end
            end
            TMF.Print(T("Souris coupée sur %d cadre(s).", "Mouse turned off on %d frame(s)."), n)
        else
            TMF.Print(T("Curseur sur la zone bloquée, puis /tmf souris fix pour la débloquer.",
                "Cursor on the blocked spot, then /tmf mouse fix to unblock it."))
        end
    end })
Slash.Add({ words = { "editdebug" }, family = "debug", desc = T("éléments du mode édition", "edit mode elements"),
    run = function()
        local EM = TMF.EditMode
        for _, def in ipairs(EM.list) do
            local f = EM.Frame(def)
            print(("  %s %-20s %-10s %s"):format(EM.IsElementActive(def) and "|cff00ff00[x]|r" or "|cff555555[ ]|r",
                def.key, def.group, f and (f.GetName and f:GetName() or "frame") or DIM .. "(no frame)|r"))
        end
    end })
