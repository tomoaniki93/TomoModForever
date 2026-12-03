-- =====================================================================
-- Panels/EditMode.lua -- "Mode édition": the 2.0 edit mode settings
-- =====================================================================

local K = TomoMod_Kit
local T = K.T
local TMF = TomoModForever

local function EM() return TMF.EditMode end

-- Binding to an edit mode setting (defaults come from EM.DEFAULTS).
local function S(key)
    return {
        get = function() return EM().Setting(key) end,
        set = function(v) EM().SetSetting(key, v) end,
        default = EM().DEFAULTS[key],
    }
end

local function ElementCount()
    local em = EM()
    local n, groups = 0, {}
    for _, def in ipairs(em.list) do
        if em.IsElementActive(def) then
            n = n + 1
            groups[def.group] = (groups[def.group] or 0) + 1
        end
    end
    return n, groups
end

K.RegisterPage({
    key = "editmode",
    section = "tools",
    label = T("Mode édition", "Edit mode"),
    kw = "mode edition edit layout disposition deplacer move unlock grille grid aimant snap ancre anchor position",
    build = function(parent)
        return K.Page(parent, function(page)
            page:Hero(T("Mode édition", "Edit mode"),
                T("Déplace et aligne chaque élément de l'interface à la souris : les éléments s'aimantent entre eux et aux bords, une grille aide à aligner, et chaque position se règle au pixel près.",
                  "Move and align every element of the interface with the mouse: elements snap to each other and to the edges, a grid helps aligning, and every position can be set to the pixel."))

            local c = page:Card(T("Ouvrir le mode édition", "Open the edit mode"))
            local n, groups = ElementCount()
            local parts = {}
            for _, g in ipairs(EM().GROUPS) do
                if groups[g.key] then parts[#parts + 1] = g.label .. " " .. groups[g.key] end
            end
            c:Info(string.format(T("%d éléments déplaçables en ce moment : %s.", "%d movable elements right now: %s."), n, table.concat(parts, ", ")))
            local btn = c:Button(T("Ouvrir le mode édition", "Open the edit mode"), function() EM().Open() end, 260)
            if btn and btn.SetKind then btn:SetKind("primary"); btn:SetIcon("move", 14) end
            c:Info(T("Aussi : |cffffd100/tmf edit|r, le bouton en haut de cette fenêtre, ou un raccourci clavier (Options > Raccourcis > AddOns).",
                     "Also: |cffffd100/tmf edit|r, the button at the top of this window, or a key binding (Options > Keybindings > AddOns)."))
            c:Done()

            c = page:Card(T("Comment ça marche", "How it works"))
            c:Info(T("Glisser : déplacer.  Maj en glissant : sans aimant.  Ctrl en glissant : sur un seul axe.",
                     "Drag: move.  Shift while dragging: no snapping.  Ctrl while dragging: one axis only."))
            c:Info(T("Clic : sélectionner, puis flèches pour 1 px (Maj : 10 px, Ctrl : un pas de grille).  Clic droit : centrer, réinitialiser, masquer, réglages.",
                     "Click: select, then arrows for 1 px (Shift: 10 px, Ctrl: one grid step).  Right-click: centre, reset, hide, settings."))
            c:Info(T("Molette sur un élément qui a une échelle (suivi des quêtes, minicarte, notifications...) : plus grand ou plus petit.",
                     "Mouse wheel over an element that has a scale (quest tracker, minimap, notifications...): bigger or smaller."))
            c:Info(T("Ctrl + Z annule, Ctrl + Y rétablit, Ctrl + G montre la grille, Échap ou Entrée termine. Annuler remet tout comme à l'ouverture.",
                     "Ctrl + Z undoes, Ctrl + Y redoes, Ctrl + G shows the grid, Escape or Enter finishes. Cancel puts everything back as it was."))
            c:Done()

            c = page:Card(T("Aimant et grille", "Snapping and grid"))
            c:Toggle(T("Aimanter les éléments", "Snap elements"), S("snap"), nil,
                T("Un élément proche d'un bord, du centre ou d'un autre élément s'y colle, et un guide montre l'alignement.",
                  "An element near an edge, the centre or another element sticks to it, and a guide shows the alignment."))
            c:Pair(function(l)
                l:Toggle(T("Aux autres éléments", "To other elements"), S("snapElements"))
            end, function(r)
                r:Toggle(T("Aux bords et au centre de l'écran", "To the screen edges and centre"), S("snapScreen"))
            end)
            c:Slider(T("Distance d'aimantation", "Snapping distance"), S("threshold"), 2, 24, 1, nil, "%.0f px")
            c:Toggle(T("Afficher la grille", "Show the grid"), S("grid"))
            c:Pair(function(l)
                l:Toggle(T("Aimanter à la grille", "Snap to the grid"), S("snapGrid"))
            end, function(r)
                r:Toggle(T("Positions au pixel près", "Pixel-perfect positions"), S("pixelSnap"), nil,
                    T("Arrondit chaque position à un pixel de ton écran : des bords nets, sans flou.",
                      "Rounds every position to one pixel of your screen: sharp edges, no blur."))
            end)
            c:Slider(T("Pas de la grille", "Grid step"), S("gridSize"), 8, 128, 4, nil, "%.0f px")
            c:Done()

            c = page:Card(T("Affichage", "Display"))
            c:Slider(T("Assombrir le monde", "Darken the world"), S("dim"), 0, 0.8, 0.05, nil, "%.2f",
                T("Le monde en 3D s'assombrit pendant l'édition pour que les éléments ressortent.",
                  "The 3D world darkens while editing so the elements stand out."))
            c:Pair(function(l)
                l:Toggle(T("Noms sur les éléments", "Names on the elements"), S("labels"))
            end, function(r)
                r:Toggle(T("Aperçu des éléments cachés", "Preview hidden elements"), S("previews"), nil,
                    T("Montre la cible, le focus, le groupe, les boss ou l'incantation même sans eux, pour les placer.",
                      "Shows the target, focus, party, bosses or castbar even without them, to place them."))
            end)
            c:Pair(function(l)
                l:Toggle(T("Ranger cette fenêtre pendant l'édition", "Hide this window while editing"), S("hideOptions"))
            end, function(r)
                r:Toggle(T("Revenir après un combat", "Come back after a fight"), S("reopenAfterCombat"), nil,
                    T("Un combat ferme le mode édition (les cadres protégés ne bougent pas en combat). Activé : il se rouvre à la fin.",
                      "A fight closes the edit mode (protected frames cannot move in combat). On: it reopens afterwards."))
            end)
            c:Done()

            c = page:Card(T("Partager et réinitialiser", "Share and reset"), { adv = true })
            c:Info(T("Une chaîne de disposition ne contient que les positions et les tailles de police : légère, et elle ne touche à aucun autre réglage.",
                     "A layout string only holds positions and font sizes: light, and it changes no other setting."))
            c:Pair(function(l)
                l:Button(T("Exporter la disposition", "Export the layout"), function()
                    if SlashCmdList and SlashCmdList.TOMOMOD then SlashCmdList.TOMOMOD("share export") end
                end, 220)
            end, function(r)
                r:Danger(T("Ancres fixées : automatique", "Pinned anchors: automatic"), function()
                    local db = TMF.EditDB()
                    db.anchors = nil
                    K.Toast(T("Chaque élément choisit à nouveau son point d'ancrage.", "Every element picks its anchor point again."))
                end, 220, T("Oublie les points d'ancrage fixés à la main dans l'inspecteur.", "Forgets the anchor points pinned by hand in the inspector."))
            end)
            c:Input(T("Importer une disposition", "Import a layout"), T("Colle la chaîne ici", "Paste the string here"),
                T("Importer", "Import"), function(text)
                    if SlashCmdList and SlashCmdList.TOMOMOD then SlashCmdList.TOMOMOD("share import " .. text) end
                    return true
                end)
            c:Done()
        end)
    end,
})
