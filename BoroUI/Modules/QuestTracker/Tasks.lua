local _, ns = ...
local L = ns.L

-- World quests and bonus objectives for BoroUI's quest tracker (Blizzard's tracker is hidden, so
-- its World Quest and Bonus Objective modules do not show). Read like Blizzard's
-- BonusObjectiveTracker and WorldQuestObjectiveTracker do: the task quests of the area the player
-- stands in (GetTasksTable, GetTaskInfo) and the watched world quests
-- (C_QuestLog.GetNumWorldQuestWatches); time left from C_TaskQuest.GetQuestTimeLeftSeconds.
-- Everything comes and goes with the quest events the tracker already follows; only the time left
-- needs a slow tick (Mode.lua).
local D = ns.QuestTrackerData
local num = D.Number

local world, bonus, seen = {}, {}, {}
local slot = 0

local function isWorld(id) return C_QuestLog.IsWorldQuest ~= nil and C_QuestLog.IsWorldQuest(id) == true end
local function isWatched(id) return C_QuestLog.GetQuestWatchType ~= nil and C_QuestLog.GetQuestWatchType(id) ~= nil end

-- "2 Std", "35 Min": short, for the quiet note beside the title.
function D.TimeText(sec)
    sec = num(sec)
    if not sec or sec <= 0 then return nil end
    if sec >= 86400 then return L("%d T"):format(math.floor(sec / 86400)) end
    if sec >= 3600 then return L("%d Std"):format(math.floor(sec / 3600)) end
    return L("%d Min"):format(math.max(1, math.floor(sec / 60)))
end

local function title(id, taskName)
    if type(taskName) == "string" and taskName ~= "" then return taskName end
    local t = C_TaskQuest and C_TaskQuest.GetQuestInfoByQuestID and C_TaskQuest.GetQuestInfoByQuestID(id)
    if type(t) ~= "string" or t == "" then t = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id) end
    return type(t) == "string" and t ~= "" and t or nil
end

-- Fills a task entry; false when the client knows no name for it (data not loaded yet).
local function fill(q, taskName)
    local t = title(q.id, taskName)
    if not t then return false end
    q.taskInfo = q.taskInfo or {}
    q.taskInfo.title, q.taskInfo.level = t, 0
    q.info, q.level, q.order = q.taskInfo, 0, 0
    q.index = C_QuestLog.GetLogIndexForQuestID(q.id)
    if q.kind == "world" and C_TaskQuest and C_TaskQuest.GetQuestTimeLeftSeconds then
        q.note = D.TimeText(C_TaskQuest.GetQuestTimeLeftSeconds(q.id))
    end
    return true
end

-- Frozen layout in combat (QuestTracker.lua): the task again, false when it is over.
function D.RefreshTask(q)
    local active = (C_TaskQuest and C_TaskQuest.IsActive and C_TaskQuest.IsActive(q.id) == true)
        or (C_QuestLog.IsOnQuest ~= nil and C_QuestLog.IsOnQuest(q.id) == true)
    return active and fill(q) or false
end
D.RefreshKind.world, D.RefreshKind.bonus = D.RefreshTask, D.RefreshTask

local function add(into, n, id, kind, taskName)
    if seen[id] then return n end
    slot = slot + 1
    local q = D.Entry(slot, id, kind)
    if not fill(q, taskName) then
        slot = slot - 1
        return n
    end
    seen[id] = true
    n = n + 1
    into[n] = q
    return n
end

local function trim(t, n) for i = n + 1, #t do t[i] = nil end end

-- World quests (in the area first, then the watched ones) and bonus objectives of the area.
-- Call after D.Quests: the entries come from the same pool, behind the quests.
function D.Tasks(o)
    wipe(seen)
    slot = D.poolUsed or 0
    local nw, nb = 0, 0
    if not C_QuestLog then return world, bonus end
    local wantWorld, wantBonus = o.showWorld ~= false, o.showBonus ~= false
    local tasks = (wantWorld or wantBonus) and type(GetTasksTable) == "function" and GetTasksTable() or nil
    if type(tasks) == "table" and type(GetTaskInfo) == "function" then
        for i = 1, #tasks do
            local id = tasks[i]
            if type(id) == "number" and ns.IsPlain(id) and not isWatched(id) then
                local inArea, _, numObjectives, taskName = GetTaskInfo(id)
                if inArea == true and numObjectives then
                    if isWorld(id) then
                        if wantWorld then nw = add(world, nw, id, "world", taskName) end
                    elseif wantBonus then
                        nb = add(bonus, nb, id, "bonus", taskName)
                    end
                end
            end
        end
    end
    if wantWorld and C_QuestLog.GetNumWorldQuestWatches and C_QuestLog.GetQuestIDForWorldQuestWatchIndex then
        for i = 1, num(C_QuestLog.GetNumWorldQuestWatches()) or 0 do
            local id = C_QuestLog.GetQuestIDForWorldQuestWatchIndex(i)
            if type(id) == "number" and ns.IsPlain(id) then nw = add(world, nw, id, "world") end
        end
    end
    trim(world, nw)
    trim(bonus, nb)
    D.poolUsed = slot  -- the sections after these take their entries behind them
    return world, bonus
end
