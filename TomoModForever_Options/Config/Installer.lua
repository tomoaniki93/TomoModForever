-- =====================================================================
-- Installer.lua -- the Campfire, TomoModForever's setup (2.1.0)
-- ---------------------------------------------------------------------
-- A night camp: stars, pines, a fire crackling at the bottom of the
-- window, embers rising. Three ways to sit down at it:
--
--   Complete    every element of TMF lit at once
--   Discovery   the essentials lit, and five plain questions for what a
--               new player should decide (frames, chat, bags, quest
--               tracker, auto quests)
--   Custom      every element listed by chapter, one seal each
--
-- Then the colour of the patterns (chat, minimap, damage meter) and the
-- side of the screen for the Grimoire, then the interface reloads. The
-- element list and the setups come from Core/ModuleHub.lua.
--
-- Public: TomoMod_Installer.Show / Hide / Toggle (OptionsLoader, Slash,
-- What's new). TomoModForeverDB.installer.completed is set at the end.
-- =====================================================================

TomoMod_Installer = TomoMod_Installer or {}
local INS = TomoMod_Installer

local Theme = TomoMod_Theme
local TC = Theme.C
local TMF = TomoModForever
local O = TomoMod_Ornate
local Hub = TomoMod_Hub
local L = TomoMod_L
local function T(fr, en) return TMF.T(fr, en) end

local W_, H_ = 900, 600
local FLAMES = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Camp\\Flames.tga"
local FLAME_FRAMES, FLAME_COLS, FLAME_FPS = 16, 4, 14

local frame, dimmer, stage
local state = { step = "welcome", path = nil, choices = {}, custom = nil }

-- ---------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------
local function DB() return TomoModForeverDB end

local function dbGet(path, default)
    local node = DB()
    for seg in string.gmatch(path, "[^%.]+") do
        if type(node) ~= "table" then return default end
        node = node[seg]
    end
    if node == nil then return default end
    return node
end

local function dbSet(path, value)
    local node = DB()
    if type(node) ~= "table" then return end
    local parts = {}
    for seg in string.gmatch(path, "[^%.]+") do parts[#parts + 1] = seg end
    for i = 1, #parts - 1 do
        if type(node[parts[i]]) ~= "table" then node[parts[i]] = {} end
        node = node[parts[i]]
    end
    node[parts[#parts]] = value
end

local function Sound(kit)
    if PlaySound and SOUNDKIT and SOUNDKIT[kit] then PlaySound(SOUNDKIT[kit]) end
end

-- Everything drawn by a step goes in its own frame, thrown away on leave.
local function NewStage()
    if stage then stage:Hide(); stage:SetParent(nil) end
    stage = CreateFrame("Frame", nil, frame)
    stage:SetFrameLevel(frame:GetFrameLevel() + 4)
    stage:SetPoint("TOPLEFT", 40, -96)
    stage:SetPoint("BOTTOMRIGHT", -40, 120)
    if Theme.Animated() then
        stage:SetAlpha(0)
        Theme.FadeTo(stage, 1, 0.25)
    end
    return stage
end

local function Para(parent, text, size, color, width)
    local fs = Theme.Text(parent, size or 12, "regular", color or TC.text)
    fs:SetWordWrap(true)
    fs:SetJustifyH("CENTER")
    fs:SetJustifyV("TOP")
    if width then fs:SetWidth(width) end
    fs:SetText(text)
    return fs
end

-- ---------------------------------------------------------------------
-- Colour of the patterns (chat, minimap, damage meter): live
-- ---------------------------------------------------------------------
local COLOURS = {
    { value = "forever", label = "tint_forever", rgb = { 0.788, 0.635, 0.322 } },
    { value = "gold",    label = "tint_gold",    rgb = { 1.000, 0.820, 0.000 } },
    { value = "black",   label = "tint_black",   rgb = { 0.180, 0.170, 0.160 } },
    { value = "class",   label = "tint_class" },
}

local function ApplyColour(mode)
    dbSet("chatV4.chromeColor", mode)
    dbSet("minimap.borderColor", mode)
    local FC = TomoMod_ForeverChrome
    if FC then
        pcall(FC.SetGroupTint, "chat", mode)
        pcall(FC.SetGroupTint, "minimap", mode)
    end
    if TomoMod_Minimap and TomoMod_Minimap.CreateBorder then pcall(TomoMod_Minimap.CreateBorder) end
    if type(TomoModForeverDamageMeterDB) == "table" then
        TomoModForeverDamageMeterDB.foreverColor = mode
        local DMns = TomoMod and TomoMod.DM
        if DMns and DMns.db and DMns.db.skin ~= "FOREVER" and DMns.ApplySkin then pcall(DMns.ApplySkin, "FOREVER", false) end
        if FC then pcall(FC.SetGroupTint, "meter", mode) end
    end
end

-- ---------------------------------------------------------------------
-- Buttons of the footer
-- ---------------------------------------------------------------------
local nav = {}

local function SetNav(backFn, nextText, nextFn, nextEnabled)
    if nav.finish then nav.finish:Hide() end
    nav.back:SetShown(backFn ~= nil)
    nav.backFn = backFn
    nav.next:SetShown(nextText ~= nil)
    if nextText then nav.next:SetText(nextText) end
    nav.nextFn = nextFn
    nav.next:SetEnabledState(nextEnabled ~= false)
end

local STEPS = { welcome = 1, path = 2, look = 3, done = 4 }
local function SetProgress(step)
    local n = STEPS[step] or 1
    for i, d in ipairs(nav.dots) do
        d:SetVertexColor(i <= n and 1 or 0.40, i <= n and 0.82 or 0.36, i <= n and 0.35 or 0.30, 1)
        d:SetSize(i == n and 10 or 7, i == n and 10 or 7)
    end
end

local Show   -- forward

-- ---------------------------------------------------------------------
-- STEP 1: welcome and the three paths
-- ---------------------------------------------------------------------
local PATHS = {
    { key = "full", emblem = "emblem_full",
      fr = "Complète", en = "Complete",
      tfr = "Tout TomoMod Forever, d'un coup.", ten = "All of TomoMod Forever, at once.",
      lines = {
        { "Chaque élément allumé", "Every element lit" },
        { "Le HUD Forever, le codex, les sacs, la discussion", "The Forever HUD, the codex, bags, chat" },
        { "Pour qui connaît déjà les addons", "For players used to addons" },
      } },
    { key = "discover", emblem = "emblem_discover", recommended = true,
      fr = "Découverte", en = "Discovery",
      tfr = "L'essentiel, et cinq questions simples.", ten = "The essentials, and five simple questions.",
      lines = {
        { "Les éléments utiles pour bien débuter", "The useful elements to start well" },
        { "Tu choisis ce qui remplace le jeu", "You choose what replaces the game's" },
        { "Le reste s'allume plus tard, à ton rythme", "The rest can be lit later, at your pace" },
      } },
    { key = "custom", emblem = "emblem_custom",
      fr = "À la carte", en = "Custom",
      tfr = "Chaque élément, un par un.", ten = "Every element, one by one.",
      lines = {
        { "Tous les éléments, rangés par chapitre", "Every element, sorted by chapter" },
        { "Un sceau pour allumer ou éteindre", "One seal to turn on or off" },
        { "Pour les vétérans exigeants", "For demanding veterans" },
      } },
}

local function PathCard(parent, p, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local fill = b:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0.04, 0.035, 0.03, 0.82)
    local edge = Theme.Border(b, TC.border)
    local orn = O.Frame(b, { corner = 26 })
    orn:SetAlpha(0.35)
    local glow = O.Glow(b, w * 1.2, { 1, 0.6, 0.25, 0.25 }, "BACKGROUND", 2)
    glow:SetPoint("TOP", 0, 30)
    glow:Hide()
    local emblem = b:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(78, 78)
    emblem:SetPoint("TOP", 0, -20)
    emblem:SetTexture(O.Tex(p.emblem))
    emblem:SetVertexColor(O.GOLD[1], O.GOLD[2], O.GOLD[3], 0.9)
    local name = O.Title(b, 20, TC.title)
    name:SetPoint("TOP", emblem, "BOTTOM", 0, -10)
    name:SetJustifyH("CENTER")
    name:SetText(T(p.fr, p.en))
    local tag = Theme.Text(b, 11, "regular", TC.text)
    tag:SetPoint("TOP", name, "BOTTOM", 0, -8)
    tag:SetWidth(w - 30)
    tag:SetJustifyH("CENTER")
    tag:SetWordWrap(true)
    tag:SetText(T(p.tfr, p.ten))
    local y = -186
    for _, ln in ipairs(p.lines) do
        local dot = b:CreateTexture(nil, "ARTWORK")
        dot:SetTexture(Theme.WHITE)
        dot:SetSize(5, 5)
        dot:SetRotation(math.pi / 4)
        dot:SetVertexColor(O.GOLD_D[1], O.GOLD_D[2], O.GOLD_D[3], 1)
        dot:SetPoint("TOPLEFT", 22, y - 5)
        local t = Theme.Text(b, 10, "regular", TC.textDim)
        t:SetPoint("TOPLEFT", 34, y)
        t:SetWidth(w - 52)
        t:SetWordWrap(true)
        t:SetJustifyV("TOP")
        t:SetText(T(ln[1], ln[2]))
        -- one or two lines: the next bullet follows the real height
        y = y - math.max(24, (t:GetStringHeight() or 12) + 12)
    end
    if p.recommended then
        local badge = Theme.Badge(b, T("Conseillé", "Recommended"), O.GOLD)
        badge:SetPoint("TOP", 0, 8)
    end
    function b:SetSelected(on)
        self.selected = on
        edge:SetColor(on and O.GOLD or TC.border, 1)
        edge:SetThickness(on and 2 or 1)
        orn:SetAlpha(on and 1 or 0.35)
        glow:SetShown(on)
        emblem:SetVertexColor(on and 1 or O.GOLD[1], on and 0.9 or O.GOLD[2], on and 0.6 or O.GOLD[3], on and 1 or 0.8)
    end
    b:SetScript("OnEnter", function(self) if not self.selected then orn:SetAlpha(0.7); edge:SetColor(O.BRONZE, 1) end end)
    b:SetScript("OnLeave", function(self) self:SetSelected(self.selected) end)
    b:SetSelected(false)
    return b
end

local function StepWelcome()
    state.step = "welcome"
    SetProgress("welcome")
    local s = NewStage()
    local intro = Para(s, T("Installe-toi près du feu et choisis comment commencer. Tout se change ensuite, élément par élément, dans le Grimoire : tape /tmf.",
        "Sit down by the fire and choose how to start. Everything can be changed later, element by element, in the Grimoire: type /tmf."), 12, TC.text, W_ - 160)
    intro:SetPoint("TOP", 0, 0)
    local gap = 18
    local cw = math.floor((W_ - 80 - gap * 2) / 3)
    local cards = {}
    for i, p in ipairs(PATHS) do
        local c = PathCard(s, p, cw, 290)
        c:SetPoint("TOPLEFT", (i - 1) * (cw + gap), -50)
        c:SetScript("OnClick", function(self)
            for _, o in ipairs(cards) do o:SetSelected(o == self) end
            state.path = p.key
            Sound("IG_MAINMENU_OPTION_CHECKBOX_ON")
            nav.next:SetEnabledState(true)
        end)
        c:SetScript("OnDoubleClick", function(self) self:Click(); if nav.nextFn then nav.nextFn() end end)
        if state.path == p.key then c:SetSelected(true) end
        if Theme.Animated() then
            c:SetAlpha(0)
            C_Timer.After(0.12 * i, function() Theme.FadeTo(c, 1, 0.3) end)
        end
        cards[i] = c
    end
    SetNav(nil, T("Continuer", "Continue"), function() Show("path") end, state.path ~= nil)
end

-- ---------------------------------------------------------------------
-- STEP 2a: Complete
-- ---------------------------------------------------------------------
local function StepFull(s)
    local n = 0
    for _, e in ipairs(Hub.List()) do if Hub.IsSwitch(e) then n = n + 1 end end
    local emblem = s:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(110, 110)
    emblem:SetPoint("TOP", 0, -10)
    emblem:SetTexture(O.Tex("emblem_full"))
    emblem:SetVertexColor(1, 0.86, 0.5, 1)
    local t = O.Title(s, 22, TC.title)
    t:SetPoint("TOP", emblem, "BOTTOM", 0, -14)
    t:SetJustifyH("CENTER")
    t:SetText(string.format(T("%d éléments vont s'allumer", "%d elements will light up"), n))
    local p = Para(s, T("Le HUD Forever, les cadres de groupe et de raid, les plaques de nom, la discussion, les sacs, le suivi des quêtes, le codex, les outils du marchand, l'hôtel des ventes, les jeux de vol... Tout TomoMod Forever. Chaque élément s'éteint ensuite d'un clic dans le Grimoire.",
        "The Forever HUD, party and raid frames, nameplates, chat, bags, the quest tracker, the codex, merchant tools, the auction house, flight games... All of TomoMod Forever. Every element can be turned off later with one click in the Grimoire."), 12, TC.textDim, 620)
    p:SetPoint("TOP", t, "BOTTOM", 0, -14)
end

-- ---------------------------------------------------------------------
-- STEP 2b: Discovery (five questions)
-- ---------------------------------------------------------------------
local function Choice(parent, q, w)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, 50)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.04, 0.035, 0.03, 0.78)
    Theme.Border(f, TC.border)
    local e = Hub.BY_KEY[q.key]
    local sock = O.Socket(f, 36)
    sock:SetPoint("LEFT", 8, 0)
    sock:SetIcon(e and Hub.Icon(e))
    local text = Theme.Text(f, 12, "semi", TC.text)
    text:SetPoint("LEFT", sock, "RIGHT", 10, 0)
    text:SetPoint("RIGHT", f, "RIGHT", -330, 0)
    text:SetWordWrap(true)
    text:SetText(T(q.qfr, q.qen))
    local no = Theme.Button(f, T(q.nfr, q.nen), "secondary", 150, 30)
    no:SetPoint("RIGHT", -10, 0)
    local yes = Theme.Button(f, T(q.yfr, q.yen), "secondary", 150, 30)
    yes:SetPoint("RIGHT", no, "LEFT", -8, 0)
    local function Paint()
        local v = state.choices[q.key]
        if v == nil then v = q.default end
        yes:SetKind(v and "primary" or "secondary")
        no:SetKind(v and "secondary" or "primary")
        sock:SetDim(not v)
    end
    yes:SetScript("OnClick", function() state.choices[q.key] = true; Sound("IG_MAINMENU_OPTION_CHECKBOX_ON"); Paint() end)
    no:SetScript("OnClick", function() state.choices[q.key] = false; Sound("IG_MAINMENU_OPTION_CHECKBOX_OFF"); Paint() end)
    Paint()
    return f
end

local function StepDiscover(s)
    local p = Para(s, T("L'essentiel sera allumé pour toi. Réponds à ces questions, le reste (codex, voyages, confort...) est déjà prêt et s'ajuste plus tard.",
        "The essentials will be lit for you. Answer these questions; the rest (codex, travels, comfort...) is already set and can be adjusted later."), 12, TC.text, W_ - 160)
    p:SetPoint("TOP", 0, 0)
    local y = -46
    for i, q in ipairs(Hub.DISCOVER_CHOICES) do
        if Hub.BY_KEY[q.key] and Hub.IsAvailable(Hub.BY_KEY[q.key]) then
            local c = Choice(s, q, W_ - 120)
            c:SetPoint("TOP", 0, y)
            if Theme.Animated() then
                c:SetAlpha(0)
                C_Timer.After(0.08 * i, function() Theme.FadeTo(c, 1, 0.25) end)
            end
            y = y - 58
        end
    end
end

-- ---------------------------------------------------------------------
-- STEP 2c: Custom (every element, one seal each)
-- ---------------------------------------------------------------------
local function StepCustom(s)
    if not state.custom then state.custom = Hub.Snapshot() end
    local p = Para(s, T("Allume ce que tu veux garder. Survole un élément pour savoir ce qu'il fait.",
        "Light what you want to keep. Hover an element to see what it does."), 12, TC.text, W_ - 160)
    p:SetPoint("TOP", 0, 0)
    local host = CreateFrame("Frame", nil, s)
    host:SetPoint("TOPLEFT", 0, -28)
    host:SetPoint("BOTTOMRIGHT", 0, 0)
    local bg = host:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.03, 0.025, 0.02, 0.72)
    Theme.Border(host, TC.border)
    local scroll = TomoMod_Widgets.CreateScrollPanel(host)
    local child = scroll.child
    local COLS, ROW_H = 3, 40
    local colW = math.floor((W_ - 80 - 30) / COLS)
    local y = -8
    for _, ch in ipairs(Hub.CHAPTERS) do
        local list = {}
        for _, e in ipairs(Hub.List(ch.key)) do if Hub.IsSwitch(e) then list[#list + 1] = e end end
        if #list > 0 then
            local h = O.Title(child, 15, ch.color and { ch.color[1], ch.color[2], ch.color[3], 1 } or TC.title)
            h:SetPoint("TOPLEFT", 12, y)
            h:SetText(Hub.ChapterName(ch))
            local all = Theme.Button(child, T("Tout", "All"), "ghost", 54, 20, function()
                for _, e in ipairs(list) do state.custom[e.key] = true end
                Show("path")
            end)
            all:SetPoint("LEFT", h, "RIGHT", 10, 0)
            local none = Theme.Button(child, T("Rien", "None"), "ghost", 54, 20, function()
                for _, e in ipairs(list) do state.custom[e.key] = false end
                Show("path")
            end)
            none:SetPoint("LEFT", all, "RIGHT", 2, 0)
            y = y - 26
            for i, e in ipairs(list) do
                local col = (i - 1) % COLS
                if col == 0 and i > 1 then y = y - ROW_H end
                local r = CreateFrame("Frame", nil, child)
                r:SetSize(colW - 6, ROW_H - 4)
                r:SetPoint("TOPLEFT", 10 + col * colW, y)
                r:EnableMouse(true)
                local sock = O.Socket(r, 30)
                sock:SetPoint("LEFT", 2, 0)
                sock:SetIcon(Hub.Icon(e))
                local seal = O.Seal(r, 26, function(want) state.custom[e.key] = want; sock:SetDim(not want) end)
                seal:SetPoint("RIGHT", -4, 0)
                local n = Theme.Text(r, 11, "semi", TC.text)
                n:SetPoint("LEFT", sock, "RIGHT", 8, 0)
                n:SetPoint("RIGHT", seal, "LEFT", -6, 0)
                n:SetText(Hub.Name(e))
                local on = state.custom[e.key] and true or false
                seal:SetOn(on)
                sock:SetDim(not on)
                r:SetScript("OnEnter", function(self) Theme.Tooltip(self, Hub.Name(e), Hub.Desc(e), "ANCHOR_TOP") end)
                r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            end
            y = y - ROW_H - 10
        end
    end
    child:SetHeight(math.abs(y) + 10)
    if scroll.UpdateScroll then scroll.UpdateScroll() end
end

local function StepPath()
    state.step = "path"
    SetProgress("path")
    local s = NewStage()
    if state.path == "full" then StepFull(s)
    elseif state.path == "discover" then StepDiscover(s)
    else StepCustom(s) end
    SetNav(function() Show("welcome") end, T("Continuer", "Continue"), function() Show("look") end)
end

-- ---------------------------------------------------------------------
-- STEP 3: the look (colour of the patterns, side of the Grimoire)
-- ---------------------------------------------------------------------
local function Swatch(parent, c, selected, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(150, 74)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.04, 0.035, 0.03, 0.85)
    local edge = Theme.Border(b, selected and O.GOLD or TC.border)
    edge:SetThickness(selected and 2 or 1)
    local chip = b:CreateTexture(nil, "ARTWORK")
    chip:SetSize(40, 22)
    chip:SetPoint("TOP", 0, -12)
    local rgb = c.rgb
    if not rgb then
        local _, cls = UnitClass("player")
        local cc = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
        rgb = cc and { cc.r, cc.g, cc.b } or { 0.6, 0.6, 0.6 }
    end
    chip:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
    local t = Theme.Text(b, 10, "semi", selected and TC.title or TC.text)
    t:SetPoint("BOTTOM", 0, 10)
    t:SetWidth(140)
    t:SetJustifyH("CENTER")
    t:SetText((L and L[c.label]) or c.value)
    b:SetScript("OnClick", onClick)
    return b
end

local function StepLook()
    state.step = "look"
    SetProgress("look")
    local s = NewStage()
    local h = O.Title(s, 18, TC.title)
    h:SetPoint("TOP", 0, 0)
    h:SetJustifyH("CENTER")
    h:SetText(T("Couleur des motifs", "Colour of the patterns"))
    local p = Para(s, T("Moulures, coins et plaques de la discussion, de la minicarte et du compteur de dégâts. Le changement se voit tout de suite derrière le feu.",
        "Mouldings, corners and plates of the chat, the minimap and the damage meter. The change shows at once behind the fire."), 11, TC.textDim, 620)
    p:SetPoint("TOP", h, "BOTTOM", 0, -8)
    local cur = dbGet("chatV4.chromeColor", "forever") or "forever"
    local total = #COLOURS * 150 + (#COLOURS - 1) * 12
    for i, c in ipairs(COLOURS) do
        local sw = Swatch(s, c, cur == c.value, function()
            ApplyColour(c.value)
            Sound("IG_MAINMENU_OPTION_CHECKBOX_ON")
            Show("look")
        end)
        sw:SetPoint("TOPLEFT", s, "TOP", -total / 2 + (i - 1) * 162, -70)
    end

    local h2 = O.Title(s, 18, TC.title)
    h2:SetPoint("TOP", 0, -178)
    h2:SetJustifyH("CENTER")
    h2:SetText(T("Place du Grimoire", "Place of the Grimoire"))
    local p2 = Para(s, T("Le Grimoire (/tmf) s'ouvre contre un bord de l'écran : ton jeu reste visible pendant les réglages.",
        "The Grimoire (/tmf) opens against an edge of the screen: your game stays visible while you set things."), 11, TC.textDim, 620)
    p2:SetPoint("TOP", h2, "BOTTOM", 0, -8)
    local gui = TMF.GuiDB and TMF.GuiDB() or (DB() and DB().configGUI) or {}
    local side = gui.side == "left" and "left" or "right"
    local left = Theme.Button(s, T("À gauche", "On the left"), side == "left" and "primary" or "secondary", 180, 32, function()
        gui.side = "left"; Show("look")
    end)
    left:SetIcon("arrow_left", 12)
    left:SetPoint("TOPRIGHT", s, "TOP", -6, -248)
    local right = Theme.Button(s, T("À droite", "On the right"), side == "right" and "primary" or "secondary", 180, 32, function()
        gui.side = "right"; Show("look")
    end)
    right:SetIcon("arrow_right", 12)
    right:SetPoint("TOPLEFT", s, "TOP", 6, -248)

    SetNav(function() Show("path") end, T("Continuer", "Continue"), function() Show("done") end)
end

-- ---------------------------------------------------------------------
-- STEP 4: done
-- ---------------------------------------------------------------------
local function CountLit()
    local n, total = 0, 0
    for _, e in ipairs(Hub.List()) do
        if Hub.IsSwitch(e) then
            total = total + 1
            local v
            if state.path == "full" then v = true
            elseif state.path == "discover" then
                v = state.choices[e.key]
                if v == nil then
                    for _, q in ipairs(Hub.DISCOVER_CHOICES) do if q.key == e.key then v = q.default end end
                end
                if v == nil then v = e.essential end
            else v = state.custom and state.custom[e.key] end
            if v then n = n + 1 end
        end
    end
    return n, total
end

-- Writes the chosen setup; the reload itself is the secure overlay of the
-- final button (Forever protects ReloadUI from addon Lua).
local function ApplyFinish()
    if state.applied then return end
    state.applied = true
    local choices = state.path == "custom" and state.custom or state.choices
    if state.path == "discover" then
        for _, q in ipairs(Hub.DISCOVER_CHOICES) do
            if choices[q.key] == nil then choices[q.key] = q.default end
        end
    end
    Hub.ApplySetup(state.path or "discover", choices)
    local ins = DB() and DB().installer
    if type(ins) == "table" then
        ins.completed = true
        ins.seenV2 = true
        ins.path = state.path
    end
end

local function Finish()
    ApplyFinish()
    TomoMod_SecureReload.Reload()
end

local function StepDone()
    state.step = "done"
    SetProgress("done")
    local s = NewStage()
    local n, total = CountLit()
    local t = O.Title(s, 26, TC.title)
    t:SetPoint("TOP", 0, -20)
    t:SetJustifyH("CENTER")
    t:SetText(T("Le feu est prêt", "The fire is ready"))
    local d = O.Divider(s, 320)
    d:SetPoint("TOP", t, "BOTTOM", 0, -10)
    local p = Para(s, string.format(T("%d éléments sur %d vont s'allumer. L'interface va se recharger pour tout mettre en place.\n\nOuvre ton Grimoire avec /tmf : un sceau par élément, et chaque carte fait briller l'élément à l'écran quand tu la survoles.",
        "%d of %d elements will light up. The interface will reload to set everything up.\n\nOpen your Grimoire with /tmf: one seal per element, and every card makes the element glow on screen when you hover it."), n, total), 12, TC.text, 600)
    p:SetPoint("TOP", d, "BOTTOM", 0, -16)
    SetNav(function() Show("look") end, nil, nil)
    nav.finish:Show()
end

-- ---------------------------------------------------------------------
-- Router
-- ---------------------------------------------------------------------
Show = function(step)
    if not frame then return end
    if GameTooltip then GameTooltip:Hide() end
    if step == "welcome" then StepWelcome()
    elseif step == "path" then StepPath()
    elseif step == "look" then StepLook()
    else StepDone() end
end

-- ---------------------------------------------------------------------
-- Window: the night camp
-- ---------------------------------------------------------------------
local function Create()
    if frame then return end
    dimmer = CreateFrame("Frame", nil, UIParent)
    dimmer:SetFrameStrata("DIALOG")
    dimmer:SetAllPoints(UIParent)
    dimmer:EnableMouse(true)
    local dim = dimmer:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, 0.72)
    dimmer:Hide()

    frame = CreateFrame("Frame", "TomoModInstallerFrame", dimmer)
    frame:SetSize(W_, H_)
    frame:SetPoint("CENTER", 0, 10)
    frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel(dimmer:GetFrameLevel() + 5)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    TomoMod_Utils.CloseOnEscape(frame, function() INS.Hide() end)
    Theme.Shadow(frame, 26, 0.95)

    -- night sky over the whole window, ground at the bottom
    local sky = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    sky:SetAllPoints()
    sky:SetTexture(O.Tex("camp_scene"))
    local veil = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    veil:SetAllPoints()
    veil:SetColorTexture(0, 0, 0, 0.38)
    O.Frame(frame, { corner = 48, inset = 3 })

    -- the fire
    -- [2.1.0 fix] No clipping frame here: in game, SetClipsChildren hid the
    -- whole fire. The glow is sized to stay inside the window instead.
    local fireHost = CreateFrame("Frame", nil, frame)
    fireHost:SetSize(140, 120)
    fireHost:SetPoint("BOTTOM", 0, 18)
    fireHost:SetFrameLevel(frame:GetFrameLevel() + 2)
    local halo = O.Glow(fireHost, 250, { 1, 0.5, 0.15, 0.6 }, "BACKGROUND", 2)
    halo:SetPoint("CENTER", fireHost, "BOTTOM", 0, 62)
    local logs = fireHost:CreateTexture(nil, "ARTWORK", nil, 1)
    logs:SetTexture(O.Tex("logs"))
    logs:SetSize(110, 55)
    logs:SetPoint("BOTTOM", 0, 0)
    local flames = fireHost:CreateTexture(nil, "ARTWORK", nil, 3)
    flames:SetTexture(FLAMES)
    flames:SetBlendMode("ADD")
    flames:SetSize(92, 92)
    flames:SetPoint("BOTTOM", 0, 18)
    local embers = O.Embers(fireHost, 22, 120, 260)
    embers:SetPoint("BOTTOM", 0, 30)
    local t0 = GetTime()
    fireHost:SetScript("OnUpdate", function()
        local e = GetTime() - t0
        if Theme.Animated() then
            local i = math.floor(e * FLAME_FPS) % FLAME_FRAMES
            local col, row = i % FLAME_COLS, math.floor(i / FLAME_COLS)
            flames:SetTexCoord(col / FLAME_COLS, (col + 1) / FLAME_COLS, row / FLAME_COLS, (row + 1) / FLAME_COLS)
            halo:SetAlpha(0.45 + 0.12 * math.sin(e * 7) + 0.06 * math.sin(e * 13))
        else
            flames:SetTexCoord(0, 1 / FLAME_COLS, 0, 1 / FLAME_COLS)
        end
    end)

    -- title
    local logo = frame:CreateTexture(nil, "ARTWORK")
    logo:SetSize(46, 46)
    logo:SetPoint("TOPLEFT", 28, -22)
    logo:SetTexture(Theme.LOGO)
    local title = O.Title(frame, 26, TC.title)
    title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, -2)
    title:SetText(T("Le Feu de camp", "The Campfire"))
    local sub = Theme.Text(frame, 11, "regular", TC.textDim)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText(T("Installation de TomoMod Forever", "TomoMod Forever setup") .. "  " .. tostring(TMF.version or ""))
    local close = Theme.IconButton(frame, "close", 30, function() INS.Hide() end, T("Fermer", "Close"),
        T("Tu pourras revenir au feu avec /tmf install.", "You can come back to the fire with /tmf install."))
    close:SetPoint("TOPRIGHT", -16, -16)

    -- footer: back, progress embers, next
    nav.back = Theme.Button(frame, T("Retour", "Back"), "secondary", 140, 34, function() if nav.backFn then nav.backFn() end end)
    nav.back:SetIcon("chev_left", 11)
    nav.back:SetPoint("BOTTOMLEFT", 36, 34)
    nav.next = Theme.Button(frame, T("Continuer", "Continue"), "primary", 180, 34, function() if nav.nextFn then nav.nextFn() end end)
    nav.next:SetPoint("BOTTOMRIGHT", -36, 34)
    nav.back:SetFrameLevel(frame:GetFrameLevel() + 6)
    nav.next:SetFrameLevel(frame:GetFrameLevel() + 6)
    -- The last step's button reloads through a secure "/reload" overlay;
    -- its own OnClick only runs when the overlay cannot (combat).
    nav.finish = Theme.Button(frame, T("Allumer le feu", "Light the fire"), "primary", 180, 34, Finish)
    nav.finish:SetPoint("BOTTOMRIGHT", -36, 34)
    nav.finish:SetFrameLevel(frame:GetFrameLevel() + 6)
    nav.finish:Hide()
    TomoMod_SecureReload.Attach(nav.finish, ApplyFinish)
    -- Progress: four small gold diamonds under the title (solid, so they
    -- read at any UI scale).
    nav.dots = {}
    for i = 1, 4 do
        local d = frame:CreateTexture(nil, "OVERLAY")
        d:SetTexture(Theme.WHITE)
        d:SetSize(8, 8)
        d:SetRotation(math.pi / 4)
        d:SetPoint("CENTER", frame, "TOP", (i - 2.5) * 22, -40)
        nav.dots[i] = d
    end

    frame:SetScript("OnHide", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

-- ---------------------------------------------------------------------
-- Public API
-- ---------------------------------------------------------------------
function INS.Show()
    Create()
    state = { step = "welcome", path = nil, choices = {}, custom = nil }
    local C = TomoMod_Config
    if C and C.Hide then C.Hide() end
    dimmer:Show()
    frame:Show()
    if Theme.Animated() then
        frame:SetAlpha(0)
        Theme.FadeTo(frame, 1, 0.35)
    end
    Sound("IG_CHARACTER_INFO_OPEN")
    Show("welcome")
end

--- quiet: put away for a moment (a cinematic starts), not closed for good.
function INS.Hide(quiet)
    if dimmer then dimmer:Hide() end
    if quiet == true then return end
    -- Closing without finishing is a choice too: the fire is not offered
    -- again at every login.
    local ins = DB() and DB().installer
    if type(ins) == "table" and not ins.completed then
        ins.completed = true
        if TMF.Print then TMF.Print(T("Le feu de camp t'attend avec /tmf install.", "The campfire waits for you with /tmf install.")) end
    end
end

function INS.IsShown()
    return dimmer and dimmer:IsShown() and true or false
end

--- Jump to a step, optionally with a path chosen ("full", "discover",
--- "custom"). Used by the diagnostics and by the tests.
function INS.GoTo(step, path)
    if not frame then return end
    if path then state.path = path end
    Show(step)
end

function INS.Finish() Finish() end

function INS.Toggle()
    if dimmer and dimmer:IsShown() then INS.Hide() else INS.Show() end
end
