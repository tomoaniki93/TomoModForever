-- =====================================================================
-- Panels/Preferences.lua -- animations, the Grimoire itself, help (2.1.0)
-- ---------------------------------------------------------------------
-- What the 2.0 Home page held besides the dashboard: the global animation
-- level, the window's own animations and size, the quiet login line and
-- the list of commands. The Grimoire opens it from Tools > Preferences.
-- =====================================================================

local K = TomoMod_Kit
local T = K.T

K.RegisterPage({
    key = "prefs",
    section = "tools",
    label = T("Préférences", "Preferences"),
    kw = "preferences animations fenetre window grimoire taille size scale connexion login aide help commandes commands",
    build = function(parent)
        return K.Page(parent, function(page)
            -- Global animation level, read by every animated module.
            local c = page:Card(T("Animations", "Animations"))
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
            c:Toggle(T("Animations du Grimoire et du Feu de camp", "Grimoire and Campfire animations"), {
                get = function() return K.Animated() end,
                set = function(v) K.GuiDB().animations = v and true or false end,
            }, nil, T("Sceaux qui s'allument, braises, cartes qui apparaissent.", "Seals lighting up, embers, cards fading in."))
            c:Done()

            -- [2.1.1] Look of the windows drawn by ForeverChrome.
            c = page:Card(T("Habillage des fenêtres", "Window look"))
            c:Seg(T("Chat, minimap, compteur de dégâts, carte des donjons", "Chat, minimap, damage meter, dungeon map"), "chrome.style", {
                { text = T("Codex", "Codex"),          value = "codex" },
                { text = T("Cuir Forever", "Forever leather"), value = "forever" },
            }, function()
                if StaticPopup_Show then StaticPopup_Show("TOMOMOD_MODULE_RELOAD") end
            end, 2)
            c:Info(T("Codex : panneau sombre, filet fin et coins dorés, comme le codex et son butin. Cuir Forever : cuir, moulures bronze et filigranes. La couleur des motifs (Forever, or, noir, classe) reste au choix dans chaque élément. Demande un rechargement.",
                     "Codex: dark panel, thin line and gold corners, like the codex and its loot window. Forever leather: leather, bronze moulding and filigree. The pattern colour (Forever, gold, black, class) stays a choice in each element. Needs a reload."))
            c:Done()

            c = page:Card(T("Grimoire", "Grimoire"))
            c:Seg(T("Côté de l'écran", "Screen side"), {
                get = function() return K.GuiDB().side == "left" and "left" or "right" end,
                set = function(v) K.GuiDB().side = v end,
                default = "right",
            }, {
                { text = T("À gauche", "Left"),  value = "left" },
                { text = T("À droite", "Right"), value = "right" },
            }, function()
                local C = TomoMod_Config
                if C and C.ApplyGUIScale then C.ApplyGUIScale() end
                if C and C.Hide and C.Show then C.Hide(); C.Show() end
            end, 2)
            c:Slider(T("Taille du Grimoire", "Grimoire size"), {
                get = function() return K.GuiDB().scale or 1 end,
                set = function(v) K.GuiDB().scale = v end,
                default = 1,
            }, 0.7, 1.3, 0.05, function()
                local C = TomoMod_Config
                if C and C.ApplyGUIScale then C.ApplyGUIScale() end
            end, "%.2f")
            c:Toggle(T("Message de connexion discret", "Quiet login message"), {
                get = function() return K.GuiDB().quietLogin == true end,
                set = function(v) K.GuiDB().quietLogin = v and true or false end,
            }, nil, T("Activé : plus de ligne d'accueil dans la discussion à la connexion.", "On: no welcome line in the chat at login."))
            c:Done()

            c = page:Card(T("Besoin d'aide ?", "Need help?"))
            c:Info(T("|cffffd100/tmf|r le Grimoire   |cffffd100/tmf edit|r mode édition   |cffffd100/tmf install|r feu de camp   |cffffd100/codex|r le codex   |cffffd100/tmf help|r toutes les commandes   |cffffd100/rl|r recharger",
                     "|cffffd100/tmf|r the Grimoire   |cffffd100/tmf edit|r edit mode   |cffffd100/tmf install|r campfire   |cffffd100/codex|r the codex   |cffffd100/tmf help|r every command   |cffffd100/rl|r reload"))
            c:Info(T("Des raccourcis clavier existent pour ouvrir le Grimoire et le mode édition : Options > Raccourcis > AddOns > TomoMod Forever.",
                     "Key bindings exist to open the Grimoire and the edit mode: Options > Keybindings > AddOns > TomoMod Forever."))
            c:Done()
        end)
    end,
})
