local _, ns = ...

-- Who shows what, and when, around BoroUI's quest tracker: Blizzard's tracker in scenarios,
-- folding by itself, and the two slow ticks (time left, distances).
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
    -- Only inside an instance or a delve: the open world has scenario-like events too (and the
    -- camelot client may report one where there is none); there BoroUI's tracker stays.
    local inside = type(IsInInstance) == "function" and IsInInstance()
    local delve = C_PartyInfo and C_PartyInfo.IsDelveInProgress and yes(C_PartyInfo.IsDelveInProgress())
    if not yes(inside) and not delve then return false end
    if C_Scenario and C_Scenario.IsInScenario and yes(C_Scenario.IsInScenario()) then return true end
    if C_ChallengeMode then
        if C_ChallengeMode.IsChallengeModeActive and yes(C_ChallengeMode.IsChallengeModeActive()) then return true end
        -- A map ID, not just "something": outside a run the client may answer 0 instead of nil
        -- (reported 02.12.2026: BoroUI's tracker was gone in the open world).
        if C_ChallengeMode.GetActiveChallengeMapID then
            local id = C_ChallengeMode.GetActiveChallengeMapID()
            if ns.IsPlain(id) and type(id) == "number" and id > 0 then return true end
        end
    end
    if C_PartyInfo and C_PartyInfo.IsDelveInProgress and yes(C_PartyInfo.IsDelveInProgress()) then return true end
    return false
end

-- Should Blizzard's tracker show now instead of BoroUI's?
function Mode.Wanted()
    local o = cfg()
    -- The own scenario block (Scenario.lua) keeps BoroUI's tracker there.
    return o.enabled and o.hideBlizzard and o.keepBlizzardInScenario ~= false and not o.ownScenario
        and Mode.InScenario() or false
end

local function apply()
    local want = Mode.Wanted()
    local changed = want ~= Mode.yielded
    Mode.yielded = want
    local t = rawget(_G, "ObjectiveTrackerFrame")
    if t and cfg().enabled and cfg().hideBlizzard then
        if want then t:Show() else ns.HideBase(t) end
    end
    if changed and Mode.onChange then Mode.onChange() end
end

-- Switches between the two trackers when the place changed; in combat after its end.
function Mode.Sync()
    ns.Combat:Defer(apply)
end

-- Folding by itself (settings "Automatisch einklappen in"): in an instance, in arena and
-- battleground, in a boss fight. Only the tracker's own frames fold; a manual click on the fold
-- button wins until the place changes. Not saved: questtracker.collapsed stays the player's own.
Mode.auto, Mode.override, Mode.boss = false, false, false

local function context()
    local o = cfg()
    if o.collapseBoss and Mode.boss then return true end
    if type(IsInInstance) ~= "function" then return false end
    local inside, kind = IsInInstance()
    if not yes(inside) then return false end
    if kind == "pvp" or kind == "arena" then return o.collapsePvp == true end
    return o.collapseInstance == true
end

function Mode.UpdateAuto()
    local want = context()
    if want == Mode.auto then return end
    Mode.auto, Mode.override = want, false
    if Mode.onChange then Mode.onChange() end
end

function Mode.Collapsed(o)
    if Mode.auto then return not Mode.override end
    return o.collapsed and true or false
end

function Mode.Toggle(o)
    if Mode.auto then
        Mode.override = not Mode.override
    else
        o.collapsed = not o.collapsed
    end
end

local function place()
    Mode.Sync()
    Mode.UpdateAuto()
end

local EVENTS = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "SCENARIO_UPDATE", "SCENARIO_COMPLETED",
    "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "CHALLENGE_MODE_RESET" }

function Mode.Enable(onChange)
    Mode.onChange = onChange
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, Mode, place) end
    ns.Events:Register("ENCOUNTER_START", Mode, function()
        Mode.boss = true
        Mode.UpdateAuto()
    end)
    ns.Events:Register("ENCOUNTER_END", Mode, function()
        Mode.boss = false
        Mode.UpdateAuto()
    end)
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

-- Distances while walking (sort order "Nähe", "Entfernung zeigen"): every two seconds.
local distTick
function Mode.DistTick(on, fn)
    if on and not distTick then
        distTick = ns.Scheduler:Every(2, fn, Mode)
    elseif not on and distTick then
        ns.Scheduler:Cancel(distTick)
        distTick = nil
    end
end
function Mode.DistTicking() return distTick ~= nil end

-- Sort order "Nähe" and "Entfernung zeigen" while walking (a slow tick from Mode.DistTick, only
-- while one of them is on and the tracker is open): the distance texts are set in place; a layout
-- follows only when the order within a section changed or a text came or went.
function Mode.DistanceTick()
    local o = cfg()
    local Rows, Data = ns.QuestTrackerRows, ns.QuestTrackerData
    local byDistance, show = o.sort == "distance", o.showDistance
    local dirty, sec, last = false, nil, nil
    for _, r in ipairs(Rows.rows) do
        if r:IsShown() and r.kind == "quest" then
            local dist = Data.Distance(r.questID)
            if show and Rows.SetNote(r, Data.DistText(dist)) then dirty = true end
            if byDistance then
                if r.sec ~= sec then sec, last = r.sec, nil end
                local v = dist or math.huge
                if last and v < last then dirty = true end
                last = v
            end
        end
    end
    if dirty then ns.QuestTrackerModule.Request() end
end
