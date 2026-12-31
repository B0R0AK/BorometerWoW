local _, ns = ...

-- Nameplates: the small frames the game puts over units in the world. BoroUI lays a frame of its own on
-- each plate and makes Blizzard's invisible; the click area stays Blizzard's. Off until switched on.
-- In a fight most values of a unit are "secret values" (hidden from addons): they go to widgets unread.
-- Frame.lua draws a plate, Unit.lua fills it, Cast.lua is its cast bar.
local M = {}
ns.Nameplates = M
local plain = ns.IsPlain

M.DESIGNS = { { "blizzard", "Standard" }, { "boro", "BoroUI" }, { "slant", "BoroStyle" } }
M.MAX = 40  -- the game has the unit names nameplate1 to nameplate40
-- Other addons that draw nameplates: BoroUI stands back for them.
M.OTHERS = { "Platynator", "Plater", "Kui_Nameplates", "TidyPlates_ThreatPlates", "NeatPlates" }

-- A part of a plate: show, size, and x, y that move it away from its place in the design. A `point`
-- (set by the designer) gives it a place of its own on the health bar instead.
local function part(size, more)
    local p = { show = true, size = size, x = 0, y = 0 }
    for k, v in pairs(more or {}) do p[k] = v end
    return p
end

ns.Config:Register("nameplates", {
    enabled = false,
    design = "boro",       -- blizzard: Blizzard's own plates, BoroUI draws nothing
    scale = 1, offsetY = 0,
    target = true, targetScale = 1.15, focus = true, dim = 0.6,
    friendlyName = true, neutralName = true,
    threat = true, threatStyle = "edge", threatRole = "auto", threatSafe = true,
    boro = { width = 120, height = 8, parts = {
        health = part(0), name = part(11), level = part(11), percent = part(13), kind = part(11),
        mark = part(18), cast = part(10, { height = 6, icon = true }),
    } },
    slant = { width = 130, height = 4, parts = {
        health = part(0), name = part(12), level = part(8), percent = part(22), kind = part(8),
        mark = part(18), cast = part(9, { height = 3, icon = false }),
    } },
})

local function cfg() return ns.Config:Get("nameplates") end
M.Config = cfg
-- The settings of the chosen design; nil for Blizzard's own plates.
function M.Design()
    local o = cfg()
    return o.design ~= "blizzard" and type(o[o.design]) == "table" and o[o.design] or nil
end

-- Another nameplate addon that is loaded, or nil.
function M.Other()
    for _, name in ipairs(M.OTHERS) do
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) then return name end
    end
end

-- Does BoroUI draw plates right now.
function M.Active()
    local o = cfg()
    return o.enabled == true and M.Design() ~= nil and not M.Other() and type(C_NamePlate) == "table"
end

local byUnit = {}  -- unit name -> BoroUI's frame on its plate
M.byUnit = byUnit
local pool
local stamp = 0    -- grows with every change of the settings: a frame laid out for an older one is laid out again

local function reset(f)
    f:UnregisterAllEvents()
    f:Hide()
    f:ClearAllPoints()
    f.unit = nil
    M.CastHide(f)
end

-- Blizzard's frame on a plate, invisible or back. Alpha only: hidden or moved, its click area would go.
local veiled = setmetatable({}, { __mode = "k" })  -- Blizzard's frame -> true while BoroUI draws its plate
local hooked = setmetatable({}, { __mode = "k" })  -- Blizzard's frames that have the hook below
local glowAlpha = setmetatable({}, { __mode = "k" })  -- Blizzard's glow -> its alpha before BoroUI hid it
local busy = false
local function veil(f, plate)
    local theirs = plate and plate.UnitFrame
    if type(theirs) ~= "table" or not theirs.SetAlpha then return false end
    f.blizz = theirs
    veiled[theirs] = true
    -- Blizzard sets the alpha again (range check, set-up): a hook (a function run after Blizzard's own)
    -- puts it back to 0 while the plate is BoroUI's.
    if not hooked[theirs] then
        hooked[theirs] = true
        hooksecurefunc(theirs, "SetAlpha", function(self)
            if not veiled[self] or busy then return end
            busy = true
            self:SetAlpha(0)
            busy = false
        end)
    end
    theirs:SetAlpha(0)
    -- The white glow on the selected plate ignores the alpha of its parent: it gets its own.
    local glow = theirs.selectionHighlight
    if type(glow) == "table" and glow.SetAlpha and glow.GetAlpha then
        if not glowAlpha[glow] then glowAlpha[glow] = glow:GetAlpha() or 1 end
        glow:SetAlpha(0)
    end
    return true
end
-- Blizzard builds its frame in the same event; when BoroUI came first it is there one frame later.
function M.Veil(unit)
    local f = byUnit[unit]
    if f and not f.blizz then veil(f, C_NamePlate.GetNamePlateForUnit(unit)) end
end

-- Gives a plate back to Blizzard.
local function release(unit)
    local f = byUnit[unit]
    if not f then return end
    byUnit[unit] = nil
    if f.blizz then
        veiled[f.blizz] = nil
        pcall(f.blizz.SetAlpha, f.blizz, 1)
        local glow = f.blizz.selectionHighlight
        if type(glow) == "table" and glowAlpha[glow] then pcall(glow.SetAlpha, glow, glowAlpha[glow]) end
    end
    f.blizz = nil
    pool:Release(f)
end
M.Drop = release

-- Plates BoroUI leaves alone: the player's own, and plates that only carry Blizzard's widgets or an object.
local function yes(ask, unit, other)
    if type(ask) ~= "function" then return false end
    local v = ask(unit, other)
    return plain(v) and v == true
end
local function skip(unit)
    return yes(UnitIsUnit, unit, "player") or yes(rawget(_G, "UnitNameplateShowsWidgetsOnly"), unit)
        or yes(rawget(_G, "UnitIsGameObject"), unit)
end

-- Blizzard builds its frame in this function of its own: hooked (run right after it), the frame is there for sure.
local driverHooked = false
local function hookDriver()
    local driver = rawget(_G, "NamePlateDriverFrame")
    if driverHooked or type(driver) ~= "table" or not driver.OnNamePlateAdded then return end
    driverHooked = true
    hooksecurefunc(driver, "OnNamePlateAdded", function(_, unit)
        if type(unit) == "string" and byUnit[unit] then M.Veil(unit) end
    end)
end

local function attach(unit)
    hookDriver()
    release(unit)
    -- A "forbidden" plate (friendly units in instances) is not handed to addons: nil, it stays Blizzard's.
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or skip(unit) then return end
    local f = pool:Acquire()
    byUnit[unit] = f
    f.unit = unit
    f:SetParent(plate)
    f:SetPoint("CENTER", plate, "CENTER", 0, cfg().offsetY)
    if f.stamp ~= stamp then
        M.Layout(f)
        f.stamp = stamp
    end
    M.Listen(f, unit)
    M.Update(f)
    f:Show()
    if not veil(f, plate) then ns.Scheduler:After(0, M.Veil, unit) end
end

-- An error in one plate must not reach the game: the plate goes back to Blizzard.
local function added(_, _, unit)
    if not ns.Debug.Guard("Nameplates", attach, unit) then pcall(release, unit) end
end
local function removed(_, _, unit) ns.Debug.Guard("Nameplates", release, unit) end
M.Added, M.Removed = added, removed  -- tests

-- One pass over all plates for events that come in bursts (target, focus, raid markers, the player's role).
local waiting = false
local function sweep()
    waiting = false
    M.ForgetRole()
    for unit, f in pairs(byUnit) do
        if not ns.Debug.Guard("Nameplates", M.Glance, f) then pcall(release, unit) end
    end
end
local function soon()
    if waiting then return end
    waiting = true
    ns.Scheduler:After(0, sweep)
end
M.Sweep = sweep  -- tests

function M.ActiveCount() return pool and pool:ActiveCount() or 0 end
function M.FreeCount() return pool and pool.nFree or 0 end

-- Reads the settings again: switches the part on or off and draws every plate anew.
function M:Apply()
    ns.Events:UnregisterAll(M)
    for unit in pairs(byUnit) do release(unit) end
    if not M.Active() then return end
    pool = pool or ns.Pool:New(function() return M.New(UIParent) end, reset)
    stamp = stamp + 1
    ns.Events:Register("NAME_PLATE_UNIT_ADDED", M, added)
    ns.Events:Register("NAME_PLATE_UNIT_REMOVED", M, removed)
    M.ForgetRole()
    for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "RAID_TARGET_UPDATE", "PLAYER_REGEN_ENABLED",
        "PLAYER_REGEN_DISABLED", "PLAYER_ROLES_ASSIGNED", "GROUP_ROSTER_UPDATE", "PLAYER_TALENT_UPDATE" }) do
        ns.Events:Register(event, M, soon)
    end
    for i = 1, M.MAX do
        local unit = "nameplate" .. i
        if UnitExists(unit) then added(nil, nil, unit) end
    end
end

ns.Events:Register("PLAYER_LOGIN", M, function() ns.Debug.Guard("Nameplates", M.Apply, M) end)
