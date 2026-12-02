local _, ns = ...
local L = ns.L

-- Section "Sammlungen" of BoroUI's quest tracker: what the player tracks from the collections
-- (appearances, mounts, decor: C_ContentTracking.GetCollectableSourceTypes and GetTrackedIDs), read
-- like Blizzard's AdventureObjectiveTracker. Each entry has its title (GetTitle) and the objective
-- of its current target (GetCurrentTrackingTarget, GetObjectiveText without links); while the
-- arrow follows it (C_SuperTrack.GetSuperTrackedContent), the waypoint text (GetWaypointText) as a
-- second line. An entry without a target is left out (as there). The row's `sub` is the
-- trackable type.
--
-- Click: an achievement target opens the achievement, otherwise Blizzard's map to the trackable
-- (ContentTrackingUtil.OpenMapToTrackable, when it is loaded). Menu: the arrow follows it
-- (C_SuperTrack.SetSuperTrackedContent), "Nicht mehr verfolgen" (StopTracking, manual).
-- Not taken over: Blizzard's module stops tracking a collected item itself after its reward toast;
-- BoroUI only shows what the client still lists as tracked.
local X = ns.QuestTrackerExtras

local list = {}

local function api()
    local CT = C_ContentTracking
    if not (CT and CT.GetCollectableSourceTypes and CT.GetTrackedIDs and CT.GetTitle and CT.GetCurrentTrackingTarget
        and CT.GetObjectiveText) then return nil end
    if CT.GetCollectableSourceTrackingEnabled and CT.GetCollectableSourceTrackingEnabled() == false then return nil end
    return CT
end

local function followed(t, id)
    local ST = C_SuperTrack
    if not (ST and ST.GetSuperTrackedContent) then return false end
    local st, sid = ST.GetSuperTrackedContent()
    return st == t and sid == id
end

local function fill(q)
    local CT = api()
    local t, id = q.sub, q.id
    if not CT or not X.Number(t) then return false end
    local title = X.Text(CT.GetTitle(t, id))
    local targetType, targetID = CT.GetCurrentTrackingTarget(t, id)
    if not title or not X.Number(targetType) then return false end
    X.Fill(q, title, t)
    X.Objective(q, X.Text(CT.GetObjectiveText(targetType, targetID, false)) or L("Wird geladen …"), false)
    if CT.GetWaypointText and followed(t, id) then
        local way = X.Text(CT.GetWaypointText(t, id))
        if way then X.Objective(q, way, false) end
    end
    return X.Done(q)
end

local function open(row)
    local CT = api()
    if not CT then return end
    local targetType, targetID = CT.GetCurrentTrackingTarget(row.sub, row.questID)
    local E = Enum.ContentTrackingTargetType
    if E and targetType == E.Achievement and type(ShowAchievementFrameForAchievement) == "function" then
        ShowAchievementFrameForAchievement(targetID)
        return
    end
    local U = rawget(_G, "ContentTrackingUtil")
    if type(U) == "table" and type(U.OpenMapToTrackable) == "function" then U.OpenMapToTrackable(row.sub, row.questID) end
end

X.Kind("collection", {
    hint = "Klick: auf der Karte zeigen · Rechtsklick: Menü",
    refresh = fill,
    click = open,
    menu = function(root, row)
        local ST = C_SuperTrack
        if ST and ST.SetSuperTrackedContent then
            root:CreateButton(L("Pfeil folgt diesem Ziel"), function() ST.SetSuperTrackedContent(row.sub, row.questID) end)
        end
        root:CreateButton(L("Nicht mehr verfolgen"), function()
            local E = Enum.ContentTrackingStopType
            C_ContentTracking.StopTracking(row.sub, row.questID, E and E.Manual or 2)
        end)
    end,
})

X.Section("collections", "Sammlungen", "showCollections", function()
    local CT = api()
    if not CT then return X.Trim(list, 0) end
    local n = 0
    local types = CT.GetCollectableSourceTypes()
    for i = 1, type(types) == "table" and #types or 0 do
        local t = X.Number(types[i])
        local ids = t and CT.GetTrackedIDs(t)
        for j = 1, type(ids) == "table" and #ids or 0 do
            local id = X.Number(ids[j])
            if id then
                local q = X.Entry(id, "collection", "", t)
                if fill(q) then
                    n = n + 1
                    list[n] = q
                end
            end
        end
    end
    return X.Trim(list, n)
end)

X.Events("TRANSMOG_COLLECTION_SOURCE_ADDED", "TRACKING_TARGET_INFO_UPDATE", "TRACKABLE_INFO_UPDATE")
