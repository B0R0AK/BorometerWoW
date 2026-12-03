local _, ns = ...

-- Learned points (wish 02.12.2026, "Weg 1"): Forever's client knows no dungeon entrances
-- (C_EncounterJournal.GetDungeonEntrancesForMap stays empty) and no paths between zones, so the
-- border signs of MapExtras.lua sit in the middle of a border, not at the real path. The map addon
-- Leatrix Maps shows exact places from its own table. BoroUI never copies that table into its
-- files: while the addon is loaded and the player opens a map, BoroUI looks at the map points it
-- has put on the shown map and keeps their place, kind, name and target in the player's own saved
-- variables. Once the player has opened his maps, the addon can go and BoroUI still knows them.
--
-- Reading only. What BoroUI reads on WorldMapFrame (all of it Blizzard's map canvas,
-- Blizzard_MapCanvas.lua): the keys of map.pinPools (the template names, a plain table read),
-- map:EnumeratePinsByTemplate(template) (the same call MapExtras.lua makes for Blizzard's
-- entrance pins) and plain fields of each pin through rawget (normalizedX/normalizedY, written by
-- MapCanvasPinMixin:SetPosition, and the fields the addon gave the pin). No method of a pin is
-- called except GetAtlas/GetTexture on its own texture as the last hint of its kind, nothing is
-- written anywhere but BorometerDB.mapLearned, no hook, no SetMapID.
--
-- How the addon hangs its points on the map (read from the player's own copy, 03.12.2026; only
-- the build, no line and no value of it is in this repo): they are no map pins. Each point is a
-- plain frame, a child of the map's canvas, marked with the field isLeaMapsPin and carrying its
-- row in the field data: [1] the kind ("Dungeon", "Raid", "Dunraid", "Arrow", travel kinds),
-- [2] and [3] the place in percent of the map, [4] the name, [12] the turn of the arrow's picture
-- in radians (the picture points up at 0) and [13] the map a crossing leads to. BoroUI reads
-- these with rawget from the shown frames (eachLoose below). The pin templates further down stay
-- as a second way for other builds of the addon.
--
--   BorometerDB.mapLearned = { v = 1, maps = { [uiMapID] = { { kind = "dungeon" | "raid" |
--       "crossing", x = 0-1, y = 0-1, name = "…", target = uiMapID | nil, dir = radians | nil,
--       at = time }, … } } }
-- Apart from the notes and own points (BorometerDB.mapNotes); for the whole account.
local Learn = {}
ns.MapLearn = Learn

local VERSION = 1
local NEAR = 0.012      -- same kind within this distance on the same map: the same point
local PER_MAP = 300     -- a map never keeps more (a broken read cannot fill the saved variables)
Learn.VERSION, Learn.NEAR = VERSION, NEAR

-- Template names: exact candidates first, then any pool whose name carries one of the patterns.
Learn.TEMPLATES = { "LeaMapsGlobalPinTemplate" }
Learn.PATTERNS = { "^leamaps", "leatrix" }
-- Plain fields that may carry the kind, the name and the target, on the pin or in a table on it.
Learn.KIND_FIELDS = { "pinType", "poiType", "Type", "type", "kind", "iconType", "category" }
Learn.NAME_FIELDS = { "name", "title", "Name", "label", "tooltipTitle", "text" }
Learn.TARGET_FIELDS = { "mapLinkID", "linkedUiMapID", "linkedMapID", "targetMapID", "destMapID", "toMapID",
    "zoneMapID", "destination", "target" }
Learn.INFO_FIELDS = { "info", "poiInfo", "data", "myInfo", "pinInfo", "poi", "details" }
Learn.TEXTURE_FIELDS = { "Texture", "Icon", "texture", "icon" }

-- Words of the kind, lower case. Travel points and the like are left out (not wished).
local SKIP = { "flight", "taxi", "portal", "boat", "ship", "zeppelin", "tram", "travel", "spirit", "vendor",
    "trainer", "repair", "innkeeper", "mailbox", "bank", "auction" }
local WORDS = {
    { "raid", "raid" },
    { "dungeon", "dungeon" }, { "instance", "dungeon" },
    { "arrow", "crossing" }, { "passage", "crossing" }, { "crossing", "crossing" }, { "zonelink", "crossing" },
    { "exit", "crossing" }, { "tunnel", "crossing" },
}

local function classify(s)
    if type(s) ~= "string" or s == "" then return end
    s = s:lower()
    for _, w in ipairs(SKIP) do if s:find(w, 1, true) then return false end end
    for _, w in ipairs(WORDS) do if s:find(w[1], 1, true) then return w[2] end end
end
Learn.Classify = classify

local function cfg() return ns.Config:Get("worldmap") end

-- The store ---------------------------------------------------------------------------------------
local function store()
    BorometerDB = BorometerDB or {}
    local db = BorometerDB.mapLearned
    if type(db) ~= "table" or db.v ~= VERSION or type(db.maps) ~= "table" then
        -- Another version would be migrated here; there is only one.
        db = { v = VERSION, maps = {} }
        BorometerDB.mapLearned = db
    end
    return db.maps
end

function Learn.List(mapID)
    local db = BorometerDB and BorometerDB.mapLearned
    local list = type(db) == "table" and db.v == VERSION and type(db.maps) == "table" and db.maps[mapID]
    return type(list) == "table" and list or {}
end

function Learn.Has(mapID, kind)
    for _, p in ipairs(Learn.List(mapID)) do
        if not kind or p.kind == kind then return true end
    end
    return false
end

-- Points and maps, for the page.
function Learn.Counts()
    local db = BorometerDB and BorometerDB.mapLearned
    local points, maps = 0, 0
    if type(db) == "table" and type(db.maps) == "table" then
        for _, list in pairs(db.maps) do
            if type(list) == "table" and #list > 0 then
                maps = maps + 1
                points = points + #list
            end
        end
    end
    return points, maps
end

local listeners = {}
function Learn.OnChange(fn) listeners[#listeners + 1] = fn end
local function changed()
    for _, fn in ipairs(listeners) do ns.Debug.Guard("MapLearn", fn) end
end

function Learn.Clear()
    if BorometerDB then BorometerDB.mapLearned = nil end
    changed()
end

-- Keeps one point; true when a new point or a missing name or target was kept.
function Learn.Keep(mapID, p)
    if type(mapID) ~= "number" or type(p) ~= "table" then return false end
    local db = store()
    local list = db[mapID]
    if type(list) ~= "table" then
        list = {}
        db[mapID] = list
    end
    local now = time and time() or 0
    for _, q in ipairs(list) do
        if q.kind == p.kind and math.abs(q.x - p.x) <= NEAR and math.abs(q.y - p.y) <= NEAR then
            -- Only what was missing counts as news: two points close together cannot make the map
            -- redraw over and over by taking turns.
            local diff = (p.name and not q.name) or (p.target and not q.target)
            q.x, q.y, q.at = p.x, p.y, now
            if p.name then q.name = p.name end
            if p.target then q.target, q.dir = p.target, p.dir end
            if not q.dir then q.dir = p.dir end
            return diff and true or false
        end
    end
    if #list >= PER_MAP then return false end
    list[#list + 1] = { kind = p.kind, x = p.x, y = p.y, name = p.name, target = p.target, dir = p.dir, at = now }
    return true
end

-- Reading the map's points --------------------------------------------------------------------------
local function str(t, fields)
    for _, k in ipairs(fields) do
        local v = rawget(t, k)
        if type(v) == "string" and v ~= "" then return v end
    end
end

local function num(t, fields)
    for _, k in ipairs(fields) do
        local v = rawget(t, k)
        if type(v) == "number" and v > 0 and v == math.floor(v) then return v end
    end
end

-- The tables of plain data the pin carries (itself and what it was given).
local function sources(pin, out)
    wipe(out)
    out[1] = pin
    for _, k in ipairs(Learn.INFO_FIELDS) do
        local v = rawget(pin, k)
        if type(v) == "table" and v ~= pin and type(rawget(v, 0)) ~= "userdata" then out[#out + 1] = v end
    end
    return out
end
local scratch = {}

-- Kind, and how it was found ("field" or "texture").
local function kindOf(src, pin)
    for _, t in ipairs(src) do
        for _, k in ipairs(Learn.KIND_FIELDS) do
            local c = classify(rawget(t, k))
            if c ~= nil then return c or nil, "field" end
        end
    end
    -- Last hint: the atlas or file of the pin's own texture.
    for _, k in ipairs(Learn.TEXTURE_FIELDS) do
        local tex = rawget(pin, k)
        if type(tex) == "table" then
            for _, m in ipairs({ "GetAtlas", "GetTexture" }) do
                local f = tex[m]
                if type(f) == "function" then
                    local ok, v = pcall(f, tex)
                    local c = ok and classify(type(v) == "string" and v or nil)
                    if c ~= nil then return c or nil, "texture" end
                end
            end
        end
    end
end

local function position(pin)
    local x, y = rawget(pin, "normalizedX"), rawget(pin, "normalizedY")
    if type(x) ~= "number" or type(y) ~= "number" then
        local f = pin.GetPosition
        if type(f) ~= "function" then return end
        local ok, a, b, inset = pcall(f, pin)
        if not ok or inset ~= nil then return end
        x, y = a, b
    elseif rawget(pin, "insetIndex") ~= nil then
        return
    end
    if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y then return end
    if x < 0 or x > 1 or y < 0 or y > 1 then return end
    return x, y
end

-- The zone a crossing leads to: a number field, else its name ("To X", "Nach X" or just "X").
local function targetOf(src, name, mapID)
    for _, t in ipairs(src) do
        local id = num(t, Learn.TARGET_FIELDS)
        if id and id ~= mapID then return id end
    end
    local find = ns.Waypoint and ns.Waypoint.FindMap
    if not name or type(find) ~= "function" then return end
    for _, n in ipairs({ name, name:match("^%a+%s+(.+)$") }) do
        local ok, id = pcall(find, n)
        if ok and type(id) == "number" and id ~= mapID then return id end
    end
end

-- Direction of a crossing on the screen (radians, 0 = right, counter-clockwise): towards the middle
-- of the target zone where both lie on one continent, else outwards from the middle of the map.
local function direction(mapID, x, y, target)
    local M = C_Map
    if target and M and M.GetMapInfo and M.GetMapRectOnMap then
        local ok, info = pcall(M.GetMapInfo, mapID)
        local parent = ok and type(info) == "table" and info.parentMapID
        if parent then
            local ok1, l, r, t, b = pcall(M.GetMapRectOnMap, mapID, parent)
            local ok2, l2, r2, t2, b2 = pcall(M.GetMapRectOnMap, target, parent)
            if ok1 and ok2 and type(l) == "number" and type(l2) == "number" and r > l and b > t then
                local px, py = l + (r - l) * x, t + (b - t) * y
                local dx, dy = (l2 + r2) / 2 - px, (t2 + b2) / 2 - py
                if dx * dx + dy * dy > 1e-8 then return math.atan2(-dy, dx) end
            end
        end
    end
    local dx, dy = x - 0.5, y - 0.5
    if dx * dx + dy * dy < 1e-6 then return 0 end
    return math.atan2(-dy, dx)
end
Learn.Direction = direction

-- The templates of the map addon's points on this map.
local function templates(map, out)
    wipe(out)
    local seen = {}
    for _, t in ipairs(Learn.TEMPLATES) do
        out[#out + 1] = t
        seen[t] = true
    end
    local pools = map.pinPools   -- a plain field of the map canvas (Blizzard_MapCanvas.lua), read only
    if type(pools) == "table" then
        for key in pairs(pools) do
            if type(key) == "string" and not seen[key] then
                local low = key:lower()
                for _, pat in ipairs(Learn.PATTERNS) do
                    if low:find(pat) then
                        out[#out + 1] = key
                        seen[key] = true
                        break
                    end
                end
            end
        end
    end
    return out
end
local tplScratch = {}

-- Reads every point of the map addon on the shown map. Calls fn(point, how) for each usable one;
-- returns the number of pins looked at.
local function eachPin(map, mapID, fn)
    if type(map.EnumeratePinsByTemplate) ~= "function" then return 0 end
    local n = 0
    for _, tpl in ipairs(templates(map, tplScratch)) do
        local ok, iter, state, init = pcall(map.EnumeratePinsByTemplate, map, tpl)
        if ok and type(iter) == "function" then
            for pin in iter, state, init do
                if type(pin) == "table" then
                    n = n + 1
                    local src = sources(pin, scratch)
                    local kind, how = kindOf(src, pin)
                    local x, y = position(pin)
                    if kind and x then
                        local name
                        for _, t in ipairs(src) do
                            name = str(t, Learn.NAME_FIELDS)
                            if name then break end
                        end
                        if name then name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%c|]", " ")
                            name = strtrim(name):sub(1, 80)
                            if name == "" then name = nil end
                        end
                        local target = kind == "crossing" and targetOf(src, name, mapID) or nil
                        fn({ kind = kind, x = x, y = y, name = name, target = target,
                            dir = kind == "crossing" and direction(mapID, x, y, target) or nil }, how)
                    end
                end
            end
        end
    end
    return n
end

-- The addon's own frames on the canvas (see the head of this file). The kind is the exact word of
-- the row; a place with a dungeon and a raid is kept as a dungeon.
Learn.MARK = "isLeaMapsPin"
local ROW_KIND = { Dungeon = "dungeon", Raid = "raid", Dunraid = "dungeon", Arrow = "crossing" }
local kids = {}
local function gather(...)
    wipe(kids)
    for i = 1, select("#", ...) do kids[i] = (select(i, ...)) end
    return kids
end

local function cleanName(name)
    if type(name) ~= "string" then return end
    name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%c|]", " ")
    name = strtrim(name):sub(1, 80)
    if name ~= "" then return name end
end

local function eachLoose(map, mapID, fn)
    if type(map.GetCanvas) ~= "function" then return 0 end
    local ok, canvas = pcall(map.GetCanvas, map)
    if not ok or type(canvas) ~= "table" or type(canvas.GetChildren) ~= "function" then return 0 end
    local n = 0
    for _, f in ipairs(gather(canvas:GetChildren())) do
        if type(f) == "table" and rawget(f, Learn.MARK) == true then
            local row = rawget(f, "data")
            local shown = type(f.IsShown) == "function" and f:IsShown()
            if shown and type(row) == "table" then
                n = n + 1
                local kind = ROW_KIND[rawget(row, 1)]
                local x, y = rawget(row, 2), rawget(row, 3)
                if kind and type(x) == "number" and type(y) == "number" and x == x and y == y
                    and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
                    x, y = x / 100, y / 100
                    local p = { kind = kind, x = x, y = y, name = cleanName(rawget(row, 4)) }
                    if kind == "crossing" then
                        local target, turn = rawget(row, 13), rawget(row, 12)
                        if type(target) == "number" and target > 0 and target ~= mapID then p.target = target end
                        -- The arrow's picture points up unturned; BoroUI counts from the right.
                        if type(turn) == "number" and turn == turn then
                            p.dir = turn + math.pi / 2
                        else
                            p.dir = direction(mapID, x, y, p.target)
                        end
                    end
                    fn(p, "frame")
                end
            end
        end
    end
    wipe(kids)
    return n
end

-- Whether learning runs now: the switch, and the map addon is loaded.
function Learn.Active()
    return cfg().learn ~= false and ns.MapLeatrix.Which() == "maps"
end

-- Learns from the shown map. Returns true when something new was kept.
function Learn.FromMap(map, mapID)
    if not (map and type(mapID) == "number" and Learn.Active()) then return false end
    local new = false
    local function keep(p)
        if Learn.Keep(mapID, p) then new = true end
    end
    pcall(eachLoose, map, mapID, keep)
    pcall(eachPin, map, mapID, keep)
    if new then changed() end
    return new
end

-- For /boro map: what was found on this map (pins looked at, usable points, kinds by texture).
function Learn.Probe(map, mapID)
    local found = { pins = 0, points = 0, byTexture = 0, templates = {} }
    if not map then return found end
    for _, t in ipairs(templates(map, tplScratch)) do
        local ok, n = pcall(map.GetNumActivePinsByTemplate or function() return 0 end, map, t)
        if ok and type(n) == "number" and n > 0 then found.templates[#found.templates + 1] = t .. " (" .. n .. ")" end
    end
    local ok, n = pcall(eachPin, map, mapID, function(_, how)
        found.points = found.points + 1
        if how == "texture" then found.byTexture = found.byTexture + 1 end
    end)
    found.pins = ok and n or 0
    -- The addon's own frames on the canvas (no pins).
    local okL, nL = pcall(eachLoose, map, mapID, function() found.points = found.points + 1 end)
    found.frames = okL and nL or 0
    found.pins = found.pins + found.frames
    if found.frames > 0 then found.templates[#found.templates + 1] = Learn.MARK .. " (" .. found.frames .. ")" end
    -- Every pin template in use on this map, and the canvas children that are no pins: with these
    -- two lines the names of a map addon's points can be told from the game (02.12.2026: the
    -- guessed names found nothing).
    found.all, found.loose = {}, {}
    local pools = type(map.pinPools) == "table" and map.pinPools or {}
    for tpl in pairs(pools) do
        if type(tpl) == "string" then
            local okN, cnt = pcall(map.GetNumActivePinsByTemplate or function() return 0 end, map, tpl)
            if okN and type(cnt) == "number" and cnt > 0 and #found.all < 30 then
                found.all[#found.all + 1] = tpl .. " (" .. cnt .. ")"
            end
        end
    end
    table.sort(found.all)
    local okC, canvas = pcall(function() return map.GetCanvas and map:GetCanvas() end)
    if okC and type(canvas) == "table" and type(canvas.GetChildren) == "function" then
        local kids = { canvas:GetChildren() }
        local seen = {}
        for _, k in ipairs(kids) do
            if type(k) == "table" and rawget(k, "pinTemplate") == nil and type(k.IsShown) == "function" and k:IsShown() then
                local okD, name = pcall(function() return (k.GetName and k:GetName()) or (k.GetDebugName and k:GetDebugName()) end)
                name = okD and type(name) == "string" and name or "?"
                name = name:gsub("%d+$", "#")
                seen[name] = (seen[name] or 0) + 1
            end
        end
        for name, cnt in pairs(seen) do
            if #found.loose < 12 then found.loose[#found.loose + 1] = name .. " (" .. cnt .. ")" end
        end
        table.sort(found.loose)
    end
    return found
end
