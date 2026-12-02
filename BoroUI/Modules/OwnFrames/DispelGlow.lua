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

ns.Config:Register("dispelglow", { enabled = true, mode = "mine", wash = 0.22, raid = true, edge = 2,
    -- Added 01.12.2026 (wish: "nur das Leben einfärben, man sieht nicht, wie viel Leben"): the
    -- colour lies on the health fill only (health) or on the whole frame (frame, as before).
    area = "health", healthWash = 0.6 })

local function cfg() return ns.Config:Get("dispelglow") end
local GROUP = "dispel"
-- Every BoroUI unit frame (wish 01.12.2026: "Einheitenfenster sollen auch die dispellbare
-- Umrandung bekommen"): player, pet and group, and target, focus, target of target and bosses.
local KEYS = { player = true, pet = true, partyself = true, party1 = true, party2 = true, party3 = true, party4 = true,
    target = true, focus = true, tot = true, boss1 = true, boss2 = true, boss3 = true, boss4 = true, boss5 = true }
local ALL_TYPES = { Magic = true, Curse = true, Poison = true, Disease = true, Bleed = true }
local holders = {}

local function filter() return cfg().mode == "mine" and "HARMFUL|RAID" or "HARMFUL" end
local function candidates() return cfg().mode == "dispellable" and { includeDispelTypes = ALL_TYPES } or nil end

local function washAlpha()
    if cfg().area == "frame" then return cfg().wash or 0.22 end
    return cfg().healthWash or 0.6
end
-- Colour of a dispel type. DebuffTypeColor is gone in 12.x (02.12.2026: the map stayed empty and
-- "Deckkraft der Farbe" did nothing): Blizzard's display table, else its border colour, else the
-- old global, else the classic values.
local FALLBACK = { Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 },
    Poison = { 0, 0.6, 0 }, Bleed = { 1, 0.2, 0.6 } }
local function rgbOf(c)
    if type(c) ~= "table" then return nil end
    if type(c.GetRGB) == "function" then return c:GetRGB() end
    if c.r then return c.r, c.g, c.b end
end
local function dispelColor(name)
    local AU = AuraUtil
    if AU and type(AU.GetDebuffDisplayInfoTable) == "function" then
        local ok, t = pcall(AU.GetDebuffDisplayInfoTable)
        local info = ok and type(t) == "table" and t[name]
        local r, g, b = rgbOf(info and info.color)
        if r then return r, g, b end
    end
    if AU and type(AU.GetAuraBorderColor) == "function" then
        local ok, c = pcall(AU.GetAuraBorderColor, name)
        local r, g, b = rgbOf(ok and c)
        if r then return r, g, b end
    end
    local r, g, b = rgbOf(DebuffTypeColor and DebuffTypeColor[name])
    if r then return r, g, b end
    local f = FALLBACK[name] or FALLBACK.Magic
    return f[1], f[2], f[3]
end

local function washColors()
    local a = washAlpha()
    local map = {}
    for name in pairs(ALL_TYPES) do
        local r, g, b = dispelColor(name)
        if CreateColor then map[name] = CreateColor(r, g, b, a) end
    end
    if CreateColor then map.None = CreateColor(0, 0, 0, 0) end
    return map
end

-- Each holder keeps its own buttons (holder.buttons: button -> its edge textures; code review
-- 02.12.2026: resize searched every button of every frame for each holder). Blizzard pools the
-- buttons per container, so a button stays with its holder.
local function buttonsOf(holder)
    local t = holder.buttons
    if not t then
        t = setmetatable({}, { __mode = "k" })
        holder.buttons = t
    end
    return t
end
local function edgeSize() return math.max(1, math.min(4, cfg().edge or 2)) end

-- The health fill of a frame (BoroUI's f.health, Blizzard's frame.healthBar), or nil.
local function healthFill(f)
    local bar = f and (f.health or f.healthBar)
    if bar and type(bar.GetStatusBarTexture) == "function" then return bar:GetStatusBarTexture() end
    return nil
end

local function build(b, w, h, fill, holder)
    b:SetSize(w, h)
    b:EnableMouse(false)
    local S = Enum.CustomAuraButtonDispelTypeTextureStyle
    if not S then return end
    local edges = {}
    buttonsOf(holder)[b] = edges
    -- The wash: on the health fill (the life left keeps its length, only its colour changes) or
    -- over the whole frame. Anchored, never measured: the fill's size follows secret values.
    local wash = b:CreateTexture(nil, "OVERLAY", nil, 6)
    if cfg().area ~= "frame" and fill then wash:SetAllPoints(fill) else wash:SetAllPoints(b) end
    wash:SetTexture(Theme.bar)
    b:AddDispelTypeTexture(wash, { style = S.PreserveAsset, customDispelColorMap = washColors() })
    -- The frame: 2 px lines on the frame's edge.
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
        { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil } }) do
        local t = b:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(Theme.bar)
        t:SetPoint(e[1], b, e[1], 0, 0)
        t:SetPoint(e[2], b, e[2], 0, 0)
        if e[3] then t:SetWidth(edgeSize()) else t:SetHeight(edgeSize()) end
        t.vertical = e[3] ~= nil
        edges[#edges + 1] = t
        b:AddDispelTypeTexture(t, { style = S.PreserveAsset })
    end
end

-- Size of the frame and thickness of the edge follow the settings (Blizzard places the button
-- but does not size it).
local function resize(holder, w, h)
    if not holder.container then return end
    for b, edges in pairs(buttonsOf(holder)) do
        b:SetSize(w, h)
        for _, t in ipairs(edges) do
            if t.vertical then t:SetWidth(edgeSize()) else t:SetHeight(edgeSize()) end
        end
    end
end

local function layoutOf(f)
    local w, h = f:GetWidth() or 100, f:GetHeight() or 20
    return { elementSpacing = 0, lineSpacing = 0, elementWidth = w, elementHeight = h }, w, h
end

-- On demand (02.12.2026): a container only while the colouring is on and the frame is in use (a
-- raid member only with a unit). Otherwise none is built; a built one is released: hidden and
-- disabled, so Blizzard's container drops its unit events. Out of combat.
local known = {}  -- key -> frame: every frame that may get one
local function needed(f)
    if not cfg().enabled then return false end
    if f.managed then return f.unit ~= nil and f.unit ~= "none" end
    return true
end
local function setBound(holder, on)
    if holder.bound ~= on then
        holder.bound = on
        local c = holder.container
        if c.SetEnabled then pcall(c.SetEnabled, c, on) end
    end
    holder:SetShown(on)
end

local function create(key, f)
    known[key] = f
    if holders[key] or not needed(f) then return end
    local holder = CreateFrame("Frame", nil, f)
    holder:SetAllPoints(f)
    holder:SetFrameLevel(f:GetFrameLevel() + 3)  -- over the buff colour, under shields and texts
    holder.unit = f:GetAttribute("unit") or f.unit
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
        initializeFrame = function(b) ns.Debug.Guard("DispelGlow", build, b, w, h, healthFill(f), holder) end,
        sortMethod = AuraContainerSortMethod and (AuraContainerSortMethod.UnitFrameDebuff or AuraContainerSortMethod.Expiration),
        candidateFilters = candidates(),
        maxFrameCount = 1,
        layout = lay,
    })
    holder.bound = true
    holder:Show()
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
            initializeFrame = function(b) ns.Debug.Guard("DispelGlow", build, b, w, h, healthFill(frame), holder) end,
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
        if not isMember(frame) then return end
        -- A member of Blizzard's raid frames BoroUI replaced (hidden): no colour there, and the
        -- events Blizzard just registered for it go off again (BlizzardOff.lua).
        local BO = OF.BlizzardOff
        if BO and BO.Replaced(frame) then
            BO.Quiet(frame)
            local hd = compact[frame]
            if hd then
                hd:Hide()
                if hd.container and hd.container.SetEnabled and not InCombatLockdown() then pcall(hd.container.SetEnabled, hd.container, false) end
            end
            return
        end
        if cfg().raid == false then return end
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
M.Color = dispelColor  -- tests
M.WashColors = washColors  -- tests

function M.Build()
    for key in pairs(KEYS) do
        local f = OF.GetFrame(key)
        if f then ns.Debug.Guard("DispelGlow", create, key, f) end
    end
    hookCompact()
end

-- A raid member (Raid.lua): the same frame-sized button; M.Refresh follows its unit.
function M.Attach(f) ns.Debug.Guard("DispelGlow", create, f.key, f) end

-- Settings or frame sizes changed (out of combat). match(f): only the holders of these frames
-- (OwnFrames' Apply(key): one frame's size changed, the others and Blizzard's raid frames are
-- left alone); nil = all.
function M.Apply(match)
    ns.Combat:Defer(function()
        -- Switched on: the frames in use get their container now.
        for key, f in pairs(known) do
            if not holders[key] and needed(f) and (not match or match(f)) then ns.Debug.Guard("DispelGlow", create, key, f) end
        end
        for key, holder in pairs(holders) do
            local f, c = OF.GetFrame(key), holder.container
            if match and not (f and match(f)) then
                -- not in scope
            elseif f then
                pcall(c.SetAuraGroupFilterString, c, GROUP, filter())
                pcall(c.SetAuraGroupCandidateFilters, c, GROUP, candidates())
                local lay, w, h = layoutOf(f)
                pcall(c.SetAuraGroupLayout, c, GROUP, lay)
                resize(holder, w, h)
            end
            if not match or (f and match(f)) then setBound(holder, (f and needed(f)) and true or false) end
        end
        if match then return end
        for frame, holder in pairs(compact) do
            local c = holder.container
            pcall(c.SetAuraGroupFilterString, c, GROUP, filter())
            pcall(c.SetAuraGroupCandidateFilters, c, GROUP, candidates())
            -- Blizzard's raid and party frames: the same edge width as BoroUI's.
            local lay, w, h = layoutOf(frame)
            pcall(c.SetAuraGroupLayout, c, GROUP, lay)
            resize(holder, w, h)
            holder:SetShown((cfg().enabled and cfg().raid ~= false and frame.unit ~= nil) and true or false)
        end
    end)
end

-- A frame's unit token now means another unit (target, focus, target of target; preview): the
-- container looks again (Blizzard's note: UpdateAllAuras is for "target changes").
function M.Refresh(f)
    if not f then return end
    local holder = holders[f.key]
    -- A raid member got its unit, or lost it: build, bind or release (out of combat).
    if f.managed and known[f.key] and not InCombatLockdown() then
        local need = needed(f)
        if not holder and need then
            ns.Debug.Guard("DispelGlow", create, f.key, f)
            holder = holders[f.key]
        elseif holder then
            setBound(holder, need)
        end
        if not need then return end
    end
    if not holder or not holder.container then return end
    local c = holder.container
    if holder.unit ~= f.unit and not InCombatLockdown() then
        pcall(c.SetUnit, c, f.unit)
        holder.unit = f.unit
    end
    -- Only friends (tested 01.12.2026: the player's own Shadow Word: Pain on an enemy target
    -- showed as a dispellable debuff). Enemies' debuffs are nothing the player dispels; the
    -- container stays and only goes invisible, so it is back when the unit turns friendly.
    c:SetAlpha(M.Friendly(f.unit) and 1 or 0)
    pcall(c.UpdateAllAuras, c)
end

-- A unit whose debuffs the player could dispel: not attackable. Unknown or secret answers count
-- as friendly (the frame then behaves as before).
function M.Friendly(unit)
    if not unit or type(UnitCanAttack) ~= "function" or not UnitExists or not UnitExists(unit) then return true end
    local ok, attack = pcall(UnitCanAttack, "player", unit)
    if not ok or not ns.IsPlain(attack) then return true end
    return not attack
end

-- Preview (wish 01.12.2026: see the dispel colour while setting up, and that shields stay on top):
-- a sample in the magic colour on every frame, at the level of the real one.
local samples = {}
function M.Preview(on)
    for key, holder in pairs(holders) do
        local s = samples[key]
        if on and cfg().enabled then
            if not s then
                s = CreateFrame("Frame", nil, holder)
                s:SetAllPoints(holder)
                local mr, mg, mb = dispelColor("Magic")
                local col = { r = mr, g = mg, b = mb }
                s.wash = s:CreateTexture(nil, "OVERLAY", nil, 6)
                local fill = healthFill(holder:GetParent())
                if cfg().area ~= "frame" and fill then s.wash:SetAllPoints(fill) else s.wash:SetAllPoints(s) end
                s.wash:SetColorTexture(col.r, col.g, col.b, 1)
                s.edges = {}
                for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", false }, { "BOTTOMLEFT", "BOTTOMRIGHT", false },
                    { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
                    local t = s:CreateTexture(nil, "OVERLAY", nil, 7)
                    t:SetColorTexture(col.r, col.g, col.b, 1)
                    t:SetPoint(e[1], s, e[1], 0, 0)
                    t:SetPoint(e[2], s, e[2], 0, 0)
                    t.vertical = e[3]
                    s.edges[#s.edges + 1] = t
                end
                samples[key] = s
            end
            s.wash:SetAlpha(washAlpha())
            for _, t in ipairs(s.edges) do
                if t.vertical then t:SetWidth(edgeSize()) else t:SetHeight(edgeSize()) end
            end
            s:Show()
        elseif s then
            s:Hide()
        end
    end
end

M._holders = holders  -- tests
M._compact = compact

-- Element register (Elements.lua): friends only, so a new faction is looked at again.
OF.Elements:Register({ name = "dispel", order = 150, update = M.Refresh, events = { UNIT_FACTION = true } })

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf:Site("Auren", "DispelGlow-Knopf", function() return build end, function(fn) build = fn end)
ns.Perf:Site("Auren", "DispelGlow-Kachel", function() return attach end, function(fn) attach = fn end)
ns.Perf:Field("Auren", "DispelGlow.Refresh", M, "Refresh")
ns.Perf:Field("Auren", "DispelGlow.Apply", M, "Apply")
