local _, ns = ...
local L = ns.L

-- Debuffs and buffs on the party rows (wishes 01.12.2026: "Debuffs auf Gruppenfenster anzeigen",
-- "Buffs auf Gruppenfenster anzeigen"). One Blizzard AuraContainer per row and kind
-- (CustomAuraContainerTemplate, like Modules/Auras/PlayerAuras.lua): Blizzard finds, filters,
-- sorts and updates the auras of that unit in its own code, also in combat when aura data is
-- secret; Borometer only builds each icon's look. Nothing reads aura data, nothing is anchored to
-- a container (it carries forbidden layout aspects); each hangs in a holder beside the row.
-- Settings that change a group wait for the end of combat (ns.Combat:Defer).
--   debuffs  all, or only the ones the player can dispel ("HARMFUL|RAID"); dispel type as frame
--   buffs    by default only the player's own (heals over time, shields), without permanent ones
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

-- max is the icons per row; rows and grow (down | up) make a grid of several rows (wish
-- 02.12.2026). Side "above": a row over the frame or tile (template picture of the healer), the
-- party column makes room for it (OwnFrames.lua, PlaceInGroup).
ns.Config:Register("groupdebuffs", { enabled = true, size = 20, max = 4, spacing = 2, onlyDispel = false,
    side = "right", timer = false, rows = 1, grow = "down" })
ns.Config:Register("groupbuffs", { enabled = true, size = 16, max = 5, spacing = 2, onlyMine = true,
    side = "left", timer = false, rows = 1, grow = "down" })

local KINDS = {
    -- Which debuffs (wish 01.12.2026): all | dispellable (any dispel type) | mine (what the
    -- player can dispel). The old switch onlyDispel decides until a mode is chosen.
    debuffs = { section = "groupdebuffs", dispel = true,
        filter = function(o)
            local mode = o.mode or (o.onlyDispel and "mine" or "all")
            return mode == "mine" and "HARMFUL|RAID" or "HARMFUL"
        end,
        candidates = function(o)
            local mode = o.mode or (o.onlyDispel and "mine" or "all")
            if mode == "dispellable" then
                return { includeDispelTypes = { Magic = true, Curse = true, Poison = true, Disease = true, Bleed = true } }
            end
            return nil
        end },
    buffs = { section = "groupbuffs", dispel = false,
        filter = function() return "HELPFUL" end,
        -- Own buffs only, and no permanent ones (any maxDuration hides them; one day keeps every
        -- timed aura).
        candidates = function(o)
            -- Longest duration (maxDur in seconds, 0 = one day): long raid buffs stay out.
            local f = { maxDuration = (tonumber(o.maxDur) or 0) > 0 and o.maxDur or 86400 }
            if o.onlyMine then f.isFromPlayerOrPlayerPet = true end
            return f
        end },
}

local function cfg(kind) return ns.Config:Get(KINDS[kind].section) end
local holders = { debuffs = {}, buffs = {} }   -- kind -> frame key -> holder
local styled = setmetatable({}, { __mode = "k" })

local function sortMethod(kind)
    local S = AuraContainerSortMethod
    if not S then return nil end
    return kind == "debuffs" and (S.UnitFrameDebuff or S.Expiration) or S.Expiration
end

local function layout(o)
    return { elementSpacing = o.spacing, lineSpacing = o.spacing, elementWidth = o.size, elementHeight = o.size }
end

-- Size, fonts and the remaining time of one button from the settings. Runs when the button is
-- built and again on every Apply (02.12.2026: a changed size only took effect after /reload,
-- the button was styled once and kept its first size).
local buttons = { debuffs = {}, buffs = {} }
local function restyle(b, kind)
    local p = styled[b]
    if not p then return end
    local o = cfg(kind)
    b:SetSize(o.size, o.size)
    p.count:SetFont(Theme.display, math.max(9, math.floor(o.size * 0.55)), Theme:Flags("OUTLINE"))
    if o.timer and not p.timer then
        p.timer = p.top:CreateFontString(nil, "OVERLAY")
        p.timer:SetPoint("CENTER", b, "CENTER", 0, 0)
        p.timer:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
        p.timer:SetFont(Theme.body, math.max(8, math.floor(o.size * 0.45)), Theme:Flags("OUTLINE"))
        if type(b.SetDurationText) == "function" then b:SetDurationText(p.timer) end
    end
    if p.timer then
        p.timer:SetFont(Theme.body, math.max(8, math.floor(o.size * 0.45)), Theme:Flags("OUTLINE"))
        p.timer:SetAlpha(o.timer and 1 or 0)
    end
end

local function build(b, kind)
    if styled[b] then return end
    local o = cfg(kind)
    local p = {}
    styled[b] = p
    buttons[kind][#buttons[kind] + 1] = b
    b:SetSize(o.size, o.size)
    p.plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
    p.icon = b:CreateTexture(nil, "ARTWORK")
    p.icon:SetPoint("TOPLEFT", 1, -1)
    p.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b:SetIcon(p.icon)
    if ns.SpellIDs then ns.SpellIDs.WatchAuraButton(b) end  -- aura ID on hover (SpellIDs.lua)
    p.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    p.cooldown:SetAllPoints(p.icon)
    p.cooldown:SetDrawEdge(false)
    p.cooldown:SetHideCountdownNumbers(true)
    p.cooldown:SetReverse(true)
    p.cooldown:SetSwipeColor(0, 0, 0, 0.6)
    b:SetDurationCooldown(p.cooldown)
    local top = CreateFrame("Frame", nil, b)
    top:SetAllPoints(b)
    top:SetFrameLevel(p.cooldown:GetFrameLevel() + 2)
    p.top = top
    -- Fonts before Blizzard gets the strings (it writes into them at once).
    p.count = top:CreateFontString(nil, "OVERLAY")
    p.count:SetFont(Theme.display, math.max(9, math.floor(o.size * 0.55)), Theme:Flags("OUTLINE"))
    p.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    p.count:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    b:SetApplicationCount(p.count)
    if o.timer then
        p.timer = top:CreateFontString(nil, "OVERLAY")
        p.timer:SetFont(Theme.body, math.max(8, math.floor(o.size * 0.45)), Theme:Flags("OUTLINE"))
        p.timer:SetPoint("CENTER", b, "CENTER", 0, 0)
        p.timer:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
        b:SetDurationText(p.timer)
    end
    -- The dispel type (magic, curse, poison, disease) as a 2 px frame: it says who can help.
    if KINDS[kind].dispel then
        -- BoroUI's edges or Blizzard's borders and icons (Modules/Auras/DispelLook.lua).
        ns.DispelLook.Apply(b, top, ns.DispelLook.Edges(top, b), true)
    end
    if type(b.SetTooltipAnchorPoint) == "function" then b:SetTooltipAnchorPoint("ANCHOR_BOTTOMRIGHT") end
    restyle(b, kind)
end

-- The designer has its own aura element of this kind on the party (AuraElements.lua).
local function taken(kind, key)
    local els = OF.FrameConfig(key).elements
    return type(els) == "table" and type(els[kind]) == "table"
end

local function rowsOf(o) return math.max(1, math.floor(tonumber(o.rows) or 1)) end
-- Height of a kind's block: its rows of icons.
local function blockH(o) return rowsOf(o) * (o.size + o.spacing) - o.spacing end

local function place(kind, key)
    local h, f = holders[kind][key], OF.GetFrame(key)
    if not (h and f) then return end
    local o = cfg(kind)
    local c = h.container
    local F = AnchorUtil.FlowDirection
    h:ClearAllPoints()
    local raid = OF.IsRaidMember(key)
    h:SetSize(o.max * (o.size + o.spacing), raid and o.size or blockH(o))
    -- Raid tiles stand side by side: their auras always sit inside the tile.
    if o.side == "inside" or raid then
        -- Inside the tile: debuffs at the bottom left, buffs at the top right.
        local pt = kind == "debuffs" and "BOTTOMLEFT" or "TOPRIGHT"
        local dx, dy = kind == "debuffs" and 3 or -3, kind == "debuffs" and 3 or -3
        h:SetPoint(pt, f, pt, dx, dy)
        h:SetFrameLevel(f:GetFrameLevel() + 26)
        c:SetFlowLayoutAnchorPoint(pt)
        c:SetFlowLayoutGrowthDirection(kind == "debuffs" and F.Right or F.Left, kind == "debuffs" and F.Up or F.Down)
        c:SetFlowLayoutMaximumLineSize(o.max * (o.size + o.spacing) + 0.5)
        c:ClearAllPoints()
        c:SetPoint(pt, h, pt, 0, 0)
        h:SetShown((o.enabled and not taken(kind, key)) and true or false)
        return
    end
    -- Above the frame: the rows grow upwards from its top edge; the buffs over the debuffs when
    -- both sit there.
    if o.side == "above" then
        local lift = 2
        local d = cfg("debuffs")
        if kind == "buffs" and d.enabled and d.side == "above" and not taken("debuffs", key) then
            lift = lift + blockH(d) + 2
        end
        h:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, lift)
        c:SetFlowLayoutAnchorPoint("BOTTOMLEFT")
        c:SetFlowLayoutGrowthDirection(F.Right, F.Up)
        c:SetFlowLayoutMaximumLineSize(o.max * (o.size + o.spacing) + 0.5)
        c:ClearAllPoints()
        c:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
        h:SetShown((o.enabled and not taken(kind, key)) and true or false)
        return
    end
    local left = o.side == "left"
    -- When both kinds share a side, the buffs sit after the debuffs.
    local after = 4
    local d = cfg("debuffs")
    if kind == "buffs" and d.enabled and d.side == o.side then
        after = after + d.max * (d.size + d.spacing) + 4
    end
    -- One row centred beside the frame (as before); several rows from its top edge down, or from
    -- its bottom edge up.
    local pt
    if rowsOf(o) > 1 then
        local up = o.grow == "up"
        local v = up and "BOTTOM" or "TOP"
        pt = v .. (left and "RIGHT" or "LEFT")
        h:SetPoint(pt, f, v .. (left and "LEFT" or "RIGHT"), left and -after or after, 0)
        c:SetFlowLayoutAnchorPoint(pt)
        c:SetFlowLayoutGrowthDirection(left and F.Left or F.Right, up and F.Up or F.Down)
    else
        if left then
            h:SetPoint("RIGHT", f, "LEFT", -after, 0)
        else
            h:SetPoint("LEFT", f, "RIGHT", after, 0)
        end
        pt = left and "RIGHT" or "LEFT"
        c:SetFlowLayoutAnchorPoint(pt)
        c:SetFlowLayoutGrowthDirection(left and F.Left or F.Right, F.Down)
    end
    c:SetFlowLayoutMaximumLineSize(o.max * (o.size + o.spacing) + 0.5)
    c:ClearAllPoints()
    c:SetPoint(pt, h, pt, 0, 0)
    h:SetShown((o.enabled and not taken(kind, key)) and true or false)
end

-- A raid tile holds three icons of a kind at most; elsewhere icons per row times rows.
local function maxCount(o, key) return OF.IsRaidMember(key) and math.min(o.max, 3) or o.max * rowsOf(o) end

local function create(kind, key, unit)
    if holders[kind][key] then return end
    local f = OF.GetFrame(key)
    if not f then return end
    local o = cfg(kind)
    local h = CreateFrame("Frame", nil, f)
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, h, "CustomAuraContainerTemplate")
    if not ok or not c then return end
    h.container = c
    holders[kind][key] = h
    h.unit = unit
    c:SetUnit(unit)
    c:AddAuraGroup(kind, KINDS[kind].filter(o), {
        initializeFrame = function(b) ns.Debug.Guard("GroupAuras", build, b, kind) end,
        sortMethod = sortMethod(kind),
        candidateFilters = KINDS[kind].candidates(o),
        maxFrameCount = maxCount(o, key),
        layout = layout(o),
    })
    place(kind, key)
end

local M = {}
OF.GroupAuras = M

-- Room a party row needs above it for auras on the side "above" (OwnFrames.lua, PlaceInGroup).
function M.RoomAbove(key)
    local room = 0
    for kind in pairs(KINDS) do
        local o = cfg(kind)
        if o.enabled and o.side == "above" and not taken(kind, key) then room = room + blockH(o) + 2 end
    end
    return room
end

-- Built with the party rows (OwnFrames:OnEnable, out of combat).
function M.Build()
    for _, u in ipairs(OF.UNITS) do
        if u.group == "party" then
            for kind in pairs(KINDS) do ns.Debug.Guard("GroupAuras", create, kind, u.key, u.unit) end
        end
    end
end

-- Raid members (Raid.lua): the same two containers on a child of a raid header, and its unit
-- followed out of combat (a token changed in combat waits; Raid.lua hides the stale icons).
function M.Attach(f)
    for kind in pairs(KINDS) do ns.Debug.Guard("GroupAuras", create, kind, f.key, f.unit) end
end
function M.Refresh(f)
    if InCombatLockdown() then return end
    for kind in pairs(KINDS) do
        local h = holders[kind][f.key]
        if h and h.unit ~= f.unit then
            pcall(h.container.SetUnit, h.container, f.unit)
            h.unit = f.unit
        end
    end
end

-- Settings changed: Blizzard's setters for filter, candidates, count and layout; place and size
-- follow. Out of combat (group options are not changed while auras are secret).
function M.Apply()
    ns.Combat:Defer(function()
        for kind, list in pairs(holders) do
            local o = cfg(kind)
            for key, h in pairs(list) do
                local c = h.container
                pcall(c.SetAuraGroupFilterString, c, kind, KINDS[kind].filter(o))
                pcall(c.SetAuraGroupCandidateFilters, c, kind, KINDS[kind].candidates(o))
                pcall(c.SetAuraGroupMaxFrameCount, c, kind, maxCount(o, key))
                pcall(c.SetAuraGroupLayout, c, kind, layout(o))
                place(kind, key)
            end
            for _, b in ipairs(buttons[kind]) do ns.Debug.Guard("GroupAuras", restyle, b, kind) end
        end
        -- Rows above the party frames: the column makes room (or gives it back).
        for _, u in ipairs(OF.UNITS) do
            local f = u.group == "party" and OF.GetFrame(u.key)
            if f then OF.PlaceInGroup(f, u) end
        end
    end)
end

M._holders = holders  -- tests
M._buttons = buttons  -- tests
M._build = build      -- tests
