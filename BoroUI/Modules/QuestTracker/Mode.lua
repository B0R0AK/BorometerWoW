local _, ns = ...

-- Who shows what, and when, around BoroUI's quest tracker.
--
-- Scenarios (setting "Blizzards Tracker in Szenarien behalten", on by default): BoroUI's tracker
-- has no scenario block (stages, timers, Mythic+ affixes, delve tiers live in Blizzard's
-- ScenarioObjectiveTracker and its widgets). In a scenario, a delve, a dungeon with scenario
-- objectives and Mythic+ Blizzard's tracker shows and BoroUI's steps aside; everywhere else it is
-- the other way round. Blizzard's modules are not re-parented or re-anchored (taint): its tracker
-- frame is only shown or hidden as a whole, out of combat (ns.Combat:Defer).
local Mode = {}
ns.QuestTrackerMode = Mode

local function cfg() return ns.Config:Get("questtracker") end

Mode.yielded = false   -- applied state: Blizzard's tracker shows, BoroUI's is hidden

local function yes(v) return ns.IsPlain(v) and v == true end

function Mode.InScenario()
    if C_Scenario and C_Scenario.IsInScenario and yes(C_Scenario.IsInScenario()) then return true end
    if C_ChallengeMode then
        if C_ChallengeMode.IsChallengeModeActive and yes(C_ChallengeMode.IsChallengeModeActive()) then return true end
        if C_ChallengeMode.GetActiveChallengeMapID and C_ChallengeMode.GetActiveChallengeMapID() ~= nil then return true end
    end
    if C_PartyInfo and C_PartyInfo.IsDelveInProgress and yes(C_PartyInfo.IsDelveInProgress()) then return true end
    return false
end

-- Should Blizzard's tracker show now instead of BoroUI's?
function Mode.Wanted()
    local o = cfg()
    return o.enabled and o.hideBlizzard and o.keepBlizzardInScenario ~= false and Mode.InScenario() or false
end

local function apply()
    local want = Mode.Wanted()
    local changed = want ~= Mode.yielded
    Mode.yielded = want
    local t = rawget(_G, "ObjectiveTrackerFrame")
    if t and cfg().enabled and cfg().hideBlizzard then
        if want then t:Show() else t:Hide() end
    end
    if changed and Mode.onChange then Mode.onChange() end
end

-- Switches between the two trackers when the place changed; in combat after its end.
function Mode.Sync()
    ns.Combat:Defer(apply)
end

local EVENTS = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "SCENARIO_UPDATE", "SCENARIO_COMPLETED",
    "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "CHALLENGE_MODE_RESET" }

function Mode.Enable(onChange)
    Mode.onChange = onChange
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, Mode, Mode.Sync) end
end

-- Time left of world quests: a slow tick while one shows (nothing else in the tracker polls).
local tick
function Mode.TimeTick(on, fn)
    if on and not tick then
        tick = ns.Scheduler:Every(30, fn, Mode)
    elseif not on and tick then
        ns.Scheduler:Cancel(tick)
        tick = nil
    end
end
function Mode.Ticking() return tick ~= nil end
