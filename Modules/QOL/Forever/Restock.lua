-- =====================================================================
-- Modules/QOL/Forever/Restock.lua -- restock at merchants (2.0.1)
--
-- A list of items to always carry, with how many (per character: arrows
-- for the hunter, candles for the priest, water for the mage). At a
-- merchant who sells some of them, TMF buys what is missing, and only
-- that: 1 000 arrows wanted, 640 in the bags, it buys 360.
--
-- The list lives in a small panel beside the merchant window:
--   * each item with what you carry / what you want; the number can be
--     typed, the cross takes the item off the list
--   * drop an item on the panel (from your bags or from the merchant) to
--     add it, or click "Add" on a suggestion: the reagents of your class
--     and, for a hunter, the ammunition in the ammo slot, when this
--     merchant sells them
--   * "Buy now" (or automatically when the merchant opens, the default)
--
-- Buying goes one purchase at a time and counts the bags again after each
-- one, so a bundle (arrows come by 200) never overshoots by more than one
-- bundle, and it stops when the money, the merchant's stock, the spending
-- limit or the bag space runs out. Items paid with tokens or honour are
-- never bought. Per character list: TomoModForeverCharDB.restock.
-- =====================================================================

TomoMod_Restock = TomoMod_Restock or {}
local RS = TomoMod_Restock

local FONT      = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local FONT_BOLD = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local WHITE     = "Interface\\Buttons\\WHITE8X8"
local CODEX     = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Codex\\"

local BRONZE = { 0.620, 0.420, 0.210 }
local GOLD   = { 0.788, 0.635, 0.322 }
local YELLOW = { 1.000, 0.820, 0.000 }
local TEXT   = { 0.949, 0.922, 0.859 }
local DIM    = { 0.660, 0.620, 0.540 }
local GREEN  = { 0.450, 0.900, 0.400 }
local RED    = { 0.950, 0.300, 0.250 }

local PANEL_W, ROW_H, MAX_ROWS = 236, 30, 10
local PREFIX = "|cffffd100TomoModForever|r "
local AMMO_SLOT = 0

local IS_FR = GetLocale() == "frFR"
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local function DB() return TomoModForeverDB and TomoModForeverDB.restock end
local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Plain(v) if v ~= nil and not Secret(v) then return v end return nil end

-- The list of this character: { { id = itemID, n = wanted }, ... }
local function List()
    if type(TomoModForeverCharDB) ~= "table" then TomoModForeverCharDB = {} end
    local c = TomoModForeverCharDB.restock
    if type(c) ~= "table" then c = { items = {} }; TomoModForeverCharDB.restock = c end
    if type(c.items) ~= "table" then c.items = {} end
    return c.items
end

local function Find(id)
    for i, e in ipairs(List()) do if e.id == id then return e, i end end
end

-- Reagents a class uses that reagent vendors sell. Only offered when the
-- merchant in front of you sells them.
local CLASS_REAGENTS = {
    MAGE    = { 17020, 17031, 17032, 17056 },
    PRIEST  = { 17028, 17029, 17056 },
    DRUID   = { 17021, 17026, 17034, 17035, 17036, 17037, 17038 },
    PALADIN = { 17033, 21177 },
    SHAMAN  = { 17030 },
    ROGUE   = { 5140, 2928, 8924, 5173, 2930, 8923, 8925, 3371, 3372 },
    WARLOCK = { 5565, 16583 },
}

local function Coins(copper)
    copper = math.floor(copper or 0)
    if GetCoinTextureString then return GetCoinTextureString(copper) end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then return string.format("%dg %ds", g, s) end
    if s > 0 then return string.format("%ds %dc", s, c) end
    return c .. "c"
end

local function Carried(id)
    local n
    if C_Item and C_Item.GetItemCount then
        local ok, v = pcall(C_Item.GetItemCount, id, false)
        n = ok and v or nil
    end
    if n == nil and GetItemCount then n = GetItemCount(id) end
    return tonumber(Plain(n)) or 0
end

local function ItemName(id)
    if C_Item and C_Item.GetItemNameByID then
        local n = Plain(C_Item.GetItemNameByID(id))
        if n then return n end
    end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return "item " .. id
end

local function ItemIcon(id)
    return C_Item and C_Item.GetItemIconByID and Plain(C_Item.GetItemIconByID(id)) or 134400
end

local function StackSize(id)
    if C_Item and C_Item.GetItemInfo then
        local _, _, _, _, _, _, _, maxStack = C_Item.GetItemInfo(id)
        maxStack = tonumber(Plain(maxStack))
        if maxStack and maxStack > 0 then return maxStack end
    end
    return 20
end

-- ---------------------------------------------------------------------
-- The merchant
-- ---------------------------------------------------------------------
-- What the merchant in front of us sells: itemID -> { index, price (one
-- purchase), per (items per purchase), stock (-1: no limit), maxBuy }.
local function MerchantOffers()
    local out = {}
    local n = GetMerchantNumItems and GetMerchantNumItems() or 0
    for i = 1, n do
        local id = GetMerchantItemID and Plain(GetMerchantItemID(i))
        if id then
            local price, per, stock, extended
            if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
                local info = C_MerchantFrame.GetItemInfo(i)
                if info then
                    price, per, stock, extended = info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
                end
            end
            if price == nil and GetMerchantItemInfo then
                local _, _, p, q, avail, _, ext = GetMerchantItemInfo(i)
                price, per, stock, extended = p, q, avail, ext
            end
            price, per, stock = tonumber(Plain(price)), tonumber(Plain(per)) or 1, tonumber(Plain(stock)) or -1
            if price and not Plain(extended) then
                out[id] = { index = i, price = price, per = math.max(1, per), stock = stock,
                            maxBuy = (GetMerchantItemMaxStack and tonumber(Plain(GetMerchantItemMaxStack(i)))) or per }
            end
        end
    end
    return out
end

-- What is missing for each listed item the merchant sells, and the cost.
local function Plan(offers)
    local plan, total = {}, 0
    for _, e in ipairs(List()) do
        local o = offers[e.id]
        if o then
            local missing = (e.n or 0) - Carried(e.id)
            if missing > 0 then
                local buys = math.ceil(missing / o.per)
                if o.stock >= 0 then buys = math.min(buys, math.floor(o.stock)) end
                if buys > 0 then
                    plan[#plan + 1] = { id = e.id, missing = missing, offer = o, cost = buys * o.price }
                    total = total + buys * o.price
                end
            end
        end
    end
    return plan, total
end

-- ---------------------------------------------------------------------
-- Buying, one purchase at a time
-- ---------------------------------------------------------------------
local run          -- the purchase in progress: { queue, spent, bought = { id = n }, stop }
local panel
local Refresh

local function Finish(reason)
    if not run then return end
    local db = DB()
    local parts = {}
    for _, b in ipairs(run.log) do
        parts[#parts + 1] = string.format("%s x%d", ItemName(b.id), b.n)
    end
    if #parts > 0 and (not db or db.chat ~= false) then
        print(PREFIX .. string.format(T("Réassort : %s pour %s.", "Restock: %s for %s."), table.concat(parts, ", "), Coins(run.spent)))
    end
    if reason then print(PREFIX .. reason) end
    run = nil
    if Refresh then Refresh() end
end

local Step
Step = function()
    if not run then return end
    if not (MerchantFrame and MerchantFrame:IsShown()) then return Finish() end
    if run.stop then return Finish(run.stop) end
    local item = run.queue[1]
    if not item then return Finish() end
    local offers = MerchantOffers()
    local o = offers[item.id]
    local want = Find(item.id)
    local missing = want and ((want.n or 0) - Carried(item.id)) or 0
    item.tries = (item.tries or 0) + 1
    if not o or missing <= 0 or item.tries > 30 then
        table.remove(run.queue, 1)
        return C_Timer.After(0.05, Step)
    end
    -- Items sold one by one: as many as missing, at most what the merchant
    -- hands in one go. Items sold in bundles (arrows by 200): one bundle
    -- per purchase, the plain "buy" of the game, whatever the client does
    -- with a quantity for bundles.
    local count
    if o.per > 1 then
        count = o.per
    else
        count = math.min(missing, math.max(1, o.maxBuy or 1))
        if o.stock >= 0 then count = math.min(count, math.floor(o.stock)) end
    end
    if count <= 0 then
        table.remove(run.queue, 1)
        return C_Timer.After(0.05, Step)
    end
    local cost = (count / o.per) * o.price
    local money = GetMoney and GetMoney() or 0
    local budget = money
    if run.limit then budget = math.min(budget, run.limit - run.spent) end
    if cost > budget then
        if o.per == 1 and o.price > 0 then count = math.floor(budget / o.price) else count = 0 end
        cost = count * o.price
        if count <= 0 then
            run.stop = (run.limit and run.spent + o.price > run.limit)
                and string.format(T("Limite de dépense atteinte (%s) : réassort arrêté.", "Spending limit reached (%s): restock stopped."), Coins(run.limit))
                or T("Plus assez d'argent pour la suite du réassort.", "Not enough money for the rest of the restock.")
            return Step()
        end
    end
    if o.per > 1 then BuyMerchantItem(o.index) else BuyMerchantItem(o.index, count) end
    run.spent = run.spent + cost
    local logged = false
    for _, b in ipairs(run.log) do
        if b.id == item.id then b.n = b.n + count; logged = true end
    end
    if not logged then run.log[#run.log + 1] = { id = item.id, n = count } end
    -- The bags are counted again once the purchase has landed.
    C_Timer.After(0.4, Step)
end

--- Buys what is missing. auto: called when the merchant opened.
function RS.BuyNow(auto)
    local db = DB()
    if run or not (db and db.enabled) or not (MerchantFrame and MerchantFrame:IsShown()) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local plan = Plan(MerchantOffers())
    if #plan == 0 then
        if not auto then print(PREFIX .. T("Rien à racheter ici : tout est déjà au compte, ou ce marchand ne vend rien de ta liste.",
            "Nothing to buy here: you already carry everything, or this merchant sells nothing on your list.")) end
        return
    end
    local limit = tonumber(db.maxSpend) or 0
    run = { queue = plan, spent = 0, log = {}, limit = limit > 0 and limit * 10000 or nil }
    Step()
end

local function OnError(msg)
    if not run or type(msg) ~= "string" or Secret(msg) then return end
    if msg == ERR_INV_FULL or msg == ERR_BAG_FULL then
        run.stop = T("Sacs pleins : réassort arrêté.", "Bags full: restock stopped.")
    elseif msg == ERR_NOT_ENOUGH_MONEY then
        run.stop = T("Plus assez d'argent pour la suite du réassort.", "Not enough money for the rest of the restock.")
    elseif msg == ERR_ITEM_MAX_COUNT then
        if run.queue[1] then table.remove(run.queue, 1) end
    end
end

-- ---------------------------------------------------------------------
-- List editing
-- ---------------------------------------------------------------------
function RS.Add(id, n)
    id = tonumber(id)
    if not id then return end
    local e = Find(id)
    if e then
        if n then e.n = n end
    else
        local list = List()
        list[#list + 1] = { id = id, n = n or StackSize(id) }
    end
    if Refresh then Refresh() end
end

function RS.Remove(id)
    local _, i = Find(id)
    if i then table.remove(List(), i) end
    if Refresh then Refresh() end
end

-- Hunter ammo and class reagents this merchant sells, not listed yet.
local function Suggestions(offers)
    local db = DB()
    if db and db.suggest == false then return {} end
    local out, seen = {}, {}
    local _, class = UnitClass("player")
    if class == "HUNTER" and GetInventoryItemID then
        local ammo = Plain(GetInventoryItemID("player", AMMO_SLOT))
        if ammo and offers[ammo] and not Find(ammo) then
            out[#out + 1] = { id = ammo, n = (db and db.ammoTarget) or 1000 }
            seen[ammo] = true
        end
    end
    for _, id in ipairs(CLASS_REAGENTS[class] or {}) do
        if offers[id] and not Find(id) and not seen[id] then
            out[#out + 1] = { id = id, n = StackSize(id) }
            seen[id] = true
        end
    end
    return out
end

-- ---------------------------------------------------------------------
-- Panel beside the merchant window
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

local function Edge(parent, color, alpha)
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = parent:CreateTexture(nil, "BORDER")
        t:SetTexture(WHITE)
        t:SetVertexColor(color[1], color[2], color[3], alpha or 1)
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT"); t:SetPoint(side .. "RIGHT"); t:SetHeight(1)
        else
            t:SetPoint("TOP" .. side); t:SetPoint("BOTTOM" .. side); t:SetWidth(1)
        end
    end
end

local function Button(parent, w, h, label, onClick, primary)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetTexture(WHITE)
    if primary then bg:SetVertexColor(BRONZE[1], BRONZE[2], BRONZE[3], 1) else bg:SetVertexColor(0.115, 0.092, 0.068, 1) end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetTexture(WHITE); hl:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.18)
    Edge(b, primary and YELLOW or BRONZE, 0.85)
    b.text = FS(b, FONT_BOLD, 10, primary and { 0.09, 0.065, 0.035 } or TEXT, "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    if primary then b.text:SetShadowColor(1, 0.92, 0.65, 0.35) end
    b:SetScript("OnClick", onClick)
    hooksecurefunc(b, "SetEnabled", function(self, on) self:SetAlpha(on and 1 or 0.4) end)
    return b
end

-- Drop an item (bags or merchant) on the panel: it joins the list.
local function TakeCursor()
    local kind, a = GetCursorInfo()
    local id
    if kind == "item" then id = tonumber(Plain(a))
    elseif kind == "merchant" and GetMerchantItemID then id = tonumber(Plain(GetMerchantItemID(a))) end
    if not id then return false end
    ClearCursor()
    RS.Add(id)
    return true
end

local function Row(parent, i)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ROW_H - 2)
    r:SetPoint("TOPLEFT", 8, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", parent, "RIGHT", -8, 0)
    r:EnableMouse(true)
    local hl = r:CreateTexture(nil, "BACKGROUND")
    hl:SetAllPoints(); hl:SetTexture(CODEX .. "fade_h"); hl:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0)
    r.hl = hl
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", 0, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.name = FS(r, FONT, 10, TEXT); r.name:SetPoint("TOPLEFT", 28, -1)
    r.name:SetPoint("RIGHT", r, "RIGHT", -70, 0); r.name:SetWordWrap(false)
    r.have = FS(r, FONT, 9, DIM); r.have:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.have:SetPoint("RIGHT", r, "RIGHT", -70, 0); r.have:SetWordWrap(false)

    -- Wanted count, typed in.
    local box = CreateFrame("EditBox", nil, r)
    box:SetSize(44, 18)
    box:SetPoint("RIGHT", -22, 0)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(5)
    box:SetJustifyH("CENTER")
    box:SetFont(FONT_BOLD, 10, "")
    box:SetTextColor(YELLOW[1], YELLOW[2], YELLOW[3])
    local bbg = box:CreateTexture(nil, "BACKGROUND")
    bbg:SetAllPoints(); bbg:SetTexture(WHITE); bbg:SetVertexColor(0, 0, 0, 0.5)
    Edge(box, BRONZE, 0.8)
    local function Commit(self)
        local n = tonumber(self:GetText())
        if r.e and n then
            if n <= 0 then RS.Remove(r.e.id) else r.e.n = n; if Refresh then Refresh() end end
        end
        self:ClearFocus()
    end
    box:SetScript("OnEnterPressed", Commit)
    box:SetScript("OnEditFocusLost", function(self) if r.e then self:SetText(tostring(r.e.n)) end end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    r.box = box

    local x = CreateFrame("Button", nil, r)
    x:SetSize(14, 14); x:SetPoint("RIGHT", 0, 0)
    local xt = x:CreateTexture(nil, "ARTWORK")
    xt:SetAllPoints(); xt:SetTexture(CODEX .. "x"); xt:SetVertexColor(DIM[1], DIM[2], DIM[3])
    x:SetScript("OnEnter", function() xt:SetVertexColor(RED[1], RED[2], RED[3]) end)
    x:SetScript("OnLeave", function() xt:SetVertexColor(DIM[1], DIM[2], DIM[3]) end)
    x:SetScript("OnClick", function() if r.e then RS.Remove(r.e.id) end end)
    r.x = x

    -- Suggestion rows: an "Add" button instead of the count and the cross.
    r.add = Button(r, 60, 18, T("Ajouter", "Add"), function() if r.sug then RS.Add(r.sug.id, r.sug.n) end end)
    r.add:SetPoint("RIGHT", 0, 0)

    r:SetScript("OnEnter", function(self)
        hl:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.16)
        local id = (self.e and self.e.id) or (self.sug and self.sug.id)
        if not id then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:SetHyperlink("item:" .. id) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() hl:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0); GameTooltip:Hide() end)
    r:SetScript("OnReceiveDrag", TakeCursor)
    r:SetScript("OnMouseUp", function() TakeCursor() end)
    return r
end

local function CreatePanel()
    if panel then return panel end
    local p = CreateFrame("Frame", "TomoMod_RestockPanel", MerchantFrame)
    p:SetWidth(PANEL_W)
    p:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, -24)
    p:SetFrameStrata(MerchantFrame:GetFrameStrata())
    p:EnableMouse(true)
    local bg = p:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    local FC = TomoMod_ForeverChrome
    if FC and FC.Fill then FC.Fill(bg, 0.95) else bg:SetTexture(WHITE); bg:SetVertexColor(0.07, 0.056, 0.04, 0.95) end
    Edge(p, BRONZE, 0.95)

    p.title = FS(p, FONT_BOLD, 12, YELLOW)
    p.title:SetPoint("TOPLEFT", 10, -9)
    p.title:SetText(T("Réassort", "Restock"))
    local rule = p:CreateTexture(nil, "ARTWORK")
    rule:SetTexture(CODEX .. "fade_h"); rule:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.8)
    rule:SetHeight(1); rule:SetPoint("TOPLEFT", 8, -28); rule:SetPoint("TOPRIGHT", -8, -28)

    -- Automatic buying, switched from the panel itself.
    p.auto = Button(p, 92, 18, "", function()
        local db = DB()
        if not db then return end
        db.auto = not db.auto
        Refresh()
    end)
    p.auto:SetPoint("TOPRIGHT", -8, -6)
    p.auto:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(T("Achat automatique", "Automatic buying"), YELLOW[1], YELLOW[2], YELLOW[3])
        GameTooltip:AddLine(T("Activé : ce qui manque s'achète dès l'ouverture du marchand. Désactivé : seulement avec le bouton Acheter.",
                              "On: what is missing is bought as soon as the merchant opens. Off: only with the Buy button."), TEXT[1], TEXT[2], TEXT[3], true)
        GameTooltip:Show()
    end)
    p.auto:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local body = CreateFrame("Frame", nil, p)
    body:SetPoint("TOPLEFT", 0, -34)
    body:SetPoint("RIGHT", p, "RIGHT", 0, 0)
    body:SetHeight(ROW_H * MAX_ROWS)
    p.body = body
    p.rows = {}
    for i = 1, MAX_ROWS do p.rows[i] = Row(body, i) end

    p.sugHead = FS(p, FONT_BOLD, 10, GOLD)
    p.hint = FS(p, FONT, 9, DIM)
    p.hint:SetWidth(PANEL_W - 20); p.hint:SetWordWrap(true); p.hint:SetSpacing(2)
    p.cost = FS(p, FONT, 10, TEXT)
    p.buy = Button(p, PANEL_W - 16, 24, T("Acheter ce qui manque", "Buy what is missing"), function() RS.BuyNow(false) end, true)

    -- The whole panel takes a dropped item.
    p:SetScript("OnReceiveDrag", TakeCursor)
    p:SetScript("OnMouseUp", function() TakeCursor() end)
    panel = p
    return p
end

Refresh = function()
    local db = DB()
    if not (panel and panel:IsShown()) then return end
    local offers = MerchantOffers()
    local list = List()
    local sugs = Suggestions(offers)
    panel.auto.text:SetText(db and db.auto and T("Auto : oui", "Auto: on") or T("Auto : non", "Auto: off"))

    local y, idx = 0, 0
    local function Place(r)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 8, -y)
        r:SetPoint("RIGHT", panel.body, "RIGHT", -8, 0)
        y = y + ROW_H
    end
    for _, e in ipairs(list) do
        idx = idx + 1
        local r = panel.rows[idx]
        if not r then break end
        r.e, r.sug = e, nil
        local have = Carried(e.id)
        r.icon:SetTexture(ItemIcon(e.id))
        r.icon:SetDesaturated(not offers[e.id])
        r.name:SetText(ItemName(e.id))
        r.name:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
        local c = have >= (e.n or 0) and GREEN or (offers[e.id] and YELLOW or DIM)
        local where = offers[e.id] and "" or ("  -  " .. T("pas vendu ici", "not sold here"))
        r.have:SetText(string.format(T("%d sur toi", "%d carried"), have) .. where)
        r.have:SetTextColor(c[1], c[2], c[3])
        if not r.box:HasFocus() then r.box:SetText(tostring(e.n or 0)) end
        r.box:Show(); r.x:Show(); r.add:Hide()
        Place(r)
        r:Show()
    end
    -- Suggestions, under their own heading.
    panel.sugHead:ClearAllPoints()
    if #sugs > 0 and idx < MAX_ROWS then
        panel.sugHead:SetPoint("TOPLEFT", panel.body, "TOPLEFT", 10, -y - 4)
        panel.sugHead:SetText(T("Ce marchand vend aussi", "This merchant also sells"))
        panel.sugHead:Show()
        y = y + 20
        for _, sug in ipairs(sugs) do
            idx = idx + 1
            local r = panel.rows[idx]
            if not r then break end
            r.e, r.sug = nil, sug
            r.icon:SetTexture(ItemIcon(sug.id)); r.icon:SetDesaturated(false)
            r.name:SetText(ItemName(sug.id))
            r.name:SetTextColor(DIM[1], DIM[2], DIM[3])
            r.have:SetText(string.format(T("garder %d sur toi", "keep %d on you"), sug.n))
            r.have:SetTextColor(DIM[1], DIM[2], DIM[3])
            r.box:Hide(); r.x:Hide(); r.add:Show()
            Place(r)
            r:Show()
        end
    else
        panel.sugHead:Hide()
    end
    for i = idx + 1, MAX_ROWS do panel.rows[i]:Hide() end
    panel.body:SetHeight(math.max(1, y))

    panel.hint:ClearAllPoints()
    panel.hint:SetPoint("TOPLEFT", panel.body, "BOTTOMLEFT", 10, -6)
    panel.hint:SetText(#list == 0
        and T("Glisse ici un objet de tes sacs ou du marchand : TMF en gardera toujours assez sur toi et rachètera ce qui manque.",
              "Drop an item from your bags or the merchant here: TMF will keep enough of it on you and buy what is missing.")
        or T("Glisse un objet ici pour l'ajouter. Le nombre se tape ; 0 ou la croix le retire.",
             "Drop an item here to add it. Type the number; 0 or the cross removes it."))
    local _, total = Plan(offers)
    panel.cost:ClearAllPoints()
    panel.cost:SetPoint("TOPLEFT", panel.hint, "BOTTOMLEFT", 0, -8)
    if run then
        panel.cost:SetText(T("Achat en cours...", "Buying..."))
    elseif total > 0 then
        panel.cost:SetText(string.format(T("À acheter : %s", "To buy: %s"), Coins(total)))
    else
        panel.cost:SetText(T("Rien ne manque.", "Nothing is missing."))
    end
    panel.buy:ClearAllPoints()
    panel.buy:SetPoint("TOPLEFT", panel.cost, "BOTTOMLEFT", -2, -8)
    panel.buy:SetEnabled(total > 0 and not run)
    local h = 34 + y + 6 + (panel.hint:GetStringHeight() or 24) + 8 + 14 + 8 + 24 + 10
    panel:SetHeight(h)
end

local function ShowPanel()
    local db = DB()
    if not (db and db.enabled and db.panel ~= false and MerchantFrame) then
        if panel then panel:Hide() end
        return
    end
    CreatePanel()
    panel:Show()
    Refresh()
end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
local refreshPending = false
local function SoonRefresh()
    if refreshPending or not (panel and panel:IsShown()) then return end
    refreshPending = true
    C_Timer.After(0.3, function()
        refreshPending = false
        Refresh()
    end)
end

ev:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "MERCHANT_SHOW" then
        ShowPanel()
        local db = DB()
        -- After the grey items are sold and the repairs paid (AutoVendorRepair).
        if db and db.enabled and db.auto then C_Timer.After(0.5, function() RS.BuyNow(true) end) end
    elseif event == "MERCHANT_CLOSED" then
        if run then run.stop = nil; Finish() end
        if panel then panel:Hide() end
    elseif event == "MERCHANT_UPDATE" or event == "BAG_UPDATE_DELAYED" or event == "GET_ITEM_INFO_RECEIVED" then
        SoonRefresh()
    elseif event == "UI_ERROR_MESSAGE" then
        OnError(a2 or a1)
    end
end)

function RS.ApplySettings()
    local db = DB()
    if db and db.enabled then
        for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "UI_ERROR_MESSAGE" }) do
            pcall(ev.RegisterEvent, ev, e)
        end
    else
        ev:UnregisterAllEvents()
    end
    if MerchantFrame and MerchantFrame:IsShown() then ShowPanel() elseif panel then panel:Hide() end
end

function RS.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    RS.ApplySettings()
end

--- /tmf restock: the list in the chat.
function RS.Slash(rest)
    local list = List()
    if rest == "clear" or rest == "vider" then
        for i = #list, 1, -1 do list[i] = nil end
        print(PREFIX .. T("Liste de réassort vidée pour ce personnage.", "Restock list cleared for this character."))
        return
    end
    if #list == 0 then
        print(PREFIX .. T("Liste de réassort vide. Chez un marchand, glisse un objet sur le panneau Réassort.",
            "Restock list is empty. At a merchant, drop an item on the Restock panel."))
        return
    end
    print(PREFIX .. T("Réassort de ce personnage :", "Restock list of this character:"))
    for _, e in ipairs(list) do
        print(string.format("  %s  %d / %d", ItemName(e.id), Carried(e.id), e.n or 0))
    end
end

function RS.Initialize()
    if not DB() then return end
    List()
    RS.ApplySettings()
end
