local _, ns = ...

-- BoroUI's raid frames: one SecureGroupHeaderTemplate per raid group; its children become
-- unit frames (all made at login, out of combat). Tiers = layouts per raid size.
-- Header attributes, sizes, places and the tier change out of combat only (ns.Combat:Defer).
-- A unit change in combat updates bars and texts; aura containers wait for the fight's end.
-- Layout and preview: RaidLayout.lua. Settings: RaidOptions.lua.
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

-- The tiers, ordered by upper limit; made on first use.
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

-- The tier for n players: the first whose limit holds them, else the largest.
function R.TierFor(n)
    local tiers = R.Tiers()
    for _, t in ipairs(tiers) do if n <= t.max then return t end end
    return tiers[#tiers]
end

-- The player counts of a tier: "21–30".
function R.Range(id)
    local t, i = R.Tier(id)
    if not t then return "" end
    local lo = i > 1 and (R.Tiers()[i - 1].max + 1) or 1
    return ("%d\226\128\147%d"):format(math.min(lo, t.max), t.max)
end
-- Label like "Raid 21–30".
function R.Label(id) return R.Tier(id) and "Raid " .. R.Range(id) or "Raid" end
function R.Choices()
    local out = {}
    for i, t in ipairs(R.Tiers()) do out[i] = { t.id, R.Label(t.id) } end
    return out
end

local function relabel()
    if not ns.Mover.SetLabel then return end
    for _, t in ipairs(R.Tiers()) do ns.Mover:SetLabel("Unit_" .. t.id, R.Label(t.id)) end
end

-- Sets a tier's upper limit (1-40); no two tiers share one.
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

-- Adds a tier (up to seven), empty or as a copy; returns its id.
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

-- Removes a tier (one always stays); its setting stays in the profile.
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

-- Copies a tier's whole layout onto another; the target keeps its table.
function R.CopyTier(from, to)
    if from == to or not (R.IsTier(from) and R.IsTier(to)) then return false end
    R.SetState(to, OF.FrameConfig(from))
    return true
end
-- A tier's setting as a copy, and back (undo).
function R.State(id) return copy(OF.FrameConfig(id)) end
function R.SetState(id, state)
    local o = OF.FrameConfig(id)
    wipe(o)
    for k, v in pairs(state) do o[k] = copy(v) end
end

-- Members -------------------------------------------------------------------------------------
local headers = {}  -- raid group -> header
local members = 0
local dirty, rebindQueued = {}, false
R._headers = headers      -- tests

function R.IsActive() return next(headers) ~= nil end
-- Do the raid frames stand in for the party frames?
function R.TakesParty() return (cfg().enabled and cfg().inParty) and true or false end

local EMPTY = {}
-- Every aura holder of a member.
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

-- Releases the aura containers of a member without a unit.
local function release(f)
    OF.UpdateAuraElements(f)
    if OF.DispelGlow then OF.DispelGlow.Refresh(f) end
end

local function rebind()
    rebindQueued = false
    for f in pairs(dirty) do
        dirty[f] = nil
        OF.UpdateAll(f)
        -- Without a unit the full update ends early.
        if f.unit == "none" then release(f) end
        eachHolder(f, showAgain)
    end
end

-- The header gave the member another unit. Runs in combat too: plain widget calls only.
local function setUnit(f, unit)
    local u = unit or "none"
    if f.unit == u then return end
    f.unit = u
    OF.WatchUnit(f, unit)
    if not unit then
        -- Out of use: release the aura containers, after the fight when in one.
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

R.SetUnit = setUnit  -- sample tiles (RaidLayout.lua)

local function onAttribute(self, name, value)
    if name == "unit" then ns.Debug.Guard("Raid", setUnit, self, value) end
end

-- A header's child becomes a BoroUI unit frame. Out of combat; else it waits.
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
    OF.ClickCast(child)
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

-- The members of a header, in its order.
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
    -- Called from initialConfigFunction when the header made a child itself.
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

-- The tier for the group of now (no raid: the first).
function R.RosterTier()
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    return R.TierFor(ns.IsPlain(n) and n or 0).id
end
-- The tier that should be in use: the previewed one, else by player count.
local function wanted()
    if R.forced and R.IsPreview() and R.IsTier(R.forced) then return R.forced end
    return R.RosterTier()
end
function R.Active() return active end

local function switch()
    switchQueued = false
    local id = wanted()
    if id == active then return end
    active = id
    OF.SetRaidTier(id)
    -- Sizes, attributes and places of the new tier (out of combat).
    OF:Apply(id)
    if ns.Mover:IsUnlocked() then ns.Mover.RefreshHandles() end  -- the move mode shows the tier of the group
end

-- Roster or limit changed: another tier takes over, after combat. True when a change is on its way.
function R.Check()
    if not R.IsActive() then return false end
    -- Joined or left a raid during the move mode: real tiles or samples.
    if R.SyncPreview() then ns.Combat:Defer(R.Layout) end
    -- Joined a group: the tiles are built now (after the fight when in one; until then the header
    -- makes the ones it needs itself).
    if R.Needed() and R.Unfilled() then ns.Combat:Defer(R.Layout, true) end
    if wanted() == active then return false end
    if not switchQueued then
        switchQueued = true
        ns.Combat:Defer(switch)
    end
    return true
end

-- Built with the unit frames (out of combat).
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

-- Blizzard's raid frames off: container under the hidden parent, no events, no mouse.
-- CompactRaidFrameManager is not touched.
local off, hiddenParent, makeInvisible = {}, nil, nil
local function hideOne(f)
    if not ns.Skin.IsWidget(f) or off[f] then return end
    off[f] = true
    ns.QuietEvents(f)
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

-- /boro perf site.
ns.Perf.Tag(R, "Raid")
ns.Perf.Tag(off, "Raid")
