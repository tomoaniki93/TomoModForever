-- =====================================================================
-- Core/SecureReload.lua -- reload buttons that keep working (2.1.0)
-- ---------------------------------------------------------------------
-- WoW Forever protects ReloadUI(): called from addon Lua it is blocked
-- ("action blocked by an addon"). The chat sidebar used to put "/reload"
-- in the chat box for the player to send, but once anything in the chat
-- path has been touched by addon code during a long session, that send
-- is tainted too and the reload is blocked again.
--
-- A secure action button running the macro "/reload" is the path the
-- game itself trusts: the click is a hardware event and the macro runs
-- in secure code. Every TMF reload button gets an invisible one of those
-- laid over it (parented to UIParent, so no TMF window becomes protected).
--
--   SR.Attach(button, pre)   lay a secure overlay on `button`; `pre`
--                            (optional) runs just before the reload
--   SR.HookPopup(def, pre)   same for button 1 of a StaticPopup
--   SR.Reload()              from code (slash commands, callbacks):
--                            ReloadUI() off Forever, on Forever a small
--                            dialog whose button is secure
--
-- Overlays cannot be created, shown or hidden in combat: they are hidden
-- when combat starts (PLAYER_REGEN_DISABLED still allows it), built and
-- re-placed when it ends. In combat the button's own OnClick runs, which
-- calls SR.Reload() and asks to wait.
-- =====================================================================

TomoMod_SecureReload = TomoMod_SecureReload or {}
local SR = TomoMod_SecureReload
local TMF = TomoModForever

local function T(fr, en) return (TMF and TMF.T) and TMF.T(fr, en) or en end

local overlays, pending = {}, {}

local function Protected()
    local C = TomoMod_Compat
    return C and C.IsForever and C.IsForever() or false
end

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

-- [2.1.1] A protected frame may no longer be anchored to the button it
-- covers ("Cannot anchor protected frames to regions", seen on the
-- StaticPopup buttons): the overlay is placed in absolute coordinates on
-- UIParent instead, from the button's rect. Returns false when the rect
-- cannot be read (not laid out yet, or secret).
local function Place(o, v)
    local l, b, w, h = v:GetRect()
    if not (l and b and w and h) or Secret(l) or Secret(b) or Secret(w) or Secret(h) then return false end
    if w <= 0 or h <= 0 then return false end
    local s = v:GetEffectiveScale() / o:GetEffectiveScale()
    l, b, w, h = l * s, b * s, w * s, h * s
    if o._l == l and o._b == b and o._w == w and o._h == h and o:GetNumPoints() > 0 then return true end
    o._l, o._b, o._w, o._h = l, b, w, h
    o:ClearAllPoints()
    o:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
    o:SetSize(w, h)
    return true
end

local function Sync(o)
    if InCombatLockdown() then return end
    local v = o.visual
    if o.active and v and v:IsVisible() then
        o:SetFrameStrata(v:GetFrameStrata())
        o:SetFrameLevel(math.min((v:GetFrameLevel() or 1) + 20, 9000))
        Place(o, v)
        o:Show()
    else
        o:Hide()
    end
end

-- The button can move or resize while shown (a popup being laid out
-- after OnShow, popups stacking): follow it, out of combat only.
local function Follow(o)
    if InCombatLockdown() then return end
    local v = o.visual
    if not (o.active and v and v:IsVisible()) then o:Hide() return end
    Place(o, v)
end

local function New(visual, pre)
    local o = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    -- Both: the template acts on down or up depending on the player's
    -- ActionButtonUseKeyDown setting, and ignores the other one.
    o:RegisterForClicks("AnyUp", "AnyDown")
    o:SetAttribute("type", "macro")
    o:SetAttribute("macrotext", "/reload")
    o:Hide()
    o.visual, o.pre, o.active = visual, pre, true
    -- Insecure work before the secure action is allowed (PreClick); run
    -- it once even though the click fires down and up.
    o:SetScript("PreClick", function(self)
        local now = GetTime()
        if self.pre and (not self._preAt or now - self._preAt > 1) then
            self._preAt = now
            pcall(self.pre, self.popup)
        end
    end)
    -- The real button keeps its hover look and tooltip.
    o:SetScript("OnEnter", function(self)
        local f = self.visual and self.visual:GetScript("OnEnter")
        if f then pcall(f, self.visual) end
    end)
    o:SetScript("OnLeave", function(self)
        local f = self.visual and self.visual:GetScript("OnLeave")
        if f then pcall(f, self.visual) end
    end)
    o:SetScript("OnUpdate", Follow)
    visual:HookScript("OnShow", function() Sync(o) end)
    visual:HookScript("OnHide", function() Sync(o) end)
    overlays[#overlays + 1] = o
    return o
end

--- Lays a secure "/reload" overlay on `visual`. Returns the overlay, or
--- nil when called in combat (it is then built when combat ends).
function SR.Attach(visual, pre)
    if not visual then return nil end
    local o = visual._tmfReload
    if o then
        o.pre = pre or o.pre
        Sync(o)
        return o
    end
    if InCombatLockdown() then
        pending[visual] = pre or false
        return nil
    end
    o = New(visual, pre)
    visual._tmfReload = o
    Sync(o)
    return o
end

--- Turns an overlay on or off without touching the button (popups share
--- their buttons with every other dialog of the game).
function SR.SetActive(visual, on)
    local o = visual and visual._tmfReload
    if not o then return end
    o.active = on and true or false
    Sync(o)
end

local function PopupButton(dialog)
    if not dialog then return nil end
    if dialog.button1 then return dialog.button1 end
    if dialog.GetButton1 then
        local ok, b = pcall(dialog.GetButton1, dialog)
        if ok and b then return b end
    end
    local bc = dialog.ButtonContainer
    return bc and bc.Buttons and bc.Buttons[1] or nil
end

--- Makes button 1 of a StaticPopup definition reload securely. `pre`
--- receives the dialog frame (its .data) and runs just before.
function SR.HookPopup(def, pre)
    if not def or def._tmfSecure then return def end
    def._tmfSecure = true
    local onShow, onHide = def.OnShow, def.OnHide
    def.OnShow = function(self, ...)
        if onShow then onShow(self, ...) end
        local b = PopupButton(self)
        if not b then return end
        local o = SR.Attach(b, pre)
        if o then
            o.popup = self
            o.pre = pre
            o.active = true
            Sync(o)
        end
        self._tmfReloadBtn = b
    end
    def.OnHide = function(self, ...)
        if onHide then onHide(self, ...) end
        local b = self._tmfReloadBtn
        if b then SR.SetActive(b, false) end
        self._tmfReloadBtn = nil
    end
    return def
end

-- The dialog SR.Reload() opens on Forever.
StaticPopupDialogs["TOMOMOD_SECURE_RELOAD"] = SR.HookPopup({
    text = "|cffffd100TomoMod Forever|r\n" .. T("Recharger l'interface maintenant ?", "Reload the interface now?"),
    button1 = T("Recharger", "Reload"),
    button2 = T("Plus tard", "Later"),
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
})

--- Reload from code. Off Forever: at once. On Forever: a dialog whose
--- button reloads securely (in combat: after the fight).
function SR.Reload()
    if not Protected() then
        ReloadUI()
        return
    end
    if InCombatLockdown() then
        print("|cffffd100TomoMod Forever|r " .. T("Rechargement possible après le combat (ou tape /rl).",
            "Reload possible after combat (or type /rl)."))
        return
    end
    StaticPopup_Show("TOMOMOD_SECURE_RELOAD")
end

-- Combat: hide every overlay as combat starts, build the waiting ones and
-- re-place everything as it ends.
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        for _, o in ipairs(overlays) do o:Hide() end
        return
    end
    for visual, pre in pairs(pending) do
        pending[visual] = nil
        SR.Attach(visual, pre or nil)
    end
    for _, o in ipairs(overlays) do Sync(o) end
end)
