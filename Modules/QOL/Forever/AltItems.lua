-- =====================================================================
-- AltItems.lua -- which of your characters own an item, and how many
-- =====================================================================
-- Ported from TomoSync (TomoSuite), rewritten for WoW Forever:
--   * each character records what it carries in its bags (keyring
--     included), its bank, its equipped gear and its mailbox;
--   * item tooltips list the characters owning the item, with the count
--     and where it is, then a total;
--   * /tmfalts lists the characters, /tmfalts <text> finds an item.
--
-- What is NOT taken from TomoSync: the retail Warband bank (account
-- bank). Forever has none, and nothing here ever asks for the account
-- bank type: only the character's own bank is read.
--
-- Characters are keyed by their FULL name ("Abla Stone"): on Forever the
-- first name alone is shared by alts and the realm text drifts, so the
-- ruleset (PvE, PvP, RP, RPPvP, Hardcore) is kept with each character
-- instead of the realm. Items do not cross rulesets, the tooltip shows
-- the characters of the current ruleset only, unless told otherwise.
--
-- Storage: TomoModForeverAltsDB, account wide, outside the profiles.
--   chars[fullName] = { class, level, faction, rules, seen, money,
--                       items = { [itemID] = { b, k, e, m } } }
--   b bags, k bank, e equipped, m mailbox
-- Settings: TomoModForeverDB.altItems (profile).
--
-- Counts the game hands out as secret values are never summed nor saved.
-- =====================================================================

TomoMod_AltItems = TomoMod_AltItems or {}
local AI = TomoMod_AltItems
local L  = TomoMod_L

local PREFIX = "|cffffd100TomoModForever|r "
local SLOTS = { "b", "k", "e", "m" }

local function DB() return TomoModForeverDB and TomoModForeverDB.altItems end
local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end
local function Loc(key, fallback)
    local v = L and rawget(L, key)
    if v == nil and L then v = L[key] end
    if type(v) ~= "string" or v == key then return fallback end
    return v
end

-- ---------------------------------------------------------------------
-- Store
-- ---------------------------------------------------------------------
local function Store()
    if type(TomoModForeverAltsDB) ~= "table" then TomoModForeverAltsDB = {} end
    local s = TomoModForeverAltsDB
    if type(s.chars) ~= "table" then s.chars = {} end
    s.version = 1
    return s
end

local function Mail() return TomoMod_Mail end

-- Full name of the character being played ("Abla Stone" on Forever).
local function PlayerKey()
    local M = Mail()
    if M and M.PlayerName then
        local ok, n = pcall(M.PlayerName, M)
        if ok and type(n) == "string" and n ~= "" then return n end
    end
    local n, surname = UnitName("player")
    if type(n) ~= "string" or n == "" or Secret(n) then return nil end
    if type(surname) == "string" and surname ~= "" and not Secret(surname) then n = n .. " " .. surname end
    return n
end

local function Rules()
    local M = Mail()
    if M and M.Ruleset then
        local ok, r = pcall(M.Ruleset, M)
        if ok and type(r) == "string" then return r end
    end
    return ""
end

local me                 -- the record of the character being played
local meKey

local function Me()
    if me then return me end
    -- Not before login: the surname may still be missing.
    if not (IsLoggedIn and IsLoggedIn()) then return nil end
    local key = PlayerKey()
    if not key then return nil end
    local M = Mail()
    if M and M.TwoPartNames and M.NameSeparator then
        local ok, two = pcall(M.TwoPartNames, M)
        if ok and two and not key:find(M:NameSeparator(), 1, true) then return nil end
    end
    local chars = Store().chars
    local rec = chars[key]
    if type(rec) ~= "table" then rec = {}; chars[key] = rec end
    if type(rec.items) ~= "table" then rec.items = {} end
    local _, class = UnitClass("player")
    rec.class   = class or rec.class
    rec.level   = UnitLevel("player") or rec.level
    rec.faction = UnitFactionGroup("player") or rec.faction
    local r = Rules()
    if r ~= "" then rec.rules = r end
    rec.seen = time()
    me, meKey = rec, key
    return rec
end

-- ---------------------------------------------------------------------
-- Scanning
-- ---------------------------------------------------------------------
local function NumSlots(bag)
    local f = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
    if not f then return 0 end
    local ok, n = pcall(f, bag)
    if ok and type(n) == "number" and not Secret(n) then return n end
    return 0
end

local function LinkID(link)
    if type(link) ~= "string" or Secret(link) then return nil end
    return tonumber(link:match("item:(%-?%d+)"))
end

-- (id, count) of a container slot, nil when empty or unreadable.
local function SlotItem(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if not ok or type(info) ~= "table" then return nil end
        local id, count = info.itemID, info.stackCount
        if id and count and not Secret(id) and not Secret(count) and id ~= 0 and count > 0 then return id, count end
        return nil
    end
    if GetContainerItemInfo and GetContainerItemLink then
        local ok, _, count = pcall(GetContainerItemInfo, bag, slot)
        if not ok or type(count) ~= "number" or Secret(count) or count <= 0 then return nil end
        local okL, link = pcall(GetContainerItemLink, bag, slot)
        local id = okL and LinkID(link)
        if id then return id, count end
    end
    return nil
end

local function Reset(items, k)
    for _, d in pairs(items) do if type(d) == "table" then d[k] = nil end end
end

local function Add(items, k, id, n)
    local d = items[id]
    if not d then d = {}; items[id] = d end
    d[k] = (d[k] or 0) + n
end

local function Prune(items)
    for id, d in pairs(items) do
        if type(d) ~= "table" or not (d.b or d.k or d.e or d.m) then items[id] = nil end
    end
end

local function ReadBags(list, items, k)
    for _, bag in ipairs(list) do
        for slot = 1, NumSlots(bag) do
            local id, n = SlotItem(bag, slot)
            if id then Add(items, k, id, n) end
        end
    end
end

local function CarriedBags()
    local list = { 0 }
    local last = NUM_BAG_SLOTS or 4
    for i = 1, last do list[#list + 1] = i end
    local E = Enum and Enum.BagIndex
    if E and E.ReagentBag and E.ReagentBag > last then list[#list + 1] = E.ReagentBag end
    local key = (E and E.Keyring) or KEYRING_CONTAINER
    if type(key) == "number" then list[#list + 1] = key end
    return list
end

-- The character's own bank only. The account bank (Warband) of the
-- retail client is never read, whatever the client offers.
local function BankBags()
    local E = Enum and Enum.BagIndex
    if E and E.CharacterBankTab_1 then
        local list
        if C_Bank and C_Bank.FetchPurchasedBankTabIDs and Enum.BankType and Enum.BankType.Character then
            local ok, ids = pcall(C_Bank.FetchPurchasedBankTabIDs, Enum.BankType.Character)
            if ok and type(ids) == "table" then list = ids end
        end
        if not list or #list == 0 then
            list = {}
            for i = 1, 6 do
                local v = E["CharacterBankTab_" .. i]
                if v then list[#list + 1] = v end
            end
        end
        return list
    end
    local list = { (E and E.Bank) or BANK_CONTAINER or -1 }
    local first = (NUM_BAG_SLOTS or 4) + 1
    for i = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do list[#list + 1] = i end
    local reagent = (E and E.Reagentbank) or REAGENTBANK_CONTAINER
    if type(reagent) == "number" then list[#list + 1] = reagent end
    return list
end

local function Changed()
    if AI.onChange then pcall(AI.onChange) end
end

function AI.ScanBags()
    local rec = Me()
    if not rec then return end
    Reset(rec.items, "b")
    ReadBags(CarriedBags(), rec.items, "b")
    Prune(rec.items)
    Changed()
end

local atBank = false
function AI.ScanBank()
    local rec = Me()
    if not (rec and atBank) then return end
    Reset(rec.items, "k")
    ReadBags(BankBags(), rec.items, "k")
    rec.bankSeen = time()
    Prune(rec.items)
    Changed()
end

function AI.ScanEquipped()
    local rec = Me()
    if not rec then return end
    Reset(rec.items, "e")
    for slot = 0, 19 do
        local id = LinkID(GetInventoryItemLink("player", slot))
        if id then
            local n = GetInventoryItemCount and GetInventoryItemCount("player", slot)
            if type(n) ~= "number" or Secret(n) or n < 1 then n = 1 end
            -- Ammo and thrown stacks count as one equipped piece.
            Add(rec.items, "e", id, (slot == 0) and n or 1)
        end
    end
    Prune(rec.items)
    Changed()
end

function AI.ScanMoney()
    local rec = Me()
    if not rec then return end
    local m = GetMoney and GetMoney()
    if type(m) == "number" and not Secret(m) then rec.money = m end
end

-- Inbox: only read while the mailbox is open, the list is then complete.
function AI.ScanMail()
    local rec = Me()
    if not rec or not GetInboxNumItems then return end
    Reset(rec.items, "m")
    local max = ATTACHMENTS_MAX_RECEIVE or 12
    local ok, num = pcall(GetInboxNumItems)
    if ok and type(num) == "number" then
        for i = 1, num do
            for a = 1, max do
                local okI, _, _, _, count = pcall(GetInboxItem, i, a)
                if okI and type(count) == "number" and not Secret(count) and count > 0 then
                    local okL, link = pcall(GetInboxItemLink, i, a)
                    local id = okL and LinkID(link)
                    if id then Add(rec.items, "m", id, count) end
                end
            end
        end
    end
    rec.mailSeen = time()
    Prune(rec.items)
    Changed()
end

-- Items mailed to one of your characters are put in its mailbox at
-- once, so the count stays right until that character opens it.
local pendingSend
local function OnSendMail(recipient)
    pendingSend = nil
    if type(recipient) ~= "string" or recipient == "" or not GetSendMailItem then return end
    local chars = Store().chars
    local key = recipient:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%-[^%-]*$", "")
    local target = chars[key]
    if not target then
        local low = key:lower()
        for k, v in pairs(chars) do
            if k:lower() == low then target = v break end
        end
    end
    if not target or target == me then return end
    local list = {}
    for a = 1, (ATTACHMENTS_MAX_SEND or 12) do
        local ok, _, id, _, count = pcall(GetSendMailItem, a)
        if ok and type(count) == "number" and not Secret(count) and count > 0 then
            if type(id) ~= "number" then id = LinkID(GetSendMailItemLink and GetSendMailItemLink(a)) end
            if id then list[#list + 1] = { id, count } end
        end
    end
    if #list > 0 then pendingSend = { target = target, list = list } end
end

local function OnMailSent()
    local p = pendingSend
    pendingSend = nil
    if not p then return end
    if type(p.target.items) ~= "table" then p.target.items = {} end
    for _, e in ipairs(p.list) do Add(p.target.items, "m", e[1], e[2]) end
    Changed()
end

-- ---------------------------------------------------------------------
-- Queries
-- ---------------------------------------------------------------------
local function ClassHex(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c and c.colorStr then return c.colorStr end
    if c then return string.format("ff%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5)) end
    return "ffffffff"
end
AI.ClassHex = ClassHex

local function Visible(key, rec)
    local db = DB() or {}
    if rec == me or key == meKey then return db.current ~= false end
    if db.sameRules ~= false then
        local mine = (me and me.rules) or Rules()
        if mine ~= "" and rec.rules and rec.rules ~= "" and rec.rules ~= mine then return false end
    end
    return true
end

-- { { key, rec, b, k, e, m, n }, ... } sorted by count, then name.
function AI.Owners(id)
    local out = {}
    if type(id) ~= "number" then return out end
    local db = DB() or {}
    Me()
    for key, rec in pairs(Store().chars) do
        local d = type(rec) == "table" and type(rec.items) == "table" and rec.items[id]
        if d and Visible(key, rec) then
            local b = db.bags ~= false and d.b or 0
            local k = db.bank ~= false and d.k or 0
            local e = db.equip ~= false and d.e or 0
            local m = db.mail ~= false and d.m or 0
            local n = b + k + e + m
            if n > 0 then out[#out + 1] = { key = key, rec = rec, b = b, k = k, e = e, m = m, n = n } end
        end
    end
    table.sort(out, function(a, z)
        if a.n ~= z.n then return a.n > z.n end
        return a.key < z.key
    end)
    return out
end

local function Detail(o)
    local parts = {}
    if o.b > 0 then parts[#parts + 1] = Loc("ai_bags", "Bags") .. " " .. o.b end
    if o.k > 0 then parts[#parts + 1] = Loc("ai_bank", "Bank") .. " " .. o.k end
    if o.e > 0 then parts[#parts + 1] = Loc("ai_equip", "Equipped") .. " " .. o.e end
    if o.m > 0 then parts[#parts + 1] = Loc("ai_mail", "Mail") .. " " .. o.m end
    return table.concat(parts, ", ")
end
AI.Detail = Detail

-- ---------------------------------------------------------------------
-- Tooltips
-- ---------------------------------------------------------------------
local function AddToTooltip(tooltip, id)
    local db = DB()
    if not (db and db.enabled) or not id then return end
    local owners = AI.Owners(id)
    if #owners == 0 then return end
    -- A lone line for the character itself says nothing the bags do not.
    if #owners == 1 and owners[1].rec == me and db.aloneToo ~= true then return end
    tooltip:AddLine(" ")
    local total = 0
    local shown = 0
    local max = tonumber(db.maxLines) or 8
    for _, o in ipairs(owners) do
        total = total + o.n
        shown = shown + 1
        if shown <= max then
            tooltip:AddDoubleLine("|c" .. ClassHex(o.rec.class) .. o.key .. "|r",
                "|cffffffff" .. o.n .. "|r |cff9d9d9d(" .. Detail(o) .. ")|r")
        end
    end
    if shown > max then
        tooltip:AddLine("|cff9d9d9d" .. string.format(Loc("ai_more", "%d more characters"), shown - max) .. "|r")
    end
    if #owners > 1 and db.total ~= false then
        tooltip:AddDoubleLine("|cffffd100" .. Loc("ai_total", "Total") .. "|r", "|cffffd100" .. total .. "|r")
    end
    tooltip:Show()
end

local function TooltipItemID(tooltip, data)
    if type(data) == "table" and type(data.id) == "number" and not Secret(data.id) then return data.id end
    if tooltip.GetItem then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok then return LinkID(link) end
    end
    return nil
end

local function OnItem(tooltip, data)
    if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
    if not (DB() and DB().enabled) then return end
    AddToTooltip(tooltip, TooltipItemID(tooltip, data))
end
AI.AddToTooltip = AddToTooltip

local hooked = false
local function HookTooltips()
    if hooked then return end
    hooked = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
        return
    end
    for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
        local tt = _G[name]
        if tt and tt.HookScript and tt.HasScript and tt:HasScript("OnTooltipSetItem") then
            tt:HookScript("OnTooltipSetItem", function(self) OnItem(self) end)
        end
    end
end

-- ---------------------------------------------------------------------
-- Characters (options page, slash)
-- ---------------------------------------------------------------------
-- { { key, rec, current }, ... } sorted by ruleset then name.
function AI.Characters()
    Me()
    local out = {}
    for key, rec in pairs(Store().chars) do
        if type(rec) == "table" then out[#out + 1] = { key = key, rec = rec, current = (rec == me) } end
    end
    table.sort(out, function(a, z)
        local ra, rz = a.rec.rules or "", z.rec.rules or ""
        if ra ~= rz then return ra < rz end
        return a.key < z.key
    end)
    return out
end

function AI.Forget(key)
    if not key or key == meKey then return false end
    local chars = Store().chars
    if not chars[key] then return false end
    chars[key] = nil
    -- [1.4.5] its bestiary goes with it (Bestiary.lua)
    if type(TomoModForeverAltsDB.bestiary) == "table" then TomoModForeverAltsDB.bestiary[key] = nil end
    Changed()
    return true
end

--- [1.4.5] Key of the character being played ("Abla Stone"), once it is
--- complete (after login), and its ruleset. Used by Bestiary.lua.
function AI.MeKey()
    Me()
    return meKey, (me and me.rules) or Rules()
end

function AI.Money(copper)
    copper = tonumber(copper) or 0
    if GetCoinTextureString then
        local ok, s = pcall(GetCoinTextureString, copper)
        if ok and s then return s end
    end
    return string.format("%dg %ds %dc", math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

local function ItemName(id)
    if C_Item and C_Item.GetItemNameByID then
        local ok, n = pcall(C_Item.GetItemNameByID, id)
        if ok and type(n) == "string" then return n end
    end
    local n = GetItemInfo and GetItemInfo(id)
    return type(n) == "string" and n or nil
end

-- Items whose name contains text, over every character shown in the
-- tooltip. { { id, name, total, owners }, ... }, at most limit.
function AI.Find(text, limit)
    local out = {}
    text = type(text) == "string" and text:lower() or ""
    if text == "" then return out end
    local seen = {}
    for _, rec in pairs(Store().chars) do
        for id in pairs(type(rec) == "table" and type(rec.items) == "table" and rec.items or {}) do
            if not seen[id] then
                seen[id] = true
                local name = ItemName(id)
                if name and name:lower():find(text, 1, true) then
                    local owners = AI.Owners(id)
                    if #owners > 0 then
                        local total = 0
                        for _, o in ipairs(owners) do total = total + o.n end
                        out[#out + 1] = { id = id, name = name, total = total, owners = owners }
                    end
                end
            end
        end
    end
    table.sort(out, function(a, z) return a.name < z.name end)
    while limit and #out > limit do out[#out] = nil end
    return out
end

function AI.PrintFind(text)
    local found = AI.Find(text, 12)
    if #found == 0 then
        print(PREFIX .. string.format(Loc("ai_none", "No character holds an item named \"%s\"."), text))
        return
    end
    for _, f in ipairs(found) do
        -- Not "GetItemInfo and GetItemInfo(id)": "and" keeps only the first
        -- return value, so the link (second) would always be nil.
        local link = GetItemInfo and select(2, GetItemInfo(f.id))
        local who = {}
        for _, o in ipairs(f.owners) do who[#who + 1] = "|c" .. ClassHex(o.rec.class) .. o.key .. "|r " .. o.n end
        print(PREFIX .. (link or f.name) .. " x" .. f.total .. " : " .. table.concat(who, ", "))
    end
end

local function PrintCharacters()
    local total = 0
    for _, c in ipairs(AI.Characters()) do
        local r = c.rec
        local n = 0
        for _ in pairs(r.items or {}) do n = n + 1 end
        total = total + (tonumber(r.money) or 0)
        print(PREFIX .. "|c" .. ClassHex(r.class) .. c.key .. "|r " .. (r.level or "?") .. "  " .. (r.rules or "")
            .. "  " .. AI.Money(r.money) .. "  |cff9d9d9d" .. n .. "|r")
    end
    print(PREFIX .. Loc("ai_total", "Total") .. " " .. AI.Money(total))
end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
local frame = CreateFrame("Frame")
local bagTimer, bankTimer

local function Later(which)
    if which == "bank" then
        if bankTimer then return end
        bankTimer = true
        C_Timer.After(0.4, function() bankTimer = nil; AI.ScanBank() end)
    else
        if bagTimer then return end
        bagTimer = true
        C_Timer.After(0.5, function() bagTimer = nil; AI.ScanBags() end)
    end
end

local EVENTS = {
    "BAG_UPDATE", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_MONEY", "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_CLOSED", "MAIL_SEND_SUCCESS",
    "PLAYER_LEVEL_UP",
}

local atMail = false
frame:SetScript("OnEvent", function(_, event, arg1)
    if not (DB() and DB().enabled) then return end
    if event == "BAG_UPDATE" then
        local bag = tonumber(arg1)
        if atBank and bag and (bag < 0 or bag > (NUM_BAG_SLOTS or 4)) and bag ~= KEYRING_CONTAINER then Later("bank")
        else Later("bags") end
    elseif event == "BAG_UPDATE_DELAYED" then
        Later("bags")
        if atBank then Later("bank") end
    elseif event == "BANKFRAME_OPENED" then
        atBank = true
        Later("bank")
        C_Timer.After(1.2, AI.ScanBank)
    elseif event == "BANKFRAME_CLOSED" then
        atBank = false
    elseif event == "PLAYERBANKSLOTS_CHANGED" or event == "PLAYERBANKBAGSLOTS_CHANGED" then
        Later("bank")
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        AI.ScanEquipped()
    elseif event == "PLAYER_MONEY" then
        AI.ScanMoney()
    elseif event == "PLAYER_LEVEL_UP" then
        local rec = Me()
        if rec and tonumber(arg1) then rec.level = tonumber(arg1) end
    elseif event == "MAIL_SHOW" then
        atMail = true
    elseif event == "MAIL_INBOX_UPDATE" then
        if atMail then AI.ScanMail() end
    elseif event == "MAIL_CLOSED" then
        atMail = false
    elseif event == "MAIL_SEND_SUCCESS" then
        OnMailSent()
    end
end)

local function Register(on)
    for _, e in ipairs(EVENTS) do
        if on then pcall(frame.RegisterEvent, frame, e) else frame:UnregisterEvent(e) end
    end
end

local function FullScan()
    if not (DB() and DB().enabled) then return end
    AI.ScanBags()
    AI.ScanEquipped()
    AI.ScanMoney()
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function AI.ApplySettings() end

function AI.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    Register(db.enabled)
    if db.enabled then
        HookTooltips()
        FullScan()
    end
end

local sendHooked = false
function AI.Initialize()
    local db = DB()
    if not db then return end
    Store()
    if not sendHooked and type(SendMail) == "function" then
        sendHooked = true
        hooksecurefunc("SendMail", OnSendMail)
    end
    SLASH_TMFALTS1 = "/tmfalts"
    SlashCmdList.TMFALTS = function(msg)
        msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if msg == "" then PrintCharacters() else AI.PrintFind(msg) end
    end
    if not db.enabled then return end
    Register(true)
    HookTooltips()
    if IsLoggedIn and IsLoggedIn() then C_Timer.After(1, FullScan)
    else
        local w = CreateFrame("Frame")
        w:RegisterEvent("PLAYER_ENTERING_WORLD")
        w:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            C_Timer.After(1, FullScan)
        end)
    end
end
