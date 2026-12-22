local _, ns = ...

-- Which tracker shows (Blizzard's in scenarios), folding by itself, slow ticks. Taint: Blizzard's
-- tracker is only shown or hidden as a whole, via ns.Combat:Defer.
local Mode = {}
ns.QuestTrackerMode = Mode

local function cfg() return ns.Config:Get("questtracker") end

Mode.yielded = false   -- applied state: Blizzard's tracker shows, BoroUI's is hidden

local function yes(v) return ns.IsPlain(v) and v == true end

function Mode.InScenario()
    -- Only inside an instance or a delve.
    local inside = type(IsInInstance) == "function" and IsInInstance()
    local delve = C_PartyInfo and C_PartyInfo.IsDelveInProgress and yes(C_PartyInfo.IsDelveInProgress())
    if not yes(inside) and not delve then return false end
    if C_Scenario and C_Scenario.IsInScenario and yes(C_Scenario.IsInScenario()) then return true end
    if C_ChallengeMode then
        if C_ChallengeMode.IsChallengeModeActive and yes(C_ChallengeMode.IsChallengeModeActive()) then return true end
        -- Needs a real map ID: the client may answer 0 instead of nil.
        if C_ChallengeMode.GetActiveChallengeMapID then
            local id = C_ChallengeMode.GetActiveChallengeMapID()
            if ns.IsPlain(id) and type(id) == "number" and id > 0 then return true end
        end
    end
    if C_PartyInfo and C_PartyInfo.IsDelveInProgress and yes(C_PartyInfo.IsDelveInProgress()) then return true end
    return false
end

-- Should Blizzard's tracker show instead of BoroUI's?
function Mode.Wanted()
    local o = cfg()
    -- The own scenario block keeps BoroUI's tracker.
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

-- Switches between the trackers; in combat after its end.
function Mode.Sync()
    ns.Combat:Defer(apply)
end

-- Folding by itself (instance, PvP, boss); a manual click wins until the place changes. Not saved.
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

-- Slow tick for the time left of world quests.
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

-- Distance tick, every two seconds.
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

-- Sets the distance texts in place; a layout only when the order or a text changed.
function Mode.DistanceTick()
    local o = cfg()
    local Rows, Data = ns.QuestTrackerRows, ns.QuestTrackerData
    local byDistance, show = o.sort == "distance", o.showDistance
    local dirty, sec, last = false, nil, nil
    for _, r in ipairs(Rows.rows) do
        if r:IsShown() and r.kind == "quest" then
            local dist = Data.Distance(r.questID)
            local text = Data.DistText(dist)
            -- The distance over the next quest (look "Fokus") stands without the switch too.
            if text and r.capNote:IsShown() then r.capNote:SetText(text) end
            if show and Rows.SetNote(r, text) then dirty = true end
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
