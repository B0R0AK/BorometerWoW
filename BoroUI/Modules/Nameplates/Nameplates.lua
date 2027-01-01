local _, ns = ...

-- Nameplates: the small frames the game puts over units in the world. BoroUI lays a frame of its own on
-- each plate and makes Blizzard's invisible; the click area stays Blizzard's. Off until switched on.
-- In a fight most values of a unit are "secret values" (hidden from addons): they go to widgets unread.
-- Frame.lua builds a plate, Designs.lua lays out the four designs, Unit.lua fills it, Cast.lua is its cast
-- bar (Kick.lua: is the player's interrupt ready), Highlight.lua marks target, pointer and focus, Signs.lua holds the
-- small signs and numbers, Quest.lua reads how far a quest is, Combo.lua the combo points,
-- Extras.lua follows the pointer, Auras.lua binds the aura groups, AuraLook.lua styles their icons,
-- Risky.lua has the parts that are still in test.
local M = {}
ns.Nameplates = M
local plain = ns.IsPlain

-- "blizzard": Blizzard's own plates. Block and Leiste are the look "BoroUI", Klinge and Plakat "BoroStyle".
M.DESIGNS = { { "blizzard", "Standard" }, { "boro", "Block" }, { "bar", "Leiste" }, { "blade", "Klinge" }, { "slant", "Plakat" } }
M.OWN = { "boro", "bar", "blade", "slant" }  -- the designs BoroUI draws, each with its own settings
M.LAYOUT = 4  -- grows when the designs put their parts at new places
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
-- A group of auras (Auras.lua): size and number of its icons, which auras (filter), where it grows
-- (right | left | center), the gap between icons, rows, time left, stacks, the sweep, its form and order,
-- how the time is written (fine | game), a rim by the aura's kind, and the player's own spell lists
-- { { spell = id }, ... }: `only` these, and these never (`without`).
local function auras(size, max, more)
    local p = part(size, { max = max, grow = "right", gap = 3, rows = 1, time = true, timeSize = 0, count = true,
        swipe = false, form = "design", sort = "time", timeFormat = "fine", rim = false, only = {}, without = {} })
    for k, v in pairs(more or {}) do p[k] = v end
    return p
end
-- One design: the size of its health bar, the sizes of its parts { name, level, kind, percent, cast,
-- cast's height }, the form of the arrows beside a marked plate, and height and width of a combo point.
local function design(width, height, s, arrow, pip)
    return { width = width, height = height, parts = {
        health = part(0), name = part(s[1]), level = part(s[2]), kind = part(s[3]), percent = part(s[4]),
        mark = part(16), cast = part(s[5], { height = s[6], icon = true, shield = true, target = true }),
        execute = part(0, { show = false, at = 20 }),  -- a line in the health bar at this percent
        quest = part(13, { style = "atlas" }),  -- atlas: the game's picture | text: a plain "!"
        focus = part(7), absorb = part(0),
        auras = auras(22, 4, { filter = "mine", rim = true }),  -- debuffs on the unit; also needs the switch `auras`
        buffs = auras(18, 3, { show = false, filter = "important", grow = "left", rim = true }),  -- the unit's own buffs
        cc = auras(28, 2, { show = false, grow = "center" }),  -- crowd control on the unit, from anybody
        defensive = auras(20, 2, { show = false, grow = "left" }),  -- the unit's big defensives
        arrows = part(10, { form = arrow, gap = 6 }),  -- beside the bar; which plates get them: `highlight`
        loot = part(14),  -- the game's sign on the unit the player would interact with (a bag on loot)
        threatValue = part(9, { show = false }), threatPercent = part(9, { show = false }),
        combo = part(pip[1], { width = pip[2], gap = 3 }),  -- the player's combo points, on the target's plate only
        questText = part(9, { show = false }),  -- how far the player's quest is with this unit ("3/8")
    } }
end

ns.Config:Register("nameplates", {
    enabled = false,
    design = "boro",       -- blizzard: Blizzard's own plates, BoroUI draws nothing
    scale = 1, offsetY = 0,
    maxWidth = 220,        -- a plate grows with a long name up to this width
    scaleBoss = 1, scaleMinor = 1,
    target = true, targetScale = 1.15, focus = true, dim = 0.6,
    friendlyName = true, neutralName = true,
    threat = true, threatStyle = "edge", threatRole = "auto", threatSafe = true,
    healthText = "percent",  -- percent | value | both
    classColor = true, mouseover = true,
    texture = "glas",            -- the bars' picture: a key of Look:BarChoices
    textEdge = "outlineshadow",  -- how texts stand off the world: a key of Look.OUTLINE_LIST
    animate = true,              -- health glides, a new plate fades in
    -- What marks a plate, per state: a gold (target) or light edge or line, a soft light behind the
    -- bar, a lighter name or a gold number, arrows beside the bar. The switches above turn a state off.
    highlight = {
        target = { edge = true, edgeSize = 1, glow = false, glowAlpha = 0.5, text = true, arrows = true },
        mouse = { edge = true, edgeSize = 1, glow = false, glowAlpha = 0.45, text = true, arrows = false },
        focus = { edge = true, edgeSize = 1, glow = false, glowAlpha = 0.4, text = false, arrows = false },
    },
    -- The name of a unit that shows no bar. font: body | caps | display; color: class | reaction | white.
    friendly = { font = "body", size = 12, color = "class", edge = "outlineshadow", y = 0, guild = false, title = true },
    auras = true,  -- the player's debuffs on the plate (the other aura groups: their part's `show`)
    -- The cast bar: seconds an interrupted cast stays (0: not at all), a quieter colour while the player's own
    -- interrupt is not ready, the spell's target in its class colour, a mark on a cast aimed at the player.
    castHold = 1, castKick = true, castAimClass = true, castAimMe = true,
    -- Still in test, off at first: a click area of BoroUI's own, and two of Blizzard's extras made
    -- visible again: its widgets and its own soft target icon.
    hitArea = false, widgets = false, softIcon = false,
    boro = design(120, 13, { 11, 11, 8, 11, 9, 11 }, "triangle", { 6, 10 }),
    bar = design(110, 10, { 11, 10, 8, 13, 9, 8 }, "triangle", { 5, 10 }),
    blade = design(120, 7, { 12, 9, 9, 24, 9, 8 }, "chevron", { 5, 16 }),
    slant = design(130, 6, { 12, 8, 8, 24, 9, 8 }, "chevron", { 5, 16 }),
})

-- The rim by the aura's kind was off for debuffs at first: on once, as on the unit frames.
local function rimOnce(o)
    if o.rimMark == 1 then return end
    o.rimMark = 1
    for _, key in ipairs(M.OWN) do
        local p = type(o[key]) == "table" and type(o[key].parts) == "table" and o[key].parts
        if p and type(p.auras) == "table" then p.auras.rim = true end
    end
end

local function cfg() return ns.Config:Get("nameplates") end
M.Config = cfg
-- Settings stored before the designs were drawn anew (no `layout`, or an older one): sizes and places of
-- the parts go back to the design's own, once. What is switched on or off stays.
function M.Migrate()
    local o = cfg()
    -- The soft light behind a marked plate is off since the bars have a case; "Plakat" was a 4 px line.
    if o.caseMark ~= 1 then
        o.caseMark = 1
        local h = o.highlight
        for _, key in ipairs({ "target", "mouse" }) do
            if type(h) == "table" and type(h[key]) == "table" then h[key].glow = false end
        end
        if type(o.slant) == "table" and o.slant.height == 4 then o.slant.height = 6 end
    end
    -- The cast bar of the slanted designs was a 3 px line, hard to see: a real bar once, unless changed.
    if o.castMark ~= 1 then
        o.castMark = 1
        for _, key in ipairs({ "blade", "slant" }) do
            local p = type(o[key]) == "table" and type(o[key].parts) == "table" and o[key].parts.cast
            if type(p) == "table" and p.height == 3 then p.height = 8 end
        end
    end
    rimOnce(o)
    if o.layout == M.LAYOUT then return end
    local std = ns.Config:Defaults("nameplates")
    for _, key in ipairs(M.OWN) do
        local old, new = o[key], ns.Copy(std[key])
        for name, p in pairs(new.parts) do
            local was = type(old) == "table" and type(old.parts) == "table" and old.parts[name]
            if type(was) == "table" then
                if was.show ~= nil then p.show = was.show end
                -- The old BoroStyle had no cast icon by default: there "off" was no choice of the player.
                if name == "cast" and key ~= "slant" and was.icon ~= nil then p.icon = was.icon end
            end
        end
        o[key] = new
    end
    o.layout = M.LAYOUT
end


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
    f.unit, f.plate, f.questOn = nil, nil, nil
    f.fade:Stop()
    M.ComboDrop(f)
    M.CastHide(f)
    M.HoverDrop(f)
    M.AurasDrop(f)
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
    M.WidgetsShow(theirs)
    M.HitTake(f, plate)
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
    M.HitGive(f.plate)
    if f.blizz then
        veiled[f.blizz] = nil
        M.WidgetsBack(f.blizz)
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
    f.unit, f.plate = unit, plate
    f:SetParent(plate)
    if f.stamp ~= stamp then
        M.Layout(f)
        f.stamp = stamp
    end
    f:SetPoint("CENTER", plate, "CENTER", f.at.shiftX, cfg().offsetY)
    M.Listen(f, unit)
    M.Update(f)
    f:Show()
    M.FadeIn(f)
    M.AurasBind(f, unit)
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
local function sweepNow() sweep() end  -- /boro perf times `sweep` by swapping it
local function soon()
    if waiting then return end
    waiting = true
    ns.Scheduler:After(0, sweepNow)
end
function M.Sweep() sweep() end  -- tests

function M.ActiveCount() return pool and pool:ActiveCount() or 0 end
function M.FreeCount() return pool and pool.nFree or 0 end

-- Reads the settings again: switches the part on or off and draws every plate anew.
local frames = {}  -- every frame ever built, for /boro perf
function M:Apply()
    ns.Events:UnregisterAll(M)
    M.MouseoverStop()
    for unit in pairs(byUnit) do release(unit) end
    M.Migrate()
    M.QuestWatch()  -- before the way out: it also stops listening
    if not M.Active() then return end
    pool = pool or ns.Pool:New(function()
        local f = M.New(UIParent)
        frames[#frames + 1] = f
        return f
    end, reset)
    stamp = stamp + 1
    ns.Events:Register("NAME_PLATE_UNIT_ADDED", M, added)
    ns.Events:Register("NAME_PLATE_UNIT_REMOVED", M, removed)
    M.ForgetRole()
    for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "RAID_TARGET_UPDATE", "PLAYER_REGEN_ENABLED",
        "PLAYER_REGEN_DISABLED", "PLAYER_ROLES_ASSIGNED", "GROUP_ROSTER_UPDATE", "PLAYER_TALENT_UPDATE", "QUEST_LOG_UPDATE",
        "PLAYER_SOFT_ENEMY_CHANGED", "PLAYER_SOFT_FRIEND_CHANGED", "PLAYER_SOFT_INTERACT_CHANGED" }) do
        ns.Events:Register(event, M, soon)
    end
    if cfg().mouseover then ns.Events:Register("UPDATE_MOUSEOVER_UNIT", M, M.Mouseover) end
    M.AurasWatch()
    M.CastWatch()
    for i = 1, M.MAX do
        local unit = "nameplate" .. i
        if UnitExists(unit) then added(nil, nil, unit) end
    end
end

-- /boro perf: the plates are an area of their own (events of the world, events per unit, the sweep).
ns.Perf.Tag(M, "Nameplates")
ns.Perf:Site("Nameplates", "Plaketten-Durchlauf", function() return sweep end, function(fn) sweep = fn end)
ns.Perf:Scripts("Nameplates", "OnEvent", function(visit) for _, f in ipairs(frames) do visit(f) end end)

ns.Events:Register("PLAYER_LOGIN", M, function() ns.Debug.Guard("Nameplates", M.Apply, M) end)
