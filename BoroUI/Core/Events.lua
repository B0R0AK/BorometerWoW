local _, ns = ...

-- Global (non-unit) events share one frame. Unit events are registered per unit frame
-- with RegisterUnitEvent so the client filters them before they reach Lua.
local Events = {}
ns.Events = Events

local frame = CreateFrame("Frame")
local listeners = {}  -- event -> array of { owner, fn }
local dirty = {}

local function compact(event)
    local list, n = listeners[event], 0
    for i = 1, #list do
        local entry = list[i]
        if entry.fn then
            n = n + 1
            list[n] = entry
        end
    end
    for i = #list, n + 1, -1 do list[i] = nil end
    dirty[event] = nil
    if n == 0 then
        listeners[event] = nil
        frame:UnregisterEvent(event)
    end
end

local function dispatch(_, event, ...)
    local list = listeners[event]
    if not list then return end
    for i = 1, #list do
        local entry = list[i]
        local fn = entry.fn
        if fn then
            local ok, err = pcall(fn, entry.owner, event, ...)
            if not ok then ns.Debug.Guard(event, error, err) end
        end
    end
    if dirty[event] then compact(event) end
end
frame:SetScript("OnEvent", dispatch)

-- /boro perf (Core/Perf.lua): while measuring, the frame's handler is this second dispatch, which
-- takes the time of every listener (before() gives the start, after(owner, event, start) books
-- it). Off, the plain dispatch above is the handler again: no test per event.
local before, after
local function measured(_, event, ...)
    local list = listeners[event]
    if not list then return end
    -- Kept for this dispatch: a listener may stop the profiler (/boro perf combat at the fight's end).
    local b, a = before, after
    for i = 1, #list do
        local entry = list[i]
        local fn = entry.fn
        if fn then
            local t0 = b()
            local ok, err = pcall(fn, entry.owner, event, ...)
            a(entry.owner, event, t0)
            if not ok then ns.Debug.Guard(event, error, err) end
        end
    end
    if dirty[event] then compact(event) end
end
function Events:SetProfiler(b, a)
    before, after = b, a
    frame:SetScript("OnEvent", (b and a) and measured or dispatch)
end
Events._frame = frame  -- tests

function Events:Register(event, owner, fn)
    local list = listeners[event]
    if not list then
        list = {}
        listeners[event] = list
        frame:RegisterEvent(event)
    end
    for i = 1, #list do
        if list[i].owner == owner and list[i].fn then
            list[i].fn = fn
            return
        end
    end
    list[#list + 1] = { owner = owner, fn = fn }
end

function Events:Unregister(event, owner)
    local list = listeners[event]
    if not list then return end
    for i = 1, #list do
        if list[i].owner == owner then
            list[i].fn = nil
            dirty[event] = true
        end
    end
end

function Events:UnregisterAll(owner)
    for event in pairs(listeners) do self:Unregister(event, owner) end
end

-- Safe outside dispatch: compacts immediately when no handler is running for the event.
function Events:Flush()
    for event in pairs(dirty) do compact(event) end
end
