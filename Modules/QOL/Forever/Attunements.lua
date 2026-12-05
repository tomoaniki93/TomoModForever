-- =====================================================================
-- Modules/QOL/Forever/Attunements.lua -- keys and attunements (2.0.1)
--
-- The keys and attunements of WoW: Forever, step by step, for the codex's
-- Keys tab (DungeonCodex.lua draws it, this file only knows the data and
-- where the player stands).
--
-- Each entry: the instance it opens, the key item, whether every player
-- needs their own (Onyxia's amulet) or one holder opens for the group, and
-- its steps, per faction when the chains differ. A step is
--   { q = questID }            a quest (titles and positions come from the
--   { q = { id, id, id } }     client and DungeonQuestPlaces.lua); any one
--                              of several (the faction's three heralds)
--   { item = itemID, ... }     an item that drops (the Scarlet Key...),
--                              done once it is in your bags, bank or keyring
--   { text = { fr, en } }      a step the game cannot check (loot a seal,
--                              kill a boss); done once a later step is
-- A quest step that DungeonQuestPlaces.lua does not know carries its own
-- `place` in the same shape ({ t, l, s = { map, x, y, NPC }, e = ... }).
-- Quest chains are those of foreverchanges.pro and Wowhead Forever (Nov /
-- Dec 2026), the same sources as the codex's quests: the quest IDs are
-- the ones DungeonQuestPlaces.lua already carries. Item IDs: Wowhead.
--
-- State of a step: "done", "log" (in the quest log), "next" (the first
-- one left to do) or "later". Owning the key marks every step done.
-- =====================================================================

TomoMod_Attunements = TomoMod_Attunements or {}
local A = TomoMod_Attunements

-- ---------------------------------------------------------------------
-- Data
-- ---------------------------------------------------------------------
-- key: our own id; dungeon: codex key (DungeonCodexData.lua) for the
-- "See the dungeon" button and the entrance waypoint; item: the key;
-- each: every player needs their own; min / max: levels of the chain
-- (the plate in the codex list); needs: other entries the chain goes
-- through; note: one line under the steps, {key} is replaced by the key's
-- name in the client's language.
A.LIST = {
    {
        key = "ony", dungeon = "ony", item = 16309, each = true, min = 54, max = 60,
        fr = "Repaire d'Onyxia", en = "Onyxia's Lair",
        needs = { "ubrs" },
        note = { fr = "Chaque raider a besoin de sa propre amulette dans ses sacs. La chaîne passe par le Pic Rochenoire (inférieur et supérieur) et finit par le général Drakkisath.",
                 en = "Every raider needs their own amulet in their bags. The chain goes through Blackrock Spire (lower and upper) and ends with General Drakkisath." },
        steps = {
            A = {
                { q = 4182 }, { q = 4183 }, { q = 4184 }, { q = 4185 }, { q = 4186 }, { q = 4223 }, { q = 4224 },
                { q = 4241 }, { q = 4242 }, { q = 4264 }, { q = 4282 },
                { q = 4322, tip = { fr = "Il faut la clé des cellules (Grande interrogatrice Gerstahn, Profondeurs de Rochenoire) : voir l'entrée Rochenoire : cellules de la prison.",
                                    en = "Needs the cell key (High Interrogator Gerstahn, Blackrock Depths): see the Blackrock Depths: prison cells entry." } },
                { q = 6402 }, { q = 6403 }, { q = 6501 }, { q = 6502 },
            },
            H = {
                { q = 4903 }, { q = 4941 }, { q = 4974 }, { q = 6566 }, { q = 6567 }, { q = 6568 }, { q = 6569 },
                { q = 6570 }, { q = 6582 }, { q = 6583 }, { q = 6584 }, { q = 6585 }, { q = 6601 }, { q = 6602 },
            },
        },
    },
    {
        key = "ubrs", dungeon = "ubrs", item = 12344, each = false, min = 55, max = 60,
        fr = "Pic Rochenoire supérieur", en = "Upper Blackrock Spire",
        note = { fr = "{key} ouvre la porte entre le Pic inférieur et le Pic supérieur : un seul porteur suffit pour le groupe.",
                 en = "{key} opens the door between Lower and Upper Blackrock Spire: one holder is enough for the group." },
        steps = {
            { text = { fr = "Ramasse le sceau sans ornement sur les monstres du Pic inférieur (il commence la chaîne auprès de Vaelan).",
                       en = "Loot the unadorned seal from the monsters of Lower Blackrock Spire (it starts the chain with Vaelan)." }, dungeon = "lbrs" },
            { q = 4742, tip = { fr = "Les trois gemmes : généralissime Omokk, maître de guerre Voone et seigneur Wyrmthalak (Pic inférieur).",
                                en = "The three gemstones: Highlord Omokk, War Master Voone and Overlord Wyrmthalak (Lower Spire)." } },
            { q = 4743, tip = { fr = "Forge le sceau sur le dragon noir que la quête désigne, au marécage d'Âprefange.",
                                en = "Forge the seal on Emberstrife, in the Wyrmbog (Dustwallow Marsh)." } },
        },
    },
    {
        key = "scholo", dungeon = "scholo", item = 13704, each = false, min = 55, max = 60,
        fr = "Scholomance", en = "Scholomance",
        note = { fr = "{key} ouvre la grille de la Scholomance : un seul porteur suffit. Un voleur (crochetage) ou une charge de sapeur peuvent aussi l'ouvrir.",
                 en = "{key} opens the gate of Scholomance: one holder is enough. A rogue (lockpicking) or a seaforium charge can open it too." },
        steps = {
            A = {
                { q = { 5066, 5090, 5091 } }, { q = 5092 }, { q = 5097 }, { q = 5533 }, { q = 5537 },
                { q = 5538, tip = { fr = "Demande 15 pièces d'or et 2 barres de thorium.", en = "Costs 15 gold and 2 Thorium Bars." } },
                { q = 5801 }, { q = 5803 },
                { q = 5505, place = { t = "The Key to Scholomance", l = 60, s = { 1422, 42.7, 83.8, "Alchemist Arbington" },
                                      e = { 1422, 42.7, 83.8, "Alchemist Arbington" } } },
            },
            H = {
                { q = { 5093, 5094, 5095 } }, { q = 5096 }, { q = 5098 }, { q = 838 }, { q = 964 },
                { q = 5514, tip = { fr = "Demande 15 pièces d'or et 2 barres de thorium.", en = "Costs 15 gold and 2 Thorium Bars." } },
                { q = 5802 }, { q = 5804 },
                { q = 5511, place = { t = "The Key to Scholomance", l = 60, s = { 1420, 83.3, 69.2, "Apothecary Dithers" },
                                      e = { 1420, 83.3, 69.2, "Apothecary Dithers" } } },
            },
        },
    },
    {
        key = "dal", dungeon = "dal", item = 277507, each = false, min = 30, max = 35,
        fr = "Cité de Dalaran", en = "City of Dalaran",
        note = { fr = "{key} est donnée en acceptant Heart of Disruption : garde la quête dans ton journal jusqu'à être entré. Un seul porteur ouvre pour le groupe.",
                 en = "{key} comes with accepting Heart of Disruption: keep the quest in your log until you are inside. One holder opens it for the group." },
        steps = {
            A = { { q = 92432 }, { q = 92458, key = true } },
            H = {
                { q = 544, place = { t = "Prison Break In", l = 30, s = { 1424, 61.6, 20.7, "Magus Wordeen Voidglare" },
                                     e = { 1424, 61.6, 20.7, "Magus Wordeen Voidglare" } } },
                { q = 93680, place = { t = "Key to the City", l = 30, s = { 1424, 61.6, 20.7, "Magus Wordeen Voidglare" },
                                       e = { 1424, 61.6, 20.7, "Magus Wordeen Voidglare" } },
                  tip = { fr = "Le Coffre du gardien est à l'étage du camp d'internement de Lordamere : la clé crasseuse n'est pas encore la clé des égouts.",
                          en = "The Warden's Footlocker is upstairs in the Lordamere Internment Camp: the Grimy Key is not the sewer key yet." } },
                { q = 545, place = { t = "Dalaran Patrols", l = 30, s = { 1424, 61.6, 20.7, "Magus Wordeen Voidglare" },
                                     e = { 1424, 61.6, 20.7, "Magus Wordeen Voidglare" } } },
                { q = 92434 }, { q = 96984, key = true },
            },
        },
    },
    {
        key = "mc", dungeon = "mc", each = true, min = 55, max = 60,
        fr = "Cœur du Magma", en = "Molten Core",
        note = { fr = "Pas obligatoire pour entrer : l'harmonisation permet de passer directement par Lothos Riftwaker, au lieu de traverser les Profondeurs de Rochenoire.",
                 en = "Not required to enter: the attunement lets you go straight in through Lothos Riftwaker instead of crossing Blackrock Depths." },
        steps = {
            { q = 7848, tip = { fr = "Touche le Fragment du Cœur, à côté du portail du Cœur du Magma au fond des Profondeurs de Rochenoire.",
                                en = "Touch the Core Fragment next to the Molten Core portal at the end of Blackrock Depths." } },
        },
    },
    {
        key = "brdforge", dungeon = "brd", item = 11000, each = false, min = 48, max = 60,
        fr = "Rochenoire : portes de l'Ombreforge", en = "Blackrock Depths: Shadowforge doors",
        note = { fr = "{key} ouvre les portes de l'Ombreforge et évite le quartier carcéral.",
                 en = "{key} opens the Shadowforge doors and skips the Detention Block." },
        steps = {
            { q = 3801 },
            { q = 3802, tip = { fr = "Tue Fineous Sombrevire pour récupérer le marteau, puis pose-le sur la statue de Franclorn Forgewright.",
                                en = "Kill Fineous Darkvire for Ironfel, then place it on Franclorn's statue at the Shrine of Thaurissan." } },
        },
    },
    {
        key = "brdcell", dungeon = "brd", item = 11140, each = false, min = 52, max = 60,
        fr = "Rochenoire : cellules de la prison", en = "Blackrock Depths: prison cells",
        note = { fr = "{key} ouvre les cellules du quartier carcéral (chaîne de la princesse, étape Windsor de l'harmonisation d'Onyxia de l'Alliance). Un voleur peut crocheter les portes.",
                 en = "{key} opens the Detention Block cells (princess chain, Windsor step of the Alliance Onyxia attunement). A rogue can pick the locks." },
        steps = {
            { item = 11140, dungeon = "brd", from = { fr = "Butin de la Grande interrogatrice Gerstahn (environ une fois sur deux).",
                                                       en = "Drops from High Interrogator Gerstahn (about half the time)." } },
        },
    },
    {
        key = "smkey", dungeon = "smlib", item = 7146, each = true, min = 33, max = 45,
        fr = "Monastère : Armurerie et Cathédrale", en = "Scarlet Monastery: Armory and Cathedral",
        note = { fr = "{key} ouvre l'Armurerie et la Cathédrale. Chaque joueur peut en ramasser une dans le coffre.",
                 en = "{key} opens the Armory and the Cathedral. Every player can loot one from the chest." },
        steps = {
            { item = 7146, dungeon = "smlib", from = { fr = "Coffre-fort de Doan, après l'arcaniste Doan au fond de la Bibliothèque.",
                                                        en = "Doan's Strongbox, after Arcanist Doan at the end of the Library." } },
        },
    },
    {
        key = "dmkey", dungeon = "dme", item = 18249, each = false, min = 55, max = 60,
        fr = "Hache-Tripes : Ouest et Nord", en = "Dire Maul: West and North",
        note = { fr = "{key} ouvre les ailes Ouest et Nord de Hache-Tripes.",
                 en = "{key} opens the West and North wings of Dire Maul." },
        steps = {
            { item = 18249, dungeon = "dme", from = { fr = "Pusillin, le diablotin de l'aile Est : parle-lui jusqu'à ce qu'il se batte.",
                                                       en = "Pusillin, the imp of the East wing: talk to him until he fights." } },
        },
    },
    {
        key = "gnomer", dungeon = "gnomer", item = 6893, each = false, min = 29, max = 38,
        fr = "Gnomeregan : porte de l'atelier", en = "Gnomeregan: workshop door",
        note = { fr = "{key} ouvre la porte de derrière des laboratoires d'ingénierie.",
                 en = "{key} opens the back door of the Engineering Labs." },
        steps = {
            { item = 6893, dungeon = "gnomer", from = { fr = "Électrocuteur 6000, dans la Baie de lancement.",
                                                         en = "Electrocutioner 6000, in the Launch Bay." } },
        },
    },
    {
        key = "strat", dungeon = "stratud", item = 12382, each = false, min = 58, max = 60,
        fr = "Stratholme : porte de service", en = "Stratholme: Service Gate",
        note = { fr = "{key} ouvre l'entrée de service de Stratholme.",
                 en = "{key} opens the service entrance of Stratholme." },
        steps = {
            { item = 12382, dungeon = "stratlive", from = { fr = "Magistrat Barthilas, côté Porte principale.",
                                                             en = "Magistrate Barthilas, on the Main Gate side." } },
        },
    },
}

A.byKey = {}
for _, a in ipairs(A.LIST) do A.byKey[a.key] = a end

-- ---------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------
local function Secret(v) return issecretvalue and issecretvalue(v) end

local function QuestDone(id)
    return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false
end

local function QuestInLog(id)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id) then return true end
    return C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) or false
end

--- How many of `itemID` you carry, bank and keyring included.
function A.Owned(itemID)
    if not itemID then return false end
    local n
    if C_Item and C_Item.GetItemCount then
        local ok, v = pcall(C_Item.GetItemCount, itemID, true)
        n = ok and v or nil
    end
    if n == nil and GetItemCount then
        local ok, v = pcall(GetItemCount, itemID, true)
        n = ok and v or nil
    end
    return (type(n) == "number" and not Secret(n) and n > 0) and true or false
end

local function Faction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Horde" and "H" or "A"
end
A.Faction = Faction

--- The steps of `a` for faction `fac` (the player's by default).
function A.Steps(a, fac)
    local s = a and a.steps
    if not s then return {} end
    if s.A or s.H then return s[fac or Faction()] or {} end
    return s
end

local function Ids(step)
    if type(step.q) == "table" then return step.q end
    return { step.q }
end

-- Raw state of one step, before "next" is decided.
local function StepState(step)
    if step.q then
        local log = false
        for _, id in ipairs(Ids(step)) do
            if QuestDone(id) then return "done" end
            if QuestInLog(id) then log = true end
        end
        return log and "log" or "todo"
    end
    if step.item then return A.Owned(step.item) and "done" or "todo" end
    return "todo"   -- text: settled from the steps after it
end

--- Where the player stands on `a`. Returns a table:
---   steps = { { step = <data>, state = "done"|"log"|"next"|"later", n = index }, ... }
---   done, total = steps done and their count
---   owned = the key is in your bags; complete = nothing left to do
---   nextIndex = the step to do now (nil when complete)
function A.Progress(a, fac)
    local data = A.Steps(a, fac)
    local out = { steps = {}, done = 0, total = #data }
    out.owned = a.item and A.Owned(a.item) or false
    local states = {}
    for i, step in ipairs(data) do states[i] = out.owned and "done" or StepState(step) end
    -- A step the game cannot check (text), or a quest the client lost
    -- track of, counts as done once anything after it is done or in the log.
    local reached = false
    for i = #data, 1, -1 do
        if states[i] == "done" or states[i] == "log" then
            reached = true
        elseif reached then
            states[i] = "done"
        end
    end
    for i, step in ipairs(data) do
        local st = states[i]
        if st == "todo" then
            if not out.nextIndex then
                out.nextIndex = i
                st = "next"
            else
                st = "later"
            end
        elseif st == "log" and not out.nextIndex then
            out.nextIndex = i
        end
        if st == "done" then out.done = out.done + 1 end
        out.steps[i] = { step = step, state = st, n = i }
    end
    -- An entry without a key item (Molten Core) is complete with its last step.
    out.complete = out.owned or (out.total > 0 and out.done == out.total)
    if out.complete then out.nextIndex = nil end
    return out
end

--- "3/16", "Key" or "-" for the codex list, and the colour state:
--- "complete", "started" or "none".
function A.Summary(a, fac)
    local p = A.Progress(a, fac)
    if p.complete then return p, "complete" end
    if p.done > 0 or p.nextIndex and p.steps[p.nextIndex].state == "log" then return p, "started" end
    return p, "none"
end

--- Item name in the client's language, English fallback from the data.
function A.ItemName(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemNameByID then
        local ok, n = pcall(C_Item.GetItemNameByID, itemID)
        if ok and type(n) == "string" and n ~= "" and not Secret(n) then return n end
    end
    if C_Item and C_Item.GetItemInfo then
        local ok, n = pcall(C_Item.GetItemInfo, itemID)
        if ok and type(n) == "string" and n ~= "" and not Secret(n) then return n end
    end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
    return nil
end

--- Quest IDs of a step (one, or the faction's alternatives).
A.StepIds = Ids
A.QuestDone = QuestDone
A.QuestInLog = QuestInLog

--- /tmf keys: one line per entry, for checking the data in game.
function A.Report()
    local fac = Faction()
    local IS_FR = GetLocale and GetLocale() == "frFR"
    for _, a in ipairs(A.LIST) do
        local p, kind = A.Summary(a, fac)
        local col = (kind == "complete" and "|cff8cd966") or (kind == "started" and "|cffffd100") or "|cffa89e8a"
        print(string.format("%s%s|r  %d/%d%s", col, IS_FR and a.fr or a.en, p.done, p.total,
            p.owned and (IS_FR and "  (clé en poche)" or "  (key owned)") or ""))
    end
end
