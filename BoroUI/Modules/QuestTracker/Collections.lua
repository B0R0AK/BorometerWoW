local _, ns = ...
local L = ns.L

-- Section "Sammlungen": tracked collectables with the objective of their current target. Click
-- opens the achievement or the map.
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
    -- Blizzard's own helper would open the map from addon code and taint it (taint: the game stops
    -- trusting what an addon touched); ns.OpenMap takes the safe way.
    local _, mapID = CT.GetBestMapForTrackable(row.sub, row.questID)
    ns.OpenMap(mapID)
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
