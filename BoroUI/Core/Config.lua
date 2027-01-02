local _, ns = ...

-- Profiles in BorometerDB.profiles; modules register defaults per section, filled in additively.
local Config = {}
ns.Config = Config

local DB_VERSION = 4
local defaults = {}
local db, profile

local function fill(target, source)
    for k, v in pairs(source) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then target[k] = {} end
            fill(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
end

-- Ordered, versioned migrations. Add one per structural change, never edit old ones.
local migrations = {
    -- 2: old profiles still carry autoShow = true from the former default.
    [2] = function(db)
        for _, p in pairs(db.profiles or {}) do
            if type(p.ring) == "table" then p.ring.autoShow = nil end
        end
    end,
    -- 3: one aura system for BoroUI's unit frames.
    [3] = function(db)
        local OF = ns.OwnFramesModule
        if not (OF and OF.MigrateGroupAuras) then return end
        for _, p in pairs(db.profiles or {}) do
            if type(p) == "table" then ns.Debug.Guard("Config", OF.MigrateGroupAuras, p) end
        end
    end,
    -- 4: the party's gap no longer follows the boss frames' gap; a party that did keeps its place.
    [4] = function(db)
        for _, p in pairs(db.profiles or {}) do
            local o = type(p) == "table" and p.ownframes
            if type(o) == "table" and o.partyGap == nil and type(o.groupGap) == "number" then o.partyGap = o.groupGap end
        end
    end,
}

Config.DB_VERSION = DB_VERSION

-- Runs the migrations after `from` on one profile (an imported text from an older BoroUI).
function Config:MigrateProfile(p, from)
    local one = { profiles = { p } }
    for v = math.max(0, math.floor(from)) + 1, DB_VERSION do
        if migrations[v] then migrations[v](one) end
    end
end

function Config:Register(section, sectionDefaults)
    defaults[section] = sectionDefaults
    if profile then
        profile[section] = profile[section] or {}
        fill(profile[section], sectionDefaults)
    end
end

-- The registered defaults of a section (read-only use: reset buttons refill from them).
function Config:Defaults(section)
    return defaults[section]
end

function Config:Get(section)
    return profile[section]
end

function Config:IsModuleEnabled(name)
    return profile.modules[name] ~= false
end

function Config:SetModuleEnabled(name, enabled)
    profile.modules[name] = enabled and true or false
    if enabled then ns:EnableModule(name) else ns:DisableModule(name) end
end

function Config:Reset()
    self:Backup("vor: Profil zurücksetzen")
    -- Empty but marked as a new one: a profile named like a base profile is not taken for one again.
    db.profiles[db.profileKeys[ns.charKey]] = { base = { role = false } }
    ReloadUI()
end

local function init()
    BorometerDB = BorometerDB or {}
    db = BorometerDB
    db.profiles = db.profiles or {}
    db.profileKeys = db.profileKeys or {}
    db.version = db.version or DB_VERSION

    for v = db.version + 1, DB_VERSION do
        if migrations[v] then migrations[v](db) end
        db.version = v
    end

    ns.charKey = UnitName("player") .. "-" .. GetRealmName()
    local name = db.profileKeys[ns.charKey] or "Default"
    db.profileKeys[ns.charKey] = name
    db.profiles[name] = db.profiles[name] or {}
    profile = db.profiles[name]
    profile.modules = profile.modules or {}
    profile.movers = profile.movers or {}
    for section, d in pairs(defaults) do
        profile[section] = profile[section] or {}
        fill(profile[section], d)
    end
end

ns.Events:Register("ADDON_LOADED", Config, function(_, _, addon)
    if addon ~= ns.name then return end
    ns.Events:Unregister("ADDON_LOADED", Config)
    init()
    ns.Config.ready = true
end)

ns.Events:Register("PLAYER_LOGIN", Config, function()
    ns:StartModules()
end)

-- Exposed for tests only (and Profiles.lua: the known sections).
Config._defaults = function() return defaults end
Config._init = init
Config._fill = fill
