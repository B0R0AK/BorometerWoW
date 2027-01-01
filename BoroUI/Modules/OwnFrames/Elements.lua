local _, ns = ...

-- Element register of the unit frames. An element signs in with:
--   build(f, textLayer), layout(f, o, g, S), update(f), events, wanted(f, event), visibleOnly,
--   live (its layout needs a real unit: not run on the designer's stage)
-- A unit event reaches only the elements that asked for it. Hot path: nothing is allocated
-- per event.
local E = {}
ns.OwnFrameElements = E

local defs, byName = {}, {}
local updates, layouts, builds = {}, {}, {}
local stageLayouts = {}  -- without the live ones
local route, routeNames, listeners = {}, {}, {}  -- event -> handlers / element names / defs
local full = {}
local visibleOnly = {}

local function byOrder(key)
    return function(a, b) return (a[key] or a.order) < (b[key] or b.order) end
end
local byUpdate, byLayout, byBuild = byOrder("order"), byOrder("layoutOrder"), byOrder("buildOrder")

local function fill(list, sorter, field, skipLive)
    local sorted = {}
    for _, d in ipairs(defs) do if d[field] and not (skipLive and d.live) then sorted[#sorted + 1] = d end end
    table.sort(sorted, sorter)
    wipe(list)
    for i, d in ipairs(sorted) do list[i] = d[field] end
end

-- Refills lists and routes in place (the dispatcher keeps the same tables).
local function rebuild()
    fill(updates, byUpdate, "update")
    fill(layouts, byLayout, "layout")
    fill(stageLayouts, byLayout, "layout", true)
    fill(builds, byBuild, "build")
    wipe(route)
    wipe(routeNames)
    wipe(listeners)
    wipe(visibleOnly)
    local sorted = {}
    for i, d in ipairs(defs) do sorted[i] = d end
    table.sort(sorted, byUpdate)
    for _, d in ipairs(sorted) do
        for event, fn in pairs(d.events or {}) do
            if fn == true then fn = d.update end
            route[event] = route[event] or {}
            routeNames[event] = routeNames[event] or {}
            listeners[event] = listeners[event] or {}
            table.insert(route[event], fn)
            table.insert(routeNames[event], d.name)
            table.insert(listeners[event], d)
            if d.visibleOnly and d.visibleOnly[event] then visibleOnly[event] = true end
        end
    end
end

function E:Register(def)
    assert(type(def.name) == "string" and type(def.order) == "number", "element needs a name and an order")
    assert(not byName[def.name], "duplicate element " .. def.name)
    byName[def.name] = def
    defs[#defs + 1] = def
    rebuild()
    return def
end

-- An event that means another unit behind the token: full update.
function E:Full(event) full[event] = true end

function E.Get(name) return byName[name] end
-- Names of the elements an event reaches (tests, docs).
function E.Listeners(event) return routeNames[event] or {} end
function E.IsFull(event) return full[event] == true end

function E.Build(f, textLayer)
    for i = 1, #builds do builds[i](f, textLayer) end
end

-- Each element on its own: one that fails must not leave the later ones (designer texts,
-- fonts) undone.
function E.Layout(f, o, g, S)
    local list = f.stage and stageLayouts or layouts
    for i = 1, #list do ns.Debug.Guard("OwnFrames:Layout", list[i], f, o, g, S) end
end

function E.UpdateAll(f)
    if not UnitExists(f.unit) then return end
    for i = 1, #updates do updates[i](f) end
end

-- OnEvent of every unit frame. A hidden frame does no work; it updates in full on show.
function E.OnEvent(self, event)
    if not self:IsVisible() then return end
    local r = route[event]
    if r then
        for i = 1, #r do r[i](self, event) end
    elseif full[event] then
        E.UpdateAll(self)
    end
end

-- Does one of the event's elements want it on this frame now?
local function wantedOn(f, event)
    local list = listeners[event]
    for i = 1, #list do
        local w = list[i].wanted
        if not w or w(f, event) then return true end
    end
    return false
end

-- Unit events of a frame for its unit; nil = all off. Unwanted events and "visible only"
-- ones on a hidden frame stay off.
function E.Watch(f, unit)
    f.watched = unit
    local visible = unit and f:IsVisible()
    for event in pairs(route) do
        if unit and wantedOn(f, event) and (visible or not visibleOnly[event]) then
            f:RegisterUnitEvent(event, unit)
        else
            f:UnregisterEvent(event)
        end
    end
end

-- Shown or hidden: the "visible only" events follow.
function E.WatchVisible(f, visible)
    local unit = f.watched
    for event in pairs(visibleOnly) do
        if unit and visible and wantedOn(f, event) then
            f:RegisterUnitEvent(event, unit)
        else
            f:UnregisterEvent(event)
        end
    end
end

-- Settings changed what a frame needs: the registrations follow.
function E.Resync(f)
    if f.watched then E.Watch(f, f.watched) end
end

E._defs = defs  -- tests
function E:_Rebuild() rebuild() end
