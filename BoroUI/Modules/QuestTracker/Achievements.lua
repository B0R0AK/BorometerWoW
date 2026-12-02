local _, ns = ...
local L = ns.L

-- Section "Erfolge" of BoroUI's quest tracker: the tracked achievements
-- (C_ContentTracking.GetTrackedIDs(Enum.ContentTrackingType.Achievement)), read like Blizzard's
-- AchievementObjectiveTracker: earned ones are left out, the open criteria are the objectives
-- (at most five, then "+N weitere"), finished criteria are left out as there, a counter on the
-- right and the track under it as for quests. An achievement without criteria shows its
-- description. Click: the achievement in Blizzard's window; Shift+click with an open chat input:
-- its link; right click: a menu with "Nicht mehr verfolgen". Achievement data is not secret.
local X = ns.QuestTrackerExtras

local MAX = 5            -- Blizzard's MAX_CRITERIA_PER_ACHIEVEMENT
local PROGRESS_BAR = 1   -- EVALUATION_TREE_FLAG_PROGRESS_BAR
local META = 8           -- CRITERIA_TYPE_ACHIEVEMENT: the criterion is another achievement

local list = {}

local function trackType()
    local E = Enum and Enum.ContentTrackingType
    return E and E.Achievement
end

local function available()
    return C_ContentTracking and C_ContentTracking.GetTrackedIDs and trackType() ~= nil
        and type(GetAchievementInfo) == "function" and type(GetAchievementNumCriteria) == "function"
        and type(GetAchievementCriteriaInfo) == "function"
end

-- The objectives of achievement q.id; false when it is gone or earned.
local function fill(q)
    local id = q.id
    local _, name, _, _, _, _, _, description, _, _, _, _, earnedByMe = GetAchievementInfo(id)
    name = X.Text(name)
    if not name or earnedByMe == true then return false end
    X.Fill(q, name)
    local n = X.Number(GetAchievementNumCriteria(id)) or 0
    if n == 0 then
        X.Objective(q, X.Text(description) or name, false)
        return X.Done(q)
    end
    local shown, open = 0, 0
    for i = 1, n do
        local text, kind, done, have, need, _, flags, asset, qstring = GetAchievementCriteriaInfo(id, i)
        if done ~= true then
            open = open + 1
            if shown < MAX then
                shown = shown + 1
                have, need, flags = X.Number(have), X.Number(need), X.Number(flags) or 0
                text = X.Text(text)
                if kind == META and X.Number(asset) then
                    local _, metaName = GetAchievementInfo(asset)
                    text = X.Text(metaName) or text
                end
                local count = X.Count(have, need)
                if flags % 2 == PROGRESS_BAR then
                    -- A progress bar criterion: the description with the client's quantity text.
                    text = X.Text(description) or text
                    local qs = X.Text(qstring)
                    if qs and not qs:lower():find("moneyframe", 1, true) then count = (qs:gsub(" / ", "/")) end
                end
                if text then
                    local bar = need and need > 1
                    X.Objective(q, text, false, bar and have or nil, bar and need or nil, count)
                end
            end
        end
    end
    if open > shown then X.Objective(q, L("+%d weitere"):format(open - shown), false) end
    if q.nObj == 0 then X.Objective(q, X.Text(description) or name, false) end
    return X.Done(q)
end

local function untrack(row)
    local CT, E = C_ContentTracking, Enum.ContentTrackingStopType
    if CT and CT.StopTracking then CT.StopTracking(trackType(), row.questID, E and E.Manual or 2) end
    if type(AchievementFrameAchievements_ForceUpdate) == "function" then AchievementFrameAchievements_ForceUpdate() end
end

local function show(id)
    if type(ShowAchievementFrameForAchievement) == "function" then ShowAchievementFrameForAchievement(id) end
end

X.Kind("achievement", {
    hint = "Klick: Erfolg zeigen · Umschalt+Klick bei offener Chat-Eingabe: Link · Rechtsklick: Menü",
    refresh = function(q) return available() and fill(q) or false end,
    click = function(row)
        local link = type(GetAchievementLink) == "function" and GetAchievementLink(row.questID) or nil
        if not X.ChatLink(link) then show(row.questID) end
    end,
    menu = function(root, row)
        root:CreateButton(L("Erfolg zeigen"), function() show(row.questID) end)
        root:CreateButton(L("Nicht mehr verfolgen"), function() untrack(row) end)
    end,
})

X.Section("achievements", "Erfolge", "showAchievements", function()
    local n = 0
    if not available() then return X.Trim(list, 0) end
    local ids = C_ContentTracking.GetTrackedIDs(trackType())
    for i = 1, type(ids) == "table" and #ids or 0 do
        local id = X.Number(ids[i])
        if id then
            local q = X.Entry(id, "achievement", "")
            if fill(q) then
                n = n + 1
                list[n] = q
            end
        end
    end
    return X.Trim(list, n)
end)

X.Events("CONTENT_TRACKING_UPDATE", "TRACKED_ACHIEVEMENT_UPDATE", "TRACKED_ACHIEVEMENT_LIST_CHANGED",
    "ACHIEVEMENT_EARNED")
