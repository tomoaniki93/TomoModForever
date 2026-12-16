-- =====================================================================
-- Modules/QOL/Forever/Triage.lua -- what to throw away, what to loot
--
-- Ranks the items of your bags from the cheapest to sell to the dearest,
-- so you know what to drop or sell first when the bags are full:
--
--   * In TomoMod's bags, a number on the cheapest items (1 = first to go),
--     when the bags are nearly full (or always, or never).
--   * In the loot window, with full bags, a gold coin on each item worth
--     more than the bag item it would replace: the dearest loot is paired
--     with your cheapest item, the next with the next, and so on. Loot that
--     fits on a stack you already carry needs no room and gets nothing.
--   * In tooltips: "To throw away #3" with the stack's vendor value, and on
--     loot, which bag item to drop for it.
--   * In the bag space banner: how many items can go.
--
-- Never ranked (never suggested): items pinned in TomoMod's bags (middle
-- click), quest items, items an objective of your quest log asks for,
-- items with no vendor price, ammunition, and anything above green.
-- Only regular bags count (not quivers, ammo pouches or soul bags).
-- =====================================================================

TomoMod_Triage = TomoMod_Triage or {}
local TR = TomoMod_Triage

local BAG_FIRST, BAG_LAST = 0, (NUM_BAG_SLOTS or 4)
local MAX_QUALITY = 2            -- grey, white, green
local CLASS_PROJECTILE = 6       -- arrows, bullets: a hunter needs them
local GOLD_ICON = "Interface\\MoneyFrame\\UI-GoldIcon"

local function T(fr, en) return (GetLocale() == "frFR") and fr or en end
local function DB() return TomoModForeverDB and TomoModForeverDB.triage end
local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Plain(v) if Secret(v) then return nil end return v end

local function Coins(copper)
    copper = math.floor(copper or 0)
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then return string.format("%dg %ds", g, s) end
    if s > 0 then return string.format("%ds %dc", s, c) end
    return c .. "c"
end
TR.Coins = Coins

-- ---------------------------------------------------------------------
-- Item facts
-- ---------------------------------------------------------------------
-- Vendor price per unit, class and max stack; nil until the client has the
-- item (GET_ITEM_INFO_RECEIVED then ranks again).
local function ItemFacts(item)
    if not (item and C_Item and C_Item.GetItemInfo) then return nil end
    local name, _, quality, _, _, _, _, maxStack, _, _, price, classID = C_Item.GetItemInfo(item)
    if Plain(name) == nil then return nil end
    return Plain(price) or 0, Plain(classID), Plain(maxStack) or 1, Plain(quality)
end

-- ---------------------------------------------------------------------
-- Items your quest log asks for (by name: objectives give no item ID)
-- ---------------------------------------------------------------------
-- questNeeds[name] = { title = quest title, have = n, need = n }
-- Also read by the bags (gold quest border) and the bag tooltips.
local questNeeds = {}

-- Names are compared through this key. The quest log and the item do not
-- always spell a name the same way: "Chair croustillante d'araignée" came
-- with a typographic apostrophe on one side and a straight one on the
-- other, so the item was neither marked nor kept out of the throw-away
-- list (player report). Apostrophes, (narrow) no-break spaces, repeated
-- spaces and ASCII case are folded.
local function NameKey(name)
    if type(name) ~= "string" or Secret(name) then return nil end
    local k = name
        :gsub("\226\128\153", "'")    -- right single quotation mark
        :gsub("\226\128\152", "'")    -- left single quotation mark
        :gsub("\202\188", "'")         -- modifier letter apostrophe
        :gsub("[`\180]", "'")
        :gsub("\194\160", " ")         -- no-break space
        :gsub("\226\128\175", " ")    -- narrow no-break space (French " : ")
        :gsub("%s+", " ")
        :lower()
    -- string.lower only folds ASCII: also fold the Latin-1 capitals
    -- (U+00C0-U+00DE except the multiplication sign), so "Écailles" and
    -- "écailles" give the same key.
    k = k:gsub("\195([\128-\158])", function(c)
        if c == "\151" then return nil end
        return "\195" .. string.char(c:byte() + 32)
    end)
    k = k:match("^%s*(.-)%s*$")
    if k == "" then return nil end
    return k
end

local function ObjectiveCounts(text)
    if type(text) ~= "string" or Secret(text) then return nil end
    local have, need = text:match("(%d+)%s*/%s*(%d+)")
    return tonumber(have), tonumber(need)
end

-- Finished objectives count too: the items still have to be handed in, so
-- a "6/6" stack must keep its quest border and stay off the throw-away
-- list until the quest is turned in (player report). When two quests ask
-- for the same item, an unfinished objective wins over a finished one.
local function AddNeed(name, title, text, finished)
    local key = NameKey(name)
    if not key then return end
    local old = questNeeds[key]
    if old and not (old.finished and not finished) then return end
    local have, need = ObjectiveCounts(text)
    questNeeds[key] = { title = Plain(title), have = have, need = need, finished = finished and true or false }
end

local function ObjectiveItemName(text)
    if type(text) ~= "string" or Secret(text) then return nil end
    -- "Wolf Meat: 3/8", "Viande de loup : 3/8" (French puts a space before
    -- the colon, sometimes a no-break one) or "3/8 Wolf Meat". Spaces around
    -- the name are dropped.
    text = text:gsub("\194\160", " "):gsub("\226\128\175", " ")
    local name = text:match("^(.-)%s*:%s*%d+%s*/%s*%d+") or text:match("^%d+%s*/%s*%d+%s+(.+)$")
    name = name and name:match("^%s*(.-)%s*$")
    if name and name ~= "" then return name end
end

local function ScanQuestLog()
    wipe(questNeeds)
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo and C_QuestLog.GetQuestObjectives then
        local n = C_QuestLog.GetNumQuestLogEntries() or 0
        for i = 1, n do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID then
                for _, o in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
                    if o.type == "item" then
                        AddNeed(ObjectiveItemName(o.text), info.title, o.text, o.finished)
                    end
                end
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogLeaderBoard then
        local n = GetNumQuestLogEntries() or 0
        for i = 1, n do
            local objectives = GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(i) or 0
            local title = GetQuestLogTitle and GetQuestLogTitle(i)
            for o = 1, objectives do
                local text, kind, finished = GetQuestLogLeaderBoard(o, i)
                if kind == "item" then
                    AddNeed(ObjectiveItemName(text), title, text, finished)
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------
-- Ranking
-- ---------------------------------------------------------------------
local state = {
    dirty = true,
    ranked = {},       -- { bag, slot, link, itemID, count, value }, cheapest first
    rankOf = {},       -- ["bag:slot"] = rank
    free = 0, total = 0,
    stacks = {},       -- [itemID] = room left on stacks you carry
    pending = false,   -- some items were not loaded yet
}

local function IsPinned(itemID)
    local bags = TomoModForeverDB and TomoModForeverDB.bagsV4
    local pinned = bags and bags.pinned and bags.pinned.items
    return pinned and pinned[itemID] and true or false
end

local function Rebuild()
    state.dirty = false
    state.pending = false
    wipe(state.ranked)
    wipe(state.rankOf)
    wipe(state.stacks)
    state.free, state.total = 0, 0
    if not C_Container then return end

    for bag = BAG_FIRST, BAG_LAST do
        local slots = Plain(C_Container.GetContainerNumSlots(bag)) or 0
        local free, family = C_Container.GetContainerNumFreeSlots(bag)
        if slots > 0 and (Plain(family) or 0) == 0 then
            state.total = state.total + slots
            state.free = state.free + (Plain(free) or 0)
            for slot = 1, slots do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                local itemID = info and Plain(info.itemID)
                if itemID then
                    local link = Plain(info.hyperlink) or itemID
                    local count = Plain(info.stackCount) or 1
                    local price, classID, maxStack, quality = ItemFacts(link)
                    if price == nil then
                        state.pending = true
                    else
                        if maxStack > count then
                            state.stacks[itemID] = (state.stacks[itemID] or 0) + (maxStack - count)
                        end
                        quality = Plain(info.quality) or quality or 0
                        local name = Plain(info.itemName) or (C_Item.GetItemNameByID and Plain(C_Item.GetItemNameByID(itemID)))
                        local questInfo = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
                        local isQuest = Plain(info.isQuestItem) or (questInfo and (Plain(questInfo.isQuestItem) or Plain(questInfo.questID)))
                        local keep = isQuest or quality > MAX_QUALITY or price <= 0 or Plain(info.hasNoValue)
                            or classID == CLASS_PROJECTILE or IsPinned(itemID) or (name and questNeeds[NameKey(name) or ""])
                        if not keep then
                            state.ranked[#state.ranked + 1] = {
                                bag = bag, slot = slot, link = link, itemID = itemID,
                                count = count, value = price * count, name = name,
                            }
                        end
                    end
                end
            end
        end
    end
    table.sort(state.ranked, function(a, b)
        if a.value ~= b.value then return a.value < b.value end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    for i, e in ipairs(state.ranked) do state.rankOf[e.bag .. ":" .. e.slot] = i end
end

local function Fresh()
    if state.dirty then Rebuild() end
    return state
end

-- Public: what an item objective of the quest log (finished or not) says
-- about an item, by name: { title, have, need, finished }, or nil.
function TR.QuestNeed(name)
    local key = NameKey(name)
    return key and questNeeds[key] or nil
end

-- Public: quest status of a bag slot.
--   "starter" : starts a quest you do not have (Blizzard's "!" mark)
--   "quest"   : a quest item, or an item an objective of a quest still in
--               the log asks for (finished or not: it has to be handed in)
--   nil       : neither
-- Second value: the objective entry when the quest log asks for it.
function TR.QuestStatus(bag, slot)
    if not C_Container then return nil end
    local qi = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
    if qi and Plain(qi.questID) and not Plain(qi.isActive) then return "starter" end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info then return nil end
    local name = Plain(info.itemName)
    if not name and info.itemID and C_Item and C_Item.GetItemNameByID then name = Plain(C_Item.GetItemNameByID(info.itemID)) end
    local key = NameKey(name)
    local need = key and questNeeds[key]
    if need or Plain(info.isQuestItem) or (qi and (Plain(qi.isQuestItem) or Plain(qi.questID))) then
        return "quest", need
    end
    return nil
end

-- Public: the rank of a bag slot (1 = cheapest), its entry.
function TR.RankOf(bag, slot)
    local s = Fresh()
    local r = s.rankOf[bag .. ":" .. slot]
    return r, r and s.ranked[r]
end

function TR.Count()
    local s = Fresh()
    local value = 0
    for _, e in ipairs(s.ranked) do value = value + e.value end
    return #s.ranked, value
end

local function NearlyFull(s)
    if s.free == 0 then return true end
    local alert = TomoModForeverDB and TomoModForeverDB.bagAlert
    local threshold = alert and alert.threshold or 90
    return s.total > 0 and (s.total - s.free) / s.total * 100 >= threshold
end

-- How many numbers the bags show right now (0 = none).
function TR.BadgeLimit()
    local db = DB()
    if not (db and db.enabled) or db.badges == "off" then return 0 end
    local s = Fresh()
    if db.badges ~= "always" and not NearlyFull(s) then return 0 end
    -- With the loot window open and full bags, every item paired with a loot.
    local limit = db.badgeCount or 5
    if state.lootPairs and #state.lootPairs > limit then limit = #state.lootPairs end
    return limit
end

-- ---------------------------------------------------------------------
-- Loot coins
-- ---------------------------------------------------------------------
local coins = {}           -- [loot button] = coin frame

local function LootEntries()
    local out = {}
    local n = GetNumLootItems and GetNumLootItems() or 0
    for slot = 1, n do
        local hasItem = LootSlotHasItem and LootSlotHasItem(slot)
        local link = hasItem and GetLootSlotLink and Plain(GetLootSlotLink(slot))
        if link then
            local _, _, qty, _, _, _, isQuestItem = GetLootSlotInfo(slot)
            qty = Plain(qty) or 1
            local itemID = C_Item.GetItemInfoInstant and Plain((C_Item.GetItemInfoInstant(link)))
            local price = ItemFacts(link)
            local fits = itemID and (state.stacks[itemID] or 0) >= qty
            out[#out + 1] = {
                slot = slot, link = link, qty = qty, fits = fits,
                quest = Plain(isQuestItem) and true or false,
                value = (price or 0) * qty,
            }
        end
    end
    return out
end

-- Dearest loot with your cheapest item, and so on; a loot worth more than
-- its pair (or needed by a quest) gets the coin.
local function PairLoot()
    state.lootPairs = nil
    state.lootBySlot = {}
    local db = DB()
    if not (db and db.enabled and db.lootCoins) then return end
    local s = Fresh()
    if s.free > 0 then return end
    local loot = {}
    for _, e in ipairs(LootEntries()) do
        if not e.fits then loot[#loot + 1] = e end
    end
    table.sort(loot, function(a, b)
        if a.quest ~= b.quest then return a.quest end
        return a.value > b.value
    end)
    state.lootPairs = {}
    for i, e in ipairs(loot) do
        local victim = s.ranked[i]
        e.victim = victim
        e.worth = e.quest or (victim ~= nil and e.value > victim.value)
        state.lootPairs[i] = e
        state.lootBySlot[e.slot] = e
    end
end

local function CoinFor(button)
    local c = coins[button]
    if c then return c end
    c = CreateFrame("Frame", nil, button)
    c:SetSize(16, 16)
    c:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 4)
    c:SetFrameLevel(button:GetFrameLevel() + 5)
    local tex = c:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetTexture(GOLD_ICON)
    c:Hide()
    coins[button] = c
    return c
end

-- Loot buttons of the open loot window, with their loot slot: the classic
-- LootButton1..n (button.slot) or a scroll box of loot elements.
local function EachLootButton(callback)
    local i = 1
    while _G["LootButton" .. i] do
        local b = _G["LootButton" .. i]
        if b:IsShown() and b.slot then callback(b, b.slot) end
        i = i + 1
    end
    local box = LootFrame and LootFrame.ScrollBox
    if box and box.ForEachFrame then
        pcall(box.ForEachFrame, box, function(frame)
            local data = frame.GetElementData and frame:GetElementData()
            local slot = data and (data.slotIndex or data.slot)
            if slot then callback(frame.Item or frame, slot) end
        end)
    end
end

local function RefreshCoins()
    for _, c in pairs(coins) do c:Hide() end
    if not state.lootBySlot then return end
    EachLootButton(function(button, slot)
        local e = state.lootBySlot[slot]
        if e and e.worth then CoinFor(button):Show() end
    end)
end

local function RefreshBags()
    local bags = TomoMod_BagSkin
    local slots = bags and bags.Modules and bags.Modules.Slots
    if slots and slots.Refresh and bags.IsVisible and bags.IsVisible() then
        pcall(slots.Refresh, slots, false)
    end
end

-- [1.4.3] A full redraw of the bag slots costs ~10 ms (/tmf perf: the
-- worst spikes, on every BAG_UPDATE_DELAYED while looting). The bags only
-- show something of the loot through how many items get a number
-- (NearlyFull raises the limit to the number of pairs), so they are
-- redrawn only when that number changes; on BAG_UPDATE_DELAYED BagBridge
-- redraws them anyway, then only a changed count asks again, next frame.
local function PairCount() return state.lootPairs and #state.lootPairs or 0 end
local refreshQueued = false
local function QueueRefreshBags()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0, function() refreshQueued = false; RefreshBags() end)
end

local function OnLootChanged()
    local before = PairCount()
    state.dirty = true
    PairLoot()
    RefreshCoins()
    if PairCount() ~= before then QueueRefreshBags() end
end

local function OnLootClosed()
    local had = PairCount() > 0
    state.lootPairs, state.lootBySlot = nil, nil
    for _, c in pairs(coins) do c:Hide() end
    if had then QueueRefreshBags() end
end

-- ---------------------------------------------------------------------
-- Tooltips
-- ---------------------------------------------------------------------
local GOLD = { 1, 0.82, 0 }
local GREY = { 0.72, 0.72, 0.72 }
local DISCARD = { 1.00, 0.40, 0.28 }   -- same coral as the bag slot edge

local function QuestMarksOn()
    local bags = TomoModForeverDB and TomoModForeverDB.bagsV4
    return not (bags and bags.slots and bags.slots.questMarks == false)
end

local function AddBagLine(tip, bag, slot)
    -- Which quest wants this item, and how far along: so it is not sold.
    if QuestMarksOn() then
        local status, need = TR.QuestStatus(bag, slot)
        if need and need.title then
            local progress = (need.have and need.need) and string.format(" (%d/%d)", need.have, need.need) or ""
            tip:AddLine(string.format(T("Quête : %s%s", "Quest: %s%s"), need.title, progress), GOLD[1], GOLD[2], GOLD[3], true)
            tip:Show()
        elseif status == "quest" and MerchantFrame and MerchantFrame:IsShown() then
            tip:AddLine(T("Objet de quête : à garder", "Quest item: keep it"), GOLD[1], GOLD[2], GOLD[3])
            tip:Show()
        end
    end
    local db = DB()
    if not (db and db.enabled and db.tooltip) then return end
    local rank, e = TR.RankOf(bag, slot)
    if rank then
        tip:AddLine(string.format(T("À jeter n°%d  -  %s", "To throw away #%d  -  %s"), rank, Coins(e.value)), DISCARD[1], DISCARD[2], DISCARD[3])
        tip:Show()
    end
end

local function AddLootLine(tip, slot)
    local db = DB()
    if not (db and db.enabled and db.tooltip and state.lootBySlot) then return end
    local e = state.lootBySlot[slot]
    if not e then return end
    if e.victim then
        local name = e.victim.name or e.victim.link
        if e.worth then
            tip:AddLine(string.format(T("Vaut le coup : jette %s (%s)", "Worth it: drop %s (%s)"), tostring(name), Coins(e.victim.value)), GOLD[1], GOLD[2], GOLD[3], true)
        else
            tip:AddLine(string.format(T("Vaut moins que %s (%s)", "Worth less than %s (%s)"), tostring(name), Coins(e.victim.value)), GREY[1], GREY[2], GREY[3], true)
        end
    elseif e.quest then
        tip:AddLine(T("Objet de quête : fais de la place", "Quest item: make room"), GOLD[1], GOLD[2], GOLD[3])
    end
    tip:Show()
end

-- ---------------------------------------------------------------------
-- Settings and events
-- ---------------------------------------------------------------------
function TR.ApplySettings()
    state.dirty = true
    if GetNumLootItems and (GetNumLootItems() or 0) > 0 then OnLootChanged() else RefreshBags() end
end

function TR.Initialize()
    if TR.initialized or not DB() then return end
    TR.initialized = true

    local f = CreateFrame("Frame")
    for _, e in ipairs({ "BAG_UPDATE", "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "GET_ITEM_INFO_RECEIVED",
                         "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "PLAYER_ENTERING_WORLD" }) do
        pcall(f.RegisterEvent, f, e)
    end
    local questPending = false
    f:SetScript("OnEvent", function(_, event)
        if event == "QUEST_LOG_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
            -- The quest log fires in bursts: read it once per frame.
            if questPending then return end
            questPending = true
            C_Timer.After(0, function()
                questPending = false
                ScanQuestLog()
                state.dirty = true
                RefreshBags()   -- quest borders follow the log
            end)
        elseif event == "BAG_UPDATE" then
            state.dirty = true
        elseif event == "GET_ITEM_INFO_RECEIVED" then
            if state.pending then
                state.dirty = true
                RefreshBags()
            end
        elseif event == "BAG_UPDATE_DELAYED" then
            state.dirty = true
            if state.lootBySlot then OnLootChanged() end
        elseif event == "LOOT_OPENED" or event == "LOOT_SLOT_CLEARED" then
            -- After Blizzard has laid out its loot buttons.
            C_Timer.After(0, OnLootChanged)
        elseif event == "LOOT_CLOSED" then
            OnLootClosed()
        end
    end)

    if GameTooltip and GameTooltip.SetBagItem then
        hooksecurefunc(GameTooltip, "SetBagItem", function(tip, bag, slot) pcall(AddBagLine, tip, bag, slot) end)
    end
    if GameTooltip and GameTooltip.SetLootItem then
        hooksecurefunc(GameTooltip, "SetLootItem", function(tip, slot) pcall(AddLootLine, tip, slot) end)
    end
    -- Pinning in TomoMod's bags changes what can go.
    local bags = TomoMod_BagSkin
    local data = bags and bags.Modules and bags.Modules.Data
    if data and data.TogglePinned then
        hooksecurefunc(data, "TogglePinned", function() state.dirty = true end)
    end
end

-- For tests and /tmf triage.
function TR.Debug()
    local s = Fresh()
    local function P(...) print("|cffc9a252[TMF tri]|r", ...) end
    P(string.format("free %d / %d, ranked %d, waiting for item data: %s", s.free, s.total, #s.ranked, tostring(s.pending)))
    for i = 1, math.min(5, #s.ranked) do
        local e = s.ranked[i]
        P(string.format("#%d %s x%d = %s", i, tostring(e.name or e.link), e.count, Coins(e.value)))
    end
    local needs = {}
    for name in pairs(questNeeds) do needs[#needs + 1] = name end
    P("quest log asks for:", #needs > 0 and table.concat(needs, ", ") or "-")
end
