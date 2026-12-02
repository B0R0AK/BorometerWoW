local _, ns = ...

-- The numbers behind the experience bar (02.12.2026, wish: "EP durch abgeschlossene Quests"):
-- XP of quests in the log, the level after turning them in, XP of this session, XP per hour and
-- the time to the next level. Every API value goes through ns.IsPlain before Lua does arithmetic
-- or a comparison with it; a secret value makes the result nil (the bar then leaves the extra out).
-- Sources (Forever 1.60.1, Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua and the
-- Mainline code Forever loads): C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetInfo (isHeader,
-- isHidden, isBounty, questID), C_QuestLog.ReadyForTurnIn, C_QuestLog.IsComplete, the global
-- GetQuestLogRewardXP(questID) (QuestUtils.lua, AlertFrames.lua), HaveQuestRewardData and
-- C_TaskQuest.RequestPreloadRewardData (WorldMapFrame.lua).
local D = {}
ns.XPData = D

local function num(v)
    if ns.IsPlain(v) and type(v) == "number" and v == v then return v end
end
D.Num = num
-- A plain true; a secret or missing flag counts as false.
local function flag(v) return ns.IsPlain(v) and v == true end

-- Quest XP, cached: written by D.Scan only (QUEST_LOG_UPDATE is throttled through D.Request).
D.quest = { done = 0, all = 0, doneN = 0, allN = 0 }
D.scans = 0
local asked = {}  -- reward data requested once per quest and session

local function complete(Q, id)
    if Q.ReadyForTurnIn and flag((Q.ReadyForTurnIn(id))) then return true end
    return Q.IsComplete and flag((Q.IsComplete(id))) or false
end

local function rewardXP(id)
    if HaveQuestRewardData and not flag((HaveQuestRewardData(id))) and not asked[id]
        and C_TaskQuest and C_TaskQuest.RequestPreloadRewardData then
        asked[id] = true
        C_TaskQuest.RequestPreloadRewardData(id)
    end
    return num((GetQuestLogRewardXP(id))) or 0
end

-- done: quests ready to turn in; all: every quest in the log with an XP reward (done included).
function D.Scan()
    local q = D.quest
    q.done, q.all, q.doneN, q.allN = 0, 0, 0, 0
    D.scans = D.scans + 1
    local Q = C_QuestLog
    if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo and GetQuestLogRewardXP) then return q end
    local n = num((Q.GetNumQuestLogEntries())) or 0
    for i = 1, n do
        local info = Q.GetInfo(i)
        if info and not flag(info.isHeader) and not flag(info.isHidden) and not flag(info.isBounty) then
            local id = num(info.questID)
            local xp = id and rewardXP(id) or 0
            if xp > 0 then
                q.all, q.allN = q.all + xp, q.allN + 1
                if complete(Q, id) then q.done, q.doneN = q.done + xp, q.doneN + 1 end
            end
        end
    end
    return q
end

-- One scan per burst: QUEST_LOG_UPDATE comes many times a second while questing.
D.DELAY = 0.5
local pending = false
function D.Request(after)
    if pending then return false end
    pending = true
    ns.Scheduler:After(D.DELAY, function()
        pending = false
        D.Scan()
        if after then after() end
    end)
    return true
end

-- Level after adding `add` XP. Only the size of the current level is known (UnitXPMax); past it
-- the result is the next level with the XP over it and no percent. `more` is true when the XP
-- over is at least a whole current level: then it may be more than one level (shown as "X+").
local after = {}
function D.After(cur, max, level, add)
    cur, max, level, add = num(cur), num(max), num(level), num(add) or 0
    if not (cur and max and level) or max <= 0 then return nil end
    local total = cur + add
    after.level, after.pct, after.over, after.more = level, nil, nil, false
    if total < max then
        after.pct = total / max * 100
    else
        after.level = level + 1
        after.over = total - max
        after.more = after.over >= max
    end
    return after
end

-- This session (never saved): the XP gained since login or the last reset.
D.session = { start = nil, gained = 0, lastCur = nil, lastMax = nil }
-- Returns the XP gained since the last call (0 for the first), nil with a secret value.
function D.Track(cur, max, now)
    cur, max = num(cur), num(max)
    if not (cur and max) then return nil end
    local s = D.session
    if not s.start then s.start = now end
    local d = 0
    if s.lastCur then
        d = cur - s.lastCur
        if d < 0 and s.lastMax then d = s.lastMax - s.lastCur + cur end  -- a level up in between
        if d > 0 then s.gained = s.gained + d else d = 0 end
    end
    s.lastCur, s.lastMax = cur, max
    return d
end

function D.ResetSession(now)
    local s = D.session
    s.start, s.gained = now, 0
end

-- XP per hour; a pace from less than a minute would read as nonsense, so the clock counts at
-- least 60 seconds.
function D.PerHour(now)
    local s = D.session
    if not s.start or s.gained <= 0 then return nil end
    return s.gained / math.max(60, now - s.start) * 3600
end

-- Seconds to the next level at this pace (nil without a pace or with secret values).
function D.Eta(cur, max, now)
    cur, max = num(cur), num(max)
    local rate = D.PerHour(now)
    if not (cur and max and rate) or rate <= 0 then return nil end
    return math.max(0, max - cur) / rate * 3600
end

-- "1 h 05 min", "12 min", "< 1 min": the same in both languages.
function D.Duration(sec)
    if not sec then return nil end
    local m = math.floor(sec / 60 + 0.5)
    if m < 1 then return "< 1 min" end
    if m < 60 then return ("%d min"):format(m) end
    return ("%d h %02d min"):format(math.floor(m / 60), m % 60)
end
