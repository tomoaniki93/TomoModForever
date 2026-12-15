-- =====================================
-- CinematicSkip.lua
-- =====================================

TomoMod_CinematicSkip = TomoMod_CinematicSkip or {}
local cinematicFrame
local MAX_SKIP_ATTEMPTS = 10

-- Obtenir un ID unique pour la cinématique actuelle.
-- [2.1.0] L'intro d'un nouveau personnage (niveau 1) est identifiée par sa
-- race : à la première connexion le texte de zone est souvent encore vide,
-- et toutes les intros partageaient l'ID "_" (la 2e race voyait la sienne
-- passée d'office).
local function GetCinematicID()
    local level = UnitLevel("player") or 0
    if level <= 1 then
        local _, race = UnitRace("player")
        if race then return "INTRO_" .. race end
    end
    local zoneName = GetRealZoneText() or ""
    if zoneName == "" then zoneName = GetZoneText() or "" end
    local subZone = GetSubZoneText() or ""
    return zoneName .. "_" .. subZone
end

-- Vérifier si une cinématique a déjà été vue
local function HasSeenCinematic(cinematicID)
    if not TomoModForeverDB.cinematicSkip.viewedCinematics then
        TomoModForeverDB.cinematicSkip.viewedCinematics = {}
    end
    
    return TomoModForeverDB.cinematicSkip.viewedCinematics[cinematicID] ~= nil
end

-- Marquer une cinématique comme vue
local function MarkCinematicAsSeen(cinematicID)
    if not TomoModForeverDB.cinematicSkip.viewedCinematics then
        TomoModForeverDB.cinematicSkip.viewedCinematics = {}
    end
    
    TomoModForeverDB.cinematicSkip.viewedCinematics[cinematicID] = time()
end

-- Passer la cinématique en cours (déjà décidé : elle a déjà été vue).
-- Vrai quand elle est fermée.
local function SkipCinematic()
    if not (CinematicFrame and CinematicFrame:IsShown()) then return false end
    if CinematicFrame_CancelCinematic then
        CinematicFrame_CancelCinematic()
    else
        CinematicFrame:Hide()
    end
    print("|cff00ff00TomoMod:|r " .. TomoMod_L["msg_cin_skipped"])
    return true
end

-- Hook sur les événements de cinématiques
local function HookCinematicEvents()
    if cinematicFrame then return end
    
    cinematicFrame = CreateFrame("Frame")
    
    -- Événements pour les cinématiques
    cinematicFrame:RegisterEvent("CINEMATIC_START")
    cinematicFrame:RegisterEvent("PLAY_MOVIE")
    
    cinematicFrame:SetScript("OnEvent", function(self, event, ...)
        if not TomoModForeverDB.cinematicSkip.enabled then return end
        
        if event == "CINEMATIC_START" then
            -- [2.1.0] Décider une seule fois, au début. Avant, chaque essai
            -- du ticker refaisait le test : le 1er marquait la cinématique
            -- comme vue, le 2e (0,1 s après) la passait. Toute cinématique,
            -- l'intro d'un nouveau personnage comprise, était passée dès la
            -- première fois.
            local cinematicID = GetCinematicID()
            if not HasSeenCinematic(cinematicID) then
                MarkCinematicAsSeen(cinematicID)   -- première fois : on la regarde
                return
            end
            -- Déjà vue : quelques essais, le temps que le cadre s'affiche.
            local skipAttempts = 0
            local ticker
            ticker = C_Timer.NewTicker(0.1, function()
                skipAttempts = skipAttempts + 1
                if SkipCinematic() or skipAttempts >= MAX_SKIP_ATTEMPTS then ticker:Cancel() end
            end, MAX_SKIP_ATTEMPTS)
            
        elseif event == "PLAY_MOVIE" then
            local movieID = ...
            
            -- Vérifier si cette vidéo a été vue
            if HasSeenCinematic("MOVIE_" .. movieID) then
                -- Skip immédiatement
                C_Timer.After(0.1, function()
                    if MovieFrame and MovieFrame:IsShown() then
                        MovieFrame:StopMovie()
                        if GameMovieFinished then GameMovieFinished() end
                        print("|cff00ff00TomoMod:|r " .. string.format(TomoMod_L["msg_vid_id_skipped"], movieID))
                    end
                end)
            else
                -- Marquer comme vue
                MarkCinematicAsSeen("MOVIE_" .. movieID)
            end
        end
    end)
end

-- Effacer toutes les cinématiques vues
function TomoMod_CinematicSkip.ClearHistory()
    TomoModForeverDB.cinematicSkip.viewedCinematics = {}
    print("|cff00ff00TomoMod:|r " .. TomoMod_L["msg_cin_cleared"])
end

-- Obtenir le nombre de cinématiques vues
function TomoMod_CinematicSkip.GetViewedCount()
    if not TomoModForeverDB.cinematicSkip.viewedCinematics then
        return 0
    end
    
    local count = 0
    for _ in pairs(TomoModForeverDB.cinematicSkip.viewedCinematics) do
        count = count + 1
    end
    
    return count
end

-- Initialisation du module
function TomoMod_CinematicSkip.Initialize()
    if TomoModForeverDB.cinematicSkip.enabled then
        HookCinematicEvents()
    end
end