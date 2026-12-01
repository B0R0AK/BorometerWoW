local _, ns = ...
local L = ns.L

-- Debuffs on the party rows (wish 01.12.2026: "Debuffs auf Gruppenfenster anzeigen"). One
-- Blizzard AuraContainer per row (CustomAuraContainerTemplate, like Modules/Auras/PlayerAuras.lua):
-- Blizzard finds, filters, sorts and updates the debuffs of that unit in its own code, also in
-- combat when aura data is secret; Borometer only builds each icon's look. Nothing reads aura
-- data, nothing is anchored to the container (it carries forbidden layout aspects); it hangs in a
-- holder beside the row. Settings that change the group (count, filter) wait for the end of
-- combat (ns.Combat:Defer). Only debuffs, optionally only the ones the player can dispel.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("groupdebuffs", { enabled = true, size = 20, max = 4, spacing = 2, onlyDispel = false,
    side = "right", timer = false })

local function cfg() return ns.Config:Get("groupdebuffs") end
local GROUP = "debuffs"
local holders = {}   -- frame key -> holder
local styled = setmetatable({}, { __mode = "k" })

local function filter() return cfg().onlyDispel and "HARMFUL|RAID" or "HARMFUL" end

local function build(b)
    if styled[b] then return end
    local o = cfg()
    local p = {}
    styled[b] = p
    b:SetSize(o.size, o.size)
    p.plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
    p.icon = b:CreateTexture(nil, "ARTWORK")
    p.icon:SetPoint("TOPLEFT", 1, -1)
    p.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b:SetIcon(p.icon)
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
    if Enum.CustomAuraButtonDispelTypeTextureStyle then
        for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
            { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil } }) do
            local t = top:CreateTexture(nil, "OVERLAY")
            t:SetTexture(Theme.bar)
            t:SetPoint(e[1], b, e[1], 0, 0)
            t:SetPoint(e[2], b, e[2], 0, 0)
            if e[3] then t:SetWidth(e[3]) else t:SetHeight(e[4]) end
            b:AddDispelTypeTexture(t, { style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset })
        end
    end
    if type(b.SetTooltipAnchorPoint) == "function" then b:SetTooltipAnchorPoint("ANCHOR_BOTTOMRIGHT") end
end

local function place(key)
    local h, f = holders[key], OF.GetFrame(key)
    if not (h and f) then return end
    local o = cfg()
    local c = h.container
    local F = AnchorUtil.FlowDirection
    h:ClearAllPoints()
    h:SetSize(o.max * (o.size + o.spacing), o.size)
    local left = o.side == "left"
    if left then
        h:SetPoint("RIGHT", f, "LEFT", -4, 0)
    else
        h:SetPoint("LEFT", f, "RIGHT", 4, 0)
    end
    local pt = left and "RIGHT" or "LEFT"
    c:SetFlowLayoutAnchorPoint(pt)
    c:SetFlowLayoutGrowthDirection(left and F.Left or F.Right, F.Down)
    c:SetFlowLayoutMaximumLineSize(o.max * (o.size + o.spacing) + 0.5)
    c:ClearAllPoints()
    c:SetPoint(pt, h, pt, 0, 0)
    h:SetShown(o.enabled)
end

local function create(key, unit)
    if holders[key] then return end
    local f = OF.GetFrame(key)
    if not f then return end
    local o = cfg()
    local h = CreateFrame("Frame", nil, f)
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, h, "CustomAuraContainerTemplate")
    if not ok or not c then return end
    h.container = c
    holders[key] = h
    c:SetUnit(unit)
    c:AddAuraGroup(GROUP, filter(), {
        initializeFrame = function(b) ns.Debug.Guard("GroupAuras", build, b) end,
        sortMethod = AuraContainerSortMethod and (AuraContainerSortMethod.UnitFrameDebuff or AuraContainerSortMethod.Expiration),
        maxFrameCount = o.max,
        layout = { elementSpacing = o.spacing, lineSpacing = o.spacing, elementWidth = o.size, elementHeight = o.size },
    })
    place(key)
end

local M = {}
OF.GroupAuras = M

-- Built with the party rows (OwnFrames:OnEnable, out of combat).
function M.Build()
    for _, u in ipairs(OF.UNITS) do
        if u.group == "party" then ns.Debug.Guard("GroupAuras", create, u.key, u.unit) end
    end
end

-- Settings changed: Blizzard's setters for filter, count and layout; place and size follow.
-- Out of combat (the container's group options are not changed while auras are secret).
function M.Apply()
    ns.Combat:Defer(function()
        local o = cfg()
        for key, h in pairs(holders) do
            local c = h.container
            pcall(c.SetAuraGroupFilterString, c, GROUP, filter())
            pcall(c.SetAuraGroupMaxFrameCount, c, GROUP, o.max)
            pcall(c.SetAuraGroupLayout, c, GROUP,
                { elementSpacing = o.spacing, lineSpacing = o.spacing, elementWidth = o.size, elementHeight = o.size })
            place(key)
        end
    end)
end

M._holders = holders  -- tests
M.Label = L("Debuffs an der Gruppe")
