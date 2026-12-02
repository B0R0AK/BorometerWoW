local _, ns = ...
local L = ns.L

-- BoroUI's own scenario block (setting "Eigener Block für Szenario, Tiefe und Mythisch+", off by
-- default). Rule, one for all scenarios (Mode.InScenario: inside an instance or a delve):
--   * Blizzard's tracker shows there while "Blizzards Tracker in Szenarien behalten" is on and the
--     own block is off (the default, Mode.Wanted);
--   * BoroUI's block shows wherever BoroUI's tracker shows in a scenario and Blizzard's would not
--     show it: with the own block on (Blizzard's tracker is then hidden there too), or with
--     "behalten" off while BoroUI hides Blizzard's tracker. With Blizzard's tracker not hidden at
--     all (hideBlizzard off) only the own block's switch brings it, so nothing shows twice.
-- The block: the scenario's name as the head of the first section (above the pop-up hints) with
-- "Stufe x/y", one entry with the stage's title and its criteria as objectives (count and track,
-- weighted progress such as "Feindliche Streitkräfte" as percent); in Mythic+ the panel of
-- Keystone.lua stands above it and the section has no head of its own.
--
-- Secret values: criteria may be secret during a run or a boss fight. Nothing is compared or
-- computed with them; counts and percents go to the counter's text as they are
-- (string.format keeps them secret), a secret description becomes "Szenarioziel", a secret "completed"
-- counts as open.
local D = ns.QuestTrackerData
local X = ns.QuestTrackerExtras

local function yes(v) return ns.IsPlain(v) and v == true end

function D.ScenarioWanted(o)
    if not ns.QuestTrackerMode.InScenario() then return false end
    return o.ownScenario == true or (o.hideBlizzard ~= false and o.keepBlizzardInScenario == false)
end

local function criterion(q, c)
    local desc = X.Text(c.description) or L("Szenarioziel")
    local done = yes(c.completed)
    if yes(c.isWeightedProgress) then
        local obj = X.Objective(q, desc, done)
        obj.type = "progressbar"
        local pct = X.Number(c.quantity)
        if pct then
            obj.percent = math.max(0, math.min(100, math.floor(pct + 0.5)))
        elseif c.quantity ~= nil then
            obj.count = ("%s\194\160%%"):format(c.quantity)
        end
        return
    end
    local have, need = X.Number(c.quantity), X.Number(c.totalQuantity)
    if yes(c.isFormatted) then
        X.Objective(q, desc, done)
    elseif have and need then
        local bar = need > 1 and not done
        X.Objective(q, desc, done, bar and have or nil, bar and need or nil, X.Count(have, need))
    elseif c.quantity ~= nil and c.totalQuantity ~= nil then
        X.Objective(q, desc, done, nil, nil, ("%s/%s"):format(c.quantity, c.totalQuantity))
    else
        X.Objective(q, desc, done)
    end
end

local function fill(q)
    local SI = C_ScenarioInfo
    if not (SI and SI.GetScenarioInfo and SI.GetScenarioStepInfo and SI.GetCriteriaInfo) then return false end
    local info = SI.GetScenarioInfo()
    if type(info) ~= "table" then return false end
    local stages, current = X.Number(info.numStages), X.Number(info.currentStage)
    if not (stages and current and stages > 0 and current <= stages) then return false end
    local step = SI.GetScenarioStepInfo()
    step = type(step) == "table" and step or nil
    local name = X.Text(info.name)
    X.Fill(q, step and X.Text(step.title) or name or L("Szenario"))
    q.scHead = name or L("Szenario")
    q.scNote = stages > 1 and L("Stufe %d/%d"):format(current, stages) or nil
    local n = step and X.Number(step.numCriteria) or 0
    for i = 1, n do
        local c = SI.GetCriteriaInfo(i)
        if type(c) == "table" then criterion(q, c) end
    end
    if n == 0 and step and step.weightedProgress ~= nil then
        criterion(q, { description = step.description, isWeightedProgress = true, quantity = step.weightedProgress })
    end
    return X.Done(q)
end

-- The kind: no click, no menu (the stage has no page to open).
X.Kind("scenario", { refresh = fill })

-- The scenario's entry for the first section, nil when the block is not wanted or there is none.
-- It has a pool slot of its own (-1), outside the slots of the list.
function D.Scenario(o)
    if not D.ScenarioWanted(o) then return nil end
    local info = C_ScenarioInfo and C_ScenarioInfo.GetScenarioInfo and C_ScenarioInfo.GetScenarioInfo()
    local id = type(info) == "table" and X.Number(info.scenarioID) or 1
    local q = D.Entry(-1, id, "scenario")
    if not fill(q) then return nil end
    local CM = C_ChallengeMode
    local map = CM and CM.GetActiveChallengeMapID and X.Number(CM.GetActiveChallengeMapID())
    q.scKeystone = map ~= nil and map > 0
    return q
end
