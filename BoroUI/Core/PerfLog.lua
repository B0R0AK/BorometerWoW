local ADDON, ns = ...

-- /boro perf record: a recording over a whole play session, kept in the saved variables so the
-- player can send it (wish 03.12.2026). It runs the profiler of Core/Perf.lua from login to
-- logout (also over /reload), takes a sample every 10 s (frame rate, Lua memory, in combat,
-- Blizzard's addon profiler) and writes one entry per session into BorometerDB.perfLog when the
-- interface unloads or the recording is switched off. No character, realm or account name is
-- written. /boro perf export prints the entries as text, /boro perf clear deletes them.
local Perf = ns.Perf
local Log = {}
ns.PerfLog = Log

local VERSION = 1
local SAMPLE, SAMPLES, SESSIONS, LABELS = 10, 720, 10, 40
Log.SAMPLE = SAMPLE

local function L(key) return ns.L(key) end
local function P(fmt, ...) ns.Debug.Print(L(fmt):format(...)) end

local function store()
    BorometerDB = BorometerDB or {}
    local db = BorometerDB.perfLog
    if type(db) ~= "table" or db.v ~= VERSION or type(db.sessions) ~= "table" then
        db = { v = VERSION, sessions = {} }
        BorometerDB.perfLog = db
    end
    return db.sessions
end
function Log.Sessions()
    local db = BorometerDB and BorometerDB.perfLog
    return type(db) == "table" and type(db.sessions) == "table" and db.sessions or {}
end

-- Blizzard's addon profiler for BoroUI, the plain numbers it gives.
local METRICS = { "SessionAverageTime", "RecentAverageTime", "EncounterAverageTime", "PeakTime", "LastTime",
    "CountTimeOver1Ms", "CountTimeOver5Ms", "CountTimeOver10Ms", "CountTimeOver50Ms", "CountTimeOver100Ms" }
local function metric(name)
    local A, E = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if not (A and E and A.GetAddOnMetric and E[name]) then return nil end
    local ok, v = pcall(A.GetAddOnMetric, ADDON, E[name])
    return ok and ns.IsPlain(v) and type(v) == "number" and v or nil
end

-- The running recording ---------------------------------------------------------------------------
local live   -- { samples = {}, combat = seconds, fpsMin, fpsSum, n }
local task

local function sample()
    if not live then return end
    local fps = GetFramerate and GetFramerate() or 0
    local combat = InCombatLockdown and InCombatLockdown() and 1 or 0
    live.n = live.n + 1
    live.fpsSum = live.fpsSum + fps
    if not live.fpsMin or fps < live.fpsMin then live.fpsMin = fps end
    live.combat = live.combat + combat * SAMPLE
    local s = live.samples
    if #s < SAMPLES then
        local total = Perf.Total()
        s[#s + 1] = { math.floor(fps + 0.5), math.floor(collectgarbage("count")), combat,
            math.floor(total + 0.5), metric("RecentAverageTime") }
    end
end

local function begin()
    live = { samples = {}, combat = 0, fpsSum = 0, n = 0 }
    if not Perf.on then Perf.Start() else Perf.Reset() end
    if not task then task = ns.Scheduler:Every(SAMPLE, sample, Log) end
end

-- The session as a plain table.
local function snapshot()
    local run = Perf.run
    local seconds = math.max(0.001, ((run.t1 or debugprofilestop()) - run.t0) / 1000)
    local total, calls = Perf.Total()
    local e = { at = date and date("%Y-%m-%d %H:%M") or "", seconds = math.floor(seconds), ms = total, calls = calls,
        mem0 = run.mem0, mem1 = run.mem1, own0 = run.own0, own1 = run.own1, areas = {}, labels = {},
        combat = live and live.combat or 0, fpsMin = live and live.fpsMin or nil,
        fpsAvg = live and live.n > 0 and live.fpsSum / live.n or nil, samples = live and live.samples or {},
        counts = Perf.Counts and Perf.Counts() or nil, profiler = {} }
    if GetBuildInfo then
        local version, build, _, toc = GetBuildInfo()
        e.client = ("%s %s %s"):format(tostring(version), tostring(build), tostring(toc))
    end
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata
    e.addon = meta and meta(ADDON, "Version") or nil
    for name, a in pairs(Perf.areas) do e.areas[name] = { a.n, a.ms, a.max } end
    local list = {}
    for label, s in pairs(Perf.labels) do list[#list + 1] = { label, s.n, s.ms, s.max, s.event and 1 or 0 } end
    table.sort(list, function(a, b) return a[3] > b[3] end)
    for i = 1, math.min(LABELS, #list) do e.labels[i] = list[i] end
    for _, m in ipairs(METRICS) do e.profiler[m] = metric(m) end
    return e
end

local function finish()
    if not live then return end
    if task then
        ns.Scheduler:Cancel(task)
        task = nil
    end
    Perf.Stop()
    local sessions = store()
    sessions[#sessions + 1] = snapshot()
    while #sessions > SESSIONS do table.remove(sessions, 1) end
    live = nil
end

function Log.Recording() return live ~= nil end

function Log.Set(on)
    BorometerDB = BorometerDB or {}
    BorometerDB.perfRecord = on and true or nil
    if on then begin() else finish() end
end

-- Text for sending: a few lines per session, numbers only.
function Log.Export()
    local out = ns.Debug.Print
    local sessions = Log.Sessions()
    if #sessions == 0 then P("Keine Aufzeichnung gespeichert. /boro perf record beginnt eine.") return end
    for i, e in ipairs(sessions) do
        out(("BPERF %d | %s | %s | BoroUI %s | %d s, davon Kampf %d s | %.0f ms in %d Aufrufen | %.2f ms/s"):format(i,
            tostring(e.at), tostring(e.client), tostring(e.addon), e.seconds, e.combat, e.ms, e.calls,
            e.ms / math.max(1, e.seconds)))
        out(("BPERF %d fps Mittel %.0f, Minimum %.0f | Lua %d -> %d KB | BoroUI %s -> %s KB"):format(i, e.fpsAvg or 0,
            e.fpsMin or 0, e.mem0 or 0, e.mem1 or 0, tostring(e.own0 and math.floor(e.own0)), tostring(e.own1 and math.floor(e.own1))))
        local parts = {}
        for name, a in pairs(e.areas) do parts[#parts + 1] = ("%s %.0f ms/%d/max %.1f"):format(name, a[2], a[1], a[3]) end
        table.sort(parts)
        out(("BPERF %d Bereiche: %s"):format(i, table.concat(parts, "; ")))
        parts = {}
        for name, v in pairs(e.profiler or {}) do parts[#parts + 1] = ("%s %.3f"):format(name, v) end
        table.sort(parts)
        if #parts > 0 then out(("BPERF %d Profiler: %s"):format(i, table.concat(parts, "; "))) end
        for n = 1, #e.labels, 4 do
            parts = {}
            for k = n, math.min(n + 3, #e.labels) do
                local l = e.labels[k]
                parts[#parts + 1] = ("%s %.0f ms/%d/max %.1f"):format(l[1], l[3], l[2], l[4])
            end
            out(("BPERF %d Stellen: %s"):format(i, table.concat(parts, "; ")))
        end
    end
    P("Mit /boro copy werden die Zeilen markierbar. Vollständig (mit Verlauf) steht alles in der Datei WTF/Account/<Konto>/SavedVariables/BoroUI.lua.")
end

-- true when the argument was one of this file's.
function Log.Command(arg)
    if arg == "record" then
        Log.Set(not Log.Recording())
        if Log.Recording() then
            P("Aufzeichnung läuft, auch über /reload und Neustart. Spiel wie gewohnt; /boro perf record beendet und speichert, /boro perf export zeigt die Daten.")
        else
            P("Aufzeichnung beendet und gespeichert (%d Sitzungen). /boro perf export zeigt sie als Text.", #Log.Sessions())
        end
        return true
    elseif arg == "export" then
        Log.Export()
        return true
    elseif arg == "clear" then
        if BorometerDB then BorometerDB.perfLog = nil end
        P("Gespeicherte Aufzeichnungen gelöscht.")
        return true
    end
    return false
end

-- Over /reload and logout: save, and go on at the next login while the switch is set.
ns.Events:Register("PLAYER_LOGOUT", Log, function() finish() end)
ns.Events:Register("PLAYER_ENTERING_WORLD", Log, function()
    ns.Events:Unregister("PLAYER_ENTERING_WORLD", Log)
    if BorometerDB and BorometerDB.perfRecord and not live then begin() end
end)
