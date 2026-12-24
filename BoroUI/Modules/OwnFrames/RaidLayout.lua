local _, ns = ...
local L = ns.L

-- Layout of the raid frames: header block of the tier in use, header attributes, movers,
-- preview. Changes protected frames: out of combat only (ns.Combat:Defer).
--   orient "columns" | "rows", perLine, gap, groupGap, sort (index, role, name)
local OF = ns.OwnFramesModule
local R = OF.Raid
local GROUPS, PER = R.GROUPS, R.PER_GROUP
local cfg = R.Config

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- Size of one tile of a tier.
function R.TileSize(id)
    local key = id or R.Active() or OF.RaidTier()
    local g = OF.Geometry(key, OF.FrameConfig(key))
    return g.w, g.h
end

-- Geometry of a tier's block: tile, group and block sizes, place of every shown group.
-- bw, bh: the groups the tier's players fill (handle and anchor). aw, ah: every shown group.
function R.Block(id)
    local o = OF.FrameConfig(id)
    local w, h = R.TileSize(id)
    local gap, gg = o.gap or 3, o.groupGap or 8
    local rows = o.orient == "rows"
    local gw = rows and (PER * w + (PER - 1) * gap) or w
    local gh = rows and h or (PER * h + (PER - 1) * gap)
    local per = clamp(math.floor(o.perLine or GROUPS), 1, GROUPS)
    local shown, pos = {}, {}
    for g = 1, GROUPS do if cfg().groups[g] ~= false then shown[#shown + 1] = g end end
    for i, g in ipairs(shown) do
        local along, across = (i - 1) % per, math.floor((i - 1) / per)
        if rows then
            pos[g] = { across * (gw + gg), -along * (gh + gg) }
        else
            pos[g] = { along * (gw + gg), -across * (gh + gg) }
        end
    end
    local function extent(n)
        local a, b = math.max(1, math.min(n, per)), math.max(1, math.ceil(n / per))
        local cols, lines = rows and b or a, rows and a or b
        return cols * (gw + gg) - gg, lines * (gh + gg) - gg
    end
    local t = R.Tier(id)
    local used = math.min(#shown, math.ceil((t and t.max or GROUPS * PER) / PER))
    local bw, bh = extent(used)
    local aw, ah = extent(#shown)
    return { id = id, w = w, h = h, gap = gap, rows = rows, gw = gw, gh = gh, pos = pos, shown = shown, used = used,
        bw = bw, bh = bh, aw = aw, ah = ah, scale = clamp(o.scale or 1, 0.5, 2), sort = o.sort }
end

-- One anchor per tier ("Unit_<tier>") and one for all ("Unit_raid").
local anchors = {}
function R.EnsureAnchor(id)
    local a = anchors[id]
    if a then return a end
    a = CreateFrame("Frame", "BorometerUnitGroup_" .. id, UIParent)
    a:SetSize(200, 100)
    anchors[id] = a
    ns.Mover:Register(a, "Unit_" .. id, { "TOPLEFT", "TOPLEFT", 40, -220 }, id == "raid" and "Raid" or R.Label(id))
    return a
end
function R.Anchor() return anchors[cfg().samePlace and "raid" or R.Active()] end

-- The anchor is as large as the tier's own block. Its saved place is that of the area of all
-- shown groups (Mover:SetArea), so the groups hang where they always did.
local function sizeAnchor(a, id, b)
    a.areas = a.areas or {}
    local old = a.areas[b.id]
    a.areas[b.id] = { b.aw, b.ah }
    a:SetSize(b.bw, b.bh)
    ns.Mover:SetArea("Unit_" .. id, b.aw, b.ah)
    -- A setting changed the area: the top left corner stays on screen.
    if old and (old[1] ~= b.aw or old[2] ~= b.ah) then
        ns.Mover:Resized("Unit_" .. id, b.aw - old[1], b.ah - old[2], "TOPLEFT")
    end
    -- A new scale keeps the anchor's centre on screen.
    if math.abs((a:GetScale() or 1) - b.scale) > 0.001 then
        if a.scaleSet then ns.Mover:SetScaleKeepingCenter(a, "Unit_" .. id, b.scale) else a:SetScale(b.scale) end
    end
    a.scaleSet = true
end

-- Anchors of all tiers, their sizes, which the move mode shows.
function R.UpdateMovers()
    local same = cfg().samePlace and true or false
    sizeAnchor(R.EnsureAnchor("raid"), "raid", R.Block(R.Active()))
    for _, t in ipairs(R.Tiers()) do sizeAnchor(R.EnsureAnchor(t.id), t.id, R.Block(t.id)) end
    ns.Mover:SetActive("Unit_raid", same)
    for id in pairs(anchors) do
        if id ~= "raid" then ns.Mover:SetActive("Unit_" .. id, not same and R.IsTier(id)) end
    end
    -- Replaced party frames have no handle.
    ns.Mover:SetActive("Unit_party", not R.TakesParty())
end

-- Secure snippet for a child the header makes: size and clicks, then a note to Lua.
local INIT = [[
    self:SetWidth(%d)
    self:SetHeight(%d)
    self:SetAttribute("*type1", "target")
    self:SetAttribute("*type2", "togglemenu")
    self:GetParent():CallMethod("BoroChild")
]]

local function attributes(h, b, init)
    h:SetAttribute("initialConfigFunction", init)
    h:SetAttribute("showParty", cfg().inParty and true or false)
    h:SetAttribute("point", b.rows and "LEFT" or "TOP")
    h:SetAttribute("xOffset", b.rows and b.gap or 0)
    h:SetAttribute("yOffset", b.rows and 0 or -b.gap)
    if b.sort == "role" then
        h:SetAttribute("groupBy", "ASSIGNEDROLE")
        h:SetAttribute("groupingOrder", "TANK,HEALER,DAMAGER,NONE")
        h:SetAttribute("sortMethod", "NAME")
    else
        h:SetAttribute("groupBy", nil)
        h:SetAttribute("sortMethod", b.sort == "name" and "NAME" or "INDEX")
    end
end

-- Preview -------------------------------------------------------------------------------------
-- Sample tiles are frames of BoroUI's own, placed by BoroUI. Blizzard's headers are hidden
-- meanwhile, so nothing they do can move or hide a sample.
local previewOn, menuOn, moveOn = false, false, false
local moveTier  -- the tier whose handle the move mode shows
function R.IsPreview() return previewOn end

-- Does the roster need the real tiles: in a raid, or in a party that uses them.
function R.Needed()
    if type(IsInRaid) == "function" and IsInRaid() then return true end
    return cfg().inParty and type(IsInGroup) == "function" and IsInGroup() and true or false
end

-- Number of sample tiles.
function R.PreviewCount()
    local t = R.Tier(R.Active())
    local n = cfg().previewCount or 0
    return clamp(n > 0 and n or (t and t.max or 20), 1, GROUPS * PER)
end

local samples, holder = {}, nil
R._samples = samples  -- tests
-- The first sample tile while the preview shows.
function R.Sample() return previewOn and samples[1] or nil end

local function newSample(i, w, h)
    local f = CreateFrame("Button", nil, holder)
    f:SetSize(w, h)
    f:EnableMouse(false)
    f.sample = true
    OF.Adopt(f, { key = "raids" .. i, unit = "none", label = "Raid", group = "raid", index = i })
    if OF.DispelGlow then OF.DispelGlow.Attach(f) end
    samples[i] = f
    return f
end

-- Shows as many samples as the preview wants, group by group, and hides the rest.
local function placeSamples(b, anchor)
    local count = previewOn and R.PreviewCount() or 0
    if not holder then
        if count == 0 then return end
        holder = CreateFrame("Frame", nil, anchor)
        holder:SetSize(1, 1)
    end
    holder:SetParent(anchor)
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
    holder:SetAlpha(1)
    holder:SetShown(count > 0)
    for i = 1, math.max(count, #samples) do
        local f = samples[i]
        local p = i <= count and b.pos[b.shown[math.ceil(i / PER)]]
        if p then
            f = f or newSample(i, b.w, b.h)
            local d = (i - 1) % PER
            f:SetSize(b.w, b.h)
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", holder, "TOPLEFT", p[1] + (b.rows and d * (b.w + b.gap) or 0),
                p[2] - (b.rows and 0 or d * (b.h + b.gap)))
            R.SetUnit(f, "player")
            f:Show()
            OF.UpdateAll(f)
            if f.name then f.name:SetText(("%s %d"):format(L("Raid"), i)) end
        elseif f then
            f:Hide()
            R.SetUnit(f, nil)
        end
    end
end

-- The preview follows the menu and the move mode; a real raid goes before the move mode's
-- samples. True when it changed.
function R.SyncPreview()
    local on = menuOn or (moveOn and not R.Needed())
    if on == previewOn then return false end
    previewOn = on
    if on then
        R.forced = moveTier or R.forced
    else
        R.forced = nil
        -- Gone at once, also where hiding has to wait for the end of a fight.
        if holder then holder:SetAlpha(0) end
    end
    return true
end

-- Everything the header arrangement is made of, as one string.
local lastArrangement
local function arrangement(id, b)
    local parts = { id, b.w, b.h, b.gap, tostring(b.rows), b.gw, b.gh, b.bw, b.bh, b.scale, tostring(b.sort),
        tostring(cfg().inParty), tostring(cfg().samePlace), tostring(previewOn), previewOn and R.PreviewCount() or 0 }
    for g = 1, GROUPS do
        local p = b.pos[g]
        parts[#parts + 1] = p and (p[1] .. "," .. p[2]) or "-"
    end
    for _, t in ipairs(R.Tiers()) do
        local tb = R.Block(t.id)
        parts[#parts + 1] = t.id .. ":" .. tb.bw .. "x" .. tb.bh .. "/" .. tb.aw .. "x" .. tb.ah .. "@" .. tb.scale
    end
    return table.concat(parts, "|")
end
function R._arrangement() return lastArrangement end  -- tests

-- True while a header has not built its tiles yet.
function R.Unfilled()
    for g = 1, GROUPS do
        local h = R.Header(g)
        if h and not h.filled then return true end
    end
    return false
end

-- The tier in use onto the headers. Out of combat. Arranged again only on a change or force.
function R.Layout(force)
    if not R.IsActive() or InCombatLockdown() then return end
    local id = R.Active()
    local b = R.Block(id)
    local now = arrangement(id, b)
    if not force and now == lastArrangement then return end
    lastArrangement = now
    R.UpdateMovers()
    local anchor = R.Anchor()
    local init = INIT:format(b.w, b.h)
    -- The 40 tiles are built only once they are needed (a third of a second in one piece).
    local fill = R.Needed()
    for g = 1, GROUPS do
        local h = R.Header(g)
        -- Hidden while its attributes change: one layout on show.
        h:Hide()
        -- The header does not clear the points of a member it keeps.
        for _, c in ipairs(R.Children(g)) do
            c:ClearAllPoints()
            c:SetSize(b.w, b.h)
        end
        attributes(h, b, init)
        h:SetParent(anchor)
        h:ClearAllPoints()
        local p = b.pos[g]
        h:SetPoint("TOPLEFT", anchor, "TOPLEFT", p and p[1] or 0, p and p[2] or 0)
        if not h.filled and fill then
            -- A negative startingIndex makes the header build all five buttons now, out of combat.
            h.filled = true
            h:SetAttribute("startingIndex", 1 - PER)
            h:Show()
            h:Hide()
            h:SetAttribute("startingIndex", 1)
        end
        if p and not previewOn then h:Show() end
    end
    R.Scan()
    placeSamples(b, anchor)
end

-- Arranges again after a change of the preview (after the fight when in one).
local function previewChanged()
    if R.IsActive() and not R.Check() then ns.Combat:Defer(R.Layout) end
end

-- Preview from the menu or the designer, on or off.
function R.SetPreview(on)
    menuOn = on and true or false
    previewChanged()
end

-- Which tier the preview shows.
function R.PreviewTier(id)
    if not R.IsTier(id) then return end
    R.forced = id
    if previewOn then previewChanged() end
end

-- Move mode: only one tier has a handle, the one for the group of now or the one chosen in the
-- edit bar. The choice is forgotten on leaving; saved places are never touched by it.
local editTier
function R.EditTier() return R.IsTier(editTier) and editTier or R.RosterTier() end
function R.SetEditTier(id)
    if not R.IsTier(id) or cfg().samePlace then return end
    editTier = id
    ns.Mover.RefreshHandles()
    local o = (ns.Mover.Overlays() or {})["Unit_" .. id]
    if o and o:IsShown() then ns.Mover.Select(o) end
end
ns.Mover.Aside = function(id)
    local tier = id:match("^Unit_(raid.+)$")
    return R.IsTier(tier) and tier ~= R.EditTier()
end

-- Samples stand at the raid's handle while it shows.
ns.Mover.Watch(function()
    local M = ns.Mover
    if not M:IsUnlocked() then editTier = nil end
    local overlays = M:IsUnlocked() and R.IsActive() and M.Overlays()
    local tier = overlays and not cfg().samePlace and R.EditTier() or nil
    local handle = overlays and overlays["Unit_" .. (tier or "raid")]
    local on = handle and handle:IsShown() and true or false
    if not on then tier = nil end
    if on == moveOn and tier == moveTier then return end
    moveOn, moveTier = on, tier
    if tier then R.forced = tier end
    previewChanged()
end)

-- /boro perf site.
ns.Perf:Field("Raid", "Raid.Layout", R, "Layout")
