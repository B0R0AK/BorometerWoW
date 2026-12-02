local _, ns = ...
local L = ns.L

-- The Mythic+ panel of BoroUI's quest tracker ("Eigener Mythisch-Plus-Block", Scenario.lua decides
-- when): dungeon and keystone level (C_ChallengeMode.GetActiveKeystoneInfo, GetMapUIInfo), the
-- time of the run against the limits for +3, +2 and +1 (60, 80 and 100 % of the time limit, as
-- Blizzard's ChallengeMode block shows them), deaths with the time they cost (GetDeathCount) and
-- the affixes (GetAffixInfo). The scenario objectives with "Feindliche Streitkräfte" follow as the
-- tracker's first section (Scenario.lua).
--
-- Time: Blizzard reads GetWorldElapsedTime once per timer start and counts on in an OnUpdate. Here
-- the plain elapsed time is read at each layout and at WORLD_STATE_TIMER_START and counted on from
-- GetTime(); a one-second tick (ns.Scheduler) sets only the clock, the track and the colours of the
-- limits, and runs only while a run with a known time and limit is on and the panel shows.
--
-- Secret values (a run or a boss fight may keep them secret): nothing is computed or compared with
-- them. Level, dungeon name and deaths go to their texts as they are (SetText, SetFormattedText);
-- a secret elapsed time leaves the clock counting from the last plain one (or "–:––" without one);
-- a secret time limit leaves out the limits and the track.
local K = {}
ns.QuestTrackerKeystone = K
local Theme = ns.Theme
local C = Theme.color
local X = ns.QuestTrackerExtras
local R = ns.QuestTrackerRows

K.BOUNDS = { 0.6, 0.8, 1 }   -- +3, +2, +1
local run = { mapID = nil, base = nil, at = nil, final = nil }
K.run = run
local panel, tick
K.shown = false

-- "12:34" or "1:02:03" for plain seconds.
function K.Clock(sec)
    sec = math.max(0, math.floor(sec))
    local h, m, s = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

local function scan(...)
    local want = Enum and Enum.WorldElapsedTimerTypes and Enum.WorldElapsedTimerTypes.ChallengeMode or 1
    for i = 1, select("#", ...) do
        local id = X.Number((select(i, ...)))
        if id then
            local _, elapsed, kind = GetWorldElapsedTime(id)
            if ns.IsPlain(kind) and kind == want then
                if X.Number(elapsed) then run.base, run.at, run.final = elapsed, GetTime(), nil end
                return true
            end
        end
    end
    return false
end

function K.ReadTimer()
    if type(GetWorldElapsedTimers) ~= "function" or type(GetWorldElapsedTime) ~= "function" then return false end
    return scan(GetWorldElapsedTimers())
end

-- Plain seconds of the run, nil while unknown.
function K.Elapsed()
    if run.final then return run.final end
    if not run.base then return nil end
    return run.base + (GetTime() - run.at)
end

-- Reads the run; false outside Mythic+.
function K.Read()
    local CM = C_ChallengeMode
    local id = CM and CM.GetActiveChallengeMapID and CM.GetActiveChallengeMapID()
    if not (X.Number(id) and id > 0) then
        run.mapID = nil
        return false
    end
    if run.mapID ~= id then run.mapID, run.base, run.at, run.final = id, nil, nil, nil end
    run.name, run.limit = nil, nil
    if CM.GetMapUIInfo then
        local name, _, limit = CM.GetMapUIInfo(id)
        run.name, run.limit = name, X.Number(limit)
    end
    run.level, run.affixes = nil, nil
    if CM.GetActiveKeystoneInfo then
        local level, affixes = CM.GetActiveKeystoneInfo()
        run.level = level
        if type(affixes) == "table" and ns.IsPlain(affixes) and CM.GetAffixInfo then
            local names
            for _, a in ipairs(affixes) do
                local name = X.Number(a) and X.Text((CM.GetAffixInfo(a)))
                if name then names = names and (names .. " · " .. name) or name end
            end
            run.affixes = names
        end
    end
    run.deaths, run.lost = nil, nil
    if CM.GetDeathCount then run.deaths, run.lost = CM.GetDeathCount() end
    K.ReadTimer()
    return true
end

local function build(parent)
    local p = CreateFrame("Frame", nil, parent)
    p.name = Theme:Text(p, nil, C.text, "labelBold")
    p.name:SetJustifyH("LEFT")
    p.level = Theme:Display(p, "headline", C.gold)   -- the key's level: a number, gold
    p.level:SetJustifyH("RIGHT")
    p.clock = Theme:Display(p, "headline", C.text)
    p.limit = Theme:Display(p, "headline", C.dim)
    p.deaths = Theme:Text(p, nil, C.inkSoft, "label")
    p.deaths:SetJustifyH("RIGHT")
    p.lane = p:CreateTexture(nil, "BORDER")
    p.lane:SetTexture(Theme.bar)
    p.spur = p:CreateTexture(nil, "ARTWORK")
    p.spur:SetTexture(Theme.bar)
    p.marks, p.bounds = {}, {}
    for i = 1, 3 do
        local m = p:CreateTexture(nil, "OVERLAY")
        m:SetTexture(Theme.bar)
        m:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], 1)
        p.marks[i] = m
        p.bounds[i] = Theme:Text(p, nil, C.dim, "label")
    end
    p.affixes = Theme:Text(p, nil, C.dim, "label")
    p.affixes:SetJustifyH("LEFT")
    return p
end

local function ink(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

-- The parts that move with the time (also from the one-second tick).
function K.Tick()
    if not panel or not panel:IsShown() then return end
    local p, t, limit = panel, K.Elapsed(), run.limit
    p.clock:SetText(t and K.Clock(t) or "–:––")
    ink(p.clock, (t and limit and t > limit) and C.dim or C.text)
    if not (limit and limit > 0) then return end
    p.spur:SetWidth(math.max(1, p.laneW * math.min(1, (t or 0) / limit)))
    local current = false
    for i = 1, 3 do
        local passed = t and t > limit * K.BOUNDS[i]
        ink(p.bounds[i], passed and C.dimmer or (not current and C.text) or C.dim)
        if not passed then current = true end
    end
end

local function stopTick()
    if tick then
        ns.Scheduler:Cancel(tick)
        tick = nil
    end
end
function K.Ticking() return tick ~= nil end

-- Places the panel at `y` in `content`; returns the y below it. Place(nil) hides it.
function K.Place(content, o, width, y)
    local wanted = content and ns.QuestTrackerData.ScenarioWanted(o) and K.Read()
    if not wanted then
        if panel then panel:Hide() end
        stopTick()
        K.shown = false
        return y
    end
    panel = panel or build(content)
    local p, pad = panel, R.PAD
    local d = R.Density(o)
    local tSize, lSize = o.titleSize, o.lineSize
    local inner = width - 2 * pad
    R.Font(p.name, Theme.bodyBold, tSize, o.titleFont, o.titleEdge)
    R.Font(p.level, Theme.display, tSize + 2, nil, o.titleEdge)
    R.Font(p.clock, Theme.display, tSize + 4, nil, o.lineEdge)
    R.Font(p.limit, Theme.display, lSize, nil, o.lineEdge)
    R.Font(p.deaths, Theme.body, lSize, o.lineFont, o.lineEdge)
    R.Font(p.affixes, Theme.body, lSize, o.lineFont, o.lineEdge)
    local top = d.top + 1
    p.name:ClearAllPoints()
    p.name:SetPoint("TOPLEFT", p, "TOPLEFT", pad, -top)
    p.name:SetWidth(inner - 40)
    p.name:SetText(run.name or "")
    p.level:ClearAllPoints()
    p.level:SetPoint("TOPRIGHT", p, "TOPRIGHT", -pad, -top + 1)
    if run.level ~= nil then p.level:SetFormattedText("+%s", run.level) else p.level:SetText("") end
    local cy = -(top + tSize + d.title)
    p.clock:ClearAllPoints()
    p.clock:SetPoint("TOPLEFT", p, "TOPLEFT", pad, cy)
    p.limit:ClearAllPoints()
    p.limit:SetPoint("BOTTOMLEFT", p.clock, "BOTTOMRIGHT", 6, 1)
    p.limit:SetText(run.limit and ("/ " .. K.Clock(run.limit)) or "")
    -- Deaths: plain and none -> nothing; secret -> as they are.
    local deaths, lost = run.deaths, run.lost
    p.deaths:ClearAllPoints()
    p.deaths:SetPoint("TOPRIGHT", p, "TOPRIGHT", -pad, cy + 1)
    if X.Number(deaths) and X.Number(lost) then
        p.deaths:SetText(L("%d Tode · −%s"):format(deaths, K.Clock(lost)))
        p.deaths:SetShown(deaths > 0)
    elseif deaths ~= nil then
        p.deaths:SetFormattedText(L("Tode: %s"), deaths)
        p.deaths:Show()
    else
        p.deaths:Hide()
    end
    local ly = cy - (tSize + 4) - d.line
    local limit = run.limit
    local hasLimit = limit and limit > 0
    p.laneW = inner
    p.lane:SetShown(hasLimit)
    p.spur:SetShown(hasLimit)
    local h = -ly
    if hasLimit then
        local c = C.wellDeep
        p.lane:ClearAllPoints()
        p.lane:SetPoint("TOPLEFT", p, "TOPLEFT", pad, ly)
        p.lane:SetSize(inner, 3)
        p.lane:SetVertexColor(c[1], c[2], c[3], c[4])
        p.spur:ClearAllPoints()
        p.spur:SetPoint("TOPLEFT", p.lane, "TOPLEFT")
        p.spur:SetHeight(3)
        p.spur:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
        local by = ly - 3 - math.max(2, d.spurGap + 1)
        for i = 1, 3 do
            local m, b = p.marks[i], p.bounds[i]
            m:ClearAllPoints()
            m:SetPoint("TOPLEFT", p.lane, "TOPLEFT", math.floor(inner * K.BOUNDS[i]) - 1, 2)
            m:SetSize(1, 7)
            m:SetShown(i < 3)
            R.Font(b, Theme.body, lSize, o.lineFont, o.lineEdge)
            b:SetText(("+%d %s"):format(4 - i, K.Clock(limit * K.BOUNDS[i])))
            b:ClearAllPoints()
            if i == 1 then
                b:SetPoint("TOPLEFT", p, "TOPLEFT", pad, by)
            else
                b:SetPoint("LEFT", p.bounds[i - 1], "RIGHT", 10, 0)
            end
            b:Show()
        end
        h = -by + lSize + d.line
    else
        for i = 1, 3 do
            p.marks[i]:Hide()
            p.bounds[i]:Hide()
        end
    end
    p.affixes:ClearAllPoints()
    p.affixes:SetPoint("TOPLEFT", p, "TOPLEFT", pad, -h)
    p.affixes:SetWidth(inner)
    if run.affixes then
        p.affixes:SetText(run.affixes)
        p.affixes:Show()
        h = h + lSize + d.line
    else
        p.affixes:Hide()
    end
    h = h + d.top
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    p:SetSize(width, h)
    p:Show()
    K.shown = true
    K.Tick()
    -- The clock runs only while the time is known, the run not over, the limit known.
    if run.base and not run.final and hasLimit then
        tick = tick or ns.Scheduler:Every(1, K.Tick, K)
    else
        stopTick()
    end
    return y - h - d.questGap
end

-- The panel hides with the tracker or when it folds.
function K.Hide()
    if panel then panel:Hide() end
    stopTick()
    K.shown = false
end

function K.Enable()
    ns.Events:Register("WORLD_STATE_TIMER_START", K, function() K.ReadTimer() end)
    ns.Events:Register("WORLD_STATE_TIMER_STOP", K, function()
        local t = K.Elapsed()
        if t then run.final = t end
        stopTick()
    end)
    ns.Events:Register("CHALLENGE_MODE_START", K, function() run.base, run.at, run.final = nil, nil, nil end)
end

X.Events("WORLD_STATE_TIMER_START", "WORLD_STATE_TIMER_STOP", "CHALLENGE_MODE_DEATH_COUNT_UPDATED",
    "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "SCENARIO_CRITERIA_UPDATE", "SCENARIO_UPDATE")
