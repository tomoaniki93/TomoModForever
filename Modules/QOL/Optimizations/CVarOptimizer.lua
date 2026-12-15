-- =====================================
-- TomoMod — CVarOptimizer.lua
-- Optimisation graphique / réseau via CVars
-- Inspiré de NaowhQOL Optimizations
-- =====================================

TomoMod_CVarOptimizer = TomoMod_CVarOptimizer or {}
local OPT = TomoMod_CVarOptimizer

-- =====================================
-- TABLE DES CVARS
-- =====================================
-- { cvar, optimal, labelKey, category }
-- category : "render" | "graphics" | "detail" | "advanced" | "fps" | "post"

OPT.CVARS = {
    -- Render & Display
    { cvar = "renderScale",             optimal = "1",      labelKey = "opt_cvar_render_scale",       category = "render"   },
    { cvar = "VSync",                   optimal = "0",      labelKey = "opt_cvar_vsync",              category = "render"   },
    { cvar = "MSAAQuality",             optimal = "0",      labelKey = "opt_cvar_msaa",               category = "render"   },
    { cvar = "LowLatencyMode",          optimal = "3",      labelKey = "opt_cvar_low_latency",        category = "render"   },
    { cvar = "ffxAntiAliasingMode",     optimal = "4",      labelKey = "opt_cvar_anti_aliasing",      category = "render"   },
    -- Graphics Quality
    { cvar = "graphicsShadowQuality",   optimal = "1",      labelKey = "opt_cvar_shadow",             category = "graphics" },
    { cvar = "graphicsSSAO",            optimal = "0",      labelKey = "opt_cvar_ssao",               category = "graphics" },
    { cvar = "graphicsDepthEffects",    optimal = "0",      labelKey = "opt_cvar_depth",              category = "graphics" },
    { cvar = "graphicsComputeEffects",  optimal = "0",      labelKey = "opt_cvar_compute",            category = "graphics" },
    { cvar = "graphicsParticleDensity", optimal = "3",      labelKey = "opt_cvar_particle",           category = "graphics" },
    { cvar = "graphicsLiquidDetail",    optimal = "2",      labelKey = "opt_cvar_liquid",             category = "graphics" },
    { cvar = "graphicsSpellDensity",    optimal = "0",      labelKey = "opt_cvar_spell_density",      category = "graphics" },
    { cvar = "graphicsProjectedTextures",optimal = "1",     labelKey = "opt_cvar_projected",          category = "graphics" },
    { cvar = "graphicsOutlineMode",     optimal = "2",      labelKey = "opt_cvar_outline",            category = "graphics" },
    { cvar = "graphicsTextureResolution",optimal = "2",     labelKey = "opt_cvar_texture_res",        category = "graphics" },
    -- View Distance & Detail
    { cvar = "graphicsViewDistance",    optimal = "3",      labelKey = "opt_cvar_view_distance",      category = "detail"   },
    { cvar = "graphicsEnvironmentDetail",optimal = "3",     labelKey = "opt_cvar_env_detail",         category = "detail"   },
    { cvar = "graphicsGroundClutter",   optimal = "0",      labelKey = "opt_cvar_ground",             category = "detail"   },
    -- Advanced
    { cvar = "GxApi",                   optimal = "D3D12",  labelKey = "opt_cvar_gfx_api",            category = "advanced" },
    { cvar = "GxMaxFrameLatency",       optimal = "2",      labelKey = "opt_cvar_triple_buffering",   category = "advanced" },
    { cvar = "TextureFilteringMode",    optimal = "5",      labelKey = "opt_cvar_texture_filtering",  category = "advanced" },
    { cvar = "shadowRt",                optimal = "0",      labelKey = "opt_cvar_rt_shadows",         category = "advanced" },
    { cvar = "ResampleQuality",         optimal = "3",      labelKey = "opt_cvar_resample_quality",   category = "advanced" },
    { cvar = "physicsLevel",            optimal = "1",      labelKey = "opt_cvar_physics",            category = "advanced" },
    -- FPS Limits
    { cvar = "useTargetFPS",            optimal = "0",      labelKey = "opt_cvar_target_fps",         category = "fps"      },
    { cvar = "useMaxFPSBk",             optimal = "1",      labelKey = "opt_cvar_bg_fps_enable",      category = "fps"      },
    { cvar = "maxFPSBk",                optimal = "30",     labelKey = "opt_cvar_bg_fps",             category = "fps"      },
    -- Post Processing
    { cvar = "ResampleSharpness",       optimal = "0",      labelKey = "opt_cvar_resample_sharpness", category = "post"     },
    { cvar = "cameraShake",             optimal = "0",      labelKey = "opt_cvar_camera_shake",       category = "post"     },
}

OPT.CATEGORIES = {
    { key = "render",   labelKey = "opt_cat_render"   },
    { key = "graphics", labelKey = "opt_cat_graphics"  },
    { key = "detail",   labelKey = "opt_cat_detail"    },
    { key = "advanced", labelKey = "opt_cat_advanced"  },
    { key = "fps",      labelKey = "opt_cat_fps"       },
    { key = "post",     labelKey = "opt_cat_post"      },
}

-- =====================================
-- HELPERS VALEUR LISIBLE
-- =====================================
-- Retourne une chaîne lisible pour affichage (pas de secret values, tout est string)
function OPT.FormatValue(cvar, rawVal)
    if rawVal == nil or rawVal == "" then return "?" end

    local n = tonumber(rawVal)

    if cvar == "VSync" or cvar == "useTargetFPS" or cvar == "useMaxFPSBk"
        or cvar == "graphicsProjectedTextures" or cvar == "cameraShake" then
        return (rawVal == "1" or rawVal == "true") and "ON" or "OFF"

    elseif cvar == "renderScale" then
        return math.floor((n or 1) * 100) .. "%"

    elseif cvar == "maxFPSBk" then
        return rawVal .. " FPS"

    elseif cvar == "LowLatencyMode" then
        local t = { [0]="None", [1]="Built-In", [2]="Reflex", [3]="Reflex+Boost" }
        return t[n] or rawVal

    elseif cvar == "ffxAntiAliasingMode" then
        local t = { [0]="None", [1]="Image-Based", [2]="Multisample", [4]="CMAA2" }
        return t[n] or rawVal

    elseif cvar == "MSAAQuality" then
        local t = { [0]="None", [1]="2x", [2]="4x", [3]="8x" }
        return t[n] or rawVal

    elseif cvar == "graphicsShadowQuality" then
        local t = { [0]="Low", [1]="Fair", [2]="Good", [3]="High", [4]="Ultra", [5]="Ultra+" }
        return t[n] or rawVal

    elseif cvar == "graphicsLiquidDetail" then
        local t = { [0]="Low", [1]="Fair", [2]="Good", [3]="High" }
        return t[n] or rawVal

    elseif cvar == "graphicsParticleDensity" then
        local t = { [0]="Off", [1]="Low", [2]="Fair", [3]="Good", [4]="High", [5]="Ultra" }
        return t[n] or rawVal

    elseif cvar == "graphicsSSAO" or cvar == "graphicsDepthEffects"
        or cvar == "graphicsComputeEffects" then
        local t = { [0]="Off", [1]="Low", [2]="Good", [3]="High" }
        return t[n] or rawVal

    elseif cvar == "graphicsSpellDensity" then
        local t = { [0]="Essential", [1]="Low", [2]="Fair", [3]="Good", [4]="High", [5]="Ultra" }
        return t[n] or rawVal

    elseif cvar == "graphicsOutlineMode" then
        local t = { [1]="Low", [2]="High", [3]="Ultra" }
        return t[n] or rawVal

    elseif cvar == "graphicsTextureResolution" then
        local t = { [1]="Low", [2]="High", [3]="Ultra" }
        return t[n] or rawVal

    elseif cvar == "graphicsViewDistance" or cvar == "graphicsEnvironmentDetail"
        or cvar == "graphicsGroundClutter" then
        return "Level " .. tostring((n or 0) + 1)

    elseif cvar == "GxApi" then
        local u = string.upper(rawVal or "")
        if u == "D3D12" then return "DX12"
        elseif u == "D3D11" then return "DX11"
        else return rawVal end

    elseif cvar == "GxMaxFrameLatency" then
        return (n == 3) and "Triple buf." or "Disabled"

    elseif cvar == "TextureFilteringMode" then
        local t = { [0]="Bilinear", [1]="Trilinear", [2]="2x Aniso",
                    [3]="4x Aniso", [4]="8x Aniso", [5]="16x Aniso" }
        return t[n] or rawVal

    elseif cvar == "shadowRt" then
        local t = { [0]="Off", [1]="Low", [2]="Good", [3]="High", [4]="Ultra" }
        return t[n] or rawVal

    elseif cvar == "ResampleQuality" then
        local t = { [0]="Point", [1]="Bilinear", [2]="Bicubic", [3]="FidelityFX SR 1.0" }
        return t[n] or rawVal

    elseif cvar == "physicsLevel" then
        local t = { [0]="None", [1]="Player Only", [2]="Full" }
        return t[n] or rawVal

    elseif cvar == "ResampleSharpness" then
        return (n == 0) and "Off" or tostring(n)
    end

    return rawVal
end

-- Lit la valeur actuelle d'une CVar (safe via pcall)
function OPT.GetRaw(cvar)
    local ok, val = pcall(GetCVar, cvar)
    return (ok and val) and val or nil
end

-- Vérifie si une CVar est déjà à la valeur optimale
function OPT.IsOptimal(cvar, optimal)
    local raw = OPT.GetRaw(cvar)
    if not raw then return false end
    local n1, n2 = tonumber(raw), tonumber(optimal)
    if n1 and n2 then return n1 == n2 end
    return string.lower(tostring(raw)) == string.lower(tostring(optimal))
end

-- =====================================
-- APPLY ALL
-- =====================================
function OPT.ApplyAll()
    local db = TomoModForeverDB and TomoModForeverDB.cvarOptimizer
    if not db then return end

    -- Sauvegarder les valeurs actuelles (une seule fois)
    if not db.backup then
        db.backup = {}
        for _, entry in ipairs(OPT.CVARS) do
            local raw = OPT.GetRaw(entry.cvar)
            if raw then db.backup[entry.cvar] = raw end
        end
    end

    local ok, fail = 0, 0
    for _, entry in ipairs(OPT.CVARS) do
        if pcall(SetCVar, entry.cvar, entry.optimal) then
            ok = ok + 1
        else
            fail = fail + 1
        end
    end

    local msg = string.format("|cffffd100TomoModForever:|r %s (%d ok", TomoMod_L["msg_cvar_applied"], ok)
    if fail > 0 then msg = msg .. ", " .. fail .. " ignorés" end
    print(msg .. ")")

    -- Proposer un reload
    StaticPopup_Show("TOMOMOD_CVAR_RELOAD")
end

-- =====================================
-- REVERT ALL
-- =====================================
function OPT.RevertAll()
    local db = TomoModForeverDB and TomoModForeverDB.cvarOptimizer
    if not db or not db.backup then
        print("|cffffd100TomoModForever:|r " .. TomoMod_L["msg_cvar_no_backup"])
        return
    end

    local ok = 0
    for cvar, val in pairs(db.backup) do
        if pcall(SetCVar, cvar, val) then ok = ok + 1 end
    end

    db.backup = nil

    print(string.format("|cffffd100TomoModForever:|r %s (%d restaurées)", TomoMod_L["msg_cvar_reverted"], ok))
    StaticPopup_Show("TOMOMOD_CVAR_RELOAD")
end

-- =====================================
-- APPLY / REVERT INDIVIDUEL
-- =====================================
function OPT.ApplyOne(cvar, optimal)
    local db = TomoModForeverDB and TomoModForeverDB.cvarOptimizer
    if not db then return false end

    if not db.individualBackup then db.individualBackup = {} end

    -- Sauvegarder uniquement si pas déjà backup
    if not db.individualBackup[cvar] then
        local raw = OPT.GetRaw(cvar)
        if raw then db.individualBackup[cvar] = raw end
    end

    return pcall(SetCVar, cvar, optimal)
end

function OPT.RevertOne(cvar)
    local db = TomoModForeverDB and TomoModForeverDB.cvarOptimizer
    if not db or not db.individualBackup or not db.individualBackup[cvar] then
        return false
    end

    local ok = pcall(SetCVar, cvar, db.individualBackup[cvar])
    if ok then db.individualBackup[cvar] = nil end
    return ok
end

function OPT.HasIndividualBackup(cvar)
    local db = TomoModForeverDB and TomoModForeverDB.cvarOptimizer
    return db and db.individualBackup and db.individualBackup[cvar] ~= nil
end

function OPT.HasGlobalBackup()
    local db = TomoModForeverDB and TomoModForeverDB.cvarOptimizer
    return db and db.backup ~= nil
end

-- =====================================
-- DIALOG RELOAD UI
-- =====================================
local dialogRegistered = false
local function RegisterDialog()
    if dialogRegistered then return end
    dialogRegistered = true
    StaticPopupDialogs["TOMOMOD_CVAR_RELOAD"] = TomoMod_SecureReload.HookPopup({
        text = "|cffffd100TomoModForever — CVars|r\n\n"
            .. "Paramètres appliqués.\n\n"
            .. "|cffffaa00Un ReloadUI est recommandé pour activer certains changements.|r",
        button1 = "ReloadUI",
        button2 = "Plus tard",
        OnAccept = function() TomoMod_SecureReload.Reload() end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    })
end

-- =====================================
-- CONFORT : CAMÉRA ET EFFETS D'ÉCRAN (1.2.0)
-- =====================================
-- Bascules persistantes, contrairement au tableau "optimal" ci-dessus qui
-- s'applique une fois. Réglages dans TomoModForeverDB.cameraFx ; la valeur
-- trouvée avant notre premier changement est gardée dans cameraFx.orig et
-- remise quand on décoche, pour ne jamais écraser un réglage du joueur.
OPT.COMFORT = {
    -- Le client Forever plafonne le facteur de zoom à 2.6 (1.9 par défaut).
    { key = "maxZoom",     cvar = "cameraDistanceMaxZoomFactor", on = "2.6" },
    -- ffxGlow porte le flou d'ivresse (et le léger halo plein écran).
    { key = "noDrunkHaze", cvar = "ffxGlow",   on = "0" },
    -- Écran gris à la mort et teinte violette du Néant.
    { key = "noDeathFx",   cvar = "ffxDeath",  on = "0" },
    { key = "noDeathFx",   cvar = "ffxNether", on = "0" },
    -- Scintillement sur les objets de quête à ramasser (1.2.7, inspiré de
    -- ForeverLootSparkles). Les préréglages graphiques le recoupent : il est
    -- réappliqué après chaque changement de qualité (voir WATCHED plus bas).
    -- Le mode contour du joueur (graphicsOutlineMode) n'est pas touché.
    -- Le retrait ne prend effet qu'après un redémarrage du jeu (/reload ne
    -- suffit pas) : restartOff affiche un rappel dans le chat.
    { key = "lootSparkles", cvar = "outlineModeShowLootEffectWhenDisabled", on = "1", restartOff = true },
}

-- Graphismes plus jolis (1.2.2), même principe, réglages dans
-- TomoModForeverDB.graphicsFx. Tous désactivés par défaut : ils coûtent des
-- FPS. Une CVar absente du client est ignorée.
OPT.GRAPHICS = {
    { key = "groundDensity", cvar = "groundEffectDensity",   on = "256"  },
    { key = "groundFade",    cvar = "groundEffectFade",      on = "370"  },
    { key = "groundDist",    cvar = "groundEffectDist",      on = "500"  },
    { key = "sharpen",       cvar = "ResampleAlwaysSharpen", on = "1"    },
    { key = "objFade",       cvar = "lodObjectFadeScale",    on = "200"  },
    { key = "objCull",       cvar = "lodObjectCullSize",     on = "8"    },
    { key = "terrainLod",    cvar = "terrainLodDist",        on = "1000" },
    { key = "reflection",    cvar = "reflectionMode",        on = "3"    },
    { key = "weather",       cvar = "weatherDensity",        on = "3"    },
}

local GROUPS = {
    { db = "cameraFx",   list = OPT.COMFORT  },
    { db = "graphicsFx", list = OPT.GRAPHICS },
}

local comfortPending = false

-- "2.6" et "2.5999999046326" sont la même valeur pour le client.
local function Same(a, b)
    local na, nb = tonumber(a), tonumber(b)
    if na and nb then return math.abs(na - nb) < 0.01 end
    return tostring(a) == tostring(b)
end

local function ApplyGroup(db, list)
    db.orig = db.orig or {}
    for _, e in ipairs(list) do
        local raw = OPT.GetRaw(e.cvar)
        if raw then
            if db[e.key] then
                if not Same(raw, e.on) then
                    if db.orig[e.cvar] == nil then db.orig[e.cvar] = raw end
                    pcall(SetCVar, e.cvar, e.on)
                end
            elseif db.orig[e.cvar] ~= nil then
                pcall(SetCVar, e.cvar, db.orig[e.cvar])
                db.orig[e.cvar] = nil
                if e.restartOff then
                    print("|cffffd100TomoModForever|r " .. (TomoMod_L and TomoMod_L["sparkles_restart"]
                        or "Restart the game to remove the quest item sparkles (/reload is not enough)."))
                end
            end
        end
    end
end

function OPT.ApplyComfort()
    if not TomoModForeverDB then return end
    -- Certaines CVars caméra sont refusées en combat : on rejoue après.
    if InCombatLockdown() then comfortPending = true; return end
    comfortPending = false
    for _, g in ipairs(GROUPS) do
        local db = TomoModForeverDB[g.db]
        if type(db) == "table" then ApplyGroup(db, g.list) end
    end
end

-- La CVar existe-t-elle sur ce client ? (pour griser l'option sinon)
function OPT.HasCVar(cvar)
    return OPT.GetRaw(cvar) ~= nil
end

-- =====================================
-- INITIALISATION
-- =====================================
function OPT.Initialize()
    if not TomoModForeverDB then return end

    if not TomoModForeverDB.cvarOptimizer then
        TomoModForeverDB.cvarOptimizer = {
            backup           = nil,  -- backup global (Apply All)
            individualBackup = nil,  -- backup par CVar
        }
    end

    RegisterDialog()

    -- Le jeu remet parfois le zoom max par défaut au chargement : on
    -- réapplique à chaque entrée dans le monde, puis 5 s plus tard (les
    -- réglages synchronisés du compte peuvent arriver en retard).
    -- Un préréglage graphique recoupe le scintillement des objets de quête :
    -- on réapplique 1 s après tout changement de qualité.
    local WATCHED = {
        graphicsquality = true,
        raidgraphicsquality = true,
        outlinemodeshowlooteffectwhendisabled = true,
    }
    local applyAt
    local timer = CreateFrame("Frame")
    timer:Hide()
    timer:SetScript("OnUpdate", function(self)
        if GetTime() >= applyAt then
            self:Hide()
            OPT.ApplyComfort()
        end
    end)
    local function Schedule(delay)
        applyAt = GetTime() + delay
        timer:Show()
    end

    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    pcall(f.RegisterEvent, f, "CVAR_UPDATE")
    f:SetScript("OnEvent", function(_, event, arg1)
        if event == "CVAR_UPDATE" then
            -- Notre propre SetCVar repasse ici : ApplyComfort ne fait rien
            -- quand la valeur est déjà la bonne, donc pas de boucle.
            if type(arg1) == "string" and WATCHED[string.lower(arg1)] then Schedule(1) end
            return
        end
        if event == "PLAYER_REGEN_ENABLED" and not comfortPending then return end
        OPT.ApplyComfort()
        if event == "PLAYER_ENTERING_WORLD" then Schedule(5) end
    end)
    OPT.ApplyComfort()
end

_G.TomoMod_CVarOptimizer = OPT
