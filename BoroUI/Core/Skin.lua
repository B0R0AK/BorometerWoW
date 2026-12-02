local _, ns = ...

-- Skins are registered as small functions. Each runs in an error boundary, once,
-- and only when the Blizzard addon that owns the frame is loaded (lazy for LoD windows).
local Skin = {}
ns.Skin = Skin

local pending = {}  -- addonName -> array of skins
local applied = {}
local all, byName = {}, {}  -- registration order, for the options panel

local function run(skin)
    if applied[skin.name] then return end
    -- Master switch: the "Skins" module. Off means no skin runs at all (after /reload).
    if not ns.Config:IsModuleEnabled("Skins") then return end
    if not ns.Config:Get("skins").enabled[skin.name] then return end
    applied[skin.name] = true
    -- A window addon can load in combat (opened from a keybind). Skins hook scripts and change
    -- art on frames that may be protected then, so they wait for the end of combat.
    -- Skin.current names the running skin, so Skin.Window can file its card under it (settings
    -- per window, Skins/Look.lua).
    ns.Combat:Defer(ns.Debug.Guard, "Skin:" .. skin.name, function()
        Skin.current = skin.name
        local ok, err = pcall(skin.fn)
        Skin.current = nil
        if not ok then error(err, 0) end
    end)
end

-- addon = name of the Blizzard (or third-party) addon providing the frame, or nil for
-- always-loaded UI.
function Skin:Register(name, addon, fn)
    assert(not byName[name], "duplicate skin " .. name)
    local skin = { name = name, addon = addon, fn = fn }
    all[#all + 1] = skin
    byName[name] = skin
    local key = addon or "*"
    pending[key] = pending[key] or {}
    table.insert(pending[key], skin)
    local enabled = ns.Config.ready and ns.Config:Get("skins").enabled
    if enabled and enabled[name] == nil then enabled[name] = true end
    if ns.Config.ready and (not addon or C_AddOns.IsAddOnLoaded(addon)) then run(skin) end
end

ns.Config:Register("skins", { enabled = {} })

local function runList(list)
    if not list then return end
    for _, skin in ipairs(list) do
        local enabled = ns.Config:Get("skins").enabled
        if enabled[skin.name] == nil then enabled[skin.name] = true end
        run(skin)
    end
end

ns.Events:Register("PLAYER_LOGIN", Skin, function()
    runList(pending["*"])
    for addon, list in pairs(pending) do
        if addon ~= "*" and C_AddOns.IsAddOnLoaded(addon) then runList(list) end
    end
end)

ns.Events:Register("ADDON_LOADED", Skin, function(_, _, addon)
    if ns.Config.ready then runList(pending[addon]) end
end)

-- Read side for the options panel. Skins cannot be undone at runtime (art is hidden, hooks stay),
-- so a switch takes effect after /reload; IsApplied tells whether one already ran this session.
function Skin:List()
    local out = {}
    for i, skin in ipairs(all) do out[i] = { name = skin.name, addon = skin.addon } end
    return out
end

function Skin:IsEnabled(name)
    return ns.Config:Get("skins").enabled[name] ~= false
end

function Skin:SetEnabled(name, state)
    if not byName[name] then return false end
    ns.Config:Get("skins").enabled[name] = state and true or false
    return true
end

function Skin:IsApplied(name)
    return applied[name] == true
end


Skin._byName = function(name) return byName[name] end  -- tests

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf.Tag(Skin, "Skins")
ns.Perf:Site("Skins", "Skin anwenden", function() return run end, function(fn) run = fn end)
