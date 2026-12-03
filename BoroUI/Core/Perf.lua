local ADDON, ns = ...

-- /boro perf: a light profiler for BoroUI's own code. Off by default, and then free: nothing in
-- a hot path asks "is the profiler on". Measuring works by swapping function pointers at the few
-- central places the code is dispatched from (sites): on start every site's function is replaced
-- by a timed wrapper, on stop the original goes back.
--   Perf:Site(area, label, get, set)   a local function (get returns it, set replaces it)
--   Perf:Field(area, label, tbl, key)  a function in a table field
--   Perf:Scripts(area, script, each)   a script handler on a set of frames (each(visit) lists them)
--   ns.Events / ns.Scheduler           their own measured dispatch (SetProfiler)
-- Secret values: the profiler never looks at an argument. Wrappers pass "..." through untouched;
-- the only thing read is the event name (always a plain string) and the clock (debugprofilestop).
-- Nested sites: every site keeps its own (inclusive) numbers; the areas and the total only count
-- the outermost one, so nothing is counted twice. The report: Core/PerfReport.lua.
local Perf = { on = false }
ns.Perf = Perf

local AREAS = { "Unitframes", "Raid", "Auren", "Tracker", "Meter", "Skins", "Sonstiges" }
Perf.AREAS = AREAS
local OTHER = "Sonstiges"
local MODULE_AREA = { OwnFrames = "Unitframes", UnitFrames = "Unitframes", CastBar = "Unitframes",
    PlayerAuras = "Auren", QuestTracker = "Tracker", DamageMeterSkin = "Meter", MeterVisibility = "Meter",
    Skins = "Skins" }

-- Owners of event listeners and scheduler tasks: a module by its name, anything else by a tag.
local tagged = setmetatable({}, { __mode = "k" })
function Perf.Tag(owner, area)
    if owner ~= nil then tagged[owner] = area end
    return owner
end
local function areaOf(owner)
    local a = tagged[owner]
    if a then return a end
    if type(owner) == "table" then
        a = MODULE_AREA[rawget(owner, "name") or false]
        if a then return a end
    end
    return OTHER
end
Perf.AreaOf = areaOf

-- Numbers ---------------------------------------------------------------------------------------
local clock = debugprofilestop
local areas, labels = {}, {}
local depth, total, calls = 0, 0, 0
local run = { t0 = 0, t1 = 0, mem0 = 0, mem1 = 0 }
Perf.run, Perf.areas, Perf.labels = run, areas, labels

local function record(area, label, ms, isEvent)
    -- A handler that stopped the profiler itself is not booked any more.
    if not Perf.on then return end
    local s = labels[label]
    if not s then
        s = { n = 0, ms = 0, max = 0, event = isEvent and true or false }
        labels[label] = s
    end
    s.n, s.ms = s.n + 1, s.ms + ms
    if ms > s.max then s.max = ms end
    if depth > 0 then return end
    local a = areas[area]
    if not a then
        a = { n = 0, ms = 0, max = 0 }
        areas[area] = a
    end
    a.n, a.ms = a.n + 1, a.ms + ms
    if ms > a.max then a.max = ms end
    total, calls = total + ms, calls + 1
end

function Perf.Total() return total, calls end

-- Timed wrappers --------------------------------------------------------------------------------
-- pcall keeps the depth right when the wrapped function raises; the error goes on as before.
local function finish(area, label, isEvent, t0, ok, ...)
    if depth > 0 then depth = depth - 1 end
    record(area, label, clock() - t0, isEvent)
    if not ok then error((...), 0) end
    return ...
end

local function timed(area, label, fn)
    return function(...)
        local t0 = clock()
        depth = depth + 1
        return finish(area, label, false, t0, pcall(fn, ...))
    end
end

-- A script handler: the area may depend on the frame, the label is the event (OnEvent) or fixed.
local function timedScript(area, label, fn)
    local byFrame = type(area) == "function"
    return function(self, event, ...)
        local t0 = clock()
        depth = depth + 1
        return finish(byFrame and area(self) or area, label or event, label == nil, t0, pcall(fn, self, event, ...))
    end
end

-- The measured dispatch of ns.Events and ns.Scheduler calls these two around every handler.
local function before()
    depth = depth + 1
    return clock()
end
local function afterEvent(owner, event, t0)
    if depth > 0 then depth = depth - 1 end
    record(areaOf(owner), event, clock() - t0, true)
end
local function afterTask(owner, _, t0)
    if depth > 0 then depth = depth - 1 end
    record(areaOf(owner), "Scheduler", clock() - t0, false)
end

-- Sites -----------------------------------------------------------------------------------------
local sites, scriptSites = {}, {}

function Perf:Site(area, label, get, set)
    local s = { area = area, label = label, get = get, set = set }
    sites[#sites + 1] = s
    if self.on then
        s.orig = get()
        if type(s.orig) == "function" then set(timed(area, label, s.orig)) end
    end
    return s
end

function Perf:Field(area, label, tbl, key)
    return self:Site(area, label, function() return tbl[key] end, function(fn) tbl[key] = fn end)
end

-- each(visit): calls visit(frame) for every frame whose `script` handler is to be measured.
-- label nil: the handler's second argument (the event name) is the label.
function Perf:Scripts(area, script, each, label)
    local s = { area = area, script = script, each = each, label = label, orig = setmetatable({}, { __mode = "k" }),
        wrapped = setmetatable({}, { __mode = "k" }) }
    scriptSites[#scriptSites + 1] = s
    if self.on then Perf._swapScripts(s, true) end
    return s
end

local function swapScripts(s, on)
    local wrappers = {}  -- one wrapper per distinct handler, not per frame
    s.each(function(f)
        if on then
            local fn = f:GetScript(s.script)
            if type(fn) == "function" and not s.orig[f] then
                local w = wrappers[fn]
                if not w then
                    w = timedScript(s.area, s.label, fn)
                    wrappers[fn] = w
                end
                s.orig[f], s.wrapped[f] = fn, w
                f:SetScript(s.script, w)
            end
        elseif s.orig[f] then
            -- Only when the wrapper is still in place (the frame may have got another handler).
            if f:GetScript(s.script) == s.wrapped[f] then f:SetScript(s.script, s.orig[f]) end
            s.orig[f], s.wrapped[f] = nil, nil
        end
    end)
end
Perf._swapScripts = swapScripts

local function swapAll(on)
    for _, s in ipairs(sites) do
        if on then
            s.orig = s.get()
            if type(s.orig) == "function" then s.set(timed(s.area, s.label, s.orig)) else s.orig = nil end
        elseif s.orig then
            s.set(s.orig)
            s.orig = nil
        end
    end
    for _, s in ipairs(scriptSites) do ns.Debug.Guard("Perf", swapScripts, s, on) end
    ns.Events:SetProfiler(on and before or nil, on and afterEvent or nil)
    ns.Scheduler:SetProfiler(on and before or nil, on and afterTask or nil)
end

-- Start, stop, reset ----------------------------------------------------------------------------
local function memory()
    local lua = collectgarbage("count")
    local own
    if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage then
        pcall(UpdateAddOnMemoryUsage)
        local ok, v = pcall(GetAddOnMemoryUsage, ADDON)
        if ok and ns.IsPlain(v) then own = v end
    end
    return lua, own
end

-- Blizzard's own CPU counter per addon; only with the CVar scriptProfile (costs frame time itself).
local function blizzardCPU()
    if not (GetAddOnCPUUsage and UpdateAddOnCPUUsage and GetCVar) then return nil end
    if GetCVar("scriptProfile") ~= "1" then return nil end
    pcall(UpdateAddOnCPUUsage)
    local ok, v = pcall(GetAddOnCPUUsage, ADDON)
    return ok and ns.IsPlain(v) and v or nil
end

function Perf.Reset()
    wipe(areas)
    wipe(labels)
    total, calls, depth = 0, 0, 0
    run.t0 = clock()
    run.t1 = nil
    run.mem0, run.own0 = memory()
    run.mem1, run.own1 = nil, nil
    run.cpu0, run.cpu1 = blizzardCPU(), nil
    run.measured = Perf.on
end

function Perf.Start()
    if Perf.on then return false end
    Perf.on = true
    Perf.Reset()
    swapAll(true)
    return true
end

function Perf.Stop()
    if not Perf.on then return false end
    swapAll(false)
    Perf.on = false
    depth = 0
    run.t1 = clock()
    run.mem1, run.own1 = memory()
    run.cpu1 = blizzardCPU()
    return true
end

-- /boro perf combat: armed, measures from PLAYER_REGEN_DISABLED to PLAYER_REGEN_ENABLED and
-- reports after each fight until switched off again.
local watch = {}
function Perf.SetCombat(on)
    Perf.combat = on and true or false
    if not on then
        ns.Events:Unregister("PLAYER_REGEN_DISABLED", watch)
        ns.Events:Unregister("PLAYER_REGEN_ENABLED", watch)
        return
    end
    ns.Events:Register("PLAYER_REGEN_DISABLED", watch, function() Perf.Start() end)
    ns.Events:Register("PLAYER_REGEN_ENABLED", watch, function()
        if Perf.Stop() then Perf.Report() end
    end)
end

function Perf.Command(arg)
    local P, L = ns.Debug.Print, ns.L
    local rec = ns.PerfLog and ns.PerfLog.Recording()
    if rec and (arg == "start" or arg == "stop" or arg == "toggle" or arg == "reset" or arg == "combat") then
        P("Eine Aufzeichnung läuft (/boro perf record beendet sie). Solange gilt nur der Bericht ohne Zusatz.")
    elseif arg == "start" then
        if Perf.Start() then P("Messung läuft. /boro perf stop beendet sie, /boro perf zeigt den Stand.")
        else P("Die Messung läuft schon.") end
    elseif arg == "toggle" then
        -- The button on the page "Werkzeuge": start, then stop with the report.
        Perf.Command(Perf.on and "stop" or "start")
    elseif arg == "stop" then
        if Perf.Stop() then Perf.Report() else P("Es läuft keine Messung. /boro perf start beginnt eine.") end
    elseif arg == "reset" then
        Perf.Reset()
        P(Perf.on and "Messwerte gelöscht, die Messung läuft weiter." or "Messwerte gelöscht.")
    elseif arg == "combat" then
        Perf.SetCombat(not Perf.combat)
        P(Perf.combat and "Kampfmessung an: BoroUI misst jeden Kampf und meldet danach. Noch einmal /boro perf combat schaltet sie aus."
            or "Kampfmessung aus.")
    elseif arg == nil or arg == "" then
        if run.measured then Perf.Report() else
            P("Noch nichts gemessen. /boro perf start beginnt, /boro perf stop beendet und zeigt den Bericht; /boro perf combat misst jeden Kampf.")
        end
    elseif ns.PerfLog and ns.PerfLog.Command(arg) then
        return
    else
        P(L("/boro perf start | stop | reset | combat | record | export | clear – ohne Zusatz: Bericht"))
    end
end

Perf._sites, Perf._scriptSites = sites, scriptSites  -- tests
function Perf._depth() return depth end
