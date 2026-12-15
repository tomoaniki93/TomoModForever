-- =====================================================================
-- AuctionShop.lua -- buy a recipe's reagents at the auction house (1.4.4)
-- =====================================================================
-- An "Achats TMF" tab at the bottom of the auction house, beside Buy /
-- Sell / Auctions. A profession's recipe page gets a "Find the reagents"
-- button that puts the recipe in the tab's list (and opens the tab when
-- the auction house is open). The tab shows, for the chosen recipe and
-- the number to craft: each reagent, how many are needed, in the bags,
-- missing, the price known from the last scan; each line searches the
-- auction house and buys what is missing, the cheapest first, after
-- showing the exact price.
--
-- Expert mode only, like everything about the auction house in TMF.
--
-- Written for TMF (Auctionator and its libraries are not copied). Game
-- facts used, as Forever has them: the professions window is the modern
-- one (ProfessionsFrame.CraftingPage.SchematicForm, C_TradeSkillUI.
-- GetRecipeSchematic: basic reagent slots, first itemID, quantityRequired);
-- the auction house tabs are AuctionHouseFrameDisplayModeTabTemplate
-- buttons, AuctionHouseFrame:SetDisplayMode({}) hides Blizzard's pages;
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
local ROW_H = 44
local MAX_ROWS = 10
local MAX_RECIPES = 14
local LIST_W = 200

local function DB() return TomoModForeverDB and TomoModForeverDB.auctionScan end
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local function P(msg) print("|cffffd100TomoModForever|r " .. msg) end

local function Expert()
    -- [2.1.0] No more simple / expert mode: the module's own switch in
    -- the module list decides alone.
    return true
end

--- Turned on, the reagent tab wanted, and the settings in expert mode.
function SH.IsActive()
    local db = DB()
    return (db and db.enabled and db.shop ~= false and Expert()) and true or false
end

local function AHOpen() return AuctionHouseFrame and AuctionHouseFrame:IsShown() or false end
local function Money(c) return TomoMod_AuctionScan and TomoMod_AuctionScan.Money(c) or tostring(c) end

-- Account-wide list of recipes to shop for (newest first):
-- { id, name, icon, count, reagents = { { itemID, per } } }
local function List()
    if type(TomoModForeverAHDB) ~= "table" then TomoModForeverAHDB = {} end
    local s = TomoModForeverAHDB
    if type(s.shop) ~= "table" then s.shop = {} end
    return s.shop
end

-- ---------------------------------------------------------------------
-- Recipe page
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
        if reagent and reagent.itemID and (basic == nil or slot.reagentType == basic) and #list < MAX_ROWS then
            list[#list + 1] = { itemID = reagent.itemID, per = slot.quantityRequired or 1 }
        end
    end
    return { id = info.recipeID, name = info.name, icon = info.icon, count = CraftCount(), reagents = list }
end

-- ---------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------
local page, tab
local rows, entries = {}, {}
local selected = 1         -- index in List()
local busy                 -- the row a search or purchase is for
local queue = {}
local UpdatePage, Search, Buy

local function Current() return List()[selected] end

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

local function Reset()
    for _, r in ipairs(rows) do r.data = nil end
    wipe(queue)
    if busy and busy.data and busy.data.stage == "confirm" and C_AuctionHouse.CancelCommoditiesPurchase then
        pcall(C_AuctionHouse.CancelCommoditiesPurchase)
    end
    busy = nil
end

local function SetStatus(text)
    if page then page.status:SetText(text or "") end
end

-- ---------------------------------------------------------------------
-- Widgets
-- ---------------------------------------------------------------------
local function Panel(parent)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(0.04, 0.035, 0.03, 0.92)
    f:SetBackdropBorderColor(BRONZE[1] * 0.7, BRONZE[2] * 0.7, BRONZE[3] * 0.7, 1)
    return f
end

local function Text(parent, size, font, r, g, b)
    local t = parent:CreateFontString(nil, "OVERLAY")
    t:SetFont(font or FONT_M, size, "")
    t:SetTextColor(r or 0.92, g or 0.9, b or 0.85)
    t:SetJustifyH("LEFT")
    t:SetWordWrap(false)
    return t
end

local function GoldButton(parent, w, h, label, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b:SetBackdropColor(0.18, 0.13, 0.07, 1)
    b:SetBackdropBorderColor(GOLD[1] * 0.8, GOLD[2] * 0.8, GOLD[3] * 0.8, 1)
    b.t = b:CreateFontString(nil, "OVERLAY")
    b.t:SetFont(FONT, 11, "")
    b.t:SetPoint("CENTER")
    b.t:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    b.t:SetText(label)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.12)
    b:SetScript("OnDisable", function(s) s:SetAlpha(0.45) end)
    b:SetScript("OnEnable", function(s) s:SetAlpha(1) end)
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

-- Columns of the reagent table. The numbers are anchored from the right edge
-- (r = offset of the column's right side), just left of the row button, so they
-- never run under it whatever the panel's width; the name takes what is left.
local BUTTON_W = 76
local COLS = {
    { key = "name",  x = 8,               fr = "Composant",  en = "Reagent" },
    { key = "need",  r = -324, w = 40,    fr = "Il faut",    en = "Need" },
    { key = "have",  r = -286, w = 34,    fr = "Sacs",       en = "Bags" },
    { key = "miss",  r = -234, w = 48,    fr = "Manque",     en = "Missing" },
    { key = "unit",  r = -162, w = 68,    fr = "Prix unit.", en = "Unit price" },
    { key = "cost",  r = -88,  w = 70,    fr = "Coût",       en = "Cost" },
}
local NAME_R = -368   -- right edge of the name column

-- Places a numeric cell (right-justified) in a row or the header.
local function PlaceCell(t, parent, col)
    t:SetPoint("RIGHT", parent, "RIGHT", col.r, 0)
    t:SetWidth(col.w)
    t:SetJustifyH("RIGHT")
end

local function NewRow(i)
    local r = CreateFrame("Frame", nil, page.table)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", page.table, "RIGHT", 0, 0)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.06)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(32, 32)
    r.icon:SetPoint("LEFT", COLS[1].x, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.cells = {}
    for c, col in ipairs(COLS) do
        local t = Text(r, c == 1 and 12 or 11, c == 1 and FONT or FONT_M)
        if c == 1 then
            t:SetPoint("BOTTOMLEFT", r.icon, "RIGHT", 8, 1)
            t:SetPoint("BOTTOMRIGHT", r, "RIGHT", NAME_R, 1)
        else
            PlaceCell(t, r, col)
        end
        r.cells[col.key] = t
    end
    r.note = Text(r, 10, FONT_M, 0.7, 0.68, 0.62)
    r.note:SetPoint("TOPLEFT", r.cells.name, "BOTTOMLEFT", 0, -2)
    r.note:SetPoint("TOPRIGHT", r.cells.name, "BOTTOMRIGHT", 0, -2)
    local b = GoldButton(r, BUTTON_W, 24, "")
    b:SetPoint("RIGHT", -6, 0)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.t:GetText() or "", 1, 0.82, 0)
        GameTooltip:AddLine(T("Chercher : lit les offres actuelles de l'hôtel des ventes.",
            "Search: reads the auction house's current offers."), 1, 1, 1, true)
        GameTooltip:AddLine(T("Acheter : achète ce qui manque au prix trouvé.",
            "Buy: buys what is missing at the price found."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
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
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.data.itemID)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

local function NewEntry(i)
    local e = CreateFrame("Button", nil, page.list)
    e:SetHeight(30)
    e:SetPoint("TOPLEFT", 4, -26 - (i - 1) * 31)
    e:SetPoint("RIGHT", page.list, "RIGHT", -4, 0)
    e.bg = e:CreateTexture(nil, "BACKGROUND")
    e.bg:SetAllPoints()
    e.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0)
    local hl = e:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.08)
    e.icon = e:CreateTexture(nil, "ARTWORK")
    e.icon:SetSize(24, 24)
    e.icon:SetPoint("LEFT", 3, 0)
    e.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    e.name = Text(e, 11, FONT_M)
    e.name:SetPoint("LEFT", e.icon, "RIGHT", 6, 0)
    e.name:SetPoint("RIGHT", -40, 0)
    e.count = Text(e, 10, FONT_M, 0.7, 0.68, 0.62)
    e.count:SetPoint("RIGHT", -22, 0)
    e.count:SetJustifyH("RIGHT")
    local x = CreateFrame("Button", nil, e)
    x:SetSize(16, 16)
    x:SetPoint("RIGHT", -3, 0)
    x.t = Text(x, 12, FONT, 0.75, 0.6, 0.45)
    x.t:SetPoint("CENTER")
    x.t:SetText("x")
    x:SetScript("OnEnter", function(s) s.t:SetTextColor(1, 0.4, 0.3) end)
    x:SetScript("OnLeave", function(s) s.t:SetTextColor(0.75, 0.6, 0.45) end)
    x:SetScript("OnClick", function() SH.Remove(e.index) end)
    e:SetScript("OnClick", function()
        if selected ~= e.index then
            Reset()
            selected = e.index
            UpdatePage()
        end
    end)
    return e
end

-- ---------------------------------------------------------------------
-- Page
-- ---------------------------------------------------------------------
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

local function UpdateList()
    local list = List()
    for i, rec in ipairs(list) do
        local e = entries[i] or NewEntry(i)
        entries[i] = e
        e.index = i
        e.icon:SetTexture(rec.icon or 134939)
        e.name:SetText(rec.name or ("#" .. tostring(rec.id)))
        e.count:SetText("x" .. (rec.count or 1))
        e.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], i == selected and 0.14 or 0)
        if i == selected then e.name:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        else e.name:SetTextColor(0.92, 0.9, 0.85) end
        e:Show()
    end
    for i = #list + 1, #entries do entries[i]:Hide() end
    page.listEmpty:SetShown(#list == 0)
end

UpdatePage = function()
    if not page then return end
    local list = List()
    if selected > #list then selected = math.max(1, #list) end
    UpdateList()
    local rec = Current()
    page.empty:SetShown(rec == nil)
    page.body:SetShown(rec ~= nil)
    if not rec then return end
    page.title:SetText(rec.name or T("Composants", "Reagents"))
    page.count:SetText(tostring(rec.count or 1))
    for i, rg in ipairs(rec.reagents) do
        local r = rows[i] or NewRow(i)
        rows[i] = r
        local d = r.data
        if not d or d.itemID ~= rg.itemID then
            d = { itemID = rg.itemID }
            r.data = d
        end
        d.need = rg.per * (rec.count or 1)
        d.have = Owned(rg.itemID)
        d.missing = math.max(0, d.need - d.have)
        local c = r.cells
        r.icon:SetTexture(C_Item.GetItemIconByID(rg.itemID))
        c.name:SetText(C_Item.GetItemNameByID(rg.itemID) or ("item " .. rg.itemID))
        c.need:SetText(tostring(d.need))
        c.have:SetText(tostring(d.have))
        c.miss:SetText(d.missing > 0 and ("|cffff9060" .. d.missing .. "|r") or "|cff60d060OK|r")
        local unit = d.unit or Known(rg.itemID)
        c.unit:SetText(unit and Money(unit) or "|cff808080?|r")
        if d.cost then
            c.cost:SetText(Money(d.cost))
        elseif unit and d.missing > 0 then
            c.cost:SetText("|cffa0a0a0~" .. Money(unit * d.missing) .. "|r")
        else
            c.cost:SetText("")
        end
        if d.missing <= 0 and not d.cost then
            r.note:SetText(T("Tu as tout ce qu'il faut", "You have all you need"))
        elseif d.stage == "notfound" then
            r.note:SetText("|cffff6040" .. T("Rien à l'hôtel des ventes", "None at the auction house") .. "|r")
        elseif d.cost and d.buyQty and d.buyQty < d.missing then
            r.note:SetText(string.format(T("Lot de %d (le suivant ensuite)", "Lot of %d (the next one after)"), d.buyQty))
        elseif d.cost then
            r.note:SetText(string.format(T("%d à ce prix", "%d at this price"), d.buyQty or 0))
        elseif unit then
            r.note:SetText(T("Prix du dernier scan", "Last scan price"))
        else
            r.note:SetText(T("Prix inconnu : cherche", "Price unknown: search"))
        end
        local b = r.button
        if d.missing <= 0 then
            b.t:SetText(T("OK", "OK")); b:Disable()
        elseif busy and busy ~= r then
            b:Disable()
            if d.stage ~= "ready" then b.t:SetText(T("Chercher", "Search")) end
        else
            b:Enable()
            if d.stage == "confirm" then b.t:SetText(T("Confirmer", "Confirm"))
            elseif d.stage == "ready" then b.t:SetText(T("Acheter", "Buy"))
            elseif d.stage == "searching" or d.stage == "buying" then b.t:SetText("..."); b:Disable()
            else b.t:SetText(T("Chercher", "Search")) end
        end
        r:Show()
    end
    for i = #rec.reagents + 1, #rows do rows[i]:Hide(); rows[i].data = nil end
    local sum, unknown = Total()
    page.total:SetText(string.format(T("Total estimé : %s%s", "Estimated total: %s%s"), Money(sum),
        unknown and T("  (prix manquants)", "  (prices missing)") or ""))
    page.money:SetText(string.format(T("Ton or : %s", "Your gold: %s"), Money(GetMoney())))
end

local function Build()
    if page or not AuctionHouseFrame then return end
    page = CreateFrame("Frame", "TomoMod_AuctionShopFrame", AuctionHouseFrame)
    page:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 10, -30)
    page:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -10, 34)
    page:SetFrameLevel(AuctionHouseFrame:GetFrameLevel() + 10)
    page:Hide()

    -- Left: the recipes to shop for.
    local list = Panel(page)
    list:SetPoint("TOPLEFT")
    list:SetPoint("BOTTOMLEFT")
    list:SetWidth(LIST_W)
    page.list = list
    local lh = Text(list, 12, FONT, GOLD[1], GOLD[2], GOLD[3])
    -- Clear of the auction house's character portrait, which overlaps the top-left corner.
    lh:SetPoint("TOPLEFT", 62, -7)
    lh:SetText(T("Recettes", "Recipes"))
    page.listEmpty = Text(list, 11, FONT_M, 0.7, 0.68, 0.62)
    page.listEmpty:SetPoint("TOPLEFT", 8, -32)
    page.listEmpty:SetPoint("RIGHT", -8, 0)
    page.listEmpty:SetWordWrap(true)
    page.listEmpty:SetText(T("Aucune recette. Dans ta fenêtre de métier, clique sur Chercher les composants.",
        "No recipe. In your profession window, click Find the reagents."))

    -- Right: the chosen recipe.
    local right = Panel(page)
    right:SetPoint("TOPLEFT", list, "TOPRIGHT", 8, 0)
    right:SetPoint("BOTTOMRIGHT")
    page.right = right
    local top = right:CreateTexture(nil, "ARTWORK")
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(2)
    top:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)

    page.empty = Text(right, 13, FONT_M, 0.75, 0.72, 0.65)
    page.empty:SetPoint("LEFT", 40, 0)
    page.empty:SetPoint("RIGHT", -40, 0)
    page.empty:SetJustifyH("CENTER")
    page.empty:SetWordWrap(true)
    page.empty:SetText(T("Ouvre une recette dans ta fenêtre de métier et clique sur Chercher les composants.",
        "Open a recipe in your profession window and click Find the reagents."))

    local body = CreateFrame("Frame", nil, right)
    body:SetAllPoints()
    page.body = body
    page.title = Text(body, 16, FONT, GOLD[1], GOLD[2], GOLD[3])
    page.title:SetPoint("TOPLEFT", 14, -12)
    page.title:SetPoint("RIGHT", -170, 0)

    local lbl = Text(body, 11, FONT_M)
    lbl:SetPoint("TOPLEFT", 14, -40)
    lbl:SetText(T("Nombre à fabriquer", "Number to craft"))
    local function Step(label, delta)
        local b = GoldButton(body, 22, 20, label, function()
            local rec = Current()
            if not rec then return end
            local step = IsShiftKeyDown() and 10 or 1
            rec.count = math.max(1, math.min(999, (rec.count or 1) + delta * step))
            Reset()
            UpdatePage()
        end)
        b.t:SetFont(FONT, 13, "")
        return b
    end
    local minus = Step("-", -1)
    minus:SetPoint("LEFT", lbl, "RIGHT", 12, 0)
    page.count = Text(body, 13, FONT, 1, 1, 1)
    page.count:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    page.count:SetWidth(40)
    page.count:SetJustifyH("CENTER")
    local plus = Step("+", 1)
    plus:SetPoint("LEFT", page.count, "RIGHT", 4, 0)

    local all = GoldButton(body, 150, 26, T("Tout chercher", "Search all"), function() SH.SearchAll() end)
    all:SetPoint("TOPRIGHT", -12, -12)

    -- Column headers.
    local head = CreateFrame("Frame", nil, body)
    head:SetPoint("TOPLEFT", 6, -68)
    head:SetPoint("RIGHT", -6, 0)
    head:SetHeight(22)
    local hb = head:CreateTexture(nil, "BACKGROUND")
    hb:SetAllPoints()
    hb:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 0.25)
    for _, col in ipairs(COLS) do
        local t = Text(head, 11, FONT, GOLD[1], GOLD[2], GOLD[3])
        if col.r then
            PlaceCell(t, head, col)
        else
            t:SetPoint("LEFT", col.x, 0)
            t:SetPoint("RIGHT", head, "RIGHT", NAME_R, 0)
        end
        t:SetText(T(col.fr, col.en))
    end
    page.table = CreateFrame("Frame", nil, body)
    page.table:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
    page.table:SetPoint("RIGHT", head, "RIGHT")
    page.table:SetHeight(ROW_H * MAX_ROWS)

    -- Footer.
    local foot = body:CreateTexture(nil, "ARTWORK")
    foot:SetPoint("BOTTOMLEFT", 6, 40)
    foot:SetPoint("BOTTOMRIGHT", -6, 40)
    foot:SetHeight(1)
    foot:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 0.6)
    page.total = Text(body, 13, FONT, 0.98, 0.95, 0.88)
    page.total:SetPoint("BOTTOMLEFT", 14, 14)
    page.money = Text(body, 11, FONT_M, 0.8, 0.78, 0.72)
    page.money:SetPoint("BOTTOMRIGHT", -14, 15)
    page.money:SetJustifyH("RIGHT")
    page.status = Text(body, 11, FONT_M, 1, 0.65, 0.35)
    page.status:SetPoint("BOTTOM", 0, 15)

    local intro = page:CreateAnimationGroup()
    local a1 = intro:CreateAnimation("Alpha")
    a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.18)
    page.intro = intro
    page:SetScript("OnShow", function(s) s.intro:Stop(); s.intro:Play(); UpdatePage() end)
    page:SetScript("OnHide", function() Reset(); SetStatus("") end)
end

-- ---------------------------------------------------------------------
-- Tab at the bottom of the auction house
-- ---------------------------------------------------------------------
local function DeselectBlizzardTabs()
    for _, t in ipairs(AuctionHouseFrame.Tabs or {}) do
        if PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(t) end
    end
end

local function BuildTab()
    if tab or not AuctionHouseFrame then return end
    local last = AuctionHouseFrame.Tabs and AuctionHouseFrame.Tabs[#AuctionHouseFrame.Tabs]
    if not last then return end
    local ok, b = pcall(CreateFrame, "Button", "TomoMod_AuctionShopTab", AuctionHouseFrame, "AuctionHouseFrameDisplayModeTabTemplate")
    if not ok or not b then
        b = CreateFrame("Button", "TomoMod_AuctionShopTab", AuctionHouseFrame, "PanelTabButtonTemplate")
    end
    tab = b
    tab:SetText(T("Achats TMF", "TMF shopping"))
    if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 20, nil, 70) end
    tab:SetPoint("TOPLEFT", last, "TOPRIGHT", 3, 0)
    if PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tab) end
    tab:SetScript("OnClick", function() SH.ShowTab() end)
    -- A Blizzard page chosen (its tabs, a search...): ours goes away.
    hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function(_, mode)
        if mode ~= nil and #mode > 0 and page and page:IsShown() then
            page:Hide()
            if PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tab) end
        end
    end)
end

function SH.ShowTab()
    if not (SH.IsActive() and AHOpen()) then return end
    Build(); BuildTab()
    if not page then return end
    AuctionHouseFrame:SetDisplayMode({})
    AuctionHouseFrame.displayMode = nil
    DeselectBlizzardTabs()
    if tab and PanelTemplates_SelectTab then PanelTemplates_SelectTab(tab) end
    if AuctionHouseFrame.SetTitle then pcall(AuctionHouseFrame.SetTitle, AuctionHouseFrame, T("Achats TMF : composants des recettes", "TMF shopping: recipe reagents")) end
    page:Show()
    UpdatePage()
end

local function UpdateTab()
    if not AuctionHouseFrame then return end
    if SH.IsActive() then BuildTab() end
    if tab then tab:SetShown(SH.IsActive()) end
    if page and not SH.IsActive() then page:Hide() end
end

-- ---------------------------------------------------------------------
-- List
-- ---------------------------------------------------------------------
--- Puts the recipe shown in the professions window at the top of the list.
function SH.AddCurrent()
    local rec = CurrentRecipe()
    if not rec or #rec.reagents == 0 then
        P(T("Cette recette n'a pas de composants à acheter.", "This recipe has no reagents to buy."))
        return
    end
    local list = List()
    for i = #list, 1, -1 do
        if list[i].id == rec.id then table.remove(list, i) end
    end
    table.insert(list, 1, rec)
    while #list > MAX_RECIPES do table.remove(list) end
    Reset()
    selected = 1
    if AHOpen() then
        SH.ShowTab()
    else
        P(string.format(T("%s ajoutée aux achats : ouvre l'hôtel des ventes, onglet Achats TMF.", "%s added to shopping: open the auction house, TMF shopping tab."), rec.name or "?"))
    end
end

function SH.Remove(i)
    local list = List()
    if not list[i] then return end
    table.remove(list, i)
    if i == selected or selected > #list then Reset() end
    if i < selected then selected = selected - 1 end
    UpdatePage()
end

-- ---------------------------------------------------------------------
-- Search and purchase
-- ---------------------------------------------------------------------
local function Sorts()
    local E = Enum and Enum.AuctionHouseSortOrder
    return { { sortOrder = E and E.Price or 0, reverseSort = false } }
end

Search = function(r)
    local d = r.data
    if not d or busy then return end
    busy = r
    d.stage, d.cost, d.unit, d.kind = "searching", nil, nil, nil
    C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(d.itemID), Sorts(), false)
    SetStatus(T("Recherche...", "Searching..."))
    UpdatePage()
    C_Timer.After(6, function()
        if busy == r and d.stage == "searching" then
            d.stage = "notfound"; busy = nil; SetStatus(""); UpdatePage()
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
    SetStatus("")
    UpdatePage()
    if #queue > 0 then
        C_Timer.After(0.3, function() if not busy and #queue > 0 then Search(table.remove(queue, 1)) end end)
    end
end

-- Commodity results: the cost of the missing quantity, cheapest first.
local function OnCommodityResults(itemID)
    local d = busy and busy.data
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
    local d = busy and busy.data
    if not (d and d.stage == "searching" and type(itemKey) == "table" and itemKey.itemID == d.itemID) then return end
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
            SetStatus(T("Prix exact demandé au serveur...", "Asking the server for the exact price..."))
        else
            C_AuctionHouse.ConfirmCommoditiesPurchase(d.itemID, d.buyQty)
            d.stage = "buying"
            SetStatus(T("Achat...", "Buying..."))
        end
        UpdatePage()
    elseif d.kind == "item" then
        local a = d.auctions and d.auctions[1]
        if not a then return end
        if GetMoney() < a.buyout then P(T("Pas assez d'or.", "Not enough gold.")) return end
        busy = r
        d.stage = "buying"
        C_AuctionHouse.PlaceBid(a.id, a.buyout)
        table.remove(d.auctions, 1)
        SetStatus(T("Achat...", "Buying..."))
        UpdatePage()
        C_Timer.After(1.5, function()
            if busy ~= r then return end
            busy = nil
            d.stage, d.cost = nil, nil
            SetStatus("")
            UpdatePage()
            if d.missing > 0 then Search(r) end
        end)
    end
end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
local button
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
            SetStatus(string.format(T("Confirme l'achat pour %s.", "Confirm the purchase for %s."), Money(d.cost)))
            UpdatePage()
        end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" or event == "COMMODITY_PURCHASE_FAILED" then
        local d = busy and busy.data
        if d then d.stage, d.cost = nil, nil end
        busy = nil
        SetStatus(T("Achat impossible : les enchères ont changé, cherche à nouveau.", "Purchase failed: the auctions changed, search again."))
        UpdatePage()
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        local d = busy and busy.data
        if d then d.stage, d.cost = nil, nil end
        busy = nil
        SetStatus(T("Acheté.", "Bought."))
        C_Timer.After(0.5, UpdatePage)
    elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_MONEY" then
        if page and page:IsShown() then UpdatePage() end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        if page then page:Hide() end
        if tab and PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tab) end
    elseif event == "AUCTION_HOUSE_SHOW" then
        C_Timer.After(0, UpdateTab)
    elseif event == "TRADE_SKILL_SHOW" then
        C_Timer.After(0.2, SH.UpdateButton)
    elseif event == "ADDON_LOADED" and a1 == "Blizzard_Professions" then
        C_Timer.After(0, SH.UpdateButton)
    end
end)

-- ---------------------------------------------------------------------
-- Button on the recipe page
-- ---------------------------------------------------------------------
function SH.UpdateButton()
    local form = Form()
    if not form then return end
    if not button then
        button = GoldButton(form, 170, 22, T("Chercher les composants", "Find the reagents"), function() SH.AddCurrent() end)
        -- Under the recipe name (it follows a name on two lines); the
        -- top right corner when the page has no name text.
        local name = form.OutputText
        if name and name.GetObjectType and name:GetObjectType() == "FontString" then
            button:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -6)
        else
            button:SetPoint("TOPRIGHT", form, "TOPRIGHT", -8, -6)
        end
        button:SetFrameLevel(form:GetFrameLevel() + 20)
        button:SetBackdropColor(0.18, 0.13, 0.07, 0.95)
        button:SetScript("OnEnter", function(s)
            GameTooltip:SetOwner(s, "ANCHOR_TOP")
            GameTooltip:SetText(T("Chercher les composants", "Find the reagents"), 1, 0.82, 0)
            GameTooltip:AddLine(T("Ajoute cette recette à l'onglet Achats TMF de l'hôtel des ventes : ses composants, ce qui manque dans tes sacs et de quoi l'acheter.",
                "Adds this recipe to the TMF shopping tab of the auction house: its reagents, what your bags miss and a way to buy it."), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    button:SetShown(SH.IsActive())
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
local EVENTS = { "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_PRICE_UPDATED",
                 "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_FAILED", "COMMODITY_PURCHASE_SUCCEEDED",
                 "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
                 "TRADE_SKILL_SHOW", "ADDON_LOADED" }

function SH.ApplySettings()
    if SH.IsActive() then
        for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    else
        ev:UnregisterAllEvents()
        Reset()
    end
    UpdateTab()
    SH.UpdateButton()
end

function SH.Initialize()
    SH.ApplySettings()
end
