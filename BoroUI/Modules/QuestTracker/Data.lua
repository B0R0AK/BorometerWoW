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

-- Reads a quest's log info again into its entry; false when the quest left the log.
function D.Refresh(q)
    if q.kind ~= "quest" then return D.RefreshTask and D.RefreshTask(q) or false end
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
