local _, ns = ...

-- Data of the quest tracker: watched quests, filtered and sorted. Lists and entries are reused;
-- numbers are checked with ns.IsPlain.
local D = {}
ns.QuestTrackerData = D

local ids, list, pool = {}, {}, {}
D.watchCount = 0   -- watched quests of the last D.Quests call, before the filters

local function plainNumber(v) return type(v) == "number" and ns.IsPlain(v) and v or nil end
D.Number = plainNumber

-- The watch list into the scratch list `ids`; returns it and its length.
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

-- Distance to a quest in yards, or nil.
function D.Distance(id)
    if not (C_QuestLog and C_QuestLog.GetDistanceSqToQuest) then return nil end
    local sq = plainNumber(C_QuestLog.GetDistanceSqToQuest(id))
    if not sq or sq < 0 then return nil end
    return math.sqrt(sq)
end

-- The client's wording for a range.
function D.DistText(dist)
    if not dist then return nil end
    local n = dist >= 1000 and ("%.1fk"):format(dist / 1000) or ("%d"):format(math.floor(dist + 0.5))
    local fmt = rawget(_G, "IN_GAME_NAVIGATION_RANGE")
    if type(fmt) == "string" and fmt:find("%%[ds]") then return fmt:format(n) end
    return ns.L("%s m"):format(n)
end

-- Kind of a quest by its tag: "dungeon" | "raid" | "group" | false. A quest keeps its tag.
local TAGS = { [81] = "dungeon", [85] = "dungeon", [62] = "raid", [88] = "raid", [89] = "raid", [1] = "group" }
function D.Tag(id, info)
    local t = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(id)
    local tagID = type(t) == "table" and plainNumber(t.tagID)
    if tagID and TAGS[tagID] then return TAGS[tagID] end
    local group = info and plainNumber(info.suggestedGroup)
    return group and group > 1 and "group" or false
end

-- Refreshers of entries that are no log quest, by kind.
D.RefreshKind = {}

-- Reads a quest's log info again; false when it left the log.
function D.Refresh(q)
    if q.kind ~= "quest" then
        local fn = D.RefreshKind[q.kind]
        return fn and fn(q) or false
    end
    local index = C_QuestLog.GetLogIndexForQuestID(q.id)
    local info = index and C_QuestLog.GetInfo(index)
    if not info then return false end
    q.index, q.info, q.level = index, info, plainNumber(info.level) or 0
    if q.tag == nil then q.tag = D.Tag(q.id, info) end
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

-- A reused pool entry (slot i), cleared.
function D.Entry(i, id, kind)
    local q = pool[i]
    if not q then
        q = {}
        pool[i] = q
    end
    q.id, q.kind, q.dist, q.note, q.percent, q.auto = id, kind, nil, nil, nil, nil
    q.extra, q.objectives, q.sub, q.tag = nil, nil, nil, nil  -- pooled: the tag is read again
    return q
end

-- Watched quests by the settings `o`. The list is reused: read it before the next call.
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

-- Percent of a progress bar objective, or nil.
function D.Percent(id)
    if type(GetQuestProgressBarPercent) ~= "function" then return nil end
    local p = plainNumber(GetQuestProgressBarPercent(id))
    return p and math.max(0, math.min(100, math.floor(p + 0.5))) or nil
end

-- Is this a finished auto-complete quest (handed in from the tracker)?
function D.AutoComplete(q)
    if q.kind ~= "quest" or q.info.isAutoComplete ~= true then return false end
    return C_QuestLog.IsComplete ~= nil and C_QuestLog.IsComplete(q.id) == true
end

-- Auto quest pop-ups, from the client's list and from QUEST_AUTOCOMPLETE.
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
-- A quest left the log: forget its hint and mark.
function D.Forget(id)
    if id ~= nil and ns.IsPlain(id) then own[id], untracked[id] = nil, nil end
end
-- Drops a pop-up after its click.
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
        -- A finished quest that left the log needs no hint.
        if C_QuestLog.GetLogIndexForQuestID(id) then addPopup(id, "COMPLETE") else own[id] = nil end
    end
    for i = np + 1, #popups do popups[i] = nil end
    return popups
end

-- Removes finished quests from the watch list, once per quest; not auto-complete quests, not in the
-- new player experience.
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
