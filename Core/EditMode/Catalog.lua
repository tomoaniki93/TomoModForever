-- =====================================================================
-- Core/EditMode/Catalog.lua -- every movable element of TomoModForever
-- ---------------------------------------------------------------------
-- An element is data. The fields the edit mode reads:
--
--   key      unique id                     label   text or function
--   group    family (frames, group, combat, interface, adventure, misc)
--   order    sort order inside the family  config  settings page key
--   frame    global name or function returning the frame to follow
--   active   function: the element exists and is turned on
--   store    dotted path (or function) of the saved position
--   kind     "layout"  LayoutEngine v2 record  { v, point, anchor, x, y, refW, refH }
--            "point"   1.x record              { point, relativePoint, x, y }
--            "custom"  the element brings place / applyTo / snapshot...
--   default  defaults path (when it differs from store) or function
--   apply    re-places the real frame from the store (undo, reset)
--   applyTo  places a given frame (real or stand-in) from the store
--   place    (l, b, anchor, target) writes the store from a mover rect
--   persist  (frame, anchor) module-owned save after the frame was moved
--   rect     mover rect when it is not the frame's (a group, the chat)
--   size     stand-in size when the module has not built the frame yet
--   preview  (on) shows the element while editing
--   scale    { get, set, min, max, step }  mouse wheel scaling
--   live     false: the frame jumps on drop instead of following
--
-- Shared previews (several elements behind one switch) are registered
-- with EM.RegisterPreview. Module entries of the 1.x Movers API that an
-- element replaces are claimed, so they are not unlocked a second time.
-- =====================================================================

local TMF = _G.TomoModForever
local T = TMF.T
local EM = TMF.EditMode
local Compat = EM.Compat

local floor, min, max = math.floor, math.min, math.max

local function Get(path) return TMF.Get(path) end
local function On(path)
    local v = TMF.Get(path)
    return v ~= nil and v ~= false
end
local function Has(name) return _G[name] ~= nil end
local function PlayerClass()
    local _, c = UnitClass("player")
    return c
end

-- Mouse-wheel scale bound to a "scale" setting and an apply function.
local function ScaleSetting(path, applyGlobal, applyFn, lo, hi)
    return {
        min = lo or 0.5, max = hi or 2, step = 0.05,
        get = function() return tonumber(TMF.Get(path)) or 1 end,
        set = function(v)
            TMF.Set(path, v)
            local m = _G[applyGlobal]
            if m and m[applyFn] then m[applyFn]() end
        end,
    }
end

-- =====================================================================
-- UNIT FRAMES
-- =====================================================================
local function UFActive(unit)
    return function()
        local uf = Get("unitFrames")
        if type(uf) ~= "table" or not uf.enabled then return false end
        local s = uf[unit]
        if type(s) ~= "table" or not s.enabled then return false end
        local f = _G["TomoMod_UF_" .. unit]
        return f ~= nil and not f._animHidden
    end
end

EM.Register({
    key = "uf_player", group = "frames", order = 10, config = "uf_player",
    label = T("Joueur", "Player"),
    frame = "TomoMod_UF_player", store = "unitFrames.player.position", kind = "layout",
    active = UFActive("player"),
})
EM.Register({
    key = "uf_target", group = "frames", order = 20, config = "uf_target",
    label = T("Cible", "Target"),
    frame = "TomoMod_UF_target", store = "unitFrames.target.position", kind = "layout",
    active = UFActive("target"),
})
EM.Register({
    key = "uf_focus", group = "frames", order = 40, config = "uf_focus",
    label = T("Focalisation", "Focus"),
    frame = "TomoMod_UF_focus", store = "unitFrames.focus.position", kind = "layout",
    active = UFActive("focus"),
})

-- Target of target and pet can be tied to another frame (anchorTo): they
-- then keep an offset from it, and the module computes that offset.
local function TiedUnit(unit, order, label)
    local def
    def = {
        key = "uf_" .. unit, group = "frames", order = order, config = "uf_" .. unit,
        label = label,
        frame = "TomoMod_UF_" .. unit, store = "unitFrames." .. unit .. ".position", kind = "point",
        active = UFActive(unit),
        persist = function(frame, anchor)
            local s = Get("unitFrames." .. unit)
            if s and s.anchorTo and _G["TomoMod_UF_" .. s.anchorTo] and frame._tmfSave then
                frame._tmfSave()
            else
                EM.Persist(def, frame, anchor)
            end
        end,
        applyTo = function(frame)
            local s = Get("unitFrames." .. unit)
            local pos = s and s.position
            if type(pos) ~= "table" then return end
            local parent = s.anchorTo and _G["TomoMod_UF_" .. s.anchorTo]
            frame:ClearAllPoints()
            if parent then
                frame:SetPoint(pos.point or "TOPLEFT", parent, pos.relativePoint or "TOPRIGHT", pos.x or 8, pos.y or 0)
            else
                frame:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or pos.point or "CENTER", pos.x or 0, pos.y or 0)
            end
        end,
    }
    EM.Register(def)
end
TiedUnit("targettarget", 30, T("Cible de la cible", "Target of target"))
TiedUnit("pet", 50, T("Familier", "Pet"))

-- Boss frames: boss 2 to 5 hang under boss 1, the mover covers them all.
EM.Register({
    key = "uf_boss", group = "frames", order = 60, config = "uf_boss",
    label = T("Boss", "Bosses"),
    frame = "TomoMod_Boss_1", store = "unitFrames.bossFrames.position", kind = "point",
    active = function()
        return Get("unitFrames.enabled") and Get("unitFrames.bossFrames.enabled") ~= false and Has("TomoMod_Boss_1")
    end,
    rect = function()
        local l, b, r, t
        for i = 1, 5 do
            local f = _G["TomoMod_Boss_" .. i]
            if f and (i == 1 or f:IsShown()) then
                local fl, fb, fw, fh = EM.FrameRect(f)
                if fl then
                    l = l and min(l, fl) or fl
                    b = b and min(b, fb) or fb
                    r = r and max(r, fl + fw) or (fl + fw)
                    t = t and max(t, fb + fh) or (fb + fh)
                end
            end
        end
        if l then return l, b, r - l, t - b end
    end,
})

-- Unlocking the unit frames shows target, focus, pet and the bosses even
-- without a unit, which is what placing them needs.
EM.RegisterPreview("unitframes", function() return Get("unitFrames.enabled") end, function(on)
    local UF = _G.TomoMod_UnitFrames
    if not (UF and UF.ToggleLock and UF.IsLocked) then return end
    if on == UF.IsLocked() then UF.ToggleLock(true) end
end)

-- Auras drawn around the unit frames. Their place is kept relative to the
-- frame they belong to (AstralForge element records).
local function AuraElement(unit, field, elementID, order, label)
    local function Container()
        local f = _G["TomoMod_UF_" .. unit]
        return f and f[field]
    end
    EM.Register({
        key = "uf_" .. unit .. "_" .. elementID, group = "frames", order = order, config = "uf_" .. unit,
        label = label,
        frame = Container, kind = "custom",
        store = "unitFrames." .. unit .. ".elements." .. elementID,
        active = function()
            if not UFActive(unit)() then return false end
            local c = Container()
            return c ~= nil and c:IsShown()
        end,
        persist = function(container)
            local parent = _G["TomoMod_UF_" .. unit]
            local settings = Get("unitFrames." .. unit)
            local UFE = _G.TomoMod_UFElements
            if UFE and UFE.SaveContainerDrag then
                UFE.SaveContainerDrag(container, parent, elementID, settings)
            end
        end,
        apply = function()
            local c = Container()
            local parent = _G["TomoMod_UF_" .. unit]
            local rec = Get("unitFrames." .. unit .. ".elements." .. elementID)
            if not (c and parent and type(rec) == "table" and rec.point) then return end
            local R = _G.TomoMod_Forge and _G.TomoMod_Forge.Registry
            local UFE = _G.TomoMod_UFElements
            local target = (R and R.ResolveTarget and UFE and R.ResolveTarget(UFE.DOMAIN, rec.relTo, parent)) or parent
            c:ClearAllPoints()
            c:SetPoint(rec.point, target, rec.relPoint or rec.point, rec.x or 0, rec.y or 0)
        end,
        reset = function()
            local settings = Get("unitFrames." .. unit)
            local R = _G.TomoMod_Forge and _G.TomoMod_Forge.Registry
            local UFE = _G.TomoMod_UFElements
            if settings and settings.elements and R and R.Default and UFE then
                settings.elements[elementID] = R.Default(UFE.DOMAIN, elementID)
            end
        end,
    })
end
AuraElement("player", "auraContainer", "auras", 15, T("Auras du joueur", "Player auras"))
AuraElement("target", "auraContainer", "auras", 25, T("Auras de la cible", "Target auras"))
AuraElement("target", "enemyBuffContainer", "enemyBuffs", 26, T("Buffs ennemis", "Enemy buffs"))
AuraElement("focus", "auraContainer", "auras", 45, T("Auras de la focalisation", "Focus auras"))

-- Shaman totem bar.
EM.Register({
    key = "uf_totems", group = "frames", order = 70, config = "uf_player",
    label = T("Totems", "Totems"),
    frame = "TomoMod_TotemBarFrame", store = "unitFrames.totems.position", kind = "point",
    size = function() return 4 * 32, 32 end,
    active = function()
        return PlayerClass() == "SHAMAN" and Get("unitFrames.enabled") and Get("unitFrames.totems.enabled") ~= false
            and Has("TomoMod_TotemBarFrame")
    end,
    preview = Compat.Preview("totemBar"),
})
Compat.Claim("totemBar")

-- =====================================================================
-- PARTY & RAID
-- =====================================================================
EM.Register({
    key = "party", group = "group", order = 10, config = "party",
    label = T("Groupe", "Party"),
    frame = "TomoMod_PartyAnchor", store = "partyFrames.position", kind = "point",
    active = function() return On("partyFrames.enabled") and Has("TomoMod_PartyAnchor") end,
})

EM.Register({
    key = "raid", group = "group", order = 20, config = "raid",
    label = T("Raid", "Raid"),
    frame = "TomoMod_RaidAnchor", store = "raidFrames.position", kind = "layout",
    active = function() return On("raidFrames.enabled") and Has("TomoMod_RaidAnchor") end,
    preview = function(on)
        local RF = _G.TomoMod_RaidFrames
        if not RF then return end
        if on then
            if not IsInRaid() and RF.ShowPreview then RF.ShowPreview(20) end
        elseif RF._previewActive and RF.HidePreview and not IsInRaid() then
            RF.HidePreview()
        end
    end,
})
Compat.Claim("raid")

EM.Register({
    key = "battleRez", group = "group", order = 30, config = "raid",
    label = T("Résurrections de combat", "Battle res"),
    frame = "TomoMod_BattleRezCounter", store = "battleRez.position", kind = "layout",
    size = function() return 120, 34 end,
    active = function() return On("battleRez.enabled") and Has("TomoMod_BattleRezCounter") end,
    preview = Compat.Preview("battleRez"),
})
Compat.Claim("battleRez")

-- =====================================================================
-- COMBAT
-- =====================================================================
local CASTBARS = {
    { unit = "player", order = 10, label = T("Incantation joueur", "Player castbar") },
    { unit = "target", order = 20, label = T("Incantation cible", "Target castbar") },
    { unit = "focus",  order = 30, label = T("Incantation focalisation", "Focus castbar") },
    { unit = "pet",    order = 40, label = T("Incantation familier", "Pet castbar") },
}
for _, cb in ipairs(CASTBARS) do
    local unit = cb.unit
    EM.Register({
        key = "castbar_" .. unit, group = "combat", order = cb.order, config = "castbar",
        label = cb.label,
        frame = "TomoMod_Castbar_" .. unit, store = "castbars." .. unit .. ".position", kind = "layout",
        size = function() return tonumber(Get("castbars." .. unit .. ".width")) or 240, tonumber(Get("castbars." .. unit .. ".height")) or 20 end,
        active = function()
            if not On("castbars.enabled") then return false end
            local s = Get("castbars." .. unit)
            if type(s) ~= "table" or s.enabled == false then return false end
            -- Bars tied under their unit frame follow it and are set in the
            -- castbar settings (offset), not moved on their own.
            if unit ~= "player" and s.anchorToUnitFrame ~= false then return false end
            local AH = _G.TomoMod_AnimHUD
            if AH and AH.HidesCastbar and AH.HidesCastbar(unit) then return false end
            return Has("TomoMod_Castbar_" .. unit)
        end,
    })
end

EM.RegisterPreview("castbars", function() return On("castbars.enabled") end, function(on)
    local CB = _G.TomoMod_Castbar
    if CB and CB.SetPreview then CB.SetPreview(on) end
end)

EM.Register({
    key = "resources", group = "combat", order = 50, config = "resources",
    label = T("Ressources", "Resources"),
    frame = "TomoMod_ResourceBars_Container", store = "resourceBars.position", kind = "layout",
    active = function()
        local RB = _G.TomoMod_ResourceBars
        if RB and RB.StandsDown and RB.StandsDown() then return false end   -- in the Animation halo
        return On("resourceBars.enabled") and Has("TomoMod_ResourceBars_Container")
    end,
    scale = ScaleSetting("resourceBars.scale", "TomoMod_ResourceBars", "ApplySettings", 0.5, 2),
})

-- Cooldown manager: the four Blizzard viewers in TMF holders. Positions
-- are centre offsets from the middle of the screen.
local CDM = {
    { key = "essential", order = 60, label = T("Recharges essentielles", "Essential cooldowns") },
    { key = "utility",   order = 61, label = T("Recharges utilitaires", "Utility cooldowns") },
    { key = "buffIcon",  order = 62, label = T("Buffs suivis (icônes)", "Tracked buffs (icons)") },
    { key = "buffBar",   order = 63, label = T("Buffs suivis (barres)", "Tracked buffs (bars)") },
}
for _, v in ipairs(CDM) do
    local k = v.key
    local holderName = "TomoModCDM_" .. k
    EM.Register({
        key = "cdm_" .. k, group = "combat", order = v.order, config = "cdm",
        label = v.label,
        frame = holderName, kind = "custom",
        store = "cooldownManager.viewerLayout." .. k .. ".position",
        default = function() return nil end,
        active = function()
            local H = _G.TomoMod_CDMHolders
            if not (On("cooldownManager.enabled") and Has(holderName)) then return false end
            return not (H and H.IsViewerHidden and H.IsViewerHidden(k))
        end,
        place = function(left, bottom, _, target)
            local H = _G.TomoMod_CDMHolders
            local _, _, w, h = EM.FrameRect(target)
            if not (H and H.SetPosition and w) then return end
            local sw, sh = EM.ScreenSize()
            H.SetPosition(k, left + w / 2 - sw / 2, bottom + h / 2 - sh / 2)
        end,
        apply = function()
            local H = _G.TomoMod_CDMHolders
            if H and H.ApplyPosition then H.ApplyPosition(k) end
        end,
        applyTo = function(frame)
            local p = Get("cooldownManager.viewerLayout." .. k .. ".position")
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", (p and p.x) or 0, (p and p.y) or 0)
        end,
        reset = function()
            local H = _G.TomoMod_CDMHolders
            if H and H.ResetPosition then H.ResetPosition(k) end
        end,
    })
end
EM.RegisterPreview("cdm", function() return On("cooldownManager.enabled") end, function(on)
    local H = _G.TomoMod_CDMHolders
    if not (H and H.SetLocked and H.IsLocked) then return end
    if on == H.IsLocked() then H.SetLocked(not on) end
end)
Compat.Claim("cdm")

EM.Register({
    key = "threat", group = "combat", order = 70, config = "uf_threat",
    label = T("Barre de menace", "Threat bar"),
    frame = "TomoMod_ThreatBarFrame", store = "threatBar.pos", kind = "point",
    default = function() return { point = "CENTER", relativePoint = "CENTER", x = 0, y = -170 } end,
    size = function() return 200, 16 end,
    active = function()
        local TB = _G.TomoMod_ThreatBar
        return On("threatBar.enabled") and TB and TB.IsActive and TB.IsActive() and Has("TomoMod_ThreatBarFrame")
    end,
    preview = Compat.Preview("threatBar"),
})
Compat.Claim("threatBar")

-- Spell bars (CooldownForge) register themselves through Forge.Edit
-- (Core/Forge/ForgeEdit.lua), one element per bar.
Compat.Claim("cdf")

-- =====================================================================
-- INTERFACE
-- =====================================================================
EM.Register({
    key = "minimap", group = "interface", order = 10, config = "general",
    label = T("Minicarte", "Minimap"),
    frame = function() return _G.Minimap end, store = "minimap.position", kind = "layout",
    -- The minimap puts itself back when moved by anything else than its
    -- store: it jumps on drop rather than following the drag.
    live = false,
    active = function() return On("minimap.enabled") end,
    scale = ScaleSetting("minimap.scale", "TomoMod_Minimap", "ApplyScale", 0.6, 2),
})

EM.Register({
    key = "tracker", group = "interface", order = 20, config = "skins",
    label = T("Suivi des quêtes", "Quest tracker"),
    frame = "TomoMod_QuestTracker", store = "objectiveTracker.position", kind = "layout",
    size = function() return 260, 220 end,
    active = function() return On("objectiveTracker.enabled") and Has("TomoMod_QuestTracker") end,
    apply = function()
        local OT = _G.TomoMod_ObjectiveTracker
        if OT and OT.ApplyPosition then OT.ApplyPosition() end
    end,
    scale = {
        min = 0.6, max = 1.8, step = 0.05,
        get = function() return tonumber(Get("objectiveTracker.scale")) or 1 end,
        set = function(v)
            TMF.Set("objectiveTracker.scale", v)
            local OT = _G.TomoMod_ObjectiveTracker
            if OT and OT.ApplyPosition then OT.ApplyPosition() end
        end,
    },
})
Compat.Claim("objectiveTracker")

-- Chat: the mover covers the whole TMF chat block; what is moved and
-- saved is ChatFrame1, the block follows it.
local function ChatLayout()
    local C = _G.TomoMod_ChatFrameSkin
    return C and C.Modules and C.Modules.Layout
end
EM.Register({
    key = "chat", group = "interface", order = 30, config = "skins",
    label = T("Discussion", "Chat"),
    frame = function() return _G.ChatFrame1 end, store = "chatV4.position", kind = "layout",
    active = function()
        local C = _G.TomoMod_ChatFrameSkin
        local L = ChatLayout()
        return C and C.IsEnabled and C.IsEnabled() and L and L.panel ~= nil and _G.ChatFrame1 ~= nil
    end,
    rect = function()
        local L = ChatLayout()
        if L and L.panel then return EM.FrameRect(L.panel) end
    end,
    apply = function()
        local cf = _G.ChatFrame1
        local Lay = _G.TomoMod_Layout
        local store = Get("chatV4.position")
        if cf and Lay and Lay.Apply and type(store) == "table" then
            Lay.Apply(store, cf)
            if cf.SetUserPlaced then pcall(cf.SetUserPlaced, cf, true) end
            if type(FCF_SavePositionAndDimensions) == "function" then pcall(FCF_SavePositionAndDimensions, cf) end
        end
        local L = ChatLayout()
        if L and L.RefreshGeometry then L:RefreshGeometry() end
    end,
    onLive = function()
        local L = ChatLayout()
        if L and L.RefreshGeometry then L:RefreshGeometry() end
    end,
})
Compat.Claim("chat")

-- Tooltip anchor (when tooltips are set to "custom" placement).
local function TooltipPlace(frame)
    local s = Get("tooltipSkin")
    frame:ClearAllPoints()
    if s and s.moverX and s.moverY then
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", s.moverX, s.moverY)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, -150)
    end
end
EM.Register({
    key = "tooltip", group = "interface", order = 40, config = "skins",
    label = T("Infobulles", "Tooltips"),
    frame = "TomoMod_TooltipMover", kind = "custom",
    size = function() return 210, 38 end,
    active = function() return On("tooltipSkin.enabled") and Get("tooltipSkin.anchor") == "custom" end,
    snapshot = function()
        local s = Get("tooltipSkin")
        return s and { x = s.moverX, y = s.moverY } or nil
    end,
    restore = function(v)
        local s = Get("tooltipSkin")
        if not s then return end
        s.moverX, s.moverY = v and v.x, v and v.y
    end,
    place = function(left, bottom)
        local s = Get("tooltipSkin")
        if s then s.moverX, s.moverY = floor(left + 0.5), floor(bottom + 0.5) end
    end,
    applyTo = TooltipPlace,
    apply = function()
        local f = _G.TomoMod_TooltipMover
        if f then TooltipPlace(f) end
    end,
    reset = function()
        local s = Get("tooltipSkin")
        if s then s.moverX, s.moverY = nil, nil end
    end,
    preview = function(on)
        local TS = _G.TomoMod_TooltipSkin
        if TS and TS.SetLocked then TS.SetLocked(not on) end
    end,
})
Compat.Claim("tooltip")

EM.Register({
    key = "repBar", group = "interface", order = 50, config = "skins",
    label = T("Réputation", "Reputation"),
    frame = "TomoMod_ReputationBarFrame", store = "reputationBar.position", kind = "point",
    default = function() return { point = "BOTTOM", relativePoint = "BOTTOM", x = 0, y = 70 } end,
    active = function() return On("reputationBar.enabled") and Has("TomoMod_ReputationBarFrame") end,
    preview = function(on)
        local RB = _G.TomoMod_ReputationBar
        if not (RB and RB.ToggleLock and RB.IsLocked) then return end
        if on == RB.IsLocked() then RB.ToggleLock() end
        local f = _G.TomoMod_ReputationBarFrame
        if on and f then Compat.QuietFields(f) end
    end,
})

-- Anchors that place Blizzard frames (alerts, queue eye, loot window).
local FA_DEFAULTS = {
    alertFrame  = { "TOP", "TOP", 0, -18 },
    queueStatus = { "TOPRIGHT", "TOPRIGHT", -30, -220 },
    lootFrame   = { "TOPLEFT", "TOPLEFT", 36, -186 },
}
local FA_LABELS = {
    alertFrame  = T("Alertes (hauts faits, butin)", "Alerts (achievements, loot)"),
    queueStatus = T("Oeil de recherche de groupe", "Group finder eye"),
    lootFrame   = T("Fenêtre de butin", "Loot window"),
}
local FA_ORDER = { "alertFrame", "queueStatus", "lootFrame" }
for i, k in ipairs(FA_ORDER) do
    local name = "TomoModAnchor_" .. k
    local storePath = "frameAnchors." .. k .. ".position"
    local function Place(frame)
        local p = Get(storePath)
        if type(p) ~= "table" or not p[1] then p = FA_DEFAULTS[k] end
        frame:ClearAllPoints()
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
    EM.Register({
        key = "anchor_" .. k, group = "interface", order = 60 + i, config = "general",
        label = FA_LABELS[k],
        frame = name, store = storePath, kind = "custom",
        default = function() return { FA_DEFAULTS[k][1], FA_DEFAULTS[k][2], FA_DEFAULTS[k][3], FA_DEFAULTS[k][4] } end,
        active = function() return On("frameAnchors.enabled") and Has(name) end,
        place = function(left, bottom, anchor, target)
            local _, _, w, h = EM.FrameRect(target)
            if not w then return end
            anchor = anchor or EM.PickAnchor(left + w / 2, bottom + h / 2)
            local x, y = EM.OffsetsFor(anchor, left, bottom, w, h)
            TMF.Set(storePath, { anchor, anchor, x, y })
        end,
        applyTo = Place,
        apply = function()
            local f = _G[name]
            if f then Place(f) end
            local FA = _G.TomoMod_FrameAnchors
            if FA and FA.ApplyAnchorByKey then FA.ApplyAnchorByKey(k) end
        end,
        reset = function() TMF.Set(storePath, nil) end,
    })
end

-- Rare banner (a secure button: moved out of combat only, as everything).
EM.Register({
    key = "rareBanner", group = "adventure", order = 90, config = "rares",
    label = T("Alerte de rare", "Rare alert"),
    frame = "TomoMod_RareAlertBanner", store = "rareAlert.position", kind = "point",
    default = function() return { point = "TOP", relativePoint = "TOP", x = 0, y = -220 } end,
    size = function() return 290, 50 end,
    active = function() return On("rareAlert.enabled") end,
})

-- =====================================================================
-- ADVENTURE (WoW: Forever tools)
-- =====================================================================
-- These modules already had a preview for the 1.x layout mode: it is
-- reused as is, their own handle is hidden behind the 2.0 mover.
local function ForeverElement(def, legacyId, dbKey, global)
    def.group = "adventure"
    def.kind = def.kind or "point"
    def.store = def.store or (dbKey .. ".position")
    def.active = def.active or function() return On(dbKey .. ".enabled") end
    if legacyId then
        def.preview = Compat.Preview(legacyId)
        Compat.Claim(legacyId)
    end
    if global and def.scale == nil then
        def.scale = ScaleSetting(dbKey .. ".scale", global, "ApplySettings", 0.5, 2)
    end
    EM.Register(def)
end

ForeverElement({ key = "campfire", order = 10, config = "campfire", label = T("Campement", "Camp HUD"),
    frame = "TomoMod_CampfireHUD", size = function() return 180, 180 end },
    "campfire", "campfire", "TomoMod_Campfire")
ForeverElement({ key = "missingBuffs", order = 20, config = "missingbuffs", label = T("Buffs manquants", "Missing buffs"),
    frame = "TomoMod_MissingBuffsFrame", size = function() return 200, 40 end },
    "missingBuffs", "missingBuffs", "TomoMod_MissingBuffs")
ForeverElement({ key = "toasts", order = 30, config = "toasts", label = T("Notifications", "Notifications"),
    frame = "TomoMod_ToastAnchor", size = function() return 300, 60 end },
    "toasts", "toasts", "TomoMod_Toasts")
ForeverElement({ key = "trainer", order = 40, config = "trainerreminder", label = T("Maître de classe", "Class trainer"),
    frame = "TomoMod_TrainerReminderFrame", size = function() return 260, 80 end },
    "trainerReminder", "trainerReminder", "TomoMod_TrainerReminder")
ForeverElement({ key = "flightTimer", order = 50, config = "flighttimer", label = T("Temps de vol", "Flight timer"),
    frame = "TomoMod_FlightTimerBar", size = function() return 240, 24 end },
    "flightTimer", "flightTimer", "TomoMod_FlightTimer")
ForeverElement({ key = "transport", order = 55, config = "flighttimer", label = T("Horaires des bateaux", "Boat times"),
    frame = "TomoMod_TransportBar", store = "flightTimer.transportPos", size = function() return 240, 40 end,
    default = function() return { point = "TOP", relativePoint = "TOP", x = 0, y = -200 } end,
    active = function() return On("flightTimer.enabled") and Get("flightTimer.transportBar") ~= false end,
    scale = false },
    "transport", "flightTimer", nil)
ForeverElement({ key = "bagAlert", order = 60, config = "bagalert", label = T("Place dans les sacs", "Bag space"),
    frame = "TomoMod_BagAlertFrame", size = function() return 260, 50 end },
    "bagAlert", "bagAlert", "TomoMod_BagAlert")
ForeverElement({ key = "bgTimers", order = 70, config = "bgtimers", label = T("Champs de bataille", "Battlegrounds"),
    frame = "TomoMod_BGTimersFrame", size = function() return 220, 18 end },
    "bgTimers", "bgTimers", "TomoMod_BGTimers")
ForeverElement({ key = "hunterKit", order = 80, config = "hunter", label = T("Munitions et familier", "Ammo and pet"),
    frame = "TomoMod_HunterKitFrame", size = function() return 90, 40 end,
    active = function()
        return On("hunterKit.enabled") and (PlayerClass() == "HUNTER" or Get("hunterKit.ammoAllClasses"))
    end },
    "hunterKit", "hunterKit", "TomoMod_HunterKit")

-- [2.0.1] Loot rolls: two sample bars while the edit mode is open.
ForeverElement({ key = "lootRoll", order = 35, config = "lootroll", label = T("Tirages de butin", "Loot rolls"),
    frame = "TomoMod_LootRollAnchor", size = function() return 320, 94 end,
    default = function() return { point = "TOP", relativePoint = "TOP", x = 0, y = -260 } end },
    "lootRoll", "lootRoll", "TomoMod_LootRoll")

-- [2.0.1] Quick bar: always fully shown while the edit mode is open.
EM.Register({
    key = "quickBar", group = "interface", order = 45, config = "quickbar",
    label = T("Barre rapide TMF", "TMF quick bar"),
    frame = "TomoMod_QuickBarFrame", store = "quickBar.position", kind = "point",
    default = function() return { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = -250, y = 4 } end,
    active = function() return On("quickBar.enabled") and Has("TomoMod_QuickBarFrame") end,
    preview = function(on)
        local QB = _G.TomoMod_QuickBar
        if QB and QB.Preview then QB.Preview(on) end
    end,
    scale = ScaleSetting("quickBar.scale", "TomoMod_QuickBar", "ApplySettings", 0.5, 2),
})

-- After the module previews, their own tint textures stay hidden.
for _, key in ipairs({ "bgTimers", "hunterKit", "campfire", "missingBuffs", "toasts", "trainer", "flightTimer", "bagAlert", "transport" }) do
    local def = EM.Get(key)
    if def and def.preview then
        local base = def.preview
        def.preview = function(on)
            base(on)
            if on then
                local f = EM.Frame(def)
                if f then Compat.QuietFields(f) end
            end
        end
    end
end
