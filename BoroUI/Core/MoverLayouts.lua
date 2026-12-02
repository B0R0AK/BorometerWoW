local _, ns = ...

-- Places per Edit Mode layout (wish 02.12.2026: the move mode should feel like Blizzard's Edit
-- Mode). A switch: "profile" (default, as before: one set of places per BoroUI profile) or
-- "layout" (one set per Blizzard layout, exchanged when Blizzard's active layout changes).
--
-- Nothing is hooked into Edit Mode and nothing of Blizzard's is written. Read only:
--   * C_EditMode.GetLayouts() returns a fresh table: the saved layouts and activeLayout, an index
--     into Blizzard's presets followed by the saved layouts (EditModeManager.lua, UpdateLayoutInfo
--     puts the presets in front and GetActiveLayoutInfo indexes that list with activeLayout).
--   * Events EDIT_MODE_LAYOUTS_UPDATED (login, save, another layout chosen) and
--     PLAYER_SPECIALIZATION_CHANGED (Blizzard's manager reads the layouts again there itself).
--
-- Data (section moverLayouts, additive): mode, active (key of the layout the working set
-- profile.movers belongs to), profile (the places of the mode "profile" while "layout" is on),
-- layouts[key] (the places of every layout seen). profile.movers stays the working set every
-- other part reads, so Snapshot/Revert, ResetAll, base profiles and the export work unchanged.
local ML = {}
ns.MoverLayouts = ML
local Mover = ns.Mover
local copy = ns.Copy

ns.Config:Register("moverLayouts", { mode = "profile", layouts = {} })

local function store() return ns.Config:Get("moverLayouts") end

local function presetCount()
    local e = type(Enum) == "table" and Enum.EditModePresetLayouts
    if type(e) ~= "table" then return 2 end  -- Modern, Classic
    local n = 0
    for _ in pairs(e) do n = n + 1 end
    return n > 0 and n or 2
end
ML.PresetCount = presetCount  -- Modules/DamageMeterSkin/BlizzLayout.lua

local CHARACTER = 2  -- Enum.EditModeLayoutType.Character
local function keyOf(layout)
    local name, kind = layout.layoutName, layout.layoutType
    if not ns.IsPlain(name) or type(name) ~= "string" then return nil end
    if not ns.IsPlain(kind) or type(kind) ~= "number" then kind = 1 end
    local character = type(Enum) == "table" and Enum.EditModeLayoutType and Enum.EditModeLayoutType.Character or CHARACTER
    -- A character's own layouts belong to that character: two characters on one BoroUI profile
    -- may both have a layout called "Raid".
    if kind == character then return kind .. ":" .. tostring(ns.charKey) .. ":" .. name, kind end
    return kind .. ":" .. name, kind
end

-- Blizzard's active layout: its key, and all layouts there are (key -> type).
-- Presets: "preset:<index>" (their names are translated, the index is not).
-- `given`: the layout info the event EDIT_MODE_LAYOUTS_UPDATED carries (Blizzard's manager uses it
-- the same way); it goes before GetLayouts, which may still answer with the layout left
-- (reported 02.12.2026: the places did not follow a layout chosen in Edit Mode).
local function read(given)
    local info = given
    if type(info) ~= "table" or type(info.layouts) ~= "table" then
        local api = rawget(_G, "C_EditMode")
        if not (type(api) == "table" and type(api.GetLayouts) == "function") then return nil end
        local ok
        ok, info = pcall(api.GetLayouts)
        if not ok or type(info) ~= "table" then return nil end
    end
    local index, layouts = info.activeLayout, info.layouts
    if not ns.IsPlain(index) or type(index) ~= "number" or type(layouts) ~= "table" then return nil end
    local presets = presetCount()
    local all, active = {}, nil
    for i = 1, presets do all["preset:" .. i] = 0 end
    if index >= 1 and index <= presets then active = "preset:" .. index end
    for i, layout in ipairs(layouts) do
        if type(layout) == "table" then
            local key, kind = keyOf(layout)
            if key then
                all[key] = kind
                if i == index - presets then active = key end
            end
        end
    end
    return active, all
end

function ML.ActiveKey() return (read()) end
function ML.Mode() return store().mode == "layout" and "layout" or "profile" end

local function replace(movers, places)
    wipe(movers)
    for id, pos in pairs(copy(places)) do movers[id] = pos end
end

-- The working set becomes the one of layout `key`. A layout seen for the first time takes the
-- places as they stand (nothing jumps).
local function enter(s, key)
    local movers = ns.Config:Get("movers")
    local saved = s.layouts[key]
    if type(saved) == "table" then replace(movers, saved) else s.layouts[key] = copy(movers) end
    s.active = key
end

-- A layout renamed in Edit Mode keeps its places: exactly one key gone and one new of the same
-- type since the last look of this session (a deleted or a new layout changes the count).
local lastKeys
local function followRename(s, all)
    local known = lastKeys
    lastKeys = all
    if not known then return end
    local gone, goneN, new, newN = nil, 0, nil, 0
    for key in pairs(known) do if all[key] == nil then gone, goneN = key, goneN + 1 end end
    for key in pairs(all) do if known[key] == nil then new, newN = key, newN + 1 end end
    if goneN ~= 1 or newN ~= 1 or known[gone] ~= all[new] then return end
    if s.layouts[new] == nil then
        s.layouts[new], s.layouts[gone] = s.layouts[gone], nil
        if s.active == gone then s.active = new end
    end
end

-- Looks at Blizzard's active layout and exchanges the places when it is another one than the
-- working set belongs to. Returns true when the places were exchanged.
function ML:Sync(given)
    local s = store()
    if type(s.layouts) ~= "table" then s.layouts = {} end
    local key, all = read(given)
    if not key then return false end
    followRename(s, all)
    if s.mode ~= "layout" or s.active == key then return false end
    if s.active then s.layouts[s.active] = copy(ns.Config:Get("movers")) end
    enter(s, key)
    Mover:Reapply(true)
    return true
end

-- Switching the mode loses nothing: the places of the mode left stay stored.
function ML:SetMode(mode)
    mode = mode == "layout" and "layout" or "profile"
    local s = store()
    if type(s.layouts) ~= "table" then s.layouts = {} end
    if ML.Mode() == mode then return false end
    local movers = ns.Config:Get("movers")
    if mode == "layout" then
        s.profile = copy(movers)
        s.mode, s.active = "layout", nil
        local key, all = read()
        if key then
            followRename(s, all)
            enter(s, key)
        end
    else
        if s.active then s.layouts[s.active] = copy(movers) end
        s.mode, s.active = "profile", nil
        if type(s.profile) == "table" then replace(movers, s.profile) end
    end
    Mover:Reapply(true)
    return true
end

local function sync() ML:Sync() end
ns.Events:Register("PLAYER_LOGIN", ML, sync)
ns.Events:Register("PLAYER_ENTERING_WORLD", ML, sync)
ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", ML, function(_, _, info)
    ML.events = (ML.events or 0) + 1
    ML:Sync(info)
    -- And once more a moment later with what the client then reports.
    C_Timer.After(0.2, sync)
end)

-- /boro layouts: what BoroUI sees (for reports when the places do not follow a layout).
function ML.Report()
    local s = store()
    local key, all = read()
    local p = ns.Debug.Print
    p(("Plätze je Layout: Modus %s, Blizzards Layout %s, BoroUIs Stand %s, Ereignisse %d"):format(
        tostring(s.mode), tostring(key), tostring(s.active), ML.events or 0))
    local names = {}
    for k in pairs(all or {}) do names[#names + 1] = k .. (type(s.layouts) == "table" and s.layouts[k] and " (gespeichert)" or "") end
    table.sort(names)
    p("  Layouts: " .. table.concat(names, ", "))
    local api = rawget(_G, "C_EditMode")
    local ok, info = pcall(function() return api.GetLayouts() end)
    p(("  activeLayout %s, gespeicherte Layouts %s, Presets %d"):format(tostring(ok and info and info.activeLayout),
        tostring(ok and info and info.layouts and #info.layouts), presetCount()))
end
ns.Events:Register("PLAYER_SPECIALIZATION_CHANGED", ML, function(_, _, unit)
    if not ns.IsSecret(unit) and (unit == nil or unit == "player") then ML:Sync() end
end)
