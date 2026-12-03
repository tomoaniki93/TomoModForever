-- ============================================================
-- Installer.lua — Assistant d'installation « presets d'abord »
-- ------------------------------------------------------------
-- TomoMod 3.0
--
-- Flow :
--   1. Bienvenue
--   2. Choix d'archétype (cartes) -> applique un preset
--   3a. Si preset : Récap / Reload          (~3 écrans, 30 s)
--   3b. Si "Personnalisé" : 3 pages groupées (Cadres / Barres &
--       Skins / Confort) -> Récap / Reload
--
-- S'appuie sur TomoMod_Presets (Config/Presets.lua) pour écrire
-- une configuration cohérente. La navigation opère sur une liste
-- `flow` reconstruite selon le chemin choisi (preset vs custom).
--
-- API publique conservée : INS.Show / INS.Hide / INS.Toggle
-- (référencées par Init.lua et Panels/General.lua).
-- ============================================================

TomoMod_Installer = TomoMod_Installer or {}
local INS = TomoMod_Installer
local P   = TomoMod_Presets

local FONT      = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local FONT_BOLD = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local LOGO_TEX  = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Logo2.tga"
local ICON_PATH = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\icons\\"
local WHITE     = "Interface\\Buttons\\WHITE8x8"

-- ------------------------------------------------------------
-- LOCALES (nouvelles chaînes du flow v3 — FR + EN, autonome)
-- ------------------------------------------------------------
if TomoMod_RegisterLocale then
    TomoMod_RegisterLocale("enUS", {
        ["ins_v3_welcome_desc"]      = "Welcome! This quick setup gets you a clean, complete interface in seconds.\n\nPick a setup that matches how you play — you can fine-tune everything afterwards from |cffffd100/tmf|r. Prefer to choose every option yourself? Pick |cffc89530Custom|r.",
        ["ins_pick_title"]           = "Choose your setup",
        ["ins_pick_subtitle"]        = "Select a play style below. Everything stays adjustable later via /tmf.",
        ["ins_pick_recommended"]     = "Recommended",
        ["ins_custom_frames_title"]  = "Frames",
        ["ins_custom_barsskins_title"] = "Bars & Skins",
        ["ins_custom_mythicqol_title"] = "Comfort",
        ["ins_custom_frames_intro"]  = "Enable the frames you want. Sensible options are pre-selected.",
        ["ins_custom_barsskins_intro"] = "Action bar skin and the visual skins for chat, bags, tooltips and more.",
        ["ins_custom_mythicqol_intro"] = "Interface extras, automations and sound.",
        ["ins_recap_title"]          = "All set",
        ["ins_recap_preset"]         = "Setup applied: |cffffd100%s|r",
        ["ins_recap_custom"]         = "Your custom setup is ready",
        ["ins_recap_desc"]           = "Reload your interface to apply everything. You can reopen this assistant anytime with |cffffd100/tmf install|r, and open the full configuration panel with |cffffd100/tmf|r.",
        -- [1.4.0] Look step
        ["ins_look_title"]           = "Your look",
        ["ins_look_intro"]           = "Choose how your interface looks. Everything changes again later in |cffffd100/tmf|r.",
        ["ins_look_frames"]          = "Unit frames",
        ["ins_look_tmf_desc"]        = "Clean and compact bars. The default.",
        ["ins_look_forever_desc"]    = "Class name strip, bronze and gold border.",
        ["ins_look_anim_desc"]       = "Animated halo around your character.",
        ["ins_look_colour"]          = "Colour of the patterns",
        ["ins_look_colour_info"]     = "Moulding, corners and plates of the chat, the minimap and the damage meter.",
        ["ins_look_recap"]           = "Look: |cffffd100%s|r frames, |cffffd100%s|r patterns",
    })
    TomoMod_RegisterLocale("frFR", {
        ["ins_v3_welcome_desc"]      = "Bienvenue ! Cet assistant rapide te prépare une interface propre et complète en quelques secondes.\n\nChoisis une configuration qui correspond à ta façon de jouer — tu pourras tout ajuster ensuite via |cffffd100/tmf|r. Tu préfères choisir chaque option toi-même ? Prends |cffc89530Personnalisé|r.",
        ["ins_pick_title"]           = "Choisis ta configuration",
        ["ins_pick_subtitle"]        = "Sélectionne un style de jeu ci-dessous. Tout reste ajustable ensuite via /tmf.",
        ["ins_pick_recommended"]     = "Recommandé",
        ["ins_custom_frames_title"]  = "Cadres",
        ["ins_custom_barsskins_title"] = "Barres & Skins",
        ["ins_custom_mythicqol_title"] = "Confort",
        ["ins_custom_frames_intro"]  = "Active les cadres que tu veux. Les options conseillées sont pré-cochées.",
        ["ins_custom_barsskins_intro"] = "Skin des barres d'action et skins visuels : chat, sacs, infobulles et plus.",
        ["ins_custom_mythicqol_intro"] = "Options d'interface, automatisations et son.",
        ["ins_recap_title"]          = "Tout est prêt",
        ["ins_recap_preset"]         = "Configuration appliquée : |cffffd100%s|r",
        ["ins_recap_custom"]         = "Ta configuration personnalisée est prête",
        ["ins_recap_desc"]           = "Recharge ton interface pour tout appliquer. Tu peux rouvrir cet assistant à tout moment avec |cffffd100/tmf install|r, et ouvrir le panneau de configuration complet avec |cffffd100/tmf|r.",
        -- [1.4.0] Étape Visuel
        ["ins_look_title"]           = "Ton visuel",
        ["ins_look_intro"]           = "Choisis l'apparence de ton interface. Tout se change encore ensuite dans |cffffd100/tmf|r.",
        ["ins_look_frames"]          = "Cadres d'unité",
        ["ins_look_tmf_desc"]        = "Barres nettes et compactes. Le style par défaut.",
        ["ins_look_forever_desc"]    = "Bandeau de nom de classe, cadre bronze et or.",
        ["ins_look_anim_desc"]       = "Halo animé autour de ton personnage.",
        ["ins_look_colour"]          = "Couleur des motifs",
        ["ins_look_colour_info"]     = "Moulures, coins et plaques du chat, de la minimap et du damage meter.",
        ["ins_look_recap"]           = "Visuel : cadres |cffffd100%s|r, motifs |cffffd100%s|r",
    })
end

local L = TomoMod_L

-- Palette: the 2.0 design system (Core/Theme.lua).
local Theme = TomoMod_Theme
local TC = Theme.C
local W = TomoMod_Widgets
local T = TomoModForever.T
local A  = TC.accent
local AD = TC.accentLo
local BG2= TC.control
local BD = TC.border
local TX = TC.text
local DM = TC.textDim

-- Dimensions & chrome
local PANEL_W   = 820
local PANEL_H   = 600
local HEADER_H  = 50
local DOTS_H    = 22
local TITLE_H   = 40
local NAV_H     = 56
local SF_INSET  = 16
local CONTENT_W = PANEL_W - SF_INSET

-- State
local frame, dimmer
local contentHost
local pagePanels    = {}     -- pagePanels[key] = frame (cached)
local stepDots      = {}     -- pool of MAX_DOTS dot textures
local prevBtn, nextBtn, skipBtn, stepLabel
-- One dot per step. FLOW_CUSTOM is the longest flow and gained a step,
-- so the pool has to grow with it or the last dot is never drawn.
local MAX_DOTS      = 8

local selectedPreset = "complet"
local currentIndex   = 1

-- "resolution" comes before "picker": the type sizes a resolution preset
-- writes are the ground the archetype presets build on. Choosing the
-- screen first and the role second is the order that does not undo work.
-- [1.4.0] "look" right after the picker: the archetype preset is written
-- when leaving the picker, so the look chosen next is never overwritten.
local FLOW_PRESET = { "welcome", "resolution", "picker", "look", "recap" }
local FLOW_CUSTOM = { "welcome", "resolution", "picker", "look", "custom_frames", "custom_barsskins", "custom_mythicqol", "recap" }
local flow = FLOW_PRESET

local function RebuildFlow()
    if selectedPreset == "custom" then flow = FLOW_CUSTOM else flow = FLOW_PRESET end
end

-- ============================================================
-- WIDGET HELPERS (légers, propres au look installeur)
-- ============================================================
local function Sec(parent, text, y)
    local lbl = parent:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(FONT_BOLD, 10, "")
    lbl:SetPoint("TOPLEFT", 16, y - 6)
    lbl:SetTextColor(A[1], A[2], A[3], 1)
    lbl:SetText(string.upper(text or ""))
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetTexture(WHITE)
    line:SetHeight(Theme.Px(parent))
    line:SetPoint("LEFT", lbl, "RIGHT", 10, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", -16, 0)
    line:SetColorTexture(BD[1], BD[2], BD[3], 1)
    return y - 30
end

local function Info(parent, text, y)
    local lbl = parent:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(FONT, 11, "")
    lbl:SetPoint("TOPLEFT",  16, y)
    lbl:SetPoint("TOPRIGHT", -16, y)
    lbl:SetJustifyH("LEFT")
    lbl:SetSpacing(3)
    lbl:SetTextColor(DM[1], DM[2], DM[3], 1)
    lbl:SetText(text)
    local rawH = lbl:GetStringHeight()
    local h    = tonumber(tostring(rawH)) or 14
    return y - (math.ceil(h / 14) * 17 + 8)
end

-- A switch, the same control as in the settings window.
local function Cb(parent, text, val, y, cb)
    local f, ny = W.CreateCheckbox(parent, text, val and true or false, y, cb)
    return f, ny - 1
end

local function BigBtn(parent, text, y, clickCb, accent, width)
    local btn = Theme.Button(parent, text, accent and "primary" or "secondary", width or 260, 38, function()
        if clickCb then clickCb() end
    end)
    Theme.SetFont(btn._label, 13, "semi")
    btn:SetText(text)
    btn:SetPoint("TOP", 0, y)
    return btn
end

-- ============================================================
-- DB helpers pour les pages personnalisées (path -> get/set)
-- ============================================================
local function dbGet(path, default)
    local node = TomoModForeverDB
    for seg in string.gmatch(path, "[^.]+") do
        if type(node) ~= "table" then return default end
        node = node[seg]
    end
    if node == nil then return default end
    return node
end

local function dbSet(path, value)
    if P and P.SetPath then P.SetPath(TomoModForeverDB, path, value) end
end

-- Checkbox liée à un seul chemin DB booléen
local function CbPath(parent, label, path, default, y)
    local f, ny = Cb(parent, label, dbGet(path, default) ~= false, y, function(v)
        dbSet(path, v)
    end)
    return f, ny
end

-- ============================================================
-- PAGE DEFINITIONS
-- pages[key] = { title, icon, build = function(c, p) ... return finalY end, onNext }
-- ============================================================
local pages = {}

-- ── Bienvenue ──────────────────────────────────────────────
pages.welcome = {
    title = L["ins_pick_title"],
    icon  = ICON_PATH .. "icon_general.tga",
    showStepTitle = false,
    build = function(c)
        local logo = c:CreateTexture(nil, "OVERLAY")
        logo:SetSize(60, 60); logo:SetPoint("TOP", 0, -18)
        logo:SetTexture(LOGO_TEX); logo:SetVertexColor(A[1], A[2], A[3], 1)

        local title = c:CreateFontString(nil, "OVERLAY")
        title:SetFont(FONT_BOLD, 20, ""); title:SetPoint("TOP", 0, -88)
        title:SetText("|cffffd100Tomo|r|cfff2ebdbMod|r |cffc9a252Forever|r  v" .. (C_AddOns.GetAddOnMetadata("TomoModForever", "Version") or "?"))

        local sub = c:CreateFontString(nil, "OVERLAY")
        sub:SetFont(FONT, 12, ""); sub:SetPoint("TOP", 0, -116)
        sub:SetTextColor(DM[1], DM[2], DM[3], 1)
        sub:SetText(L["ins_subtitle"])

        local desc = c:CreateFontString(nil, "OVERLAY")
        desc:SetFont(FONT, 12, ""); desc:SetPoint("TOPLEFT", 50, -160); desc:SetPoint("TOPRIGHT", -50, -160)
        desc:SetJustifyH("LEFT"); desc:SetSpacing(4); desc:SetWordWrap(true)
        desc:SetTextColor(TX[1], TX[2], TX[3], 0.88)
        desc:SetText(L["ins_v3_welcome_desc"])

        return -320
    end,
}

-- ── Résolution ─────────────────────────────────────────────
-- Core/ResolutionPresets.lua existait depuis le lot 5 sans autre porte
-- d'entrée que /tmf resolution. C'est la première décision de l'installeur
-- après la bienvenue, parce qu'elle fixe les tailles de police sur
-- lesquelles les presets d'archétype viennent ensuite s'appuyer.
pages.resolution = {
    title = L["respreset_section"],
    icon  = ICON_PATH .. "icon_general.tga",
    build = function(c, p)
        local RES = TomoMod_Resolution
        local y = -6

        if not RES or not RES.Tiers then
            -- Le moteur vit dans l'addon de base. On le dit plutôt que
            -- d'afficher une page de choix qui n'appliquerait rien.
            return Info(c, L["respreset_unavailable"], y)
        end

        local pw, ph = RES.PhysicalSize()
        local detected = RES.Detect()

        y = Info(c, ph
            and string.format(L["respreset_detected_fmt"], tostring(pw), tostring(ph), detected)
            or  L["respreset_unknown"], y)

        y = Sec(c, L["respreset_choose"], y)

        -- BigBtn fige son état d'accent à la construction : ses handlers de
        -- survol capturent le drapeau. Comme le palier retenu change au clic
        -- et que la page est mise en cache, il faut un bouton repeignable.
        local tiers   = RES.Tiers()
        local buttons = {}

        local function Paint()
            local chosen = RES.Applied() or detected
            for key, b in pairs(buttons) do b.SetActive(key == chosen) end
        end

        local function TierButton(key, label, yy)
            local btn = CreateFrame("Button", nil, c, "BackdropTemplate")
            btn:SetSize(300, 38); btn:SetPoint("TOP", 0, yy)
            btn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
            local lbl = btn:CreateFontString(nil, "OVERLAY")
            lbl:SetFont(FONT_BOLD, 13, ""); lbl:SetPoint("CENTER"); lbl:SetText(label)

            local active = false
            function btn.SetActive(v)
                active = v and true or false
                if active then
                    btn:SetBackdropColor(AD[1], AD[2], AD[3], 0.9)
                    btn:SetBackdropBorderColor(A[1], A[2], A[3], 0.75)
                    lbl:SetTextColor(1, 1, 1, 1)
                else
                    btn:SetBackdropColor(BG2[1], BG2[2], BG2[3], 1)
                    btn:SetBackdropBorderColor(BD[1], BD[2], BD[3], 1)
                    lbl:SetTextColor(TX[1], TX[2], TX[3], 1)
                end
            end
            btn:SetScript("OnEnter", function()
                btn:SetBackdropColor(A[1], A[2], A[3], 1)
                lbl:SetTextColor(0.063, 0.052, 0.040, 1)
            end)
            btn:SetScript("OnLeave", function() btn.SetActive(active) end)
            btn:SetScript("OnClick", function()
                local rep = RES.Apply(key)
                if rep and rep.ok then
                    print("|cffffd100TomoModForever|r " .. string.format(
                        L["respreset_applied_fmt"], key, rep.fonts or 0, rep.stamped or 0))
                end
                Paint()
            end)
            btn.SetActive(false)
            return btn
        end

        -- Les paliers sont listés du plus grand au plus petit par le moteur ;
        -- la page se lit mieux dans l'autre sens.
        for i = #tiers, 1, -1 do
            local t = tiers[i]
            local d = RES.DescribeTier(t.key)
            local label = L[t.label] or t.key
            -- Meme marqueur que dans Accueil, et traduit : le mot etait
            -- ecrit en anglais en dur des le depart.
            if d and d.hasCapture then
                label = label .. "  |cff00ff00" .. L["respreset_capture_tag"] .. "|r"
            end
            buttons[t.key] = TierButton(t.key, label, y)
            y = y - 44
        end

        Paint()
        p.Refresh = Paint

        y = y - 4
        local dTier = RES.DescribeTier(detected)
        if dTier and dTier.floored then
            y = Info(c, L["res_floored"], y)
        end

        y = Info(c, L["respreset_info"], y)
        return y
    end,
}

-- ── Choix d'archétype (cartes) ─────────────────────────────
pages.picker = {
    title = L["ins_pick_title"],
    icon  = ICON_PATH .. "icon_general.tga",
    build = function(c, p)
        -- Sous-titre
        local sub = c:CreateFontString(nil, "OVERLAY")
        sub:SetFont(FONT, 11, ""); sub:SetPoint("TOPLEFT", 14, -6); sub:SetPoint("TOPRIGHT", -14, -6)
        sub:SetJustifyH("LEFT"); sub:SetTextColor(DM[1], DM[2], DM[3], 1)
        sub:SetText(L["ins_pick_subtitle"])

        -- Grille de cartes (2 colonnes)
        local list   = P and P.GetList() or {}
        local COLS   = 2
        local MARGIN = 14
        local GAP    = 12
        local CARD_W = math.floor((CONTENT_W - MARGIN*2 - GAP*(COLS-1)) / COLS)
        local CARD_H = 80
        local ROW_GAP= 10
        local startY = -32

        local cards = {}

        local rows    = math.ceil(#list / COLS)
        local gridH   = rows * CARD_H + (rows - 1) * ROW_GAP
        local descTop = startY - gridH - 14

        -- Boîte de description (sous la grille)
        local descBox = CreateFrame("Frame", nil, c, "BackdropTemplate")
        descBox:SetPoint("TOPLEFT", MARGIN, descTop)
        descBox:SetPoint("TOPRIGHT", -MARGIN, descTop)
        descBox:SetHeight(96)
        descBox:SetBackdrop({ bgFile=WHITE, edgeFile=WHITE, edgeSize=1 })
        descBox:SetBackdropColor(0.055, 0.055, 0.07, 1)
        descBox:SetBackdropBorderColor(BD[1], BD[2], BD[3], 1)

        local descTitle = descBox:CreateFontString(nil, "OVERLAY")
        descTitle:SetFont(FONT_BOLD, 12, ""); descTitle:SetPoint("TOPLEFT", 12, -10)
        descTitle:SetTextColor(A[1], A[2], A[3], 1)

        local descBody = descBox:CreateFontString(nil, "OVERLAY")
        descBody:SetFont(FONT, 11, "")
        descBody:SetPoint("TOPLEFT", 12, -30); descBody:SetPoint("BOTTOMRIGHT", -12, 8)
        descBody:SetJustifyH("LEFT"); descBody:SetJustifyV("TOP"); descBody:SetSpacing(3)
        descBody:SetWordWrap(true); descBody:SetTextColor(TX[1], TX[2], TX[3], 0.85)

        -- Sélection (visuel + état + flow + dots)
        local function Select(key)
            selectedPreset = key
            for _, card in ipairs(cards) do
                card:SetSelected(card.presetKey == key)
            end
            for _, def in ipairs(list) do
                if def.key == key then
                    descTitle:SetText(def.name)
                    descTitle:SetTextColor(def.color[1], def.color[2], def.color[3], 1)
                    descBody:SetText(def.desc)
                    break
                end
            end
            RebuildFlow()
            if INS._LayoutDots then INS._LayoutDots() end
        end
        p.Select = Select

        -- Fabrique une carte
        local function MakeCard(def, idx)
            local col = (idx - 1) % COLS
            local row = math.floor((idx - 1) / COLS)
            local x = MARGIN + col * (CARD_W + GAP)
            local y = startY - row * (CARD_H + ROW_GAP)

            local btn = CreateFrame("Button", nil, c, "BackdropTemplate")
            btn:SetSize(CARD_W, CARD_H); btn:SetPoint("TOPLEFT", x, y)
            btn:SetBackdrop({ bgFile=WHITE, edgeFile=WHITE, edgeSize=1 })
            btn.presetKey = def.key

            local accent = btn:CreateTexture(nil, "ARTWORK")
            accent:SetWidth(3); accent:SetPoint("TOPLEFT"); accent:SetPoint("BOTTOMLEFT")
            accent:SetColorTexture(def.color[1], def.color[2], def.color[3], 1)

            local ico = btn:CreateTexture(nil, "OVERLAY")
            ico:SetSize(38, 38); ico:SetPoint("LEFT", 16, 0)
            ico:SetTexture(def.icon)

            local name = btn:CreateFontString(nil, "OVERLAY")
            name:SetFont(FONT_BOLD, 14, ""); name:SetPoint("TOPLEFT", ico, "TOPRIGHT", 12, -2)
            name:SetText(def.name)

            local tag = btn:CreateFontString(nil, "OVERLAY")
            tag:SetFont(FONT, 10, ""); tag:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
            tag:SetPoint("RIGHT", btn, "RIGHT", -10, 0)
            tag:SetJustifyH("LEFT"); tag:SetTextColor(DM[1], DM[2], DM[3], 1)
            tag:SetText(def.tagline)

            -- Badge "Recommandé"
            if def.recommended then
                local badge = CreateFrame("Frame", nil, btn, "BackdropTemplate")
                badge:SetSize(86, 16); badge:SetPoint("TOPRIGHT", -8, -8)
                badge:SetBackdrop({ bgFile=WHITE, edgeFile=WHITE, edgeSize=1 })
                badge:SetBackdropColor(A[1]*0.18, A[2]*0.18, A[3]*0.18, 1)
                badge:SetBackdropBorderColor(A[1], A[2], A[3], 0.6)
                local bt = badge:CreateFontString(nil, "OVERLAY")
                bt:SetFont(FONT_BOLD, 9, ""); bt:SetPoint("CENTER")
                bt:SetTextColor(A[1], A[2], A[3], 1); bt:SetText(L["ins_pick_recommended"])
            end

            local function SetSelected(sel)
                btn._selected = sel
                if sel then
                    btn:SetBackdropColor(def.color[1]*0.16, def.color[2]*0.16, def.color[3]*0.16, 1)
                    btn:SetBackdropBorderColor(def.color[1], def.color[2], def.color[3], 0.9)
                    name:SetTextColor(1, 1, 1, 1)
                    ico:SetVertexColor(1, 1, 1, 1)
                else
                    btn:SetBackdropColor(0.085, 0.085, 0.105, 1)
                    btn:SetBackdropBorderColor(BD[1], BD[2], BD[3], 1)
                    name:SetTextColor(0.86, 0.88, 0.87, 1)
                    ico:SetVertexColor(0.78, 0.78, 0.82, 1)
                end
            end
            btn.SetSelected = SetSelected

            btn:SetScript("OnEnter", function()
                if not btn._selected then
                    btn:SetBackdropBorderColor(def.color[1]*0.7, def.color[2]*0.7, def.color[3]*0.7, 0.8)
                end
            end)
            btn:SetScript("OnLeave", function() SetSelected(btn._selected) end)
            btn:SetScript("OnClick", function() Select(def.key) end)
            btn:SetScript("OnDoubleClick", function() Select(def.key); INS.Next() end)

            SetSelected(false)
            return btn
        end

        for i, def in ipairs(list) do
            cards[i] = MakeCard(def, i)
        end

        Select(selectedPreset or "complet")

        return descTop - 96 - 12
    end,
    onNext = function()
        if selectedPreset ~= "custom" and P and P.Apply then
            P.Apply(selectedPreset)
        end
    end,
}

-- ── Personnalisé : Cadres ──────────────────────────────────
pages.custom_frames = {
    title = L["ins_custom_frames_title"],
    icon  = ICON_PATH .. "icon_unitframes.tga",
    build = function(c)
        local y = -8
        y = Info(c, L["ins_custom_frames_intro"], y)

        y = Sec(c, L["ins_uf_section"], y)
        local _, ny = CbPath(c, L["ins_uf_enable"],        "unitFrames.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_uf_hide_blizzard"], "unitFrames.hideBlizzardFrames", true, y); y = ny

        y = Sec(c, L["ins_pf_section"], y)
        local _, ny = CbPath(c, L["ins_pf_enable"],         "partyFrames.enabled", true, y); y = ny

        y = Sec(c, L["ins_rf_section"], y)
        local _, ny = CbPath(c, L["ins_rf_enable"],          "raidFrames.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_rf_show_dispel"],     "raidFrames.showDispel", true, y); y = ny
        local _, ny = CbPath(c, L["ins_rf_show_hots"],       "raidFrames.showHoTs", true, y); y = ny
        local _, ny = CbPath(c, L["ins_rf_show_defensives"], "raidFrames.showDefensives", true, y); y = ny

        y = Sec(c, L["ins_cb_section"], y)
        local _, ny = CbPath(c, L["ins_cb_enable"],      "castbars.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_cb_class_color"], "castbars.useClassColor", true, y); y = ny

        y = Sec(c, L["ins_np_general"], y)
        local _, ny = CbPath(c, L["ins_np_enable"],       "nameplates.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_np_class_colors"], "nameplates.useClassColors", true, y); y = ny
        local _, ny = CbPath(c, L["ins_np_castbar"],      "nameplates.showCastbar", true, y); y = ny
        local _, ny = CbPath(c, L["ins_np_auras"],        "nameplates.showAuras", true, y); y = ny
        local _, ny = CbPath(c, L["ins_tank_enable_np"],  "nameplates.tankMode", false, y); y = ny

        y = Sec(c, L["ins_res_section"], y)
        local _, ny = CbPath(c, L["ins_res_enable"], "resourceBars.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_cdm_enable"], "cooldownManager.enabled", true, y); y = ny

        return y
    end,
}

-- ── Personnalisé : Barres & Skins ──────────────────────────
pages.custom_barsskins = {
    title = L["ins_custom_barsskins_title"],
    icon  = ICON_PATH .. "icon_skins.tga",
    build = function(c)
        local y = -8
        y = Info(c, L["ins_custom_barsskins_intro"], y)

        y = Sec(c, L["ins_skins_section"], y)
        local _, ny = CbPath(c, L["ins_skin_chat"],       "chatV4.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_skin_bag"],        "bagSkin.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_skin_tooltip"],    "tooltipSkin.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_skin_gamemenu"],   "gameMenuSkin.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_skin_objective"],  "objectiveTracker.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_skin_mail"],       "mailSkin.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_skin_reputation"], "reputationBar.enabled", true, y); y = ny

        return y
    end,
}

-- ── Personnalisé : Confort ───────────────────────
pages.custom_mythicqol = {
    title = L["ins_custom_mythicqol_title"],
    icon  = ICON_PATH .. "icon_qol.tga",
    build = function(c)
        local y = -8
        y = Info(c, L["ins_custom_mythicqol_intro"], y)

        y = Sec(c, L["ins_qol_interface_section"], y)
        local _, ny = CbPath(c, L["ins_qol_minimap"],          "minimap.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_qol_waypoint"],         "waypoint.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_qol_afk"],              "afkDisplay.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_qol_frame_anchors"],    "frameAnchors.enabled", true, y); y = ny

        y = Sec(c, L["ins_qol_auto_section"], y)
        local _, ny = CbPath(c, L["ins_qol_fast_loot"],        "fastLoot.enabled", true, y); y = ny
        -- autoVendorRepair : 2 clés liées (vendre gris + réparer)
        local _, ny = Cb(c, L["ins_qol_auto_repair"],
            (dbGet("autoVendorRepair.sellGrays", true) ~= false) or (dbGet("autoVendorRepair.autoRepair", true) ~= false),
            y, function(v)
                dbSet("autoVendorRepair.sellGrays", v)
                dbSet("autoVendorRepair.autoRepair", v)
            end); y = ny
        local _, ny = CbPath(c, L["ins_qol_skip_cinematics"],   "cinematicSkip.enabled", true, y); y = ny
        local _, ny = CbPath(c, L["ins_qol_hide_talking_head"], "hideTalkingHead.enabled", false, y); y = ny
        local _, ny = CbPath(c, L["ins_qol_auto_accept"],       "autoAcceptInvite.enabled", false, y); y = ny
        local _, ny = CbPath(c, L["ins_qol_auto_summon"],       "autoSummon.enabled", false, y); y = ny
        local _, ny = CbPath(c, L["ins_qol_auto_fill_delete"],  "autoFillDelete.enabled", true, y); y = ny
        -- autoQuest : 2 clés liées (accept + turn-in)
        local _, ny = Cb(c, L["ins_qol_auto_quest"],
            (dbGet("autoQuest.autoAccept", false) ~= false),
            y, function(v)
                dbSet("autoQuest.autoAccept", v)
                dbSet("autoQuest.autoTurnIn", v)
            end); y = ny

        y = Sec(c, L["ins_sound_activation"], y)
        local _, ny = CbPath(c, L["ins_sound_enable"], "lustSound.enabled", true, y); y = ny

        return y
    end,
}

-- ── Visuel (1.4.0) ─────────────────────────────────────────
-- Style des cadres d'unité (TMF, Forever, Animation) et couleur des motifs
-- Forever (chat, minimap, damage meter). Écrit tout de suite : le chat, la
-- minimap et le meter, visibles derrière l'assistant, changent au clic ;
-- les cadres d'unité suivent au rechargement.
local LOOK_STYLES = {
    { value = "tmf",       name = "TMF",       desc = "ins_look_tmf_desc" },
    { value = "forever",   name = "Forever",   desc = "ins_look_forever_desc" },
    { value = "animation", name = "Animation", desc = "ins_look_anim_desc" },
}
local LOOK_COLOURS = {
    { value = "forever", label = "tint_forever" },
    { value = "gold",    label = "tint_gold" },
    { value = "black",   label = "tint_black" },
    { value = "class",   label = "tint_class" },
}

local function CurrentColour()
    local c = dbGet("chatV4.chromeColor", "forever")
    return c or "forever"
end

local function ApplyColour(mode)
    dbSet("chatV4.chromeColor", mode)
    dbSet("minimap.borderColor", mode)
    local FC = TomoMod_ForeverChrome
    if FC then
        FC.SetGroupTint("chat", mode)
        FC.SetGroupTint("minimap", mode)
        FC.SetGroupTint("installer", mode)
    end
    if TomoMod_Minimap and TomoMod_Minimap.CreateBorder then TomoMod_Minimap.CreateBorder() end
    -- Damage meter: the colour belongs to its Forever skin, so the skin goes
    -- with it (bar settings kept).
    if type(TomoModForeverDamageMeterDB) == "table" then
        TomoModForeverDamageMeterDB.foreverColor = mode
        local DMns = TomoMod and TomoMod.DM
        if DMns and DMns.db and DMns.db.skin ~= "FOREVER" and DMns.ApplySkin then DMns.ApplySkin("FOREVER", false) end
        if FC then FC.SetGroupTint("meter", mode) end
    end
end

local function LookCard(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local fill, edge = Theme.Panel(b, TC.surface, TC.border)
    function b:SetSelected(sel)
        self._selected = sel
        if sel then
            Theme.SetColor(fill, TC.accent, 0.14)
            edge:SetColor(TC.accentHi, 1)
            edge:SetThickness(2)
        else
            Theme.SetColor(fill, TC.surface)
            edge:SetColor(TC.border, 1)
            edge:SetThickness(1)
        end
    end
    b:SetScript("OnEnter", function(self)
        if not self._selected then edge:SetColor(TC.borderHi, 1); Theme.SetColor(fill, TC.hover) end
    end)
    b:SetScript("OnLeave", function(self) self:SetSelected(self._selected) end)
    return b
end

pages.look = {
    title = L["ins_look_title"],
    icon  = ICON_PATH .. "icon_skins.tga",
    build = function(c, p)
        local y = -6
        y = Info(c, L["ins_look_intro"], y)

        -- Cadres d'unité : trois cartes
        y = Sec(c, L["ins_look_frames"], y)
        local MARGIN, GAP = 14, 10
        local cw = math.floor((CONTENT_W - MARGIN * 2 - GAP * 2) / 3)
        local styleCards = {}
        local function PaintStyles()
            local cur = dbGet("unitFrames.style", "tmf") or "tmf"
            for _, card in ipairs(styleCards) do card:SetSelected(card.value == cur) end
        end
        for i, st in ipairs(LOOK_STYLES) do
            local card = LookCard(c, cw, 62)
            card:SetPoint("TOPLEFT", MARGIN + (i - 1) * (cw + GAP), y)
            card.value = st.value
            local name = card:CreateFontString(nil, "OVERLAY")
            name:SetFont(FONT_BOLD, 14, ""); name:SetPoint("TOPLEFT", 12, -10)
            name:SetTextColor(1, 0.82, 0, 1); name:SetText(st.name)
            local d = card:CreateFontString(nil, "OVERLAY")
            d:SetFont(FONT, 10, ""); d:SetPoint("TOPLEFT", 12, -32); d:SetPoint("RIGHT", -10, 0)
            d:SetJustifyH("LEFT"); d:SetWordWrap(true)
            d:SetTextColor(TX[1], TX[2], TX[3], 0.85); d:SetText(L[st.desc])
            card:SetScript("OnClick", function()
                dbSet("unitFrames.style", st.value)
                PaintStyles()
            end)
            styleCards[i] = card
        end
        y = y - 62 - 14

        -- Couleur des motifs : quatre choix et un aperçu teinté en direct
        y = Sec(c, L["ins_look_colour"], y)
        local FC = TomoMod_ForeverChrome
        local previewW, previewH = 250, 112
        local preview = CreateFrame("Frame", nil, c)
        preview:SetSize(previewW, previewH)
        preview:SetPoint("TOPRIGHT", -MARGIN - 8, y - 10)
        if FC then
            FC.Frame(preview, { group = "installer", outset = 4, edge = 8, corner = 26, crest = true,
                crestWidth = 96, crestY = 8, fill = true, fillAlpha = 0.95, glintDelay = 4 })
            local plateHost = CreateFrame("Frame", nil, preview)
            plateHost:SetSize(170, 30); plateHost:SetPoint("TOP", 0, -26)
            plateHost:SetFrameLevel(preview:GetFrameLevel() + 20)
            FC.Plate(plateHost, "ARTWORK", nil, "installer")
            local t = plateHost:CreateFontString(nil, "OVERLAY")
            t:SetFont(FONT_BOLD, 12, ""); t:SetPoint("CENTER"); t:SetTextColor(1, 0.82, 0, 1)
            t:SetText("TomoMod Forever")
            local dv = preview:CreateTexture(nil, "ARTWORK")
            dv:SetSize(200, 10); dv:SetPoint("TOP", 0, -68)
            FC.Track(dv, "divider", "installer", 0.9)
            FC.SetGroupTint("installer", CurrentColour())
        end

        local colourBtns = {}
        local function PaintColours()
            local cur = CurrentColour()
            for _, b in ipairs(colourBtns) do b:SetSelected(b.value == cur) end
        end
        local by = y - 6
        for _, col in ipairs(LOOK_COLOURS) do
            local b = LookCard(c, 250, 28)
            b:SetPoint("TOPLEFT", MARGIN + 8, by)
            b.value = col.value
            local sw = b:CreateTexture(nil, "OVERLAY")
            sw:SetSize(14, 14); sw:SetPoint("LEFT", 8, 0)
            local rgb = (FC and FC.TintColor(col.value)) or (FC and FC.C.bronze) or { 0.62, 0.42, 0.21 }
            if col.value == "forever" and FC then rgb = FC.C.bronze end
            sw:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
            local lbl = b:CreateFontString(nil, "OVERLAY")
            lbl:SetFont(FONT_BOLD, 11, ""); lbl:SetPoint("LEFT", sw, "RIGHT", 8, 0)
            lbl:SetTextColor(TX[1], TX[2], TX[3], 1); lbl:SetText(L[col.label])
            b:SetScript("OnClick", function()
                ApplyColour(col.value)
                PaintColours()
            end)
            colourBtns[#colourBtns + 1] = b
            by = by - 32
        end
        y = math.min(by, y - previewH - 20) - 6
        y = Info(c, L["ins_look_colour_info"], y)

        p.Refresh = function() PaintStyles(); PaintColours() end
        PaintStyles(); PaintColours()
        return y
    end,
}

-- ── Récap / Reload ─────────────────────────────────────────
pages.recap = {
    title = L["ins_recap_title"],
    icon  = ICON_PATH .. "icon_general.tga",
    build = function(c, p)
        local logo = c:CreateTexture(nil, "OVERLAY")
        logo:SetSize(52, 52); logo:SetPoint("TOP", 0, -22)
        logo:SetTexture(LOGO_TEX); logo:SetVertexColor(A[1], A[2], A[3], 1)

        local check = c:CreateFontString(nil, "OVERLAY")
        check:SetFont(FONT_BOLD, 22, ""); check:SetPoint("TOP", 0, -86)
        check:SetTextColor(A[1], A[2], A[3], 1); check:SetText(L["ins_done_check"])

        local presetLbl = c:CreateFontString(nil, "OVERLAY")
        presetLbl:SetFont(FONT, 13, ""); presetLbl:SetPoint("TOP", 0, -120)
        presetLbl:SetTextColor(TX[1], TX[2], TX[3], 1)

        local desc = c:CreateFontString(nil, "OVERLAY")
        desc:SetFont(FONT, 11, ""); desc:SetPoint("TOPLEFT", 50, -152); desc:SetPoint("TOPRIGHT", -50, -152)
        desc:SetJustifyH("LEFT"); desc:SetSpacing(4); desc:SetWordWrap(true)
        desc:SetTextColor(TX[1], TX[2], TX[3], 0.82)
        desc:SetText(L["ins_recap_desc"] .. "\n\n" .. T(
            "Après le rechargement, |cffffd100/tmf edit|r (ou le bouton Mode édition des réglages) place et aligne chaque élément à la souris.",
            "After the reload, |cffffd100/tmf edit|r (or the Edit mode button in the settings) places and aligns every element with the mouse."))

        BigBtn(c, L["ins_done_reload"], -240, function()
            if TomoModForeverDB and TomoModForeverDB.installer then TomoModForeverDB.installer.completed = true end
            ReloadUI()
        end, true, 280)

        -- Rafraîchit le libellé de preset à l'entrée
        local lookLbl = c:CreateFontString(nil, "OVERLAY")
        lookLbl:SetFont(FONT, 11, ""); lookLbl:SetPoint("TOP", presetLbl, "BOTTOM", 0, -6)
        lookLbl:SetTextColor(DM[1], DM[2], DM[3], 1)

        p.Refresh = function()
            if selectedPreset == "custom" then
                presetLbl:SetText(L["ins_recap_custom"])
            else
                local def  = P and P.Get and P.Get(selectedPreset)
                local name = def and L["preset_" .. def.key .. "_name"] or selectedPreset
                presetLbl:SetText(string.format(L["ins_recap_preset"], name))
            end
            local styleName = ({ tmf = "TMF", forever = "Forever", animation = "Animation" })[dbGet("unitFrames.style", "tmf") or "tmf"] or "TMF"
            local colourName = L["tint_" .. CurrentColour()] or CurrentColour()
            lookLbl:SetText(string.format(L["ins_look_recap"], styleName, colourName))
        end

        return -300
    end,
}

-- ============================================================
-- PAGE PANEL FACTORY (conteneur scrollable + build)
-- ============================================================
local function GetOrBuildPage(key)
    if pagePanels[key] then return pagePanels[key] end

    local SCROLL_W, SCROLL_PAD = 5, 8
    local p = CreateFrame("Frame", nil, contentHost)
    p:Hide()
    p:SetAllPoints(contentHost)

    local track = p:CreateTexture(nil, "BACKGROUND")
    track:SetWidth(SCROLL_W)
    track:SetPoint("TOPRIGHT",    -SCROLL_PAD, -SCROLL_PAD)
    track:SetPoint("BOTTOMRIGHT", -SCROLL_PAD,  SCROLL_PAD)
    track:SetColorTexture(0.12, 0.12, 0.16, 0.70)
    track:Hide()

    local thumbF = CreateFrame("Frame", nil, p)
    thumbF:SetWidth(SCROLL_W)
    local thumbTex = thumbF:CreateTexture(nil, "OVERLAY")
    thumbTex:SetAllPoints(); thumbTex:SetColorTexture(A[1], A[2], A[3], 0.75)
    thumbF:Hide()

    local sf = CreateFrame("ScrollFrame", nil, p)
    sf:SetPoint("TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", -SF_INSET, 0)
    p._sf = sf

    local c = CreateFrame("Frame", nil, sf)
    c:SetWidth(CONTENT_W); c:SetHeight(1)
    sf:SetScrollChild(c)

    local finalY = pages[key] and pages[key].build and pages[key].build(c, p) or -10
    c:SetHeight(math.max(math.abs(finalY) + 20, 100))

    local function Upd()
        local sfH  = sf:GetHeight() or 0
        local cH   = c:GetHeight()  or 0
        local maxS = cH - sfH
        if maxS <= 0 then track:Hide(); thumbF:Hide(); return end
        track:Show(); thumbF:Show()
        local trkH  = sfH - 2 * SCROLL_PAD
        local ratio = sfH / cH
        local thH   = math.max(20, math.floor(trkH * ratio))
        thumbF:SetHeight(thH)
        local cur = sf:GetVerticalScroll()
        local thY = (maxS > 0) and (cur / maxS) * (trkH - thH) or 0
        thumbF:ClearAllPoints()
        thumbF:SetPoint("TOPRIGHT", p, "TOPRIGHT", -SCROLL_PAD, -(SCROLL_PAD + thY))
    end
    p._upd = Upd

    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        local cur = self:GetVerticalScroll()
        self:SetVerticalScroll(math.max(0, math.min(cur - delta * 36, self:GetVerticalScrollRange())))
        Upd()
    end)
    sf:SetScript("OnShow",        function(self) C_Timer.After(0, Upd) end)
    sf:SetScript("OnSizeChanged", function(self, w) if w and w > 10 then c:SetWidth(w) end; Upd() end)

    pagePanels[key] = p
    return p
end

-- ============================================================
-- CHROME UPDATE (dots, counter, step title, nav buttons)
-- ============================================================
-- [2.0] A segmented progress bar: one segment per step, gold up to the
-- current one.
function INS._LayoutDots()
    local n = #flow
    local GAP, MARGIN = 6, 24
    local segW = math.floor((PANEL_W - MARGIN * 2 - GAP * (n - 1)) / n)
    for i = 1, MAX_DOTS do
        local dot = stepDots[i]
        if not dot then break end
        if i <= n then
            dot:Show()
            dot:ClearAllPoints()
            dot:SetSize(segW, i == currentIndex and 4 or 3)
            dot:SetPoint("LEFT", dot:GetParent(), "LEFT", MARGIN + (i - 1) * (segW + GAP), 0)
            if i == currentIndex then
                dot:SetColorTexture(TC.accentHi[1], TC.accentHi[2], TC.accentHi[3], 1)
            elseif i < currentIndex then
                dot:SetColorTexture(A[1], A[2], A[3], 0.85)
            else
                dot:SetColorTexture(BD[1], BD[2], BD[3], 1)
            end
        else
            dot:Hide()
        end
    end
end

local function UpdateChrome()
    local key  = flow[currentIndex]
    local page = pages[key]

    INS._LayoutDots()

    if stepLabel then
        stepLabel:SetText(string.format(L["ins_step_counter"], currentIndex, #flow))
    end
    if frame._stepTitle then
        if page and page.showStepTitle == false then
            frame._stepTitle:SetText("")
            if frame._stepIcon then frame._stepIcon:Hide() end
        else
            frame._stepTitle:SetText(page and page.title or "")
            if frame._stepIcon then
                frame._stepIcon:Show()
                frame._stepIcon:SetTexture(page and page.icon)
                frame._stepIcon:SetVertexColor(A[1], A[2], A[3], 1)
            end
        end
    end

    prevBtn:SetShown(currentIndex > 1)

    local isRecap = (key == "recap")
    nextBtn:SetShown(not isRecap)
    skipBtn:SetShown(not isRecap)
    if not isRecap then
        local nextKey = flow[currentIndex + 1]
        nextBtn:SetText(nextKey == "recap" and L["ins_btn_finish"] or L["ins_btn_next"])
    end
end

-- ============================================================
-- NAVIGATION
-- ============================================================
function INS.GoTo(index)
    if not frame then return end
    index = math.max(1, math.min(#flow, index))
    local key = flow[index]

    for _, p in pairs(pagePanels) do
        p:Hide()
        if p._sf then p._sf:SetVerticalScroll(0) end
    end

    local panel = GetOrBuildPage(key)
    panel:Show()
    currentIndex = index

    if key == "picker" and panel.Select  then panel.Select(selectedPreset) end
    if key == "resolution" and panel.Refresh then panel.Refresh() end
    if key == "recap"  and panel.Refresh then panel.Refresh() end
    if key == "look"   and panel.Refresh then panel.Refresh() end

    if panel._upd then C_Timer.After(0, panel._upd) end
    UpdateChrome()
end

function INS.Next()
    local key  = flow[currentIndex]
    local page = pages[key]
    if page and page.onNext then page.onNext() end
    RebuildFlow()  -- onNext (picker) peut avoir changé selectedPreset
    INS.GoTo(currentIndex + 1)
end

function INS.Prev()
    INS.GoTo(currentIndex - 1)
end

-- ============================================================
-- FRAME CONSTRUCTION
-- ============================================================
local function BuildFrame()
    dimmer = CreateFrame("Frame", nil, UIParent)
    dimmer:SetFrameStrata("DIALOG")
    dimmer:SetAllPoints(UIParent)
    dimmer:EnableMouse(true)
    local dimTex = dimmer:CreateTexture(nil, "BACKGROUND")
    dimTex:SetAllPoints(); dimTex:SetColorTexture(0, 0, 0, 0.60)
    dimmer:Hide()

    frame = CreateFrame("Frame", "TomoModInstallerFrame", UIParent)
    frame:SetSize(PANEL_W, PANEL_H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel(150)
    Theme.Panel(frame, TC.bg, TC.borderHi)
    Theme.Shadow(frame, 22, 0.9)
    frame:SetMovable(true); frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    -- Escape is captured by the window itself (never UISpecialFrames: see
    -- TomoMod_Utils.CloseOnEscape for the taint story).
    TomoMod_Utils.CloseOnEscape(_G["TomoModInstallerFrame"])

    -- ── HEADER ─────────────────────────────────────────────
    local hBar = CreateFrame("Frame", nil, frame)
    hBar:SetPoint("TOPLEFT", 1, -1); hBar:SetPoint("TOPRIGHT", -1, -1); hBar:SetHeight(HEADER_H)
    Theme.Fill(hBar, TC.panel, "BACKGROUND", -7)
    local hAccent = hBar:CreateTexture(nil, "ARTWORK")
    hAccent:SetTexture(WHITE); hAccent:SetHeight(2)
    hAccent:SetPoint("TOPLEFT"); hAccent:SetPoint("TOPRIGHT")
    hAccent:SetColorTexture(A[1], A[2], A[3], 0.9)

    local hLogo = hBar:CreateTexture(nil, "OVERLAY")
    hLogo:SetSize(30, 30); hLogo:SetPoint("LEFT", 14, 0)
    hLogo:SetTexture(Theme.LOGO)
    local hTitle = hBar:CreateFontString(nil, "OVERLAY")
    hTitle:SetFont(FONT_BOLD, 14, ""); hTitle:SetPoint("LEFT", hLogo, "RIGHT", 10, 0)
    hTitle:SetTextColor(TX[1], TX[2], TX[3], 1)
    hTitle:SetText(L["ins_header_title"])

    local closeBtn = Theme.IconButton(hBar, "close", 30, function()
        if TomoModForeverDB and TomoModForeverDB.installer then TomoModForeverDB.installer.completed = true end
        INS.Hide()
    end, L["ins_btn_skip"])
    closeBtn:SetPoint("RIGHT", -10, 0)

    stepLabel = hBar:CreateFontString(nil, "OVERLAY")
    stepLabel:SetFont(FONT_BOLD, 10, ""); stepLabel:SetPoint("RIGHT", closeBtn, "LEFT", -12, 0)
    stepLabel:SetTextColor(DM[1], DM[2], DM[3], 1)

    -- ── PROGRESS ───────────────────────────────────────────
    local dotHost = CreateFrame("Frame", nil, frame)
    dotHost:SetPoint("TOPLEFT", 0, -HEADER_H); dotHost:SetPoint("TOPRIGHT", 0, -HEADER_H); dotHost:SetHeight(DOTS_H)
    for i = 1, MAX_DOTS do
        local dot = dotHost:CreateTexture(nil, "OVERLAY")
        dot:SetTexture(WHITE)
        dot:SetSize(9, 3)
        dot:SetPoint("LEFT", dotHost, "LEFT", 0, 0)
        dot:SetColorTexture(BD[1], BD[2], BD[3], 1)
        dot:Hide()
        stepDots[i] = dot
    end

    -- ── STEP TITLE ─────────────────────────────────────────
    local stFrame = CreateFrame("Frame", nil, frame)
    stFrame:SetPoint("TOPLEFT", 0, -(HEADER_H + DOTS_H)); stFrame:SetPoint("TOPRIGHT", 0, -(HEADER_H + DOTS_H))
    stFrame:SetHeight(TITLE_H)

    local stepIcon = stFrame:CreateTexture(nil, "OVERLAY")
    stepIcon:SetSize(20, 20); stepIcon:SetPoint("LEFT", 24, 0)
    frame._stepIcon = stepIcon
    local stepTitleLbl = stFrame:CreateFontString(nil, "OVERLAY")
    stepTitleLbl:SetFont(FONT_BOLD, 17, ""); stepTitleLbl:SetPoint("LEFT", stepIcon, "RIGHT", 10, 0)
    stepTitleLbl:SetTextColor(TX[1], TX[2], TX[3], 1)
    frame._stepTitle = stepTitleLbl

    local stLine = frame:CreateTexture(nil, "ARTWORK")
    stLine:SetTexture(WHITE)
    stLine:SetHeight(Theme.Px(frame))
    stLine:SetPoint("TOPLEFT", 16, -(HEADER_H + DOTS_H + TITLE_H)); stLine:SetPoint("TOPRIGHT", -16, -(HEADER_H + DOTS_H + TITLE_H))
    stLine:SetColorTexture(BD[1], BD[2], BD[3], 1)

    -- ── CONTENT HOST ───────────────────────────────────────
    contentHost = CreateFrame("Frame", nil, frame)
    contentHost:SetPoint("TOPLEFT", 0, -(HEADER_H + DOTS_H + TITLE_H + 1))
    contentHost:SetPoint("BOTTOMRIGHT", 0, NAV_H)
    contentHost:SetClipsChildren(true)

    -- ── NAV BAR ────────────────────────────────────────────
    local navBar = CreateFrame("Frame", nil, frame)
    navBar:SetPoint("BOTTOMLEFT", 1, 1); navBar:SetPoint("BOTTOMRIGHT", -1, 1); navBar:SetHeight(NAV_H)
    Theme.Fill(navBar, TC.panel, "BACKGROUND", -7)
    local navLine = navBar:CreateTexture(nil, "ARTWORK")
    navLine:SetTexture(WHITE)
    navLine:SetHeight(Theme.Px(navBar)); navLine:SetPoint("TOPLEFT"); navLine:SetPoint("TOPRIGHT")
    navLine:SetColorTexture(BD[1], BD[2], BD[3], 1)

    prevBtn = Theme.Button(navBar, L["ins_btn_prev"], "secondary", 140, 34, function() INS.Prev() end)
    prevBtn:SetIcon("chev_left", 11)
    prevBtn:SetPoint("LEFT", 16, 0)

    nextBtn = Theme.Button(navBar, L["ins_btn_next"], "primary", 170, 34, function() INS.Next() end)
    nextBtn:SetPoint("RIGHT", -16, 0)

    skipBtn = Theme.Button(navBar, L["ins_btn_skip"], "ghost", 150, 26, function()
        if TomoModForeverDB and TomoModForeverDB.installer then TomoModForeverDB.installer.completed = true end
        INS.Hide()
    end)
    skipBtn:SetPoint("CENTER")
end

-- ============================================================
-- PUBLIC API
-- ============================================================
function INS.Show()
    if not frame then BuildFrame() end
    -- Repart d'un état neuf : on reconstruit les pages depuis la DB
    -- actuelle (évite des cases en cache divergeant de la DB).
    for _, p in pairs(pagePanels) do p:Hide() end
    pagePanels = {}
    selectedPreset = "complet"
    RebuildFlow()
    dimmer:Show()
    frame:Show()
    INS.GoTo(1)
end

function INS.Hide()
    if dimmer then dimmer:Hide() end
    if frame  then frame:Hide()  end
end

function INS.Toggle()
    if frame and frame:IsShown() then INS.Hide() else INS.Show() end
end

-- First-run auto-opening is bootstrapped from Core/OptionsLoader.lua.
-- This file is LoadOnDemand and therefore cannot reliably own PLAYER_LOGIN.
