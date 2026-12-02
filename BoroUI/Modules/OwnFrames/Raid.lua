local _, ns = ...

-- BoroUI's own raid frames (wishes 02.12.2026: "Raidframes natürlich auch mit Designer", a block
-- per raid group, layouts per raid size). Own work; Blizzard's SecureGroupHeaders.lua was read.
--   headers  one SecureGroupHeaderTemplate per raid group (1-8, groupFilter = the group). Blizzard's
--            secure code makes the children, gives each its unit attribute and shows, hides and
--            places them - also in combat, when players join, leave or change groups.
--   members  the children (SecureUnitButtonTemplate) get the same building blocks as the party
--            rows (OwnFrames' M.Adopt). All five of every group are made at login, out of combat
--            (startingIndex trick), so nothing has to be built in a fight. The unit of a member
--            changes with the roster: OnAttributeChanged moves its unit events and updates it.
--   tiers    layouts per raid size (default up to 20, 30, 40 players; up to seven, limits free).
--            Each tier has its own frames[<id>] setting (size, design, texts, elements, the
--            arrangement of the groups) and its own place. The tier follows GetNumGroupMembers().
-- Combat: header attributes, sizes, places and the tier change only out of combat
-- (ns.Combat:Defer). A member whose unit changes in combat updates its bars and texts at once
-- (plain widget calls); its aura containers and private aura anchors are bound to the unit out of
-- combat only, as everywhere in BoroUI, so they are hidden until the fight ends instead of
-- showing another player's auras (open check in docs/RECHERCHE.md).
-- Layout and preview: RaidLayout.lua. Settings card: RaidOptions.lua.
local OF = ns.OwnFramesModule
local R = {}
OF.Raid = R

local GROUPS, PER_GROUP, MAX_TIERS = 8, 5, 7
R.GROUPS, R.PER_GROUP, R.MAX_TIERS = GROUPS, PER_GROUP, MAX_TIERS

local function all() return ns.Config:Get("ownframes") end
local function cfg() return all().raid end
R.Config = cfg

local copy = ns.Copy
R.Copy = copy

-- Tiers ---------------------------------------------------------------------------------------
local DEFAULT_TIERS = { { "raid20", 20, 92, 44 }, { "raid30", 30, 80, 38 }, { "raid40", 40, 72, 32 } }
local function byMax(a, b) return a.max < b.max end

-- The list of tiers, ordered by their upper limit; made on first use with the three defaults
-- (their tiles get smaller as the raid grows).
function R.Tiers()
    local c = cfg()
    if type(c.tiers) ~= "table" or #c.tiers == 0 then
        c.tiers = {}
        for i, d in ipairs(DEFAULT_TIERS) do
            c.tiers[i] = { id = d[1], max = d[2] }
            if all().frames[d[1]] == nil then
                local o = OF.FrameConfig(d[1])
                o.width, o.health = d[3], d[4]
            end
        end
    end
    return c.tiers
end

function R.Tier(id)
    for i, t in ipairs(R.Tiers()) do if t.id == id then return t, i end end
end
function R.IsTier(id) return type(id) == "string" and R.Tier(id) ~= nil end

-- The tier for a raid of n players: the first whose limit holds them, else the largest.
function R.TierFor(n)
    local tiers = R.Tiers()
    for _, t in ipairs(tiers) do if n <= t.max then return t end end
    return tiers[#tiers]
end

-- "Raid 21–30": from the tier below to its own limit.
function R.Label(id)
    local t, i = R.Tier(id)
    if not t then return "Raid" end
    local tiers = R.Tiers()
    local lo = i > 1 and (tiers[i - 1].max + 1) or 1
    return ("Raid %d\226\128\147%d"):format(math.min(lo, t.max), t.max)
end

function R.Choices()
    local out = {}
    for i, t in ipairs(R.Tiers()) do out[i] = { t.id, R.Label(t.id) } end
    return out
end

local function relabel()
    if not ns.Mover.SetLabel then return end
    for _, t in ipairs(R.Tiers()) do ns.Mover:SetLabel("Unit_" .. t.id, R.Label(t.id)) end
end

-- A new upper limit (1-40); two tiers never share one. The list stays ordered.
function R.SetMax(id, max)
    local t = R.Tier(id)
    max = math.max(1, math.min(GROUPS * PER_GROUP, math.floor(tonumber(max) or 0)))
    if not t then return false end
    for _, other in ipairs(R.Tiers()) do if other ~= t and other.max == max then return false end end
    t.max = max
    table.sort(R.Tiers(), byMax)
    relabel()
    R.Check()
    return true
end

-- A new tier (up to seven), empty or as a copy of another one. Its limit is the first free step
-- of five; returns its id.
function R.AddTier(copyFrom)
    local tiers = R.Tiers()
    if #tiers >= MAX_TIERS then return nil end
    local used, ids = {}, {}
    for _, t in ipairs(tiers) do used[t.max], ids[t.id] = true, true end
    local max
    for _, m in ipairs({ 10, 15, 25, 35, 20, 30, 40, 5 }) do if not used[m] then max = m break end end
    if not max then return nil end
    local frames = all().frames
    local id = "raid" .. max
    while ids[id] or frames[id] ~= nil do id = id .. "b" end
    if copyFrom and R.IsTier(copyFrom) then
        frames[id] = copy(OF.FrameConfig(copyFrom))
    else
        local o = OF.FrameConfig(id)
        o.width, o.health = 84, 40
    end
    tiers[#tiers + 1] = { id = id, max = max }
    table.sort(tiers, byMax)
    if R.IsActive() then R.EnsureAnchor(id) end
    relabel()
    R.Check()
    return id
end

-- Takes a tier off the list (one always stays). Its setting is kept in the profile.
function R.RemoveTier(id)
    local tiers = R.Tiers()
    local _, i = R.Tier(id)
    if not i or #tiers <= 1 then return false end
    table.remove(tiers, i)
    if R.forced == id then R.forced = nil end
    relabel()
    R.Check()
    if R.IsActive() then ns.Combat:Defer(R.UpdateMovers) end
    return true
end

-- The whole layout of one tier onto another: size, design, texts, elements, arrangement. The
-- target's table stays the same one (frames hold on to it).
function R.CopyTier(from, to)
    if from == to or not (R.IsTier(from) and R.IsTier(to)) then return false end
    R.SetState(to, OF.FrameConfig(from))
    return true
end
-- A tier's setting as a copy, and back (the designer's undo).
function R.State(id) return copy(OF.FrameConfig(id)) end
function R.SetState(id, state)
    local o = OF.FrameConfig(id)
    wipe(o)
    for k, v in pairs(state) do o[k] = copy(v) end
end

-- Members -------------------------------------------------------------------------------------
local headers = {}        -- raid group -> header
local members = 0
local dirty, rebindQueued = {}, false
R._headers = headers      -- tests

function R.IsActive() return next(headers) ~= nil end
-- BoroUI's raid frames instead of the party frames (the party frames hide then).
function R.TakesParty() return (cfg().enabled and cfg().inParty) and true or false end

local EMPTY = {}
-- Every aura holder of a member (each has .unit, the unit its container is bound to).
local function eachHolder(f, fn)
    local DG = OF.DispelGlow
    if DG and DG._holders[f.key] then fn(DG._holders[f.key], f) end
    if f.buffTint then fn(f.buffTint, f) end
    for _, h in pairs(f.buffbars or EMPTY) do fn(h, f) end
    for _, h in pairs(f.auraEls or EMPTY) do fn(h, f) end
    if f.privateAuras then fn(f.privateAuras, f) end
end
local function hideStale(h, f) if h.unit ~= f.unit then h:SetAlpha(0) end end
local function showAgain(h) h:SetAlpha(1) end

-- A member without a unit: its aura containers are released (AuraElements.lua, DispelGlow.lua).
local function release(f)
    OF.UpdateAuraElements(f)
    if OF.DispelGlow then OF.DispelGlow.Refresh(f) end
end

local function rebind()
    rebindQueued = false
    for f in pairs(dirty) do
        dirty[f] = nil
        OF.UpdateAll(f)
        -- Without a unit the full update ends early: the aura containers are released here.
        if f.unit == "none" then release(f) end
        eachHolder(f, showAgain)
    end
end

-- The header gave the member another unit (or none). Runs in combat too: only plain widget
-- calls on the member's own regions; nothing protected.
local function setUnit(f, unit)
    local u = unit or "none"
    if f.unit == u then return end
    f.unit = u
    OF.WatchUnit(f, unit)
    if not unit then
        -- The member is out of use: its aura containers are released (AuraElements.lua), after
        -- the fight when in one.
        if InCombatLockdown() then
            dirty[f] = true
            if not rebindQueued then
                rebindQueued = true
                ns.Combat:Defer(rebind)
            end
        else
            release(f)
        end
        return
    end
    if InCombatLockdown() then
        eachHolder(f, hideStale)
        dirty[f] = true
        if not rebindQueued then
            rebindQueued = true
            ns.Combat:Defer(rebind)
        end
    end
    OF.UpdateAll(f)
end

local function onAttribute(self, name, value)
    if name == "unit" then ns.Debug.Guard("Raid", setUnit, self, value) end
end

-- One child of a header becomes a BoroUI unit frame. Out of combat (the members are made at
-- login); a child the header had to make in a fight waits for its end.
local function adopt(child)
    if child.boroKey then return end
    members = members + 1
    local key = "raidm" .. members
    child.boroKey = key
    local w, h = R.TileSize()
    child:SetSize(w, h)
    child:SetAttribute("*type1", "target")
    child:SetAttribute("*type2", "togglemenu")
    child:RegisterForClicks("AnyUp")
    local unit = child:GetAttribute("unit")
    OF.Adopt(child, { key = key, unit = unit or "none", label = "Raid", group = "raid", index = members })
    if OF.DispelGlow then OF.DispelGlow.Attach(child) end
    child:HookScript("OnAttributeChanged", onAttribute)
    if unit then
        OF.WatchUnit(child, unit)
        OF.UpdateAll(child)
    end
end

-- Adopts every child the headers have made so far.
function R.Scan()
    if InCombatLockdown() then
        ns.Combat:Defer(R.Scan)
        return
    end
    for g = 1, GROUPS do
        local h = headers[g]
        for i = 1, PER_GROUP do
            local child = h and (h[i] or h:GetAttribute("child" .. i))
            if child then ns.Debug.Guard("Raid", adopt, child) end
        end
    end
end

-- The members of a header, in the header's order (also unadopted ones).
function R.Children(g)
    local h, out = headers[g], {}
    for i = 1, PER_GROUP do
        local child = h and (h[i] or h:GetAttribute("child" .. i))
        if child then out[#out + 1] = child end
    end
    return out
end
function R.Header(g) return headers[g] end

local function makeHeader(g)
    local h = CreateFrame("Frame", "BorometerRaidGroup" .. g, UIParent, "SecureGroupHeaderTemplate")
    h:Hide()
    h.group = g
    -- Called from the header's initialConfigFunction when it had to make a child itself.
    h.BoroChild = function() R.Scan() end
    h:SetAttribute("template", "SecureUnitButtonTemplate")
    h:SetAttribute("templateType", "Button")
    h:SetAttribute("groupFilter", tostring(g))
    h:SetAttribute("showRaid", true)
    h:SetAttribute("showPlayer", true)
    h:SetAttribute("unitsPerColumn", PER_GROUP)
    h:SetAttribute("maxColumns", 1)
    return h
end

-- Tier in use -----------------------------------------------------------------------------------
local active, switchQueued

-- The tier that should be in use: the one being previewed, else by the number of players.
local function wanted()
    if R.forced and R.IsPreview() and R.IsTier(R.forced) then return R.forced end
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    return R.TierFor(ns.IsPlain(n) and n or 0).id
end
function R.Active() return active end

local function switch()
    switchQueued = false
    local id = wanted()
    if id == active then return end
    active = id
    OF.SetRaidTier(id)
    -- Sizes, attributes and places of the new tier, then the layout of the raid members (out of
    -- combat); the other frames have nothing to do with the tier.
    OF:Apply(id)
end

-- Roster changed (or a tier's limit): another tier takes over, after combat when in one.
-- Returns true when a change is on its way (or done).
function R.Check()
    if not R.IsActive() or wanted() == active then return false end
    if not switchQueued then
        switchQueued = true
        ns.Combat:Defer(switch)
    end
    return true
end

-- Built with the unit frames (OwnFrames:OnEnable, out of combat).
function R.Enable()
    if R.IsActive() or not cfg().enabled then return end
    R.Tiers()
    active = wanted()
    OF.SetRaidTier(active)
    for g = 1, GROUPS do headers[g] = makeHeader(g) end
    R.Layout()
    ns.Events:Register("GROUP_ROSTER_UPDATE", R, R.Check)
    ns.Events:Register("PLAYER_ENTERING_WORLD", R, R.Check)
end

-- Blizzard's raid frames off while BoroUI shows its own: the container goes under OwnFrames'
-- hidden parent, without events, invisible and without mouse (the same way as Blizzard's party
-- frames). The manager (CompactRaidFrameManager) is not touched: the raid control keeps working.
-- With "in der Gruppe" also Blizzard's raid-style party frame.
local off, hiddenParent, makeInvisible = {}, nil, nil
local function hideOne(f)
    if not ns.Skin.IsWidget(f) or off[f] then return end
    off[f] = true
    f:UnregisterAllEvents()
    f:SetParent(hiddenParent)
    makeInvisible(f)
end
local function hideBlizzard()
    hideOne(CompactRaidFrameContainer)
    if R.TakesParty() then hideOne(CompactPartyFrame) end
    -- Their groups and members too (BlizzardOff.lua).
    if OF.BlizzardOff then OF.BlizzardOff.Sweep() end
end
function R.HideBlizzard(hidden, invisible)
    if not R.IsActive() then return end
    hiddenParent, makeInvisible = hidden, invisible
    ns.Combat:Defer(hideBlizzard)
    ns.Events:Register("ADDON_LOADED", off, function(_, _, addon)
        if addon == "Blizzard_CompactRaidFrames" then ns.Combat:Defer(hideBlizzard) end
    end)
end
R._hidden = off  -- tests

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf.Tag(R, "Raid")
ns.Perf.Tag(off, "Raid")
