-- =====================================================================
-- ConfigUI.lua -- the TomoModForever 2.0 settings window
-- ---------------------------------------------------------------------
--   header    logo | search | Simple / Expert | edit mode, see-through,
--             dock, close
--   sidebar   sections with icons, pages; assistant and reload below
--   content   the page (built on first open, cached)
--   footer    profile switcher | toast | where you are
--
-- Every setting is applied live (Config/Kit.lua). The window steps aside
-- for the edit mode and comes back after it. Ghost mode: the window
-- fades while a slider is dragged, while Alt is held, and (optionally)
-- while the mouse is away, so the interface behind stays visible.
-- =====================================================================

local L = TomoMod_L
local W = TomoMod_Widgets
local K = TomoMod_Kit
local T = K.T
local Theme = TomoMod_Theme
local TC = Theme.C
local TMF = TomoModForever

TomoMod_Config = TomoMod_Config or {}
local C = TomoMod_Config

local FONT = Theme.FONT

StaticPopupDialogs["TOMOMOD_MODULE_RELOAD"] = StaticPopupDialogs["TOMOMOD_MODULE_RELOAD"] or {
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
    OnAccept = function() ReloadUI() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- =====================================================================
-- LAYOUT
-- =====================================================================
local DEF_W, DEF_H   = 980, 680
local MIN_W, MIN_H   = 780, 500
local MAX_W, MAX_H   = 1600, 1150
local NAV_W          = 228
local HEADER_H       = 54
local FOOTER_H       = 34
local NAV_ITEM_H     = 26
local NAV_HEAD_H     = 30
local SIDE_FOOT_H    = 74

-- =====================================================================
-- PAGES
-- =====================================================================
local SECTIONS = {
    { key = "home",      label = nil,                                 icon = "home" },
    { key = "frames",    label = T("Mes cadres", "My frames"),        icon = "frames" },
    { key = "group",     label = T("Groupe & raid", "Party & raid"),  icon = "group" },
    { key = "combat",    label = T("Combat", "Combat"),               icon = "combat" },
    { key = "adventure", label = T("Aventure", "Adventure"),          icon = "adventure" },
    { key = "interface", label = T("Interface", "Interface"),         icon = "interface" },
    { key = "comfort",   label = T("Confort", "Comfort"),             icon = "comfort" },
    { key = "tools",     label = T("Outils", "Tools"),                icon = "tools" },
}
local SECTION_BY_KEY = {}
for _, s in ipairs(SECTIONS) do SECTION_BY_KEY[s.key] = s end
local DEFAULT_COLLAPSED = { adventure = true, interface = true, comfort = true }

local function LegacyPanel(globalName)
    return function(parent)
        local fn = _G[globalName]
        if fn then return fn(parent) end
    end
end

-- QOL tabs become individual pages: build the QOL tab panel starting on
-- the wanted tab, then hide its own tab bar.
local function QOLPage(tabKey)
    return function(parent)
        local fn = _G.TomoMod_ConfigPanel_QOL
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

local LEGACY = {
    { key = "cdm",         section = "combat",    label = T("Gestionnaire de recharges", "Cooldown manager"), build = LegacyPanel("TomoMod_ConfigPanel_CooldownManager"), kw = "cdm cooldown manager blizzard essentiels utilitaires",
      desc = T("Les recharges de Blizzard, rangées dans des conteneurs TMF.", "Blizzard's cooldowns, laid out in TMF holders.") },
    { key = "damagemeter", section = "combat",    label = T("Compteur de dégâts", "Damage meter"), build = LegacyPanel("TomoMod_ConfigPanel_DamageMeter"), kw = "damage meter dps hps degats soins recap", noCache = true,
      desc = T("Dégâts, soins et récapitulatifs de combat (/tdm).", "Damage, healing and fight recaps (/tdm).") },
    { key = "general",     section = "interface", label = T("Général", "General"), build = LegacyPanel("TomoMod_ConfigPanel_General"), kw = "general minimap minicarte infos curseur echelle",
      desc = T("Minicarte, panneau d'infos, curseur et ancres des fenêtres de Blizzard.", "Minimap, info panel, cursor and Blizzard window anchors.") },
    { key = "skins",       section = "interface", label = T("Apparence", "Skins"), build = LegacyPanel("TomoMod_ConfigPanel_Skins"), kw = "skins apparence chat sacs bags tooltip infobulles menu quetes",
      desc = T("Discussion, sacs, infobulles, suivi des quêtes et menus aux couleurs de Forever.", "Chat, bags, tooltips, quest tracker and menus in Forever's colours.") },
    { key = "sound",       section = "interface", label = T("Son", "Sound"), build = LegacyPanel("TomoMod_ConfigPanel_Sound"), kw = "son sound audio heroisme bloodlust",
      desc = T("Le son joué quand Furie sanguinaire ou Héroïsme est lancé.", "The sound played when Bloodlust or Heroism goes off.") },
    { key = "automations", section = "comfort",   label = T("Automatisations", "Automations"), build = QOLPage("automations"), kw = "auto automatisation invitation invocation suppression texte combat",
      desc = T("Ce que TMF peut faire pour toi, une option à la fois.", "What TMF can do for you, one option at a time.") },
    { key = "cinematic",   section = "comfort",   label = T("Cinématiques", "Cinematics"), build = QOLPage("cinematic"), kw = "cinematique skip passer" },
    { key = "autoquest",   section = "comfort",   label = T("Quêtes auto", "Auto quests"), build = QOLPage("autoquest"), kw = "quete quest auto accepter rendre" },
    { key = "merchant",    section = "comfort",   label = T("Marchand", "Merchant"), build = QOLPage("merchant"), kw = "marchand vendeur reparer vendre gris" },
    { key = "waypoint",    section = "comfort",   label = T("Point de route", "Waypoint"), build = QOLPage("waypoint"), kw = "waypoint navigation fleche" },
    { key = "rarealert",   section = "comfort",   label = T("Alertes rares", "Rare alerts"), build = QOLPage("rarealert"), kw = "rare alerte" },
    { key = "companion",   section = "comfort",   label = T("Compagnon", "Companion"), build = QOLPage("companion"), kw = "companion compagnon familier" },
    { key = "cvaropt",     section = "comfort",   label = T("Optimisation (CVars)", "Optimisation (CVars)"), build = QOLPage("cvaropt"), kw = "cvar optimisation performance fps" },
    { key = "bagmicro",    section = "comfort",   label = T("Sacs & micro-menu", "Bags & micro menu"), build = QOLPage("bagmicro"), kw = "sacs bags micro menu" },
    { key = "profiles",    section = "tools",     label = T("Profils", "Profiles"), build = LegacyPanel("TomoMod_ConfigPanel_Profiles"), kw = "profil profile import export sauvegarde backup reset", noCache = true,
      desc = T("Profils nommés, par spécialisation ou par contenu, import, export et sauvegardes.", "Named profiles, per specialisation or content, import, export and backups.") },
    { key = "changelog",   section = "tools",     label = T("Nouveautés", "What's new"), build = LegacyPanel("TomoMod_ConfigPanel_Changelog"), kw = "changelog nouveautes version", noCache = true },
    { key = "diagnostics", section = "tools",     label = T("Diagnostics", "Diagnostics"), build = LegacyPanel("TomoMod_ConfigPanel_Diagnostics"), kw = "diagnostic debug erreurs performance", noCache = true,
      visible = function() return K.Expert() end, fallback = "profiles" },
}

local PAGES, PAGE_BY_KEY = {}, {}

local function AddPage(def)
    if PAGE_BY_KEY[def.key] then return end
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
    interface = "general", comfort = "automations", qol = "automations",
    tools = "profiles", layout = "editmode", movers = "editmode", edit = "editmode",
    unitframes = "uf_player", units = "uf_player", player = "uf_player",
    target = "uf_target", focus = "uf_focus", pet = "uf_pet", targettarget = "uf_targettarget",
    bossframe = "uf_boss", boss = "uf_boss",
    castbars = "castbar", cast = "castbar", combat = "castbar",
    resources = "resources",
    partyframes = "party", raidframes = "raid", healers = "healer", group = "party",
    cdforge = "spellbars", cooldown = "spellbars", cooldownforge = "spellbars",
    nameplate = "nameplates",
    leveling = "xpedge", levelingbar = "xpedge", xp = "xpedge",
}

local function PageVisible(def)
    if not (def and def.visible) then return true end
    local ok, v = pcall(def.visible)
    return not ok or v and true or false
end

local function ResolveKey(key)
    if type(key) ~= "string" then return "home" end
    local k = PAGE_BY_KEY[key] and key
    if not k then
        local a = ALIASES[key] or ALIASES[key:lower()]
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

-- =====================================================================
-- STATE
-- =====================================================================
local frame, content, navScroll, navChild, searchBox, crumb, profileBtn, reloadBtn
local built = {}            -- [key] = { holder, panel, wrappers }
local current               -- current page key
local navRows = {}          -- [key] = row button
local navHeads = {}         -- [section] = header button
local resultRows = {}
local bin

local function GuiDB() return K.GuiDB() end

local function Bin()
    if not bin then
        bin = CreateFrame("Frame", nil, UIParent)
        bin:Hide()
    end
    return bin
end

local function Park(entry)
    if not entry then return end
    if entry.holder then
        entry.holder:Hide()
        entry.holder:ClearAllPoints()
        entry.holder:SetParent(Bin())
    end
end

-- =====================================================================
-- SEARCH INDEX
-- Widgets call W._RegisterSearchEntry(label, region, kind) while they
-- are built; only builds this shell starts are recorded.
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
-- PAGE HEADER for the older panels (the builder pages draw their own)
-- =====================================================================
local function LegacyHeader(holder, def)
    local head = CreateFrame("Frame", nil, holder)
    head:SetPoint("TOPLEFT", 12, -12)
    head:SetPoint("TOPRIGHT", -12, -12)
    local sec = SECTION_BY_KEY[def.section]
    local kicker = Theme.Text(head, 10, "semi", TC.accent)
    kicker:SetPoint("TOPLEFT", 4, 0)
    kicker:SetText(string.upper(sec and sec.label or ""))
    local title = Theme.Text(head, 19, "semi", TC.text)
    title:SetPoint("TOPLEFT", kicker, "BOTTOMLEFT", 0, -4)
    title:SetText(def.label)
    local h = 44
    if def.desc then
        local d = Theme.Text(head, 11, "regular", TC.textDim)
        d:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
        d:SetPoint("RIGHT", head, "RIGHT", -4, 0)
        d:SetWordWrap(true)
        d:SetText(def.desc)
        h = h + 22
    end
    head:SetHeight(h)
    local line = Theme.Divider(head, false, TC.border)
    line:SetPoint("BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", 0, 0)
    return h + 22
end

-- =====================================================================
-- PAGE BUILD / SWITCH
-- =====================================================================
local function BuildPage(key)
    local def = PAGE_BY_KEY[key]
    if not def then return nil end
    local entry = built[key]
    if entry and not def.noCache then return entry end
    if entry then Park(entry); built[key] = nil end

    local holder = CreateFrame("Frame", nil, content)
    holder:SetAllPoints(content)
    holder:Hide()

    local body = holder
    if def.legacy then
        local top = LegacyHeader(holder, def)
        body = CreateFrame("Frame", nil, holder)
        body:SetPoint("TOPLEFT", 0, -top)
        body:SetPoint("BOTTOMRIGHT")
    end

    if W.SetPanelContext then W.SetPanelContext(nil) end
    if W.SetBuildContext then W.SetBuildContext(key, def.label) end
    if W._RestoreTabPath then W._RestoreTabPath({}) end

    local wrappers = {}
    buildingPage = key
    W._ghostSink = wrappers
    local PF = TomoMod_Perf
    local ok, panel
    if PF and PF.Measure then
        ok, panel = PF.Measure("page " .. key, pcall, def.build, body)
    else
        ok, panel = pcall(def.build, body)
    end
    W._ghostSink = nil
    buildingPage = nil

    if not ok then
        local h = geterrorhandler and geterrorhandler()
        if h then pcall(h, "TomoModForever GUI " .. key .. ": " .. tostring(panel)) end
        local err = Theme.Text(body, 11, "regular", TC.bad)
        err:SetPoint("TOPLEFT", 16, -16)
        err:SetPoint("RIGHT", -16, 0)
        err:SetWordWrap(true)
        err:SetText(T("Cette page n'a pas pu s'ouvrir : ", "This page failed to open: ") .. tostring(panel))
        panel = nil
    elseif panel then
        if panel:GetParent() ~= body then panel:SetParent(body) end
        panel:ClearAllPoints()
        panel:SetAllPoints(body)
    end

    entry = { holder = holder, panel = panel, wrappers = wrappers }
    built[key] = entry
    return entry
end

-- Builds every lazy tab of a page once, so search can see it.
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

local RelayoutNav   -- defined with the sidebar below

local function SetCrumb(def)
    if not crumb then return end
    local sec = SECTION_BY_KEY[def.section]
    if sec and sec.label then
        crumb:SetText(Theme.Colorize(sec.label .. "  /  ", TC.textFaint) .. def.label)
    else
        crumb:SetText(def.label)
    end
end

function C.SwitchCategory(key)
    if not frame then return end
    if W.CloseDropdowns then W.CloseDropdowns() end
    key = ResolveKey(key)
    local def = PAGE_BY_KEY[key]

    if current and current ~= key then
        local old = built[current]
        if old and old.holder then old.holder:Hide() end
        local odef = PAGE_BY_KEY[current]
        if odef and odef.onHide then pcall(odef.onHide) end
    end

    -- The section of the open page stays unfolded.
    local col = GuiDB().collapsed
    if col and def.section and col[def.section] then col[def.section] = false end

    local entry = BuildPage(key)
    current = key
    GuiDB().lastPage = key
    if entry and entry.holder then
        entry.holder:Show()
        if K.Animated() then
            entry.holder:SetAlpha(0)
            Theme.FadeTo(entry.holder, 1, 0.14)
        end
    end
    if def.onShow then pcall(def.onShow) end
    SetCrumb(def)
    if RelayoutNav then RelayoutNav() end
end

function C.RebuildCurrentPage()
    if not (frame and current) then return end
    local entry = built[current]
    if entry then Park(entry); built[current] = nil end
    local key = current
    current = nil
    C.SwitchCategory(key)
end

function C.InvalidateCategory(key)
    local entry = built[key]
    if not entry then return end
    if key == current then C.RebuildCurrentPage() return end
    Park(entry)
    built[key] = nil
end

function C.InvalidatePanels()
    for key, entry in pairs(built) do
        if key ~= current then Park(entry); built[key] = nil end
    end
    indexedAll = false
    if frame and frame:IsShown() and current then
        C_Timer.After(0, function() C.RebuildCurrentPage() end)
    elseif current then
        local entry = built[current]
        if entry then Park(entry); built[current] = nil end
    end
    if C.RefreshFooter then C.RefreshFooter() end
end

-- Jump to a search hit: open the page, walk its tab bars, scroll, flash.
local function JumpTo(e)
    C.SwitchCategory(e.page)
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

-- =====================================================================
-- SIDEBAR
-- =====================================================================
local function NavRow(parent, def)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(NAV_ITEM_H)
    local bg = Theme.Fill(b, TC.hover, "BACKGROUND", -6, 0)
    local bar = b:CreateTexture(nil, "ARTWORK")
    bar:SetTexture(Theme.WHITE)
    bar:SetWidth(2)
    bar:SetPoint("TOPLEFT", 0, -4)
    bar:SetPoint("BOTTOMLEFT", 0, 4)
    Theme.SetColor(bar, TC.accent)
    bar:Hide()
    local home = def.section == "home"
    local icon
    if home then
        icon = Theme.IconTexture(b, "home", 14, TC.textDim)
        icon:SetPoint("LEFT", 14, 0)
    end
    local t = Theme.Text(b, 11, "regular", TC.text)
    t:SetPoint("LEFT", 36, 0)
    t:SetPoint("RIGHT", -10, 0)
    t:SetText(def.label)
    b.SetActive = function(_, on)
        bar:SetShown(on)
        if on then
            Theme.SetColor(bg, TC.accent, 0.10)
            Theme.SetColor(t, TC.accentHi)
            if icon then Theme.SetColor(icon, TC.accentHi) end
            Theme.SetFont(t, 11, "semi")
        else
            Theme.SetColor(bg, TC.hover, 0)
            Theme.SetColor(t, TC.text, 0.9)
            if icon then Theme.SetColor(icon, TC.textDim) end
            Theme.SetFont(t, 11, "regular")
        end
    end
    b:SetScript("OnEnter", function()
        if current ~= def.key then Theme.SetColor(bg, TC.hover, 0.8) end
        if def.locate then K.Locate(def.locate, def.label, true) end
    end)
    b:SetScript("OnLeave", function() b:SetActive(current == def.key) end)
    b:SetScript("OnClick", function() C.SwitchCategory(def.key) end)
    b:SetActive(false)
    return b
end

local function NavHead(parent, sec)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(NAV_HEAD_H)
    local icon = Theme.IconTexture(b, sec.icon, 14, Theme.GROUP.misc)
    icon:SetPoint("LEFT", 14, -2)
    local t = Theme.Text(b, 10, "semi", TC.textDim)
    t:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    t:SetText(string.upper(sec.label))
    local arrow = Theme.IconTexture(b, "chev_down", 10, TC.textFaint)
    arrow:SetPoint("RIGHT", -12, -2)
    b.arrow = arrow
    b:SetScript("OnEnter", function()
        Theme.SetColor(t, TC.text)
        Theme.SetColor(icon, TC.accent)
    end)
    b:SetScript("OnLeave", function()
        Theme.SetColor(t, TC.textDim)
        Theme.SetColor(icon, Theme.GROUP.misc)
    end)
    b:SetScript("OnClick", function()
        local col = GuiDB().collapsed
        col[sec.key] = not col[sec.key]
        RelayoutNav()
    end)
    return b
end

local function ResultRow(parent, i)
    local b = resultRows[i]
    if b then return b end
    b = CreateFrame("Button", nil, parent)
    b:SetHeight(36)
    local bg = Theme.Fill(b, TC.hover, "BACKGROUND", -6, 0)
    b.t = Theme.Text(b, 11, "regular", TC.text)
    b.t:SetPoint("TOPLEFT", 14, -5)
    b.t:SetPoint("RIGHT", -8, 0)
    b.s = Theme.Text(b, 9, "semi", TC.accent)
    b.s:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -2)
    b.s:SetPoint("RIGHT", -8, 0)
    b:SetScript("OnEnter", function() Theme.SetColor(bg, TC.hover, 0.9) end)
    b:SetScript("OnLeave", function() Theme.SetColor(bg, TC.hover, 0) end)
    b:SetScript("OnClick", function(self)
        if self.entry then JumpTo(self.entry) elseif self.pageKey then C.SwitchCategory(self.pageKey) end
    end)
    resultRows[i] = b
    return b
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

local function SearchResults(q)
    local out = {}
    local fq = Fold(q)
    for _, def in ipairs(PAGES) do
        local hay = Fold(def.label .. " " .. (def.kw or ""))
        if hay:find(fq, 1, true) and PageVisible(def) then
            out[#out + 1] = { label = def.label, sub = T("Page", "Page"), pageKey = def.key }
        end
    end
    local seen = {}
    for _, e in ipairs(index) do
        if #out >= 40 then break end
        if e.fold:find(fq, 1, true) then
            local d = PAGE_BY_KEY[e.page]
            local k = e.page .. "\1" .. e.fold
            if d and not seen[k] and PageVisible(d) then
                seen[k] = true
                local sec = SECTION_BY_KEY[d.section]
                out[#out + 1] = { label = e.label, sub = ((sec and sec.label) and (sec.label .. " / ") or "") .. d.label, entry = e }
            end
        end
    end
    return out
end
C._SearchResults = SearchResults

function C.RelayoutNav()
    if C._expertBtn then C._expertBtn:SetOn(K.Expert()) end
    if RelayoutNav then RelayoutNav() end
    if current and PAGE_BY_KEY[current] and not PageVisible(PAGE_BY_KEY[current]) and C.SwitchCategory then
        C_Timer.After(0, function() C.SwitchCategory(ResolveKey(current)) end)
    end
end

function RelayoutNav()
    if not navChild then return end
    local q = searchBox and searchBox:GetText() or ""
    local y = -6
    local w = NAV_W - 16

    for _, b in pairs(navRows) do b:Hide() end
    for _, b in pairs(navHeads) do b:Hide() end
    for _, b in ipairs(resultRows) do b:Hide() end

    if q ~= "" then
        local results = SearchResults(q)
        for i, r in ipairs(results) do
            local b = ResultRow(navChild, i)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 0, y)
            b:SetWidth(w)
            b.t:SetText(r.label)
            b.s:SetText(r.sub)
            b.entry, b.pageKey = r.entry, r.pageKey
            b:Show()
            y = y - 38
        end
        if #results == 0 then
            local b = ResultRow(navChild, 1)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 0, y)
            b:SetWidth(w)
            b.t:SetText(indexing and T("Recherche...", "Searching...") or T("Aucun résultat", "No result"))
            b.s:SetText("")
            b.entry, b.pageKey = nil, nil
            b:Show()
            y = y - 38
        end
    else
        local col = GuiDB().collapsed
        for _, sec in ipairs(SECTIONS) do
            local any = false
            for _, def in ipairs(PAGES) do if def.section == sec.key and PageVisible(def) then any = true break end end
            if any then
                local open = true
                if sec.label then
                    local h = navHeads[sec.key]
                    h:ClearAllPoints()
                    h:SetPoint("TOPLEFT", 0, y)
                    h:SetWidth(w)
                    open = not col[sec.key]
                    h.arrow:SetTexture(Theme.Icon(open and "chev_down" or "chev_right"))
                    h:Show()
                    y = y - NAV_HEAD_H
                end
                if open then
                    for _, def in ipairs(PAGES) do
                        if def.section == sec.key and PageVisible(def) then
                            local b = navRows[def.key]
                            b:ClearAllPoints()
                            b:SetPoint("TOPLEFT", 0, y)
                            b:SetWidth(w)
                            b:SetActive(current == def.key)
                            b:Show()
                            y = y - NAV_ITEM_H
                        end
                    end
                end
                y = y - 6
            end
        end
    end
    navChild:SetHeight(math.abs(y) + 8)
    if navScroll and navScroll.UpdateScroll then navScroll.UpdateScroll() end
end

-- =====================================================================
-- WINDOW HELPERS
-- =====================================================================
local function ApplyDock()
    if not frame then return end
    local db = GuiDB()
    local dock = db.dock or "center"
    frame:ClearAllPoints()
    if dock == "left" then
        frame:SetPoint("LEFT", UIParent, "LEFT", 24, 0)
    elseif dock == "right" then
        frame:SetPoint("RIGHT", UIParent, "RIGHT", -24, 0)
    elseif dock == "free" and db.pos then
        frame:SetPoint(db.pos[1] or "CENTER", UIParent, db.pos[2] or "CENTER", db.pos[3] or 0, db.pos[4] or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
end

local function FitToScreen()
    if not frame then return end
    local scale = frame:GetScale() or 1
    local maxW = math.max(MIN_W, math.min(MAX_W, math.floor(((UIParent:GetWidth() or MAX_W) - 40) / scale)))
    local maxH = math.max(MIN_H, math.min(MAX_H, math.floor(((UIParent:GetHeight() or MAX_H) - 40) / scale)))
    if frame.SetResizeBounds then
        frame:SetResizeBounds(MIN_W, MIN_H, maxW, maxH)
    elseif frame.SetMinResize then
        frame:SetMinResize(MIN_W, MIN_H)
        frame:SetMaxResize(maxW, maxH)
    end
    local w, h = frame:GetWidth() or DEF_W, frame:GetHeight() or DEF_H
    if w > maxW or h > maxH then frame:SetSize(math.min(w, maxW), math.min(h, maxH)) end
end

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
        C.SwitchCategory("profiles")
        return
    end
    -- A second click on the button closes its menu.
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
        func = function() C.SwitchCategory("profiles") end }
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
    if reloadBtn then reloadBtn:SetActive((pending or 0) > 0) end
end

-- =====================================================================
-- CREATE
-- =====================================================================
local function ModeSwitch(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(150, 28)
    Theme.Panel(f, TC.control, TC.border)
    local simple = Theme.Button(f, T("Simple", "Simple"), "ghost", 73, 24, function() K.SetExpert(false) end)
    simple:SetPoint("LEFT", 2, 0)
    local expert = Theme.Button(f, T("Expert", "Expert"), "ghost", 73, 24, function() K.SetExpert(true) end)
    expert:SetPoint("RIGHT", -2, 0)
    Theme.AttachTooltip(simple, T("Mode simple", "Simple mode"),
        T("Les réglages essentiels, en mots simples. Idéal pour commencer.", "The essential settings, in plain words. The place to start."), "ANCHOR_BOTTOM")
    Theme.AttachTooltip(expert, T("Mode expert", "Expert mode"),
        T("Tous les réglages, y compris les modules avancés et les diagnostics.", "Every setting, including the advanced modules and diagnostics."), "ANCHOR_BOTTOM")
    f.SetOn = function(_, on)
        simple:SetActive(not on)
        expert:SetActive(on and true or false)
    end
    f:SetOn(K.Expert())
    return f
end

local function CreateWindow()
    if frame then return end
    local db = GuiDB()
    db.collapsed = db.collapsed or {}
    for k, v in pairs(DEFAULT_COLLAPSED) do
        if db.collapsed[k] == nil then db.collapsed[k] = v end
    end

    frame = CreateFrame("Frame", "TomoModConfigFrame", UIParent)
    frame:SetSize(math.max(MIN_W, math.min(db.w or DEF_W, MAX_W)), math.max(MIN_H, math.min(db.h or DEF_H, MAX_H)))
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetFrameLevel(500)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetScale(db.scale or 1)
    Theme.Panel(frame, TC.bg, TC.borderHi)
    Theme.Shadow(frame, 22, 0.9)
    frame:Hide()
    TomoMod_Utils.CloseOnEscape(frame)
    FitToScreen()
    ApplyDock()

    frame:SetScript("OnShow", function(self)
        C.isOpen = true
        FitToScreen()
        self:SetFrameStrata("FULLSCREEN_DIALOG")
        self:SetFrameLevel(500)
        ghost.alpha = 1
        self:SetAlpha(1)
        self:SetScript("OnUpdate", GhostUpdate)
        if K.Animated() then
            self:SetAlpha(0)
            ghost.alpha = 0
        end
        if not current then
            C.SwitchCategory(GuiDB().lastPage or "home")
        else
            local def = PAGE_BY_KEY[current]
            if def and def.onShow then pcall(def.onShow) end
        end
        C.RefreshFooter()
    end)
    frame:SetScript("OnHide", function()
        C.isOpen = false
        frame:SetScript("OnUpdate", nil)
        if W.CloseDropdowns then W.CloseDropdowns() end
        if GameTooltip then GameTooltip:Hide() end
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

    -- ---- header -----------------------------------------------------------
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER_H)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local p, _, rp, x, y = frame:GetPoint(1)
        local d = GuiDB()
        d.dock, d.pos = "free", { p, rp, x, y }
    end)
    Theme.Fill(header, TC.panel, "BACKGROUND", -7)
    local hline = Theme.Divider(header, false, TC.border)
    hline:SetPoint("BOTTOMLEFT")
    hline:SetPoint("BOTTOMRIGHT")
    local accent = header:CreateTexture(nil, "ARTWORK")
    accent:SetTexture(Theme.WHITE)
    accent:SetHeight(2)
    accent:SetPoint("TOPLEFT")
    accent:SetPoint("TOPRIGHT")
    Theme.SetColor(accent, TC.accent, 0.9)

    local logo = header:CreateTexture(nil, "OVERLAY")
    logo:SetSize(32, 32)
    logo:SetPoint("LEFT", 14, 0)
    logo:SetTexture(Theme.LOGO)
    local title = Theme.Text(header, 15, "semi", TC.text)
    title:SetPoint("LEFT", logo, "RIGHT", 10, 6)
    title:SetText("|cffffd100Tomo|r|cfff2ebdbMod|r |cffc9a252Forever|r")
    local sub = Theme.Text(header, 10, "regular", TC.textFaint)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    -- Only the version: the brand block has the sidebar's width, and a
    -- longer line ran under the search box.
    sub:SetText(string.format((L and L["wn_version"]) or "Version %s", tostring(TMF.version)))

    local close = Theme.IconButton(header, "close", 30, function() frame:Hide() end, T("Fermer", "Close"), T("Échap", "Escape"))
    close:SetPoint("RIGHT", -10, 0)

    local dockBtn = Theme.IconButton(header, "anchor", 30, function()
        local d = GuiDB()
        local order = { center = "right", right = "left", left = "center", free = "center" }
        d.dock = order[d.dock or "center"] or "center"
        ApplyDock()
        K.Toast(({ center = T("Fenêtre au centre", "Window centred"), right = T("Fenêtre à droite", "Window on the right"),
                   left = T("Fenêtre à gauche", "Window on the left") })[d.dock] or "")
    end, T("Position de la fenêtre", "Window position"),
        T("Centre, bord droit ou bord gauche : sur un bord, tes cadres restent visibles pendant les réglages.",
          "Centre, right edge or left edge: on an edge your frames stay visible while you set them up."))
    dockBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)

    local ghostBtn = Theme.IconButton(header, "eye", 30, function(self)
        local d = GuiDB()
        d.ghost = d.ghost ~= true
        self:SetActive(d.ghost)
        K.Toast(d.ghost and T("Transparence : activée", "See-through: on") or T("Transparence : désactivée", "See-through: off"))
    end, T("Voir à travers", "See-through"),
        T("Activé : la fenêtre s'estompe quand ta souris en sort.\nToujours : elle s'efface quand tu tires un curseur ou maintiens Alt.",
          "On: the window fades when your mouse leaves it.\nAlways: it fades while you drag a slider or hold Alt."))
    ghostBtn:SetPoint("RIGHT", dockBtn, "LEFT", -2, 0)
    ghostBtn:SetActive(db.ghost == true)

    local editBtn = Theme.Button(header, T("Mode édition", "Edit mode"), "secondary", nil, 30, function()
        local EM = TMF.EditMode
        if EM then EM.Toggle() end
    end)
    editBtn:SetIcon("move", 14)
    editBtn:SetPoint("RIGHT", ghostBtn, "LEFT", -10, 0)
    Theme.AttachTooltip(editBtn, T("Mode édition", "Edit mode"),
        T("Déplace et aligne chaque élément de l'interface. La fenêtre revient ensuite.\n/tmf edit", "Move and align every element of the interface. This window comes back afterwards.\n/tmf edit"), "ANCHOR_BOTTOM")

    local mode = ModeSwitch(header)
    mode:SetPoint("RIGHT", editBtn, "LEFT", -12, 0)
    C._expertBtn = mode

    -- search
    local sw = CreateFrame("Frame", nil, header)
    sw:SetHeight(30)
    sw:SetPoint("LEFT", header, "LEFT", NAV_W + 14, 0)
    sw:SetPoint("RIGHT", mode, "LEFT", -16, 0)
    -- The brand block never runs under the search box (cut with "..." instead).
    title:SetPoint("RIGHT", sw, "LEFT", -10, 6)
    sub:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -2)
    title:SetJustifyH("LEFT")
    sub:SetJustifyH("LEFT")
    local _, swEdge = Theme.Panel(sw, TC.control, TC.border)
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
    ph:SetText(T("Rechercher un réglage...", "Search a setting..."))
    local clr = Theme.IconButton(sw, "close", 22, function() searchBox:SetText(""); searchBox:ClearFocus() end)
    clr:SetPoint("RIGHT", -4, 0)
    clr:Hide()
    searchBox:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        ph:SetShown(txt == "")
        clr:SetShown(txt ~= "")
        if txt ~= "" and not indexedAll then IndexEverything(function() RelayoutNav() end) end
        if navScroll and navScroll.scroll then navScroll.scroll:SetVerticalScroll(0) end
        RelayoutNav()
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self)
        local first = resultRows[1]
        if first and first:IsShown() and (first.entry or first.pageKey) then first:Click() end
        self:ClearFocus()
    end)
    searchBox:SetScript("OnEditFocusGained", function() swEdge:SetColor(TC.accent, 1); Theme.SetColor(sIcon, TC.accent) end)
    searchBox:SetScript("OnEditFocusLost", function() swEdge:SetColor(TC.border, 1); Theme.SetColor(sIcon, TC.textFaint) end)

    -- ---- sidebar ------------------------------------------------------------
    local side = CreateFrame("Frame", nil, frame)
    side:SetPoint("TOPLEFT", 1, -(HEADER_H + 1))
    side:SetPoint("BOTTOMLEFT", 1, FOOTER_H + 1)
    side:SetWidth(NAV_W)
    Theme.Fill(side, TC.panel, "BACKGROUND", -7)
    local sline = Theme.Divider(side, true, TC.border)
    sline:SetPoint("TOPRIGHT")
    sline:SetPoint("BOTTOMRIGHT")

    local navHost = CreateFrame("Frame", nil, side)
    navHost:SetPoint("TOPLEFT", 6, -8)
    navHost:SetPoint("BOTTOMRIGHT", -2, SIDE_FOOT_H)
    navScroll = W.CreateScrollPanel(navHost)
    navChild = navScroll.child
    for _, def in ipairs(PAGES) do navRows[def.key] = NavRow(navChild, def) end
    for _, sec in ipairs(SECTIONS) do
        if sec.label then navHeads[sec.key] = NavHead(navChild, sec) end
    end

    local sideFoot = CreateFrame("Frame", nil, side)
    sideFoot:SetPoint("BOTTOMLEFT", 0, 0)
    sideFoot:SetPoint("BOTTOMRIGHT", -1, 0)
    sideFoot:SetHeight(SIDE_FOOT_H)
    local sfLine = Theme.Divider(sideFoot, false, TC.border)
    sfLine:SetPoint("TOPLEFT")
    sfLine:SetPoint("TOPRIGHT")
    local wizard = Theme.Button(sideFoot, T("Assistant d'installation", "Setup wizard"), "ghost", NAV_W - 20, 28, function()
        TMF.OpenInstaller(true)
    end)
    wizard:SetIcon("wand", 13)
    wizard:SetPoint("TOP", 0, -8)
    reloadBtn = Theme.Button(sideFoot, T("Recharger l'interface", "Reload the UI"), "ghost", NAV_W - 20, 28, function() ReloadUI() end)
    reloadBtn:SetIcon("reload", 13)
    reloadBtn:SetPoint("TOP", wizard, "BOTTOM", 0, -2)

    -- ---- content ------------------------------------------------------------
    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", NAV_W + 2, -(HEADER_H + 1))
    content:SetPoint("BOTTOMRIGHT", -1, FOOTER_H + 1)

    -- ---- footer -------------------------------------------------------------
    local foot = CreateFrame("Frame", nil, frame)
    foot:SetPoint("BOTTOMLEFT", 1, 1)
    foot:SetPoint("BOTTOMRIGHT", -1, 1)
    foot:SetHeight(FOOTER_H)
    Theme.Fill(foot, TC.panel, "BACKGROUND", -7)
    local fline = Theme.Divider(foot, false, TC.border)
    fline:SetPoint("TOPLEFT")
    fline:SetPoint("TOPRIGHT")

    profileBtn = Theme.Button(foot, T("Profil : ", "Profile: "), "ghost", nil, 26, function(self) ProfileMenu(self) end)
    profileBtn:SetIcon("profile", 13)
    profileBtn:SetPoint("LEFT", 8, 0)
    Theme.AttachTooltip(profileBtn, T("Profils", "Profiles"),
        T("Change de profil, ou ouvre la page des profils.", "Switch profile, or open the profiles page."), "ANCHOR_TOP")

    local toastHolder = CreateFrame("Frame", nil, foot)
    toastHolder:SetAllPoints()
    local toast = Theme.Text(toastHolder, 10, "semi", TC.accent)
    toast:SetPoint("CENTER", 0, 0)
    toast:Hide()
    K.SetToastHost(toast)

    local hint = Theme.Text(foot, 10, "regular", TC.textFaint)
    hint:SetPoint("RIGHT", -26, 0)
    hint:SetText(T("Alt : voir à travers", "Alt: see through"))
    crumb = Theme.Text(foot, 10, "regular", TC.textDim)
    crumb:SetPoint("RIGHT", hint, "LEFT", -18, 0)
    crumb:SetJustifyH("RIGHT")

    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(frame:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local widthAtGrab
    grip:SetScript("OnMouseDown", function(_, b)
        if b == "LeftButton" then
            widthAtGrab = frame:GetWidth()
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        local d = GuiDB()
        d.w = math.floor((frame:GetWidth() or DEF_W) + 0.5)
        d.h = math.floor((frame:GetHeight() or DEF_H) + 0.5)
        if d.dock ~= "free" then ApplyDock() end
        -- Pages lay their rows out at the width they were built for: a new
        -- width rebuilds the open page and forgets the cached ones.
        local nw = frame:GetWidth() or 0
        if widthAtGrab and math.abs(nw - widthAtGrab) > 2 then
            for k, entry in pairs(built) do
                if k ~= current then
                    Park(entry)
                    built[k] = nil
                end
            end
            C.RebuildCurrentPage()
        end
        widthAtGrab = nil
    end)

    RelayoutNav()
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
    if frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
        if not current then C.SwitchCategory(GuiDB().lastPage or "home") end
    end
end

function C.Show()
    if not Ensure() then return end
    if not frame:IsShown() then
        frame:Show()
        if not current then C.SwitchCategory(GuiDB().lastPage or "home") end
    end
end

function C.Hide()
    if frame and frame:IsShown() then frame:Hide() end
end

function C.OpenCategory(key)
    C.Show()
    if key and frame then C.SwitchCategory(key) end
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
    FitToScreen()
    Theme.RefreshPixels()
end

function C.ResetGUISize()
    local d = GuiDB()
    d.w, d.h, d.scale, d.dock, d.pos = nil, nil, nil, nil, nil
    if frame then
        frame:SetScale(1)
        frame:SetSize(DEF_W, DEF_H)
        FitToScreen()
        ApplyDock()
        Theme.RefreshPixels()
    end
end

-- Coming back from the edit mode: the footer may show a new profile
-- state, and a page that drew positions may be stale.
TMF.Listen("EDITMODE_CLOSED", function()
    if frame and frame:IsShown() and C.RefreshFooter then C.RefreshFooter() end
end)
