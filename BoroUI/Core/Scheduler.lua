local _, ns = ...

-- One OnUpdate for the whole addon.
local Scheduler = {}
ns.Scheduler = Scheduler

local driver = CreateFrame("Frame")
driver:Hide()

local tasks, count, dead = {}, 0, false

local function sweep()
    local n = 0
    for i = 1, count do
        local t = tasks[i]
        if t.fn then
            n = n + 1
            tasks[n] = t
        end
    end
    for i = count, n + 1, -1 do tasks[i] = nil end
    count, dead = n, false
    if count == 0 then driver:Hide() end
end

local function tick(_, elapsed)
    for i = 1, count do
        local t = tasks[i]
        if t.fn then
            t.acc = t.acc + elapsed
            if t.acc >= t.interval then
                t.acc = 0
                local ok, err = pcall(t.fn, t.owner)
                if not ok then ns.Debug.Guard("Scheduler", error, err) end
            end
        end
    end
    if dead then sweep() end
end

driver:SetScript("OnUpdate", tick)

-- /boro perf: the measured tick, which times every due task.
local before, after
local function measuredTick(_, elapsed)
    local before, after = before, after  -- kept for this tick: a task may stop the profiler
    for i = 1, count do
        local t = tasks[i]
        if t.fn then
            t.acc = t.acc + elapsed
            if t.acc >= t.interval then
                t.acc = 0
                local owner = t.owner
                local t0 = before()
                local ok, err = pcall(t.fn, owner)
                after(owner, t.src, t0)
                if not ok then ns.Debug.Guard("Scheduler", error, err) end
            end
        end
    end
    if dead then sweep() end
end
function Scheduler:SetProfiler(b, a)
    before, after = b, a
    driver:SetScript("OnUpdate", (b and a) and measuredTick or tick)
end
Scheduler._driver = driver  -- tests

-- Where a task was registered ("Takt Pins.lua:341"), for /boro perf.
local function source()
    local stack = type(debugstack) == "function" and debugstack(3, 1, 0) or nil
    if type(stack) ~= "string" then return nil end
    local file, line = stack:match("([%w_]+%.lua)%]?:(%d+)")
    return file and line and ("Takt " .. file .. ":" .. line) or nil
end

-- Calls fn(owner) every `interval` seconds. Returns a handle for Cancel.
function Scheduler:Every(interval, fn, owner)
    local t = { interval = interval, fn = fn, owner = owner, acc = 0, src = source() }
    count = count + 1
    tasks[count] = t
    driver:Show()
    return t
end

function Scheduler:Cancel(handle)
    if handle and handle.fn then
        handle.fn = nil
        dead = true
    end
end

function Scheduler:CancelAll(owner)
    for i = 1, count do
        if tasks[i].owner == owner then self:Cancel(tasks[i]) end
    end
end

function Scheduler:After(seconds, fn, ...)
    local n = select("#", ...)
    if n == 0 then return C_Timer.After(seconds, fn) end
    local args = { ... }
    return C_Timer.After(seconds, function() fn(unpack(args, 1, n)) end)
end
