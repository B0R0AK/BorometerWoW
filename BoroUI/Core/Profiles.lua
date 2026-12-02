local _, ns = ...

-- Profiles (wish 01.12.2026: "Profilsystem und Import und Export"). BorometerDB.profiles holds
-- them by name, BorometerDB.profileKeys points each character at one (Config.lua). Modules read
-- their settings at start, so switching, copying and importing take effect after a reload.
-- Export: the profile as CBOR, deflated and Base64 (C_EncodingUtil, part of the 12.x client),
-- behind the prefix "BORO1:". Import checks everything before it writes: known sections only,
-- plain values only (strings, numbers, booleans, tables), a size limit, nothing is executed.
local Config = ns.Config

local PREFIX = "BORO1:"    -- old: the whole profile
local PREFIX2 = "BORO2:"   -- since 01.12.2026: only what differs from the defaults (like Edit Mode)
local MAX_LEN = 200000
local MAX_DEPTH = 8

local function db() return BorometerDB end

local function copy(v, depth)
    if type(v) ~= "table" then return v end
    if (depth or 0) > MAX_DEPTH then return nil end
    local out = {}
    for k, x in pairs(v) do
        local tk = type(k)
        if tk == "string" or tk == "number" then out[k] = copy(x, (depth or 0) + 1) end
    end
    return out
end

function Config:ProfileName()
    return db().profileKeys[ns.charKey]
end

function Config:ProfileList()
    local out = {}
    for name in pairs(db().profiles) do out[#out + 1] = name end
    table.sort(out)
    return out
end

local function validName(name)
    return type(name) == "string" and name:match("%S") ~= nil and #name <= 40
end
Config.ValidProfileName = validName

-- Point this character at another profile (made empty if new); takes effect after a reload.
function Config:UseProfile(name)
    if not validName(name) then return false end
    db().profiles[name] = db().profiles[name] or {}
    db().profileKeys[ns.charKey] = name
    return true
end

-- A new profile, empty or as a copy of the current one; this character then uses it.
function Config:NewProfile(name, asCopy)
    if not validName(name) or db().profiles[name] then return false end
    db().profiles[name] = asCopy and copy(db().profiles[self:ProfileName()]) or {}
    return self:UseProfile(name)
end

-- The current profile becomes a copy of another one.
function Config:CopyProfile(from)
    local src = db().profiles[from]
    if not src or from == self:ProfileName() then return false end
    db().profiles[self:ProfileName()] = copy(src)
    return true
end

-- Renames a profile (wish 01.12.2026); every character using it follows. The table itself moves,
-- so the active profile keeps working without a reload.
function Config:RenameProfile(old, new)
    if not db().profiles[old] then return false, "missing" end
    if not validName(new) then return false, "name" end
    if old == new then return true end
    if db().profiles[new] then return false, "exists" end
    db().profiles[new] = db().profiles[old]
    db().profiles[old] = nil
    for char, used in pairs(db().profileKeys) do
        if used == old then db().profileKeys[char] = new end
    end
    return true
end

-- A copy of any profile under a new name; nobody switches to it.
function Config:DuplicateProfile(from, new)
    if not db().profiles[from] then return false, "missing" end
    if not validName(new) then return false, "name" end
    if db().profiles[new] then return false, "exists" end
    db().profiles[new] = copy(db().profiles[from])
    return true
end

-- Deletes a profile no character uses (the current one cannot be deleted).
function Config:DeleteProfile(name)
    if not db().profiles[name] or name == self:ProfileName() then return false end
    for _, used in pairs(db().profileKeys) do
        if used == name then return false, "used" end
    end
    db().profiles[name] = nil
    return true
end

local function encoder()
    local E = C_EncodingUtil
    if not (E and E.SerializeCBOR and E.DeserializeCBOR and E.CompressString and E.DecompressString
        and E.EncodeBase64 and E.DecodeBase64) then return nil end
    return E
end

-- Short export (wish 01.12.2026: "so wie beim Blizzard Edit Mode, nicht so ein langer Code"):
-- only values that differ from the registered defaults, numbers rounded to two places, no view
-- state (open sections). A scope narrows it to one area. On import the defaults fill the rest.
-- moverLayouts (places per Edit Mode layout, Core/MoverLayouts.lua) is not exported either: its
-- keys are the names of this account's Blizzard layouts. The export carries the working set
-- (movers), the places as they stand; an import takes them as the places of the importer's
-- current mode and layout.
local VIEW_STATE = { settingsopen = true, skinspanel = true, moverLayouts = true }
local SCOPES = {
    unitframes = { sections = { ownframes = true, groupbuffs = true, groupdebuffs = true, dispelglow = true,
        unitframes = true }, movers = "^Unit_" },
    meter = { sections = { meter = true }, movers = "^Holder_meter" },
    look = { sections = { look = true, skinLook = true, skins = true, customSkins = true, windows = true,
        character = true, micromenu = true } },
    positions = { sections = { moverOptions = true, holders = true, elementScale = true }, movers = "" },
}
Config.EXPORT_SCOPES = { { "all", "Alles" }, { "unitframes", "Einheitenfenster" }, { "meter", "Damage Meter" },
    { "look", "Aussehen und Skins" }, { "positions", "Positionen" } }

local function round(x)
    if type(x) == "number" and x ~= math.floor(x) then return math.floor(x * 100 + 0.5) / 100 end
    return x
end

local function rounded(v, depth)
    if type(v) ~= "table" then return round(v) end
    if (depth or 0) > MAX_DEPTH then return nil end
    local out = {}
    for k, x in pairs(v) do
        local tk = type(k)
        if tk == "string" or tk == "number" then out[k] = rounded(x, (depth or 0) + 1) end
    end
    return out
end

-- What differs from the defaults (nil when nothing does).
local function diff(v, d, depth)
    if type(v) ~= "table" then
        if round(v) == round(d) then return nil end
        return round(v)
    end
    if type(d) ~= "table" then return rounded(v, depth) end
    if (depth or 0) > MAX_DEPTH then return nil end
    local out
    for k, x in pairs(v) do
        local tk = type(k)
        if tk == "string" or tk == "number" then
            local dx = diff(x, d[k], (depth or 0) + 1)
            if dx ~= nil then
                out = out or {}
                out[k] = dx
            end
        end
    end
    return out
end
Config._diff = diff  -- tests

function Config:ExportProfile(scope)
    local E = encoder()
    if not E then return nil, "noencoder" end
    local src = db().profiles[self:ProfileName()] or {}
    local sc = SCOPES[scope or "all"]
    local defs = Config._defaults()
    local p = {}
    for section, v in pairs(src) do
        if type(section) == "string" and not VIEW_STATE[section] and type(v) == "table" then
            if section == "movers" then
                local pattern = sc and sc.movers
                if not sc or pattern then
                    local m
                    for id, pos in pairs(v) do
                        if type(id) == "string" and (not pattern or id:find(pattern)) then
                            m = m or {}
                            m[id] = rounded(pos)
                        end
                    end
                    p.movers = m
                end
            elseif not sc or sc.sections[section] then
                p[section] = diff(v, defs[section] or {})
            end
        end
    end
    local data = { v = 2, s = scope ~= "all" and scope or nil, p = p }
    local ok, out = pcall(function() return E.EncodeBase64(E.CompressString(E.SerializeCBOR(data))) end)
    if not ok or type(out) ~= "string" then return nil, "encode" end
    return PREFIX2 .. out
end

-- Keeps only known sections (registered defaults, modules, movers) with plain values.
local function clean(p)
    local known = { modules = true, movers = true }
    for section in pairs(Config._defaults()) do known[section] = true end
    local out = {}
    for k, v in pairs(p) do
        if type(k) == "string" and known[k] and type(v) == "table" then out[k] = copy(v) end
    end
    out.moverLayouts = nil  -- never imported: the importer's own layouts and mode stay (see VIEW_STATE)
    return out
end

-- Reads an export string. Returns the profile table or nil and a reason.
function Config:DecodeProfile(text)
    if type(text) ~= "string" then return nil, "empty" end
    text = text:gsub("%s", "")
    if #text == 0 then return nil, "empty" end
    if #text > MAX_LEN then return nil, "size" end
    local head = text:sub(1, #PREFIX)
    if head ~= PREFIX and head ~= PREFIX2 then return nil, "prefix" end
    local E = encoder()
    if not E then return nil, "noencoder" end
    local ok, data = pcall(function()
        return E.DeserializeCBOR(E.DecompressString(E.DecodeBase64(text:sub(#PREFIX + 1))))
    end)
    if not ok or type(data) ~= "table" then return nil, "broken" end
    local p = (head == PREFIX2) and data.p or data.profile
    if type(p) ~= "table" then return nil, "broken" end
    return clean(p), data.s
end

-- Deep merge: the values of src win, everything else in dst stays.
local function merge(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" and type(dst[k]) == "table" then merge(dst[k], v) else dst[k] = copy(v) end
    end
end

-- Takes an export into the active profile: only what the text holds changes (a short export of
-- the unit frames leaves everything else as it is). Takes effect after a reload.
function Config:MergeIntoCurrent(text)
    local p, why = self:DecodeProfile(text)
    if not p then return false, why end
    local cur = db().profiles[self:ProfileName()]
    merge(cur, p)
    return true
end

-- Imports into a new profile (or replaces the named one) and points this character at it.
function Config:ImportProfile(text, name)
    if not validName(name) then return false, "name" end
    local p, why = self:DecodeProfile(text)
    if not p then return false, why end
    db().profiles[name] = p
    db().profileKeys[ns.charKey] = name
    return true
end
