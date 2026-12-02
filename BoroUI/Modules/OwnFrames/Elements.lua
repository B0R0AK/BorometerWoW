local _, ns = ...

-- Element register of BoroUI's unit frames (performance work 02.12.2026). Every part of a frame
-- (health, power, name, portrait, state, threat, the aura parts, symbols ...) signs in here with
-- what it does:
--   build(f, textLayer)   once, when the frame is made
--   layout(f, o, g, S)    from the frame layout (settings o, geometry g, design S), out of combat
--   update(f)             the full update (a new unit behind the token, the frame shows again)
--   events                unit events it listens to: EVENT = handler(f, event), or true = update
--   wanted(f)             optional: false = this frame does not need the element's events now
--   visibleOnly           optional: events only registered while the frame is visible
-- The register keeps three ordered lists (order = place in the full update, buildOrder,
-- layoutOrder; the orders are the ones OwnFrames.lua called its optional hooks in) and one route
-- per event. A unit event then only reaches the elements that asked for it: UNIT_HEALTH the
-- health, UNIT_NAME_UPDATE the name, the health colour and the name texts, and so on. There is no
-- "anything else: update everything"; only events that mean another unit stands behind the token
-- (Full: UNIT_TARGET of the target of target, UNIT_PET) run the full update.
-- Hot path: OnEvent is one visibility test, one table lookup and a loop over a short array; no
-- table, closure or string is made per event.
local E = {}
ns.OwnFrameElements = E

local defs, byName = {}, {}
local updates, layouts, builds = {}, {}, {}
local route, routeNames, listeners = {}, {}, {}  -- event -> handlers / element names / defs
local full = {}
local visibleOnly = {}

local function byOrder(key)
    return function(a, b) return (a[key] or a.order) < (b[key] or b.order) end
end
local byUpdate, byLayout, byBuild = byOrder("order"), byOrder("layoutOrder"), byOrder("buildOrder")

local function fill(list, sorter, field)
    local sorted = {}
    for _, d in ipairs(defs) do if d[field] then sorted[#sorted + 1] = d end end
    table.sort(sorted, sorter)
    wipe(list)
    for i, d in ipairs(sorted) do list[i] = d[field] end
end

-- The lists and routes are filled again in place (the dispatcher keeps the same tables).
local function rebuild()
    fill(updates, byUpdate, "update")
    fill(layouts, byLayout, "layout")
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

-- An event that means "another unit stands behind this token": the full update.
function E:Full(event) full[event] = true end

function E.Get(name) return byName[name] end
-- Names of the elements an event reaches, in their order (tests, docs).
function E.Listeners(event) return routeNames[event] or {} end
function E.IsFull(event) return full[event] == true end

function E.Build(f, textLayer)
    for i = 1, #builds do builds[i](f, textLayer) end
end

function E.Layout(f, o, g, S)
    for i = 1, #layouts do layouts[i](f, o, g, S) end
end

function E.UpdateAll(f)
    if not UnitExists(f.unit) then return end
    for i = 1, #updates do updates[i](f) end
end

-- The OnEvent handler of every unit frame. A hidden frame does no work: it updates in full when
-- it shows again (OnShow), so nothing is lost while it is hidden.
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
        if not w or w(f) then return true end
    end
    return false
end

-- Unit events of a frame, filtered to its unit by the client (RegisterUnitEvent replaces an
-- earlier registration, so a member whose unit changes is never registered twice). unit nil:
-- the frame is out of use, all off. Events nobody on this frame wants stay off, and so do the
-- "visible only" ones while the frame is hidden (Blizzard's CompactUnitFrame does the same for
-- UNIT_IN_RANGE_UPDATE: the client does extra work while any frame is registered for it).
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

-- The frame showed or hid: only the "visible only" events follow.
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

-- Settings changed what a frame needs (layout): the registrations follow.
function E.Resync(f)
    if f.watched then E.Watch(f, f.watched) end
end

E._defs = defs  -- tests
