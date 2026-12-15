-- =====================================================================
-- AuctionScan.lua -- auction house scan and prices in tooltips (1.4.4)
-- =====================================================================
-- A small panel on the right of the auction house: a Scan button, a
-- progress bar and the age of the last scan. One click reads the whole
-- auction house at once; item tooltips then show the lowest buyout per
-- unit, how many were up, and how old the price is.
--
-- Written for TMF (Auctionator is "All Rights Reserved": no code taken).
-- The game facts it relies on, as Forever has them:
--   * the auction house is the modern one (C_AuctionHouse);
--   * C_AuctionHouse.ReplicateItems() asks for every auction at once, at
--     most every 15 minutes; REPLICATE_ITEM_LIST_UPDATE says the list is
--     there; GetNumReplicateItems / GetReplicateItemInfo(i) read it,
--     index from 0: [3] count, [10] buyout, [17] itemID, [18] whether the
--     item's data is loaded. Closing the auction house drops the list.
--   * random-suffix gear ("... of the Bear") shares its itemID: the
--     suffix is told by the item's name against its base name, so each
--     suffix gets its own price ("itemID:suffix").
--
-- Prices live in TomoModForeverAHDB (account wide), one table per auction
-- house: ruleset and faction on Forever (realm names drift), the realm
-- name when the ruleset is unknown.
--   houses[key] = { scan = time, count = n, cooldown = time of the request,
--                   items = { [itemKey] = { m = min copper, a = up, t = time } } }
-- An item missing from a scan keeps its older price, with its older date.
-- =====================================================================

TomoMod_AuctionScan = TomoMod_AuctionScan or {}
local AS = TomoMod_AuctionScan

local FONT = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local FONT_M = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SHINE = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\ActionBars\\shine"
local COOLDOWN = 15 * 60
local BATCH = 400
local IS_FR = GetLocale() == "frFR"

local GOLD = { 1, 0.82, 0.35 }
local BRONZE = { 0.55, 0.42, 0.22 }

local function DB() return TomoModForeverDB and TomoModForeverDB.auctionScan end
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local function Secret(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s == true
end

-- ---------------------------------------------------------------------
-- Store
-- ---------------------------------------------------------------------
local function HouseKey()
    local M = TomoMod_Mail
    local rules
    if M and M.Ruleset then
        local ok, r = pcall(M.Ruleset, M)
        if ok and type(r) == "string" and r ~= "" then rules = r end
    end
    local faction = UnitFactionGroup("player") or "Neutral"
    return (rules or GetRealmName() or "?") .. "-" .. faction
end

local function House(create)
    if type(TomoModForeverAHDB) ~= "table" then
        if not create then return nil end
        TomoModForeverAHDB = {}
    end
    local s = TomoModForeverAHDB
    s.version = 1
    s.houses = type(s.houses) == "table" and s.houses or {}
    local key = HouseKey()
    local h = s.houses[key]
    if type(h) ~= "table" then
        if not create then return nil end
        h = { items = {} }
        s.houses[key] = h
    end
    h.items = type(h.items) == "table" and h.items or {}
    return h
end
AS.House = House

-- ---------------------------------------------------------------------
-- Item keys
-- ---------------------------------------------------------------------
local function LinkID(link)
    if type(link) ~= "string" or Secret(link) then return nil end
    return tonumber(link:match("item:(%d+)"))
end

-- "itemID" or "itemID:suffix" for random-suffix gear; nil when the
-- item's data is not loaded yet.
local function KeyOf(link, itemID)
    itemID = itemID or LinkID(link)
    if not itemID then return nil end
    local _, _, _, equip = C_Item.GetItemInfoInstant(itemID)
    if not equip or equip == "" or equip == "INVTYPE_NON_EQUIP_IGNORE" or not link then
        return tostring(itemID)
    end
    local ok1, name = pcall(C_Item.GetItemNameByID, link)
    local ok2, base = pcall(C_Item.GetItemNameByID, itemID)
    if not (ok1 and ok2) or not name or not base then return nil end
    if name ~= base and name:sub(1, #base) == base then
        local suffix = name:sub(#base + 1):gsub("^%s+", "")
        if suffix ~= "" then return itemID .. ":" .. suffix end
    end
    return tostring(itemID)
end
AS.KeyOf = KeyOf

-- ---------------------------------------------------------------------
-- Scan
-- ---------------------------------------------------------------------
local scan            -- { total, index, pending = {i...}, result, started }
local panel
local OnProgress, OnDone, OnFail

local function Can()
    local h = House(false)
    local last = h and h.cooldown
    if last and time() - last < COOLDOWN then return false, COOLDOWN - (time() - last) end
    return true
end
AS.Can = Can

local function Merge(result, key, count, buyout)
    if not key or not count or count <= 0 or not buyout or buyout <= 0 then return end
    local unit = buyout / count
    local e = result[key]
    if not e then
        result[key] = { m = unit, a = count }
    else
        if unit < e.m then e.m = unit end
        e.a = e.a + count
    end
end

local function Finish()
    local h = House(true)
    local now = time()
    local n = 0
    for key, e in pairs(scan.result) do
        h.items[key] = { m = math.floor(e.m + 0.5), a = e.a, t = now }
        n = n + 1
    end
    h.scan, h.count = now, n
    scan = nil
    if OnDone then OnDone(n) end
end

-- Items whose data was not loaded: asked for, then read again.
local function ReadPending(tries)
    if not scan then return end
    local still = {}
    for _, i in ipairs(scan.pending) do
        local info = { C_AuctionHouse.GetReplicateItemInfo(i) }
        local id = info[17]
        if id then
            local link = C_AuctionHouse.GetReplicateItemLink(i)
            local key = info[18] and KeyOf(link, id) or nil
            if key then Merge(scan.result, key, info[3], info[10])
            elseif tries > 0 then still[#still + 1] = i; C_Item.RequestLoadItemDataByID(id)
            else Merge(scan.result, tostring(id), info[3], info[10]) end
        end
    end
    scan.pending = still
    if #still > 0 and tries > 0 then
        if OnProgress then OnProgress(0.97, #still) end
        C_Timer.After(1.5, function() ReadPending(tries - 1) end)
    else
        Finish()
    end
end

local function ReadBatch()
    if not scan then return end
    local last = math.min(scan.index + BATCH, scan.total) - 1
    for i = scan.index, last do
        local info = { C_AuctionHouse.GetReplicateItemInfo(i) }
        local id = info[17]
        if id and C_Item.DoesItemExistByID(id) then
            if info[18] then
                local key = KeyOf(C_AuctionHouse.GetReplicateItemLink(i), id)
                if key then Merge(scan.result, key, info[3], info[10])
                else scan.pending[#scan.pending + 1] = i end
            else
                scan.pending[#scan.pending + 1] = i
                C_Item.RequestLoadItemDataByID(id)
            end
        end
    end
    scan.index = last + 1
    if OnProgress then OnProgress(0.2 + 0.75 * (scan.index / math.max(1, scan.total))) end
    if scan.index < scan.total then
        C_Timer.After(0, ReadBatch)
    elseif #scan.pending > 0 then
        C_Timer.After(1, function() ReadPending(4) end)
    else
        Finish()
    end
end

local ev = CreateFrame("Frame")
local WAIT_MAX = 120      -- seconds to wait for the list before giving up
local OnTimeout

local function NumReplicate()
    local ok, n = pcall(C_AuctionHouse.GetNumReplicateItems)
    return ok and tonumber(n) or 0
end

-- The list is there: read it (once, from the event or from the poll).
local function BeginRead()
    if not scan or scan.reading then return end
    scan.reading = true
    if scan.ticker then scan.ticker:Cancel(); scan.ticker = nil end
    ev:UnregisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    scan.total = NumReplicate()
    if OnProgress then OnProgress(0.2) end
    ReadBatch()
end

-- REPLICATE_ITEM_LIST_UPDATE does not always come: the list is also
-- watched every second, read once its size holds still, and the wait
-- ends after WAIT_MAX seconds.
local function Poll()
    if not scan or scan.reading then return end
    local n = NumReplicate()
    local waited = GetTime() - scan.started
    if n > 0 and n ~= scan.before and n == scan.lastN then
        BeginRead()
        return
    end
    scan.lastN = n
    if waited > WAIT_MAX then
        if OnTimeout then OnTimeout() end
        return
    end
    -- Creep from 10 % towards 19 % so the wait shows.
    if OnProgress then OnProgress(0.1 + 0.09 * math.min(1, waited / WAIT_MAX)) end
end

-- Everything about the auction house is expert mode only (1.4.4).
local function Expert()
    -- [2.1.0] No more simple / expert mode: the module's own switch in
    -- the module list decides alone.
    return true
end

--- Turned on and the settings in expert mode.
function AS.IsActive()
    local db = DB()
    return (db and db.enabled and Expert()) and true or false
end

--- Starts a full scan (from a click: the request wants a hardware event).
function AS.Start()
    if scan or not AS.IsActive() then return false end
    local ok, wait = Can()
    if not ok then return false, wait end
    if not (C_AuctionHouse and C_AuctionHouse.ReplicateItems) then return false end
    scan = { total = 0, index = 0, pending = {}, result = {}, started = GetTime() }
    -- A list left from an earlier request must not pass for the new one.
    scan.before = NumReplicate()
    House(true).cooldown = time()
    ev:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    C_AuctionHouse.ReplicateItems()
    scan.ticker = C_Timer.NewTicker(1, Poll)
    if OnProgress then OnProgress(0.1) end
    return true
end

local function Stop()
    if not scan then return false end
    if scan.ticker then scan.ticker:Cancel() end
    scan = nil
    ev:UnregisterEvent("REPLICATE_ITEM_LIST_UPDATE")
    return true
end

local function Abort()
    if Stop() and OnFail then OnFail() end
end

OnTimeout = function()
    if not Stop() then return end
    if OnFail then OnFail(true) end
end

function AS.Scanning() return scan ~= nil end

-- ---------------------------------------------------------------------
-- Formatting
-- ---------------------------------------------------------------------
local function Money(c)
    c = math.floor(tonumber(c) or 0)
    if GetCoinTextureString then
        local ok, s = pcall(GetCoinTextureString, c)
        if ok and s then return s end
    end
    return string.format("%dg %ds %dc", math.floor(c / 10000), math.floor(c / 100) % 100, c % 100)
end
AS.Money = Money

local function Ago(t)
    local d = time() - (tonumber(t) or 0)
    if d < 90 then return T("à l'instant", "just now") end
    if d < 3600 then return string.format(T("il y a %d min", "%d min ago"), math.floor(d / 60)) end
    if d < 86400 then
        local h = math.floor(d / 3600)
        local m = math.floor((d % 3600) / 60)
        return m > 0 and string.format(T("il y a %d h %02d", "%d h %02d ago"), h, m) or string.format(T("il y a %d h", "%d h ago"), h)
    end
    return string.format(T("il y a %d j", "%d d ago"), math.floor(d / 86400))
end
AS.Ago = Ago

local function Grouped(n)
    local s = tostring(math.floor(n or 0))
    local sep = IS_FR and " " or ","
    return (s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse():gsub("^" .. sep, ""))
end

-- ---------------------------------------------------------------------
-- Tooltips
-- ---------------------------------------------------------------------
local function AddPrice(tooltip, link, id)
    local db = DB()
    if not (db and db.tooltip ~= false and AS.IsActive()) then return end
    local h = House(false)
    if not h then return end
    local key = KeyOf(link, id)
    local e = key and h.items[key]
    if not e and key and key:find(":") then e = h.items[tostring(id or LinkID(link))] end
    if not e then return end
    local right = "|cffffffff" .. Money(e.m) .. "|r"
    if db.quantity ~= false then right = right .. " |cff9d9d9d(x" .. Grouped(e.a) .. ")|r" end
    tooltip:AddDoubleLine("|cffffd100" .. T("Hôtel des ventes", "Auction house") .. "|r", right)
    if db.age ~= false then
        local old = time() - (e.t or 0) > 2 * 86400
        tooltip:AddLine((old and "|cffff8040" or "|cff9d9d9d") .. Ago(e.t) .. "|r")
    end
    tooltip:Show()
end
AS.AddPrice = AddPrice

local function OnItem(tooltip, data)
    if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
    local link, id
    if tooltip.GetItem then
        local ok, _, l = pcall(tooltip.GetItem, tooltip)
        if ok and type(l) == "string" and not Secret(l) then link = l end
    end
    if type(data) == "table" and type(data.id) == "number" and not Secret(data.id) then id = data.id end
    if link or id then AddPrice(tooltip, link, id) end
end

local hooked = false
local function HookTooltips()
    if hooked then return end
    hooked = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
    end
end

-- ---------------------------------------------------------------------
-- Panel on the right of the auction house
-- ---------------------------------------------------------------------
local function Status()
    if not panel then return end
    local h = House(false)
    if scan then
        panel.status:SetText(T("Scan en cours...", "Scanning..."))
    elseif h and h.scan then
        panel.status:SetText(string.format(T("Dernier scan : %s", "Last scan: %s"), Ago(h.scan)))
    else
        panel.status:SetText(T("Aucun scan pour l'instant", "No scan yet"))
    end
    panel.count:SetText(h and h.count and string.format(T("%s objets en mémoire", "%s items known"), Grouped(h.count)) or "")
    local ok, wait = Can()
    if scan then
        panel.button:Disable()
        panel.button.label:SetText(T("Scan...", "Scanning..."))
        panel.wait:SetText("")
    elseif ok then
        panel.button:Enable()
        panel.button.label:SetText(T("Scanner", "Scan"))
        panel.wait:SetText("")
    else
        panel.button:Disable()
        panel.button.label:SetText(T("Scanner", "Scan"))
        panel.wait:SetText(string.format(T("Prochain scan dans %d:%02d", "Next scan in %d:%02d"), math.floor(wait / 60), wait % 60))
    end
end

local function SetProgress(p, animate)
    if not panel then return end
    panel.target = math.max(0, math.min(1, p))
    if not animate then panel.shown = panel.target end
end

local function BuildPanel()
    if panel then return end
    local host = AuctionHouseFrame
    if not host then return end
    panel = CreateFrame("Frame", "TomoMod_AuctionScanPanel", host, "BackdropTemplate")
    panel:SetSize(210, 156)
    panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 6, -24)
    panel:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    panel:SetBackdropColor(0.05, 0.04, 0.03, 0.95)
    panel:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], 1)

    -- Gold line on top, a slight warm gradient behind.
    local top = panel:CreateTexture(nil, "ARTWORK")
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(2)
    top:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
    local warm = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
    warm:SetPoint("TOPLEFT", 1, -1)
    warm:SetPoint("BOTTOMRIGHT", -1, 1)
    warm:SetTexture(WHITE)
    if warm.SetGradient and CreateColor then
        warm:SetGradient("VERTICAL", CreateColor(0.05, 0.04, 0.03, 0), CreateColor(0.35, 0.25, 0.1, 0.25))
    else
        warm:SetVertexColor(0.2, 0.15, 0.08, 0.15)
    end

    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("TOPLEFT", 10, -10)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = panel:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT, 13, "")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    title:SetText(T("Scanner TMF", "TMF scanner"))

    -- Scan button.
    local b = CreateFrame("Button", nil, panel, "BackdropTemplate")
    b:SetSize(190, 30)
    b:SetPoint("TOP", 0, -42)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b:SetBackdropColor(0.18, 0.13, 0.07, 1)
    b:SetBackdropBorderColor(GOLD[1] * 0.8, GOLD[2] * 0.8, GOLD[3] * 0.8, 1)
    b.label = b:CreateFontString(nil, "OVERLAY")
    b.label:SetFont(FONT, 13, "")
    b.label:SetPoint("CENTER")
    b.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.12)
    b:SetScript("OnDisable", function(s) s:SetAlpha(0.5) end)
    b:SetScript("OnEnable", function(s) s:SetAlpha(1) end)
    b:SetScript("OnClick", function()
        local ok = AS.Start()
        if ok then SetProgress(0.1, true) end
        Status()
    end)
    b:SetScript("OnEnter", function(s)
        GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
        GameTooltip:SetText(T("Scanner tout l'hôtel des ventes", "Scan the whole auction house"), 1, 0.82, 0)
        GameTooltip:AddLine(T("Une fois toutes les 15 minutes. Garde l'hôtel des ventes ouvert jusqu'à la fin.",
            "Once every 15 minutes. Keep the auction house open until it ends."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.button = b

    -- Progress bar with a shine sweeping across while it runs.
    local bar = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    bar:SetSize(190, 14)
    bar:SetPoint("TOP", b, "BOTTOM", 0, -10)
    bar:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    bar:SetBackdropColor(0, 0, 0, 0.7)
    bar:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], 1)
    bar:SetClipsChildren(true)
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    fill:SetTexture(WHITE)
    if fill.SetGradient and CreateColor then
        fill:SetGradient("HORIZONTAL", CreateColor(0.7, 0.45, 0.12, 1), CreateColor(1, 0.82, 0.35, 1))
    else
        fill:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    end
    fill:SetWidth(0.01)
    local shine = bar:CreateTexture(nil, "OVERLAY")
    shine:SetTexture(SHINE)
    shine:SetBlendMode("ADD")
    shine:SetSize(40, 14)
    shine:SetPoint("LEFT", bar, "LEFT", -40, 0)
    shine:SetAlpha(0)
    local ag = shine:CreateAnimationGroup()
    local mv = ag:CreateAnimation("Translation")
    mv:SetOffset(230, 0)
    mv:SetDuration(1.1)
    mv:SetSmoothing("IN_OUT")
    ag:SetLooping("REPEAT")
    local pct = bar:CreateFontString(nil, "OVERLAY")
    pct:SetFont(FONT_M, 9, "OUTLINE")
    pct:SetPoint("CENTER")
    pct:SetTextColor(1, 1, 1)
    panel.fill, panel.shine, panel.shineAnim, panel.pct, panel.barW = fill, shine, ag, pct, 188

    panel.status = panel:CreateFontString(nil, "OVERLAY")
    panel.status:SetFont(FONT_M, 11, "")
    panel.status:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -9)
    panel.status:SetTextColor(0.95, 0.92, 0.86)
    panel.count = panel:CreateFontString(nil, "OVERLAY")
    panel.count:SetFont(FONT_M, 10, "")
    panel.count:SetPoint("TOPLEFT", panel.status, "BOTTOMLEFT", 0, -3)
    panel.count:SetTextColor(0.62, 0.6, 0.55)
    panel.wait = panel:CreateFontString(nil, "OVERLAY")
    panel.wait:SetFont(FONT_M, 10, "")
    panel.wait:SetPoint("TOPLEFT", panel.count, "BOTTOMLEFT", 0, -3)
    panel.wait:SetTextColor(1, 0.6, 0.3)

    -- Slides in from the left when the auction house opens.
    local intro = panel:CreateAnimationGroup()
    local a1 = intro:CreateAnimation("Alpha")
    a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.25)
    local a2 = intro:CreateAnimation("Translation")
    a2:SetOffset(14, 0); a2:SetDuration(0.25); a2:SetSmoothing("OUT")
    panel.intro = intro

    panel.shown, panel.target = 0, 0
    local acc = 0
    panel:SetScript("OnUpdate", function(self, dt)
        -- The fill eases towards its target.
        if self.shown ~= self.target then
            local d = self.target - self.shown
            self.shown = math.abs(d) < 0.002 and self.target or self.shown + d * math.min(1, dt * 8)
        end
        self.fill:SetWidth(math.max(0.01, self.barW * self.shown))
        self.pct:SetText(self.shown > 0 and self.shown < 1 and (math.floor(self.shown * 100) .. " %") or "")
        acc = acc + dt
        if acc > 1 then acc = 0; Status() end
    end)
end

local function ShowPanel()
    local db = DB()
    if not (db and db.panel ~= false and AS.IsActive()) then return end
    BuildPanel()
    if not panel then return end
    panel:Show()
    panel.intro:Stop()
    panel.intro:Play()
    if not scan then
        local h = House(false)
        SetProgress(h and h.scan and 1 or 0)
    end
    Status()
end

OnProgress = function(p)
    if not panel then return end
    SetProgress(p, true)
    if not panel.shineAnim:IsPlaying() then panel.shine:SetAlpha(0.8); panel.shineAnim:Play() end
    Status()
end

OnDone = function(n)
    if panel then
        SetProgress(1, true)
        panel.shineAnim:Stop()
        panel.shine:SetAlpha(0)
        Status()
    end
    print("|cffffd100TomoModForever|r " .. string.format(T("Scan terminé : %s objets.", "Scan done: %s items."), Grouped(n)))
end

OnFail = function(timeout)
    if panel then
        panel.shineAnim:Stop()
        panel.shine:SetAlpha(0)
        local h = House(false)
        SetProgress(h and h.scan and 1 or 0)
        Status()
    end
    if timeout then
        print("|cffffd100TomoModForever|r " .. T(
            "Scan interrompu : le serveur n'a pas envoyé la liste (un scan complet a sans doute déjà été demandé il y a moins de 15 minutes, par TMF ou un autre addon). Réessaie à la fin du délai.",
            "Scan stopped: the server did not send the list (a full scan was likely already asked for less than 15 minutes ago, by TMF or another addon). Try again once the wait is over."))
    else
        print("|cffffd100TomoModForever|r " .. T("Scan interrompu : l'hôtel des ventes a été fermé.", "Scan stopped: the auction house was closed."))
    end
end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
ev:SetScript("OnEvent", function(_, event)
    if event == "REPLICATE_ITEM_LIST_UPDATE" then
        BeginRead()
    elseif event == "AUCTION_HOUSE_SHOW" then
        C_Timer.After(0, ShowPanel)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        Abort()
        if panel then panel:Hide() end
    end
end)

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function AS.ApplySettings()
    local db = DB()
    if not db then return end
    if AS.IsActive() then
        ev:RegisterEvent("AUCTION_HOUSE_SHOW")
        ev:RegisterEvent("AUCTION_HOUSE_CLOSED")
        HookTooltips()
    else
        Abort()
        ev:UnregisterEvent("AUCTION_HOUSE_SHOW")
        ev:UnregisterEvent("AUCTION_HOUSE_CLOSED")
    end
    if panel then
        local open = AuctionHouseFrame and AuctionHouseFrame:IsShown()
        panel:SetShown(AS.IsActive() and db.panel ~= false and open or false)
    end
    local SH = TomoMod_AuctionShop
    if SH and SH.ApplySettings then SH.ApplySettings() end
    local SE = TomoMod_AuctionSell
    if SE and SE.ApplySettings then SE.ApplySettings() end
end

function AS.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    AS.ApplySettings()
end

--- Forget the prices of the current auction house.
function AS.Forget()
    if type(TomoModForeverAHDB) == "table" and type(TomoModForeverAHDB.houses) == "table" then
        TomoModForeverAHDB.houses[HouseKey()] = nil
    end
    if panel then SetProgress(0); Status() end
end

function AS.Initialize()
    AS.ApplySettings()
end

-- Test hook.
AS._Scan = function() return scan end
