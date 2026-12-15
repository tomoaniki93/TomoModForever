-- =====================================================================
-- Core/ModuleHub.lua -- every element of TMF, one switch each (2.1.0)
-- ---------------------------------------------------------------------
-- The Grimoire (settings) and the Campfire (setup) both read this list:
-- what the element is called, which chapter of the Grimoire it lives in,
-- the icon of its card, one line saying what it does, the switch that
-- turns it on or off, the settings page behind it and the frame that
-- lights up on screen when its card is hovered.
--
-- The switch goes through the module registry and its lifecycle when
-- the element is a registered module (reload prompts, combat deferral,
-- dependents), and through a plain saved flag otherwise (path).
--
-- Three setups write the whole list at once (Hub.ApplySetup):
--   full      every element on
--   discover  the essentials on (entry.essential), the rest off, then
--             the few choices of the Discovery path (Hub.DISCOVER_CHOICES)
--   custom    exactly the switches picked one by one in the Campfire
--
-- Public: TomoModForever.Hub, also TomoMod_Hub for the options addon.
-- =====================================================================

local TMF = _G.TomoModForever
local Hub = TMF.Hub or {}
TMF.Hub = Hub
_G.TomoMod_Hub = Hub

local function T(fr, en) return TMF.T(fr, en) end
local ICON = "Interface\\Icons\\"

-- ---------------------------------------------------------------------
-- CHAPTERS (the bookmarks of the Grimoire)
-- ---------------------------------------------------------------------
Hub.CHAPTERS = {
    { key = "home",      fr = "Accueil",   en = "Home",       icon = "home",      color = { 0.902, 0.776, 0.475 } },
    { key = "heroes",    fr = "Héros",     en = "Hero",       icon = "frames",    color = { 0.788, 0.635, 0.322 },
      dfr = "Ton personnage : cadres, incantations, ressources.", den = "Your character: frames, casts, resources." },
    { key = "group",     fr = "Groupe",    en = "Group",      icon = "group",     color = { 0.420, 0.800, 0.500 },
      dfr = "Tes compagnons d'aventure, en groupe comme en raid.", den = "Your companions, in a party or a raid." },
    { key = "combat",    fr = "Combat",    en = "Combat",     icon = "combat",    color = { 0.920, 0.450, 0.340 },
      dfr = "Ennemis, recharges, barres d'action et dégâts.", den = "Enemies, cooldowns, action bars and damage." },
    { key = "adventure", fr = "Aventure",  en = "Adventure",  icon = "adventure", color = { 0.700, 0.560, 0.920 },
      dfr = "Quêtes, codex, voyages et découvertes d'Azeroth.", den = "Quests, codex, travels and discoveries." },
    { key = "interface", fr = "Interface", en = "Interface",  icon = "interface", color = { 0.400, 0.680, 0.940 },
      dfr = "Minicarte, discussion, sacs, infobulles et menus.", den = "Minimap, chat, bags, tooltips and menus." },
    { key = "comfort",   fr = "Confort",   en = "Comfort",    icon = "comfort",   color = { 0.640, 0.800, 0.780 },
      dfr = "Les petites corvées que TMF fait à ta place.", den = "The small chores TMF does for you." },
    { key = "trade",     fr = "Commerce",  en = "Trade",      icon = "sparkle",   color = { 0.960, 0.760, 0.300 },
      dfr = "Marchands, courrier, butin et hôtel des ventes.", den = "Merchants, mail, loot and auction house." },
    { key = "tools",     fr = "Outils",    en = "Tools",      icon = "tools",     color = { 0.640, 0.615, 0.570 },
      dfr = "Mode édition, profils, diagnostics.", den = "Edit mode, profiles, diagnostics." },
}
Hub.CHAPTER_BY_KEY = {}
for i, c in ipairs(Hub.CHAPTERS) do c.order = i; Hub.CHAPTER_BY_KEY[c.key] = c end

-- ---------------------------------------------------------------------
-- ENTRIES
-- ---------------------------------------------------------------------
--   key        registry key (or own key when `path` is given)
--   ch         chapter
--   icon       Interface\Icons file
--   fr/en      name; dfr/den one line of description
--   page       settings page of the Grimoire (nil: the card is the page)
--   locate     global name of the frame that lights up on hover
--   essential  on in the Discovery setup
--   path       plain saved flag (no registry module); def = value when nil
--   reload     the plain flag needs a /reload to take effect
--   link       not a switch: a card that opens a page or runs a function
-- ---------------------------------------------------------------------
local E = {}
local function Add(e) E[#E + 1] = e end

-- HERO ---------------------------------------------------------------
Add{ key = "unitFrames", ch = "heroes", icon = "INV_Misc_Head_Human_01", essential = true,
     fr = "HUD Forever", en = "Forever HUD", page = "uf_style", locate = "TomoMod_UF_player",
     dfr = "Les cadres d'unité de TMF au style Forever (éteint : ceux du jeu).",
     den = "TMF's unit frames in the Forever look (off: the game's own)." }
for _, u in ipairs({
    { "player", "Joueur", "Player", "Ton propre cadre.", "Your own frame.", "Spell_Holy_HolyBolt" },
    { "target", "Cible", "Target", "Ce que tu vises, avec ses auras.", "What you aim at, with its auras.", "Ability_Hunter_SniperShot" },
    { "targettarget", "Cible de la cible", "Target of target", "Qui ta cible regarde.", "Who your target looks at.", "Ability_Hunter_EagleEye" },
    { "focus", "Focus", "Focus", "Un second ennemi à garder à l'œil.", "A second enemy to keep an eye on.", "Spell_Nature_Polymorph" },
    { "pet", "Familier", "Pet", "Ton familier ou ton serviteur.", "Your pet or minion.", "Ability_Hunter_BeastTaming" },
}) do
    Add{ key = "uf_" .. u[1], ch = "heroes", icon = u[6], essential = true,
         path = "unitFrames." .. u[1] .. ".enabled", def = true, reload = true,
         fr = "Cadre : " .. u[2]:lower(), en = u[3] .. " frame", page = "uf_" .. u[1], locate = "TomoMod_UF_" .. u[1],
         dfr = u[4], den = u[5], sub = true }
end
Add{ key = "totemBar", ch = "heroes", icon = "Spell_Nature_Lightning", essential = true,
     path = "unitFrames.totems.enabled", def = true, reload = true,
     fr = "Barre de totems", en = "Totem bar", page = "uf_style",
     dfr = "Tes totems posés et leur durée (chamans).", den = "Your totems and their duration (shamans)." }
Add{ key = "castbars", ch = "heroes", icon = "Spell_Nature_Lightning", essential = true,
     fr = "Barres d'incantation", en = "Cast bars", page = "castbar", locate = "TomoMod_Castbar_player",
     dfr = "Tes sorts en cours, verts quand l'interruption est prête.",
     den = "Your casts, green when the interrupt is ready." }
Add{ key = "resourceBars", ch = "heroes", icon = "Spell_Holy_MagicalSentry",
     fr = "Ressources au centre", en = "Centered resources", page = "resources", locate = "TomoMod_ResourceBars_Container",
     dfr = "Mana, rage, énergie et points de combo sous ton personnage.",
     den = "Mana, rage, energy and combo points under your character." }
Add{ key = "bossFrames", ch = "heroes", essential = true, icon = "INV_Misc_Head_Dragon_01", path = "unitFrames.bossFrames.enabled", def = true, reload = true,
     fr = "Cadres de boss", en = "Boss frames", page = "uf_boss", locate = "TomoMod_Boss_1",
     dfr = "Les boss d'une rencontre, empilés sur le côté.",
     den = "The bosses of an encounter, stacked on the side." }
Add{ key = "threatBar", ch = "heroes", icon = "Ability_Warrior_DefensiveStance",
     fr = "Barre de menace", en = "Threat bar", page = "uf_threat", locate = "TomoMod_ThreatBarFrame",
     dfr = "Du vert au rouge quand ta menace monte. Mode tank.",
     den = "Green to red as your threat climbs. Tank mode." }
Add{ key = "dotKill", ch = "heroes", icon = "Spell_Shadow_ShadowWordPain",
     fr = "Achèvement par DoT", en = "DoT finish", page = "dotkill",
     dfr = "Signale une cible que tes dégâts sur la durée vont achever.",
     den = "Flags a target your damage over time will finish." }
Add{ key = "levelUp", ch = "heroes", essential = true, icon = "Spell_Holy_HolyBolt", path = "levelUp.enabled", def = true,
     fr = "Montée de niveau", en = "Level up", page = "toasts",
     dfr = "Une animation dorée et les sorts que tu peux apprendre.",
     den = "A golden animation and the spells you can learn." }

-- GROUP --------------------------------------------------------------
Add{ key = "partyFrames", ch = "group", icon = "Spell_Holy_Heal", essential = true,
     fr = "Cadres de groupe", en = "Party frames", page = "party", locate = "TomoMod_PartyAnchor",
     dfr = "Ton groupe de cinq, avec un aperçu même en solo.",
     den = "Your party of five, with a preview even when solo." }
Add{ key = "raidFrames", ch = "group", essential = true, icon = "Spell_Holy_PrayerOfHealing",
     fr = "Cadres de raid", en = "Raid frames", page = "raid", locate = "TomoMod_RaidAnchor",
     dfr = "Les raids de 10 à 40, compacts et lisibles.",
     den = "Raids of 10 to 40, compact and readable." }
Add{ key = "healerStudio", ch = "group", icon = "Spell_Holy_Renew",
     fr = "Indicateurs de soins", en = "Healing indicators", page = "healer",
     dfr = "Soins sur la durée, dissipations et boucliers sur les cadres.",
     den = "Heals over time, dispels and shields on the frames." }
Add{ key = "battleRez", ch = "group", icon = "Spell_Holy_Resurrection",
     fr = "Résurrections", en = "Resurrections", page = "party", locate = "TomoMod_BattleRezFrame",
     dfr = "Qui peut relever un allié en combat, et quand.",
     den = "Who can bring an ally back in combat, and when." }
Add{ key = "manaBar", ch = "group", essential = true, icon = "Spell_Nature_ManaRegenTotem",
     fr = "Mana du groupe", en = "Party mana", page = "manabar",
     dfr = "La mana de chaque membre, précieuse sur Forever.",
     den = "Every member's mana, precious on Forever." }

-- COMBAT -------------------------------------------------------------
Add{ key = "nameplates", ch = "combat", icon = "Spell_Nature_FaerieFire", essential = true,
     fr = "Plaques de nom", en = "Nameplates", page = "nameplates",
     dfr = "Les barres au-dessus des ennemis, lisibles en pleine mêlée.",
     den = "The bars above enemies, readable in a crowded fight." }
Add{ key = "actionBarSkin", ch = "combat", icon = "INV_Misc_Rune_01", essential = true,
     fr = "Habillage des barres", en = "Action bar skin", page = "actionbars",
     dfr = "Les barres d'action du jeu aux couleurs de Forever.",
     den = "The game's action bars in Forever's colours." }
Add{ key = "tmfBars", ch = "combat", icon = "INV_Misc_EngGizmos_01", path = "barSkin.layout.enabled", def = false, reload = true,
     fr = "Barres d'action TMF", en = "TMF action bars", page = "actionbars",
     dfr = "Des barres libres : taille, nombre de boutons, ensembles collés.",
     den = "Free bars: size, button count, sets snapped together." }
Add{ key = "cooldownManager", ch = "combat", icon = "INV_Misc_PocketWatch_01",
     fr = "Gestionnaire de recharges", en = "Cooldown manager", page = "cdm",
     dfr = "Les recharges de Blizzard, rangées dans des conteneurs TMF.",
     den = "Blizzard's cooldowns, laid out in TMF holders." }
Add{ key = "cooldownForge", ch = "combat", icon = "Spell_Nature_TimeStop",
     fr = "Barres de sorts", en = "Spell bars", page = "spellbars",
     dfr = "Tes propres barres de recharges et d'effets à suivre.",
     den = "Your own bars of cooldowns and effects to track." }
Add{ key = "damageMeter", ch = "combat", essential = true, icon = "INV_Sword_04", path = "damageMeter.enabled", def = true, reload = true,
     fr = "Compteur de dégâts", en = "Damage meter", page = "damagemeter",
     dfr = "Dégâts, soins et récapitulatifs de combat (/tdm).",
     den = "Damage, healing and fight recaps (/tdm)." }
Add{ key = "missingBuffs", ch = "combat", icon = "Spell_Holy_WordFortitude", essential = true,
     fr = "Buffs manquants", en = "Missing buffs", page = "missingbuffs", locate = "TomoMod_MissingBuffsFrame",
     dfr = "Te rappelle les améliorations que tu as oubliées.",
     den = "Reminds you of the buffs you forgot." }
Add{ key = "combatText", ch = "combat", icon = "Spell_Fire_FlameBolt",
     fr = "Entrée et sortie de combat", en = "Combat in and out", page = "automations",
     dfr = "Un message quand le combat commence et finit.",
     den = "A message when combat starts and ends." }
Add{ key = "floatingCombatText", ch = "combat", icon = "Spell_Holy_InnerFire",
     fr = "Chiffres de combat", en = "Combat numbers", page = "automations",
     dfr = "Masque les dégâts ou les soins flottants du jeu.",
     den = "Hides the game's floating damage or healing." }
Add{ key = "lustSound", ch = "combat", icon = "Spell_Nature_Bloodlust",
     fr = "Son de Furie sanguinaire", en = "Bloodlust sound", page = "sound",
     dfr = "Une musique quand Furie sanguinaire ou Héroïsme est lancé.",
     den = "A tune when Bloodlust or Heroism goes off." }

-- ADVENTURE ----------------------------------------------------------
Add{ key = "objectiveTracker", ch = "adventure", icon = "INV_Misc_Note_01", essential = true,
     fr = "Suivi des quêtes", en = "Quest tracker", page = "skin_tracker", locate = "TomoMod_ObjectiveTracker",
     dfr = "Tes quêtes rangées par zone, dans l'ordre, sans fouillis.",
     den = "Your quests sorted by zone, in order, without clutter." }
Add{ key = "dungeonCodex", ch = "adventure", icon = "INV_Misc_Book_09", essential = true,
     fr = "Codex", en = "Codex", page = "dungeoncodex",
     dfr = "Donjons, quêtes, butin, sorts à venir, bestiaire et hauts faits (/codex).",
     den = "Dungeons, quests, loot, upcoming spells, bestiary and feats (/codex)." }
Add{ key = "waypoint", ch = "adventure", icon = "Ability_Hunter_Pathfinding", essential = true,
     fr = "Point de route", en = "Waypoint", page = "waypoint",
     dfr = "Une flèche et un faisceau qui te guident jusqu'au but.",
     den = "An arrow and a beam that lead you to the goal." }
Add{ key = "xpEdge", ch = "adventure", icon = "INV_Misc_Ribbon_01", essential = true,
     fr = "Barre d'expérience", en = "Experience bar", page = "xpedge", locate = "TomoMod_EdgeXPBar",
     dfr = "Ton XP au bord de l'écran, avec le repos et le temps restant.",
     den = "Your XP along the screen edge, with rest and time left." }
Add{ key = "toasts", ch = "adventure", icon = "Ability_Warrior_BattleShout", essential = true,
     fr = "Notifications", en = "Notifications", page = "toasts", locate = "TomoMod_ToastAnchor",
     dfr = "Quête rendue, butin rare, réputation, découverte, sort appris.",
     den = "Quest turned in, rare loot, reputation, discovery, new spell." }
Add{ key = "trainerReminder", ch = "adventure", icon = "INV_Misc_Book_11", essential = true,
     fr = "Rappel du maître", en = "Trainer reminder", page = "trainerreminder", locate = "TomoMod_TrainerReminderFrame",
     dfr = "Tous les deux niveaux : les sorts à apprendre et leur prix.",
     den = "Every two levels: the spells to learn and their cost." }
Add{ key = "spellRanks", ch = "adventure", icon = "INV_Scroll_03",
     fr = "Nouveaux rangs", en = "New ranks", page = "spellranks",
     dfr = "Met à jour tes barres quand tu apprends un nouveau rang.",
     den = "Updates your bars when you learn a new rank." }
Add{ key = "questTooltip", ch = "adventure", essential = true, icon = "INV_Scroll_02",
     fr = "Quêtes dans les infobulles", en = "Quests in tooltips", page = "questtooltip",
     dfr = "Les monstres et objets que tes quêtes demandent.",
     den = "The monsters and items your quests ask for." }
Add{ key = "dialogue", ch = "adventure", icon = "INV_Misc_Book_08",
     fr = "Dialogues de quête", en = "Quest dialogues", page = "dialogue",
     dfr = "Les textes de quête mis en scène, comme un livre.",
     den = "Quest texts staged like a book." }
Add{ key = "campfire", ch = "adventure", icon = "Spell_Fire_Fire", essential = true,
     fr = "Campement", en = "Camp", page = "campfire", locate = "TomoMod_CampfireHUD",
     dfr = "Le feu de camp de Forever : repos, durée et rappel.",
     den = "Forever's campfire: rest, duration and reminder." }
Add{ key = "mapMarkers", ch = "adventure", icon = "INV_Misc_Map_01", essential = true,
     fr = "Carte du monde", en = "World map", page = "mapmarkers",
     dfr = "Niveaux des zones, entrées de donjons et transports.",
     den = "Zone levels, dungeon entrances and transports." }
Add{ key = "mapReveal", ch = "adventure", icon = "INV_Misc_Spyglass_03",
     fr = "Révéler la carte", en = "Reveal the map", page = "mapmarkers",
     dfr = "Affiche les zones encore inexplorées.",
     den = "Shows the areas you have not explored yet." }
Add{ key = "rareAlert", ch = "adventure", icon = "Ability_Hunter_BeastCall",
     fr = "Rares", en = "Rares", page = "rares",
     dfr = "Te prévient quand un monstre rare de Forever est proche.",
     den = "Warns you when one of Forever's rare monsters is near." }
Add{ key = "edgeAlerts", ch = "adventure", icon = "Ability_Rogue_Sprint",
     fr = "Alertes en bord d'écran", en = "Screen edge alerts", page = "edgealerts",
     dfr = "Une lueur sur les bords pour la vie basse ou l'aggro.",
     den = "A glow on the edges for low health or aggro." }
Add{ key = "bagAlert", ch = "adventure", icon = "INV_Misc_Bag_08", essential = true,
     fr = "Place dans les sacs", en = "Bag space", page = "bagalert", locate = "TomoMod_BagAlertFrame",
     dfr = "Te prévient quand tes sacs sont presque pleins.",
     den = "Warns you when your bags are nearly full." }
Add{ key = "resourceGlow", ch = "adventure", icon = "INV_Ore_Copper_01",
     fr = "Surbrillance", en = "Highlight", page = "resourceglow",
     dfr = "Filons, plantes, coffres et objets de quête qui brillent.",
     den = "Veins, herbs, chests and quest items that glow." }
Add{ key = "gatherTips", ch = "adventure", icon = "INV_Misc_Flower_02",
     fr = "Récolte", en = "Gathering", page = "gathertips",
     dfr = "Le niveau requis pour récolter, dans l'infobulle.",
     den = "The skill needed to gather, in the tooltip." }
Add{ key = "fishing", ch = "adventure", icon = "INV_Misc_Fish_02",
     fr = "Pêche", en = "Fishing", page = "fishing",
     dfr = "Pêche en un clic et son du bouchon renforcé.",
     den = "One-click fishing and a louder bobber." }
Add{ key = "flightTimer", ch = "adventure", icon = "Ability_Hunter_EagleEye", essential = true,
     fr = "Temps de vol", en = "Flight times", page = "flighttimer", locate = "TomoMod_FlightTimerBar",
     dfr = "La durée de chaque vol et des bateaux, et leurs horaires.",
     den = "How long each flight and boat takes, and their times." }
Add{ key = "flightGame", ch = "adventure", icon = "INV_Misc_Gift_01",
     fr = "Jeux de vol", en = "Flight games", page = "flightgame",
     dfr = "Gemmes, Solitaire, Memory ou Curveball sur les longs trajets.",
     den = "Gems, Solitaire, Memory or Curveball on long flights." }
Add{ key = "bgTimers", ch = "adventure", icon = "Ability_Warrior_Charge",
     fr = "Champs de bataille", en = "Battlegrounds", page = "bgtimers",
     dfr = "Les minuteurs des drapeaux et des bases.",
     den = "Flag and base timers." }
Add{ key = "hunterKit", ch = "adventure", icon = "Ability_Hunter_BeastTaming",
     fr = "Chasseur", en = "Hunter", page = "hunter",
     dfr = "L'humeur de ton familier, sa nourriture et ses alertes.",
     den = "Your pet's happiness, its food and its alerts." }

-- INTERFACE ----------------------------------------------------------
Add{ key = "minimap", ch = "interface", icon = "INV_Misc_Spyglass_02", essential = true,
     fr = "Minicarte", en = "Minimap", page = "general", locate = "Minimap",
     dfr = "Une minicarte carrée et dorée, boutons rangés.",
     den = "A square golden minimap, buttons tidied away." }
Add{ key = "infoPanel", ch = "interface", icon = "INV_Misc_Gear_01", essential = true,
     fr = "Panneau d'infos", en = "Info panel", page = "general",
     dfr = "Heure, or, durabilité et latence sous la minicarte.",
     den = "Time, gold, durability and latency under the minimap." }
Add{ key = "chatV4", ch = "interface", icon = "INV_Letter_15", essential = true,
     fr = "Discussion", en = "Chat", page = "skin_chat",
     dfr = "Une fenêtre de discussion claire, onglets et copie.",
     den = "A clear chat window, tabs and copy." }
Add{ key = "bagSkin", ch = "interface", icon = "INV_Misc_Bag_10", essential = true,
     fr = "Sacs", en = "Bags", page = "skin_bags", locate = "TomoMod_BagsV4",
     dfr = "Un seul sac, trié, avec les objets de quête signalés.",
     den = "One bag, sorted, with quest items marked." }
Add{ key = "tooltipSkin", ch = "interface", icon = "INV_Scroll_03", essential = true,
     fr = "Infobulles", en = "Tooltips", page = "skin_tooltip",
     dfr = "Des infobulles sobres avec les informations utiles.",
     den = "Clean tooltips with the useful information." }
Add{ key = "gameMenuSkin", ch = "interface", essential = true, icon = "INV_Misc_Key_03",
     fr = "Menu du jeu", en = "Game menu", page = "skin_gamemenu",
     dfr = "Le menu Échap aux couleurs de Forever.",
     den = "The Escape menu in Forever's colours." }
Add{ key = "blizzardAuraFrames", ch = "interface", essential = true, icon = "Spell_Holy_PowerWordShield",
     fr = "Buffs et débuffs", en = "Buffs and debuffs", page = "uf_style",
     dfr = "Tes améliorations en haut de l'écran, habillées.",
     den = "Your buffs at the top of the screen, skinned." }
Add{ key = "reputationBar", ch = "interface", icon = "INV_Misc_Ribbon_01",
     fr = "Barre de réputation", en = "Reputation bar", page = "xpedge",
     dfr = "La faction suivie, sous la barre d'expérience.",
     den = "The watched faction, under the experience bar." }
Add{ key = "quickBar", ch = "interface", essential = true, icon = "INV_Misc_Gear_01",
     fr = "Barre rapide", en = "Quick bar", page = "quickbar", locate = "TomoMod_QuickBarFrame",
     dfr = "Réglages, codex, hauts faits et jeux en un clic.",
     den = "Settings, codex, feats and games in one click." }
Add{ key = "bagMicroMenu", ch = "interface", icon = "INV_Misc_Bag_08", link = "page",
     fr = "Sacs et micro-menu", en = "Bags and micro menu", page = "bagmicro",
     dfr = "Masque ou montre les boutons de sacs et de menus du jeu.",
     den = "Hides or shows the game's bag and menu buttons." }
Add{ key = "cursorRing", ch = "interface", icon = "Spell_Nature_Polymorph",
     fr = "Anneau du curseur", en = "Cursor ring", page = "general",
     dfr = "Un anneau autour de la souris, avec le temps de recharge global.",
     den = "A ring around the mouse, with the global cooldown." }
Add{ key = "frameAnchors", ch = "interface", icon = "Spell_Arcane_Blink",
     fr = "Ancres des fenêtres", en = "Window anchors", page = "general",
     dfr = "Replace les fenêtres de Blizzard où tu veux.",
     den = "Puts Blizzard's windows where you want them." }
Add{ key = "afkDisplay", ch = "interface", icon = "Spell_Nature_Sleep",
     fr = "Écran d'absence", en = "AFK screen", page = "automations",
     dfr = "Un bel écran quand tu es absent.",
     den = "A nice screen while you are away." }

-- COMFORT ------------------------------------------------------------
Add{ key = "autoQuest", ch = "comfort", icon = "INV_Misc_Note_01",
     fr = "Quêtes automatiques", en = "Auto quests", page = "autoquest",
     dfr = "Accepte et rend les quêtes pour toi (Maj pour suspendre).",
     den = "Accepts and turns in quests for you (Shift to pause)." }
Add{ key = "adventureTweaks", ch = "comfort", icon = "INV_Misc_Bandage_15", essential = true,
     fr = "Confort d'aventure", en = "Adventure comfort", page = "adventuretweaks",
     dfr = "Résurrections acceptées, erreurs rouges masquées, Tout apprendre.",
     den = "Resurrections accepted, red errors hidden, Train all." }
Add{ key = "cameraFx", ch = "comfort", icon = "Spell_Holy_MindVision",
     fr = "Caméra et effets", en = "Camera and effects", page = "adventuretweaks",
     dfr = "Zoom maximal, sans flou d'ivresse ni effet de mort.",
     den = "Max zoom, no drunk blur and no death effect." }
Add{ key = "fastLoot", ch = "comfort", icon = "INV_Misc_Coin_02", essential = true,
     fr = "Butin rapide", en = "Fast loot", page = "automations",
     dfr = "Ramasse tout le butin en un instant.",
     den = "Picks up all the loot in an instant." }
Add{ key = "autoAcceptInvite", ch = "comfort", icon = "Spell_Holy_DivineIntervention",
     fr = "Invitations", en = "Invites", page = "automations",
     dfr = "Accepte les invitations de tes amis et de ta guilde.",
     den = "Accepts invites from your friends and guild." }
Add{ key = "autoSummon", ch = "comfort", icon = "Spell_Arcane_Blink",
     fr = "Invocations", en = "Summons", page = "automations",
     dfr = "Accepte les invocations de ton groupe.",
     den = "Accepts summons from your group." }
Add{ key = "autoSkipRole", ch = "comfort", icon = "Ability_Rogue_Disguise",
     fr = "Choix du rôle", en = "Role check", page = "automations",
     dfr = "Confirme ton rôle tout seul.",
     den = "Confirms your role on its own." }
Add{ key = "autoFillDelete", ch = "comfort", icon = "INV_Misc_Bone_HumanSkull_01",
     fr = "Suppression rapide", en = "Quick delete", page = "automations",
     dfr = "Écrit « SUPPRIMER » pour toi quand tu détruis un objet.",
     den = "Types \"DELETE\" for you when you destroy an item." }
Add{ key = "cinematicSkip", ch = "comfort", essential = true, icon = "Spell_Magic_LesserInvisibilty",
     fr = "Cinématiques", en = "Cinematics", page = "cinematic",
     dfr = "Passe les cinématiques déjà vues.",
     den = "Skips the cinematics you have already seen." }
Add{ key = "hideTalkingHead", ch = "comfort", icon = "Spell_Holy_Silence",
     fr = "Têtes parlantes", en = "Talking heads", page = "automations",
     dfr = "Masque la fenêtre des personnages qui parlent.",
     den = "Hides the talking character window." }
Add{ key = "hideCastBar", ch = "comfort", icon = "Spell_Nature_Lightning",
     fr = "Barre de sort du jeu", en = "Game cast bar", page = "automations",
     dfr = "Masque la barre d'incantation de Blizzard.",
     den = "Hides Blizzard's cast bar." }
Add{ key = "hideStatusBar2", ch = "comfort", icon = "INV_Misc_Ribbon_01",
     fr = "Barres d'état du jeu", en = "Game status bars", page = "automations",
     dfr = "Masque les barres d'XP et de réputation de Blizzard.",
     den = "Hides Blizzard's XP and reputation bars." }
Add{ key = "triage", ch = "comfort", icon = "INV_Misc_Bag_10",
     fr = "Tri du butin", en = "Loot triage", page = "adventuretweaks",
     dfr = "Ce qu'il faut garder, vendre ou jeter, en un coup d'œil.",
     den = "What to keep, sell or drop, at a glance." }

-- TRADE --------------------------------------------------------------
Add{ key = "autoVendorRepair", ch = "trade", icon = "INV_Misc_Coin_01", essential = true,
     fr = "Vente et réparation", en = "Sell and repair", page = "merchant",
     dfr = "Vend les objets gris et répare chez le marchand.",
     den = "Sells grey items and repairs at the merchant." }
Add{ key = "merchantTools", ch = "trade", essential = true, icon = "INV_Misc_Coin_02",
     fr = "Outils du marchand", en = "Merchant tools", page = "merchant",
     dfr = "Objets déjà connus signalés, pages du marchand agrandies.",
     den = "Known items marked, larger merchant pages." }
Add{ key = "restock", ch = "trade", icon = "INV_Misc_Bag_08",
     fr = "Réassort", en = "Restock", page = "restock",
     dfr = "Rachète tes consommables chez le marchand.",
     den = "Buys back your consumables at the merchant." }
Add{ key = "mailSkin", ch = "trade", icon = "INV_Letter_15",
     fr = "Courrier", en = "Mail", page = "mail",
     dfr = "Boîte aux lettres claire, rerolls et envoi rapide.",
     den = "A clear mailbox, alts and quick sending." }
Add{ key = "lootRoll", ch = "trade", essential = true, icon = "INV_Misc_Gift_01",
     fr = "Tirages de butin", en = "Loot rolls", page = "lootroll", locate = "TomoMod_LootRollAnchor",
     dfr = "Les jets de butin, avec la flèche d'amélioration.",
     den = "Loot rolls, with the upgrade arrow." }
Add{ key = "questReward", ch = "trade", essential = true, icon = "INV_Misc_Coin_01",
     fr = "Récompenses de quête", en = "Quest rewards", page = "gathertips",
     dfr = "Signale la récompense qui vaut le plus d'or.",
     den = "Marks the reward worth the most gold." }
Add{ key = "altItems", ch = "trade", icon = "INV_Misc_Bag_10",
     fr = "Rerolls", en = "Alts", page = "alts",
     dfr = "Ce que tes autres personnages possèdent, dans l'infobulle.",
     den = "What your other characters own, in the tooltip." }
Add{ key = "auctionScan", ch = "trade", icon = "INV_Misc_Coin_02",
     fr = "Hôtel des ventes", en = "Auction house", page = "auction",
     dfr = "Scanner, prix dans les infobulles, achat des composants, vente rapide.",
     den = "Scanner, prices in tooltips, reagent shopping, quick selling." }

-- TOOLS (links) ------------------------------------------------------
Add{ key = "editmode", ch = "tools", icon = "Spell_Arcane_Blink", link = "editmode",
     fr = "Mode édition", en = "Edit mode",
     dfr = "Déplace et aligne chaque élément à la souris.",
     den = "Move and align every element with the mouse." }
Add{ key = "profiles", ch = "tools", icon = "INV_Misc_Book_11", link = "profiles",
     fr = "Profils", en = "Profiles", page = "profiles",
     dfr = "Sauvegarder, copier, partager, par spécialisation.",
     den = "Save, copy, share, per specialisation." }
Add{ key = "setup", ch = "tools", icon = "Spell_Fire_Fire", link = "setup",
     fr = "Feu de camp (installation)", en = "Campfire (setup)",
     dfr = "Relance l'installation : complète, découverte ou à la carte.",
     den = "Run the setup again: full, discovery or custom." }
Add{ key = "prefs", ch = "tools", icon = "INV_Misc_PocketWatch_01", link = "prefs", page = "prefs",
     fr = "Préférences", en = "Preferences",
     dfr = "Animations, côté et taille du Grimoire, commandes.",
     den = "Animations, side and size of the Grimoire, commands." }
Add{ key = "diagnostics", ch = "tools", icon = "INV_Misc_EngGizmos_01",
     fr = "Diagnostics", en = "Diagnostics", page = "diagnostics",
     dfr = "Rapports d'erreurs à partager sur Discord.",
     den = "Error reports to share on Discord." }
Add{ key = "addonDetect", ch = "tools", icon = "INV_Misc_Spyglass_02",
     fr = "Addons en conflit", en = "Conflicting addons", page = "diagnostics",
     dfr = "Repère les addons qui font la même chose que TMF.",
     den = "Spots addons that do the same thing as TMF." }
Add{ key = "graphics", ch = "tools", icon = "INV_Misc_Gear_01", link = "graphics", page = "graphics",
     fr = "Graphismes", en = "Graphics",
     dfr = "Réglages graphiques avancés du jeu (CVars).",
     den = "Advanced game graphics settings (CVars)." }
Add{ key = "changelog", ch = "tools", icon = "INV_Scroll_02", link = "changelog", page = "changelog",
     fr = "Nouveautés", en = "What's new",
     dfr = "Ce qui a changé dans chaque version.",
     den = "What changed in each version." }

Hub.ENTRIES = E
Hub.BY_KEY = {}
for i, e in ipairs(E) do e.order = i; Hub.BY_KEY[e.key] = e end

-- ---------------------------------------------------------------------
-- READING
-- ---------------------------------------------------------------------
local function R() return _G.TomoMod_Registry end

local function GetPath(path)
    local reg = R()
    if reg and reg.GetPath then return reg.GetPath(TomoModForeverDB, path) end
    local node = TomoModForeverDB
    for seg in string.gmatch(path, "[^%.]+") do
        if type(node) ~= "table" then return nil end
        node = node[seg]
    end
    return node
end

local function SetPath(path, value)
    local reg = R()
    if reg and reg.SetPath then return reg.SetPath(TomoModForeverDB, path, value) end
end

function Hub.Name(e) return T(e.fr, e.en) end
function Hub.Desc(e) return T(e.dfr or "", e.den or "") end
function Hub.Icon(e) return ICON .. (e.icon or "INV_Misc_QuestionMark") end
function Hub.ChapterName(c) return T(c.fr, c.en) end

function Hub.IsSwitch(e)
    return e and not e.link and (e.path ~= nil or (R() and R().Get(e.key) and R().Get(e.key).toggleModel ~= "passive")) and true or false
end

--- The client can run it (Forever blocks a few retail modules).
function Hub.IsAvailable(e)
    if not e then return false end
    if e.link or e.path then return true end
    local reg = R()
    if not (reg and reg.Get and reg.Get(e.key)) then return false end
    return reg.IsAvailable(e.key) and true or false
end

function Hub.IsOn(e)
    if type(e) == "string" then e = Hub.BY_KEY[e] end
    if not e or e.link or not TomoModForeverDB then return false end
    if e.path then
        local v = GetPath(e.path)
        if v == nil then return e.def and true or false end
        return v and true or false
    end
    local reg = R()
    return (reg and reg.IsEnabled(e.key)) and true or false
end

--- The entries of a chapter the client can run, in order.
function Hub.List(chapter)
    local out = {}
    for _, e in ipairs(E) do
        if (not chapter or e.ch == chapter) and Hub.IsAvailable(e) then out[#out + 1] = e end
    end
    return out
end

--- on, total switches of a chapter (all chapters when nil).
function Hub.Count(chapter)
    local on, total = 0, 0
    for _, e in ipairs(Hub.List(chapter)) do
        if Hub.IsSwitch(e) then
            total = total + 1
            if Hub.IsOn(e) then on = on + 1 end
        end
    end
    return on, total
end

-- ---------------------------------------------------------------------
-- WRITING
-- ---------------------------------------------------------------------
-- Live switch (the Grimoire): through the lifecycle for registered
-- modules. Returns a small report { needsReload, deferred, unavailable }.
function Hub.Set(e, value)
    if type(e) == "string" then e = Hub.BY_KEY[e] end
    if not Hub.IsSwitch(e) then return {} end
    value = value and true or false
    local LC = _G.TomoMod_Lifecycle
    if e.path then
        local before = Hub.IsOn(e)
        SetPath(e.path, value)
        local rep = {}
        if e.reload and before ~= value then
            rep.needsReload = true
            if LC and LC.RequestReload then LC.RequestReload("hub:" .. e.key) end
        end
        TMF.Fire("HUB_CHANGED", e.key, value)
        return rep
    end
    local rep = (LC and LC.SetEnabled) and LC.SetEnabled(e.key, value) or {}
    TMF.Fire("HUB_CHANGED", e.key, value)
    return rep
end

-- Quiet write, no apply (the Campfire writes everything, then reloads).
local function Write(e, value)
    if not Hub.IsSwitch(e) then return end
    if e.path then SetPath(e.path, value and true or false) return end
    local reg = R()
    if reg and reg.SetEnabled and (not value or reg.IsAvailable(e.key)) then
        reg.SetEnabled(e.key, value and true or false)
    end
end
Hub.Write = Write

-- ---------------------------------------------------------------------
-- SETUPS
-- ---------------------------------------------------------------------
-- The choices of the Discovery path: the few elements a new player
-- should decide on, each with what it means in plain words.
Hub.DISCOVER_CHOICES = {
    { key = "unitFrames", default = true,
      qfr = "Remplacer les cadres du jeu par le HUD Forever ?", qen = "Replace the game's frames with the Forever HUD?",
      yfr = "Oui, le HUD Forever", yen = "Yes, the Forever HUD", nfr = "Non, ceux de Blizzard", nen = "No, Blizzard's" },
    { key = "chatV4", default = true,
      qfr = "Utiliser la discussion de TMF ?", qen = "Use TMF's chat?",
      yfr = "Oui, la discussion TMF", yen = "Yes, TMF's chat", nfr = "Non, celle du jeu", nen = "No, the game's" },
    { key = "bagSkin", default = true,
      qfr = "Rassembler tes sacs en un seul ?", qen = "Gather your bags into one?",
      yfr = "Oui, un seul sac trié", yen = "Yes, one sorted bag", nfr = "Non, les sacs du jeu", nen = "No, the game's bags" },
    { key = "objectiveTracker", default = true,
      qfr = "Utiliser le suivi des quêtes de TMF ?", qen = "Use TMF's quest tracker?",
      yfr = "Oui, rangé par zone", yen = "Yes, sorted by zone", nfr = "Non (Questie ou le jeu)", nen = "No (Questie or the game)" },
    { key = "autoQuest", default = false,
      qfr = "Accepter et rendre les quêtes automatiquement ?", qen = "Accept and turn in quests automatically?",
      yfr = "Oui, gagne du temps", yen = "Yes, save time", nfr = "Non, je lis les quêtes", nen = "No, I read the quests" },
}

--- Writes a whole setup. choices[key] = true/false for "discover" and
--- "custom" (custom: every switch, missing ones off).
function Hub.ApplySetup(kind, choices)
    if not TomoModForeverDB then return end
    choices = choices or {}
    local LC = _G.TomoMod_Lifecycle
    if LC and LC.BeginBatch then LC.BeginBatch() end
    for _, e in ipairs(E) do
        if Hub.IsSwitch(e) and Hub.IsAvailable(e) then
            local v
            if kind == "full" then
                v = true
            elseif kind == "discover" then
                if choices[e.key] ~= nil then v = choices[e.key] else v = e.essential and true or false end
            else
                v = choices[e.key] and true or false
            end
            pcall(Write, e, v)
        end
    end
    if LC and LC.EndBatch then LC.EndBatch() end
    TMF.Fire("HUB_CHANGED")
end

--- The switches as they are now (the Campfire's custom path starts here).
function Hub.Snapshot()
    local s = {}
    for _, e in ipairs(E) do
        if Hub.IsSwitch(e) and Hub.IsAvailable(e) then s[e.key] = Hub.IsOn(e) end
    end
    return s
end
