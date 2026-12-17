-- =====================================================================
-- CooldownForge -- Import / Export (Lot 6)
-- Dedicated per-class share strings. Same pipeline as Core/Profiles:
--   Serialize (TomoSerialize-1.0) -> CompressDeflate{level=1} -> EncodeForPrint
-- and the reverse on import. Position is stripped on export; import merges
-- by bar id (absent -> appended, existing -> replaced) and never touches
-- other classes. Requires CDF_Core + CDF_API + CDF_Catalog.
-- =====================================================================

local CDF = TomoMod_CooldownForge

CDF.EXPORT_HEADER  = "TOMOCDF"
CDF.EXPORT_VERSION = 1

-- [L1] The encode/decode pipeline moved to Core/Forge/ForgeIO.lua and is
-- shared by every share string in the addon. Same libs, same error texts.
local codec

local function getCodec()
    if not codec and TomoMod_Forge and TomoMod_Forge.IO then
        codec = TomoMod_Forge.IO.MakeCodec(CDF.EXPORT_HEADER, CDF.EXPORT_VERSION, "CooldownForge")
    end
    return codec
end

-- ---------------------------------------------------------------------
-- Export: returns encoded string, or nil + reason.
-- ---------------------------------------------------------------------
function CDF.Export(class)
    if not getCodec() then return nil, "Librairies manquantes (LibSerialize / LibDeflate)" end
    class = class or CDF.PlayerClass()
    local bars = class and CDF.GetClassBars(class)
    if not bars then return nil, "Classe invalide" end

    local out = {}
    for i = 1, #bars do
        local b = CopyTable(bars[i])
        b.position = nil          -- personal; stripped on export
        out[i] = b
    end
    local payload = {
        _header  = CDF.EXPORT_HEADER,
        _version = CDF.EXPORT_VERSION,
        class    = class,
        bars     = out,
    }

    return getCodec().Encode(payload)
end

-- ---------------------------------------------------------------------
-- [S2] Export a single bar as a shareable asset. Same envelope as the
-- class export (header/version unchanged: older clients fail gracefully
-- with "Donnees manquantes" instead of a version error).
-- ---------------------------------------------------------------------
function CDF.ExportBar(class, id)
    if not getCodec() then return nil, "Librairies manquantes (LibSerialize / LibDeflate)" end
    class = class or CDF.PlayerClass()
    local bar = class and id and CDF.GetBar(class, id)
    if not bar then return nil, "Barre introuvable" end

    local b = CopyTable(bar)
    b.position = nil              -- personal; stripped on export
    local payload = {
        _header  = CDF.EXPORT_HEADER,
        _version = CDF.EXPORT_VERSION,
        class    = class,
        bar      = b,
    }

    return getCodec().Encode(payload)
end

-- ---------------------------------------------------------------------
-- Import: merges into payload.class by bar id. Returns true, { class, count }
-- on success, or false + reason. Never overwrites other classes.
-- [S2] Also accepts single-bar payloads (payload.bar): the bar is always
-- APPENDED under a fresh id so a shared asset never clobbers local bars.
-- ---------------------------------------------------------------------
function CDF.Import(str)
    if not getCodec() then return false, "Librairies manquantes (LibSerialize / LibDeflate)" end
    local payload, reason = getCodec().Decode(str)
    if not payload then return false, reason end
    if type(payload.class) ~= "string"
        or (type(payload.bars) ~= "table" and type(payload.bar) ~= "table") then
        return false, "Donnees manquantes"
    end

    local class = payload.class
    local arr = CDF.GetClassBars(class)
    if not arr then return false, "Classe cible invalide" end

    -- [S2] single-bar payload: sanitize, revalidate entries, fresh id, append
    if type(payload.bar) == "table" then
        local ib = payload.bar
        CDF.SanitizeBar(ib)
        local clean = {}
        for _, e in ipairs(ib.entries or {}) do
            if CDF.ValidateEntry(e) then clean[#clean + 1] = CDF.NewEntrySchema(e) end
        end
        ib.entries = clean
        ib.position = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 }
        ib.id = CDF.genBarId(arr)
        arr[#arr + 1] = ib
        return true, { class = class, count = 1, barId = ib.id }
    end

    -- Index existing bars by id for merge-by-id.
    local byId = {}
    for i = 1, #arr do byId[arr[i].id] = i end

    local count = 0
    for _, ib in ipairs(payload.bars) do
        if type(ib) == "table" then
            CDF.SanitizeBar(ib)
            -- Keep only valid entries (defensive against malformed imports).
            local clean = {}
            for _, e in ipairs(ib.entries or {}) do
                if CDF.ValidateEntry(e) then clean[#clean + 1] = CDF.NewEntrySchema(e) end
            end
            ib.entries = clean
            -- Position is personal; give the imported bar a neutral default.
            ib.position = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 }
            if type(ib.id) ~= "string" or ib.id == "" then ib.id = CDF.genBarId(arr) end

            local existing = byId[ib.id]
            if existing then
                arr[existing] = ib
            else
                arr[#arr + 1] = ib
                byId[ib.id] = #arr
            end
            count = count + 1
        end
    end

    return true, { class = class, count = count }
end

-- =====================================================================
-- [2.1.1] /tmf cdtest -- what the client answers to CooldownForge.
--
-- Before deciding anything about the spell bars on Forever: the same
-- questions CooldownForge asks the game, answered here and now, printed
-- without ever touching a secret value (shown as <secret>).
--   /tmf cdtest                 client, APIs, Blizzard lists, your bars
--   /tmf cdtest <id|name>       one spell: name, known, ranks, cooldown
--   /tmf cdtest aura <id|name>  one buff on you: readable or not
--   /tmf cdtest combat [...]    the same, run by itself 3 s into the
--                               next fight (no typing in combat needed)
-- The last report is kept in TomoModForeverDB.cdTestLast (WTF folder).
-- =====================================================================
do
    local P = "|cffffd100TMF cdtest|r "
    local lines

    local function Out(fmt, ...)
        local s = select("#", ...) > 0 and fmt:format(...) or fmt
        lines[#lines + 1] = s
        print(P .. s)
    end

    local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end
    local function S(v)
        if Secret(v) then return "|cffff8040<secret>|r" end
        if v == nil then return "nil" end
        return tostring(v)
    end
    local function Has(t, k) return type(t) == "table" and type(t[k]) == "function" end
    local function Yes(b) return b and "|cff40ff40oui|r" or "|cffff4040non|r" end

    -- Spell by id or by name (the name gives the rank in your spellbook).
    local function ResolveSpell(arg)
        local id = tonumber(arg)
        if id then return id, nil end
        if not (arg and arg ~= "" and C_Spell and C_Spell.GetSpellInfo) then return nil end
        local ok, info = pcall(C_Spell.GetSpellInfo, arg)
        if ok and type(info) == "table" and not Secret(info.spellID) then return info.spellID, arg end
        return nil
    end

    local function Client()
        local _, build, _, toc = GetBuildInfo()
        local names = {}
        for k, v in pairs(_G) do
            if type(k) == "string" and k:find("^WOW_PROJECT_") and v == WOW_PROJECT_ID and k ~= "WOW_PROJECT_ID" then
                names[#names + 1] = k
            end
        end
        Out("Client : build %s, interface %s, WOW_PROJECT_ID %s (%s)", S(build), S(toc), S(WOW_PROJECT_ID),
            #names > 0 and table.concat(names, ", ") or "?")
        local R = C_RestrictedActions
        local restricted = R and R.IsAddOnRestrictionActive and select(2, pcall(R.IsAddOnRestrictionActive, 0))
        Out("En combat : %s   restriction des addons (combat) : %s", Yes(InCombatLockdown()), S(restricted))
    end

    local function Apis()
        local cd = CreateFrame("Cooldown", nil, UIParent, "CooldownFrameTemplate")
        local bar = CreateFrame("StatusBar", nil, UIParent)
        cd:Hide(); bar:Hide()
        local D = C_DurationUtil
        Out("API : GetSpellCooldown %s, GetSpellCooldownDuration %s, GetSpellChargeDuration %s",
            Yes(Has(C_Spell, "GetSpellCooldown")), Yes(Has(C_Spell, "GetSpellCooldownDuration")),
            Yes(Has(C_Spell, "GetSpellChargeDuration")))
        Out("API : Cooldown:SetCooldownFromDurationObject %s, StatusBar:SetTimerDuration %s, texte du jeu (DurationTextBinding) %s",
            Yes(cd.SetCooldownFromDurationObject ~= nil), Yes(bar.SetTimerDuration ~= nil),
            Yes(Has(D, "CreateDurationTextBinding")))
        Out("API : GetAuraDuration %s, GetPlayerAuraBySpellID %s, GetTotemDuration %s, C_CooldownViewer %s",
            Yes(Has(C_UnitAuras, "GetAuraDuration")), Yes(Has(C_UnitAuras, "GetPlayerAuraBySpellID")),
            Yes(type(_G.GetTotemDuration) == "function"), Yes(C_CooldownViewer ~= nil))
        local spec = GetSpecialization and select(2, pcall(GetSpecialization))
        Out("Spécialisation : GetSpecialization %s, CooldownForge lit %s", S(spec), S(CDF.CurrentSpecID()))
        local viewers = {}
        for _, n in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }) do
            viewers[#viewers + 1] = n:gsub("CooldownViewer", "") .. " " .. (_G[n] and "oui" or "non")
        end
        Out("Fenêtres de Blizzard : %s", table.concat(viewers, ", "))
        for _, key in ipairs({ "essential", "utility", "buff" }) do
            local ids, status = CDF.GetViewerSpellIDs(key)
            Out("Liste Blizzard « %s » : %s, %d sort(s)", key, status, ids and #ids or 0)
        end
    end

    local function Bars()
        local _, class = UnitClass("player")
        local db = TomoModForeverDB and TomoModForeverDB.cooldownForge
        local bars = db and db.bars and db.bars[class]
        if type(bars) ~= "table" or #bars == 0 then Out("Tes barres (%s) : aucune", class) return end
        Out("Tes barres (%s) : %d", class, #bars)
        local shown = 0
        for bi, bar in ipairs(bars) do
            Out("  Barre %d « %s » : %d entrée(s), visibilité %s", bi, tostring(bar.name or bar.id),
                #(bar.entries or {}), CDF.GetBarVisibility(bar))
            for _, e in ipairs(bar.entries or {}) do
                if shown >= 15 then break end
                shown = shown + 1
                local r = CDF.ResolveEntry(e)
                Out("    %s %s : nom %s, affichée %s%s", tostring(e.kind), S(e.id or e.preset or e.slot),
                    S(r and r.name), Yes(CDF.IsEntryVisible(e)), e.mode == "aura" and " (effet)" or "")
            end
        end
    end

    local function Spell(arg)
        local id, byName = ResolveSpell(arg)
        if not id then Out("Sort « %s » : introuvable (ni ID, ni nom dans ton livre de sorts)", tostring(arg)) return end
        local name = C_Spell.GetSpellName and C_Spell.GetSpellName(id)
        local sub = C_Spell.GetSpellSubtext and select(2, pcall(C_Spell.GetSpellSubtext, id))
        Out("Sort %s%s : nom %s %s, rang %s", S(id), byName and (" (trouvé par le nom « " .. byName .. " »)") or "",
            S(name), name == nil and "|cffff8040(nom chiffré ou inconnu)|r" or "", S(sub))
        Out("  Connu : IsSpellKnown %s, IsPlayerSpell %s  -  CooldownForge le voit %s",
            S(IsSpellKnown and IsSpellKnown(id)), S(IsPlayerSpell and IsPlayerSpell(id)), Yes(CDF.isSpellKnown(id)))
        if name and not byName then
            local okN, info = pcall(C_Spell.GetSpellInfo, name)
            local top = okN and type(info) == "table" and info.spellID
            if top and not Secret(top) and top ~= id then
                Out("  |cffffd100Rangs|r : ton livre de sorts donne l'ID %s pour ce nom (rang suivi : %s)", S(top), S(id))
            end
        end
        local ok, c = pcall(C_Spell.GetSpellCooldown, id)
        if ok and type(c) == "table" then
            Out("  Recharge : début %s, durée %s, isActive %s, isEnabled %s, isOnGCD %s",
                S(c.startTime), S(c.duration), S(c.isActive), S(c.isEnabled), S(c.isOnGCD))
        else
            Out("  Recharge : %s", ok and "rien" or ("erreur " .. S(c)))
        end
        local okD, dur = pcall(C_Spell.GetSpellCooldownDuration, id)
        if okD and dur ~= nil then
            local okZ, zero = pcall(function() return dur:IsZero() end)
            local okR, left = pcall(function() return dur:GetRemainingDuration() end)
            Out("  Objet de durée : %s, à zéro %s, restant %s", type(dur), okZ and S(zero) or "?", okR and S(left) or "?")
            local cd = CreateFrame("Cooldown", nil, UIParent, "CooldownFrameTemplate")
            cd:SetSize(1, 1); cd:SetPoint("CENTER"); cd:SetAlpha(0)
            local okC, err = pcall(cd.SetCooldownFromDurationObject, cd, dur)
            Out("  Dessin par le jeu (SetCooldownFromDurationObject) : %s", okC and "|cff40ff40accepté|r" or ("|cffff4040refusé|r " .. S(err)))
            cd:Hide()
        else
            Out("  Objet de durée : %s", okD and "nil" or ("erreur " .. S(dur)))
        end
        local okCh, ch = pcall(C_Spell.GetSpellCharges, id)
        if okCh and type(ch) == "table" then
            Out("  Charges : %s / %s", S(ch.currentCharges), S(ch.maxCharges))
        end
        local res = CDF.ResolveEntry({ kind = "spell", id = id })
        local state = res and CDF.GetCooldownState(res)
        Out("  CooldownForge : prêt %s", state and S(CDF.IsReady(res, state)) or "?")
    end

    -- One engine probe per tested aura, kept for the session: the engine
    -- needs a moment to fill it, and it has to exist before the fight.
    local probes = {}
    local lastIID = {}   -- aura instance seen out of combat, by spell
    local function ProbeFor(id)
        if probes[id] ~= nil then return probes[id] or nil end
        local AC = TomoMod_AuraContainer
        if not (AC and AC.IsAvailable and AC.IsAvailable() and AC.CreateAuraProbe) then probes[id] = false return nil end
        local holder = CreateFrame("Frame", nil, UIParent)
        holder:SetSize(1, 1); holder:SetPoint("CENTER"); holder:SetAlpha(0)
        local cd = CreateFrame("Cooldown", nil, holder, "CooldownFrameTemplate")
        cd:SetAllPoints(holder)
        local include = {}
        for _, c in ipairs(CDF.AuraCandidates and CDF.AuraCandidates(id) or { id }) do include[c] = true end
        include[id] = true
        local probe = AC.CreateAuraProbe(holder, include, cd)
        probes[id] = probe or false
        return probe
    end

    local function Aura(arg)
        local id = ResolveSpell(arg)
        if not id then Out("Effet « %s » : introuvable", tostring(arg)) return end
        local okP, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
        if okP and type(a) == "table" and not Secret(a) and not Secret(a.auraInstanceID) then lastIID[id] = a.auraInstanceID end
        Out("Effet %s (%s) : lecture directe (GetPlayerAuraBySpellID) %s", S(id), S(C_Spell.GetSpellName and C_Spell.GetSpellName(id)),
            okP and (a == nil and "rien" or (Secret(a) and S(a) or ("trouvé, instance " .. S(a.auraInstanceID)))) or "erreur")
        if InCombatLockdown() then
            -- Reading the buff list in combat is what taints: not done here.
            Out("  Liste de tes buffs : non lue en combat (le jeu la refuse aux addons)")
        else
            local n, found = 0, false
            for i = 1, 40 do
                local ok, d = pcall(C_UnitAuras.GetBuffDataByIndex, "player", i)
                if not ok or d == nil then break end
                n = n + 1
                if not Secret(d) and not Secret(d.spellId) and d.spellId == id then found = true end
            end
            Out("  Liste de tes buffs : %d  -  celui-ci dedans %s", n, Yes(found))
        end
        -- The three ways CooldownForge has for a fight.
        local ids = CDF.GetViewerSpellIDs("buff")
        local inViewer = false
        for _, v in ipairs(ids or {}) do if v == id then inViewer = true end end
        Out("  1. Buffs suivis de Blizzard : ce sort dans la liste %s", Yes(inViewer))
        Out("  2. Registre de TMF (appris hors combat) : %s", Yes(CDF.IsAuraIDReadable and CDF.IsAuraIDReadable(id)))
        local AC = TomoMod_AuraContainer
        local probe = ProbeFor(id)
        Out("  3. Sonde du jeu (AuraContainer) : disponible %s, créée %s, aura vue %s",
            Yes(AC and AC.IsAvailable and AC.IsAvailable()), Yes(probe ~= nil),
            probe and Yes(AC.ProbeActive(probe)) or "-")
        if probe then
            local okB, bs = pcall(function() return probe.button and probe.button:IsShown() end)
            local okC, cs = pcall(function() return probe.cooldown:IsShown() end)
            local okW, w = pcall(function() return probe.button and probe.button:GetWidth() end)
            Out("     détail sonde : bouton créé %s, bouton affiché %s, largeur %s, recharge affichée %s",
                Yes(probe.button ~= nil), okB and S(bs) or "erreur", okW and S(w) or "erreur", okC and S(cs) or "erreur")
        end
        -- 4. The instance learned out of combat, asked by its number.
        local iid = lastIID[id]
        if iid then
            local okD, d = pcall(C_UnitAuras.GetAuraDuration, "player", iid)
            local okI, info = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", iid)
            Out("  4. Par son numéro (%s) : GetAuraDuration %s  -  GetAuraDataByAuraInstanceID %s", S(iid),
                okD and (d == nil and "rien" or type(d)) or ("erreur " .. S(d)),
                okI and (info == nil and "rien" or (Secret(info) and S(info) or ("trouvé, sort " .. S(info.spellId)))) or ("erreur " .. S(info)))
            if okD and d ~= nil then
                local cd = CreateFrame("Cooldown", nil, UIParent, "CooldownFrameTemplate")
                cd:SetSize(1, 1); cd:SetPoint("CENTER"); cd:SetAlpha(0)
                local okS = pcall(cd.SetCooldownFromDurationObject, cd, d)
                local okV, shown = pcall(cd.IsShown, cd)
                Out("     dessin par le jeu : %s, recharge affichée %s", okS and "accepté" or "refusé", okV and S(shown) or "erreur")
                cd:Hide()
            end
        else
            Out("  4. Par son numéro : pas encore appris (lance ce test une fois hors combat, aura sur toi)")
        end
        -- 5. Blizzard's own icon in the Tracked Buffs window.
        local V = _G.BuffIconCooldownViewer
        local found
        if V and V.GetChildren and C_CooldownViewer then
            for _, item in ipairs({ V:GetChildren() }) do
                local cdID = item.cooldownID
                if cdID and not Secret(cdID) then
                    local okInf, inf = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cdID)
                    local sid = okInf and type(inf) == "table" and (inf.overrideSpellID or inf.spellID)
                    if sid and not Secret(sid) and sid == id then found = item break end
                end
            end
        end
        if found then
            local okS, shown = pcall(found.IsShown, found)
            local okA, alpha = pcall(found.GetAlpha, found)
            local cdw = found.Cooldown
            local okC, cshown = pcall(function() return cdw and cdw:IsShown() end)
            Out("  5. Icône de Blizzard : trouvée, affichée %s, opacité %s, recharge affichée %s, instance %s",
                okS and S(shown) or "erreur", okA and S(alpha) or "erreur", okC and S(cshown) or "erreur", S(found.auraInstanceID))
        else
            Out("  5. Icône de Blizzard : %s", V and "pas trouvée dans la fenêtre des buffs suivis" or "fenêtre absente")
        end
        local st = CDF.GetAuraState and CDF.GetAuraState(id)
        Out("  CooldownForge sans sonde : actif %s", S(st and st.active))
    end

    local function Run(rest)
        lines = {}
        local what, arg = (rest or ""):match("^(%S*)%s*(.-)$")
        Out("---- %s ----", date("%Y-%m-%d %H:%M:%S"))
        Client()
        if what:lower() == "aura" then Aura(arg)
        elseif what ~= "" then Spell(rest)
        else Apis(); Bars() end
        if TomoModForeverDB then TomoModForeverDB.cdTestLast = lines end
    end

    -- Combat mode: once 1 s into the next fight, then again 0.5 s after each
    -- cast of the tested spell (its cooldown is then running), at most 3
    -- times, as long as the fight lasts. A cast whose spell ID is secret
    -- counts as a match: better a report too many than none.
    local armed, armedID, runs
    local combat = CreateFrame("Frame")
    local function Disarm()
        combat:UnregisterAllEvents()
        armed, armedID = nil, nil
    end
    combat:SetScript("OnEvent", function(_, event, unit, _, spellID)
        if event == "PLAYER_REGEN_DISABLED" then
            local rest = armed
            runs = runs + 1
            C_Timer.After(1, function() if armed then Run(rest) end end)
        elseif event == "PLAYER_REGEN_ENABLED" then
            if armed then print(P .. "fin du combat : test terminé (" .. runs .. " rapport(s)).") end
            Disarm()
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" and unit == "player" and armedID then
            if not Secret(spellID) and spellID ~= armedID then return end
            if runs >= 4 then return end
            runs = runs + 1
            local rest = armed
            C_Timer.After(0.5, function() if armed then Run(rest) end end)
        end
    end)

    function CDF.Probe(rest)
        rest = rest or ""
        -- "combat" anywhere among the first words: "combat aura X" = "aura combat X".
        local words, isCombat = {}, false
        for w in rest:gmatch("%S+") do
            if w:lower() == "combat" and not isCombat then isCombat = true else words[#words + 1] = w end
        end
        rest = table.concat(words, " ")
        if isCombat then
            armed, runs = rest, 0
            local what = rest:match("^(%S*)")
            armedID = (what:lower() ~= "aura" and rest ~= "") and ResolveSpell(rest) or nil
            if what:lower() == "aura" then
                local id = ResolveSpell(rest:match("^%S+%s*(.-)$"))
                if id then
                    ProbeFor(id)   -- built now, filled before the fight
                    local okP, au = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
                    if okP and type(au) == "table" and not Secret(au) and not Secret(au.auraInstanceID) then
                        lastIID[id] = au.auraInstanceID   -- its number, while it can still be read
                    end
                end
            end
            combat:RegisterEvent("PLAYER_REGEN_DISABLED")
            combat:RegisterEvent("PLAYER_REGEN_ENABLED")
            if armedID then combat:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player") end
            print(P .. "prêt : le test tournera 1 s après le début du prochain combat"
                .. (armedID and ", puis juste après chaque lancer de ce sort (3 fois au plus)." or "."))
            return
        end
        Run(rest)
    end
end
