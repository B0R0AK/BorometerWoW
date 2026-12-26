local _, ns = ...

-- Default places on a narrow screen: elements that would lie on each other there are moved
-- apart, and all of them stay on the screen. A saved place is only changed by Fit.Arrange.
local Fit = {}
ns.MoverFit = Fit
local Mover = ns.Mover

-- The default places are made for a 21:9 screen. This is the width of the narrowest one
-- (2560 x 1080) in UIParent's units at the standard height 768. From here on nothing changes.
Fit.REFERENCE_WIDTH = 1820
local GAP = 4  -- room between two elements moved apart

-- Who keeps its place when two lie on each other: the lower number. First match wins.
local RANKS = { { "^Unit_party$", 5 }, { "^Unit_raid", 5 }, { "^Unit_boss$", 5 }, { "^Unit_", 1 }, { "^ActionBar", 2 },
    { "^XPBar$", 2 }, { "^CastBar_", 3 }, { "^Minimap$", 4 }, { "^QuestTracker$", 4 }, { "^PlayerAuras_", 6 } }
local function rank(id)
    for _, r in ipairs(RANKS) do
        if id:find(r[1]) then return r[2] end
    end
    return 7
end
-- Party and raid tiers are never on screen together.
local function together(id) return id == "Unit_party" or id:find("^Unit_raid") end

-- An element's default place as { point, relPoint, x, y }.
local function default(entry)
    local d = entry.default
    return { d[1], d[3], d[4], d[5] }
end

-- The rectangle of an element at `pos` on a screen of w x h units, counted from the bottom
-- left corner. saved: a saved place is that of the element's area (Mover:SetArea); the element
-- sits in the area's top left corner.
local function rect(entry, pos, saved, w, h)
    local f = entry.frame
    local s = Mover.RelScale(f)
    local fw, fh = f:GetWidth(), f:GetHeight()
    -- A size the game keeps secret (a hidden value addon code may not calculate with) counts as none.
    local plain = ns.IsPlain(fw) and ns.IsPlain(fh) and type(fw) == "number" and type(fh) == "number"
    fw, fh = (plain and fw or 0) * s, (plain and fh or 0) * s
    local aw, ah = fw, fh
    if saved and entry.areaW then aw, ah = entry.areaW * s, entry.areaH * s end
    local px, py = Mover.Fractions(pos[1])
    local rx, ry = Mover.Fractions(pos[2])
    local l = rx * w + pos[3] * s - px * aw
    local t = (1 - ry) * h + pos[4] * s + py * ah
    return { id = entry.id, entry = entry, pos = pos, saved = saved, s = s, l = l, r = l + fw, t = t, b = t - fh, dx = 0, dy = 0,
        rank = rank(entry.id), far = math.abs((l + fw / 2) - w / 2) + math.abs((t - fh / 2) - h / 2) }
end

-- Every element in use at the place placeOf(entry) gives (pos, saved).
local function rects(placeOf, w, h)
    local list = {}
    Mover.Each(function(_, entry)
        local pos, saved = placeOf(entry)
        list[#list + 1] = rect(entry, pos, saved, w, h)
    end)
    return list
end

-- Touching edges do not count.
local function hit(a, b)
    return a.l < b.r - 0.5 and b.l < a.r - 0.5 and a.b < b.t - 0.5 and b.b < a.t - 0.5
end
local function pair(a, b) return a.id < b.id and a.id .. "|" .. b.id or b.id .. "|" .. a.id end

-- Pairs that may lie on each other: never shown together (party and the raid tiers), or
-- overlapping on the reference screen too (meant so).
local function freePairs(placeOf, w, h)
    local list, free = rects(placeOf, w, h), {}
    for i, a in ipairs(list) do
        for j = i + 1, #list do
            local b = list[j]
            if (together(a.id) and together(b.id)) or hit(a, b) then free[pair(a, b)] = true end
        end
    end
    return free
end

local function move(r, dx, dy)
    r.l, r.r, r.b, r.t, r.dx, r.dy = r.l + dx, r.r + dx, r.b + dy, r.t + dy, r.dx + dx, r.dy + dy
end
local function inside(r, w, h) return r.l >= -0.5 and r.r <= w + 0.5 and r.b >= -0.5 and r.t <= h + 0.5 end
local function blocked(r, placed, free)
    for _, p in ipairs(placed) do
        if not free[pair(r, p)] and hit(r, p) then return true end
    end
    return false
end

-- Moves the rectangles apart, in the order of their rank: each one is pushed onto the screen
-- and, when it lies on one placed before, to the nearest free spot.
local function spread(list, w, h, free)
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.far ~= b.far then return a.far < b.far end
        return a.id < b.id
    end)
    local placed = {}
    for _, r in ipairs(list) do
        if r.r > w then move(r, w - r.r, 0) end
        if r.l < 0 then move(r, -r.l, 0) end
        if r.t > h then move(r, 0, h - r.t) end
        if r.b < 0 then move(r, 0, -r.b) end
        if blocked(r, placed, free) then
            -- Spots to try: its own line or column, the edges of the screen, and beside every
            -- element placed before (xs, ys: how far to go).
            local xs, ys = { 0, -r.l, w - r.r }, { 0, -r.b, h - r.t }
            for _, p in ipairs(placed) do
                xs[#xs + 1], xs[#xs + 2] = p.r + GAP - r.l, p.l - GAP - r.r
                ys[#ys + 1], ys[#ys + 2] = p.t + GAP - r.b, p.b - GAP - r.t
            end
            local best, bx, by
            for _, dx in ipairs(xs) do
                for _, dy in ipairs(ys) do
                    -- A step sideways counts double: elements are stacked rather than put side by side.
                    local cost = math.abs(dy) + 2 * math.abs(dx)
                    if not best or cost < best then
                        move(r, dx, dy)
                        if inside(r, w, h) and not blocked(r, placed, free) then best, bx, by = cost, dx, dy end
                        move(r, -dx, -dy)
                    end
                end
            end
            -- No free spot (the screen is too small): it stays where it is.
            if best then move(r, bx, by) end
        end
        placed[#placed + 1] = r
    end
end

-- The place of a rectangle after spread, in the element's own units.
local function placeOf(r)
    local p = r.pos
    return { p[1], p[2], p[3] + r.dx / r.s, p[4] + r.dy / r.s }
end
local function same(a, b)
    if not (a and b) then return a == b end
    return a[1] == b[1] and a[2] == b[2] and math.abs(a[3] - b[3]) < 0.5 and math.abs(a[4] - b[4]) < 0.5
end

local sw, sh  -- UIParent's size when the world was entered; a later change moves nothing by itself

-- Works out entry.fit, the default place on a narrow screen, for every element in use.
-- measure: read the size of the screen again.
function Fit.Defaults(measure)
    if measure or not sw then sw, sh = UIParent:GetWidth(), UIParent:GetHeight() end
    Fit.narrow = type(sw) == "number" and type(sh) == "number" and sw < Fit.REFERENCE_WIDTH
    local fits = {}
    if Fit.narrow then
        local free = freePairs(default, Fit.REFERENCE_WIDTH, sh)
        local list = rects(default, sw, sh)
        spread(list, sw, sh, free)
        for _, r in ipairs(list) do
            if r.dx ~= 0 or r.dy ~= 0 then fits[r.id] = placeOf(r) end
        end
    end
    local changed = false
    Mover.Each(function(id, entry)
        local old = entry.fit and { entry.fit[1], entry.fit[3], entry.fit[4], entry.fit[5] }
        local new = fits[id]
        if not same(old, new) then
            entry.fit = new and { new[1], UIParent, new[2], new[3], new[4] } or nil
            Mover.ApplyDefault(entry)
            changed = true
        end
    end)
    -- The handles of the edit mode follow their elements one frame later.
    if changed and Mover:IsUnlocked() then
        C_Timer.After(0, function() Mover.RefreshHandles(true) end)
    end
end

-- A new element, or one switched on or off: the default places are worked out again, once.
local queued
function Mover.Refit()
    if not Fit.narrow or queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        -- After combat: working it out takes a moment on a full screen.
        ns.Combat:Defer(Fit.Defaults)
    end)
end

local function arrange(places, ref)
    local movers = ns.Config:Get("movers")
    wipe(movers)
    for id, pos in pairs(ns.Copy(places or {})) do movers[id] = pos end
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local refW = ref and ref.w or Fit.REFERENCE_WIDTH
    if type(w) == "number" and type(h) == "number" and w < refW then
        local function at(set)
            return function(entry)
                if set and set[entry.id] then return set[entry.id], true end
                return default(entry)
            end
        end
        local free = freePairs(at(ref and ref.places), refW, ref and ref.h or h)
        local list = rects(at(movers), w, h)
        spread(list, w, h, free)
        -- Every place is saved: a default place could shift later, when an element comes or goes.
        for _, r in ipairs(list) do
            local new = placeOf(r)
            -- A default place is the element's own; saved, it is that of its area (Mover:SetArea),
            -- which begins at the element's top left corner.
            if r.entry.areaW and not r.saved then new = { "TOPLEFT", "BOTTOMLEFT", r.l / r.s, r.t / r.s } end
            new[5] = r.pos[5] or 2
            movers[r.id] = new
        end
    end
    Mover:Reapply()
end

-- "Für diesen Bildschirm anordnen": every element goes to its default place, or to places[id]
-- (the places of a base profile). On a narrow screen they are moved apart and all saved.
-- ref = { places, w, h }: the screen those places are made for. Waits for the end of combat.
function Fit.Arrange(places, ref)
    ns.Combat:Defer(arrange, places, ref)
end

-- A base profile was chosen before this reload (BoroUI_Options, Welcome.lua): its places are
-- arranged once. Three seconds: Blizzard's small frames have their holders by then.
function Fit.Pending()
    local todo = BorometerDB.arrangeMovers
    if type(todo) ~= "table" or not todo[ns.charKey] then return end
    ns.Scheduler:After(3, function()
        ns.Combat:Defer(function()
            local role = todo[ns.charKey]
            todo[ns.charKey] = nil
            if role then ns.WithOptions(function() ns.Welcome.Arrange(role) end) end
        end)
    end)
end

-- The first time the world is entered UIParent has its final size (resolution and UI scale).
local entered
ns.Events:Register("PLAYER_ENTERING_WORLD", Fit, function()
    if entered then return end
    entered = true
    Fit.Defaults(true)
    Fit.Pending()
end)
