-- =====================================================================
-- Modules/QOL/Forever/LootRoll.lua -- loot rolls in the Forever look (2.0.1)
--
-- Replaces the game's Need / Greed windows with bars in TMF's colours,
-- stacked under one movable anchor (edit mode, "Loot rolls"):
--
--   * the item in its quality colour, its icon with a quality frame and,
--     when it would be an upgrade for you, the green arrow of the quest
--     rewards (DialogueRewards.lua: usable, higher item level than what
--     you wear in that slot, or the slot empty)
--   * "Binds when picked up" in red, the item level, the time left as a
--     thin bar that turns red in the last seconds
--   * Need, Greed, Disenchant (when someone can) and Pass. A choice the
--     game refuses (your class cannot need it...) is greyed out, the
--     reason in its tooltip.
--
-- After a click the bar stays, dimmed, with your choice, until the roll
-- ends: a Bind on Pickup item asks to confirm (the game's own popup), and
-- if you say no the bar is still there to choose again.
-- Hover: the item; Shift-click: link in chat; Ctrl-click: dressing room.
-- Stands down when XLoot or ElvUI handle the rolls. /tmf rolltest shows
-- two sample bars.
-- =====================================================================

TomoMod_LootRoll = TomoMod_LootRoll or {}
local LR = TomoMod_LootRoll

local FONT      = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local FONT_BOLD = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local WHITE     = "Interface\\Buttons\\WHITE8X8"
local UPGRADE   = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Dialogue\\upgrade.tga"
local SHEEN     = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Codex\\fade_v"

local BRONZE = { 0.620, 0.420, 0.210 }
local GOLD   = { 0.788, 0.635, 0.322 }
local TEXT   = { 0.949, 0.922, 0.859 }
local DIM    = { 0.660, 0.620, 0.540 }
local GREEN  = { 0.450, 0.900, 0.400 }
local RED    = { 0.950, 0.300, 0.250 }

local BAR_W, BAR_H, GAP, MAX_BARS = 320, 44, 6, 8
local ROLL_PASS, ROLL_NEED, ROLL_GREED, ROLL_DE = 0, 1, 2, 3

-- Addons that already redo the roll frames: we leave them alone.
local CONFLICTS = { "XLoot_Group", "XLoot", "ElvUI" }

local IS_FR = GetLocale() == "frFR"
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local function DB() return TomoModForeverDB and TomoModForeverDB.lootRoll end
local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Plain(v) if v ~= nil and not Secret(v) then return v end return nil end

local function AddonLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
    return IsAddOnLoaded and IsAddOnLoaded(name)
end

local function Conflict()
    for _, name in ipairs(CONFLICTS) do
        if AddonLoaded(name) then return name end
    end
end

local function Active()
    local db = DB()
    return db and db.enabled and not Conflict() and true or false
end

-- ---------------------------------------------------------------------
-- The game's frames
-- ---------------------------------------------------------------------
-- UIParent opens the game's roll frames on START_LOOT_ROLL: while TMF
-- shows its own, that event is taken from it (and given back when the
-- option is turned off). Frames opened anyway (another path) are hidden.
local blizzOff = false
local active = {}        -- rollID -> bar (ours)

-- [2.0.1] The game's roll frames, wherever they come from: the named
-- GroupLootFrame1..n of the older clients, and the frames held by
-- GroupLootContainer (its rollFrames list, its children) on the newer
-- ones, which do not always carry those names.
local function BlizzardRollFrames()
    local list, seen = {}, {}
    local function add(f)
        if f and not seen[f] and type(f) == "table" and f.Hide and f.IsShown then
            seen[f] = true
            list[#list + 1] = f
        end
    end
    for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do add(_G["GroupLootFrame" .. i]) end
    local c = _G.GroupLootContainer
    if c then
        if type(c.rollFrames) == "table" then
            for _, f in pairs(c.rollFrames) do add(f) end
        end
        if c.GetChildren then
            for _, f in ipairs({ c:GetChildren() }) do add(f) end
        end
    end
    return list
end

-- A game frame stays only for a roll beyond our eight bars (it then has a
-- rollID we do not show); every other one is hidden while TMF runs.
local function Unwanted(f)
    local id = f.rollID
    return id == nil or active[id] ~= nil
end

-- [2.1.0] A game roll frame is taken out of GroupLootContainer, not only
-- hidden. Hidden alone it stayed in the container's list: the container
-- kept its size and stayed shown, an invisible block over the middle of
-- the screen that caught the mouse after a boss loot (seen with /fstack:
-- GroupLootContainer). Once nothing of the game's is left in it, the
-- container is hidden too; the game shows it again for its next roll.
local function Drop(f)
    local c = _G.GroupLootContainer
    if c and GroupLootContainer_RemoveFrame then pcall(GroupLootContainer_RemoveFrame, c, f) end
    if f:IsShown() then f:Hide() end
end

local function TidyContainer()
    local c = _G.GroupLootContainer
    if not (c and c:IsShown()) then return end
    for _, f in ipairs(BlizzardRollFrames()) do
        if f:IsShown() then return end
    end
    c:Hide()
end

local HideBlizzardFrames
local hookedFrames = {}
local function HookFrames()
    for _, f in ipairs(BlizzardRollFrames()) do
        if not hookedFrames[f] and f.HookScript then
            hookedFrames[f] = true
            f:HookScript("OnShow", function(self)
                if blizzOff and Unwanted(self) then Drop(self); TidyContainer() end
            end)
        end
    end
end

function HideBlizzardFrames()
    if not blizzOff then return end
    HookFrames()
    for _, f in ipairs(BlizzardRollFrames()) do
        if f:IsShown() and Unwanted(f) then Drop(f) end
    end
    TidyContainer()
end

local function SetBlizzard(on)
    if not UIParent then return end
    if on and blizzOff then
        pcall(UIParent.RegisterEvent, UIParent, "START_LOOT_ROLL")
        blizzOff = false
    elseif not on and not blizzOff then
        pcall(UIParent.UnregisterEvent, UIParent, "START_LOOT_ROLL")
        blizzOff = true
        HideBlizzardFrames()
    end
end

-- ---------------------------------------------------------------------
-- Widgets
-- ---------------------------------------------------------------------
local function FS(parent, font, size, color, justify)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(font, size, "")
    f:SetShadowColor(0, 0, 0, 0.9)
    f:SetShadowOffset(1, -1)
    f:SetTextColor(color[1], color[2], color[3])
    f:SetJustifyH(justify or "LEFT")
    return f
end

local function Edge(parent, color, alpha, around)
    around = around or parent
    local lines = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = parent:CreateTexture(nil, "BORDER")
        t:SetTexture(WHITE)
        t:SetVertexColor(color[1], color[2], color[3], alpha or 1)
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT", around, side .. "LEFT", 0, 0)
            t:SetPoint(side .. "RIGHT", around, side .. "RIGHT", 0, 0)
            t:SetHeight(1)
        else
            t:SetPoint("TOP" .. side, around, "TOP" .. side, 0, 0)
            t:SetPoint("BOTTOM" .. side, around, "BOTTOM" .. side, 0, 0)
            t:SetWidth(1)
        end
        lines[#lines + 1] = t
    end
    return lines
end

local function PaintEdge(lines, r, g, b, a)
    for _, t in ipairs(lines) do t:SetVertexColor(r, g, b, a or 1) end
end

local function QualityColor(q)
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return TEXT[1], TEXT[2], TEXT[3]
end

-- Choice buttons: the game's dice, coin, shard and cross.
local CHOICES = {
    { kind = ROLL_NEED,  tex = "Interface\\Buttons\\UI-GroupLoot-Dice",  label = function() return NEED or T("Besoin", "Need") end },
    { kind = ROLL_GREED, tex = "Interface\\Buttons\\UI-GroupLoot-Coin",  label = function() return GREED or T("Cupidité", "Greed") end },
    { kind = ROLL_DE,    tex = "Interface\\Buttons\\UI-GroupLoot-DE",    label = function() return ROLL_DISENCHANT or T("Désenchanter", "Disenchant") end },
    { kind = ROLL_PASS,  tex = "Interface\\Buttons\\UI-GroupLoot-Pass",  label = function() return PASS or T("Passer", "Pass") end },
}

local function ChoiceName(kind)
    for _, c in ipairs(CHOICES) do if c.kind == kind then return c.label() end end
    return "?"
end

-- Why the game refuses a choice (LOOT_ROLL_INELIGIBLE_REASONn).
local function Reason(code)
    if not code or code == 0 then return nil end
    return _G["LOOT_ROLL_INELIGIBLE_REASON" .. code]
end

-- ---------------------------------------------------------------------
-- Bars
-- ---------------------------------------------------------------------
local anchor
local bars = {}          -- pool
local order = {}         -- rollIDs, oldest first
local previewing = false

local Layout, Remove

local function Choose(bar, kind)
    if not bar.rollID then return end
    if bar.sample then
        bar.chosen = kind
        bar:Refresh()
        C_Timer.After(1.2, function() if bar.sample then Remove(bar.rollID) end end)
        return
    end
    if RollOnLoot then RollOnLoot(bar.rollID, kind) end
    bar.chosen = kind
    bar:Refresh()
    -- The game ends our part of the roll with CANCEL_LOOT_ROLL. Should it
    -- not come, an item that needs no confirmation leaves two seconds later;
    -- a Bind on Pickup item waits (its confirmation may be declined).
    if not bar.bop then
        local id = bar.rollID
        C_Timer.After(2, function()
            if active[id] == bar and bar.chosen and bar.chosen == kind then Remove(id) end
        end)
    end
end

local function ChoiceButton(bar, def, prev)
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(24, 24)
    if prev then b:SetPoint("RIGHT", prev, "LEFT", -3, 0) else b:SetPoint("RIGHT", -8, 2) end
    b:SetNormalTexture(def.tex .. "-Up")
    b:SetHighlightTexture(def.tex .. "-Highlight", "ADD")
    b:SetPushedTexture(def.tex .. "-Down")
    b.kind = def.kind
    b:SetScript("OnClick", function(self) Choose(bar, self.kind) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(def.label(), 1, 0.82, 0)
        if self.reason then GameTooltip:AddLine(self.reason, RED[1], RED[2], RED[3], true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function SetChoiceEnabled(b, on, reason)
    b:SetEnabled(on)
    b.reason = (not on) and reason or nil
    local n = b:GetNormalTexture()
    if n then n:SetDesaturated(not on) end
    b:SetAlpha(on and 1 or 0.35)
end

local function NewBar(i)
    local bar = CreateFrame("Frame", "TomoMod_LootRollBar" .. i, anchor)
    bar:SetSize(BAR_W, BAR_H)
    bar:EnableMouse(true)

    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    local FC = TomoMod_ForeverChrome
    if FC and FC.Fill then FC.Fill(bg, 0.96) else bg:SetTexture(WHITE); bg:SetVertexColor(0.07, 0.056, 0.04, 0.96) end
    local sheen = bar:CreateTexture(nil, "BACKGROUND", nil, 1)   -- light from above, like the codex
    sheen:SetTexture(SHEEN)
    sheen:SetAllPoints()
    sheen:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.12)
    bar.edge = Edge(bar, BRONZE, 0.95)

    -- Icon in a frame of its quality colour.
    local slot = CreateFrame("Button", nil, bar)
    slot:SetSize(BAR_H - 8, BAR_H - 8)
    slot:SetPoint("LEFT", 4, 0)
    slot.icon = slot:CreateTexture(nil, "ARTWORK")
    slot.icon:SetPoint("TOPLEFT", 1, -1); slot.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    slot.edge = Edge(slot, GOLD, 1)
    slot.count = FS(slot, FONT_BOLD, 10, TEXT, "RIGHT")
    slot.count:SetPoint("BOTTOMRIGHT", -2, 2)
    slot.up = slot:CreateTexture(nil, "OVERLAY")
    slot.up:SetTexture(UPGRADE)
    slot.up:SetSize(14, 14)
    slot.up:SetPoint("TOPLEFT", -3, 3)
    slot.up:Hide()
    slot:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if bar.sample then
            if bar.link then GameTooltip:SetHyperlink(bar.link) else GameTooltip:AddLine(bar.name or "?") end
        elseif bar.rollID and GameTooltip.SetLootRollItem then
            GameTooltip:SetLootRollItem(bar.rollID)
        end
        if bar.upgrade then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(T("Amélioration pour toi : meilleur niveau d'objet que ce que tu portes à cet emplacement.",
                                  "Upgrade for you: higher item level than what you wear in that slot."), GREEN[1], GREEN[2], GREEN[3], true)
        end
        GameTooltip:Show()
        if IsShiftKeyDown() and GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem() end
    end)
    slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    slot:SetScript("OnClick", function()
        if bar.link and HandleModifiedItemClick then HandleModifiedItemClick(bar.link) end
    end)
    bar.slot = slot

    -- Choice buttons, right to left: Pass, Disenchant, Greed, Need.
    bar.buttons = {}
    local prev
    for k = #CHOICES, 1, -1 do
        local b = ChoiceButton(bar, CHOICES[k], prev)
        bar.buttons[CHOICES[k].kind] = b
        prev = b
    end

    bar.name = FS(bar, FONT_BOLD, 11, TEXT)
    bar.name:SetPoint("TOPLEFT", slot, "TOPRIGHT", 7, -2)
    bar.name:SetPoint("RIGHT", prev, "LEFT", -6, 0)
    bar.name:SetWordWrap(false)
    bar.info = FS(bar, FONT, 9, DIM)
    bar.info:SetPoint("TOPLEFT", bar.name, "BOTTOMLEFT", 0, -3)
    bar.info:SetPoint("RIGHT", prev, "LEFT", -6, 0)
    bar.info:SetWordWrap(false)

    -- Time left: a thin bar along the bottom edge.
    local tb = CreateFrame("StatusBar", nil, bar)
    tb:SetPoint("BOTTOMLEFT", slot, "BOTTOMRIGHT", 7, -1)
    tb:SetPoint("BOTTOMRIGHT", -8, 4)
    tb:SetHeight(3)
    tb:SetStatusBarTexture(WHITE)
    tb:SetStatusBarColor(GOLD[1], GOLD[2], GOLD[3])
    tb:SetMinMaxValues(0, 1)
    local tbg = tb:CreateTexture(nil, "BACKGROUND")
    tbg:SetAllPoints(); tbg:SetTexture(WHITE); tbg:SetVertexColor(0, 0, 0, 0.55)
    bar.timer = tb

    function bar:Refresh()
        local r, g, b = QualityColor(self.quality)
        self.name:SetText(self.name_ or "?")
        self.name:SetTextColor(r, g, b)
        PaintEdge(self.slot.edge, r, g, b, 1)
        self.slot.icon:SetTexture(self.texture)
        self.slot.count:SetText((self.count or 1) > 1 and self.count or "")
        self.slot.up:SetShown(self.upgrade and true or false)
        local info = {}
        if self.chosen then
            info[#info + 1] = string.format(T("Ton choix : %s", "Your choice: %s"), ChoiceName(self.chosen))
        else
            if self.bop then info[#info + 1] = "|cffff4d40" .. (ITEM_BIND_ON_PICKUP or T("Lié quand ramassé", "Binds when picked up")) .. "|r" end
            if self.upgrade then info[#info + 1] = "|cff73e666" .. T("Amélioration", "Upgrade") .. "|r" end
            if self.ilvl then info[#info + 1] = string.format(T("Niveau d'objet %d", "Item level %d"), self.ilvl) end
        end
        self.info:SetText(table.concat(info, "  -  "))
        SetChoiceEnabled(self.buttons[ROLL_NEED], self.canNeed, Reason(self.reasonNeed))
        SetChoiceEnabled(self.buttons[ROLL_GREED], self.canGreed, Reason(self.reasonGreed))
        SetChoiceEnabled(self.buttons[ROLL_DE], self.canDE, Reason(self.reasonDE))
        self.buttons[ROLL_DE]:SetShown(self.canDE or self.reasonDE ~= nil and self.reasonDE ~= 0)
        SetChoiceEnabled(self.buttons[ROLL_PASS], true)
        self:SetAlpha(self.chosen and 0.55 or 1)
    end

    bar:SetScript("OnUpdate", function(self, elapsed)
        self.tick = (self.tick or 0) + elapsed
        if self.tick < 0.1 then return end
        self.tick = 0
        local left
        if self.sample then
            left = (self.endsAt == math.huge) and self.total or math.max(0, (self.endsAt or 0) - GetTime()) * 1000
        elseif self.rollID and GetLootRollTimeLeft then
            left = Plain(GetLootRollTimeLeft(self.rollID))
        end
        if not left then return end
        local total = math.max(1, self.total or 60000)
        local p = math.max(0, math.min(1, left / total))
        self.timer:SetValue(p)
        if left < 5000 then self.timer:SetStatusBarColor(RED[1], RED[2], RED[3])
        else self.timer:SetStatusBarColor(GOLD[1], GOLD[2], GOLD[3]) end
        if left <= 0 and self.sample then Remove(self.rollID) end
    end)
    bar:Hide()
    return bar
end

local function GetBar()
    for i, b in ipairs(bars) do
        if not b.rollID then return b end
        if i >= MAX_BARS then break end
    end
    if #bars >= MAX_BARS then return nil end
    local b = NewBar(#bars + 1)
    bars[#bars + 1] = b
    return b
end

Layout = function()
    local db = DB()
    local up = db and db.grow == "up"
    local y = 0
    for _, id in ipairs(order) do
        local b = active[id]
        if b then
            b:ClearAllPoints()
            if up then b:SetPoint("BOTTOM", anchor, "BOTTOM", 0, y)
            else b:SetPoint("TOP", anchor, "TOP", 0, -y) end
            y = y + BAR_H + GAP
            b:Show()
        end
    end
end

Remove = function(rollID)
    local b = active[rollID]
    if not b then return end
    active[rollID] = nil
    for i = #order, 1, -1 do if order[i] == rollID then table.remove(order, i) end end
    b.rollID, b.sample, b.chosen, b.link = nil, nil, nil, nil
    b:Hide()
    Layout()
end

-- Fills a bar from the game's roll (or from a sample table).
local function Fill(bar, rollID, rollTime, sample)
    bar.rollID, bar.sample, bar.chosen = rollID, sample and true or nil, nil
    bar.total = rollTime or 60000
    bar.tick = 1
    if sample then
        bar.texture, bar.name_, bar.count, bar.quality = sample.texture, sample.name, 1, sample.quality
        bar.bop, bar.canNeed, bar.canGreed, bar.canDE = sample.bop, true, true, sample.de
        bar.reasonNeed, bar.reasonGreed, bar.reasonDE = 0, 0, 0
        bar.link, bar.upgrade, bar.ilvl = sample.link, sample.upgrade, sample.ilvl
        bar.endsAt = GetTime() + bar.total / 1000
    else
        local texture, name, count, quality, bop, canNeed, canGreed, canDE, reasonNeed, reasonGreed, reasonDE = GetLootRollItemInfo(rollID)
        bar.texture, bar.name_, bar.count, bar.quality = Plain(texture), Plain(name), Plain(count) or 1, Plain(quality)
        bar.bop = Plain(bop) and true or false
        bar.canNeed, bar.canGreed, bar.canDE = Plain(canNeed) and true or false, Plain(canGreed) and true or false, Plain(canDE) and true or false
        bar.reasonNeed, bar.reasonGreed, bar.reasonDE = Plain(reasonNeed), Plain(reasonGreed), Plain(reasonDE)
        bar.link = GetLootRollItemLink and Plain(GetLootRollItemLink(rollID)) or nil
        local db = DB()
        local R = TomoMod_DialogueRewards
        bar.upgrade = (db and db.upgrade ~= false and R and R.IsUpgrade and bar.link) and R.IsUpgrade(bar.link, bar.canNeed) or false
        bar.ilvl = (bar.link and R and R.ItemLevel) and R.ItemLevel(bar.link) or nil
        if bar.ilvl and bar.ilvl <= 1 then bar.ilvl = nil end
    end
    bar:Refresh()
end

local function Start(rollID, rollTime)
    if not Active() or not rollID or active[rollID] then return end
    local bar = GetBar()
    if not bar then
        -- More rolls than bars: the game's window takes this one.
        if GroupLootFrame_OpenNewFrame then pcall(GroupLootFrame_OpenNewFrame, rollID, rollTime) end
        return
    end
    active[rollID] = bar
    order[#order + 1] = rollID
    Fill(bar, rollID, rollTime)
    Layout()
    -- The game may open its frame from its own handler of this event,
    -- before or after ours: hidden now and once it is done.
    HideBlizzardFrames()
    if C_Timer and C_Timer.After then C_Timer.After(0, HideBlizzardFrames) end
    if PlaySound and SOUNDKIT and SOUNDKIT.UI_LOOT_ROLL_START then pcall(PlaySound, SOUNDKIT.UI_LOOT_ROLL_START) end
end

-- ---------------------------------------------------------------------
-- Anchor and preview
-- ---------------------------------------------------------------------
local function CreateAnchor()
    if anchor then return anchor end
    anchor = CreateFrame("Frame", "TomoMod_LootRollAnchor", UIParent)
    anchor:SetSize(BAR_W, BAR_H)
    anchor:SetFrameStrata("HIGH")
    anchor:SetClampedToScreen(true)
    return anchor
end

local function ApplyPosition()
    local db = DB()
    CreateAnchor()
    local U = TomoMod_Utils
    if db and db.position and U and U.ApplyFramePosition then
        U.ApplyFramePosition(anchor, db.position)
    else
        anchor:ClearAllPoints()
        anchor:SetPoint("TOP", UIParent, "TOP", 0, -260)
    end
    anchor:SetScale(db and db.scale or 1)
end

local SAMPLES = {
    { texture = 135274, name = T("Lame d'exemple du tirage", "Sample roll blade"), quality = 3, bop = true, de = true, upgrade = true, ilvl = 52, link = nil },
    { texture = 133117, name = T("Cape d'exemple", "Sample cloak"), quality = 2, bop = false, de = true, upgrade = false, ilvl = 41, link = nil },
}

--- Sample bars (edit mode, /tmf rolltest, the options' Test button).
--- hold: they stay until turned off (edit mode), else 30 seconds.
function LR.Preview(on, hold)
    CreateAnchor()
    if on == nil then on = not previewing end
    -- Samples use negative ids: they never meet a real roll.
    for _, id in ipairs({ -1, -2 }) do if active[id] then Remove(id) end end
    previewing = on and true or false
    if not on then return end
    ApplyPosition()
    for i, s in ipairs(SAMPLES) do
        local bar = GetBar()
        if not bar then break end
        local id = -i
        active[id] = bar
        order[#order + 1] = id
        Fill(bar, id, 30000, s)
        if hold then bar.endsAt = math.huge end
    end
    Layout()
end

function LR.IsPreview() return previewing end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "START_LOOT_ROLL" then
        Start(a1, a2)
    elseif event == "CANCEL_LOOT_ROLL" then
        Remove(a1)
    elseif event == "CANCEL_ALL_LOOT_ROLLS" then
        for id in pairs(active) do if id > 0 then Remove(id) end end
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- Rolls still running after a /reload (the newer clients list them).
        if Active() and C_LootHistory and C_LootHistory.GetActiveLootRollIDs and GetLootRollTimeLeft then
            local ok, ids = pcall(C_LootHistory.GetActiveLootRollIDs)
            if ok and type(ids) == "table" then
                for _, id in ipairs(ids) do
                    local left = GetLootRollTimeLeft and Plain(GetLootRollTimeLeft(id))
                    if left and left > 0 then Start(id, 60000) end
                end
            end
        end
    end
end)

function LR.ApplySettings()
    local on = Active()
    SetBlizzard(not on)
    ApplyPosition()
    if on then
        ev:RegisterEvent("START_LOOT_ROLL")
        ev:RegisterEvent("CANCEL_LOOT_ROLL")
        pcall(ev.RegisterEvent, ev, "CANCEL_ALL_LOOT_ROLLS")
        ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    else
        ev:UnregisterAllEvents()
        for id in pairs(active) do Remove(id) end
        previewing = false
    end
    for _, id in ipairs(order) do
        local b = active[id]
        if b then b:Refresh() end
    end
    Layout()
end

function LR.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    LR.ApplySettings()
end

--- /tmf rolltest
function LR.Test()
    if not Active() then
        local c = Conflict()
        if c then
            print("|cffffd100TomoModForever|r " .. string.format(T("Les tirages de butin sont gérés par %s : TMF ne les affiche pas.",
                "Loot rolls are handled by %s: TMF does not show them."), c))
        else
            print("|cffffd100TomoModForever|r " .. T("La fenêtre de tirage TMF est désactivée (Confort > Tirages de butin).",
                "The TMF roll window is off (Comfort > Loot rolls)."))
        end
        return
    end
    LR.Preview(true)
end

function LR.Initialize()
    if not DB() then return end
    CreateAnchor()
    -- The game's frame may open through another path: hide it while ours run.
    if hooksecurefunc and GroupLootFrame_OpenNewFrame then
        hooksecurefunc("GroupLootFrame_OpenNewFrame", function()
            if Active() then HideBlizzardFrames() end
        end)
    end
    -- Newer clients add their frames to GroupLootContainer (pooled frames).
    if hooksecurefunc and GroupLootContainer_AddFrame then
        hooksecurefunc("GroupLootContainer_AddFrame", function()
            if Active() then HideBlizzardFrames() end
        end)
    end
    if GroupLootContainer and GroupLootContainer.HookScript then
        GroupLootContainer:HookScript("OnShow", function()
            if Active() then HideBlizzardFrames() end
        end)
    end
    LR.ApplySettings()
    if TomoMod_Movers and TomoMod_Movers.RegisterEntry then
        TomoMod_Movers.RegisterEntry({
            id       = "lootRoll",   -- 2.0 edit mode: native element of the same id
            label    = T("Tirages de butin", "Loot rolls"),
            unlock   = function() LR.Preview(true, true) end,
            lock     = function() LR.Preview(false) end,
            isActive = function() return Active() end,
        })
    end
end
