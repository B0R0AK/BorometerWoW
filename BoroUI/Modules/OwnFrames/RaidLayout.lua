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
    local a, b = math.max(1, math.min(#shown, per)), math.max(1, math.ceil(#shown / per))
    local cols, lines = rows and b or a, rows and a or b
    return { w = w, h = h, gap = gap, rows = rows, gw = gw, gh = gh, pos = pos, shown = shown,
        bw = cols * (gw + gg) - gg, bh = lines * (gh + gg) - gg, scale = clamp(o.scale or 1, 0.5, 2), sort = o.sort }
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

local function sizeAnchor(a, id, b)
    a:SetSize(b.bw, b.bh)
    -- A new scale keeps the block's centre on screen.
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
local previewOn = false
function R.IsPreview() return previewOn end
local ROSTER_EVENTS = { "GROUP_ROSTER_UPDATE", "UNIT_NAME_UPDATE" }

-- Number of sample tiles.
function R.PreviewCount()
    local t = R.Tier(R.Active())
    local n = cfg().previewCount or 0
    return clamp(n > 0 and n or (t and t.max or 20), 1, GROUPS * PER)
end

-- Sample tiles on the real members: headers stop listening to the roster.
local function placePreview(b)
    local left, n = R.PreviewCount(), 0
    for g = 1, GROUPS do
        local h = R.Header(g)
        for _, e in ipairs(ROSTER_EVENTS) do h:UnregisterEvent(e) end
        if b.pos[g] then h:SetSize(b.gw, b.gh) end
        for i, c in ipairs(R.Children(g)) do
            c:ClearAllPoints()
            if b.pos[g] and left > 0 then
                left, n = left - 1, n + 1
                local d = i - 1
                c:SetPoint("TOPLEFT", h, "TOPLEFT", b.rows and d * (b.w + b.gap) or 0, b.rows and 0 or -d * (b.h + b.gap))
                c:SetAttribute("unit", "player")
                c:Show()
                OF.UpdateAll(c)
                if c.name then c.name:SetText(("%s %d"):format(L("Raid"), n)) end
            else
                c:SetAttribute("unit", nil)
                c:Hide()
            end
        end
    end
end

local function endPreview()
    for g = 1, GROUPS do
        local h = R.Header(g)
        h:Hide()
        for _, e in ipairs(ROSTER_EVENTS) do h:RegisterEvent(e) end
        for _, c in ipairs(R.Children(g)) do
            c:ClearAllPoints()
            c:SetAttribute("unit", nil)
            c:Hide()
        end
    end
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
        parts[#parts + 1] = t.id .. ":" .. tb.bw .. "x" .. tb.bh .. "@" .. tb.scale
    end
    return table.concat(parts, "|")
end
function R._arrangement() return lastArrangement end  -- tests

-- Are the tiles needed now: in a raid, in a party that uses them, or for the preview.
function R.Needed()
    if previewOn then return true end
    if type(IsInRaid) == "function" and IsInRaid() then return true end
    return cfg().inParty and type(IsInGroup) == "function" and IsInGroup() and true or false
end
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
        if p then h:Show() end
    end
    R.Scan()
    if previewOn then placePreview(b) end
end

-- Preview on or off (out of combat).
function R.SetPreview(on)
    on = on and true or false
    if not R.IsActive() or on == previewOn then return end
    previewOn = on
    if not on then
        R.forced = nil
        endPreview()
    end
    -- The tier to show may differ from the one in use.
    if not R.Check() then R.Layout() end
end

-- Which tier the preview shows.
function R.PreviewTier(id)
    if not R.IsTier(id) then return end
    R.forced = id
    if previewOn and not InCombatLockdown() and not R.Check() then R.Layout() end
end

-- /boro perf site.
ns.Perf:Field("Raid", "Raid.Layout", R, "Layout")
