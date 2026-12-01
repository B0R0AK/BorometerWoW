local _, ns = ...

-- The unit frames take the colour of a dispellable debuff (wish 01.12.2026: "färben sich die
-- Fenster in die jeweilige Farbe?"). Aura data is secret in combat, so Borometer never reads it:
-- one Blizzard AuraContainer per frame holds a single aura button the size of the whole frame,
-- without an icon. Its dispel type textures - a 2 px frame and a faint wash - are coloured by
-- Blizzard's own code (CustomAuraButtonDispelTypeTextureStyle: PreserveAsset for the frame, a
-- custom colour map with alpha for the wash), and the button only exists while such a debuff
-- does. Which debuffs count (setting):
--   mine        only what the player can dispel ("HARMFUL|RAID")
--   dispellable every debuff with a dispel type (candidate filter includeDispelTypes)
-- For the player, pet and party rows (friendly units).
local OF = ns.OwnFramesModule
local Theme = ns.Theme

ns.Config:Register("dispelglow", { enabled = true, mode = "mine", wash = 0.22, raid = true })

local function cfg() return ns.Config:Get("dispelglow") end
local GROUP = "dispel"
local KEYS = { player = true, pet = true, partyself = true, party1 = true, party2 = true, party3 = true, party4 = true }
local ALL_TYPES = { Magic = true, Curse = true, Poison = true, Disease = true, Bleed = true }
local holders = {}

local function filter() return cfg().mode == "mine" and "HARMFUL|RAID" or "HARMFUL" end
local function candidates() return cfg().mode == "dispellable" and { includeDispelTypes = ALL_TYPES } or nil end

local function washColors()
    local a = cfg().wash or 0.22
    local map = {}
    for name in pairs(ALL_TYPES) do
        local c = DebuffTypeColor and DebuffTypeColor[name]
        if c and CreateColor then map[name] = CreateColor(c.r, c.g, c.b, a) end
    end
    if CreateColor then map.None = CreateColor(0, 0, 0, 0) end
    return map
end

local function build(b, w, h)
    b:SetSize(w, h)
    b:EnableMouse(false)
    local S = Enum.CustomAuraButtonDispelTypeTextureStyle
    if not S then return end
    -- The wash: the whole frame, a faint layer of the type's colour.
    local wash = b:CreateTexture(nil, "OVERLAY", nil, 6)
    wash:SetAllPoints(b)
    wash:SetTexture(Theme.bar)
    b:AddDispelTypeTexture(wash, { style = S.PreserveAsset, customDispelColorMap = washColors() })
    -- The frame: 2 px lines on the frame's edge.
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
        { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil } }) do
        local t = b:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(Theme.bar)
        t:SetPoint(e[1], b, e[1], 0, 0)
        t:SetPoint(e[2], b, e[2], 0, 0)
        if e[3] then t:SetWidth(e[3]) else t:SetHeight(e[4]) end
        b:AddDispelTypeTexture(t, { style = S.PreserveAsset })
    end
end

local function layoutOf(f)
    local w, h = f:GetWidth() or 100, f:GetHeight() or 20
    return { elementSpacing = 0, lineSpacing = 0, elementWidth = w, elementHeight = h }, w, h
end

local function create(key, f)
    if holders[key] then return end
    local holder = CreateFrame("Frame", nil, f)
    holder:SetAllPoints(f)
    holder:SetFrameLevel(f:GetFrameLevel() + 3)  -- over the buff colour, under shields and texts
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    if not ok or not c then return end
    holder.container = c
    holders[key] = holder
    c:SetUnit(f:GetAttribute("unit") or f.unit)
    c:SetFlowLayoutAnchorPoint("TOPLEFT")
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    local lay, w, h = layoutOf(f)
    c:AddAuraGroup(GROUP, filter(), {
        initializeFrame = function(b) ns.Debug.Guard("DispelGlow", build, b, w, h) end,
        sortMethod = AuraContainerSortMethod and (AuraContainerSortMethod.UnitFrameDebuff or AuraContainerSortMethod.Expiration),
        candidateFilters = candidates(),
        maxFrameCount = 1,
        layout = lay,
    })
    holder:SetShown(cfg().enabled and true or false)
end

-- Blizzard's raid and party frames (CompactUnitFrame; wish 01.12.2026: "Raidframes auch mit
-- Debuff-Farben"): the same frame-sized button on each member frame. Blizzard moves units between
-- its frames itself; a post-hook on CompactUnitFrame_SetUnit hands the new unit to our container.
-- Only member frames by name (nameplates use the same code and are left alone). Our holder is a
-- child of Blizzard's frame; Blizzard's code and attributes are not touched.
local compact = setmetatable({}, { __mode = "k" })
local MEMBER = { "^CompactRaidFrame%d", "^CompactRaidGroup%dMember%d", "^CompactPartyFrameMember%d" }

local memberCache = setmetatable({}, { __mode = "k" })  -- frame -> bool (names do not change)
local function isMember(frame)
    local known = memberCache[frame]
    if known ~= nil then return known end
    local ok = false
    local name = type(frame.GetName) == "function" and frame:GetName()
    if type(name) == "string" then
        for _, p in ipairs(MEMBER) do if name:find(p) then ok = true break end end
    end
    memberCache[frame] = ok
    return ok
end

local function attach(frame, unit)
    local holder = compact[frame]
    if not holder then
        holder = CreateFrame("Frame", nil, frame)
        holder:SetAllPoints(frame)
        holder:SetFrameLevel(frame:GetFrameLevel() + 5)
        local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")
        if not ok or not c then return end
        holder.container = c
        compact[frame] = holder
        c:SetFlowLayoutAnchorPoint("TOPLEFT")
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
        local lay, w, h = layoutOf(frame)
        c:SetUnit(unit)
        c:AddAuraGroup(GROUP, filter(), {
            initializeFrame = function(b) ns.Debug.Guard("DispelGlow", build, b, w, h) end,
            sortMethod = AuraContainerSortMethod and (AuraContainerSortMethod.UnitFrameDebuff or AuraContainerSortMethod.Expiration),
            candidateFilters = candidates(),
            maxFrameCount = 1,
            layout = lay,
        })
        -- Raid frame sizes come from the Edit Mode: the button follows, out of combat.
        frame:HookScript("OnSizeChanged", function(self)
            ns.Combat:Defer(function()
                local hd = compact[self]
                if hd then pcall(hd.container.SetAuraGroupLayout, hd.container, GROUP, (layoutOf(self))) end
            end)
        end)
    elseif holder.unit ~= unit then
        -- Only on a real change (Blizzard calls SetUnit for the same unit too).
        pcall(holder.container.SetUnit, holder.container, unit)
    end
    holder.unit = unit
    holder:SetShown((cfg().enabled and cfg().raid ~= false and unit ~= nil) and true or false)
end

local hooked = false
local function hookCompact()
    if hooked or type(CompactUnitFrame_SetUnit) ~= "function" then return end
    hooked = true
    hooksecurefunc("CompactUnitFrame_SetUnit", function(frame, unit)
        if cfg().raid == false or not isMember(frame) then return end
        if type(unit) ~= "string" then
            local hd = compact[frame]
            if hd then hd:Hide() end
            return
        end
        ns.Debug.Guard("DispelGlow", attach, frame, unit)
    end)
end

local M = {}
OF.DispelGlow = M

function M.Build()
    for key in pairs(KEYS) do
        local f = OF.GetFrame(key)
        if f then ns.Debug.Guard("DispelGlow", create, key, f) end
    end
    hookCompact()
end

-- Settings or frame sizes changed (out of combat).
function M.Apply()
    ns.Combat:Defer(function()
        for key, holder in pairs(holders) do
            local f, c = OF.GetFrame(key), holder.container
            if f then
                pcall(c.SetAuraGroupFilterString, c, GROUP, filter())
                pcall(c.SetAuraGroupCandidateFilters, c, GROUP, candidates())
                pcall(c.SetAuraGroupLayout, c, GROUP, (layoutOf(f)))
            end
            holder:SetShown(cfg().enabled and true or false)
        end
        for frame, holder in pairs(compact) do
            local c = holder.container
            pcall(c.SetAuraGroupFilterString, c, GROUP, filter())
            pcall(c.SetAuraGroupCandidateFilters, c, GROUP, candidates())
            holder:SetShown((cfg().enabled and cfg().raid ~= false and frame.unit ~= nil) and true or false)
        end
    end)
end

M._holders = holders  -- tests
M._compact = compact
