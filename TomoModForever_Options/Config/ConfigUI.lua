-- =====================================================================
-- ConfigUI.lua -- the Grimoire, TomoModForever's settings (2.1.0)
-- ---------------------------------------------------------------------
-- A book docked on the edge of the screen instead of a big window in the
-- middle of it: the game stays visible while you change things, which
-- was the first complaint about the 2.0 window.
--
--   rail     the spine, on the screen edge: one bookmark per chapter,
--            then edit mode, Campfire (setup), side, close
--   home     welcome, the progress of every chapter, quick actions
--   chapter  one card per element: socket icon, name, what it does, a
--            wax-seal switch. Hovering a card lights the real element up
--            on screen (gold brackets).
--   sheet    the element's own page: the book opens wider, the settings
--            page of the element below a header with its switch and the
--            "More settings" fold (replaces the simple / expert mode)
--
-- Pages still come from K.PAGES (Kit.lua) and the older panel builders;
-- the element list comes from Core/ModuleHub.lua. Every setting applies
-- live. Ghost mode is kept: the book fades while a slider is dragged and
-- while Alt is held.
-- =====================================================================

local L = TomoMod_L
local W = TomoMod_Widgets
local K = TomoMod_Kit
local T = K.T
local Theme = TomoMod_Theme
local TC = Theme.C
local TMF = TomoModForever
local O = TomoMod_Ornate
local Hub = TomoMod_Hub

TomoMod_Config = TomoMod_Config or {}
local C = TomoMod_Config

local FONT = Theme.FONT

StaticPopupDialogs["TOMOMOD_MODULE_RELOAD"] = StaticPopupDialogs["TOMOMOD_MODULE_RELOAD"] or TomoMod_SecureReload.HookPopup({
    OnShow = function(self)
        local U = TomoMod_Utils
        if U and U.RaiseAboveTomoUI then U.RaiseAboveTomoUI(self) end
    end,
    OnHide = function(self)
        local U = TomoMod_Utils
        if U and U.RestoreTomoUILayer then U.RestoreTomoUILayer(self) end
    end,
    text     = T("Recharger l'interface maintenant ?", "Reload the UI now?"),
    button1  = T("Recharger", "Reload"),
    button2  = T("Plus tard", "Later"),
    OnAccept = function() TomoMod_SecureReload.Reload() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
})

-- =====================================================================
-- LAYOUT
-- =====================================================================
local RAIL_W      = 74
local COMPACT_W   = 486     -- rail + the list of cards
local EXPANDED_W  = 904     -- rail + a settings page
local MARGIN      = 14      -- from the screen edges
local HEAD_H      = 92
local FOOT_H      = 34
local CARD_H      = 62
local CARD_GAP    = 6

-- Old page sections -> chapters of the Grimoire.
local SECTION_TO_CHAPTER = {
    home = "home", frames = "heroes", group = "group", combat = "combat",
    adventure = "adventure", interface = "interface", comfort = "comfort", tools = "tools",
}

-- =====================================================================
-- PAGES
-- =====================================================================
local function LegacyPanel(globalName)
    return function(parent)
        local fn = _G[globalName]
        if fn then return fn(parent) end
    end
end

-- A tab of a tabbed panel becomes a page of its own: build the panel on
-- the wanted tab, then hide its tab bar.
local function TabPage(globalName, tabKey)
    return function(parent)
        local fn = _G[globalName]
        if not fn then return nil end
        C._pendingTabPath = { tabKey }
        local ok, panel = pcall(fn, parent)
        C._pendingTabPath = nil
        if not ok or not panel then return nil end
        if panel.content then
            for _, child in ipairs({ panel:GetChildren() }) do
                if child ~= panel.content and child.Hide then child:Hide() end
            end
            panel.content:ClearAllPoints()
            panel.content:SetAllPoints(panel)
        end
        panel._noTabWalk = true
        return panel
    end
end
local function QOLPage(tabKey) return TabPage("TomoMod_ConfigPanel_QOL", tabKey) end
local function SkinPage(tabKey) return TabPage("TomoMod_ConfigPanel_Skins", tabKey) end

local LEGACY = {
    { key = "cdm",         section = "combat",    label = T("Gestionnaire de recharges", "Cooldown manager"), build = LegacyPanel("TomoMod_ConfigPanel_CooldownManager"), kw = "cdm cooldown manager blizzard essentiels utilitaires" },
    { key = "damagemeter", section = "combat",    label = T("Compteur de dégâts", "Damage meter"), build = LegacyPanel("TomoMod_ConfigPanel_DamageMeter"), kw = "damage meter dps hps degats soins recap", noCache = true },
    { key = "general",     section = "interface", label = T("Minicarte et panneau d'infos", "Minimap and info panel"), build = LegacyPanel("TomoMod_ConfigPanel_General"), kw = "general minimap minicarte infos curseur echelle ancres" },
    { key = "skin_chat",   section = "interface", label = T("Discussion", "Chat"), build = SkinPage("chatframe"), kw = "chat discussion onglets copie overlord" },
    { key = "skin_bags",   section = "interface", label = T("Sacs", "Bags"), build = SkinPage("bags"), kw = "sacs bags inventaire tri" },
    { key = "skin_tracker",section = "adventure", label = T("Suivi des quêtes", "Quest tracker"), build = SkinPage("objtracker"), kw = "suivi quetes tracker objectifs questie" },
    { key = "skin_gamemenu", section = "interface", label = T("Menu du jeu", "Game menu"), build = SkinPage("gamemenu"), kw = "menu jeu echap escape" },
    { key = "skin_tooltip", section = "interface", label = T("Infobulles", "Tooltips"), build = SkinPage("tooltip"), kw = "tooltip infobulles" },
    { key = "sound",       section = "combat",    label = T("Son", "Sound"), build = LegacyPanel("TomoMod_ConfigPanel_Sound"), kw = "son sound audio heroisme bloodlust" },
    { key = "automations", section = "comfort",   label = T("Automatisations", "Automations"), build = QOLPage("automations"), kw = "auto automatisation invitation invocation suppression texte combat" },
    { key = "cinematic",   section = "comfort",   label = T("Cinématiques", "Cinematics"), build = QOLPage("cinematic"), kw = "cinematique skip passer" },
    { key = "autoquest",   section = "comfort",   label = T("Quêtes auto", "Auto quests"), build = QOLPage("autoquest"), kw = "quete quest auto accepter rendre" },
    { key = "merchant",    section = "comfort",   label = T("Marchand", "Merchant"), build = QOLPage("merchant"), kw = "marchand vendeur reparer vendre gris" },
    { key = "waypoint",    section = "adventure", label = T("Point de route", "Waypoint"), build = QOLPage("waypoint"), kw = "waypoint navigation fleche" },
    { key = "rarealert",   section = "adventure", label = T("Alertes rares", "Rare alerts"), build = QOLPage("rarealert"), kw = "rare alerte" },
    { key = "companion",   section = "comfort",   label = T("Compagnon", "Companion"), build = QOLPage("companion"), kw = "companion compagnon familier" },
    { key = "cvaropt",     section = "tools",     label = T("Optimisation (CVars)", "Optimisation (CVars)"), build = QOLPage("cvaropt"), kw = "cvar optimisation performance fps" },
    { key = "bagmicro",    section = "interface", label = T("Sacs et micro-menu", "Bags and micro menu"), build = QOLPage("bagmicro"), kw = "sacs bags micro menu" },
    { key = "profiles",    section = "tools",     label = T("Profils", "Profiles"), build = LegacyPanel("TomoMod_ConfigPanel_Profiles"), kw = "profil profile import export sauvegarde backup reset", noCache = true },
    { key = "changelog",   section = "tools",     label = T("Nouveautés", "What's new"), build = LegacyPanel("TomoMod_ConfigPanel_Changelog"), kw = "changelog nouveautes version", noCache = true },
    { key = "diagnostics", section = "tools",     label = T("Diagnostics", "Diagnostics"), build = LegacyPanel("TomoMod_ConfigPanel_Diagnostics"), kw = "diagnostic debug erreurs performance", noCache = true },
}

local PAGES, PAGE_BY_KEY = {}, {}

local function AddPage(def)
    if PAGE_BY_KEY[def.key] then return end
    if def.key == "home" then return end    -- the Grimoire draws its own home
    if TomoMod_Compat then
        if TomoMod_Compat.IsTabBlocked and TomoMod_Compat.IsTabBlocked(def.key) then return end
        if TomoMod_Compat.IsPageBlocked and TomoMod_Compat.IsPageBlocked(def.key) then return end
    end
    PAGES[#PAGES + 1] = def
    PAGE_BY_KEY[def.key] = def
end

local function CollectPages()
    for _, def in ipairs(K.PAGES) do AddPage(def) end
    for _, def in ipairs(LEGACY) do def.legacy = true; AddPage(def) end
    C.Pages, C.PageByKey = PAGES, PAGE_BY_KEY
end
CollectPages()

-- Old keys (bookmarks, edit mode routes, other modules).
local ALIASES = {
    accueil = "home", roles = "home", dashboard = "home",
    interface = "interface", comfort = "comfort", qol = "automations", skins = "skin_chat",
    tools = "tools", layout = "editmode", movers = "editmode", edit = "editmode",
    unitframes = "uf_player", units = "uf_player", player = "uf_player", frames = "heroes",
    target = "uf_target", focus = "uf_focus", pet = "uf_pet", targettarget = "uf_targettarget",
    bossframe = "uf_boss", boss = "uf_boss", uf_anim = "uf_style",
    castbars = "castbar", cast = "castbar",
    partyframes = "party", raidframes = "raid", healers = "healer",
    cdforge = "spellbars", cooldown = "spellbars", cooldownforge = "spellbars",
    nameplate = "nameplates",
    leveling = "xpedge", levelingbar = "xpedge", xp = "xpedge",
}

local function PageVisible(def)
    if not (def and def.visible) then return true end
    local ok, v = pcall(def.visible)
    return not ok or v and true or false
end

--- "home", a chapter key or a page key.
local function ResolveKey(key)
    if type(key) ~= "string" then return "home" end
    if key == "home" or Hub.CHAPTER_BY_KEY[key] then return key end
    local k = PAGE_BY_KEY[key] and key
    if not k then
        local a = ALIASES[key] or ALIASES[key:lower()]
        if a and (a == "home" or Hub.CHAPTER_BY_KEY[a]) then return a end
        if a and PAGE_BY_KEY[a] then k = a end
    end
    if not k then return "home" end
    local def = PAGE_BY_KEY[k]
    if not PageVisible(def) then
        local fb = def.fallback
        return (fb and PAGE_BY_KEY[fb]) and fb or "home"
    end
    return k
end

--- The element whose sheet a page belongs to (first match).
local function EntryForPage(pageKey)
    for _, e in ipairs(Hub.ENTRIES) do
        if e.page == pageKey and Hub.IsAvailable(e) then return e end
    end
end

local function ChapterOfPage(pageKey)
    local e = EntryForPage(pageKey)
    if e then return e.ch end
    local def = PAGE_BY_KEY[pageKey]
    return def and SECTION_TO_CHAPTER[def.section] or "tools"
end

-- =====================================================================
-- STATE
-- =====================================================================
local frame, rail, main, listHost, listScroll, sheet, pageHost, searchBox
local profileBtn, reloadBtn, crumb
local built = {}            -- [pageKey] = { holder, panel, wrappers }
local current               -- page key shown in the sheet
local view = { kind = "home" }
local railButtons = {}
local bin

local function GuiDB() return K.GuiDB() end
function C.CurrentPage() return current end

local function Bin()
    if not bin then
        bin = CreateFrame("Frame", nil, UIParent)
        bin:Hide()
    end
    return bin
end

local function Park(entry)
    if entry and entry.holder then
        entry.holder:Hide()
        entry.holder:ClearAllPoints()
        entry.holder:SetParent(Bin())
    end
end

-- =====================================================================
-- SEARCH INDEX
-- Widgets call W._RegisterSearchEntry(label, region, kind) while they are
-- built; only builds this shell starts are recorded.
-- =====================================================================
local index, indexKeys = {}, {}
local buildingPage
local indexedAll = false

local FOLD = {
    ["à"]="a",["â"]="a",["ä"]="a",["á"]="a",["ç"]="c",["é"]="e",["è"]="e",["ê"]="e",["ë"]="e",
    ["î"]="i",["ï"]="i",["í"]="i",["ô"]="o",["ö"]="o",["ó"]="o",["ù"]="u",["û"]="u",["ü"]="u",["ú"]="u",
    ["À"]="a",["Â"]="a",["Ç"]="c",["É"]="e",["È"]="e",["Ê"]="e",["Î"]="i",["Ô"]="o",["Û"]="u",
}
local function Fold(s)
    s = tostring(s or "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("[\195][\128-\191]", FOLD)
    return s:lower()
end

function W._RegisterSearchEntry(label, region, kind)
    if not buildingPage or type(label) ~= "string" or label == "" then return end
    local path = W.GetBuildTabPath and W.GetBuildTabPath() or {}
    local key = buildingPage .. "\1" .. table.concat(path, ">") .. "\1" .. label
    local e = indexKeys[key]
    if not e then
        e = { page = buildingPage, label = label, fold = Fold(label), path = path, kind = kind }
        indexKeys[key] = e
        index[#index + 1] = e
    end
    e.region = region
end

-- =====================================================================
-- PAGE BUILD
-- =====================================================================
local function BuildPage(key)
    local def = PAGE_BY_KEY[key]
    if not def then return nil end
    local entry = built[key]
    if entry and not def.noCache then return entry end
    if entry then Park(entry); built[key] = nil end

    local holder = CreateFrame("Frame", nil, pageHost)
    holder:SetAllPoints(pageHost)
    holder:Hide()

    if W.SetPanelContext then W.SetPanelContext(nil) end
    if W.SetBuildContext then W.SetBuildContext(key, def.label) end
    if W._RestoreTabPath then W._RestoreTabPath({}) end

    local wrappers = {}
    buildingPage = key
    K._buildingPage = key
    W._ghostSink = wrappers
    local PF = TomoMod_Perf
    local ok, panel
    if PF and PF.Measure then
        ok, panel = PF.Measure("page " .. key, pcall, def.build, holder)
    else
        ok, panel = pcall(def.build, holder)
    end
    W._ghostSink = nil
    buildingPage = nil
    K._buildingPage = nil

    if not ok then
        local h = geterrorhandler and geterrorhandler()
        if h then pcall(h, "TomoModForever GUI " .. key .. ": " .. tostring(panel)) end
        local err = Theme.Text(holder, 11, "regular", TC.bad)
        err:SetPoint("TOPLEFT", 16, -16)
        err:SetPoint("RIGHT", -16, 0)
        err:SetWordWrap(true)
        err:SetText(T("Cette page n'a pas pu s'ouvrir : ", "This page failed to open: ") .. tostring(panel))
        panel = nil
    elseif panel then
        if panel:GetParent() ~= holder then panel:SetParent(holder) end
        panel:ClearAllPoints()
        panel:SetAllPoints(holder)
    end

    entry = { holder = holder, panel = panel, wrappers = wrappers }
    built[key] = entry
    return entry
end

local function WalkTabs(key, entry)
    if entry.walked or (entry.panel and entry.panel._noTabWalk) then entry.walked = true return end
    entry.walked = true
    local def = PAGE_BY_KEY[key]
    buildingPage = key
    if W.SetBuildContext then W.SetBuildContext(key, def and def.label) end
    W._ghostSink = entry.wrappers
    local i = 1
    while entry.wrappers[i] do
        local wr = entry.wrappers[i]
        if wr.tabKeys and wr.SwitchTab then
            for _, tk in ipairs(wr.tabKeys) do pcall(wr.SwitchTab, tk) end
            if wr.tabKeys[1] then pcall(wr.SwitchTab, wr.tabKeys[1]) end
        end
        i = i + 1
    end
    W._ghostSink = nil
    buildingPage = nil
end

local indexing = false
local function IndexEverything(onDone)
    if indexedAll or indexing then return end
    indexing = true
    local queue = {}
    for _, def in ipairs(PAGES) do queue[#queue + 1] = def.key end
    local i = 0
    local function Step()
        i = i + 1
        local key = queue[i]
        if not key or not frame then
            indexing = false
            indexedAll = true
            if onDone then onDone() end
            return
        end
        local def = PAGE_BY_KEY[key]
        if not def.noCache or not built[key] then
            local entry = built[key] or BuildPage(key)
            if entry then
                if key ~= current and entry.holder then entry.holder:Hide() end
                WalkTabs(key, entry)
            end
        end
        C_Timer.After(0, Step)
    end
    Step()
end

function C.SearchIndexSize() return #index end

-- =====================================================================
-- WIDTH (the book opens wider on a sheet)
-- =====================================================================
local function ApplyDock()
    if not frame then return end
    local side = GuiDB().side == "left" and "left" or "right"
    frame:ClearAllPoints()
    if side == "left" then
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", MARGIN, -MARGIN)
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", MARGIN, MARGIN)
    else
        frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -MARGIN, -MARGIN)
        frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -MARGIN, MARGIN)
    end
    -- The spine sits on the screen edge, the pages open towards the game.
    rail:ClearAllPoints()
    main:ClearAllPoints()
    if side == "left" then
        rail:SetPoint("TOPLEFT"); rail:SetPoint("BOTTOMLEFT")
        main:SetPoint("TOPLEFT", rail, "TOPRIGHT", 0, 0); main:SetPoint("BOTTOMRIGHT")
    else
        rail:SetPoint("TOPRIGHT"); rail:SetPoint("BOTTOMRIGHT")
        main:SetPoint("TOPRIGHT", rail, "TOPLEFT", 0, 0); main:SetPoint("BOTTOMLEFT")
    end
end

local function SetWide(wide)
    if not frame then return end
    local w = wide and EXPANDED_W or COMPACT_W
    local maxW = math.floor(((UIParent:GetWidth() or 1600) / (frame:GetScale() or 1)) - MARGIN * 2)
    frame:SetWidth(math.min(w, maxW))
    if pageHost then
        pageHost:SetWidth(math.min(EXPANDED_W, maxW) - RAIL_W - 20)
    end
end

-- =====================================================================
-- RAIL (the spine)
-- =====================================================================
local function RailButton(parent, chapter)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(RAIL_W, 54)
    local bg = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetAllPoints()
    bg:SetColorTexture(1, 0.85, 0.5, 0)
    local ribbon = b:CreateTexture(nil, "ARTWORK", nil, 1)
    ribbon:SetTexture(O.Tex("ribbon"))
    ribbon:SetSize(14, 46)
    ribbon:Hide()
    local glow = O.Glow(b, 54, chapter.color and { chapter.color[1], chapter.color[2], chapter.color[3], 0.55 } or O.GOLD, "ARTWORK", 0)
    glow:SetPoint("CENTER", 0, 6)
    glow:Hide()
    local icon = Theme.IconTexture(b, chapter.icon, 20, TC.textDim)
    icon:SetPoint("CENTER", 0, 7)
    local label = Theme.Text(b, 9, "semi", TC.textDim)
    label:SetPoint("BOTTOM", 0, 6)
    label:SetJustifyH("CENTER")
    label:SetWidth(RAIL_W - 6)
    label:SetText(Hub.ChapterName(chapter))
    local count = Theme.Text(b, 8, "semi", TC.textFaint)
    count:SetPoint("TOPRIGHT", -6, -5)
    count:SetJustifyH("RIGHT")
    b.count = count
    b.chapter = chapter
    function b:SetActive(on)
        self.active = on
        local col = chapter.color or { 1, 0.82, 0.3 }
        ribbon:ClearAllPoints()
        if GuiDB().side == "left" then ribbon:SetPoint("LEFT", 2, 0) else ribbon:SetPoint("RIGHT", -2, 0) end
        ribbon:SetVertexColor(col[1], col[2], col[3], 1)
        ribbon:SetShown(on)
        glow:SetShown(on)
        Theme.SetColor(icon, on and { col[1], col[2], col[3], 1 } or TC.textDim)
        Theme.SetColor(label, on and TC.title or TC.textDim)
        bg:SetColorTexture(1, 0.85, 0.5, on and 0.06 or 0)
    end
    function b:RefreshCount()
        if chapter.key == "home" or chapter.key == "tools" then self.count:SetText("") return end
        local on, total = Hub.Count(chapter.key)
        self.count:SetText(total > 0 and (on .. "/" .. total) or "")
    end
    b:SetScript("OnEnter", function(self)
        if not self.active then bg:SetColorTexture(1, 0.85, 0.5, 0.04); Theme.SetColor(icon, TC.text) end
        Theme.Tooltip(self, Hub.ChapterName(chapter), chapter.dfr and T(chapter.dfr, chapter.den) or nil,
            GuiDB().side == "left" and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
    end)
    b:SetScript("OnLeave", function(self)
        self:SetActive(self.active)
        if GameTooltip then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
        C.SwitchCategory(chapter.key)
    end)
    b:SetActive(false)
    return b
end

local function RefreshRail()
    local activeCh = view.kind == "home" and "home" or view.chapter
    for _, b in ipairs(railButtons) do
        b:SetActive(b.chapter.key == activeCh)
        b:RefreshCount()
    end
end

-- =====================================================================
-- CARDS (chapter view)
-- =====================================================================
local cardPool, cardsUsed = {}, 0
local rowPool, rowsUsed = {}, 0
local textPool, textsUsed = {}, 0
local misc = {}          -- other pooled bits of the list view

local function OpenEntry(e)
    if e.link == "editmode" then
        if TMF.EditMode then TMF.EditMode.Open() end
        return
    elseif e.link == "setup" then
        frame:Hide()
        TMF.OpenInstaller(true)
        return
    end
    if e.page and PAGE_BY_KEY[e.page] then
        C.ShowSheet(e.page, e)
    end
end

local function RefreshCard(card)
    local e = card.entry
    if not e then return end
    local on = Hub.IsSwitch(e) and Hub.IsOn(e)
    card.socket:SetDim(Hub.IsSwitch(e) and not on)
    card.bar:SetShown(on)
    if Hub.IsSwitch(e) then
        card.seal:Show()
        card.seal:SetOn(on, false)
        card.open:ClearAllPoints()
        card.open:SetPoint("RIGHT", card.seal, "LEFT", -6, 0)
    else
        card.seal:Hide()
        card.open:ClearAllPoints()
        card.open:SetPoint("RIGHT", -14, 0)
    end
    card.open:SetShown(e.page ~= nil or e.link ~= nil)
    Theme.SetColor(card.name, on and TC.text or (Hub.IsSwitch(e) and TC.textDim or TC.text))
end

local function NewCard(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(CARD_H)
    b:RegisterForClicks("LeftButtonUp")
    local fill, edge = Theme.Panel(b, TC.surface, TC.border, 0.82)
    b.fill, b.edge = fill, edge
    local bar = b:CreateTexture(nil, "ARTWORK", nil, 2)
    bar:SetTexture(Theme.WHITE)
    bar:SetWidth(2)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("BOTTOMLEFT", 0, 0)
    Theme.SetColor(bar, O.GOLD)
    b.bar = bar
    local socket = O.Socket(b, 42)
    socket:SetPoint("LEFT", 10, 0)
    b.socket = socket
    local seal = O.Seal(b, 34, function(want)
        local e = b.entry
        if not e then return false end
        local rep = Hub.Set(e, want)
        if rep and rep.unavailable then
            K.Toast(T("Indisponible sur ce client", "Not available on this client"), 1, 0.55, 0.3)
            return false
        end
        if rep and rep.needsReload then
            K.Toast(T("Pris en compte après un rechargement", "Takes effect after a reload"), 1, 0.55, 0.3)
        elseif rep and rep.deferred then
            K.Toast(T("Appliqué après le combat", "Applied after combat"), 1, 0.55, 0.3)
        else
            K.Toast(want and T("Activé", "On") or T("Désactivé", "Off"))
        end
        C_Timer.After(0, function()
            RefreshCard(b)
            RefreshRail()
            if C._RefreshChapterHead then C._RefreshChapterHead() end
            if C.RefreshFooter then C.RefreshFooter() end
        end)
    end)
    seal:SetPoint("RIGHT", -12, 0)
    b.seal = seal
    Theme.AttachTooltip(seal, function() return b.entry and Hub.Name(b.entry) end,
        function() return seal.on and T("Clic : désactiver", "Click: turn off") or T("Clic : activer", "Click: turn on") end, "ANCHOR_TOP")
    local open = Theme.IconTexture(b, "chev_right", 11, TC.textFaint)
    b.open = open
    local name = Theme.Text(b, 12, "semi", TC.text)
    name:SetPoint("TOPLEFT", socket, "TOPRIGHT", 12, -4)
    name:SetPoint("RIGHT", open, "LEFT", -8, 0)
    b.name = name
    local desc = Theme.Text(b, 10, "regular", TC.textDim)
    desc:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    desc:SetPoint("RIGHT", open, "LEFT", -8, 0)
    desc:SetJustifyV("TOP")
    desc:SetWordWrap(true)
    desc:SetHeight(26)
    b.desc = desc
    b:SetScript("OnEnter", function(self)
        edge:SetColor(O.GOLD_D, 1)
        Theme.SetColor(fill, TC.hover, 0.9)
        Theme.SetColor(open, O.GOLD)
        local e = self.entry
        if e and e.locate then
            if not O.Highlight(e.locate, Hub.Name(e)) and Hub.IsOn(e) then
                Theme.Tooltip(self, Hub.Name(e), T("Pas affiché pour l'instant (pas de cible, pas de groupe...).",
                    "Not on screen right now (no target, no group...)."), GuiDB().side == "left" and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
            end
        end
    end)
    b:SetScript("OnLeave", function()
        edge:SetColor(TC.border)
        Theme.SetColor(fill, TC.surface, 0.82)
        Theme.SetColor(open, TC.textFaint)
        O.ClearHighlight()
        if GameTooltip then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick", function(self)
        if self.entry then OpenEntry(self.entry) end
    end)
    return b
end

local function Card(parent, e)
    cardsUsed = cardsUsed + 1
    local c = cardPool[cardsUsed]
    if not c then c = NewCard(parent); cardPool[cardsUsed] = c end
    c:SetParent(parent)
    c.entry = e
    c.socket:SetIcon(Hub.Icon(e))
    c.name:SetText(Hub.Name(e))
    c.desc:SetText(Hub.Desc(e))
    RefreshCard(c)
    c:Show()
    return c
end

local function ListText(parent, size, weight, color)
    textsUsed = textsUsed + 1
    local fs = textPool[textsUsed]
    if not fs then
        fs = parent:CreateFontString(nil, "OVERLAY")
        textPool[textsUsed] = fs
    end
    fs:SetParent(parent)
    fs:SetFont(weight == "title" and O.TITLE_FONT or (weight == "semi" and Theme.FONT_SEMI or FONT), size, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    Theme.SetColor(fs, color or TC.text)
    fs:ClearAllPoints()
    fs:Show()
    return fs
end

-- A plain result row (search: settings found inside pages).
local function ResultRow(parent)
    rowsUsed = rowsUsed + 1
    local b = rowPool[rowsUsed]
    if not b then
        b = CreateFrame("Button", nil, parent)
        b:SetHeight(36)
        local bg = Theme.Fill(b, TC.hover, "BACKGROUND", -6, 0)
        b.t = Theme.Text(b, 11, "regular", TC.text)
        b.t:SetPoint("TOPLEFT", 12, -5)
        b.t:SetPoint("RIGHT", -8, 0)
        b.s = Theme.Text(b, 9, "semi", O.GOLD_D)
        b.s:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -2)
        b.s:SetPoint("RIGHT", -8, 0)
        b:SetScript("OnEnter", function() Theme.SetColor(bg, TC.hover, 0.9) end)
        b:SetScript("OnLeave", function() Theme.SetColor(bg, TC.hover, 0) end)
        b:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
        rowPool[rowsUsed] = b
    end
    b:SetParent(parent)
    b:Show()
    return b
end

local function ResetList()
    for i = 1, #cardPool do cardPool[i]:Hide(); cardPool[i].entry = nil end
    for i = 1, #rowPool do rowPool[i]:Hide() end
    for i = 1, #textPool do textPool[i]:Hide() end
    for _, f in pairs(misc) do if f.Hide then f:Hide() end end
    cardsUsed, rowsUsed, textsUsed = 0, 0, 0
end

local function Misc(key, make)
    local f = misc[key]
    if not f then f = make(); misc[key] = f end
    f:Show()
    return f
end

-- =====================================================================
-- VIEWS
-- =====================================================================
local function ShowList()
    if sheet then sheet:Hide() end
    if current then
        local old = built[current]
        if old and old.holder then old.holder:Hide() end
        local odef = PAGE_BY_KEY[current]
        if odef and odef.onHide then pcall(odef.onHide) end
        current = nil
    end
    SetWide(false)
    listHost:Show()
end

local function Finish(child, y)
    child:SetHeight(math.abs(y) + 20)
    if listScroll.UpdateScroll then listScroll.UpdateScroll() end
    if listScroll.scroll then listScroll.scroll:SetVerticalScroll(0) end
end

local function SlideIn(f)
    if not Theme.Animated() then f:SetAlpha(1) return end
    f:SetAlpha(0)
    Theme.FadeTo(f, 1, 0.18)
end

-- ---- Home ---------------------------------------------------------------
local TIPS = {
    { "Survole une carte : l'élément s'illumine à l'écran.", "Hover a card: the element lights up on screen." },
    { "Maintiens Alt : le grimoire devient transparent.", "Hold Alt: the Grimoire turns see-through." },
    { "Le sceau d'une carte allume ou éteint l'élément.", "A card's seal turns the element on or off." },
    { "« Plus de réglages » sur une fiche montre les options avancées.", "\"More settings\" on a sheet shows the advanced options." },
    { "/tmf edit pour déplacer chaque élément à la souris.", "/tmf edit to move every element with the mouse." },
    { "/codex ouvre le codex : donjons, butin, bestiaire.", "/codex opens the codex: dungeons, loot, bestiary." },
    { "Le bouton de côté range le grimoire à gauche ou à droite.", "The side button docks the Grimoire left or right." },
}

local function BuildHome(child, width)
    local y = -10
    -- banner: the campfire night, the name of the player
    local banner = Misc("banner", function()
        local f = CreateFrame("Frame", nil, child)
        f:SetHeight(150)
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture(O.Tex("camp_scene"))
        bg:SetTexCoord(0, 1, 0.08, 0.92)
        local shade = f:CreateTexture(nil, "BORDER")
        shade:SetAllPoints()
        shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.55), CreateColor(0, 0, 0, 0))
        O.Frame(f, { corner = 28 })
        local logo = f:CreateTexture(nil, "ARTWORK")
        logo:SetSize(56, 56)
        logo:SetPoint("LEFT", 18, 6)
        logo:SetTexture(Theme.LOGO)
        local hi = O.Title(f, 20, TC.title)
        hi:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, -6)
        hi:SetPoint("RIGHT", -16, 0)
        f.hi = hi
        local sub = Theme.Text(f, 11, "regular", TC.text)
        sub:SetPoint("TOPLEFT", hi, "BOTTOMLEFT", 0, -6)
        sub:SetPoint("RIGHT", -16, 0)
        sub:SetWordWrap(true)
        f.sub = sub
        local fire = O.Embers(f, 16, 120, 140)
        fire:SetPoint("BOTTOM", 60, 0)
        return f
    end)
    banner:SetParent(child)
    banner:ClearAllPoints()
    banner:SetPoint("TOPLEFT", 12, y)
    banner:SetPoint("TOPRIGHT", -12, y)
    local name = UnitName and UnitName("player") or ""
    banner.hi:SetText(T("Bienvenue, ", "Welcome, ") .. (name or ""))
    banner.sub:SetText(string.format(T("TomoMod Forever %s. Ton grimoire : chaque élément de l'interface, un sceau pour l'allumer.",
        "TomoMod Forever %s. Your grimoire: every element of the interface, one seal to light it."), tostring(TMF.version or "")))
    SlideIn(banner)
    y = y - 150 - 16

    -- chapters, with how much of each is lit
    local h = ListText(child, 15, "title", TC.title)
    h:SetPoint("TOPLEFT", 16, y)
    h:SetText(T("Tes chapitres", "Your chapters"))
    y = y - 26
    for _, ch in ipairs(Hub.CHAPTERS) do
        if ch.key ~= "home" and ch.key ~= "tools" then
            local on, total = Hub.Count(ch.key)
            if total > 0 then
                local r = ResultRow(child)
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", 12, y)
                r:SetPoint("TOPRIGHT", -12, y)
                r:SetHeight(34)
                r.t:SetText(Hub.ChapterName(ch))
                r.s:SetText(string.format(T("%d sur %d allumés", "%d of %d lit"), on, total))
                if not r.barBg then
                    r.barBg = r:CreateTexture(nil, "ARTWORK")
                    r.barBg:SetTexture(Theme.WHITE)
                    r.barBg:SetHeight(3)
                    r.barBg:SetPoint("BOTTOMLEFT", 12, 2)
                    r.barBg:SetPoint("BOTTOMRIGHT", -12, 2)
                    r.barFill = r:CreateTexture(nil, "ARTWORK", nil, 2)
                    r.barFill:SetTexture(Theme.WHITE)
                    r.barFill:SetHeight(3)
                    r.barFill:SetPoint("BOTTOMLEFT", r.barBg, "BOTTOMLEFT")
                end
                r.barBg:Show(); r.barFill:Show()
                r.barBg:SetColorTexture(TC.control[1], TC.control[2], TC.control[3], 1)
                local col = ch.color or O.GOLD
                r.barFill:SetColorTexture(col[1], col[2], col[3], 0.9)
                r.barFill:SetWidth(math.max(1, (width - 48) * (on / total)))
                r.onClick = function() C.SwitchCategory(ch.key) end
                y = y - 38
            end
        end
    end
    y = y - 10

    -- quick actions
    local acts = Misc("acts", function()
        local f = CreateFrame("Frame", nil, child)
        f:SetHeight(64)
        local defs = {
            { "wand", T("Feu de camp", "Campfire"), T("Relancer l'installation", "Run the setup again"), function() frame:Hide(); TMF.OpenInstaller(true) end },
            { "move", T("Mode édition", "Edit mode"), T("Déplacer les éléments", "Move the elements"), function() if TMF.EditMode then TMF.EditMode.Open() end end },
            { "sparkle", T("Nouveautés", "What's new"), T("Ce qui a changé", "What changed"), function() C.SwitchCategory("changelog") end },
        }
        f.btns = {}
        for i, d in ipairs(defs) do
            local b = Theme.Button(f, d[2], "secondary", nil, 30, d[4])
            b:SetIcon(d[1], 13)
            Theme.AttachTooltip(b, d[2], d[3], "ANCHOR_TOP")
            f.btns[i] = b
        end
        f:SetScript("OnSizeChanged", function(self, w)
            local bw = math.floor((w - 16) / 3)
            for i, b in ipairs(self.btns) do
                b:SetWidth(bw)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", (i - 1) * (bw + 8), 0)
            end
        end)
        return f
    end)
    acts:SetParent(child)
    acts:ClearAllPoints()
    acts:SetPoint("TOPLEFT", 12, y)
    acts:SetPoint("TOPRIGHT", -12, y)
    acts:SetHeight(34)
    y = y - 46

    local div = Misc("homediv", function() return O.Divider(child, 240) end)
    div:ClearAllPoints()
    div:SetPoint("TOP", child, "TOP", 0, y)
    y = y - 22

    local tip = TIPS[math.random(1, #TIPS)]
    local tl = ListText(child, 10, "semi", O.GOLD_D)
    tl:SetPoint("TOPLEFT", 16, y)
    tl:SetText(string.upper(T("Astuce", "Tip")))
    y = y - 16
    local tt = ListText(child, 11, "regular", TC.textDim)
    tt:SetPoint("TOPLEFT", 16, y)
    tt:SetPoint("RIGHT", child, "RIGHT", -16, 0)
    tt:SetText(T(tip[1], tip[2]))
    y = y - 36
    return y
end

-- ---- Chapter ------------------------------------------------------------
local function SetAll(chapter, on)
    local LC = TomoMod_Lifecycle
    if LC and LC.BeginBatch then LC.BeginBatch() end
    for _, e in ipairs(Hub.List(chapter)) do
        if Hub.IsSwitch(e) and Hub.IsOn(e) ~= on then pcall(Hub.Set, e, on) end
    end
    if LC and LC.EndBatch then LC.EndBatch() end
    C.SwitchCategory(chapter)
end

local chapterHead
local function BuildChapter(child, width, chKey)
    local ch = Hub.CHAPTER_BY_KEY[chKey]
    local y = -14
    local title = ListText(child, 22, "title", TC.title)
    title:SetPoint("TOPLEFT", 16, y)
    title:SetText(Hub.ChapterName(ch))
    y = y - 30
    local d = ListText(child, 11, "regular", TC.textDim)
    d:SetPoint("TOPLEFT", 16, y)
    d:SetPoint("RIGHT", child, "RIGHT", -16, 0)
    d:SetText(ch.dfr and T(ch.dfr, ch.den) or "")
    y = y - 22

    local list = Hub.List(chKey)
    local switches = 0
    for _, e in ipairs(list) do if Hub.IsSwitch(e) then switches = switches + 1 end end
    if switches > 0 then
        local head = Misc("chhead", function()
            local f = CreateFrame("Frame", nil, child)
            f:SetHeight(26)
            f.count = Theme.Text(f, 10, "semi", O.GOLD_D)
            f.count:SetPoint("LEFT", 4, 0)
            f.none = Theme.Button(f, T("Tout éteindre", "All off"), "ghost", nil, 24, function() SetAll(f.ch, false) end)
            f.none:SetPoint("RIGHT", 0, 0)
            f.all = Theme.Button(f, T("Tout allumer", "All on"), "ghost", nil, 24, function() SetAll(f.ch, true) end)
            f.all:SetPoint("RIGHT", f.none, "LEFT", -4, 0)
            return f
        end)
        head:SetParent(child)
        head.ch = chKey
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", 12, y)
        head:SetPoint("TOPRIGHT", -12, y)
        chapterHead = head
        C._RefreshChapterHead = function()
            if not (chapterHead and chapterHead:IsShown()) then return end
            local on, total = Hub.Count(chapterHead.ch)
            chapterHead.count:SetText(string.upper(string.format(T("%d sur %d allumés", "%d of %d lit"), on, total)))
        end
        C._RefreshChapterHead()
        y = y - 30
    end
    local div = Misc("chdiv", function() return O.Divider(child, 260) end)
    div:ClearAllPoints()
    div:SetPoint("TOP", child, "TOP", 0, y)
    y = y - 18

    for i, e in ipairs(list) do
        local c = Card(child, e)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", 12, y)
        c:SetPoint("TOPRIGHT", -12, y)
        if Theme.Animated() then
            c:SetAlpha(0)
            C_Timer.After(math.min(i, 14) * 0.018, function()
                if c.entry == e then Theme.FadeTo(c, 1, 0.16) end
            end)
        else
            c:SetAlpha(1)
        end
        y = y - CARD_H - CARD_GAP
    end
    return y
end

-- ---- Search ------------------------------------------------------------
local function BuildSearch(child, width, q)
    local fq = Fold(q)
    local y = -14
    local title = ListText(child, 18, "title", TC.title)
    title:SetPoint("TOPLEFT", 16, y)
    title:SetText(T("Recherche", "Search"))
    y = y - 30
    local n = 0
    for _, e in ipairs(Hub.List()) do
        local hay = Fold(Hub.Name(e) .. " " .. Hub.Desc(e) .. " " .. e.fr .. " " .. e.en)
        if hay:find(fq, 1, true) then
            local c = Card(child, e)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", 12, y)
            c:SetPoint("TOPRIGHT", -12, y)
            c:SetAlpha(1)
            y = y - CARD_H - CARD_GAP
            n = n + 1
        end
    end
    -- settings found inside the pages
    local seen, rows = {}, 0
    local head
    for _, e in ipairs(index) do
        if rows >= 30 then break end
        if e.fold:find(fq, 1, true) then
            local d = PAGE_BY_KEY[e.page]
            local k = e.page .. "\1" .. e.fold
            if d and not seen[k] and PageVisible(d) then
                seen[k] = true
                if not head then
                    head = ListText(child, 10, "semi", O.GOLD_D)
                    head:SetPoint("TOPLEFT", 16, y - 6)
                    head:SetText(string.upper(T("Réglages", "Settings")))
                    y = y - 24
                end
                local r = ResultRow(child)
                if r.barBg then r.barBg:Hide(); r.barFill:Hide() end
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", 12, y)
                r:SetPoint("TOPRIGHT", -12, y)
                r:SetHeight(36)
                r.t:SetText(e.label)
                r.s:SetText(d.label)
                local hit = e
                r.onClick = function() C.JumpTo(hit) end
                y = y - 38
                rows = rows + 1
            end
        end
    end
    if n == 0 and rows == 0 then
        local none = ListText(child, 11, "regular", TC.textDim)
        none:SetPoint("TOPLEFT", 16, y)
        none:SetText(indexing and T("Recherche dans toutes les pages...", "Searching every page...") or T("Aucun résultat.", "No result."))
        y = y - 24
    end
    return y
end

local function RenderList()
    if not listScroll then return end
    ResetList()
    local child = listScroll.child
    local width = child:GetWidth() or (COMPACT_W - RAIL_W)
    local q = searchBox and searchBox:GetText() or ""
    local y
    if q ~= "" then
        y = BuildSearch(child, width, q)
    elseif view.kind == "home" then
        y = BuildHome(child, width)
    else
        y = BuildChapter(child, width, view.chapter)
    end
    Finish(child, y)
end
C._RenderList = RenderList

-- ---- Sheet ---------------------------------------------------------------
local sheetBits = {}

local function SheetEntryState()
    local e = sheetBits.entry
    if not e then return end
    if Hub.IsSwitch(e) then
        local on = Hub.IsOn(e)
        sheetBits.seal:Show()
        sheetBits.seal:SetOn(on, false)
        sheetBits.socket:SetDim(not on)
        sheetBits.state:SetText(on and T("Allumé", "On") or T("Éteint : ses réglages restent modifiables", "Off: its settings can still be changed"))
        Theme.SetColor(sheetBits.state, on and TC.good or TC.textFaint)
    else
        sheetBits.seal:Hide()
        sheetBits.socket:SetDim(false)
        sheetBits.state:SetText("")
    end
end

function C.ShowSheet(pageKey, e)
    if not frame then return end
    pageKey = ResolveKey(pageKey)
    if pageKey == "home" or Hub.CHAPTER_BY_KEY[pageKey] then return C.SwitchCategory(pageKey) end
    local def = PAGE_BY_KEY[pageKey]
    if not def then return end
    e = e or EntryForPage(pageKey)
    if W.CloseDropdowns then W.CloseDropdowns() end
    O.ClearHighlight()

    if current and current ~= pageKey then
        local old = built[current]
        if old and old.holder then old.holder:Hide() end
        local odef = PAGE_BY_KEY[current]
        if odef and odef.onHide then pcall(odef.onHide) end
    end

    view = { kind = "sheet", chapter = (e and e.ch) or ChapterOfPage(pageKey), page = pageKey }
    SetWide(true)
    listHost:Hide()
    sheet:Show()
    SlideIn(sheet)

    sheetBits.entry = e
    local ch = Hub.CHAPTER_BY_KEY[view.chapter]
    sheetBits.back:SetText(ch and Hub.ChapterName(ch) or T("Retour", "Back"))
    sheetBits.socket:SetIcon(e and Hub.Icon(e) or "Interface\\Icons\\INV_Misc_Book_09")
    sheetBits.title:SetText(e and Hub.Name(e) or def.label)
    sheetBits.desc:SetText(e and Hub.Desc(e) or (def.desc or ""))
    sheetBits.show:SetShown(e and e.locate ~= nil or false)
    sheetBits.adv:SetActive(K.AdvancedShown(pageKey))
    SheetEntryState()

    local entry = BuildPage(pageKey)
    current = pageKey
    GuiDB().lastPage = pageKey
    if entry and entry.holder then
        entry.holder:Show()
        SlideIn(entry.holder)
    end
    if def.onShow then pcall(def.onShow) end
    if crumb then crumb:SetText((ch and (Hub.ChapterName(ch) .. "  /  ") or "") .. (e and Hub.Name(e) or def.label)) end
    RefreshRail()
end

-- =====================================================================
-- NAVIGATION
-- =====================================================================
function C.SwitchCategory(key)
    if not frame then return end
    if W.CloseDropdowns then W.CloseDropdowns() end
    O.ClearHighlight()
    key = ResolveKey(key)
    if key == "home" or Hub.CHAPTER_BY_KEY[key] then
        if key == "home" then view = { kind = "home" } else view = { kind = "chapter", chapter = key } end
        GuiDB().lastPage = key
        if searchBox and searchBox:GetText() ~= "" then searchBox:SetText("") end
        ShowList()
        RenderList()
        if crumb then
            crumb:SetText(view.kind == "home" and T("Accueil", "Home") or Hub.ChapterName(Hub.CHAPTER_BY_KEY[key]))
        end
        RefreshRail()
        return
    end
    C.ShowSheet(key)
end

function C.RebuildCurrentPage()
    if not frame then return end
    -- [2.1.1] The sheet on screen is the truth: a page that is shown gets
    -- rebuilt even if view.kind drifted (see the search box note).
    local sheetOpen = current and sheet and sheet:IsShown()
    if not sheetOpen then
        RenderList()
        return
    end
    if view.kind ~= "sheet" then
        view = { kind = "sheet", chapter = view.chapter or ChapterOfPage(current), page = current }
    end
    local entry = built[current]
    if entry then Park(entry); built[current] = nil end
    local key = current
    current = nil
    C.ShowSheet(key, sheetBits.entry)
end

function C.InvalidateCategory(key)
    local entry = built[key]
    if not entry then
        if key == current then C.RebuildCurrentPage() end
        return
    end
    if key == current then C.RebuildCurrentPage() return end
    Park(entry)
    built[key] = nil
end

function C.InvalidatePanels()
    for key, entry in pairs(built) do
        if key ~= current then Park(entry); built[key] = nil end
    end
    indexedAll = false
    if frame and frame:IsShown() then
        C_Timer.After(0, function() C.RebuildCurrentPage() end)
    elseif current then
        local entry = built[current]
        if entry then Park(entry); built[current] = nil end
    end
    if C.RefreshFooter then C.RefreshFooter() end
end

-- Jump to a search hit: open the page, walk its tab bars, scroll, flash.
function C.JumpTo(e)
    C.ShowSheet(e.page)
    local entry = built[e.page]
    if not entry then return end
    for level, tk in ipairs(e.path or {}) do
        for _, wr in ipairs(entry.wrappers) do
            if wr.tabLevel == level and wr.HasTab and wr.HasTab(tk) and wr.SwitchTab then
                pcall(wr.SwitchTab, tk)
            end
        end
    end
    local region = e.region
    if not region then return end
    C_Timer.After(0.05, function()
        local p = region.GetParent and region:GetParent()
        local scroller
        while p do
            if p.child and p.UpdateScroll then scroller = p break end
            p = p.GetParent and p:GetParent()
        end
        if scroller and W.ScrollToFrame then
            W.ScrollToFrame(scroller, region, 30)
        elseif W.FlashHighlight then
            W.FlashHighlight(region)
        end
    end)
end

function C.RelayoutNav()
    RefreshRail()
    if frame and frame:IsShown() and view.kind ~= "sheet" then RenderList() end
end

TMF.Listen("HUB_CHANGED", function()
    if not (frame and frame:IsShown()) then return end
    RefreshRail()
    if view.kind == "sheet" then SheetEntryState() end
end)

-- =====================================================================
-- GHOST MODE
-- =====================================================================
local ghost = { alpha = 1, pressT = nil, onSlider = false }

local function IsInside(f, root)
    local depth = 0
    while f and depth < 30 do
        if f == root then return true end
        f = f.GetParent and f:GetParent()
        depth = depth + 1
    end
    return false
end

local function MouseFocus()
    if GetMouseFoci then
        local foci = GetMouseFoci()
        return foci and foci[1]
    end
    return GetMouseFocus and GetMouseFocus()
end

local function GhostTarget()
    if IsAltKeyDown() and not (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then
        return 0.10
    end
    if IsMouseButtonDown("LeftButton") then
        if ghost.pressT == nil then
            ghost.pressT = GetTime()
            local f = MouseFocus()
            ghost.onSlider = f and f.GetObjectType and IsInside(f, frame)
                and (f:GetObjectType() == "Slider"
                     or (f:GetParent() and f:GetParent().GetObjectType and f:GetParent():GetObjectType() == "Slider")) or false
        end
        if ghost.onSlider and GetTime() - ghost.pressT > 0.12 then return 0.22 end
    else
        ghost.pressT, ghost.onSlider = nil, false
    end
    if GuiDB().ghost == true and not frame:IsMouseOver()
        and not W._openDropdown
        and not (ColorPickerFrame and ColorPickerFrame:IsShown())
        and not (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then
        return 0.55
    end
    return 1
end

local function GhostUpdate(self, elapsed)
    local target = GhostTarget()
    local a = ghost.alpha
    if a ~= target then
        local step = (elapsed or 0.016) * 5
        if a < target then a = math.min(target, a + step) else a = math.max(target, a - step) end
        ghost.alpha = a
        self:SetAlpha(a)
    end
end

-- =====================================================================
-- FOOTER: profiles
-- =====================================================================
local function ProfileMenu(owner)
    local P = TomoMod_Profiles
    local EM = TMF.EditMode
    if not (P and P.GetProfileList and EM and EM.ShowMenu) then
        C.ShowSheet("profiles")
        return
    end
    if EM.menu and EM.menu:IsShown() and EM.menu._owner == owner then
        EM.HideMenu()
        return
    end
    local order = P.GetProfileList() or {}
    local active = P.GetActiveProfileName and P.GetActiveProfileName()
    local items = {}
    for _, name in ipairs(order) do
        items[#items + 1] = {
            text = name, icon = (name == active) and "check" or "profile",
            func = function()
                if name == active then return end
                if P.LoadNamedProfile(name) then
                    if C.InvalidatePanels then C.InvalidatePanels() end
                    if StaticPopupDialogs["TOMOMOD_PROFILE_RELOAD"] then
                        StaticPopup_Show("TOMOMOD_PROFILE_RELOAD")
                    else
                        StaticPopup_Show("TOMOMOD_MODULE_RELOAD")
                    end
                end
            end,
        }
    end
    items[#items + 1] = { text = T("Gérer les profils...", "Manage profiles..."), icon = "gear",
        func = function() C.ShowSheet("profiles") end }
    EM.ShowMenu(owner, items, T("Profil actif", "Active profile"))
    if EM.menu then
        EM.menu:ClearAllPoints()
        EM.menu:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 4)
        EM.menu:SetFrameStrata("FULLSCREEN_DIALOG")
        EM.menu:SetFrameLevel(frame:GetFrameLevel() + 50)
    end
end

function C.RefreshFooter()
    if not profileBtn then return end
    local P = TomoMod_Profiles
    local name = (P and P.GetActiveProfileName and P.GetActiveProfileName()) or "Default"
    profileBtn:SetText(T("Profil : ", "Profile: ") .. name)
    local LC = TomoMod_Lifecycle
    local pending = LC and LC.PendingReloadCount and LC.PendingReloadCount() or 0
    if reloadBtn then
        reloadBtn:SetShown((pending or 0) > 0)
        reloadBtn:SetActive((pending or 0) > 0)
    end
end

-- =====================================================================
-- CREATE
-- =====================================================================
local function CreateWindow()
    if frame then return end
    local db = GuiDB()

    frame = CreateFrame("Frame", "TomoModConfigFrame", UIParent)
    frame:SetWidth(COMPACT_W)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetFrameLevel(500)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetScale(db.scale or 1)
    frame:Hide()
    TomoMod_Utils.CloseOnEscape(frame)
    Theme.Shadow(frame, 22, 0.9)

    -- the spine
    rail = CreateFrame("Frame", nil, frame)
    rail:SetWidth(RAIL_W)
    O.Tile(rail, "leather", "BACKGROUND", -8)
    local railEdge = rail:CreateTexture(nil, "BORDER")
    railEdge:SetTexture(Theme.WHITE)
    railEdge:SetColorTexture(O.BRONZE[1], O.BRONZE[2], O.BRONZE[3], 0.9)
    railEdge:SetWidth(1)
    rail.edge = railEdge

    -- the page
    main = CreateFrame("Frame", nil, frame)
    O.Tile(main, "page", "BACKGROUND", -8, 1, 1, 1, 0.97)
    O.Frame(main, { corner = 38, inset = 2 })

    ApplyDock()
    railEdge:ClearAllPoints()
    if db.side == "left" then
        railEdge:SetPoint("TOPRIGHT"); railEdge:SetPoint("BOTTOMRIGHT")
    else
        railEdge:SetPoint("TOPLEFT"); railEdge:SetPoint("BOTTOMLEFT")
    end

    -- rail: logo, chapters, tools
    local logo = rail:CreateTexture(nil, "ARTWORK")
    logo:SetSize(44, 44)
    logo:SetPoint("TOP", 0, -12)
    logo:SetTexture(Theme.LOGO)
    local prev
    for i, ch in ipairs(Hub.CHAPTERS) do
        local b = RailButton(rail, ch)
        if i == 1 then b:SetPoint("TOP", logo, "BOTTOM", 0, -10) else b:SetPoint("TOP", prev, "BOTTOM", 0, -2) end
        prev = b
        railButtons[i] = b
    end

    local function RailTool(icon, tipT, tipB, fn)
        local b = Theme.IconButton(rail, icon, 34, fn, tipT, tipB)
        return b
    end
    local close = RailTool("close", T("Fermer", "Close"), T("Échap", "Escape"), function() frame:Hide() end)
    close:SetPoint("BOTTOM", 0, 10)
    local side = RailTool("anchor", T("Côté de l'écran", "Screen side"),
        T("Range le grimoire contre le bord gauche ou droit de l'écran.", "Docks the Grimoire against the left or right edge of the screen."),
        function()
            local d = GuiDB()
            d.side = (d.side == "left") and "right" or "left"
            ApplyDock()
            railEdge:ClearAllPoints()
            if d.side == "left" then
                railEdge:SetPoint("TOPRIGHT"); railEdge:SetPoint("BOTTOMRIGHT")
            else
                railEdge:SetPoint("TOPLEFT"); railEdge:SetPoint("BOTTOMLEFT")
            end
            RefreshRail()
        end)
    side:SetPoint("BOTTOM", close, "TOP", 0, 2)
    local ghostBtn = RailTool("eye", T("Voir à travers", "See-through"),
        T("Activé : le grimoire s'estompe quand ta souris en sort.\nToujours : il s'efface quand tu tires un curseur ou maintiens Alt.",
          "On: the Grimoire fades when your mouse leaves it.\nAlways: it fades while you drag a slider or hold Alt."),
        function(self)
            local d = GuiDB()
            d.ghost = d.ghost ~= true
            self:SetActive(d.ghost)
        end)
    ghostBtn:SetPoint("BOTTOM", side, "TOP", 0, 2)
    ghostBtn:SetActive(db.ghost == true)
    local camp = RailTool("wand", T("Feu de camp", "Campfire"),
        T("Relance l'installation : complète, découverte ou à la carte.", "Run the setup again: full, discovery or custom."),
        function() frame:Hide(); TMF.OpenInstaller(true) end)
    camp:SetPoint("BOTTOM", ghostBtn, "TOP", 0, 2)
    local edit = RailTool("move", T("Mode édition", "Edit mode"),
        T("Déplace et aligne chaque élément. Le grimoire revient ensuite.\n/tmf edit", "Move and align every element. The Grimoire comes back afterwards.\n/tmf edit"),
        function() local EM = TMF.EditMode; if EM then EM.Toggle() end end)
    edit:SetPoint("BOTTOM", camp, "TOP", 0, 6)

    -- header: title line and search
    local head = CreateFrame("Frame", nil, main)
    -- [2.1.0 fix] Clear of the filigree corners.
    head:SetPoint("TOPLEFT", 24, -12)
    head:SetPoint("TOPRIGHT", -24, -12)
    head:SetHeight(HEAD_H - 14)
    local brand = O.Title(head, 15, TC.title)
    brand:SetPoint("TOPLEFT", 8, -6)
    brand:SetText("TomoMod |cffc9a252Forever|r")
    local ver = Theme.Text(head, 9, "regular", TC.textFaint)
    ver:SetPoint("LEFT", brand, "RIGHT", 8, -1)
    ver:SetText(string.format((L and L["wn_version"]) or "Version %s", tostring(TMF.version)))
    crumb = Theme.Text(head, 10, "regular", TC.textDim)
    crumb:SetPoint("TOPRIGHT", -8, -8)
    crumb:SetJustifyH("RIGHT")

    local sw = CreateFrame("Frame", nil, head)
    sw:SetHeight(30)
    sw:SetPoint("BOTTOMLEFT", -10, 4)
    sw:SetPoint("BOTTOMRIGHT", 10, 4)
    local _, swEdge = Theme.Panel(sw, TC.control, TC.border, 0.9)
    local sIcon = Theme.IconTexture(sw, "search", 13, TC.textFaint)
    sIcon:SetPoint("LEFT", 10, 0)
    searchBox = CreateFrame("EditBox", nil, sw)
    searchBox:SetPoint("TOPLEFT", 30, 0)
    searchBox:SetPoint("BOTTOMRIGHT", -26, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetFont(FONT, 11, "")
    searchBox:SetTextColor(TC.text[1], TC.text[2], TC.text[3], 1)
    local ph = Theme.Text(searchBox, 11, "regular", TC.textFaint)
    ph:SetPoint("LEFT", 0, 0)
    ph:SetText(T("Chercher un élément ou un réglage...", "Search an element or a setting..."))
    local clr = Theme.IconButton(sw, "close", 22, function() searchBox:SetText(""); searchBox:ClearFocus() end)
    clr:SetPoint("RIGHT", -4, 0)
    clr:Hide()
    -- [2.1.1] WoW fires OnTextChanged on an EditBox's first show (and on any
    -- SetText), even when the text did not change. The empty-text branch used
    -- to turn view.kind into "chapter" while a sheet was still on screen: from
    -- then on K.RefreshPage() only redrew the hidden list, so every page that
    -- rebuilds itself (healer indicators: class, Party/Raid, spell ticks)
    -- looked frozen. Only a real change of text acts, and clearing the field
    -- never touches a sheet that is still open.
    local lastSearch = ""
    searchBox:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        ph:SetShown(txt == "")
        clr:SetShown(txt ~= "")
        if txt == lastSearch then return end
        lastSearch = txt
        if txt ~= "" then
            if view.kind == "sheet" then ShowList() end
            if not indexedAll then IndexEverything(function() if (searchBox:GetText() or "") ~= "" then RenderList() end end) end
        elseif view.kind == "sheet" then
            if current and sheet and sheet:IsShown() then return end
            view = { kind = "chapter", chapter = view.chapter }
        end
        RenderList()
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEditFocusGained", function() swEdge:SetColor(O.GOLD_D, 1); Theme.SetColor(sIcon, O.GOLD) end)
    searchBox:SetScript("OnEditFocusLost", function() swEdge:SetColor(TC.border, 1); Theme.SetColor(sIcon, TC.textFaint) end)

    -- body
    local body = CreateFrame("Frame", nil, main)
    body:SetPoint("TOPLEFT", 10, -HEAD_H)
    body:SetPoint("BOTTOMRIGHT", -10, FOOT_H + 6)

    listHost = CreateFrame("Frame", nil, body)
    listHost:SetAllPoints(body)
    listScroll = W.CreateScrollPanel(listHost)

    sheet = CreateFrame("Frame", nil, body)
    sheet:SetAllPoints(body)
    sheet:Hide()
    local sh = CreateFrame("Frame", nil, sheet)
    sh:SetPoint("TOPLEFT", 0, 0)
    sh:SetPoint("TOPRIGHT", 0, 0)
    sh:SetHeight(104)
    local shBg = sh:CreateTexture(nil, "BACKGROUND")
    shBg:SetAllPoints()
    shBg:SetTexture(Theme.WHITE)
    shBg:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(O.GOLD[1], O.GOLD[2], O.GOLD[3], 0.06))
    local back = Theme.Button(sh, "", "ghost", nil, 24, function()
        C.SwitchCategory(view.chapter or "home")
    end)
    back:SetIcon("chev_left", 11)
    back:SetPoint("TOPLEFT", 2, -2)
    sheetBits.back = back
    local socket = O.Socket(sh, 54)
    socket:SetPoint("TOPLEFT", 8, -32)
    sheetBits.socket = socket
    local title = O.Title(sh, 20, TC.title)
    title:SetPoint("TOPLEFT", socket, "TOPRIGHT", 12, -2)
    title:SetPoint("RIGHT", sh, "RIGHT", -200, 0)
    sheetBits.title = title
    local desc = Theme.Text(sh, 11, "regular", TC.textDim)
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    desc:SetPoint("RIGHT", sh, "RIGHT", -200, 0)
    desc:SetWordWrap(true)
    sheetBits.desc = desc
    local state = Theme.Text(sh, 10, "semi", TC.good)
    state:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -6)
    sheetBits.state = state
    local seal = O.Seal(sh, 46, function(want)
        local e = sheetBits.entry
        if not e then return false end
        local rep = Hub.Set(e, want)
        if rep and rep.unavailable then return false end
        if rep and rep.needsReload then
            K.Toast(T("Pris en compte après un rechargement", "Takes effect after a reload"), 1, 0.55, 0.3)
        end
        C_Timer.After(0, function() SheetEntryState(); RefreshRail(); C.RefreshFooter() end)
    end)
    seal:SetPoint("TOPRIGHT", -16, -34)
    sheetBits.seal = seal
    local adv = Theme.Button(sh, T("Plus de réglages", "More settings"), "secondary", nil, 26, function(self)
        if not current then return end
        local on = not K.AdvancedShown(current)
        K.SetAdvanced(current, on)
        self:SetActive(on)
    end)
    adv:SetIcon("filter", 12)
    adv:SetPoint("TOPRIGHT", seal, "TOPLEFT", -14, 4)
    Theme.AttachTooltip(adv, T("Plus de réglages", "More settings"),
        T("Montre ou replie les réglages avancés de cette page.", "Shows or folds the advanced settings of this page."), "ANCHOR_BOTTOM")
    sheetBits.adv = adv
    local show = Theme.Button(sh, T("Montre-moi", "Show me"), "ghost", nil, 26, function()
        local e = sheetBits.entry
        if e and e.locate then K.Locate(e.locate, Hub.Name(e)) end
    end)
    show:SetIcon("eye", 12)
    show:SetPoint("TOP", adv, "BOTTOM", 0, -4)
    sheetBits.show = show
    local shDiv = O.Divider(sh, 300)
    shDiv:SetPoint("BOTTOM", 0, 2)

    -- Fixed width: pages lay their rows out at the width they are built
    -- for, and the search builds them while the book is still narrow.
    pageHost = CreateFrame("Frame", nil, sheet)
    pageHost:SetPoint("TOPLEFT", 0, -108)
    pageHost:SetPoint("BOTTOMLEFT", 0, 0)
    pageHost:SetWidth(EXPANDED_W - RAIL_W - 20)

    -- footer
    local foot = CreateFrame("Frame", nil, main)
    foot:SetPoint("BOTTOMLEFT", 10, 8)
    foot:SetPoint("BOTTOMRIGHT", -10, 8)
    foot:SetHeight(FOOT_H - 4)
    local fdiv = Theme.Divider(foot, false, TC.border)
    fdiv:SetPoint("TOPLEFT"); fdiv:SetPoint("TOPRIGHT")
    profileBtn = Theme.Button(foot, T("Profil : ", "Profile: "), "ghost", nil, 26, function(self) ProfileMenu(self) end)
    profileBtn:SetIcon("profile", 13)
    profileBtn:SetPoint("LEFT", 0, -2)
    reloadBtn = Theme.Button(foot, T("Recharger", "Reload"), "primary", nil, 26, function() TomoMod_SecureReload.Reload() end)
    TomoMod_SecureReload.Attach(reloadBtn)
    reloadBtn:SetIcon("reload", 12)
    reloadBtn:SetPoint("RIGHT", 0, -2)
    reloadBtn:Hide()
    Theme.AttachTooltip(reloadBtn, T("Recharger l'interface", "Reload the UI"),
        T("Certains éléments allumés ou éteints attendent un rechargement.", "Some elements you switched wait for a reload."), "ANCHOR_TOP")
    local toast = Theme.Text(foot, 10, "semi", O.GOLD)
    toast:SetPoint("CENTER", 20, -2)
    toast:Hide()
    K.SetToastHost(toast)

    local LC = TomoMod_Lifecycle
    if LC and LC.OnPendingChanged then LC.OnPendingChanged(function() C.RefreshFooter() end) end

    frame:SetScript("OnShow", function(self)
        C.isOpen = true
        ApplyDock()
        self:SetFrameStrata("FULLSCREEN_DIALOG")
        self:SetFrameLevel(500)
        ghost.alpha = 1
        self:SetAlpha(1)
        self:SetScript("OnUpdate", GhostUpdate)
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
        if Theme.Animated() then
            self:SetAlpha(0)
            ghost.alpha = 0
        end
        if view.kind == "sheet" and current then
            local def = PAGE_BY_KEY[current]
            if def and def.onShow then pcall(def.onShow) end
        else
            C.SwitchCategory(view.kind == "chapter" and view.chapter or "home")
        end
        C.RefreshFooter()
        RefreshRail()
    end)
    frame:SetScript("OnHide", function()
        C.isOpen = false
        frame:SetScript("OnUpdate", nil)
        O.ClearHighlight()
        if W.CloseDropdowns then W.CloseDropdowns() end
        if GameTooltip then GameTooltip:Hide() end
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_CLOSE then PlaySound(SOUNDKIT.IG_SPELLBOOK_CLOSE) end
        local EM = TMF.EditMode
        if EM and EM.HideMenu and not EM.active then EM.HideMenu() end
        local def = current and PAGE_BY_KEY[current]
        if def and def.onHide then pcall(def.onHide) end
        K.PartyPreview(false)
        K.RaidPreview(false)
        K.CastPreview(false)
        if TomoMod_Profiles and TomoMod_Profiles.AutoSaveActiveProfile then
            TomoMod_Profiles.AutoSaveActiveProfile()
        end
    end)
end

-- =====================================================================
-- PUBLIC API
-- =====================================================================
local function Ensure()
    if not TomoModForeverDB then
        print("|cffff0000TomoMod|r " .. ((L and L["msg_db_not_init"]) or "DB not initialized"))
        return false
    end
    if not frame then
        local PF = TomoMod_Perf
        if PF and PF.Measure then PF.Measure("window", CreateWindow) else CreateWindow() end
    end
    return true
end

function C.Toggle()
    if not Ensure() then return end
    if frame:IsShown() then frame:Hide() else frame:Show() end
end

function C.Show()
    if not Ensure() then return end
    if not frame:IsShown() then frame:Show() end
end

function C.Hide()
    if frame and frame:IsShown() then frame:Hide() end
end

function C.OpenCategory(key)
    if not Ensure() then return end
    if not frame:IsShown() then
        -- Land straight on the asked page, not on the last one first.
        view = { kind = "home" }
        frame:Show()
    end
    if key then C.SwitchCategory(key) end
end

function C.OpenComfortPage(key) C.OpenCategory(key) end

function C.SetSearch(text)
    if not searchBox then return end
    searchBox:SetText(text or "")
end
C.RunSearch = C.SetSearch

-- The 1.x Studios are gone; old callers land on the matching page.
local STUDIO_TO_PAGE = {
    astral = "uf_player", group = "party", resourcecast = "resources", cooldown = "spellbars",
}
local ARG_TO_PAGE = {
    party = "party", raid = "raid", healer = "healer", nameplate = "nameplates",
    cast = "castbar", resources = "resources", bossframe = "uf_boss",
    player = "uf_player", target = "uf_target", targettarget = "uf_targettarget",
    focus = "uf_focus", pet = "uf_pet",
}
function C.OpenStudio(key, arg)
    C.OpenCategory((arg and ARG_TO_PAGE[arg]) or STUDIO_TO_PAGE[key] or "home")
    return true
end
function TomoMod_OpenCooldownStudio() return C.OpenStudio("cooldown") end

function C.ApplyGUIScale()
    if not frame then return end
    frame:SetScale(GuiDB().scale or 1)
    SetWide(view.kind == "sheet")
    Theme.RefreshPixels()
end

function C.ResetGUISize()
    local d = GuiDB()
    d.scale, d.side = nil, nil
    if frame then
        frame:SetScale(1)
        ApplyDock()
        SetWide(view.kind == "sheet")
        Theme.RefreshPixels()
    end
end

-- Coming back from the edit mode: the footer may show a new profile
-- state, and a page that drew positions may be stale.
TMF.Listen("EDITMODE_CLOSED", function()
    if frame and frame:IsShown() and C.RefreshFooter then C.RefreshFooter() end
end)
