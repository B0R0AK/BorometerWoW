local _, ns = ...

-- What the map extras know about a map, kept per mapID for the session (review 02.12.2026):
--   * neighbour zones from the real zone shapes: a grid over the zone (and a margin around it)
--     asks the continent which zone lies at each point (C_Map.GetMapInfoAtPosition); where a cell
--     of this zone touches a cell of another zone, that is a shared border. Per neighbour the
--     border point nearest the middle of its border carries the sign; neighbours with only a touch
--     (fewer than 3 border cells) are left out. (The zone rectangles were far too coarse, tested
--     30.11.2026: Dun Morogh and Duskwood showed up beside the Riverglades.)
--     That is about 2000 lookups. The first opening of a zone froze for them, so the map asks in
--     slices now (D.NeighborsAsync: a few grid rows per frame through C_Timer.After, no OnUpdate)
--     and every later opening reads the kept result,
--   * dungeon and raid entrances from Blizzard's journal data, the zone's own list, else the
--     continent's list cut to this zone, each marked raid or dungeon. Static data: read once per
--     map,
--   * the maps the zone's own map links lead to (C_Map.GetMapLinksForMap; 02.12.2026).
local D = {}
ns.MapData = D

local GRID = 44
D.GRID = GRID
D.ROWS_PER_SLICE = 5   -- 5 x 45 lookups per frame: nine frames for a zone

local function zoneType()
    return Enum.UIMapType and Enum.UIMapType.Zone or 3
end

local function zoneAt(parent, x, y)
    local info = C_Map.GetMapInfoAtPosition(parent, x, y)
    if info and info.mapType == zoneType() then return info.mapID, info.name end
end

-- The grid of a zone, or nil where there is nothing to ask (no zone, no continent).
local function prepare(mapID)
    if not (C_Map and C_Map.GetMapInfo and C_Map.GetMapInfoAtPosition and C_Map.GetMapRectOnMap) then return end
    local info = C_Map.GetMapInfo(mapID)
    if not info or info.mapType ~= zoneType() or not info.parentMapID then return end
    local parent = info.parentMapID
    local l, r, t, b = C_Map.GetMapRectOnMap(mapID, parent)
    if not l or r <= l or b <= t then return end
    local mx, my = (r - l) * 0.12, (b - t) * 0.12
    return { mapID = mapID, parent = parent, l = l, r = r, t = t, b = b,
        L0 = l - mx, T0 = t - my, W = (r - l) + 2 * mx, H = (b - t) + 2 * my, grid = {}, names = {}, row = 0 }
end

-- Asks the rows `from` to `to` of the grid.
local function scan(c, from, to)
    for j = from, to do
        local row = {}
        c.grid[j] = row
        for i = 0, GRID do
            local id, name = zoneAt(c.parent, c.L0 + c.W * i / GRID, c.T0 + c.H * j / GRID)
            row[i] = id or 0
            if id then c.names[id] = name end
        end
    end
    c.row = to + 1
end

local function finish(c)
    local grid, mapID = c.grid, c.mapID
    local borders = {}
    local function add(other, i, j)
        if other == 0 or other == mapID then return end
        local list = borders[other] or {}
        borders[other] = list
        list[#list + 1] = { c.L0 + c.W * i / GRID, c.T0 + c.H * j / GRID }
    end
    for j = 0, GRID do
        for i = 0, GRID do
            if grid[j][i] == mapID then
                if i > 0 then add(grid[j][i - 1], i - 0.5, j) end
                if i < GRID then add(grid[j][i + 1], i + 0.5, j) end
                if j > 0 then add(grid[j - 1][i], i, j - 0.5) end
                if j < GRID then add(grid[j + 1][i], i, j + 0.5) end
            end
        end
    end
    local out = {}
    for other, pts in pairs(borders) do
        if #pts >= 3 then
            local cx, cy = 0, 0
            for _, p in ipairs(pts) do cx, cy = cx + p[1], cy + p[2] end
            cx, cy = cx / #pts, cy / #pts
            local best, bd
            for _, p in ipairs(pts) do
                local d = (p[1] - cx) ^ 2 + (p[2] - cy) ^ 2
                if not bd or d < bd then best, bd = p, d end
            end
            out[#out + 1] = { mapID = other, name = c.names[other],
                x = math.max(0.04, math.min(0.96, (best[1] - c.l) / (c.r - c.l))),
                y = math.max(0.04, math.min(0.96, (best[2] - c.t) / (c.b - c.t))) }
        end
    end
    return out
end

local neighbors = {}   -- mapID -> list, kept for the session
local EMPTY = {}

-- At once (tests, /boro map): the whole grid in one go, kept afterwards.
function D.Neighbors(mapID)
    if neighbors[mapID] then return neighbors[mapID] end
    local c = prepare(mapID)
    if not c then return EMPTY end
    scan(c, 0, GRID)
    neighbors[mapID] = finish(c)
    return neighbors[mapID]
end

function D.HasNeighbors(mapID) return neighbors[mapID] ~= nil end

-- In slices: done(list) at once when the map is known, else after the last slice. One job runs at
-- a time; asking for another map parks the running one (its rows are kept, see `parked`), and
-- `wanted()` false (the map was closed or shows another zone) stops it without another lookup.
-- A job that was dropped half way keeps its rows (performance review 03.12.2026: clicking through
-- the maps paid for the same rows again and again); the next request for that map goes on where it
-- stopped. One grid per map at most, and it is let go when the map is finished.
local job
local parked = {}
local function park(c)
    if c and c.row > 0 and c.row <= GRID then
        c.done, c.wanted = nil, nil
        parked[c.mapID] = c
    end
end
local function step()
    local c = job
    if not c then return end
    if c.wanted and not c.wanted(c.mapID) then job = nil park(c) return end
    scan(c, c.row, math.min(GRID, c.row + D.ROWS_PER_SLICE - 1))
    if c.row <= GRID then
        C_Timer.After(0, step)
        return
    end
    job = nil
    parked[c.mapID] = nil
    neighbors[c.mapID] = finish(c)
    if c.done then c.done(neighbors[c.mapID], c.mapID) end
end

function D.NeighborsAsync(mapID, done, wanted)
    if neighbors[mapID] then done(neighbors[mapID], mapID) return true end
    if job and job.mapID == mapID then
        job.done, job.wanted = done, wanted
        return false
    end
    local c = parked[mapID] or prepare(mapID)
    if not c then done(EMPTY, mapID) return true end
    parked[mapID] = nil
    c.done, c.wanted = done, wanted
    local running = job ~= nil
    park(job)
    job = c
    -- A running job's timer picks the new job up; else the first slice runs on the next frame.
    if not running then C_Timer.After(0, step) end
    return false
end
D.Pending = function() return job and job.mapID end   -- tests

-- Raid or dungeon: Blizzard's own pin asks the journal (DungeonEntranceDataProvider.lua,
-- OnAcquired: select(12, EJ_GetInstanceInfo(journalInstanceID))); the atlas of the entry ("Raid"
-- or "Dungeon") says the same where the journal's function is missing.
local function isRaid(e)
    if type(e.atlasName) == "string" and e.atlasName:lower():find("raid", 1, true) then return true end
    local ej = rawget(_G, "EJ_GetInstanceInfo")
    if type(ej) == "function" and type(e.journalInstanceID) == "number" then
        local ok, raid = pcall(function() return select(12, ej(e.journalInstanceID)) end)
        if ok and raid == true then return true end
    end
    return false
end
D.IsRaid = isRaid

local function entry(e, x, y)
    return { name = e.name, atlas = e.atlasName, x = x, y = y, id = e.journalInstanceID, raid = isRaid(e) }
end

local entrances = {}   -- mapID -> list
function D.Entrances(mapID)
    if entrances[mapID] then return entrances[mapID] end
    if not (C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap) then return EMPTY end
    local out = {}
    for _, e in ipairs(C_EncounterJournal.GetDungeonEntrancesForMap(mapID) or {}) do
        local x, y = e.position and e.position.x, e.position and e.position.y
        if x then out[#out + 1] = entry(e, x, y) end
    end
    if #out == 0 then
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        local parent = info and info.parentMapID
        local l, r, t, b
        if parent and C_Map.GetMapRectOnMap then l, r, t, b = C_Map.GetMapRectOnMap(mapID, parent) end
        if l and r > l and b > t then
            for _, e in ipairs(C_EncounterJournal.GetDungeonEntrancesForMap(parent) or {}) do
                local x, y = e.position and e.position.x, e.position and e.position.y
                if x and x >= l and x <= r and y >= t and y <= b then
                    out[#out + 1] = entry(e, (x - l) / (r - l), (y - t) / (b - t))
                end
            end
        end
    end
    entrances[mapID] = out
    return out
end

-- The map's own links to other maps (C_Map.GetMapLinksForMap, MapLinkInfo: position, name,
-- atlasName, linkedUiMapID). Blizzard draws them itself (MapLinkDataProvider, added to the world
-- map in Retail and Forever); BoroUI only reads which maps they lead to, so a neighbour that
-- already has Blizzard's link gets no second sign. Set of linkedUiMapID -> true, kept per map.
local links = {}
function D.Links(mapID)
    if links[mapID] then return links[mapID] end
    local out = {}
    local get = C_Map and C_Map.GetMapLinksForMap
    if type(get) == "function" then
        local ok, list = pcall(get, mapID)
        for _, l in ipairs(ok and type(list) == "table" and list or EMPTY) do
            if type(l.linkedUiMapID) == "number" then out[l.linkedUiMapID] = true end
        end
    end
    links[mapID] = out
    return out
end

-- Tests: forget what is kept (of one map, or of all).
function D.Forget(mapID)
    if mapID then
        neighbors[mapID], entrances[mapID], links[mapID] = nil, nil, nil
        parked[mapID] = nil
    else
        wipe(parked)
        wipe(neighbors)
        wipe(entrances)
        wipe(links)
    end
    job = nil
end
