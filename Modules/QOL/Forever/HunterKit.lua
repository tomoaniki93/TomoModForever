-- =====================================================================
-- HunterKit.lua -- ammunition and pet feeding for hunters (1.4.3)
-- =====================================================================
-- Two small buttons side by side, movable with the other TMF elements:
--
--   Ammunition  the icon of the ammo in the ammo slot (or of the thrown
--               weapon) and how many are left, short: "1,2K" for 1 200.
--               Red under ammoLow, orange under twice that. Hovering it
--               out of combat gives the exact count.
--   Feed        shown when the pet is not happy (out of combat, Feed Pet
--               cannot be cast in a fight). It shows the food it will give
--               and a click feeds it: a secure macro "cast Feed Pet, use
--               that food". While the pet eats it shows the seconds left.
--               When the pet stops being happy, a warning once.
--
-- Which food. The pet's diet comes from C_PetInfo.GetPetFoodTypes (the
-- old global is gone on Forever), the diet of an item from a small table
-- of common foods below (vendor food of every level, usual raw meat and
-- fish), and from what the pet did: a food it refused ("doesn't like
-- that food") is never offered again for that diet, one it ate is
-- remembered (TomoModForeverCharDB.petFood). Other food and drink in the
-- bags is tried last, so the list grows on its own. Food 30 levels or
-- more below the pet is never offered (it will not eat it); food within
-- 10 levels comes first, the lowest level and the smallest stack first.
--
-- Facts on the Forever API (C_PetInfo.*) confirmed by Blackthornes Pets;
-- no code taken from it (all rights reserved).
-- =====================================================================

TomoMod_HunterKit = TomoMod_HunterKit or {}
local HK = TomoMod_HunterKit

local FONT = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local FEED_PET = 6991
local FEED_EFFECT_TIME = 20
local SIZE = 36
local IS_FR = GetLocale() == "frFR"

local function DB() return TomoModForeverDB and TomoModForeverDB.hunterKit end

_G.BINDING_HEADER_TOMOMODFOREVER = "TomoMod Forever"
_G["BINDING_NAME_CLICK TomoMod_HunterFeed:LeftButton"] = IS_FR and "Nourrir le familier" or "Feed your pet"
local function T(fr, en)
    if TomoMod_GUIT then return TomoMod_GUIT(fr, en) end
    return IS_FR and fr or en
end
local function Secret(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s == true
end
local function Plain(v) if v ~= nil and not Secret(v) then return v end return nil end

local function IsHunter() return select(2, UnitClass("player")) == "HUNTER" end

-- ---------------------------------------------------------------------
-- Count text
-- ---------------------------------------------------------------------
local function Short(n)
    n = tonumber(n) or 0
    if n >= 10000 then return string.format("%dK", math.floor(n / 1000)) end
    if n >= 1000 then
        local s = string.format("%.1fK", math.floor(n / 100) / 10)
        s = s:gsub("%.0K", "K")
        if IS_FR then s = s:gsub("%.", ",") end
        return s
    end
    return tostring(n)
end
HK.Short = Short

local function Grouped(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local sep = IS_FR and " " or ","
    local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep):reverse()
    return (out:gsub("^" .. (sep == "," and "," or " "), ""))
end

-- ---------------------------------------------------------------------
-- Ammunition
-- ---------------------------------------------------------------------
local AMMO_SLOT, RANGED_SLOT = 0, 18
local THROWN = 16

-- itemID, count, texture of what the ranged weapon shoots; nil, 0 when
-- the slot is empty but a bow, gun or crossbow is worn.
local function Ammo()
    local id = Plain(GetInventoryItemID("player", AMMO_SLOT))
    if id then
        local n = Plain(GetInventoryItemCount("player", AMMO_SLOT)) or 0
        return id, n, GetInventoryItemTexture("player", AMMO_SLOT)
    end
    local ranged = Plain(GetInventoryItemID("player", RANGED_SLOT))
    if not ranged then return nil end
    local _, _, _, _, _, classID, subID = C_Item.GetItemInfoInstant(ranged)
    if classID == 2 and subID == THROWN then
        local n = Plain(GetInventoryItemCount("player", RANGED_SLOT)) or 1
        return ranged, n, GetInventoryItemTexture("player", RANGED_SLOT)
    end
    if classID == 2 and (subID == 2 or subID == 3 or subID == 18) then
        return false, 0, nil            -- a shooter with nothing to shoot
    end
    return nil
end
HK.Ammo = Ammo

-- ---------------------------------------------------------------------
-- Pet and diet
-- ---------------------------------------------------------------------
-- Diet names as the client gives them, in the six languages TMF speaks.
local DIET_WORDS = {
    meat   = { "meat", "viande", "fleisch", "carne" },
    fish   = { "fish", "poisson", "fisch", "pescado", "pesce", "peixe" },
    bread  = { "bread", "pain", "brot", "pan", "pane", "pão" },
    cheese = { "cheese", "fromage", "käse", "queso", "formaggio", "queijo" },
    fruit  = { "fruit", "obst", "fruta", "frutta" },
    fungus = { "fungus", "champignon", "champignons", "pilz", "pilze", "hongo", "hongos", "funghi", "fungo", "fungos" },
}

-- Common foods by diet (vendor food of every level, usual raw and cooked
-- meat and fish). Anything else is learnt from the pet.
local FOODS = {
    bread  = { 4540, 4541, 4542, 4544, 4601, 8950 },
    cheese = { 2070, 414, 422, 1707, 3927, 8932 },
    fruit  = { 4536, 4537, 4538, 4539, 4602, 8953 },
    fungus = { 4604, 4605, 4606, 4607, 4608, 8948 },
    meat   = { 117, 2287, 3770, 3771, 4599, 8952, 769, 2672, 2673, 3173, 3730, 3731, 3712, 12037,
               12184, 12203, 12204, 12205, 12208, 3667, 1015, 2924, 2679, 2680, 2681, 724, 3220,
               2888, 3662, 12209, 13851, 12210, 12213 },
    fish   = { 787, 4592, 4593, 4594, 21552, 8957, 6887, 6291, 6303, 6289, 6308, 6317, 6361, 6362,
               8365, 13754, 13758, 13759, 13760, 13889, 4603, 21071, 21153, 13927, 13930 },
}
local dietOf = {}
for diet, ids in pairs(FOODS) do for _, id in ipairs(ids) do dietOf[id] = diet end end

local function CharDB()
    if type(TomoModForeverCharDB) ~= "table" then TomoModForeverCharDB = {} end
    local t = TomoModForeverCharDB.petFood
    if type(t) ~= "table" then t = { ate = {}, refused = {} }; TomoModForeverCharDB.petFood = t end
    t.ate = type(t.ate) == "table" and t.ate or {}
    t.refused = type(t.refused) == "table" and t.refused or {}
    return t
end

local function HasPet()
    local ok, v = pcall(UnitExists, "pet")
    if not (ok and v and not Secret(v)) then return false end
    local okD, dead = pcall(UnitIsDead, "pet")
    return not (okD and dead and not Secret(dead))
end

--- happiness 1 unhappy, 2 content, 3 happy; nil when unknown.
local function Happiness()
    local fn = (C_PetInfo and C_PetInfo.GetPetHappiness) or GetPetHappiness
    if type(fn) ~= "function" then return nil end
    local ok, h = pcall(fn)
    h = ok and Plain(h)
    if type(h) == "number" and h >= 1 and h <= 3 then return h end
end
HK.Happiness = Happiness

-- diets the pet eats { meat = true, ... }, and a key naming that set.
local function Diet()
    local list
    if C_PetInfo and type(C_PetInfo.GetPetFoodTypes) == "function" then
        local ok, t = pcall(C_PetInfo.GetPetFoodTypes)
        if ok and type(t) == "table" and not Secret(t) then list = t end
    end
    if not list and type(GetPetFoodTypes) == "function" then
        local ok, t = pcall(function() return { GetPetFoodTypes() } end)
        if ok then list = t end
    end
    local set, names = {}, {}
    for _, name in ipairs(list or {}) do
        if type(name) == "string" and not Secret(name) then
            names[#names + 1] = name
            local low = name:lower()
            for diet, words in pairs(DIET_WORDS) do
                for _, w in ipairs(words) do if low == w then set[diet] = true end end
            end
        end
    end
    table.sort(names)
    return set, table.concat(names, ","), names
end

local function Bags()
    local list = { 0, 1, 2, 3, 4 }
    local E = Enum and Enum.BagIndex
    if E and E.ReagentBag and E.ReagentBag > 4 and E.ReagentBag < 6 then list[#list + 1] = E.ReagentBag end
    return list
end

local function ItemLevel(id)
    local _, _, _, level = C_Item.GetItemInfo(id)
    if type(level) == "number" and level > 0 then return level end
    local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, id)
    return ok and tonumber(l) or nil
end

-- Edible as far as the client says: food and drink, or trade-goods meat.
local function MaybeFood(id)
    local _, _, _, _, _, classID, subID = C_Item.GetItemInfoInstant(id)
    return (classID == 0 and subID == 5) or (classID == 7 and subID == 8)
end

--- The food to give: { id, bag, slot, count, level, known } or nil.
function HK.PickFood()
    if not HasPet() then return nil end
    local diet, key = Diet()
    local mem = CharDB()
    local refused = mem.refused[key] or {}
    local ate = mem.ate[key] or {}
    local petLevel = Plain(UnitLevel("pet")) or 1
    local hasDiet = next(diet) ~= nil
    local best, bestScore
    for _, bag in ipairs(Bags()) do
        local n = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, n do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and Plain(info.itemID)
            if id and not refused[id] then
                local d = dietOf[id]
                local known = ate[id] or (d and (not hasDiet or diet[d]))
                local unknown = not known and not d and MaybeFood(id)
                if known or unknown then
                    local level = ItemLevel(id) or petLevel
                    local below = petLevel - level
                    if below < 30 then
                        -- known first, then full effect, low level, small stack
                        local score = (known and 0 or 100000) + (below >= 10 and 10000 or 0)
                            + level * 10 + math.min(9, (info.stackCount or 1) / 5)
                        if not bestScore or score < bestScore then
                            best = { id = id, bag = bag, slot = slot, count = info.stackCount or 1,
                                     level = level, known = known and true or false, below = below }
                            bestScore = score
                        end
                    end
                end
            end
        end
    end
    if best then
        local total = 0
        for _, bag in ipairs(Bags()) do
            for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and Plain(info.itemID) == best.id then total = total + (info.stackCount or 0) end
            end
        end
        best.total = total
    end
    return best
end

-- ---------------------------------------------------------------------
-- Frames
-- ---------------------------------------------------------------------
local holder, ammoBtn, feedHolder, feedBtn
local eatingUntil, lastFed = 0, nil
local lastHappy

local function Style(f)
    f:SetSize(SIZE, SIZE)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0, 0, 0, 0.85)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", 1, -1)
    f.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.border = f:CreateTexture(nil, "OVERLAY", nil, 1)
    f.border:SetPoint("TOPLEFT", -1, 1)
    f.border:SetPoint("BOTTOMRIGHT", 1, -1)
    f.border:SetColorTexture(0.78, 0.6, 0.3, 0.9)
    f.border:SetDrawLayer("BACKGROUND", -1)
    f.count = f:CreateFontString(nil, "OVERLAY")
    f.count:SetFont(FONT, 12, "OUTLINE")
    f.count:SetPoint("BOTTOMRIGHT", -1, 2)
end

local function Tip(owner, fill)
    owner:SetScript("OnEnter", function(self)
        if InCombatLockdown() then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        fill(self)
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function SavePosition()
    local db = DB()
    if not (db and holder) then return end
    local point, _, rel, x, y = holder:GetPoint(1)
    db.position = { point = point, relativePoint = rel, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

local function Place()
    if InCombatLockdown() then return end
    local db = DB()
    local p = db and db.position or {}
    holder:ClearAllPoints()
    holder:SetPoint(p.point or "CENTER", UIParent, p.relativePoint or "CENTER", p.x or 260, p.y or -170)
    holder:SetScale(db and db.scale or 1)
end

local unlocked = false

local function Build()
    if holder then return end
    holder = CreateFrame("Frame", "TomoMod_HunterKitFrame", UIParent)   -- not the module's own global name
    holder:SetSize(SIZE * 2 + 6, SIZE)
    holder:SetMovable(true)
    holder:SetClampedToScreen(true)
    holder:RegisterForDrag("LeftButton")
    holder:SetScript("OnDragStart", function(self) if unlocked then self:StartMoving() end end)
    holder:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)
    holder.mover = holder:CreateTexture(nil, "OVERLAY")
    holder.mover:SetAllPoints()
    holder.mover:SetColorTexture(0.78, 0.6, 0.3, 0.25)
    holder.mover:Hide()
    Place()

    ammoBtn = CreateFrame("Frame", nil, holder)
    Style(ammoBtn)
    ammoBtn:SetPoint("LEFT", holder, "LEFT")
    ammoBtn:EnableMouse(true)
    Tip(ammoBtn, function()
        local id, n = Ammo()
        if id then
            local name, link = C_Item.GetItemInfo(id)
            GameTooltip:SetText(link or name or T("Munitions", "Ammunition"))
            GameTooltip:AddLine(string.format(T("Il t'en reste %s.", "%s left."), Grouped(n)), 1, 1, 1)
        else
            GameTooltip:SetText(T("Munitions", "Ammunition"))
            GameTooltip:AddLine(T("Plus aucune munition équipée.", "No ammunition equipped."), 1, 0.3, 0.25)
        end
    end)

    -- Feed: a secure macro button in a plain holder. The button hides
    -- itself in combat (state driver); the holder is shown or hidden out
    -- of combat only.
    feedHolder = CreateFrame("Frame", nil, holder)
    feedHolder:SetSize(SIZE, SIZE)
    -- Anchored to the holder, never to the ammo button: a frame a secure
    -- button hangs on becomes protected, and the ammo button must stay
    -- free to show and hide in combat.
    feedHolder:SetPoint("RIGHT", holder, "RIGHT")
    feedBtn = CreateFrame("Button", "TomoMod_HunterFeed", feedHolder, "SecureActionButtonTemplate")
    feedBtn:SetAllPoints(feedHolder)
    feedBtn:RegisterForClicks("AnyUp", "AnyDown")
    feedBtn:SetAttribute("useOnKeyDown", false)
    feedBtn:SetAttribute("type", "macro")
    Style(feedBtn)
    feedBtn.glow = feedBtn:CreateTexture(nil, "OVERLAY", nil, 2)
    feedBtn.glow:SetPoint("TOPLEFT", -4, 4)
    feedBtn.glow:SetPoint("BOTTOMRIGHT", 4, -4)
    feedBtn.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    feedBtn.glow:SetBlendMode("ADD")
    feedBtn.glow:SetVertexColor(1, 0.75, 0.2)
    feedBtn.timer = feedBtn:CreateFontString(nil, "OVERLAY")
    feedBtn.timer:SetFont(FONT, 14, "OUTLINE")
    feedBtn.timer:SetPoint("CENTER")
    feedBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    RegisterStateDriver(feedBtn, "visibility", "[combat] hide; show")
    Tip(feedBtn, function(self)
        local f = self.food
        local h = Happiness()
        local mood = h and (_G["PET_HAPPINESS" .. h] or tostring(h)) or T("Humeur inconnue", "Mood unknown")
        GameTooltip:SetText(T("Nourrir le familier", "Feed your pet"), 1, 0.82, 0)
        GameTooltip:AddLine(mood, 1, 1, 1)
        if f then
            local name = C_Item.GetItemNameByID(f.id) or ("item " .. f.id)
            GameTooltip:AddLine(string.format(T("Donne : %s (%d en tout)", "Gives: %s (%d in all)"), name, f.total or f.count), 0.9, 0.9, 0.9)
            if f.below >= 10 then
                GameTooltip:AddLine(T("Nourriture de trop bas niveau : effet réduit.", "Food of too low a level: less effect."), 1, 0.6, 0.2)
            end
            if not f.known then
                GameTooltip:AddLine(T("Pas encore essayé : s'il le refuse, TMF s'en souviendra.", "Not tried yet: if it refuses, TMF will remember."), 0.6, 0.6, 0.6, true)
            end
        else
            GameTooltip:AddLine(T("Rien dans tes sacs qu'il mange.", "Nothing in your bags it eats."), 1, 0.3, 0.25)
        end
    end)
    feedBtn:HookScript("PreClick", function(self)
        if self.food then lastFed = { id = self.food.id, at = GetTime() } end
    end)
end

-- ---------------------------------------------------------------------
-- Updates
-- ---------------------------------------------------------------------
local function FeedName()
    local ok, n = pcall(C_Spell.GetSpellName, FEED_PET)
    return ok and type(n) == "string" and n or "Feed Pet"
end

local function UpdateAmmo()
    local db = DB()
    local show = db.ammo ~= false and (IsHunter() or db.ammoAllClasses)
    local id, n, tex = Ammo()
    if not show or id == nil then ammoBtn:Hide() return end
    ammoBtn:Show()
    if tex then ammoBtn.icon:SetTexture(tex); ammoBtn.icon:SetDesaturated(false)
    else ammoBtn.icon:SetTexture("Interface\\Icons\\INV_Ammo_Arrow_02"); ammoBtn.icon:SetDesaturated(true) end
    ammoBtn.count:SetText(Short(n))
    local low = tonumber(db.ammoLow) or 200
    if n < low then ammoBtn.count:SetTextColor(1, 0.25, 0.2)
    elseif n < low * 2 then ammoBtn.count:SetTextColor(1, 0.6, 0.15)
    else ammoBtn.count:SetTextColor(1, 1, 1) end
end

local function Warn()
    local db = DB()
    if db.feedWarn == false then return end
    local msg = T("Ton familier n'est plus heureux : nourris-le.", "Your pet is no longer happy: feed it.")
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, msg, { r = 1, g = 0.75, b = 0.2 })
    else
        print("|cffffd100TomoModForever|r " .. msg)
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING, "Master") end
end

local function UpdateFeed()
    local db = DB()
    if InCombatLockdown() then return end
    local active = db.feed ~= false and IsHunter() and HasPet()
    local h = active and Happiness() or nil
    -- Warn once when the pet stops being happy.
    if active and h and h < 3 and lastHappy == 3 then Warn() end
    if h then lastHappy = h end
    local eating = GetTime() < eatingUntil
    local need = active and (eating or h == nil or h < 3 or unlocked)
    if not need then
        feedBtn.food = nil
        feedBtn:SetAttribute("macrotext", nil)
        feedHolder:Hide()
        return
    end
    feedHolder:Show()
    local food = not eating and HK.PickFood() or nil
    feedBtn.food = food
    if food then
        feedBtn.icon:SetTexture(C_Item.GetItemIconByID(food.id))
        feedBtn.icon:SetDesaturated(false)
        feedBtn.count:SetText(Short(food.total or food.count))
        feedBtn:SetAttribute("macrotext", "/stopmacro [nopet][@pet,dead]\n/cast " .. FeedName() .. "\n/use " .. food.bag .. " " .. food.slot)
    else
        local ok, icon = pcall(C_Spell.GetSpellTexture, FEED_PET)
        feedBtn.icon:SetTexture(ok and icon or "Interface\\Icons\\Ability_Hunter_BeastTraining")
        feedBtn.icon:SetDesaturated(true)
        feedBtn.count:SetText("")
        feedBtn:SetAttribute("macrotext", nil)
    end
    if eating then
        feedBtn.timer:SetText(math.ceil(eatingUntil - GetTime()))
        feedBtn.glow:Hide()
    else
        feedBtn.timer:SetText("")
        feedBtn.glow:SetShown(food ~= nil and h ~= 3)
        feedBtn.glow:SetAlpha(h == 1 and 1 or 0.6)
    end
end

local function Update()
    if not holder then return end
    local db = DB()
    -- The holder parents a secure button: shown or hidden out of combat only.
    if not (db and db.enabled) then
        if not InCombatLockdown() then holder:Hide() end
        return
    end
    if not InCombatLockdown() and not holder:IsShown() then holder:Show() end
    UpdateAmmo()
    UpdateFeed()
end
HK.Update = Update

-- ---------------------------------------------------------------------
-- What the pet did with the food
-- ---------------------------------------------------------------------
local REFUSED = {}
local function RefusedMessages()
    if next(REFUSED) then return REFUSED end
    for _, k in ipairs({ "SPELL_FAILED_WRONG_PET_FOOD", "ERR_PET_FOOD_WRONG", "SPELL_FAILED_FOOD_LOWLEVEL" }) do
        local s = _G[k]
        if type(s) == "string" then REFUSED[s] = k end
    end
    return REFUSED
end

local function OnError(msg)
    if not (lastFed and GetTime() - lastFed.at < 3) or type(msg) ~= "string" or Secret(msg) then return end
    local kind = RefusedMessages()[msg]
    if not kind then return end
    local _, key = Diet()
    local mem = CharDB()
    if kind == "SPELL_FAILED_FOOD_LOWLEVEL" then
        -- Too low for this pet: not a matter of diet, skipped until the bags change.
        mem.refused[key] = mem.refused[key] or {}
    else
        mem.refused[key] = mem.refused[key] or {}
        mem.refused[key][lastFed.id] = true
        if mem.ate[key] then mem.ate[key][lastFed.id] = nil end
    end
    lastFed = nil
    C_Timer.After(0.2, Update)
end

local function OnFed()
    eatingUntil = GetTime() + FEED_EFFECT_TIME
    if lastFed and GetTime() - lastFed.at < 3 then
        local _, key = Diet()
        local mem = CharDB()
        mem.ate[key] = mem.ate[key] or {}
        mem.ate[key][lastFed.id] = true
    end
    lastFed = nil
    Update()
end

-- ---------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
local pending = false
local function Soon()
    if pending then return end
    pending = true
    C_Timer.After(0.3, function() pending = false; Update() end)
end

ev:SetScript("OnEvent", function(_, event, a1, a2, a3)
    if event == "UI_ERROR_MESSAGE" then
        OnError(type(a2) == "string" and a2 or a1)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if Plain(a3) == FEED_PET then OnFed() end
    elseif event == "UNIT_SPELLCAST_INTERRUPTED" and a1 == "pet" then
        eatingUntil = 0
        Soon()
    else
        Soon()
    end
end)

local EVENTS = { "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PET_UI_UPDATE", "PLAYER_REGEN_ENABLED",
                 "UI_ERROR_MESSAGE", "PLAYER_ENTERING_WORLD", "UNIT_PET" }

local ticker
local function Start()
    Build()
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    pcall(ev.RegisterUnitEvent, ev, "UNIT_INVENTORY_CHANGED", "player")
    pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")
    pcall(ev.RegisterUnitEvent, ev, "UNIT_HAPPINESS", "pet")
    pcall(ev.RegisterUnitEvent, ev, "UNIT_LEVEL", "pet")
    -- Happiness has no event on some clients, and the eating countdown.
    if not ticker then ticker = C_Timer.NewTicker(1, function()
        if GetTime() < eatingUntil + 1 or math.floor(GetTime()) % 5 == 0 then Update() end
    end) end
    Update()
end

local function Stop()
    ev:UnregisterAllEvents()
    if ticker then ticker:Cancel(); ticker = nil end
    if holder then
        if InCombatLockdown() then
            holder:SetAlpha(0)
        else
            holder:Hide()
        end
    end
end

-- ---------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------
function HK.ApplySettings()
    local db = DB()
    if not db then return end
    if db.enabled then
        Start()
        if holder then holder:SetAlpha(1); Place() end
    else
        Stop()
    end
end

function HK.SetEnabled(v)
    local db = DB()
    if not db then return end
    db.enabled = v and true or false
    HK.ApplySettings()
end

function HK.SetLocked(locked)
    if InCombatLockdown() then return end
    if not holder then Build() end
    unlocked = not locked
    holder:EnableMouse(unlocked)
    holder.mover:SetShown(unlocked)
    if unlocked then ammoBtn:Show() end
    Update()
end

--- Forget the foods learnt (eaten / refused) for this character.
function HK.ForgetFoods()
    if type(TomoModForeverCharDB) == "table" then TomoModForeverCharDB.petFood = nil end
    Update()
end

function HK.Initialize()
    local db = DB()
    if not db then return end
    SLASH_TMFFEED1 = "/tmffeed"
    SlashCmdList.TMFFEED = function()
        local _, key, names = Diet()
        local f = HK.PickFood()
        local P = "|cffffd100TomoModForever|r "
        print(P .. T("Régime : ", "Diet: ") .. (#names > 0 and table.concat(names, ", ") or "?")
            .. "  " .. T("humeur : ", "mood: ") .. tostring(Happiness() or "?"))
        print(P .. T("Nourriture choisie : ", "Food picked: ") .. (f and ((C_Item.GetItemNameByID(f.id) or f.id) .. " x" .. (f.total or f.count)) or "-"))
        local mem = CharDB()
        local n = 0
        for _ in pairs(mem.refused[key] or {}) do n = n + 1 end
        print(P .. string.format(T("%d aliment(s) refusé(s) retenu(s) pour ce régime.", "%d refused food(s) remembered for this diet."), n))
    end
    if TomoMod_Movers and TomoMod_Movers.RegisterEntry then
        TomoMod_Movers.RegisterEntry({
            id       = "hunterKit",   -- 2.0 edit mode: native element of the same id
            label    = T("Munitions et repas du familier", "Ammo and pet food"),
            unlock   = function() HK.SetLocked(false) end,
            lock     = function() HK.SetLocked(true) end,
            isActive = function() local d = DB(); return d and d.enabled and IsHunter() end,
        })
    end
    if db.enabled and (IsHunter() or db.ammoAllClasses) then Start() end
end
