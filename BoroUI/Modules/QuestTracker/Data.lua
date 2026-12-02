local _, ns = ...

-- Data of BoroUI's quest tracker: the watched quests with their log info, filtered and sorted by
-- the settings. Lists and quest entries are reused between layouts (a layout follows every quest
-- event); only what the API hands out (info, objectives) is new per call. Quest data is not
-- secret, numbers are still checked with ns.IsPlain before they are compared.
local D = {}
ns.QuestTrackerData = D

local ids, list, pool = {}, {}, {}
D.watchCount = 0   -- watched quests of the last D.Quests call, before the filters

local function plainNumber(v) return type(v) == "number" and ns.IsPlain(v) and v or nil end
D.Number = plainNumber

-- The watch list (Blizzard's order) into the scratch list `ids`; returns it and its length.
function D.Watched()
    local n = 0
    local count = C_QuestLog and C_QuestLog.GetNumQuestWatches and plainNumber(C_QuestLog.GetNumQuestWatches()) or 0
    for i = 1, count do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if id then
            n = n + 1
            ids[n] = id
        end
    end
    for i = n + 1, #ids do ids[i] = nil end
    return ids, n
end

-- Distance to a quest in yards, nil when the client does not know it.
function D.Distance(id)
    if not (C_QuestLog and C_QuestLog.GetDistanceSqToQuest) then return nil end
    local sq = plainNumber(C_QuestLog.GetDistanceSqToQuest(id))
    if not sq or sq < 0 then return nil end
    return math.sqrt(sq)
end

-- "120 m" or "120 yd": the client's own wording for a range (the arrow's distance text).
function D.DistText(dist)
    if not dist then return nil end
    local n = dist >= 1000 and ("%.1fk"):format(dist / 1000) or ("%d"):format(math.floor(dist + 0.5))
    local fmt = rawget(_G, "IN_GAME_NAVIGATION_RANGE")
    if type(fmt) == "string" and fmt:find("%%[ds]") then return fmt:format(n) end
    return ns.L("%s m"):format(n)
end

-- Refreshers of the entries that are no quest of the log, by kind (world, bonus: Tasks.lua;
-- achievement, recipe, ...: the files of their sections).
D.RefreshKind = {}

-- Reads a quest's log info again into its entry; false when the quest left the log.
function D.Refresh(q)
    if q.kind ~= "quest" then
        local fn = D.RefreshKind[q.kind]
        return fn and fn(q) or false
    end
    local index = C_QuestLog.GetLogIndexForQuestID(q.id)
    local info = index and C_QuestLog.GetInfo(index)
    if not info then return false end
    q.index, q.info, q.level = index, info, plainNumber(info.level) or 0
    return true
end

local function byLevel(a, b)
    if a.level ~= b.level then return a.level < b.level end
    return a.order < b.order
end
local function byDistance(a, b)
    local da, db = a.dist or math.huge, b.dist or math.huge
    if da ~= db then return da < db end
    return a.order < b.order
end

-- A reused entry of the pool (slot i), cleared of what an earlier layout left.
function D.Entry(i, id, kind)
    local q = pool[i]
    if not q then
        q = {}
        pool[i] = q
    end
    q.id, q.kind, q.dist, q.note, q.percent, q.auto = id, kind, nil, nil, nil, nil
    q.extra, q.objectives, q.sub = nil, nil, nil
    return q
end

-- The watched quests, filtered and sorted by the settings `o`. The list is reused: read it before
-- the next call.
function D.Quests(o)
    local watched, count = D.Watched()
    D.watchCount = count
    local n = 0
    local wantDist = o.sort == "distance" or o.showDistance
    for order = 1, count do
        local q = D.Entry(n + 1, watched[order], "quest")
        if D.Refresh(q) and not (o.onlyZone and q.info.isOnMap == false) then
            n = n + 1
            q.order = order
            if wantDist then q.dist = D.Distance(q.id) end
            if o.showDistance then q.note = D.DistText(q.dist) end
            list[n] = q
        end
    end
    for i = n + 1, #list do list[i] = nil end
    D.poolUsed = n
    if o.sort == "level" then
        table.sort(list, byLevel)
    elseif o.sort == "distance" then
        table.sort(list, byDistance)
    end
    return list
end

-- Percent of a quest's progress bar objective (0..100), nil when the client has none.
function D.Percent(id)
    if type(GetQuestProgressBarPercent) ~= "function" then return nil end
    local p = plainNumber(GetQuestProgressBarPercent(id))
    return p and math.max(0, math.min(100, math.floor(p + 0.5))) or nil
end

-- An auto-complete quest that is done: handed in from the tracker (ShowQuestComplete), as
-- Blizzard's QuestObjectiveTracker does on a click.
function D.AutoComplete(q)
    if q.kind ~= "quest" or q.info.isAutoComplete ~= true then return false end
    return C_QuestLog.IsComplete ~= nil and C_QuestLog.IsComplete(q.id) == true
end

-- Auto quest pop-ups ("Quest fertig – klicken zum Abgeben", offered quests). Two sources: the
-- client's list (GetNumAutoQuestPopUps, filled by Blizzard's tracker and quest frame) and
-- QUEST_AUTOCOMPLETE seen here, in case Blizzard's hidden tracker did not add it.
local own, popups, np = {}, {}, 0

local function addPopup(id, kind)
    if not ns.IsPlain(id) or type(id) ~= "number" then return end
    for i = 1, np do
        if popups[i].id == id then return end
    end
    local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    if type(title) ~= "string" or title == "" then return end
    np = np + 1
    local p = popups[np]
    if not p then
        p = {}
        popups[np] = p
    end
    p.id, p.offer, p.title = id, kind == "OFFER", title
end

function D.AddPopup(id) if type(id) == "number" then own[id] = "COMPLETE" end end
local untracked = {}
-- A quest left the log: its hint and its "untracked once" mark go.
function D.Forget(id)
    if id ~= nil and ns.IsPlain(id) then own[id], untracked[id] = nil, nil end
end
-- After a click on the pop-up: out of both lists.
function D.DropPopup(id)
    own[id] = nil
    if type(RemoveAutoQuestPopUp) == "function" then RemoveAutoQuestPopUp(id) end
end

function D.Popups()
    np = 0
    if not C_QuestLog then return popups end
    local count = type(GetNumAutoQuestPopUps) == "function" and plainNumber(GetNumAutoQuestPopUps()) or 0
    for i = 1, count do addPopup(GetAutoQuestPopUp(i)) end
    for id in pairs(own) do
        -- A finished quest that left the log needs no hint any more.
        if C_QuestLog.GetLogIndexForQuestID(id) then addPopup(id, "COMPLETE") else own[id] = nil end
    end
    for i = np + 1, #popups do popups[i] = nil end
    return popups
end

-- "Fertige Quests automatisch entfernen": a watched quest that is complete leaves the watch list,
-- once per quest (tracked again by hand it stays). Auto-complete quests stay: they are handed in
-- from the tracker. Not for players in the new player experience (QuestUtil.CanRemoveQuestWatch).
function D.AutoUntrack()
    if not (C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.RemoveQuestWatch) then return end
    if C_PlayerInfo and C_PlayerInfo.IsPlayerNPERestricted and C_PlayerInfo.IsPlayerNPERestricted() == true then return end
    local watched, count = D.Watched()
    for i = 1, count do
        local id = watched[i]
        if not untracked[id] and C_QuestLog.IsComplete(id) == true then
            local index = C_QuestLog.GetLogIndexForQuestID(id)
            local info = index and C_QuestLog.GetInfo(index)
            if info and info.isAutoComplete ~= true then
                untracked[id] = true
                C_QuestLog.RemoveQuestWatch(id)
            end
        end
    end
end
