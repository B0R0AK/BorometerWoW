local ns = BoroUI_NS

-- What the profile in use started with: the settings of its base profile (Welcome.lua), else those of a new one,
-- in the designs picked now. Every mark "geändert" compares with it and every reset leads back to it: the rows
-- of the pages (FlatRow.lua) and the values of the parts (PartValues.lua).
local P = {}
ns.ProfileStart = P

local state          -- { laid, first, frames }, thrown away as soon as one of its reasons changes
local reasons = {}
local function differs(i, v)
    if reasons[i] == v then return false end
    reasons[i] = v
    return true
end

-- The sections of the start, each copied when it is first read. design, rows: picked on top; nil: none.
local function make(login, design, rows, anew)
    local Config, data = ns.Config, ns.Welcome.StartSettings()
    local out = setmetatable({}, { __index = function(t, section)
        local s = ns.Copy(data[section] or {})
        Config._fill(s, Config:Defaults(section) or {})
        rawset(t, section, s)
        return s
    end })
    local ok, err = ns.FlatRow.Default(function()
        if login then ns.DamageMeterSkin.Migrate() end
        if not design then return end
        ns.OwnFramesModule.PickDesign(design)
        if anew then ns.DamageMeterSkin.RowDesigner.Lay("own") end
        ns.DamageMeterSkin.RowDesigner.Lay(rows)
    end, out)
    if not ok then error(err, 0) end
    return out
end

-- The start as it counts right now; the same table until something it hangs on changes.
local held  -- while P.Hold runs
function P.Now()
    if held then return held end
    local Config, DMS = ns.Config, ns.DamageMeterSkin
    local role, base = ns.Welcome.ProfileRole(), Config:Get("base")
    local design, rows = ns.OwnFramesModule.DesignName(), DMS.IsPoster() and DMS.PosterForm() or "own"
    -- What BoroUI lays over a profile at a login is no change either, once that login was.
    local login = Config:Get("meter").lookVersion == DMS.LOOK_VERSION
    local new = differs(1, Config:Get("movers"))  -- another profile
    new = differs(2, role) or new
    new = differs(3, base.w) or new
    new = differs(4, base.h) or new
    new = differs(5, base.look) or new
    new = differs(6, base.rows) or new
    new = differs(7, login) or new
    new = differs(8, design) or new
    new = differs(9, rows) or new
    if new or not state then
        state = nil  -- an error below must not leave the old one in place
        -- rows picked by the player, not by the base profile, come as the design is.
        state = { laid = make(login, design, rows, base.rows), login = login, frames = {} }
    end
    return state
end

-- Runs fn, which only compares and writes nothing: the reasons are looked at once, not for every value.
function P.Hold(fn, ...)
    if held then return fn(...) end
    held = P.Now()
    local ok, v = pcall(fn, ...)
    held = nil  -- also after an error
    if not ok then error(v, 0) end
    return v
end

function P.Section(name) return P.Now().laid[name] end

-- A row's value at the start. first: without the designs picked since, for the rows that pick one.
function P.Read(get, first)
    local now = P.Now()
    if first and not now.first then now.first = make(now.login) end
    return ns.FlatRow.Default(get, first and now.first or now.laid)
end

-- The setting of a unit frame or raid tier.
function P.Frame(key)
    local now = P.Now()
    if not now.frames[key] then
        local ok, v = P.Read(function() return ns.OwnFramesModule.FrameConfig(key) end)
        if not ok then error(v, 0) end
        now.frames[key] = v
    end
    return now.frames[key]
end
