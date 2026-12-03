-- =====================================================================
-- Panels/Home.lua -- "Accueil", the 2.0 dashboard
-- ---------------------------------------------------------------------
-- Written for someone who just installed the addon, and still useful to
-- someone who knows it by heart:
--   * four big actions: edit mode, setup wizard, profiles, what's new
--   * the frame style in one click (TMF, Forever, Animation)
--   * the main modules as switches
--   * ready-made setups by role
--   * preferences of the window and of the animations
-- =====================================================================

local K = TomoMod_Kit
local W = TomoMod_Widgets
local T = K.T
local Theme = TomoMod_Theme
local TC = Theme.C
local TMF = TomoModForever

local function Open(key)
    local C = TomoMod_Config
    if C and C.OpenCategory then C.OpenCategory(key) end
end

-- ---------------------------------------------------------------------
-- Action tiles
-- ---------------------------------------------------------------------
local ACTIONS = {
    { icon = "move", fr = "Mode édition", en = "Edit mode",
      subFr = "Déplace et aligne chaque élément à la souris.", subEn = "Move and align every element with the mouse.",
      run = function() if TMF.EditMode then TMF.EditMode.Open() end end, primary = true },
    { icon = "wand", fr = "Assistant", en = "Setup wizard",
      subFr = "Une configuration complète en quelques clics.", subEn = "A complete setup in a few clicks.",
      run = function() TMF.OpenInstaller(true) end },
    { icon = "profile", fr = "Profils", en = "Profiles",
      subFr = "Sauvegarder, copier, partager, par spécialisation.", subEn = "Save, copy, share, per specialisation.",
      page = "profiles" },
    { icon = "sparkle", fr = "Nouveautés", en = "What's new",
      subFr = "Ce qui a changé dans cette version.", subEn = "What changed in this version.",
      page = "changelog" },
}

-- The 1.x beginner shortcuts: straight to the page that does it.
local SHORTCUTS = {
    { icon = "frames", fr = "Agrandir mon cadre joueur", en = "Resize my player frame",
      subFr = "Largeur, vie, barre de mana", subEn = "Width, health, mana bar",
      page = "uf_player" },
    { icon = "group", fr = "Régler mes cadres de groupe", en = "Set up party frames",
      subFr = "Avec un aperçu même en solo", subEn = "With a preview even when solo",
      page = "party" },
    { icon = "combat", fr = "Régler les plaques de nom", en = "Set up nameplates",
      subFr = "Taille, couleurs, mode tank", subEn = "Size, colours, tank mode",
      page = "nameplates" },
    { icon = "sparkle", fr = "Suivre mes recharges", en = "Track my cooldowns",
      subFr = "Créer une barre de sorts", subEn = "Create a spell bar",
      page = "spellbars" },
}

local function Tile(parent, a, tileH)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(tileH or 70)
    local fill, edge = Theme.Panel(b, TC.control, TC.border)
    local icon = Theme.IconTexture(b, a.icon, 22, a.primary and TC.accent or TC.textDim)
    icon:SetPoint("TOPLEFT", 14, -14)
    local h = Theme.Text(b, 12, "semi", TC.text)
    h:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, 1)
    h:SetPoint("RIGHT", -12, 0)
    h:SetText(T(a.fr, a.en))
    local s = Theme.Text(b, 10, "regular", TC.textDim)
    s:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -5)
    s:SetPoint("RIGHT", -12, 0)
    s:SetWordWrap(true)
    s:SetText(T(a.subFr, a.subEn))
    local arrow = Theme.IconTexture(b, "chev_right", 10, TC.textFaint)
    arrow:SetPoint("RIGHT", -12, 0)
    if a.primary then
        local bar = b:CreateTexture(nil, "ARTWORK")
        bar:SetTexture(Theme.WHITE)
        bar:SetWidth(2)
        bar:SetPoint("TOPLEFT", 0, 0)
        bar:SetPoint("BOTTOMLEFT", 0, 0)
        Theme.SetColor(bar, TC.accent)
    end
    b:SetScript("OnEnter", function()
        Theme.SetColor(fill, TC.hover)
        edge:SetColor(TC.accent, 1)
        Theme.SetColor(icon, TC.accentHi)
        Theme.SetColor(arrow, TC.accentHi)
    end)
    b:SetScript("OnLeave", function()
        Theme.SetColor(fill, TC.control)
        edge:SetColor(TC.border, 1)
        Theme.SetColor(icon, a.primary and TC.accent or TC.textDim)
        Theme.SetColor(arrow, TC.textFaint)
    end)
    b:SetScript("OnClick", function()
        if a.run then a.run() elseif a.page then Open(a.page) end
    end)
    if W._RegisterSearchEntry then W._RegisterSearchEntry(T(a.fr, a.en), b, "option") end
    return b
end

-- Columns follow the window width (2, or 4 on a wide window). The page
-- is rebuilt when the window is resized, so the height measured here
-- holds.
local function TileGrid(parent, y, list, tileH)
    tileH = tileH or 70
    local gap = 8
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", 16, y)
    holder:SetPoint("TOPRIGHT", -16, y)
    local tiles = {}
    for i, a in ipairs(list) do tiles[i] = Tile(holder, a, tileH) end
    local function Layout()
        local w = holder:GetWidth() or 0
        if w < 50 then return end
        local cols = (w > 760) and math.min(4, #tiles) or math.min(2, #tiles)
        local colW = math.floor((w - gap * (cols - 1)) / cols)
        for i, t in ipairs(tiles) do
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
            t:ClearAllPoints()
            t:SetWidth(colW)
            t:SetPoint("TOPLEFT", col * (colW + gap), -row * (tileH + gap))
        end
        local rows = math.ceil(#tiles / cols)
        holder:SetHeight(rows * tileH + (rows - 1) * gap)
    end
    local rows2 = math.ceil(#tiles / 2)
    holder:SetHeight(rows2 * tileH + (rows2 - 1) * gap)
    holder:SetScript("OnSizeChanged", Layout)
    Layout()
    return y - (holder:GetHeight() or 0) - 6
end

-- ---------------------------------------------------------------------
-- Frame style, as three cards
-- ---------------------------------------------------------------------
local STYLES = {
    { value = "tmf",       name = "TMF",
      fr = "Barres nettes et compactes. Le style par défaut.", en = "Clean, compact bars. The default look." },
    { value = "forever",   name = "Forever",
      fr = "Bandeau de classe, cadre bronze et or, médaillon de niveau.", en = "Class strip, bronze and gold border, level medallion." },
    { value = "animation", name = "Animation",
      fr = "Un halo animé autour du personnage remplace les cadres et les ressources.", en = "An animated halo around your character replaces the frames and the resources." },
}

local function SetStyle(v)
    local uf = TomoModForeverDB.unitFrames
    if uf.style == v then return end
    uf.style = v
    local AH = TomoMod_AnimHUD
    if AH and AH.Sync then AH.Sync() end
    local TBar = TomoMod_ThreatBar
    if TBar and TBar.ApplySettings then TBar.ApplySettings() end
    K.Apply("ufall")
end

local function StyleCards(parent, y)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", 16, y)
    holder:SetPoint("TOPRIGHT", -16, y)
    holder:SetHeight(76)
    local cards = {}
    local function Paint()
        local cur = (TomoModForeverDB.unitFrames and TomoModForeverDB.unitFrames.style) or "tmf"
        for _, c in ipairs(cards) do
            local on = c.value == cur
            Theme.SetColor(c.fill, on and TC.accent or TC.control, on and 0.14 or 1)
            c.edge:SetColor(on and TC.accentHi or TC.border, 1)
            c.edge:SetThickness(on and 2 or 1)
            Theme.SetColor(c.name, on and TC.accentHi or TC.text)
            c.check:SetShown(on)
        end
    end
    for i, st in ipairs(STYLES) do
        local b = CreateFrame("Button", nil, holder)
        b.fill, b.edge = Theme.Panel(b, TC.control, TC.border)
        b.value = st.value
        b.name = Theme.Text(b, 13, "semi", TC.text)
        b.name:SetPoint("TOPLEFT", 14, -12)
        b.name:SetText(st.name)
        b.check = Theme.IconTexture(b, "check", 12, TC.accentHi)
        b.check:SetPoint("TOPRIGHT", -12, -14)
        local d = Theme.Text(b, 10, "regular", TC.textDim)
        d:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -6)
        d:SetPoint("RIGHT", -12, 0)
        d:SetWordWrap(true)
        d:SetText(T(st.fr, st.en))
        b:SetScript("OnClick", function() SetStyle(st.value); Paint() end)
        b:SetScript("OnEnter", function() if (TomoModForeverDB.unitFrames.style or "tmf") ~= st.value then b.edge:SetColor(TC.borderHi, 1) end end)
        b:SetScript("OnLeave", Paint)
        cards[i] = b
    end
    local function Layout()
        local w = holder:GetWidth() or 0
        if w < 60 then return end
        local gap = 8
        local cw = math.floor((w - gap * 2) / 3)
        for i, c in ipairs(cards) do
            c:ClearAllPoints()
            c:SetSize(cw, 76)
            c:SetPoint("TOPLEFT", (i - 1) * (cw + gap), 0)
        end
    end
    holder:SetScript("OnSizeChanged", Layout)
    Layout()
    Paint()
    return y - 76 - 8
end

-- ---------------------------------------------------------------------
-- Main switches
-- ---------------------------------------------------------------------
local MODULES = {
    { key = "unitFrames",   fr = "Cadres joueur / cible",   en = "Player / target frames" },
    { key = "castbars",     fr = "Barres d'incantation",    en = "Castbars" },
    { key = "resourceBars", fr = "Ressources au centre",    en = "Centered resources",
      tipFr = "Avec le style Animation, les ressources au centre sont masquées : le halo affiche déjà ta vie, ta puissance et tes points de combo. Elles reviennent avec les styles TMF et Forever.", tipEn = "With the Animation look, the centered resources are hidden: the halo already shows your health, power and combo points. They come back with the TMF and Forever looks." },
    { key = "partyFrames",  fr = "Cadres de groupe",        en = "Party frames" },
    { key = "raidFrames",   fr = "Cadres de raid",          en = "Raid frames" },
    { key = "nameplates",   fr = "Plaques de nom",          en = "Nameplates" },
    { key = "cooldownForge", fr = "Barres de sorts",        en = "Spell bars" },
    { key = "chatV4",       fr = "Fenêtre de discussion",   en = "Chat window" },
    -- "bagsV4" only owns the window position (passive manifest, always
    -- reads as on); the bags' on/off switch is the "bagSkin" module.
    { key = "bagSkin",      fr = "Sacs",                    en = "Bags" },
    { key = "tooltipSkin",  fr = "Infobulles",              en = "Tooltips" },
    { key = "minimap",      fr = "Minicarte",               en = "Minimap" },
    { key = "objectiveTracker", fr = "Suivi des quêtes",    en = "Quest tracker" },
    { key = "campfire",     fr = "HUD de campement",        en = "Camp HUD" },
    { key = "xpEdge",       fr = "Barre d'XP",              en = "XP bar" },
    { key = "missingBuffs", fr = "Buffs manquants",         en = "Missing buffs" },
    { key = "toasts",       fr = "Notifications",           en = "Notifications" },
}

StaticPopupDialogs["TOMOMOD_GUI_PRESET"] = StaticPopupDialogs["TOMOMOD_GUI_PRESET"] or {
    text = "%s",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data)
        local P = TomoMod_Presets
        if P and P.Apply and data and P.Apply(data) then ReloadUI() end
    end,
    OnShow = function(self)
        local U = TomoMod_Utils
        if U and U.RaiseAboveTomoUI then U.RaiseAboveTomoUI(self) end
    end,
    OnHide = function(self)
        local U = TomoMod_Utils
        if U and U.RestoreTomoUILayer then U.RestoreTomoUILayer(self) end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

K.RegisterPage({
    key = "home",
    section = "home",
    label = T("Accueil", "Home"),
    kw = "accueil home bienvenue welcome debut start modules presets styles assistant wizard mode edition edit",
    build = function(parent)
        return K.Page(parent, function(page)
            local name = UnitName("player") or ""
            page:Hero(T("Bienvenue, ", "Welcome, ") .. name,
                T("Tout se règle ici et s'applique tout de suite. Commence par l'assistant ou le mode édition, puis affine page par page. Le mode Simple montre l'essentiel, le mode Expert montre tout.",
                  "Everything is set here and applies at once. Start with the wizard or the edit mode, then fine-tune page by page. Simple mode shows the essentials, Expert mode shows everything."))

            local c = page:Card(T("Pour commencer", "Get started"))
            c:Custom(function(p, y) return TileGrid(p, y, ACTIONS, 70) end)
            c:Done()

            c = page:Card(T("Que veux-tu faire ?", "What do you want to do?"))
            c:Custom(function(p, y) return TileGrid(p, y, SHORTCUTS, 56) end)
            c:Done()

            c = page:Card(T("Style des cadres", "Frame style"))
            c:Custom(StyleCards)
            c:Info(T("Les tailles, textures et couleurs de chaque style se règlent dans Mes cadres > Style commun.",
                     "Sizes, textures and colours of each look are set in My frames > Shared style."))
            c:Done()

            c = page:Card(T("Modules", "Modules"))
            c:Info(T("Allume ou éteins une grande partie de TomoMod. Certains demandent un /rl (le bouton Recharger en bas à gauche).",
                     "Turn large parts of TomoMod on or off. Some need a /rl (the Reload button at the bottom left)."))
            for i = 1, #MODULES, 2 do
                local a, b = MODULES[i], MODULES[i + 1]
                local function Mod(col, m)
                    if not m then return end
                    col:Toggle(T(m.fr, m.en), {
                        get = function() return K.IsModuleOn(m.key) end,
                        set = function(v)
                            K.SetModule(m.key, v)
                            local C = TomoMod_Config
                            if C and C.RefreshFooter then C.RefreshFooter() end
                        end,
                    }, nil, m.tipFr and T(m.tipFr, m.tipEn) or nil)
                end
                c:Pair(function(l) Mod(l, a) end, function(r) Mod(r, b) end)
            end
            c:Done()

            local P = TomoMod_Presets
            if P and P.GetList then
                c = page:Card(T("Configurations toutes prêtes", "Ready-made setups"), { adv = false })
                c:Info(T("Une configuration complète pensée pour ton rôle. Ton profil actuel est sauvegardé avant, l'interface se recharge.",
                         "A complete setup made for your role. Your current profile is backed up first, then the UI reloads."))
                local active = P.GetActive and P.GetActive()
                local list = {}
                for _, def in ipairs(P.GetList()) do
                    if P.IsApplicable(def.key) then list[#list + 1] = def end
                end
                for i = 1, #list, 2 do
                    local function Preset(col, def)
                        if not def then return end
                        local label = (def.name or def.key) .. (active == def.key and T("  (actif)", "  (active)") or "")
                        local btn = col:Button(label, function()
                            local msg = string.format(T("Appliquer la configuration « %s » ?\nL'interface va se recharger.",
                                                        "Apply the \"%s\" setup?\nThe UI will reload."), def.name or def.key)
                            StaticPopup_Show("TOMOMOD_GUI_PRESET", msg, nil, def.key)
                        end, 230)
                        if btn and active == def.key and btn.SetActive then btn:SetActive(true) end
                        if def.tagline and btn then W.SetTooltip(btn, def.desc or def.tagline, def.name) end
                    end
                    c:Pair(function(l) Preset(l, list[i]) end, function(r) Preset(r, list[i + 1]) end)
                end
                c:Done()
            end

            -- Global animation level, read by every animated module.
            c = page:Card(T("Animations et fenêtre", "Animations and window"))
            c:Seg(T("Animations de l'interface", "Interface animations"), "animations.level", {
                { text = T("Complètes", "Full"),    value = "full" },
                { text = T("Réduites", "Reduced"),  value = "reduced" },
                { text = T("Aucune", "None"),       value = "none" },
            }, function()
                local CF = TomoMod_Campfire
                if CF and CF.ApplySettings then CF.ApplySettings() end
                local FC = TomoMod_ForeverChrome
                if FC and FC.RefreshAnimations then FC.RefreshAnimations() end
            end, 3)
            c:Info(T("Complètes : tout est animé. Réduites : des fondus courts, sans mouvement ni clignotement. Aucune : tout apparaît d'un coup. Vaut pour TMF entier.",
                     "Full: everything moves. Reduced: short fades, no movement or blinking. None: everything appears at once. Applies to all of TMF."))
            c:Pair(function(l)
                l:Toggle(T("Animations de la fenêtre", "Window animations"), {
                    get = function() return K.Animated() end,
                    set = function(v) K.GuiDB().animations = v and true or false end,
                }, nil)
            end, function(r)
                r:Toggle(T("Message de connexion discret", "Quiet login message"), {
                    get = function() return K.GuiDB().quietLogin == true end,
                    set = function(v) K.GuiDB().quietLogin = v and true or false end,
                }, nil, T("Activé : plus de ligne d'accueil dans la discussion à la connexion.", "On: no welcome line in the chat at login."))
            end)
            c:Slider(T("Taille de la fenêtre des réglages", "Settings window size"), {
                get = function() return K.GuiDB().scale or 1 end,
                set = function(v) K.GuiDB().scale = v end,
                default = 1,
            }, 0.7, 1.4, 0.05, function()
                local C = TomoMod_Config
                if C and C.ApplyGUIScale then C.ApplyGUIScale() end
            end, "%.2f")
            c:Done()

            c = page:Card(T("Besoin d'aide ?", "Need help?"))
            c:Info(T("|cffffd100/tmf|r cette fenêtre   |cffffd100/tmf edit|r mode édition   |cffffd100/tmf install|r assistant   |cffffd100/tmf help|r toutes les commandes   |cffffd100/rl|r recharger",
                     "|cffffd100/tmf|r this window   |cffffd100/tmf edit|r edit mode   |cffffd100/tmf install|r wizard   |cffffd100/tmf help|r every command   |cffffd100/rl|r reload"))
            c:Info(T("Des raccourcis clavier existent pour ouvrir les réglages et le mode édition : Options > Raccourcis > AddOns > TomoMod Forever.",
                     "Key bindings exist to open the settings and the edit mode: Options > Keybindings > AddOns > TomoMod Forever."))
            c:Done()
        end)
    end,
})
