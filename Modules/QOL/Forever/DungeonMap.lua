-- =====================================================================
-- Modules/QOL/Forever/DungeonMap.lua -- dungeon and raid maps (1.3.9, 1.4.0)
--
-- The map of every classic dungeon and raid of WoW: Forever, opened from
-- the codex (Map button) or with /codex carte. The art is the game's own
-- (twelve 256 px tiles by file ID, nothing shipped with TMF); on top of
-- it: the bosses numbered in route order (rare and optional ones apart),
-- route notes and the passages to the other floors (click to go there).
-- Mouse wheel zooms on the cursor, dragging pans, floors as buttons.
--
-- Data (DungeonMapData.lua): ForeverDungeonRoutes by Checkov23 -- the
-- dungeon list, floors and art tiles from the game's map tables, boss
-- positions, notes and links of its built-in routes.
--
-- [1.4.0] The new Forever dungeons are drawn on the maps of Santiago Reyes
-- (Atlas de Azeroth: Forever, https://sreyesmaps.com/), shipped in
-- Assets/Textures/DungeonMaps/Reyes/ in the versions with his watermark.
-- Used with his permission (granted to TomoModForever in November 2026):
-- they are not under the MIT licence below, all rights stay with him, and
-- they must not be reused elsewhere without his own permission. His name
-- and site are shown under every one of his maps in the window.
--
-- The Russian, Spanish (Mexico) and Italian clients of Forever lack the
-- game's tiles of these maps (found by ForeverDungeonRoutes / OpenMap):
-- there TMF borrows the tiles of ForeverDungeonRoutes when that addon is
-- installed, and says so otherwise.
--
-- ---------------------------------------------------------------------
-- ForeverDungeonRoutes licence (applies to the data it comes from):
--
-- MIT License
--
-- Copyright (c) 2026 Checkov23
--
-- Permission is hereby granted, free of charge, to any person obtaining a copy
-- of this software and associated documentation files (the "Software"), to deal
-- in the Software without restriction, including without limitation the rights
-- to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
-- copies of the Software, and to permit persons to whom the Software is
-- furnished to do so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in all
-- copies or substantial portions of the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
-- SOFTWARE.
-- =====================================================================

TomoMod_DungeonMap = TomoMod_DungeonMap or {}
local DM = TomoMod_DungeonMap

local FONT      = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-Medium.ttf"
local FONT_BOLD = "Interface\\AddOns\\TomoModForever\\Assets\\Fonts\\Poppins-SemiBold.ttf"
local CODEX_TEX = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Codex\\"
local WP_TEX    = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\Waypoint\\"
local WHITE     = "Interface\\Buttons\\WHITE8X8"
local DISC      = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local FDR_TILES = "Interface\\AddOns\\ForeverDungeonRoutes\\tiles\\"

local YELLOW = { 1.000, 0.820, 0.000 }
local GOLD   = { 0.788, 0.635, 0.322 }
local BRONZE = { 0.620, 0.420, 0.210 }
local TEXT   = { 0.949, 0.922, 0.859 }
local DIM    = { 0.660, 0.620, 0.540 }
local KIND = {
    b = { ring = { 0.95, 0.76, 0.31 }, label = { "Boss", "Boss", "Boss", "Jefe", "Chefe" } },
    r = { ring = { 0.89, 0.87, 0.82 }, label = { "Rare", "Rare", "Selten", "Raro", "Raro" } },
    o = { ring = { 0.62, 0.78, 0.95 }, label = { "Optional", "Facultatif", "Optional", "Opcional", "Opcional" } },
}

local MAP_W, MAP_H, TILE = 1002, 668, 256

-- [1.4.0] Floors whose map in the game is not the dungeon WoW Forever
-- has. Wailing Caverns: the game's map is the one from patch 4.1, drawn
-- after the eastern maze was cut out; Forever has the whole original
-- cave. Blizzard's own map from before that patch is shipped instead
-- (1002x668 in a 1024x1024 texture), and it needs no tiles from the
-- client, so it also shows on the clients that lack them.
local FULL_ART = {
    [279] = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\DungeonMaps\\WailingCavernsFull",
}
local FULL_W, FULL_H = MAP_W / 1024, MAP_H / 1024   -- part of the texture these maps fill

-- [1.4.0] Santiago Reyes' maps (floors with img in the data): the map fills
-- the top 683 of the 1024 rows of the texture.
local REYES = "Interface\\AddOns\\TomoModForever\\Assets\\Textures\\DungeonMaps\\Reyes\\"
local REYES_H = 0.667
local W, H        = 980, 600
local LIST_W      = 210
local BAR_H       = 40
local FLOOR_H     = 26
local FOOT_H      = 20
local ROW_H       = 20
local MAX_ZOOM    = 4
local ZOOM_STEP   = 1.25

local LOCALE = GetLocale()
local LANG = ({ frFR = 2, deDE = 3, esES = 4, esMX = 4, ptBR = 5 })[LOCALE] or 1
local IS_FR = LANG == 2
local NO_GAME_TILES = ({ ruRU = true, esMX = true, itIT = true })[LOCALE] or false

local function T(fr, en) return IS_FR and fr or en end
local function N(t) if type(t) ~= "table" then return t end return t[LANG] or t[1] or "" end
local function Data() return TomoMod_DungeonMapData end

local function FDRInstalled()
    if not (C_AddOns and C_AddOns.GetAddOnInfo) then return false end
    local ok, name, _, _, _, reason = pcall(C_AddOns.GetAddOnInfo, "ForeverDungeonRoutes")
    return ok and name ~= nil and reason ~= "MISSING"
end

-- ---------------------------------------------------------------------
-- Lookups
-- ---------------------------------------------------------------------

--- Map key of a codex key or a map key, or nil.
local function Resolve(key)
    local d = Data()
    if not (d and key) then return nil end
    if d.instances[key] then return key end
    return d.codex[key]
end

function DM.HasMap(key) return Resolve(key) ~= nil end

-- The instance and floor the player is in, from the map the game gives.
local function Here()
    local d = Data()
    if not d then return nil end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if map then
        for _, key in ipairs(d.order) do
            for _, f in ipairs(d.instances[key].floors) do
                if f == map then return key, f end
            end
        end
    end
    local _, kind, _, _, _, _, _, id = GetInstanceInfo()
    if kind == "party" or kind == "raid" then
        for _, key in ipairs(d.order) do
            if d.instances[key].id == id then return key end
        end
    end
end

-- ---------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------
local win
local current, floor          -- map key, uiMapID
local zoom, panX, panY = 1, 0, 0
local listOffset = 0
local follow = false          -- [2.1.1] the floor follows the player (until one is picked)
local rows, pins, floorButtons = {}, {}, {}

local function FS(parent, font, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font, size, "")
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetShadowOffset(1, -1)
    fs:SetTextColor(color[1], color[2], color[3])
    if justify then fs:SetJustifyH(justify) end
    return fs
end

-- Leather button with a bronze line, golden when active.
local function Button(parent, w, h, label, onClick)
    local FC = TomoMod_ForeverChrome
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    if FC then FC.Backdrop(b, 0.92, true) else
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        b:SetBackdropColor(0.07, 0.055, 0.04, 0.92)
    end
    b.text = FS(b, FONT_BOLD, 11, TEXT, "CENTER")
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetText(label or "")
    function b:SetActive(on)
        self.active = on
        local c = on and YELLOW or BRONZE
        self:SetBackdropBorderColor(c[1], c[2], c[3], on and 1 or 0.8)
        local t = on and YELLOW or TEXT
        self.text:SetTextColor(t[1], t[2], t[3])
    end
    b:SetScript("OnEnter", function(self)
        if not self.active then self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1) end
    end)
    b:SetScript("OnLeave", function(self) self:SetActive(self.active) end)
    b:SetScript("OnClick", onClick)
    b:SetActive(false)
    return b
end

-- ---------------------------------------------------------------------
-- Map canvas
-- ---------------------------------------------------------------------
local function FitZoom()
    local vw, vh = win.view:GetWidth(), win.view:GetHeight()
    return math.min(vw / MAP_W, vh / MAP_H)
end

local function Clamp()
    local vw, vh = win.view:GetWidth(), win.view:GetHeight()
    local s = FitZoom() * zoom
    local cw, ch = MAP_W * s, MAP_H * s
    -- Smaller than the view: centred; larger: no empty border.
    if cw <= vw then panX = (vw - cw) / 2 else panX = math.min(0, math.max(vw - cw, panX)) end
    if ch <= vh then panY = (vh - ch) / 2 else panY = math.min(0, math.max(vh - ch, panY)) end
end

local function LayoutCanvas()
    if not (win and current) then return end
    Clamp()
    local s = FitZoom() * zoom
    local c = win.canvas
    c:SetSize(MAP_W * s, MAP_H * s)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", win.view, "TOPLEFT", panX, -panY)
    for i, tex in ipairs(win.tiles) do
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        local tw = math.min(TILE, MAP_W - col * TILE)
        local th = math.min(TILE, MAP_H - row * TILE)
        tex:SetSize(tw * s, th * s)
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", c, "TOPLEFT", col * TILE * s, -row * TILE * s)
        tex:SetTexCoord(0, tw / TILE, 0, th / TILE)
    end
    local size = math.max(18, math.min(30, 22 * math.sqrt(zoom)))
    -- [1.4.0] Pins that would cover each other (Zul'Farrak's pyramid and
    -- Gahz'rilla's pool) are pushed apart until they sit side by side;
    -- zoomed in, they are back on their own spots.
    local shown = {}
    for _, p in ipairs(pins) do
        if p:IsShown() then
            shown[#shown + 1] = p
            p.px, p.py = p.x * MAP_W * s, p.y * MAP_H * s
            p.k = p.kind == "n" and size * 0.8 or (p.kind == "l" and size * 0.9 or size)
        end
    end
    for _ = 1, 8 do
        local moved = false
        for i = 1, #shown - 1 do
            local a = shown[i]
            for j = i + 1, #shown do
                local b = shown[j]
                local need = (a.k + b.k) / 2 + 1
                local dx, dy = b.px - a.px, b.py - a.py
                local dist = math.sqrt(dx * dx + dy * dy)
                if dist < need then
                    if dist < 0.01 then dx, dy, dist = 1, 0, 1 end
                    local push = (need - dist) / 2
                    local ux, uy = dx / dist, dy / dist
                    a.px, a.py = a.px - ux * push, a.py - uy * push
                    b.px, b.py = b.px + ux * push, b.py + uy * push
                    moved = true
                end
            end
        end
        if not moved then break end
    end
    for _, p in ipairs(shown) do
        p:ClearAllPoints()
        p:SetPoint("CENTER", c, "TOPLEFT", p.px, -p.py)
        p:SetSize(p.k, p.k)
    end
end

local function PinTooltip(p)
    GameTooltip:SetOwner(p, "ANCHOR_RIGHT")
    if p.kind == "l" then
        local d = Data()
        local f = d.floors[p.to]
        -- [1.4.0b] The passage's name is p.name (p.label is the pin's FontString).
        GameTooltip:AddLine(string.format(T("Passage %s", "Passage %s"), tostring(N(p.name) or "")), YELLOW[1], YELLOW[2], YELLOW[3])
        GameTooltip:AddLine(string.format(T("Vers : %s  (clic)", "To: %s  (click)"), f and N(f.n) or "?"), TEXT[1], TEXT[2], TEXT[3])
    elseif p.kind == "n" then
        GameTooltip:AddLine(N(p.name), TEXT[1], TEXT[2], TEXT[3], true)
    else
        local k = KIND[p.kind]
        local title = p.num and (p.num .. ". " .. N(p.name)) or N(p.name)
        GameTooltip:AddLine(title, YELLOW[1], YELLOW[2], YELLOW[3])
        GameTooltip:AddLine(N(k.label), k.ring[1], k.ring[2], k.ring[3])
        if p.note then GameTooltip:AddLine(N(p.note), TEXT[1], TEXT[2], TEXT[3], true) end
    end
    GameTooltip:Show()
end

local function Pin(i)
    local p = pins[i]
    if p then return p end
    p = CreateFrame("Button", nil, win.canvas)
    p:SetFrameLevel(win.canvas:GetFrameLevel() + 5)
    p.disc = p:CreateTexture(nil, "ARTWORK")
    p.disc:SetTexture(DISC)
    p.disc:SetPoint("TOPLEFT", 2, -2); p.disc:SetPoint("BOTTOMRIGHT", -2, 2)
    p.disc:SetVertexColor(0.07, 0.05, 0.03, 0.92)
    p.ring = p:CreateTexture(nil, "OVERLAY")
    p.ring:SetTexture(WP_TEX .. "ring")
    p.ring:SetAllPoints()
    p.icon = p:CreateTexture(nil, "OVERLAY", nil, 1)
    p.icon:SetPoint("TOPLEFT", 4, -4); p.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    p.num = nil
    p.label = FS(p, FONT_BOLD, 11, TEXT, "CENTER")
    p.label:SetPoint("CENTER", 0, 0)
    p:SetScript("OnEnter", PinTooltip)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p:SetScript("OnClick", function(self)
        if self.kind == "l" and self.to then follow = false; DM.SetFloor(self.to) end
    end)
    pins[i] = p
    return p
end

local function ShowPins()
    for _, p in ipairs(pins) do p:Hide() end
    local d = Data()
    local list = (not d.instances[current].noPins) and d.pins[current] or nil
    if not list then return end
    -- Bosses are numbered over the whole dungeon, in route order.
    local n, num = 0, 0
    for _, e in ipairs(list) do
        local kind, f, x, y, name, extra = e[1], e[2], e[3], e[4], e[5], e[6]
        local isBoss = kind == "b"
        if isBoss then num = num + 1 end
        if f == floor then
            n = n + 1
            local p = Pin(n)
            p.kind, p.x, p.y, p.name = kind, x, y, name
            p.note, p.to, p.num = nil, nil, nil
            p.icon:Hide(); p.label:Hide(); p.disc:Show(); p.ring:Show()
            if kind == "l" then
                local ln = N(name)
                p.label:SetText((ln and ln ~= "") and ln or ">")
                p.to = extra
                p.label:Show()
                p.ring:SetVertexColor(BRONZE[1], BRONZE[2], BRONZE[3])
                p.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
            elseif kind == "n" then
                p.disc:Hide()
                p.ring:Hide()
                p.icon:SetTexture(CODEX_TEX .. "pin")
                p.icon:SetVertexColor(TEXT[1], TEXT[2], TEXT[3], 0.9)
                p.icon:Show()
            else
                local k = KIND[kind]
                p.note = extra
                p.ring:SetVertexColor(k.ring[1], k.ring[2], k.ring[3])
                if isBoss then
                    p.num = num
                    p.label:SetText(num)
                    p.label:SetTextColor(1, 0.91, 0.66)
                    p.label:Show()
                else
                    p.icon:SetTexture(CODEX_TEX .. "diamond")
                    p.icon:SetVertexColor(k.ring[1], k.ring[2], k.ring[3])
                    p.icon:Show()
                end
            end
            p:Show()
        end
    end
end

-- ---------------------------------------------------------------------
-- [2.1.1] The player's position, for later. On Forever the game gives an
-- addon nothing inside an instance (no map, no position, no facing; its
-- own UnitPositionFrame draws no arrow either): /codex carte debug shows
-- what it answers, for the day TMF works the position out another way.
-- ---------------------------------------------------------------------
-- A floor drawn on the game's own map (0..1 space of its uiMapID).
local function GameFloor(f)
    local fl = f and Data().floors[f]
    return fl ~= nil and fl.t ~= nil and not fl.img and not FULL_ART[f] and f < 1000000
end

-- [2.1.1b] /codex carte debug: what the game answers about the player's
-- position here, to know which way can draw the arrow.
function DM.Debug()
    local P = "|cffffd100TMF carte|r "
    local function S(v)
        if type(issecretvalue) == "function" and issecretvalue(v) then return "<secret>" end
        return tostring(v)
    end
    local okI, inInst, kind = pcall(IsInInstance)
    print(P .. "IsInInstance: " .. S(okI and inInst) .. " (" .. S(kind) .. ")")
    local okB, best = pcall(C_Map.GetBestMapForUnit, "player")
    print(P .. "GetBestMapForUnit: " .. S(okB and best or "erreur"))
    local here, hf = Here()
    print(P .. "Here: " .. S(here) .. " / étage " .. S(hf) .. "  -  affiché: " .. S(current) .. " / " .. S(floor)
        .. "  -  carte du jeu: " .. S(floor and GameFloor(floor)))
    local okU, ux, uy, _, uc = pcall(UnitPosition, "player")
    print(P .. "UnitPosition: " .. (okU and (S(ux) .. ", " .. S(uy) .. " (" .. S(uc) .. ")") or "erreur"))
    for _, m in ipairs({ floor, best }) do
        if m then
            local okP, pos = pcall(C_Map.GetPlayerMapPosition, m, "player")
            local x, y
            if okP and type(pos) == "table" then
                if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
            end
            print(P .. "GetPlayerMapPosition(" .. m .. "): " .. (okP and (type(pos) == "table" and (S(x) .. ", " .. S(y)) or S(pos)) or "erreur"))
        end
    end
    local okF, facing = pcall(GetPlayerFacing)
    print(P .. "GetPlayerFacing: " .. S(okF and facing))
    local okC, f = pcall(CreateFrame, "UnitPositionFrame")
    print(P .. "UnitPositionFrame: " .. (okC and f and "créé" or ("refusé : " .. S(f))))
    if okC and f then
        local list = {}
        for _, m in ipairs({ "SetUiMapID", "SetPinTexture", "SetPinSize", "SetShouldShowUnits", "UpdatePlayerPins",
                              "SetAlphaLimits", "AddUnit", "FinalizeUnits", "StartPlayerPing" }) do
            list[#list + 1] = m .. (type(f[m]) == "function" and "+" or "-")
        end
        print(P .. "  " .. table.concat(list, " "))
        f:Hide()
    end
end

-- ---------------------------------------------------------------------
-- Floors, list, header
-- ---------------------------------------------------------------------
local function TilePath(id)
    if NO_GAME_TILES and FDRInstalled() then return FDR_TILES .. id end
    return id
end

function DM.SetFloor(f)
    if not (win and current) then return end
    floor = f
    local d = Data()
    local fl = d.floors[f]
    local reyes = fl and fl.img
    local art = FULL_ART[f] or (reyes and REYES .. reyes)
    for i, tex in ipairs(win.tiles) do
        local id = not art and fl and fl.t and fl.t[i]
        if id then tex:SetTexture(TilePath(id)); tex:Show() else tex:Hide() end
    end
    if art then
        win.art:SetTexture(art)
        if reyes then win.art:SetTexCoord(0, 1, 0, REYES_H) else win.art:SetTexCoord(0, FULL_W, 0, FULL_H) end
        win.art:Show()
    else
        win.art:Hide()
    end
    -- Whose map this is, under it.
    if reyes then
        win.foot:SetText(T("Carte : Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com), avec sa permission  -  boss et notes : ForeverDungeonRoutes (Checkov23, licence MIT)  -  molette : zoom, glisser : déplacer",
                           "Map: Santiago Reyes, Atlas de Azeroth: Forever (sreyesmaps.com), used with his permission  -  bosses and notes: ForeverDungeonRoutes (Checkov23, MIT licence)  -  wheel: zoom, drag: move"))
    else
        win.foot:SetText(T("Cartes du jeu  -  boss, notes et passages : ForeverDungeonRoutes (Checkov23, licence MIT)  -  molette : zoom, glisser : déplacer",
                           "Game maps  -  bosses, notes and passages: ForeverDungeonRoutes (Checkov23, MIT licence)  -  wheel: zoom, drag: move"))
    end
    -- No tiles on this client: the message only where they are needed.
    if win.noTiles then win.msg:SetShown(not art) end
    for _, b in ipairs(floorButtons) do b:SetActive(b.floor == f) end
    zoom, panX, panY = 1, 0, 0
    ShowPins()
    LayoutCanvas()
end

local function LayoutFloors()
    local d = Data()
    local inst = d.instances[current]
    for _, b in ipairs(floorButtons) do b:Hide() end
    if #inst.floors < 2 then win.floorBar:Hide() return end
    win.floorBar:Show()
    local x = 0
    local avail = win.floorBar:GetWidth()
    local wEach = math.min(160, math.floor((avail - 4 * (#inst.floors - 1)) / #inst.floors))
    for i, f in ipairs(inst.floors) do
        local b = floorButtons[i]
        if not b then
            b = Button(win.floorBar, 100, FLOOR_H - 4, "", function(self) follow = false; DM.SetFloor(self.floor) end)
            floorButtons[i] = b
        end
        b.floor = f
        b:SetWidth(wEach)
        b.text:SetWidth(wEach - 8)
        b.text:SetWordWrap(false)
        b.text:SetText(N(d.floors[f].n))
        b:ClearAllPoints()
        b:SetPoint("LEFT", win.floorBar, "LEFT", x, 0)
        b:Show()
        x = x + wEach + 4
    end
end

local function RefreshList()
    local d = Data()
    local entries = {}
    local function Add(raid, heading)
        entries[#entries + 1] = { heading = heading }
        for _, key in ipairs(d.order) do
            local inst = d.instances[key]
            if inst.raid == raid then entries[#entries + 1] = { key = key } end
        end
    end
    Add(false, T("Donjons", "Dungeons"))
    Add(true, T("Raids", "Raids"))
    win.entries = entries
    local visible = math.floor(win.list:GetHeight() / ROW_H)
    listOffset = math.max(0, math.min(listOffset, #entries - visible))
    for i = 1, visible do
        local r = rows[i]
        if not r then
            r = CreateFrame("Button", nil, win.list)
            r:SetHeight(ROW_H)
            r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_H)
            r.hl = r:CreateTexture(nil, "BACKGROUND")
            r.hl:SetAllPoints()
            r.hl:SetTexture(CODEX_TEX .. "fade_h")
            r.hl:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0)
            r.name = FS(r, FONT, 11, TEXT, "LEFT")
            r.name:SetPoint("LEFT", 8, 0)
            r.name:SetPoint("RIGHT", -40, 0)
            r.name:SetWordWrap(false)
            r.lv = FS(r, FONT, 10, DIM, "RIGHT")
            r.lv:SetPoint("RIGHT", -4, 0)
            r:SetScript("OnClick", function(self) if self.key then DM.Show(self.key) end end)
            r:SetScript("OnEnter", function(self) if self.key and self.key ~= current then self.hl:SetAlpha(0.18) end end)
            r:SetScript("OnLeave", function(self) self.hl:SetAlpha(self.key == current and 0.35 or 0) end)
            rows[i] = r
        end
        local e = entries[i + listOffset]
        r.key = e and e.key
        if not e then
            r:Hide()
        elseif e.heading then
            r.name:SetFont(FONT_BOLD, 11, "")
            r.name:SetText(e.heading)
            r.name:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
            r.lv:SetText("")
            r.hl:SetAlpha(0)
            r:Show()
        else
            local inst = d.instances[e.key]
            r.name:SetFont(FONT, 11, "")
            r.name:SetText(N(inst.n))
            local on = e.key == current
            local c = on and YELLOW or TEXT
            r.name:SetTextColor(c[1], c[2], c[3])
            r.lv:SetText(inst.min == inst.max and tostring(inst.min) or (inst.min .. "-" .. inst.max))
            r.hl:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
            r.hl:SetAlpha(on and 0.35 or 0)
            r:Show()
        end
    end
end

local function CreateWindow()
    if win then return win end
    local FC = TomoMod_ForeverChrome
    win = CreateFrame("Frame", "TomoMod_DungeonMapFrame", UIParent)
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("HIGH")
    -- [2.1.0 fix] Toplevel: opened from the codex (same strata), the two
    -- windows used to interleave their layers. Now a click raises one whole.
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:Hide()
    tinsert(UISpecialFrames, "TomoMod_DungeonMapFrame")
    if FC then
        win.chrome = FC.Frame(win, { outset = 5, edge = 8, corner = 30, crest = true, crestWidth = 112, crestY = 10,
            fill = true, fillAlpha = 0.96, glintDelay = 12 })
    else
        local bg = win:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(); bg:SetColorTexture(0.07, 0.055, 0.04, 0.96)
    end

    -- Title bar: drag handle, gold title, levels, close.
    local bar = CreateFrame("Frame", nil, win)
    bar:SetPoint("TOPLEFT", 10, -8); bar:SetPoint("TOPRIGHT", -10, -8)
    bar:SetHeight(BAR_H - 8)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() win:StartMoving() end)
    bar:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
    win.title = FS(bar, FONT_BOLD, 16, YELLOW, "LEFT")
    win.title:SetPoint("LEFT", LIST_W, 0)
    win.sub = FS(bar, FONT, 11, DIM, "LEFT")
    win.sub:SetPoint("LEFT", win.title, "RIGHT", 12, -1)
    local heading = FS(bar, FONT_BOLD, 13, GOLD, "LEFT")
    win.heading = heading
    heading:SetPoint("LEFT", 6, 0)
    heading:SetText(T("Cartes des donjons", "Dungeon maps"))
    local close = CreateFrame("Button", nil, bar)
    close:SetSize(20, 20)
    close:SetPoint("RIGHT", -4, 0)
    close.icon = close:CreateTexture(nil, "ARTWORK")
    close.icon:SetAllPoints()
    close.icon:SetTexture(CODEX_TEX .. "x")
    close.icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    close:SetScript("OnEnter", function(self) self.icon:SetVertexColor(YELLOW[1], YELLOW[2], YELLOW[3]) end)
    close:SetScript("OnLeave", function(self) self.icon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3]) end)
    close:SetScript("OnClick", function() win:Hide() end)
    -- [1.4.0] Way back to the game's world map (the shortcut lets it open).
    local world = Button(bar, 118, 22, T("Carte du monde", "World map"), function() DM.OpenWorldMap() end)
    world:SetPoint("RIGHT", close, "LEFT", -10, 0)
    world:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(T("Ouvrir la carte du jeu", "Open the game's map"), YELLOW[1], YELLOW[2], YELLOW[3])
        GameTooltip:AddLine(T("Dans un donjon qui a une carte ici, la touche de la carte du monde ouvre cette fenêtre (option dans Aventure > Codex).",
                              "In a dungeon that has a map here, the world map key opens this window (option in Adventure > Codex)."), TEXT[1], TEXT[2], TEXT[3], true)
        GameTooltip:Show()
    end)
    world:HookScript("OnLeave", function() GameTooltip:Hide() end)
    local rule = win:CreateTexture(nil, "ARTWORK")
    if FC and FC.IsCodex() then
        -- [2.1.1] Codex look: its title bar (light from above) and gold rule.
        local K = FC.K
        local barBg = win:CreateTexture(nil, "BACKGROUND", nil, -6)
        barBg:SetPoint("TOPLEFT", 1, -1); barBg:SetPoint("TOPRIGHT", -1, -1); barBg:SetHeight(BAR_H - 1)
        barBg:SetColorTexture(K.bar[1], K.bar[2], K.bar[3], 1)
        local sheen = win:CreateTexture(nil, "BACKGROUND", nil, -5)
        sheen:SetAllPoints(barBg)
        sheen:SetTexture(FC.CODEX .. "fade_v")
        sheen:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.16)
        rule:SetTexture(FC.CODEX .. "fade_c")
        rule:SetVertexColor(YELLOW[1], YELLOW[2], YELLOW[3], 0.95)
        rule:SetHeight(1)
        rule:SetPoint("TOPLEFT", 1, -BAR_H)
        rule:SetPoint("TOPRIGHT", -1, -BAR_H)
    else
        rule:SetTexture(FC and (FC.TEX .. "divider") or WHITE)
        rule:SetHeight(FC and 10 or 1)
        rule:SetPoint("TOPLEFT", 12, -BAR_H)
        rule:SetPoint("TOPRIGHT", -12, -BAR_H)
    end

    -- Instance list (mouse wheel scrolls).
    local list = CreateFrame("Frame", nil, win)
    list:SetPoint("TOPLEFT", 12, -(BAR_H + 10))
    list:SetPoint("BOTTOMLEFT", 12, FOOT_H + 10)
    list:SetWidth(LIST_W - 22)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        listOffset = listOffset - delta * 3
        RefreshList()
    end)
    win.list = list

    -- Floor buttons above the map.
    local floorBar = CreateFrame("Frame", nil, win)
    floorBar:SetPoint("TOPLEFT", LIST_W, -(BAR_H + 10))
    floorBar:SetPoint("TOPRIGHT", -14, -(BAR_H + 10))
    floorBar:SetHeight(FLOOR_H)
    win.floorBar = floorBar

    -- Map view: clips the canvas; wheel zooms on the cursor, drag pans.
    local view = CreateFrame("Frame", nil, win)
    view:SetPoint("TOPLEFT", LIST_W, -(BAR_H + 12 + FLOOR_H))
    view:SetPoint("BOTTOMRIGHT", -14, FOOT_H + 10)
    view:SetClipsChildren(true)
    view:EnableMouse(true)
    view:EnableMouseWheel(true)
    local vbg = view:CreateTexture(nil, "BACKGROUND")
    vbg:SetAllPoints(); vbg:SetColorTexture(0, 0, 0, 0.55)
    win.view = view
    local canvas = CreateFrame("Frame", nil, view)
    canvas:SetSize(MAP_W, MAP_H)
    win.canvas = canvas
    win.tiles = {}
    for i = 1, 12 do win.tiles[i] = canvas:CreateTexture(nil, "ARTWORK") end
    win.art = canvas:CreateTexture(nil, "ARTWORK")
    win.art:SetPoint("TOPLEFT"); win.art:SetPoint("BOTTOMRIGHT")
    win.art:SetTexCoord(0, FULL_W, 0, FULL_H)
    win.art:Hide()

    view:SetScript("OnMouseWheel", function(self, delta)
        local old = zoom
        zoom = math.max(1, math.min(MAX_ZOOM, zoom * (delta > 0 and ZOOM_STEP or 1 / ZOOM_STEP)))
        if zoom == old then return end
        -- Keep the point under the cursor in place.
        local scale = self:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        cx = cx / scale - self:GetLeft()
        cy = self:GetTop() - cy / scale
        local f = zoom / old
        panX = cx - (cx - panX) * f
        panY = cy - (cy - panY) * f
        LayoutCanvas()
    end)
    view:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local scale = self:GetEffectiveScale()
        local sx, sy = GetCursorPosition()
        local px, py = panX, panY
        self:SetScript("OnUpdate", function()
            local x, y = GetCursorPosition()
            panX = px + (x - sx) / scale
            panY = py - (y - sy) / scale
            LayoutCanvas()
        end)
    end)
    view:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    view:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    view:SetScript("OnSizeChanged", LayoutCanvas)

    -- Message over the map (no tiles on this client), and credits.
    win.msg = FS(view, FONT, 11, TEXT, "CENTER")
    win.msg:SetPoint("BOTTOM", 0, 8)
    win.msg:SetWidth(520)
    win.foot = FS(win, FONT, 9, DIM, "RIGHT")
    win.foot:SetPoint("BOTTOMRIGHT", -16, 10)
    win.foot:SetText(T("Cartes du jeu  -  boss, notes et passages : ForeverDungeonRoutes (Checkov23, licence MIT)  -  molette : zoom, glisser : déplacer",
                       "Game maps  -  bosses, notes and passages: ForeverDungeonRoutes (Checkov23, MIT licence)  -  wheel: zoom, drag: move"))

    win:SetScript("OnShow", function() RefreshList() end)
    return win
end

-- [2.1.1] Inside a dungeon or raid that has a map here, the window shows
-- that one only: no list of the others, the map takes its room. The list
-- is for the outside world (planning the next run).
local function ApplyMode(inside)
    win.inside = inside
    local left = inside and 14 or LIST_W
    win.list:SetShown(not inside)
    win.heading:SetShown(not inside)
    win.title:ClearAllPoints()
    win.title:SetPoint("LEFT", inside and 6 or LIST_W, 0)
    win.floorBar:ClearAllPoints()
    win.floorBar:SetPoint("TOPLEFT", left, -(BAR_H + 10))
    win.floorBar:SetPoint("TOPRIGHT", -14, -(BAR_H + 10))
    win.view:ClearAllPoints()
    win.view:SetPoint("TOPLEFT", left, -(BAR_H + 12 + FLOOR_H))
    win.view:SetPoint("BOTTOMRIGHT", -14, FOOT_H + 10)
end

-- ---------------------------------------------------------------------
-- API
-- ---------------------------------------------------------------------

--- Put the map next to `other` (the codex): on its right, else on its
--- left, else slide `other` to the left edge and the map to its right.
--- When the screen is too narrow for both, the map stays where it is,
--- raised above.
function DM.PlaceBeside(other)
    if not (win and other) then return end
    local sw = UIParent:GetWidth()
    local l, r, t = other:GetLeft(), other:GetRight(), other:GetTop()
    if not (l and r and t and sw) then return end
    local s = (other:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    l, r, t = l * s, r * s, t * s
    local ws = (win:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local mw = W * ws
    local GAP = 12
    win:ClearAllPoints()
    if sw - r >= mw + GAP then
        win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (r + GAP) / ws, t / ws)
    elseif l >= mw + GAP then
        win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (l - GAP - mw) / ws, t / ws)
    elseif sw >= (r - l) + mw + GAP * 3 then
        other:ClearAllPoints()
        other:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", GAP / s, t / s)
        win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (GAP * 2 + (r - l)) / ws, t / ws)
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

--- Show a map (map key or codex key), on `onFloor` if given.
function DM.Show(key, onFloor)
    local d = Data()
    key = Resolve(key)
    if not (d and key) then return end
    CreateWindow()
    -- [2.1.1] In a mapped instance, only its own map.
    local here, hereFloor = Here()
    if here and key ~= here then key, onFloor = here, hereFloor end
    if here and not onFloor then onFloor = hereFloor end
    follow = here ~= nil and onFloor ~= nil and onFloor == hereFloor
    ApplyMode(here ~= nil)
    current = key
    local inst = d.instances[key]
    win.title:SetText(N(inst.n))
    win.sub:SetText(inst.raid and string.format(T("Raid  -  niveau %d", "Raid  -  level %d"), inst.max)
        or string.format(T("Niveaux %d-%d", "Levels %d-%d"), inst.min, inst.max))
    win.noTiles = NO_GAME_TILES and not FDRInstalled()
    if win.noTiles then
        win.msg:SetText(T("Ce client du jeu n'a pas les images de ces cartes : installe ForeverDungeonRoutes pour les voir.",
                          "This game client lacks the pictures of these maps: install ForeverDungeonRoutes to see them."))
        win.msg:Show()
    elseif inst.noPins then
        win.msg:SetText(T("Pic Rochenoire : la carte du jeu, sans les boss du Pic supérieur.",
                          "Blackrock Spire: the game's map, without the Upper Spire bosses."))
        win.msg:Show()
    else
        win.msg:Hide()
    end
    win:Show()
    -- [2.1.0 fix] Opened while the codex is open: beside it, not on it.
    local cx = _G.TomoMod_DungeonCodexFrame
    if cx and cx:IsShown() then DM.PlaceBeside(cx) end
    win:Raise()
    LayoutFloors()
    local f = onFloor
    if not f then
        f = inst.floors[1]
    end
    DM.SetFloor(f)
    RefreshList()
end

--- Open the window: the given dungeon, else the one the player is in,
-- else the last one shown, else the first.
function DM.Open(key)
    local d = Data()
    if not d then return end
    if key then
        if not Resolve(key) then
            print("|cffffd100TomoModForever|r " .. string.format(T("Pas de carte pour : %s", "No map for: %s"), key))
            return
        end
        DM.Show(key)
        return
    end
    local here, f = Here()
    DM.Show(here or current or d.order[1], f)
end

function DM.Toggle()
    if win and win:IsShown() then win:Hide() else DM.Open() end
end

-- ---------------------------------------------------------------------
-- [1.4.0] World map shortcut: inside a dungeon or raid that has a map
-- here, the world map key (M) opens this window instead of the game's
-- map; pressed again, it closes it. Not in combat (the game's map then
-- opens as usual). The "World map" button of the window reaches the
-- game's map anyway. Option: dungeonCodex.worldMapShortcut.
-- ---------------------------------------------------------------------
local bypass = false
local fromQuestLog = false
local hooked = false
local closedAt            -- GetTime() when the player last closed the game's map
local selfHiding = false  -- the shortcut itself is closing the game's map

local function ShortcutOn()
    local db = TomoModForeverDB and TomoModForeverDB.dungeonCodex
    return db ~= nil and db.enabled ~= false and db.worldMapShortcut ~= false
end

-- First time only: say where this window comes from and how to get the
-- game's map back (a new player would not guess it).
local function Hint()
    local db = TomoModForeverDB and TomoModForeverDB.dungeonCodex
    if db and not db.mapShortcutHinted then
        db.mapShortcutHinted = true
        print("|cffffd100TomoModForever|r " .. T(
            "Dans un donjon, la touche de la carte ouvre la carte du donjon de TMF. Pour la carte du jeu : bouton |cffffd100Carte du monde|r de la fenêtre. Option : Aventure > Codex.",
            "In a dungeon, the map key opens TMF's dungeon map. For the game's map: the window's |cffffd100World map|r button. Option: Adventure > Codex."))
    end
end

-- The game's map back, untouched by the shortcut.
local function GameMap()
    bypass = true
    if ToggleWorldMap and not (WorldMapFrame and WorldMapFrame:IsShown()) then ToggleWorldMap()
    elseif WorldMapFrame and not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then bypass = false end
end

-- [1.4.0] The map key was pressed (ToggleWorldMap ran, whether the game
-- opened its map or refused to in this dungeon). Next frame, once the
-- game is done: inside a mapped dungeon, our window instead of its map;
-- our window already open: both closed. The quest log (L) is never taken.
-- Should our window fail to show, the game's map comes back and the
-- error goes to the error handler (Diagnostics), so no key ever leaves
-- the player without a map.
local function AfterMapKey()
    if bypass then bypass = false return end
    -- The key just closed the game's map (opened with the World map
    -- button): only that.
    if closedAt and closedAt == GetTime() then return end
    if not ShortcutOn() or InCombatLockdown() then return end
    local key, f = Here()
    if not key then return end
    local wasOpen = win ~= nil and win:IsShown()
    C_Timer.After(0, function()
        if fromQuestLog or InCombatLockdown() then return end
        if WorldMapFrame and WorldMapFrame:IsShown() then
            selfHiding = true
            HideUIPanel(WorldMapFrame)
            selfHiding = false
        end
        if wasOpen then
            if win then win:Hide() end
            return
        end
        -- One more frame: the game's panel code has finished hiding its map.
        C_Timer.After(0, function()
            if InCombatLockdown() then return end
            local ok, err = pcall(DM.Show, key, f)
            if ok and win and win:IsVisible() then
                Hint()
                return
            end
            if not ok then
                local h = geterrorhandler and geterrorhandler()
                if h then pcall(h, "TomoModForever DungeonMap: " .. tostring(err)) end
            end
            if win then win:Hide() end
            GameMap()
        end)
    end)
end

local function MarkQuestLog()
    fromQuestLog = true
    C_Timer.After(0.3, function() fromQuestLog = false end)
end

local function HookWorldMap()
    if hooked then return end
    if ToggleWorldMap then
        hooked = true
        hooksecurefunc("ToggleWorldMap", AfterMapKey)
    elseif WorldMapFrame then
        -- No ToggleWorldMap on this client: the map's own OnShow.
        hooked = true
        WorldMapFrame:HookScript("OnShow", AfterMapKey)
    end
    if not hooked then return end
    if WorldMapFrame then
        WorldMapFrame:HookScript("OnHide", function()
            if not selfHiding then closedAt = GetTime() end
        end)
    end
    for _, name in ipairs({ "ToggleQuestLog", "QuestLog_OpenToQuest", "QuestMapFrame_OpenToQuestDetails", "OpenQuestLog" }) do
        if type(_G[name]) == "function" then hooksecurefunc(name, MarkQuestLog) end
    end
end

function DM.OpenWorldMap()
    if InCombatLockdown() then return end
    if win then win:Hide() end
    GameMap()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, event, name)
    if event == "PLAYER_LOGIN" or name == "Blizzard_WorldMap" then HookWorldMap() end
    if hooked then self:UnregisterAllEvents() end
end)

-- [2.1.1] Entering or leaving an instance with the window open: it
-- switches to the instance alone, or back to the full list. Inside, the
-- floor follows the player until another one is picked by hand.
local zone = CreateFrame("Frame")
zone:RegisterEvent("PLAYER_ENTERING_WORLD")
zone:RegisterEvent("ZONE_CHANGED_NEW_AREA")
zone:RegisterEvent("ZONE_CHANGED_INDOORS")
zone:RegisterEvent("ZONE_CHANGED")
zone:SetScript("OnEvent", function(_, event)
    if not (win and win:IsShown()) then return end
    C_Timer.After(0.2, function()
        if not (win and win:IsShown()) then return end
        local here, f = Here()
        if (here ~= nil) ~= (win.inside == true) or (here and here ~= current) then
            DM.Open()
        elseif here and follow and f and f ~= floor and event ~= "PLAYER_ENTERING_WORLD" then
            DM.SetFloor(f)
        end
    end)
end)
