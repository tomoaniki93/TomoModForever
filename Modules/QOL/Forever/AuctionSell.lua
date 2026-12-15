-- =====================================================================
-- AuctionSell.lua -- sell at the auction house, fast (2.1.0)
-- =====================================================================
-- A "Ventes TMF" tab at the bottom of the auction house, beside the TMF
-- shopping tab. Left: what your bags hold that the auction house takes,
-- most valuable first, each line with a one-click "Sell" button. Right:
-- the chosen item, its last scanned price, the vendor price, a suggested
-- price (the lowest scanned unit price, a few percent under), quantity,
-- duration, deposit, and "Post".
--
-- The suggested price comes from AuctionScan.lua (the last full scan of
-- this auction house); with no scan it starts from the vendor price.
-- Posting only ever starts from a click: C_AuctionHouse.PostCommodity
-- for commodities (trade goods, sold by unit), PostItem for the rest
-- (one auction per item). Prices are whole silver, as the game wants.
-- When the game asks to confirm (AUCTION_HOUSE_POST_WARNING), the post
-- waits for a second click.
--
-- Written for TMF (Auctionator is "All Rights Reserved": no code taken).
-- =====================================================================

TomoMod_AuctionSell = TomoMod_AuctionSell or {}
local SE = TomoMod_AuctionSell

local FONT = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local FONT_M = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local IS_FR = GetLocale() == "frFR"
local GOLD = { 1, 0.82, 0.35 }
local BRONZE = { 0.55, 0.42, 0.22 }
local GREEN = { 0.55, 0.85, 0.40 }
local RED = { 1, 0.45, 0.35 }
local ROW_H = 38
local LIST_W = 300
local SILVER = 100
local DURATIONS = { { 1, "12 h" }, { 2, "24 h" }, { 3, "48 h" } }

local function DB() return TomoModForeverDB and TomoModForeverDB.auctionScan end
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end

function SE.IsActive()
    local db = DB()
    return (db and db.enabled and db.sell ~= false) and true or false
end

local function AHOpen() return AuctionHouseFrame and AuctionHouseFrame:IsShown() or false end
local function Money(c)
    local AS = TomoMod_AuctionScan
    return (AS and AS.Money) and AS.Money(c) or tostring(c)
end

local function Undercut() return math.max(0, math.min(50, tonumber((DB() or {}).sellUndercut) or 5)) end
local function Duration()
    local d = tonumber((DB() or {}).sellDuration) or 2
    return (d >= 1 and d <= 3) and d or 2
end

-- Whole silver, at least one.
local function Silver(c)
    c = math.floor((tonumber(c) or 0) / SILVER) * SILVER
    return math.max(SILVER, c)
end

-- ---------------------------------------------------------------------
-- Bags
-- ---------------------------------------------------------------------
local function Commodity(loc)
    if not (C_AuctionHouse and C_AuctionHouse.GetItemCommodityStatus and Enum and Enum.ItemCommodityStatus) then return false end
    local ok, s = pcall(C_AuctionHouse.GetItemCommodityStatus, loc)
    return ok and s == Enum.ItemCommodityStatus.Commodity
end

local function Valid(loc)
    if not (C_AuctionHouse and C_AuctionHouse.IsSellItemValid) then return false end
    local ok, v = pcall(C_AuctionHouse.IsSellItemValid, loc, false)
    return ok and v and true or false
end

local function VendorPrice(itemID)
    local info = { C_Item.GetItemInfo(itemID) }
    return tonumber(info[11]) or 0
end

--- Scan price of an item: { m = lowest unit buyout, a = quantity up, t = time }.
local function ScanPrice(link, itemID)
    local AS = TomoMod_AuctionScan
    if not (AS and AS.House and AS.KeyOf) then return nil end
    local h = AS.House(false)
    if not h then return nil end
    local key = AS.KeyOf(link, itemID)
    local e = key and h.items[key]
    if not e and key and key:find(":") then e = h.items[tostring(itemID)] end
    return e
end

--- Suggested unit price and where it comes from ("scan" | "vendor" | nil).
local function Suggest(item)
    local e = ScanPrice(item.link, item.itemID)
    if e and e.m and e.m > 0 then
        return Silver(e.m * (1 - Undercut() / 100)), "scan", e
    end
    if item.vendor > 0 then return Silver(item.vendor * 3), "vendor" end
    return nil
end

-- Every sellable stack of the bags, grouped by item (and random suffix).
local function Scan()
    local out, byKey = {}, {}
    if not (C_Container and C_Container.GetContainerNumSlots) then return out end
    local AS = TomoMod_AuctionScan
    local lastBag = (NUM_BAG_SLOTS or 4) + ((NUM_REAGENTBAG_SLOTS or 0) > 0 and 1 or 0)
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.isBound then
                local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
                if loc and loc:IsValid() and Valid(loc) then
                    local key = (AS and AS.KeyOf and AS.KeyOf(info.hyperlink, info.itemID)) or tostring(info.itemID)
                    local it = byKey[key]
                    if not it then
                        it = { key = key, itemID = info.itemID, link = info.hyperlink, icon = info.iconFileID,
                               quality = info.quality or 1, count = 0, locs = {},
                               name = C_Item.GetItemNameByID(info.itemID) or (info.hyperlink or ""):match("%[(.-)%]") or "?",
                               vendor = VendorPrice(info.itemID), commodity = Commodity(loc) }
                        byKey[key] = it
                        out[#out + 1] = it
                    end
                    it.count = it.count + (info.stackCount or 1)
                    it.locs[#it.locs + 1] = loc
                end
            end
        end
    end
    for _, it in ipairs(out) do
        it.price, it.source, it.scan = Suggest(it)
        it.value = (it.price or 0) * it.count
    end
    table.sort(out, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.name < b.name
    end)
    return out
end

-- ---------------------------------------------------------------------
-- Post
-- ---------------------------------------------------------------------
local pendingConfirm   -- { item, loc, duration, quantity, price }
local SetStatus, UpdatePage

local function Ready()
    if not (C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady) then return true end
    local ok, r = pcall(C_AuctionHouse.IsThrottledMessageSystemReady)
    return not ok or r
end

local function MaxQuantity(item)
    if not item or not item.locs[1] then return 0 end
    if item.commodity and C_AuctionHouse.GetAvailablePostCount then
        local ok, n = pcall(C_AuctionHouse.GetAvailablePostCount, item.locs[1])
        if ok and tonumber(n) and n > 0 then return n end
    end
    return item.commodity and item.count or #item.locs
end

local function Deposit(item, quantity, duration)
    if not item or not item.locs[1] then return nil end
    local ok, d
    if item.commodity and C_AuctionHouse.CalculateCommodityDeposit then
        ok, d = pcall(C_AuctionHouse.CalculateCommodityDeposit, item.itemID, duration, quantity)
    elseif C_AuctionHouse.CalculateItemDeposit then
        ok, d = pcall(C_AuctionHouse.CalculateItemDeposit, item.locs[1], duration, 1)
        if ok and d then d = d * quantity end
    end
    return ok and tonumber(d) or nil
end

--- Posts `quantity` of `item` at `price` (per unit). Must run from a click.
--- Items that are not commodities go up one auction per bag slot.
local function Post(item, quantity, price, duration)
    if not (item and item.locs[1]) then return false end
    if not Ready() then
        SetStatus(T("L'hôtel des ventes est occupé, réessaie dans un instant.", "The auction house is busy, try again in a moment."), RED)
        return false
    end
    price = Silver(price)
    duration = duration or Duration()
    quantity = math.max(1, math.min(quantity or 1, MaxQuantity(item)))
    local ok, err
    if item.commodity then
        pendingConfirm = { commodity = true, loc = item.locs[1], duration = duration, quantity = quantity, price = price, name = item.name }
        ok, err = pcall(C_AuctionHouse.PostCommodity, item.locs[1], duration, quantity, price)
    else
        -- One auction per slot: the first now, the next ones on the next
        -- clicks (the game accepts one post per hardware event).
        local loc = item.locs[1]
        pendingConfirm = { commodity = false, loc = loc, duration = duration, quantity = 1, price = price, name = item.name }
        ok, err = pcall(C_AuctionHouse.PostItem, loc, duration, 1, nil, price)
        quantity = 1
    end
    if not ok then
        pendingConfirm = nil
        SetStatus(T("Mise en vente refusée : ", "Post refused: ") .. tostring(err), RED)
        return false
    end
    SetStatus(string.format(T("Mise en vente : %d x %s à %s", "Posting: %d x %s at %s"), quantity, item.name, Money(price)), GOLD)
    return true
end

local function Confirm()
    local p = pendingConfirm
    if not p then return end
    local ok, err
    if p.commodity and C_AuctionHouse.ConfirmPostCommodity then
        ok, err = pcall(C_AuctionHouse.ConfirmPostCommodity, p.loc, p.duration, p.quantity, p.price)
    elseif not p.commodity and C_AuctionHouse.ConfirmPostItem then
        ok, err = pcall(C_AuctionHouse.ConfirmPostItem, p.loc, p.duration, p.quantity, nil, p.price)
    end
    if ok == false then SetStatus(T("Confirmation refusée : ", "Confirmation refused: ") .. tostring(err), RED) end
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

local function Text(parent, size, font, c)
    local t = parent:CreateFontString(nil, "OVERLAY")
    t:SetFont(font or FONT_M, size, "")
    c = c or { 0.92, 0.9, 0.85 }
    t:SetTextColor(c[1], c[2], c[3])
    t:SetJustifyH("LEFT")
    t:SetWordWrap(false)
    return t
end

local function GoldButton(parent, w, h, label, onClick, primary)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    if primary then
        b:SetBackdropColor(GOLD[1] * 0.75, GOLD[2] * 0.62, GOLD[3] * 0.4, 1)
    else
        b:SetBackdropColor(0.18, 0.13, 0.07, 1)
    end
    b:SetBackdropBorderColor(GOLD[1] * 0.8, GOLD[2] * 0.8, GOLD[3] * 0.8, 1)
    b.t = b:CreateFontString(nil, "OVERLAY")
    b.t:SetFont(FONT, 11, "")
    b.t:SetPoint("CENTER")
    if primary then b.t:SetTextColor(0.1, 0.07, 0.03) else b.t:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
    b.t:SetText(label)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.10)
    b:SetScript("OnDisable", function(s) s:SetAlpha(0.45) end)
    b:SetScript("OnEnable", function(s) s:SetAlpha(1) end)
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

local function NumberBox(parent, w, onChange)
    local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    e:SetSize(w, 22)
    e:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    e:SetBackdropColor(0, 0, 0, 0.6)
    e:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], 0.9)
    e:SetFont(FONT_M, 12, "")
    e:SetTextColor(1, 1, 1)
    e:SetTextInsets(6, 6, 0, 0)
    e:SetJustifyH("RIGHT")
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(7)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnEnterPressed", e.ClearFocus)
    e:SetScript("OnTextChanged", function(self, user) if user and onChange then onChange(self) end end)
    return e
end

-- ---------------------------------------------------------------------
-- Page
-- ---------------------------------------------------------------------
local page, tab
local items, rows = {}, {}
local selected            -- item key
local offset = 0
local quantity, price, duration

local function Selected()
    for _, it in ipairs(items) do if it.key == selected then return it end end
end

SetStatus = function(text, c)
    if not page then return end
    c = c or { 0.85, 0.82, 0.75 }
    page.status:SetText(text or "")
    page.status:SetTextColor(c[1], c[2], c[3])
end

local function Select(it)
    selected = it and it.key or nil
    quantity = it and MaxQuantity(it) or 1
    price = it and it.price or nil
    duration = Duration()
    pendingConfirm = nil
    page.confirm:Hide()
    UpdatePage()
end

local function NewRow(i)
    local r = CreateFrame("Button", nil, page.list)
    r:SetHeight(ROW_H - 2)
    r:SetPoint("TOPLEFT", 4, -30 - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", page.list, "RIGHT", -4, 0)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.08)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(28, 28)
    r.icon:SetPoint("LEFT", 4, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.name = Text(r, 11, FONT_M)
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -1)
    r.name:SetPoint("RIGHT", r, "RIGHT", -64, 0)
    r.info = Text(r, 9, FONT_M, { 0.7, 0.68, 0.62 })
    r.info:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 1)
    r.info:SetPoint("RIGHT", r, "RIGHT", -64, 0)
    r.sell = GoldButton(r, 56, 22, T("Vendre", "Sell"), function(self)
        local it = self:GetParent().item
        if not it then return end
        if not it.price then
            Select(it)
            SetStatus(T("Pas de prix connu : indique un prix à droite.", "No known price: set a price on the right."), RED)
            return
        end
        Post(it, MaxQuantity(it), it.price, Duration())
    end)
    r.sell:SetPoint("RIGHT", -2, 0)
    r.sell:SetScript("OnEnter", function(self)
        local it = self:GetParent().item
        if not it then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(T("Vente rapide", "Quick sell"), 1, 0.82, 0)
        if it.price then
            GameTooltip:AddLine(string.format(T("%d x %s, %s chacun, %s.", "%d x %s, %s each, %s."),
                it.commodity and MaxQuantity(it) or 1, it.name, Money(it.price),
                DURATIONS[Duration()][2]), 1, 1, 1, true)
        end
        if not it.commodity and #it.locs > 1 then
            GameTooltip:AddLine(T("Une enchère par clic pour les objets qui ne s'empilent pas.", "One auction per click for items that do not stack."), 0.7, 0.7, 0.7, true)
        end
        GameTooltip:Show()
    end)
    r.sell:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self) if self.item then Select(self.item) end end)
    r:SetScript("OnEnter", function(self)
        if self.item and self.item.link then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.item.link)
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

local function Visible()
    if not page then return 0 end
    local h = page.list:GetHeight() or 300
    return math.max(1, math.floor((h - 36) / ROW_H))
end

local function RefreshList()
    local n = Visible()
    offset = math.max(0, math.min(offset, #items - n))
    for i = 1, math.max(n, #rows) do
        local r = rows[i]
        if i <= n then
            r = r or NewRow(i)
            rows[i] = r
            local it = items[i + offset]
            r.item = it
            if it then
                r.icon:SetTexture(it.icon)
                local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
                r.name:SetText((it.count > 1 and (it.count .. " x ") or "") .. it.name)
                if qc then r.name:SetTextColor(qc.r, qc.g, qc.b) end
                if it.price then
                    r.info:SetText(Money(it.price) .. (it.source == "vendor" and ("  " .. T("(sans scan)", "(no scan)")) or ""))
                else
                    r.info:SetText(T("pas de prix", "no price"))
                end
                r.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], it.key == selected and 0.14 or (i % 2 == 0 and 0.03 or 0))
                r.sell:SetEnabled(Ready())
                r:Show()
            else
                r:Hide()
            end
        elseif r then
            r:Hide()
        end
    end
    page.listEmpty:SetShown(#items == 0)
end

local function RefreshDetail()
    local it = Selected()
    page.body:SetShown(it ~= nil)
    page.empty:SetShown(it == nil)
    if not it then return end
    page.icon:SetTexture(it.icon)
    page.title:SetText(it.name)
    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
    if qc then page.title:SetTextColor(qc.r, qc.g, qc.b) end
    page.kind:SetText(it.commodity and T("Vendu à l'unité (marchandise)", "Sold by unit (commodity)")
        or T("Vendu objet par objet", "Sold item by item"))

    local e = it.scan or ScanPrice(it.link, it.itemID)
    local AS = TomoMod_AuctionScan
    if e and e.m then
        local old = time() - (e.t or 0) > 2 * 86400
        page.scan:SetText(string.format(T("Plus bas au dernier scan : %s  (%d en vente, %s)", "Lowest at the last scan: %s  (%d up, %s)"),
            Money(e.m), e.a or 0, (AS and AS.Ago) and AS.Ago(e.t) or ""))
        page.scan:SetTextColor(old and 1 or 0.85, old and 0.55 or 0.82, old and 0.3 or 0.75)
    else
        page.scan:SetText(T("Pas encore scanné : lance un scan (panneau de droite) pour un prix juste.", "Not scanned yet: run a scan (right panel) for a fair price."))
        page.scan:SetTextColor(1, 0.55, 0.3)
    end
    page.vendor:SetText(string.format(T("Prix marchand : %s l'unité", "Vendor price: %s each"), it.vendor > 0 and Money(it.vendor) or "-"))

    local maxQ = MaxQuantity(it)
    quantity = math.max(1, math.min(quantity or maxQ, maxQ))
    if not page.qty:HasFocus() then page.qty:SetText(tostring(quantity)) end
    page.qtyMax:SetText(string.format("/ %d", maxQ))
    page.qty:SetEnabled(it.commodity)
    if price then
        if not page.gold:HasFocus() then page.gold:SetText(tostring(math.floor(price / 10000))) end
        if not page.silver:HasFocus() then page.silver:SetText(tostring(math.floor((price % 10000) / 100))) end
    elseif not (page.gold:HasFocus() or page.silver:HasFocus()) then
        page.gold:SetText(""); page.silver:SetText("")
    end
    for i, b in ipairs(page.durations) do
        b:SetBackdropBorderColor(i == duration and GOLD[1] or BRONZE[1], i == duration and GOLD[2] or BRONZE[2], i == duration and GOLD[3] or BRONZE[3], 1)
        b.t:SetTextColor(i == duration and 1 or 0.7, i == duration and 0.9 or 0.68, i == duration and 0.6 or 0.62)
    end

    local warn
    if price and it.vendor > 0 and price < it.vendor then
        warn = T("Le marchand en donne plus que ce prix.", "The vendor pays more than this price.")
    elseif price and e and e.m and price > e.m * 1.5 then
        warn = T("Bien au-dessus du prix le plus bas : ça risque de ne pas partir.", "Well above the lowest price: it may not sell.")
    end
    page.warn:SetText(warn or "")
    local q = it.commodity and quantity or 1
    local dep = Deposit(it, q, duration)
    page.total:SetText(price and string.format(T("Total : %s", "Total: %s"), Money(price * q)) or "")
    page.deposit:SetText(dep and string.format(T("Dépôt : %s", "Deposit: %s"), Money(dep)) or "")
    page.post:SetEnabled(price ~= nil and Ready())
end

UpdatePage = function()
    if not (page and page:IsShown()) then return end
    RefreshList()
    RefreshDetail()
end

local function ReadPrice()
    local g = tonumber(page.gold:GetText()) or 0
    local s = tonumber(page.silver:GetText()) or 0
    local c = g * 10000 + math.min(s, 99) * 100
    price = c > 0 and c or nil
    RefreshDetail()
end

local function Build()
    if page or not AuctionHouseFrame then return end
    page = CreateFrame("Frame", "TomoMod_AuctionSellFrame", AuctionHouseFrame)
    page:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 10, -30)
    page:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -10, 34)
    page:SetFrameLevel(AuctionHouseFrame:GetFrameLevel() + 10)
    page:Hide()

    -- Left: what can be sold.
    local list = Panel(page)
    list:SetPoint("TOPLEFT"); list:SetPoint("BOTTOMLEFT")
    list:SetWidth(LIST_W)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, math.min(#items - Visible(), offset - delta * 2))
        RefreshList()
    end)
    page.list = list
    local lh = Text(list, 12, FONT, GOLD)
    -- Clear of the auction house's character portrait (top-left corner).
    lh:SetPoint("TOPLEFT", 62, -8)
    lh:SetText(T("Dans tes sacs", "In your bags"))
    page.listEmpty = Text(list, 11, FONT_M, { 0.7, 0.68, 0.62 })
    page.listEmpty:SetPoint("TOPLEFT", 8, -36)
    page.listEmpty:SetPoint("RIGHT", -8, 0)
    page.listEmpty:SetWordWrap(true)
    page.listEmpty:SetText(T("Rien à vendre : tes objets sont liés ou refusés par l'hôtel des ventes.",
        "Nothing to sell: your items are bound or refused by the auction house."))

    -- Right: the chosen item.
    local right = Panel(page)
    right:SetPoint("TOPLEFT", list, "TOPRIGHT", 8, 0)
    right:SetPoint("BOTTOMRIGHT")
    local top = right:CreateTexture(nil, "ARTWORK")
    top:SetPoint("TOPLEFT", 1, -1); top:SetPoint("TOPRIGHT", -1, -1); top:SetHeight(2)
    top:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
    page.empty = Text(right, 13, FONT_M, { 0.75, 0.72, 0.65 })
    page.empty:SetPoint("LEFT", 40, 0); page.empty:SetPoint("RIGHT", -40, 0)
    page.empty:SetJustifyH("CENTER"); page.empty:SetWordWrap(true)
    page.empty:SetText(T("Choisis un objet à gauche, ou clique sur Vendre pour le mettre en vente tout de suite au prix conseillé.",
        "Pick an item on the left, or click Sell to post it at once at the suggested price."))

    local body = CreateFrame("Frame", nil, right)
    body:SetAllPoints()
    page.body = body
    page.icon = body:CreateTexture(nil, "ARTWORK")
    page.icon:SetSize(40, 40); page.icon:SetPoint("TOPLEFT", 14, -14)
    page.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    page.title = Text(body, 16, FONT, GOLD)
    page.title:SetPoint("TOPLEFT", page.icon, "TOPRIGHT", 10, -2); page.title:SetPoint("RIGHT", -14, 0)
    page.kind = Text(body, 10, FONT_M, { 0.7, 0.68, 0.62 })
    page.kind:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -5)

    page.scan = Text(body, 11, FONT_M)
    page.scan:SetPoint("TOPLEFT", 14, -72); page.scan:SetPoint("RIGHT", -14, 0); page.scan:SetWordWrap(true)
    page.vendor = Text(body, 11, FONT_M, { 0.8, 0.78, 0.72 })
    page.vendor:SetPoint("TOPLEFT", page.scan, "BOTTOMLEFT", 0, -6)

    -- Price
    local pl = Text(body, 11, FONT, GOLD)
    pl:SetPoint("TOPLEFT", 14, -126)
    pl:SetText(T("Prix à l'unité", "Unit price"))
    page.gold = NumberBox(body, 70, ReadPrice)
    page.gold:SetPoint("TOPLEFT", pl, "BOTTOMLEFT", 0, -6)
    local gl = Text(body, 11, FONT_M, { 1, 0.82, 0 }); gl:SetPoint("LEFT", page.gold, "RIGHT", 4, 0); gl:SetText(T("po", "g"))
    page.silver = NumberBox(body, 40, ReadPrice)
    page.silver:SetMaxLetters(2)
    page.silver:SetPoint("LEFT", gl, "RIGHT", 8, 0)
    local sl = Text(body, 11, FONT_M, { 0.8, 0.8, 0.85 }); sl:SetPoint("LEFT", page.silver, "RIGHT", 4, 0); sl:SetText(T("pa", "s"))
    local reset = GoldButton(body, 110, 22, T("Prix conseillé", "Suggested"), function()
        local it = Selected()
        if it then price = it.price; page.gold:ClearFocus(); page.silver:ClearFocus(); RefreshDetail() end
    end)
    reset:SetPoint("LEFT", sl, "RIGHT", 14, 0)
    reset:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(T("Prix conseillé", "Suggested price"), 1, 0.82, 0)
        GameTooltip:AddLine(string.format(T("Le plus bas prix du dernier scan, moins %d %%. Sans scan : trois fois le prix marchand.",
            "The lowest price of the last scan, minus %d%%. With no scan: three times the vendor price."), Undercut()), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    reset:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Quantity
    local ql = Text(body, 11, FONT, GOLD)
    ql:SetPoint("TOPLEFT", page.gold, "BOTTOMLEFT", 0, -14)
    ql:SetText(T("Quantité", "Quantity"))
    page.qty = NumberBox(body, 60, function(self)
        quantity = tonumber(self:GetText()) or 1
        RefreshDetail()
    end)
    page.qty:SetPoint("TOPLEFT", ql, "BOTTOMLEFT", 0, -6)
    page.qtyMax = Text(body, 11, FONT_M, { 0.8, 0.78, 0.72 })
    page.qtyMax:SetPoint("LEFT", page.qty, "RIGHT", 6, 0)
    local maxB = GoldButton(body, 50, 22, T("Max", "Max"), function()
        local it = Selected()
        if it then quantity = MaxQuantity(it); page.qty:ClearFocus(); RefreshDetail() end
    end)
    maxB:SetPoint("LEFT", page.qtyMax, "RIGHT", 10, 0)

    -- Duration
    local dl = Text(body, 11, FONT, GOLD)
    dl:SetPoint("TOPLEFT", page.qty, "BOTTOMLEFT", 0, -14)
    dl:SetText(T("Durée", "Duration"))
    page.durations = {}
    for i, d in ipairs(DURATIONS) do
        local b = GoldButton(body, 58, 22, d[2], function() duration = i; RefreshDetail() end)
        if i == 1 then b:SetPoint("TOPLEFT", dl, "BOTTOMLEFT", 0, -6)
        else b:SetPoint("LEFT", page.durations[i - 1], "RIGHT", 6, 0) end
        page.durations[i] = b
    end

    page.warn = Text(body, 11, FONT_M, RED)
    page.warn:SetPoint("TOPLEFT", page.durations[1], "BOTTOMLEFT", 0, -12)
    page.warn:SetPoint("RIGHT", -14, 0); page.warn:SetWordWrap(true)

    -- Footer: total, deposit, post.
    local foot = body:CreateTexture(nil, "ARTWORK")
    foot:SetPoint("BOTTOMLEFT", 6, 52); foot:SetPoint("BOTTOMRIGHT", -6, 52); foot:SetHeight(1)
    foot:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 0.6)
    page.total = Text(body, 13, FONT, { 0.98, 0.95, 0.88 })
    page.total:SetPoint("BOTTOMLEFT", 14, 28)
    page.deposit = Text(body, 10, FONT_M, { 0.75, 0.72, 0.65 })
    page.deposit:SetPoint("TOPLEFT", page.total, "BOTTOMLEFT", 0, -3)
    page.post = GoldButton(body, 160, 30, T("Mettre en vente", "Post"), function()
        local it = Selected()
        if not (it and price) then return end
        Post(it, it.commodity and quantity or 1, price, duration)
    end, true)
    page.post:SetPoint("BOTTOMRIGHT", -12, 12)
    page.confirm = GoldButton(body, 160, 30, T("Confirmer la vente", "Confirm the post"), function(self)
        self:Hide()
        Confirm()
    end, true)
    page.confirm:SetPoint("BOTTOMRIGHT", page.post, "TOPRIGHT", 0, 6)
    page.confirm:Hide()

    page.status = Text(page, 11, FONT_M)
    page.status:SetPoint("TOPRIGHT", page, "BOTTOMRIGHT", -4, -10)
    page.status:SetJustifyH("RIGHT")

    local intro = page:CreateAnimationGroup()
    local a1 = intro:CreateAnimation("Alpha")
    a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.18)
    page:SetScript("OnShow", function()
        intro:Stop(); intro:Play()
        SE.Reload()
    end)
    page:SetScript("OnHide", function() pendingConfirm = nil; SetStatus("") end)
end

function SE.Reload()
    if not page then return end
    items = Scan()
    if selected and not Selected() then selected = nil end
    UpdatePage()
end

-- ---------------------------------------------------------------------
-- Tab at the bottom of the auction house (after the TMF shopping tab)
-- ---------------------------------------------------------------------
local function TabAnchor()
    local shop = _G.TomoMod_AuctionShopTab
    if shop and shop:IsShown() then return shop end
    return AuctionHouseFrame.Tabs and AuctionHouseFrame.Tabs[#AuctionHouseFrame.Tabs]
end

local function BuildTab()
    if tab or not AuctionHouseFrame then return end
    local ok, b = pcall(CreateFrame, "Button", "TomoMod_AuctionSellTab", AuctionHouseFrame, "AuctionHouseFrameDisplayModeTabTemplate")
    if not ok or not b then
        b = CreateFrame("Button", "TomoMod_AuctionSellTab", AuctionHouseFrame, "PanelTabButtonTemplate")
    end
    tab = b
    tab:SetText(T("Ventes TMF", "TMF selling"))
    if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 20, nil, 70) end
    if PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tab) end
    tab:SetScript("OnClick", function() SE.ShowTab() end)
    -- A Blizzard page chosen: ours goes away.
    hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function(_, mode)
        if mode ~= nil and #mode > 0 and page and page:IsShown() then
            page:Hide()
            if PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tab) end
        end
    end)
end

local function PlaceTab()
    if not tab then return end
    local a = TabAnchor()
    if a and a ~= tab then
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", a, "TOPRIGHT", 3, 0)
    end
end

-- The TMF shopping page and ours share the same room.
local function HookShop()
    local shop = _G.TomoMod_AuctionShopFrame
    if shop and not shop._tmfSellHooked then
        shop._tmfSellHooked = true
        shop:HookScript("OnShow", function()
            if page and page:IsShown() then page:Hide() end
            if tab and PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tab) end
        end)
    end
end

function SE.ShowTab()
    if not (SE.IsActive() and AHOpen()) then return end
    Build(); BuildTab()
    if not page then return end
    AuctionHouseFrame:SetDisplayMode({})
    AuctionHouseFrame.displayMode = nil
    for _, t in ipairs(AuctionHouseFrame.Tabs or {}) do
        if PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(t) end
    end
    local shop, shopTab = _G.TomoMod_AuctionShopFrame, _G.TomoMod_AuctionShopTab
    if shop and shop:IsShown() then shop:Hide() end
    if shopTab and PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(shopTab) end
    HookShop()
    if PanelTemplates_SelectTab then PanelTemplates_SelectTab(tab) end
    if AuctionHouseFrame.SetTitle then pcall(AuctionHouseFrame.SetTitle, AuctionHouseFrame, T("Ventes TMF", "TMF selling")) end
    page:Show()
end

local function UpdateTab()
    if not AuctionHouseFrame then return end
    if SE.IsActive() then BuildTab(); PlaceTab(); HookShop() end
    if tab then tab:SetShown(SE.IsActive()) end
    if page and not SE.IsActive() then page:Hide() end
end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
local refreshQueued = false
local function QueueReload()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.3, function()
        refreshQueued = false
        if page and page:IsShown() then SE.Reload() end
    end)
end

ev:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_SHOW" then
        -- After the TMF shopping tab (built on the same event).
        C_Timer.After(0.1, UpdateTab)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        if page then page:Hide() end
        if tab and PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tab) end
    elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
        pendingConfirm = nil
        if page then page.confirm:Hide() end
        SetStatus(T("Mis en vente.", "Posted."), GREEN)
        QueueReload()
    elseif event == "AUCTION_HOUSE_POST_WARNING" then
        if page and page:IsShown() and pendingConfirm then
            page.confirm:Show()
            SetStatus(T("Le jeu demande une confirmation pour ce prix.", "The game asks to confirm this price."), RED)
        end
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if page and page:IsShown() then UpdatePage() end
    elseif event == "BAG_UPDATE_DELAYED" then
        QueueReload()
    end
end)

local EVENTS = { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_AUCTION_CREATED",
                 "AUCTION_HOUSE_POST_WARNING", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "BAG_UPDATE_DELAYED" }

function SE.ApplySettings()
    if SE.IsActive() then
        for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    else
        ev:UnregisterAllEvents()
    end
    UpdateTab()
end

function SE.Initialize()
    SE.ApplySettings()
end

-- Test hooks.
SE._Suggest = Suggest
SE._Silver = Silver
