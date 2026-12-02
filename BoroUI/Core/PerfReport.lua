local ADDON, ns = ...

-- The report of /boro perf (Core/Perf.lua), into the chat: compact, a handful of lines. Only
-- numbers the profiler took itself, counts of BoroUI's frames, and Blizzard's own counters where
-- the client has them (read only).
local Perf = ns.Perf
-- Locale.lua loads after Core: the translation is looked up when a line is printed.
local function L(key) return ns.L(key) end

local function P(fmt, ...) ns.Debug.Print(L(fmt):format(...)) end

local function byMs(a, b) return a[2].ms > b[2].ms end
local function byCount(a, b) return a[2].n > b[2].n end

-- The first `max` labels of a kind (events or other sites) in the given order, as one line.
local function top(event, order, max, withMs)
    local list = {}
    for label, s in pairs(Perf.labels) do
        if s.event == event then list[#list + 1] = { label, s } end
    end
    table.sort(list, order)
    local parts = {}
    for i = 1, math.min(max, #list) do
        local label, s = list[i][1], list[i][2]
        if withMs then
            parts[i] = ("%s %.1f ms (%d×, max %.2f)"):format(label, s.ms, s.n, s.max)
        else
            parts[i] = ("%s %d×"):format(label, s.n)
        end
    end
    return #parts > 0 and table.concat(parts, ", ") or "–"
end

-- BoroUI's frames now: unit frames (shown), raid tiles (with a unit), aura containers.
function Perf.Counts()
    local OF = ns.OwnFramesModule
    local c = { frames = 0, shown = 0, tiles = 0, used = 0, built = 0, bound = 0 }
    if not (OF and OF.Frames) then return c end
    for _, f in pairs(OF.Frames()) do
        if f.managed then
            c.tiles = c.tiles + 1
            if f.unit and f.unit ~= "none" then c.used = c.used + 1 end
        else
            c.frames = c.frames + 1
            if f:IsShown() then c.shown = c.shown + 1 end
        end
    end
    if OF.AuraContainerCount then c.built, c.bound = OF.AuraContainerCount() end
    return c
end

-- Blizzard's addon profiler (12.x and Forever: C_AddOnProfiler, AddonList.lua reads it the same
-- way). Values as the client gives them; nil when it is off or missing.
local function profilerLine()
    local A, E = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if not (A and E and A.GetAddOnMetric and A.IsEnabled) then return nil end
    local ok, on = pcall(A.IsEnabled)
    if not ok or not ns.IsPlain(on) or not on then return nil end
    local parts = {}
    for _, m in ipairs({ { "RecentAverageTime", "zuletzt" }, { "SessionAverageTime", "Sitzung" },
        { "EncounterAverageTime", "Bosskampf" }, { "PeakTime", "Spitze" } }) do
        local ok2, v = pcall(A.GetAddOnMetric, ADDON, E[m[1]])
        if E[m[1]] and ok2 and ns.IsPlain(v) and type(v) == "number" then
            parts[#parts + 1] = ("%s %.3f"):format(L(m[2]), v)
        end
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

function Perf.Report()
    local run = Perf.run
    local now = debugprofilestop()
    local seconds = math.max(0.001, ((run.t1 or now) - run.t0) / 1000)
    local total, calls = Perf.Total()
    P("Messung %s: %.1f s, BoroUI %.1f ms in %d Aufrufen, %.2f ms/s", L(Perf.on and "läuft" or "beendet"), seconds,
        total, calls, total / seconds)
    P("Bereiche (ms · Aufrufe · Mittel · Maximum):")
    for _, name in ipairs(Perf.AREAS) do
        local a = Perf.areas[name]
        if a and a.n > 0 then
            ns.Debug.Print(("  %s %.1f · %d · %.3f · %.2f"):format(L(name), a.ms, a.n, a.ms / a.n, a.max))
        end
    end
    P("Ereignisse nach Zeit: %s", top(true, byMs, 6, true))
    P("Ereignisse nach Anzahl: %s", top(true, byCount, 6, false))
    P("Messstellen nach Zeit: %s", top(false, byMs, 6, true))
    local c = Perf.Counts()
    P("Fenster: %d Unitframes (%d sichtbar), %d Raid-Kacheln (%d belegt), Aura-Container %d gebaut, %d gebunden",
        c.frames, c.shown, c.tiles, c.used, c.built, c.bound)
    -- Memory: the whole Lua state (all addons share it) and, where the client counts per addon,
    -- BoroUI's own share. A running measurement compares with now.
    local mem1, own1 = run.mem1, run.own1
    if not mem1 then
        mem1 = collectgarbage("count")
        own1 = nil
    end
    if run.own0 and own1 then
        P("Speicher: Lua gesamt %+.0f KB, BoroUI %+.0f KB (jetzt %.0f KB)", mem1 - run.mem0, own1 - run.own0, own1)
    else
        P("Speicher: Lua gesamt %+.0f KB (alle Addons zusammen)", mem1 - run.mem0)
    end
    if run.cpu0 and run.cpu1 then
        P("Blizzards Zähler (scriptProfile): BoroUI %.1f ms, %.2f ms/s", run.cpu1 - run.cpu0, (run.cpu1 - run.cpu0) / seconds)
    end
    local line = profilerLine()
    if line then P("Blizzards Addon-Profiler, BoroUI je Bild in ms: %s", line) end
end
