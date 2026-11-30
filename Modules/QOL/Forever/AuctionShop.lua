-- =====================================================================
-- AuctionShop.lua -- buy a recipe's reagents at the auction house (1.4.4)
-- =====================================================================
-- With the auction house open, the recipe page of a profession gets a
-- "Find the reagents" button. It opens a window beside the auction house
-- listing the recipe's reagents for the number to craft: how many are
-- needed, how many are in the bags, what is missing, the price known from
-- the last scan. Each line searches the auction house and buys what is
-- missing, the cheapest first, after showing the exact price.
--
-- Expert mode only, like everything about the auction house in TMF.
--
-- Written for TMF (Auctionator is "All Rights Reserved": no code taken).
-- Game facts used, as Forever has them: the professions window is the
-- modern one (ProfessionsFrame.CraftingPage.SchematicForm,
-- C_TradeSkillUI.GetRecipeSchematic: basic reagent slots, first itemID,
-- quantityRequired); the auction house search and purchase of
-- C_AuctionHouse: SendSearchQuery(itemKey), COMMODITY_ / ITEM_SEARCH_
-- RESULTS_UPDATED, StartCommoditiesPurchase then COMMODITY_PRICE_UPDATED
-- then ConfirmCommoditiesPurchase, PlaceBid(auctionID, buyout) for items
-- sold one auction at a time. Purchases only ever start from a click.
-- =====================================================================

TomoMod_AuctionShop = TomoMod_AuctionShop or {}
local SH = TomoMod_AuctionShop

local FONT = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local FONT_M = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local IS_FR = GetLocale() == "frFR"
local GOLD = { 1, 0.82, 0.35 }
local BRONZE = { 0.55, 0.42, 0.22 }
local ROW_H = 46

local function DB() return TomoModForeverDB and TomoModForeverDB.auctionScan end
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local function P(msg) print("|cffffd100TomoModForever|r " .. msg) end

local function Expert()
    local g = TomoModForeverDB and TomoModForeverDB.configGUI
    return type(g) == "table" and g.expert == true
end

--- Turned on, the reagent button wanted, and the settings in expert mode.
function SH.IsActive()
    local db = DB()
    return (db and db.enabled and db.shop ~= false and Expert()) and true or false
end

local function AHOpen() return AuctionHouseFrame and AuctionHouseFrame:IsShown() or false end
local function Money(c) return TomoMod_AuctionScan and TomoMod_AuctionScan.Money(c) or tostring(c) end

-- ---------------------------------------------------------------------
-- Recipe
-- ---------------------------------------------------------------------
local function Form()
    local pf = ProfessionsFrame
    return pf and pf.CraftingPage and pf.CraftingPage.SchematicForm
end

local function CraftCount()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local box = page and page.CreateMultipleInputBox
    if box and box.GetValue then
        local ok, v = pcall(box.GetValue, box)
        if ok and tonumber(v) and tonumber(v) > 0 then return math.floor(tonumber(v)) end
    end
    return 1
end

-- { name, recipeID, reagents = { { itemID, per } } } of the recipe shown.
local function CurrentRecipe()
    local form = Form()
    if not (form and form.GetRecipeInfo) then return nil end
    local ok, info = pcall(form.GetRecipeInfo, form)
    if not ok or type(info) ~= "table" or not info.recipeID then return nil end
    local okS, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, info.recipeID, false)
    if not okS or type(schematic) ~= "table" then return nil end
    local list = {}
    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        local reagent = slot.reagents and slot.reagents[1]
        if reagent and reagent.itemID and (basic == nil or slot.reagentType == basic) then
            list[#list + 1] = { itemID = reagent.itemID, per = slot.quantityRequired or 1 }
        end
    end
    return { name = info.name, recipeID = info.recipeID, reagents = list }
end

-- ---------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------
local win
local rows = {}
local recipe, count = nil, 1
local busy            -- the row a search or purchase is for

local function Owned(id)
    local n = C_Item.GetItemCount and C_Item.GetItemCount(id, false) or GetItemCount(id)
    return tonumber(n) or 0
end

local function Known(id)
    local AS = TomoMod_AuctionScan
    local h = AS and AS.House and AS.House(false)
    local e = h and h.items[tostring(id)]
    return e and e.m
end

local UpdateRows, Search, Buy

local function NewRow(i)
    local r = CreateFrame("Frame", nil, win.list)
    r:SetSize(316, ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.03 or 0)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(30, 30)
    r.icon:SetPoint("LEFT", 6, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.name = r:CreateFontString(nil, "OVERLAY")
    r.name:SetFont(FONT_M, 11, "")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 1)
    r.name:SetWidth(170)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.need = r:CreateFontString(nil, "OVERLAY")
    r.need:SetFont(FONT_M, 10, "")
    r.need:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.need:SetJustifyH("LEFT")
    r.price = r:CreateFontString(nil, "OVERLAY")
    r.price:SetFont(FONT_M, 10, "")
    r.price:SetPoint("TOPLEFT", r.need, "BOTTOMLEFT", 0, -2)
    r.price:SetJustifyH("LEFT")
    r.price:SetTextColor(0.75, 0.72, 0.65)
    local b = CreateFrame("Button", nil, r, "BackdropTemplate")
    b:SetSize(86, 24)
    b:SetPoint("RIGHT", -6, 0)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b:SetBackdropColor(0.18, 0.13, 0.07, 1)
    b:SetBackdropBorderColor(GOLD[1] * 0.8, GOLD[2] * 0.8, GOLD[3] * 0.8, 1)
    b.t = b:CreateFontString(nil, "OVERLAY")
    b.t:SetFont(FONT, 11, "")
    b.t:SetPoint("CENTER")
    b.t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.12)
    b:SetScript("OnDisable", function(s) s:SetAlpha(0.45) end)
    b:SetScript("OnEnable", function(s) s:SetAlpha(1) end)
    b:SetScript("OnClick", function()
        local d = r.data
        if not d then return end
        if d.stage == "confirm" then Buy(r, true)
        elseif d.stage == "ready" then Buy(r, false)
        else Search(r) end
    end)
    r.button = b
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        if not self.data then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetItemByID(self.data.itemID)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

local function Total()
    local sum, unknown = 0, false
    for _, r in ipairs(rows) do
        local d = r:IsShown() and r.data
        if d and d.missing > 0 then
            local unit = d.unit or Known(d.itemID)
            if unit then sum = sum + unit * d.missing else unknown = true end
        end
    end
    return sum, unknown
end

UpdateRows = function()
    if not (win and recipe) then return end
    win.title:SetText(recipe.name or T("Composants", "Reagents"))
    win.count:SetText(tostring(count))
    for i, rg in ipairs(recipe.reagents) do
        local r = rows[i] or NewRow(i)
        rows[i] = r
        local d = r.data
        if not d or d.itemID ~= rg.itemID then
            d = { itemID = rg.itemID }
            r.data = d
        end
        d.need = rg.per * count
        d.have = Owned(rg.itemID)
        d.missing = math.max(0, d.need - d.have)
        r.icon:SetTexture(C_Item.GetItemIconByID(rg.itemID))
        r.name:SetText(C_Item.GetItemNameByID(rg.itemID) or ("item " .. rg.itemID))
        local col = d.missing > 0 and "|cffff9060" or "|cff60d060"
        r.need:SetText(string.format(T("Il faut %d, tu en as %d : %s%s|r", "Need %d, you have %d: %s%s|r"),
            d.need, d.have, col, d.missing > 0 and string.format(T("%d à acheter", "%d to buy"), d.missing) or T("OK", "OK")))
        if d.stage == "notfound" then
            r.price:SetText("|cffff6040" .. T("Rien à l'hôtel des ventes", "None at the auction house") .. "|r")
        elseif d.cost then
            r.price:SetText(string.format(T("%d pour %s (%s l'unité)", "%d for %s (%s each)"), d.buyQty, Money(d.cost), Money(d.unit)))
        else
            local k = Known(rg.itemID)
            r.price:SetText(k and string.format(T("Dernier scan : %s l'unité", "Last scan: %s each"), Money(k)) or T("Prix inconnu", "Price unknown"))
        end
        local b = r.button
        if d.missing <= 0 then
            b.t:SetText(T("OK", "OK")); b:Disable()
        elseif busy and busy ~= r then
            b:Disable()
        else
            b:Enable()
            if d.stage == "confirm" then b.t:SetText(T("Confirmer", "Confirm"))
            elseif d.stage == "ready" then b.t:SetText(T("Acheter", "Buy"))
            elseif d.stage == "searching" or d.stage == "buying" then b.t:SetText("..."); b:Disable()
            else b.t:SetText(T("Chercher", "Search")) end
        end
        r:Show()
    end
    for i = #recipe.reagents + 1, #rows do rows[i]:Hide(); rows[i].data = nil end
    local n = #recipe.reagents
    win.list:SetHeight(math.max(1, n * ROW_H))
    win:SetHeight(112 + n * ROW_H)
    local sum, unknown = Total()
    win.total:SetText(string.format(T("Total estimé : %s%s", "Estimated total: %s%s"), Money(sum), unknown and T(" (prix manquants)", " (prices missing)") or ""))
end

local function Place()
    win:ClearAllPoints()
    local panel = TomoMod_AuctionScanPanel
    if panel and panel:IsShown() then
        win:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 0, -8)
    else
        win:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 6, -24)
    end
end

local function Build()
    if win then return end
    win = CreateFrame("Frame", "TomoMod_AuctionShopFrame", AuctionHouseFrame or UIParent, "BackdropTemplate")
    win:SetSize(330, 200)
    win:SetFrameStrata("HIGH")
    win:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    win:SetBackdropColor(0.05, 0.04, 0.03, 0.96)
    win:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], 1)
    win:EnableMouse(true)
    local top = win:CreateTexture(nil, "ARTWORK")
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(2)
    top:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)

    win.title = win:CreateFontString(nil, "OVERLAY")
    win.title:SetFont(FONT, 13, "")
    win.title:SetPoint("TOPLEFT", 10, -10)
    win.title:SetPoint("RIGHT", -30, 0)
    win.title:SetJustifyH("LEFT")
    win.title:SetWordWrap(false)
    win.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    local close = CreateFrame("Button", nil, win)
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", -4, -6)
    close.t = close:CreateFontString(nil, "OVERLAY")
    close.t:SetFont(FONT, 14, "")
    close.t:SetPoint("CENTER")
    close.t:SetText("x")
    close.t:SetTextColor(0.8, 0.7, 0.55)
    close:SetScript("OnClick", function() SH.Close() end)

    -- Number to craft: minus, count, plus.
    local lbl = win:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(FONT_M, 11, "")
    lbl:SetPoint("TOPLEFT", 10, -34)
    lbl:SetTextColor(0.9, 0.88, 0.82)
    lbl:SetText(T("Nombre à fabriquer", "Number to craft"))
    local function Step(label, x, delta)
        local b = CreateFrame("Button", nil, win, "BackdropTemplate")
        b:SetSize(20, 18)
        b:SetPoint("TOPLEFT", x, -32)
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        b:SetBackdropColor(0.18, 0.13, 0.07, 1)
        b:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], 1)
        b.t = b:CreateFontString(nil, "OVERLAY")
        b.t:SetFont(FONT, 12, "")
        b.t:SetPoint("CENTER", 0, 1)
        b.t:SetText(label)
        b.t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        b:SetScript("OnClick", function()
            local step = IsShiftKeyDown() and 10 or 1
            count = math.max(1, math.min(999, count + delta * step))
            for _, r in ipairs(rows) do if r.data then r.data.stage, r.data.cost = nil, nil end end
            UpdateRows()
        end)
        return b
    end
    Step("-", 150, -1)
    win.count = win:CreateFontString(nil, "OVERLAY")
    win.count:SetFont(FONT, 12, "")
    win.count:SetPoint("TOPLEFT", 176, -34)
    win.count:SetWidth(36)
    win.count:SetTextColor(1, 1, 1)
    Step("+", 214, 1)

    win.list = CreateFrame("Frame", nil, win)
    win.list:SetPoint("TOPLEFT", 6, -60)
    win.list:SetSize(316, 1)

    -- Search everything at once (one after the other).
    local all = CreateFrame("Button", nil, win, "BackdropTemplate")
    all:SetSize(140, 24)
    all:SetPoint("BOTTOMRIGHT", -8, 10)
    all:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    all:SetBackdropColor(0.18, 0.13, 0.07, 1)
    all:SetBackdropBorderColor(GOLD[1] * 0.8, GOLD[2] * 0.8, GOLD[3] * 0.8, 1)
    all.t = all:CreateFontString(nil, "OVERLAY")
    all.t:SetFont(FONT, 11, "")
    all.t:SetPoint("CENTER")
    all.t:SetText(T("Tout chercher", "Search all"))
    all.t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    all:SetScript("OnClick", function() SH.SearchAll() end)
    win.total = win:CreateFontString(nil, "OVERLAY")
    win.total:SetFont(FONT_M, 11, "")
    win.total:SetPoint("BOTTOMLEFT", 10, 16)
    win.total:SetPoint("RIGHT", all, "LEFT", -6, 0)
    win.total:SetJustifyH("LEFT")
    win.total:SetTextColor(0.95, 0.92, 0.86)

    local intro = win:CreateAnimationGroup()
    local a1 = intro:CreateAnimation("Alpha")
    a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.2)
    local a2 = intro:CreateAnimation("Translation")
    a2:SetOffset(0, -10); a2:SetDuration(0.2); a2:SetSmoothing("OUT")
    win.intro = intro
    win:Hide()
end

function SH.Open()
    if not (SH.IsActive() and AHOpen()) then return end
    recipe = CurrentRecipe()
    if not recipe or #recipe.reagents == 0 then
        P(T("Cette recette n'a pas de composants à acheter.", "This recipe has no reagents to buy."))
        return
    end
    Build()
    count = CraftCount()
    for _, r in ipairs(rows) do r.data = nil end
    busy = nil
    Place()
    win:Show()
    win.intro:Stop(); win.intro:Play()
    UpdateRows()
end

function SH.Close()
    if busy and busy.data and busy.data.stage == "confirm" and C_AuctionHouse.CancelCommoditiesPurchase then
        pcall(C_AuctionHouse.CancelCommoditiesPurchase)
    end
    busy = nil
    if win then win:Hide() end
end

-- ---------------------------------------------------------------------
-- Search and purchase
-- ---------------------------------------------------------------------
local queue = {}

local function Sorts()
    local E = Enum and Enum.AuctionHouseSortOrder
    return { { sortOrder = E and E.Price or 0, reverseSort = false } }
end

Search = function(r)
    local d = r.data
    if not d or busy then return end
    busy = r
    d.stage, d.cost, d.unit, d.kind = "searching", nil, nil, nil
    local key = C_AuctionHouse.MakeItemKey(d.itemID)
    d.key = key
    C_AuctionHouse.SendSearchQuery(key, Sorts(), false)
    UpdateRows()
    -- No answer: give the row back.
    C_Timer.After(6, function()
        if busy == r and d.stage == "searching" then
            d.stage = "notfound"; busy = nil; UpdateRows()
            if #queue > 0 then Search(table.remove(queue, 1)) end
        end
    end)
end

function SH.SearchAll()
    wipe(queue)
    for _, r in ipairs(rows) do
        if r:IsShown() and r.data and r.data.missing > 0 then queue[#queue + 1] = r end
    end
    if not busy and #queue > 0 then Search(table.remove(queue, 1)) end
end

local function NextInQueue()
    busy = nil
    UpdateRows()
    if #queue > 0 then C_Timer.After(0.3, function() if not busy and #queue > 0 then Search(table.remove(queue, 1)) end end) end
end

-- Commodity results: the cost of the missing quantity, cheapest first.
local function OnCommodityResults(itemID)
    local r = busy
    local d = r and r.data
    if not (d and d.stage == "searching" and d.itemID == itemID) then return end
    local n = C_AuctionHouse.GetCommoditySearchResultsQuantity(itemID) or 0
    local left, cost, got = d.missing, 0, 0
    for i = 1, n do
        local res = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
        if res and res.quantity and res.unitPrice and not res.containsOwnerItem then
            local take = math.min(left, res.quantity)
            cost, got, left = cost + take * res.unitPrice, got + take, left - take
            if left <= 0 then break end
        end
    end
    d.kind = "commodity"
    if got == 0 then d.stage = "notfound"
    else d.stage, d.cost, d.buyQty, d.unit = "ready", cost, got, math.ceil(cost / got) end
    NextInQueue()
end

-- Item results: auctions sold whole, the cheapest per unit first.
local function OnItemResults(itemKey)
    local r = busy
    local d = r and r.data
    if not (d and d.stage == "searching" and itemKey and itemKey.itemID == d.itemID) then return end
    local n = C_AuctionHouse.GetItemSearchResultsQuantity(itemKey) or 0
    local list = {}
    for i = 1, n do
        local res = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
        if res and res.buyoutAmount and res.buyoutAmount > 0 and res.auctionID and not res.containsOwnerItem then
            list[#list + 1] = { id = res.auctionID, buyout = res.buyoutAmount, qty = res.quantity or 1 }
        end
    end
    table.sort(list, function(a, b) return a.buyout / a.qty < b.buyout / b.qty end)
    d.kind, d.auctions = "item", list
    if #list == 0 then d.stage = "notfound"
    else
        local a = list[1]
        d.stage, d.cost, d.buyQty, d.unit = "ready", a.buyout, a.qty, math.ceil(a.buyout / a.qty)
    end
    NextInQueue()
end

Buy = function(r, confirm)
    local d = r.data
    if not d then return end
    if d.kind == "commodity" then
        if not confirm then
            if GetMoney() < (d.cost or 0) then P(T("Pas assez d'or.", "Not enough gold.")) return end
            busy = r
            d.stage = "buying"
            C_AuctionHouse.StartCommoditiesPurchase(d.itemID, d.buyQty)
            UpdateRows()
        else
            C_AuctionHouse.ConfirmCommoditiesPurchase(d.itemID, d.buyQty)
            d.stage = "buying"
            UpdateRows()
        end
    elseif d.kind == "item" then
        local a = d.auctions and d.auctions[1]
        if not a then return end
        if GetMoney() < a.buyout then P(T("Pas assez d'or.", "Not enough gold.")) return end
        busy = r
        d.stage = "buying"
        C_AuctionHouse.PlaceBid(a.id, a.buyout)
        table.remove(d.auctions, 1)
        UpdateRows()
        -- The bags tell when it came; then the next auction, if needed.
        C_Timer.After(1.5, function()
            if busy ~= r then return end
            busy = nil
            d.stage, d.cost = nil, nil
            UpdateRows()
            if d.missing > 0 then Search(r) end
        end)
    end
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        OnCommodityResults(a1)
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        OnItemResults(a1)
    elseif event == "COMMODITY_PRICE_UPDATED" then
        -- a1 unit price, a2 total: shown for the confirming click.
        local d = busy and busy.data
        if d and d.stage == "buying" and d.kind == "commodity" then
            if d.cost and a2 and a2 > d.cost * 1.15 then
                P(string.format(T("Le prix a monté : %s au lieu de %s.", "The price went up: %s instead of %s."), Money(a2), Money(d.cost)))
            end
            d.cost, d.unit, d.stage = a2 or d.cost, a1 or d.unit, "confirm"
            UpdateRows()
        end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" or event == "COMMODITY_PURCHASE_FAILED" then
        local d = busy and busy.data
        if d then d.stage, d.cost = nil, nil end
        busy = nil
        P(T("Achat impossible : les enchères ont changé, cherche à nouveau.", "Purchase failed: the auctions changed, search again."))
        UpdateRows()
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        local d = busy and busy.data
        if d then d.stage, d.cost = nil, nil end
        busy = nil
        C_Timer.After(0.5, UpdateRows)
    elseif event == "BAG_UPDATE_DELAYED" then
        if win and win:IsShown() then UpdateRows() end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        SH.Close()
        SH.UpdateButton()
    elseif event == "AUCTION_HOUSE_SHOW" or event == "TRADE_SKILL_SHOW" then
        C_Timer.After(0.2, SH.UpdateButton)
    elseif event == "ADDON_LOADED" and a1 == "Blizzard_Professions" then
        C_Timer.After(0, SH.UpdateButton)
    end
end)

-- ---------------------------------------------------------------------
-- Button on the recipe page
-- ---------------------------------------------------------------------
local button

function SH.UpdateButton()
    local form = Form()
    if not form then return end
    if not button then
        button = CreateFrame("Button", nil, form, "BackdropTemplate")
        button:SetSize(170, 22)
        button:SetPoint("TOPRIGHT", form, "TOPRIGHT", -8, -6)
        button:SetFrameLevel(form:GetFrameLevel() + 20)
        button:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        button:SetBackdropColor(0.18, 0.13, 0.07, 0.95)
        button:SetBackdropBorderColor(GOLD[1] * 0.8, GOLD[2] * 0.8, GOLD[3] * 0.8, 1)
        button.t = button:CreateFontString(nil, "OVERLAY")
        button.t:SetFont(FONT, 11, "")
        button.t:SetPoint("CENTER")
        button.t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        button.t:SetText(T("Chercher les composants", "Find the reagents"))
        local hl = button:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.12)
        button:SetScript("OnClick", function() SH.Open() end)
        button:SetScript("OnEnter", function(s)
            GameTooltip:SetOwner(s, "ANCHOR_TOP")
            GameTooltip:SetText(T("Chercher les composants", "Find the reagents"), 1, 0.82, 0)
            GameTooltip:AddLine(T("Ouvre à côté de l'hôtel des ventes la liste des composants de cette recette, avec ce qui manque et de quoi l'acheter.",
                "Opens beside the auction house this recipe's reagents, with what is missing and a way to buy it."), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- A new recipe chosen: the window follows it.
        if type(form.Init) == "function" then
            hooksecurefunc(form, "Init", function()
                if win and win:IsShown() then C_Timer.After(0, SH.Open) end
            end)
        end
    end
    button:SetShown(SH.IsActive() and AHOpen())
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
local EVENTS = { "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_PRICE_UPDATED",
                 "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_FAILED", "COMMODITY_PURCHASE_SUCCEEDED",
                 "BAG_UPDATE_DELAYED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "TRADE_SKILL_SHOW", "ADDON_LOADED" }

function SH.ApplySettings()
    if SH.IsActive() then
        for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    else
        ev:UnregisterAllEvents()
        SH.Close()
    end
    SH.UpdateButton()
end

function SH.Initialize()
    SH.ApplySettings()
end
