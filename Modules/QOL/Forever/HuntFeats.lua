-- =====================================================================
-- Modules/QOL/Forever/HuntFeats.lua -- hunting ranks and feats (2.0.1)
--
-- Goes with the bestiary (Bestiary.lua), like achievements on retail:
--
--   * Hunting rank: twelve ranks earned for life by each character with
--     its total of monsters killed, from Novice hunter (250) to Eternal
--     hunter (100,000). Shown with an emblem (number and colour of the
--     tier), in the feats window, in your tooltip and, for the players who
--     run TMF and share it, in theirs.
--   * Feats, by section: General (species, zones, species ranks), By type
--     (beasts, humanoids, undead, demons, dragonkin, elementals, giants,
--     mechanicals; five tiers each), Elites and rares, Dungeons. Each one
--     gives points; done ones keep their date.
--   * A notification (Toasts.lua) for a feat or a rank, a chat line when
--     the notifications are off. The first look after the update stamps
--     what the bestiary already earns, silently, in one chat line.
--
-- Everything is computed from the bestiary record of the character played
-- (TomoModForeverAltsDB.bestiary[character], see Bestiary.lua): only the
-- dates of the feats and the rank are added to it (feats, featsInit,
-- huntRank). Each character earns its own, as for the species ranks.
--
-- Sharing (option): the rank goes out on the addon channel TMFH to your
-- guild and group ("R|rank|1" at login asks the others for theirs, they
-- answer once). Nothing else is sent. A name, a number: nothing secret.
--
-- Window: /codex hautsfaits, /tmf hautsfaits, or the button of the
-- codex's Bestiary tab. Ideas from Overlord's ranks and retail's
-- achievements; the code, texts and art are TMF's own.
-- =====================================================================

TomoMod_HuntFeats = TomoMod_HuntFeats or {}
local HF = TomoMod_HuntFeats

local FONT      = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local FONT_BOLD = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local SOLID     = "Interface\\Buttons\\WHITE8X8"
local TEX       = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Codex\\"
local PREFIX    = "|cffffd100TomoModForever|r "
local MSG       = "TMFH"
local ICON      = "Interface\\Icons\\Ability_Tracking"

local BRONZE = { 0.620, 0.420, 0.210 }
local GOLD   = { 0.788, 0.635, 0.322 }
local YELLOW = { 1.000, 0.820, 0.000 }
local TEXT   = { 0.949, 0.922, 0.859 }
local DIM    = { 0.660, 0.620, 0.540 }
local GREEN  = { 0.450, 0.900, 0.400 }

local IS_FR = GetLocale() == "frFR"
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local function L(t) return t and (IS_FR and t.fr or t.en) end

local function Secret(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s == true
end
local function Plain(v) if v ~= nil and not Secret(v) then return v end return nil end

local function DB() return TomoModForeverDB and TomoModForeverDB.dungeonCodex end

-- 12500 -> "12 500" (fr) / "12,500".
local function Number(n)
    local s = tostring(math.floor(n or 0))
    local sep = IS_FR and " " or ","
    return (s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse():gsub("^" .. sep, ""))
end

--- Feats on: the bestiary counts and the feats are not turned off.
function HF.Enabled()
    local d, B = DB(), TomoMod_Bestiary
    return (d and d.huntFeats ~= false and B and B.Enabled and B.Enabled()) and true or false
end

-- ---------------------------------------------------------------------
-- Data
-- ---------------------------------------------------------------------
-- Hunting ranks, by total kills of the character. Tier colours of the
-- emblem: bronze, silver, gold, then the last three in epic tones.
HF.RANKS = {
    { n = 250,    fr = "Chasseur novice",            en = "Novice hunter",        c = { 0.62, 0.42, 0.21 } },
    { n = 1000,   fr = "Apprenti chasseur",          en = "Apprentice hunter",    c = { 0.70, 0.48, 0.25 } },
    { n = 2000,   fr = "Jeune chasseur",             en = "Young hunter",         c = { 0.78, 0.54, 0.28 } },
    { n = 3500,   fr = "Chasseur confirmé",          en = "Proven hunter",        c = { 0.62, 0.66, 0.70 } },
    { n = 5000,   fr = "Chasseur aguerri",           en = "Seasoned hunter",      c = { 0.72, 0.76, 0.80 } },
    { n = 7500,   fr = "Pisteur",                    en = "Pathfinder",           c = { 0.82, 0.86, 0.90 } },
    { n = 10000,  fr = "Veneur",                     en = "Huntsman",             c = { 0.79, 0.64, 0.32 } },
    { n = 15000,  fr = "Maître veneur",              en = "Master huntsman",      c = { 0.90, 0.74, 0.36 } },
    { n = 20000,  fr = "Grand veneur",               en = "Grand huntsman",       c = { 1.00, 0.82, 0.00 } },
    { n = 30000,  fr = "Fléau des terres sauvages",  en = "Scourge of the wilds", c = { 0.64, 0.21, 0.93 } },
    { n = 50000,  fr = "Légende de la traque",       en = "Legend of the hunt",   c = { 0.85, 0.35, 0.85 } },
    { n = 100000, fr = "Chasseur éternel",           en = "Eternal hunter",       c = { 1.00, 0.50, 0.00 } },
}

local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII" }

--- Rank reached with n kills: index (0 = none) and the rank.
function HF.RankFor(n)
    local idx = 0
    for i, r in ipairs(HF.RANKS) do if (n or 0) >= r.n then idx = i end end
    return idx, HF.RANKS[idx]
end

-- Creature types. id: the game's creature type ID (C_CreatureInfo), the
-- names: what UnitCreatureType answers in each client language, for when
-- the game cannot be asked.
HF.TYPES = {
    { key = "beast", id = 1, fr = "Bêtes", en = "Beasts", theme = { fr = "Chasseur de fauves", en = "Beast stalker" },
      icon = "Ability_Hunter_Pet_Wolf",
      names = { "Beast", "Bête", "Wildtier", "Bestia", "Fera" } },
    { key = "humanoid", id = 7, fr = "Humanoïdes", en = "Humanoids", theme = { fr = "Pourfendeur de bandits", en = "Bandit slayer" },
      icon = "INV_Misc_Head_Human_01",
      names = { "Humanoid", "Humanoïde", "Humanoide", "Umanoide" } },
    { key = "undead", id = 6, fr = "Morts-vivants", en = "Undead", theme = { fr = "Purificateur", en = "Purifier" },
      icon = "Spell_Shadow_RaiseDead",
      names = { "Undead", "Mort-vivant", "Untoter", "No-muerto", "Non morto", "Morto-vivo" } },
    { key = "demon", id = 3, fr = "Démons", en = "Demons", theme = { fr = "Chasseur de démons", en = "Demon hunter" },
      icon = "Spell_Shadow_SummonFelHunter",
      names = { "Demon", "Démon", "Dämon", "Demonio", "Demone", "Demônio" } },
    { key = "dragonkin", id = 2, fr = "Draconiens", en = "Dragonkin", theme = { fr = "Tueur de dragons", en = "Dragonslayer" },
      icon = "INV_Misc_Head_Dragon_01",
      names = { "Dragonkin", "Draconien", "Drachkin", "Dragón", "Dragoide", "Dracônico" } },
    { key = "elemental", id = 4, fr = "Élémentaires", en = "Elementals", theme = { fr = "Briseur d'éléments", en = "Elementbreaker" },
      icon = "Spell_Frost_SummonWaterElemental",
      names = { "Elemental", "Élémentaire", "Elementar", "Elementale" } },
    { key = "giant", id = 5, fr = "Géants", en = "Giants", theme = { fr = "Abatteur de géants", en = "Giantfeller" },
      icon = "Ability_Warrior_Rampage",
      names = { "Giant", "Géant", "Riese", "Gigante" } },
    { key = "mechanical", id = 9, fr = "Machines", en = "Mechanicals", theme = { fr = "Démonteur", en = "Scrapper" },
      icon = "INV_Gizmo_02",
      names = { "Mechanical", "Machine", "Mechanisch", "Mecánico", "Meccanico", "Mecânico" } },
}

local TYPE_TIERS = { { 100, 5 }, { 500, 10 }, { 1000, 10 }, { 2500, 25 }, { 5000, 25 } }

-- Sections of the window. "ranks" lists the hunting ranks, "recent" the
-- feats earned last; the others hold feats.
HF.SECTIONS = {
    { key = "ranks",   fr = "Rangs de chasse",     en = "Hunting ranks" },
    { key = "general", fr = "Général",             en = "General" },
    { key = "types",   fr = "Par type",            en = "By type" },
    { key = "elite",   fr = "Élites et raretés",   en = "Elites and rares" },
    { key = "dungeon", fr = "Donjons",             en = "Dungeons" },
    { key = "recent",  fr = "Derniers obtenus",    en = "Latest earned" },
}

-- Feats: id (saved, never renamed), section, stat read in Stats(), goal,
-- points, icon, name, and a description with %d for the goal.
HF.FEATS = {}
local function Feat(f) HF.FEATS[#HF.FEATS + 1] = f end

for _, g in ipairs({ { 25, 5, "I" }, { 100, 10, "II" }, { 250, 10, "III" }, { 500, 25, "IV" } }) do
    Feat({ id = "species_" .. g[1], section = "general", stat = "species", goal = g[1], points = g[2], icon = "INV_Misc_Book_09",
           name = { fr = "Naturaliste " .. g[3], en = "Naturalist " .. g[3] },
           desc = { fr = "Tuer %s espèces différentes.", en = "Kill %s different species." } })
end
for _, g in ipairs({ { 10, 5, "I" }, { 25, 10, "II" }, { 50, 25, "III" } }) do
    Feat({ id = "zones_" .. g[1], section = "general", stat = "zones", goal = g[1], points = g[2], icon = "INV_Misc_Map_01",
           name = { fr = "Grand voyageur " .. g[3], en = "Far traveller " .. g[3] },
           desc = { fr = "Chasser dans %s zones.", en = "Hunt in %s zones." } })
end
for _, g in ipairs({ { 10, 5 }, { 50, 10 }, { 150, 25 } }) do
    Feat({ id = "rank10_" .. g[1], section = "general", stat = "rank1", goal = g[1], points = g[2], icon = "Ability_Hunter_SniperShot",
           name = { fr = string.format("Tableau de chasse (%d)", g[1]), en = string.format("Game book (%d)", g[1]) },
           desc = { fr = "Atteindre le rang Chasseur (10 tués) sur %s espèces.", en = "Reach the Hunter rank (10 killed) on %s species." } })
end
for _, g in ipairs({ { 5, 10 }, { 25, 25 } }) do
    Feat({ id = "rank100_" .. g[1], section = "general", stat = "rank3", goal = g[1], points = g[2], icon = "Ability_Hunter_MarkedForDeath",
           name = { fr = string.format("Trophées de maître (%d)", g[1]), en = string.format("Master's trophies (%d)", g[1]) },
           desc = { fr = "Atteindre le rang Maître chasseur (100 tués) sur %s espèces.", en = "Reach the Master hunter rank (100 killed) on %s species." } })
end
for _, ty in ipairs(HF.TYPES) do
    for i, tier in ipairs(TYPE_TIERS) do
        Feat({ id = ty.key .. "_" .. tier[1], section = "types", stat = "type_" .. ty.key, goal = tier[1], points = tier[2],
               icon = ty.icon, type = ty,
               name = { fr = ty.theme.fr .. " " .. ROMAN[i], en = ty.theme.en .. " " .. ROMAN[i] },
               desc = { fr = "Tuer %s " .. ty.fr:lower() .. ".", en = "Kill %s " .. ty.en:lower() .. "." } })
    end
end
for _, g in ipairs({ { 50, 5, "I" }, { 250, 10, "II" }, { 1000, 25, "III" } }) do
    Feat({ id = "elites_" .. g[1], section = "elite", stat = "elites", goal = g[1], points = g[2], icon = "Ability_Warrior_BattleShout",
           name = { fr = "Briseur d'élites " .. g[3], en = "Elite breaker " .. g[3] },
           desc = { fr = "Tuer %s monstres élites.", en = "Kill %s elite monsters." } })
end
for _, g in ipairs({ { 1, 5, "Premier rare", "First rare" }, { 10, 10, "Chasseur de raretés I", "Rare hunter I" },
                     { 25, 25, "Chasseur de raretés II", "Rare hunter II" }, { 50, 25, "Chasseur de raretés III", "Rare hunter III" } }) do
    Feat({ id = "rares_" .. g[1], section = "elite", stat = "rares", goal = g[1], points = g[2], icon = "INV_Misc_Gem_Pearl_04",
           name = { fr = g[3], en = g[4] },
           desc = { fr = "Tuer %s monstre(s) rare(s) différent(s).", en = "Kill %s different rare monster(s)." } })
end
for _, g in ipairs({ { 10, 10, "I" }, { 50, 25, "II" }, { 100, 25, "III" } }) do
    Feat({ id = "bosses_" .. g[1], section = "dungeon", stat = "bosses", goal = g[1], points = g[2], icon = "Achievement_Boss_Onyxia",
           name = { fr = "Tueur de boss " .. g[3], en = "Boss slayer " .. g[3] },
           desc = { fr = "Vaincre %s boss différents.", en = "Defeat %s different bosses." } })
end
for _, g in ipairs({ { 500, 5, "I" }, { 2500, 10, "II" }, { 10000, 25, "III" } }) do
    Feat({ id = "instkills_" .. g[1], section = "dungeon", stat = "instKills", goal = g[1], points = g[2], icon = "INV_Misc_Key_14",
           name = { fr = "Nettoyeur de donjons " .. g[3], en = "Dungeon sweeper " .. g[3] },
           desc = { fr = "Tuer %s monstres en donjon ou en raid.", en = "Kill %s monsters in dungeons or raids." } })
end
for _, g in ipairs({ { 5, 5, "I" }, { 15, 10, "II" }, { 30, 25, "III" } }) do
    Feat({ id = "instances_" .. g[1], section = "dungeon", stat = "instances", goal = g[1], points = g[2], icon = "INV_Misc_Book_11",
           name = { fr = "Explorateur des profondeurs " .. g[3], en = "Delver " .. g[3] },
           desc = { fr = "Chasser dans %s donjons ou raids.", en = "Hunt in %s dungeons or raids." } })
end

HF.byId = {}
for _, f in ipairs(HF.FEATS) do HF.byId[f.id] = f end

-- Icons: a missing file shows the game's question mark; fall back to ours.
local iconCache = {}
local function IconPath(name)
    if not name then return ICON end
    local c = iconCache[name]
    if c then return c end
    local path = "Interface\\Icons\\" .. name
    if GetFileIDFromPath then
        local ok, id = pcall(GetFileIDFromPath, path)
        if not (ok and id) then path = ICON end
    end
    iconCache[name] = path
    return path
end

-- ---------------------------------------------------------------------
-- Creature types: localized name -> key
-- ---------------------------------------------------------------------
local typeKey
local function TypeKey(name)
    if not name then return nil end
    if not typeKey then
        typeKey = {}
        for _, ty in ipairs(HF.TYPES) do
            for _, n in ipairs(ty.names) do typeKey[n] = ty.key end
            if C_CreatureInfo and C_CreatureInfo.GetCreatureTypeInfo then
                local ok, info = pcall(C_CreatureInfo.GetCreatureTypeInfo, ty.id)
                local n = ok and type(info) == "table" and Plain(info.name)
                if type(n) == "string" and n ~= "" then typeKey[n] = ty.key end
            end
        end
    end
    return typeKey[name]
end

-- ---------------------------------------------------------------------
-- Stats of the character played
-- ---------------------------------------------------------------------
local function Record()
    local B = TomoMod_Bestiary
    if not (B and B.Store) then return nil end
    local ok, rec = pcall(B.Store)
    return ok and type(rec) == "table" and rec or nil
end

--- Numbers the feats are read on, from a bestiary record.
function HF.Stats(rec)
    rec = rec or Record()
    local s = { kills = 0, species = 0, zones = 0, rank1 = 0, rank3 = 0, elites = 0, rares = 0, bosses = 0,
                instKills = 0, instances = 0 }
    if not rec then return s end
    s.kills = tonumber(rec.total) or 0
    local B = TomoMod_Bestiary
    local r1 = B and B.RANKS and B.RANKS[1] and B.RANKS[1].n or 10
    local r3 = B and B.RANKS and B.RANKS[3] and B.RANKS[3].n or 100
    for name, m in pairs(rec.mobs or {}) do
        local n = tonumber(m.n) or 0
        s.species = s.species + 1
        if n >= r1 then s.rank1 = s.rank1 + 1 end
        if n >= r3 then s.rank3 = s.rank3 + 1 end
        if (B and B.IsBoss and B.IsBoss(name, m)) or m.boss or m.c == "worldboss" then
            s.bosses = s.bosses + 1
        elseif m.c == "rare" or m.c == "rareelite" then
            s.rares = s.rares + 1
        end
        if m.c == "elite" or m.c == "rareelite" then s.elites = s.elites + n end
        local key = TypeKey(m.t)
        if key then s["type_" .. key] = (s["type_" .. key] or 0) + n end
    end
    for _, z in pairs(rec.zones or {}) do
        s.zones = s.zones + 1
        if z.i then
            s.instances = s.instances + 1
            s.instKills = s.instKills + (tonumber(z.n) or 0)
        end
    end
    return s
end

--- Progress of feat f: current, goal, done date (or nil).
function HF.Progress(f, stats, rec)
    local cur = stats[f.stat] or 0
    local feats = rec and rec.feats
    return math.min(cur, f.goal), f.goal, feats and feats[f.id]
end

--- Points earned, out of the total.
function HF.Points(rec)
    rec = rec or Record()
    local got, all = 0, 0
    for _, f in ipairs(HF.FEATS) do
        all = all + f.points
        if rec and rec.feats and rec.feats[f.id] then got = got + f.points end
    end
    return got, all
end

--- The character played: rank index, rank, kills.
function HF.MyRank()
    local rec = Record()
    local kills = rec and tonumber(rec.total) or 0
    local idx, r = HF.RankFor(kills)
    return idx, r, kills
end

-- ---------------------------------------------------------------------
-- Earning feats and ranks
-- ---------------------------------------------------------------------
local Broadcast, RefreshWindow

local function Toast(kind, text, sub, icon, color)
    local d = DB()
    local TS = TomoMod_Toasts
    if d and d.huntFeatsToasts ~= false and TS and TS.Push then
        TS.Push({ kind = kind, text = text, sub = sub, icon = icon or ICON, color = color or GOLD,
                  onClick = function() HF.Open() end })
    else
        print(PREFIX .. string.format("%s : %s  -  %s", kind, text, sub or ""))
    end
end

local function Evaluate()
    if not HF.Enabled() then return end
    local rec = Record()
    if not rec then return end
    if type(rec.feats) ~= "table" then rec.feats = {} end
    local stats = HF.Stats(rec)
    local now = time()
    local fresh = {}
    for _, f in ipairs(HF.FEATS) do
        if not rec.feats[f.id] and (stats[f.stat] or 0) >= f.goal then
            rec.feats[f.id] = now
            fresh[#fresh + 1] = f
        end
    end
    local idx, rank = HF.RankFor(stats.kills)
    local before = tonumber(rec.huntRank) or 0
    rec.huntRank = idx

    if not rec.featsInit then
        -- First look since the update: what the bestiary already earned is
        -- stamped without a notification storm.
        rec.featsInit = true
        if #fresh > 0 or idx > 0 then
            local got = HF.Points(rec)
            print(PREFIX .. string.format(T("Hauts faits de chasse : %d obtenu(s) d'après ton bestiaire, %d points%s. /codex hautsfaits pour les voir.",
                "Hunting feats: %d earned from your bestiary, %d points%s. /codex feats to see them."),
                #fresh, got, rank and string.format(T(", rang %s", ", rank %s"), L(rank)) or ""))
        end
    else
        if idx > before and rank then
            Toast(T("RANG DE CHASSE", "HUNTING RANK"), L(rank),
                string.format(T("Rang %s  -  %s monstres tués", "Rank %s  -  %s monsters killed"), ROMAN[idx], Number(stats.kills)),
                ICON, rank.c)
            if PlaySound and SOUNDKIT and SOUNDKIT.UI_70_ARTIFACT_FORGE_TRAIT_RANKUP then
                pcall(PlaySound, SOUNDKIT.UI_70_ARTIFACT_FORGE_TRAIT_RANKUP)
            end
        end
        for i, f in ipairs(fresh) do
            if i <= 3 then
                Toast(T("HAUT FAIT", "FEAT"), L(f.name), string.format("%s  -  %d %s", string.format(L(f.desc), Number(f.goal)), f.points,
                    T("points", "points")), IconPath(f.icon))
            end
        end
        if #fresh > 3 then
            print(PREFIX .. string.format(T("%d autres hauts faits de chasse obtenus.", "%d more hunting feats earned."), #fresh - 3))
        end
    end
    if idx ~= before and Broadcast then Broadcast(false) end
    if RefreshWindow then RefreshWindow() end
end

local pending = false
local function SoonEvaluate()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        Evaluate()
    end)
end
HF.Evaluate = Evaluate

-- ---------------------------------------------------------------------
-- Sharing the rank, and the tooltip line
-- ---------------------------------------------------------------------
local known = {}        -- short name -> rank index (this session)
local lastSent = {}     -- channel -> GetTime()

local function Short(name)
    name = Plain(name)
    if type(name) ~= "string" or name == "" then return nil end
    return name:match("^([^%-]+)") or name
end

local function ShareOn()
    local d = DB()
    return HF.Enabled() and d and d.huntRankShare ~= false
end

local later = {}        -- channel -> a send is waiting for the end of the delay
local function Send(channel, ask)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    local now = GetTime()
    if lastSent[channel] and now - lastSent[channel] < 10 then
        -- Too soon: one send at the end of the delay, with the rank of then.
        if not later[channel] then
            later[channel] = true
            C_Timer.After(10 - (now - lastSent[channel]) + 0.1, function()
                later[channel] = nil
                Send(channel, false)
            end)
        end
        return
    end
    lastSent[channel] = now
    local idx = HF.MyRank()
    pcall(C_ChatInfo.SendAddonMessage, MSG, string.format("R|%d|%d", idx, ask and 1 or 0), channel)
end

Broadcast = function(ask)
    if not ShareOn() then return end
    if IsInGuild and IsInGuild() then Send("GUILD", ask) end
    if IsInRaid and IsInRaid() then Send("RAID", ask)
    elseif IsInGroup and IsInGroup() then Send("PARTY", ask) end
end

local function OnMessage(prefix, msg, channel, sender)
    if prefix ~= MSG or not ShareOn() then return end
    msg, sender = Plain(msg), Short(sender)
    if type(msg) ~= "string" or not sender then return end
    if sender == Short(UnitName("player")) then return end
    local idx, ask = msg:match("^R|(%d+)|(%d)")
    idx = tonumber(idx)
    if not idx or idx < 0 or idx > #HF.RANKS then return end
    known[sender] = idx
    if ask == "1" and (channel == "GUILD" or channel == "PARTY" or channel == "RAID") then
        -- One answer per channel every 10 seconds, whoever asks.
        C_Timer.After(1 + math.random() * 3, function() Send(channel, false) end)
    end
end

--- Rank index of a player (name), or nil when unknown.
function HF.RankOf(name)
    local short = Short(name)
    if not short then return nil end
    if short == Short(UnitName("player")) then return (HF.MyRank()) end
    return known[short]
end

-- Emblem as a text glyph (the codex diamond, tinted).
local function Glyph(c, size)
    return string.format("|T%sdiamond.tga:%d:%d:0:0:32:32:0:32:0:32:%d:%d:%d|t", TEX, size or 10, size or 10,
        math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end

local function OnUnitTooltip(tip)
    local d = DB()
    if not (HF.Enabled() and d and d.huntRankTooltip ~= false) then return end
    if not tip or tip ~= GameTooltip or not tip.GetUnit then return end
    local ok, _, unit = pcall(tip.GetUnit, tip)
    unit = ok and Plain(unit) or nil
    if not unit then return end
    local isPlayer = UnitIsPlayer and Plain(UnitIsPlayer(unit))
    if not isPlayer then return end
    local idx = HF.RankOf(UnitName(unit))
    if not idx or idx < 1 then return end
    local r = HF.RANKS[idx]
    tip:AddLine(string.format("%s %s%s|r  |cffa89e8a%s %s|r", Glyph(r.c, 10), "|cffc9a252", L(r),
        T("rang de chasse", "hunting rank"), ROMAN[idx]))
end

-- ---------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------
local W, H, BAR_H, HEAD_H, SIDE_W, ROW_H = 660, 470, 34, 92, 172, 54
local win, rows, VISIBLE = nil, {}, 0
local section, offset, entries = "ranks", 0, {}

local function Tex(parent, layer, file, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(file and (TEX .. file .. ".tga") or SOLID)
    return t
end
local function Paint(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a or 1) end
local function FS(parent, font, size, color, justify)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(font, size, "")
    f:SetShadowColor(0, 0, 0, 0.85)
    f:SetShadowOffset(1, -1)
    f:SetTextColor(color[1], color[2], color[3])
    f:SetJustifyH(justify or "LEFT")
    return f
end
local function Box(parent, color, alpha, around)
    around = around or parent
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = Tex(parent, "BORDER")
        Paint(t, color, alpha)
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT", around, side .. "LEFT"); t:SetPoint(side .. "RIGHT", around, side .. "RIGHT"); t:SetHeight(1)
        else
            t:SetPoint("TOP" .. side, around, "TOP" .. side); t:SetPoint("BOTTOM" .. side, around, "BOTTOM" .. side); t:SetWidth(1)
        end
    end
end

-- Emblem: a diamond in the tier colour, a gold ring, the rank number.
local function Emblem(parent, size)
    local e = CreateFrame("Frame", nil, parent)
    e:SetSize(size, size)
    e.glow = Tex(e, "BACKGROUND", "fade_c"); e.glow:SetPoint("CENTER"); e.glow:SetSize(size * 1.7, size * 1.7)
    e.fill = Tex(e, "BORDER", "diamond"); e.fill:SetAllPoints()
    e.ring = Tex(e, "ARTWORK", "diamond_ring"); e.ring:SetPoint("CENTER"); e.ring:SetSize(size + 4, size + 4)
    Paint(e.ring, GOLD)
    e.num = FS(e, FONT_BOLD, math.max(9, math.floor(size * 0.3)), TEXT, "CENTER")
    e.num:SetPoint("CENTER", 0, 0)
    function e:Set(idx)
        local r = HF.RANKS[idx]
        if r then
            Paint(self.fill, r.c, 1); Paint(self.glow, r.c, 0.35)
            self.num:SetText(ROMAN[idx]); self.num:SetTextColor(0.08, 0.06, 0.03)
            self.num:SetShadowColor(1, 1, 1, 0.25)
        else
            Paint(self.fill, { 0.18, 0.15, 0.11 }, 1); Paint(self.glow, BRONZE, 0.10)
            self.num:SetText("-"); self.num:SetTextColor(DIM[1], DIM[2], DIM[3])
        end
    end
    return e
end

local function Bar(parent, h)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetHeight(h)
    b:SetStatusBarTexture(SOLID)
    b:SetStatusBarColor(GOLD[1], GOLD[2], GOLD[3])
    b:SetMinMaxValues(0, 1)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetTexture(SOLID); bg:SetVertexColor(0, 0, 0, 0.55)
    Box(b, BRONZE, 0.7)
    b.text = FS(b, FONT_BOLD, math.max(8, h - 1), TEXT, "CENTER")
    b.text:SetPoint("CENTER", 0, 0)
    return b
end

local function DateText(t)
    if not t then return "" end
    return date(IS_FR and "%d/%m/%Y" or "%Y-%m-%d", t)
end


-- Entries of a section: { icon | emblem, name, desc, cur, goal, done, points }
local function BuildEntries()
    local rec = Record()
    local stats = HF.Stats(rec)
    local out = {}
    if section == "ranks" then
        local idx = HF.RankFor(stats.kills)
        for i, r in ipairs(HF.RANKS) do
            out[#out + 1] = { emblem = i, name = L(r), desc = string.format(T("Tuer %s monstres.", "Kill %s monsters."), Number(r.n)),
                              cur = math.min(stats.kills, r.n), goal = r.n, done = i <= idx, current = i == idx + 1 }
        end
        return out
    end
    local feats = {}
    for _, f in ipairs(HF.FEATS) do
        if section == "recent" then
            if rec and rec.feats and rec.feats[f.id] then feats[#feats + 1] = f end
        elseif f.section == section then
            feats[#feats + 1] = f
        end
    end
    if section == "recent" then
        table.sort(feats, function(a, b) return (rec.feats[a.id] or 0) > (rec.feats[b.id] or 0) end)
        while #feats > 25 do table.remove(feats) end
    end
    for _, f in ipairs(feats) do
        local cur, goal, done = HF.Progress(f, stats, rec)
        out[#out + 1] = { icon = IconPath(f.icon), name = L(f.name), desc = string.format(L(f.desc), Number(f.goal)),
                          cur = cur, goal = goal, done = done, points = f.points }
    end
    return out
end

local function Row(parent, i)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ROW_H - 4)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", parent, "RIGHT", -6, 0)
    r.bg = Tex(r, "BACKGROUND"); r.bg:SetAllPoints()
    r.sheen = Tex(r, "BACKGROUND", "fade_h", 1); r.sheen:SetAllPoints()
    r.edge = Tex(r, "BORDER"); r.edge:SetPoint("TOPLEFT"); r.edge:SetPoint("BOTTOMLEFT"); r.edge:SetWidth(2)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(36, 36); r.icon:SetPoint("LEFT", 10, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.iconEdge = Tex(r, "BORDER")
    r.iconEdge:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -1, 1); r.iconEdge:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 1, -1)
    r.emblem = Emblem(r, 32); r.emblem:SetPoint("CENTER", r.icon, "CENTER")
    r.name = FS(r, FONT_BOLD, 12, TEXT); r.name:SetPoint("TOPLEFT", 56, -6)
    r.name:SetPoint("RIGHT", r, "RIGHT", -110, 0); r.name:SetWordWrap(false)
    r.desc = FS(r, FONT, 10, DIM); r.desc:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.desc:SetPoint("RIGHT", r, "RIGHT", -110, 0); r.desc:SetWordWrap(false)
    r.bar = Bar(r, 9); r.bar:SetPoint("BOTTOMLEFT", 56, 6); r.bar:SetPoint("RIGHT", r, "RIGHT", -110, 0)
    -- Points plate and date, on the right.
    r.pts = FS(r, FONT_BOLD, 14, YELLOW, "CENTER"); r.pts:SetPoint("TOPRIGHT", -14, -8); r.pts:SetWidth(80)
    r.ptsLabel = FS(r, FONT, 8, DIM, "CENTER"); r.ptsLabel:SetPoint("TOP", r.pts, "BOTTOM", 0, -1); r.ptsLabel:SetWidth(80)
    r.date = FS(r, FONT, 9, GREEN, "CENTER"); r.date:SetPoint("BOTTOMRIGHT", -14, 6); r.date:SetWidth(80)
    return r
end

local function Refresh()
    if not (win and win:IsShown()) then return end
    local rec = Record()
    local stats = HF.Stats(rec)
    local idx, rank = HF.RankFor(stats.kills)
    local got, all = HF.Points(rec)
    win.emblem:Set(idx)
    win.rank:SetText(rank and L(rank) or T("Pas encore de rang", "No rank yet"))
    local r = rank and rank.c or DIM
    win.rank:SetTextColor(r[1], r[2], r[3])
    win.sub:SetText(string.format(T("Rang %s sur %d  -  %s monstres tués  -  %d / %d points", "Rank %s of %d  -  %s monsters killed  -  %d / %d points"),
        idx > 0 and ROMAN[idx] or "0", #HF.RANKS, Number(stats.kills), got, all))
    local nextR = HF.RANKS[idx + 1]
    if nextR then
        local from = rank and rank.n or 0
        win.bar:SetValue((stats.kills - from) / math.max(1, nextR.n - from))
        win.bar.text:SetText(string.format(T("%s / %s pour %s", "%s / %s for %s"), Number(stats.kills), Number(nextR.n), L(nextR)))
    else
        win.bar:SetValue(1)
        win.bar.text:SetText(T("Rang le plus haut atteint", "Highest rank reached"))
    end

    for _, b in ipairs(win.sections) do
        local on = b.key == section
        Paint(b.bg, on and GOLD or TEXT, on and 0.16 or 0)
        local lc = on and YELLOW or TEXT
        b.label:SetTextColor(lc[1], lc[2], lc[3])
        b.edge:SetShown(on)
        if b.key ~= "ranks" and b.key ~= "recent" then
            local done, total = 0, 0
            for _, f in ipairs(HF.FEATS) do
                if f.section == b.key then
                    total = total + 1
                    if rec and rec.feats and rec.feats[f.id] then done = done + 1 end
                end
            end
            b.count:SetText(done .. "/" .. total)
        elseif b.key == "ranks" then
            b.count:SetText(idx .. "/" .. #HF.RANKS)
        else
            b.count:SetText("")
        end
    end

    entries = BuildEntries()
    offset = math.max(0, math.min(offset, #entries - VISIBLE))
    for i = 1, VISIBLE do
        local row, e = rows[i], entries[i + offset]
        if e then
            local done = e.done and true or false
            Paint(row.bg, done and GOLD or { 0, 0, 0 }, done and 0.07 or 0.22)
            Paint(row.sheen, done and GOLD or BRONZE, done and 0.10 or 0.04)
            Paint(row.edge, done and YELLOW or (e.current and GOLD or BRONZE), done and 1 or (e.current and 0.8 or 0.35))
            if e.emblem then
                row.icon:Hide(); row.iconEdge:Hide()
                row.emblem:Show(); row.emblem:Set(done and e.emblem or nil)
                if not done then row.emblem.num:SetText(ROMAN[e.emblem]) end
            else
                row.emblem:Hide()
                row.icon:Show(); row.iconEdge:Show()
                row.icon:SetTexture(e.icon); row.icon:SetDesaturated(not done); row.icon:SetAlpha(done and 1 or 0.55)
                Paint(row.iconEdge, done and YELLOW or BRONZE, done and 0.9 or 0.5)
            end
            row.name:SetText(e.name)
            local c = done and YELLOW or (e.current and TEXT or DIM)
            row.name:SetTextColor(c[1], c[2], c[3])
            row.desc:SetText(e.desc)
            row.bar:SetValue(e.goal > 0 and e.cur / e.goal or 0)
            local bc = done and GREEN or GOLD
            row.bar:SetStatusBarColor(bc[1], bc[2], bc[3])
            row.bar.text:SetText(Number(e.cur) .. " / " .. Number(e.goal))
            if e.points then
                row.pts:SetText(e.points); row.ptsLabel:SetText(T("points", "points"))
                local pc = done and YELLOW or DIM
                row.pts:SetTextColor(pc[1], pc[2], pc[3])
            else
                row.pts:SetText(""); row.ptsLabel:SetText("")
            end
            row.date:SetText(type(e.done) == "number" and DateText(e.done) or (done and T("Obtenu", "Earned") or ""))
            row:Show()
        else
            row:Hide()
        end
    end
    win.empty:SetShown(#entries == 0)
    local maxOff = math.max(0, #entries - VISIBLE)
    win.track:SetShown(maxOff > 0)
    if maxOff > 0 then
        local h = win.track:GetHeight() or 1
        local th = math.max(18, h * VISIBLE / #entries)
        win.thumb:SetHeight(th)
        win.thumb:ClearAllPoints()
        win.thumb:SetPoint("TOPRIGHT", win.track, "TOPRIGHT", 0, -(h - th) * offset / maxOff)
    end
end
RefreshWindow = Refresh

local function SetSection(key)
    section, offset = key, 0
    local d = DB()
    if d then d.huntFeatsSection = key end
    Refresh()
end

local function CreateWindow()
    if win then return win end
    win = CreateFrame("Frame", "TomoMod_HuntFeatsFrame", UIParent)
    win:SetSize(W, H)
    win:SetPoint("CENTER", 0, 30)
    win:SetFrameStrata("HIGH")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:Hide()
    tinsert(UISpecialFrames, "TomoMod_HuntFeatsFrame")

    local bg = win:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints()
    local FC = TomoMod_ForeverChrome
    if FC and FC.Fill then FC.Fill(bg, 0.97) else bg:SetTexture(SOLID); bg:SetVertexColor(0.07, 0.056, 0.04, 0.97) end
    Box(win, BRONZE, 0.95)

    -- Title bar (drag handle)
    local bar = CreateFrame("Frame", nil, win)
    bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT"); bar:SetHeight(BAR_H)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() win:StartMoving() end)
    bar:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
    local barBg = Tex(bar, "BACKGROUND"); barBg:SetAllPoints(); Paint(barBg, { 0, 0, 0 }, 0.30)
    local line = Tex(bar, "ARTWORK", "fade_h"); line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); Paint(line, GOLD, 0.8)
    local icon = bar:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20); icon:SetPoint("LEFT", 10, 0); icon:SetTexture(ICON); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = FS(bar, FONT_BOLD, 14, YELLOW)
    title:SetPoint("LEFT", icon, "RIGHT", 9, 0)
    title:SetText(T("Hauts faits de chasse", "Hunting feats"))
    local close = CreateFrame("Button", nil, bar)
    close:SetSize(20, 20); close:SetPoint("RIGHT", -8, 0)
    local x = Tex(close, "ARTWORK", "x"); x:SetAllPoints(); Paint(x, DIM)
    close:SetScript("OnEnter", function() Paint(x, YELLOW) end)
    close:SetScript("OnLeave", function() Paint(x, DIM) end)
    close:SetScript("OnClick", function() win:Hide() end)

    -- Header: emblem, rank, progress to the next one.
    local head = CreateFrame("Frame", nil, win)
    head:SetPoint("TOPLEFT", 0, -BAR_H); head:SetPoint("TOPRIGHT", 0, -BAR_H); head:SetHeight(HEAD_H)
    win.emblem = Emblem(head, 58)
    win.emblem:SetPoint("LEFT", 26, -2)
    win.rank = FS(head, FONT_BOLD, 17, YELLOW)
    win.rank:SetPoint("TOPLEFT", 104, -16)
    win.sub = FS(head, FONT, 10, DIM)
    win.sub:SetPoint("TOPLEFT", win.rank, "BOTTOMLEFT", 0, -3)
    win.bar = Bar(head, 13)
    win.bar:SetPoint("TOPLEFT", win.sub, "BOTTOMLEFT", 0, -8)
    win.bar:SetWidth(W - 104 - 24)
    local hl = Tex(head, "ARTWORK", "fade_c"); hl:SetHeight(1)
    hl:SetPoint("BOTTOMLEFT", 12, 0); hl:SetPoint("BOTTOMRIGHT", -12, 0); Paint(hl, BRONZE, 0.7)

    -- Sections, on the left.
    local side = CreateFrame("Frame", nil, win)
    side:SetPoint("TOPLEFT", 10, -(BAR_H + HEAD_H + 10)); side:SetPoint("BOTTOMLEFT", 10, 12); side:SetWidth(SIDE_W)
    local well = Tex(side, "BACKGROUND"); well:SetAllPoints(); Paint(well, { 0, 0, 0 }, 0.22)
    win.sections = {}
    for i, s in ipairs(HF.SECTIONS) do
        local b = CreateFrame("Button", nil, side)
        b:SetHeight(30)
        b:SetPoint("TOPLEFT", 0, -(i - 1) * 32 - 4); b:SetPoint("RIGHT", side, "RIGHT", 0, 0)
        b.key = s.key
        b.bg = Tex(b, "BACKGROUND", "fade_h"); b.bg:SetAllPoints()
        b.edge = Tex(b, "BORDER"); b.edge:SetPoint("TOPLEFT"); b.edge:SetPoint("BOTTOMLEFT"); b.edge:SetWidth(2); Paint(b.edge, YELLOW)
        b.label = FS(b, FONT_BOLD, 11, TEXT); b.label:SetPoint("LEFT", 12, 0); b.label:SetText(L(s))
        b.count = FS(b, FONT, 9, DIM, "RIGHT"); b.count:SetPoint("RIGHT", -8, 0)
        local hov = Tex(b, "HIGHLIGHT", "fade_h"); hov:SetAllPoints(); Paint(hov, GOLD, 0.10)
        b:SetScript("OnClick", function() SetSection(s.key) end)
        win.sections[i] = b
    end
    local note = FS(side, FONT, 9, DIM)
    note:SetPoint("BOTTOMLEFT", 8, 8); note:SetWidth(SIDE_W - 16); note:SetWordWrap(true); note:SetSpacing(2)
    note:SetText(T("Comptés par ton bestiaire, pour ce personnage. Chaque personnage gagne ses propres rangs.",
                   "Counted by your bestiary, for this character. Each character earns its own ranks."))

    -- Feats list
    local list = CreateFrame("Frame", nil, win)
    list:SetPoint("TOPLEFT", side, "TOPRIGHT", 12, 0)
    list:SetPoint("BOTTOMRIGHT", -12, 12)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, math.min(math.max(0, #entries - VISIBLE), offset - delta))
        Refresh()
    end)
    win.list = list
    VISIBLE = math.max(1, math.floor((H - BAR_H - HEAD_H - 24) / ROW_H))
    for i = 1, VISIBLE do rows[i] = Row(list, i) end
    -- Scrollbar: a track (click to jump) and a thumb (drag with the mouse).
    local track = CreateFrame("Frame", nil, list)
    track:SetPoint("TOPRIGHT"); track:SetPoint("BOTTOMRIGHT"); track:SetWidth(10)
    track:EnableMouse(true)
    local rail = Tex(track, "BACKGROUND"); rail:SetPoint("TOPRIGHT"); rail:SetPoint("BOTTOMRIGHT"); rail:SetWidth(3)
    Paint(rail, { 0, 0, 0 }, 0.35)
    local thumb = CreateFrame("Button", nil, track)
    thumb:SetWidth(10)
    thumb.tex = Tex(thumb, "OVERLAY"); thumb.tex:SetPoint("TOPRIGHT"); thumb.tex:SetPoint("BOTTOMRIGHT"); thumb.tex:SetWidth(3)
    Paint(thumb.tex, GOLD, 0.6)
    win.track, win.thumb = track, thumb

    -- grab: distance between the thumb's top and the cursor when the drag began.
    local function DragTo(grab)
        local maxOff = math.max(0, #entries - VISIBLE)
        if maxOff == 0 then return end
        local _, cy = GetCursorPosition()
        cy = cy / track:GetEffectiveScale()
        local room = math.max(1, track:GetHeight() - thumb:GetHeight())
        local pos = (track:GetTop() or 0) - cy - grab
        local new = math.max(0, math.min(maxOff, math.floor(pos / room * maxOff + 0.5)))
        if new ~= offset then offset = new; Refresh() end
    end
    local function StopDrag()
        thumb:SetScript("OnUpdate", nil)
        thumb.dragging = nil
        thumb.tex:SetWidth(thumb:IsMouseOver() and 5 or 3)
        Paint(thumb.tex, GOLD, thumb:IsMouseOver() and 0.9 or 0.6)
    end
    local function StartDrag(grab)
        thumb.dragging = true
        thumb.tex:SetWidth(5); Paint(thumb.tex, YELLOW, 0.95)
        thumb:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then StopDrag() return end
            DragTo(grab)
        end)
    end
    thumb:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local _, cy = GetCursorPosition()
        StartDrag((self:GetTop() or 0) - cy / self:GetEffectiveScale())
    end)
    thumb:SetScript("OnMouseUp", StopDrag)
    thumb:SetScript("OnHide", StopDrag)
    thumb:SetScript("OnEnter", function(self)
        if self.dragging then return end
        self.tex:SetWidth(5); Paint(self.tex, GOLD, 0.9)
    end)
    thumb:SetScript("OnLeave", function(self)
        if self.dragging then return end
        self.tex:SetWidth(3); Paint(self.tex, GOLD, 0.6)
    end)
    -- Click on the track: centre the thumb under the cursor, and keep dragging.
    track:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        local grab = thumb:GetHeight() / 2
        DragTo(grab)
        StartDrag(grab)
    end)
    win.empty = FS(list, FONT, 11, DIM)
    win.empty:SetPoint("TOPLEFT", 6, -8); win.empty:SetWidth(W - SIDE_W - 50); win.empty:SetWordWrap(true)
    win.empty:SetText(T("Aucun haut fait obtenu pour l'instant : ils arrivent avec ta chasse.", "No feat earned yet: they come with your hunting."))

    win:SetScript("OnShow", Refresh)
    return win
end

--- Opens (or closes) the window; key: a section to show.
function HF.Toggle(show, key)
    CreateWindow()
    if show == nil then show = not win:IsShown() end
    if not show then win:Hide() return end
    if not HF.Enabled() then
        print(PREFIX .. T("Les hauts faits de chasse demandent le bestiaire (Aventure > Codex des donjons).",
            "Hunting feats need the bestiary (Adventure > Dungeon codex)."))
    end
    local d = DB()
    section = key or (d and d.huntFeatsSection) or "ranks"
    local valid = false
    for _, s in ipairs(HF.SECTIONS) do if s.key == section then valid = true end end
    if not valid then section = "ranks" end
    offset = 0
    win:Show()
    Refresh()
end

function HF.Open(key) HF.Toggle(true, key) end

-- ---------------------------------------------------------------------
-- Init
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_ADDON" then
        OnMessage(...)
    elseif event == "PLAYER_ENTERING_WORLD" then
        local login, reload = ...
        SoonEvaluate()
        if login or reload then C_Timer.After(8, function() Broadcast(true) end) end
    elseif event == "GROUP_ROSTER_UPDATE" then
        C_Timer.After(2, function() Broadcast(true) end)
    end
end)

local hooked = false
function HF.ApplySettings()
    if HF.Enabled() then
        SoonEvaluate()
        if not hooked and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnUnitTooltip)
            hooked = true
        end
    end
    if win and win:IsShown() then Refresh() end
end

--- /codex hautsfaits test: a sample rank and feat notification.
function HF.Test()
    local r = HF.RANKS[7]
    Toast(T("RANG DE CHASSE", "HUNTING RANK"), L(r), string.format(T("Rang %s  -  %s monstres tués", "Rank %s  -  %s monsters killed"), ROMAN[7], Number(r.n)), ICON, r.c)
    local f = HF.byId["beast_500"]
    if f then Toast(T("HAUT FAIT", "FEAT"), L(f.name), string.format(L(f.desc), Number(f.goal)) .. "  -  " .. f.points .. " " .. T("points", "points"), IconPath(f.icon)) end
end

function HF.Initialize()
    if not DB() then return end
    local B = TomoMod_Bestiary
    if B and B.OnChange then B.OnChange(SoonEvaluate) end
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, MSG) end
    ev:RegisterEvent("CHAT_MSG_ADDON")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    HF.ApplySettings()
end
