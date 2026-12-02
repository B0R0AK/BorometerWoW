local _, ns = ...
local L = ns.L

-- Section "Reiseprotokoll" of BoroUI's quest tracker: the tracked activities of the Traveler's Log
-- (C_PerksActivities.GetTrackedPerksActivities().trackedIDs, GetPerksActivityInfo), read like
-- Blizzard's MonthlyActivitiesObjectiveTracker: finished activities are left out, the open
-- requirements (requirementsList) are the objectives, "3 / 5" written as "3/5" so the counter
-- goes to its column; the numbers also draw the track.
--
-- Click: the activity in the Traveler's Log (EncounterJournal_LoadUI and
-- MonthlyActivitiesFrame_OpenFrameToActivity, as Blizzard's module does; not in combat);
-- Shift+click with an open chat input: its link. Menu: "Im Reiseprotokoll zeigen",
-- "Nicht mehr verfolgen" (RemoveTrackedPerksActivity).
local X = ns.QuestTrackerExtras

local list = {}

local function api()
    local P = C_PerksActivities
    return P and P.GetTrackedPerksActivities and P.GetPerksActivityInfo and P or nil
end

local function fill(q)
    local P = api()
    local info = P and P.GetPerksActivityInfo(q.id)
    if type(info) ~= "table" or info.completed == true then return false end
    local name = X.Text(info.activityName)
    if not name then return false end
    X.Fill(q, name)
    for _, req in ipairs(type(info.requirementsList) == "table" and info.requirementsList or {}) do
        local text = type(req) == "table" and req.completed ~= true and X.Text(req.requirementText)
        if text then
            text = text:gsub(" / ", "/")
            local have, need = text:match("(%d+)/(%d+)")
            have, need = tonumber(have), tonumber(need)
            local bar = have and need and need > 1
            X.Objective(q, text, false, bar and have or nil, bar and need or nil)
        end
    end
    return X.Done(q)
end

local function open(row)
    if InCombatLockdown() then return end
    if type(EncounterJournal_LoadUI) == "function" and not rawget(_G, "EncounterJournal") then EncounterJournal_LoadUI() end
    if type(MonthlyActivitiesFrame_OpenFrameToActivity) == "function" then MonthlyActivitiesFrame_OpenFrameToActivity(row.questID) end
end

X.Kind("activity", {
    hint = "Klick: im Reiseprotokoll zeigen · Umschalt+Klick bei offener Chat-Eingabe: Link · Rechtsklick: Menü",
    refresh = fill,
    click = function(row)
        local P = api()
        local link = P and P.GetPerksActivityChatLink and P.GetPerksActivityChatLink(row.questID) or nil
        if not X.ChatLink(link) then open(row) end
    end,
    menu = function(root, row)
        root:CreateButton(L("Im Reiseprotokoll zeigen"), function() open(row) end)
        local P = api()
        if P and P.RemoveTrackedPerksActivity then
            root:CreateButton(L("Nicht mehr verfolgen"), function() P.RemoveTrackedPerksActivity(row.questID) end)
        end
    end,
})

X.Section("activities", "Reiseprotokoll", "showActivities", function()
    local P = api()
    if not P then return X.Trim(list, 0) end
    local tracked = P.GetTrackedPerksActivities()
    local ids = type(tracked) == "table" and tracked.trackedIDs
    local n = 0
    for i = 1, type(ids) == "table" and #ids or 0 do
        local id = X.Number(ids[i])
        if id then
            local q = X.Entry(id, "activity", "")
            if fill(q) then
                n = n + 1
                list[n] = q
            end
        end
    end
    return X.Trim(list, n)
end)

X.Events("PERKS_ACTIVITY_COMPLETED", "PERKS_ACTIVITIES_TRACKED_UPDATED", "PERKS_ACTIVITIES_TRACKED_LIST_CHANGED")
