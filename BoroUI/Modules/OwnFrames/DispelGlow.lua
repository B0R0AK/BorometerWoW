local _, ns = ...

-- Unit frames take the colour of a dispellable debuff. Aura data is never read: a Blizzard
-- AuraContainer per frame holds one frame-sized button that Blizzard colours by dispel type.
-- The button is an aura slot: it shows the one debuff that comes first, and Blizzard builds a
-- single button for it (an aura group builds ten at once).
-- Settings: mine (what the player can dispel) | dispellable (any dispel type).
local OF = ns.OwnFramesModule
local Theme = ns.Theme

ns.Config:Register("dispelglow", { enabled = true, mode = "mine", wash = 0.22, raid = true, edge = 2,
    -- area: colour on the health fill (health) or the whole frame (frame).
    area = "health", healthWash = 0.4,
    -- look: an even tint (wash) or fade, glow and stripes like Blizzard's raid frames (blizzard).
    look = "wash", pulse = false })

local function cfg() return ns.Config:Get("dispelglow") end
local SLOT = "dispel"
-- Every BoroUI unit frame.
local KEYS = { player = true, pet = true, partyself = true, party1 = true, party2 = true, party3 = true, party4 = true,
    target = true, focus = true, tot = true, boss1 = true, boss2 = true, boss3 = true, boss4 = true, boss5 = true }
local ALL_TYPES = { Magic = true, Curse = true, Poison = true, Disease = true, Bleed = true }
local holders = {}

local function filter() return cfg().mode == "mine" and "HARMFUL|RAID" or "HARMFUL" end
local function candidates() return cfg().mode == "dispellable" and { includeDispelTypes = ALL_TYPES } or nil end

local function washAlpha()
    if cfg().area == "frame" then return cfg().wash or 0.22 end
    return cfg().healthWash or 0.4
end
-- Colour of a dispel type (Theme.dispel); no type, no colour.
local function dispelColor(name)
    local c = ns.Theme.dispel[name] or ns.Theme.dispel.Magic
    return c[1], c[2], c[3]
end

local function washColors()
    return ns.Theme:DispelColorMap(washAlpha()) or {}
end

-- Each holder keeps its own buttons (button -> edge textures).
local function buttonsOf(holder)
    local t = holder.buttons
    if not t then
        t = setmetatable({}, { __mode = "k" })
        holder.buttons = t
    end
    return t
end
-- A frame with round bar ends gets no square edge: the lines shrink to nothing.
local function edgeSize(holder)
    local cut = holder and holder.frame and holder.frame.healthCut
    if cut and cut.on then return 0.001 end
    return math.max(1, math.min(4, cfg().edge or 2))
end

-- The health fill of a frame, or nil.
local function healthFill(f)
    local bar = f and (f.health or f.healthBar)
    if bar and type(bar.GetStatusBarTexture) == "function" then return bar:GetStatusBarTexture() end
    return nil
end

local function blizzardLook() return cfg().look == "blizzard" end
-- The inner glow: side, texture corners (fade.tga turned so its bright end sits on that side).
local GLOW = {
    { "BOTTOMLEFT", "BOTTOMRIGHT", false, { 0, 1, 0, 0, 1, 1, 1, 0 } },
    { "TOPLEFT", "BOTTOMLEFT", true, { 0, 0, 1, 0, 0, 1, 1, 1 } },
    { "TOPRIGHT", "BOTTOMRIGHT", true, { 0, 1, 1, 1, 0, 0, 1, 0 } },
}
-- The parts of the look "like Blizzard": textures of owner laid over box.
-- paint(texture, alpha) colours one.
local function blizzardParts(owner, paint)
    local parts = {}
    local function part(sub, alpha, ...)
        local t = owner:CreateTexture(nil, "OVERLAY", nil, sub)
        t.file = { ... }
        paint(t, alpha)
        parts[#parts + 1] = t
        return t
    end
    local hatch = part(4, 0.2, Theme.hatch, "REPEAT", "REPEAT")
    hatch:SetHorizTile(true)
    hatch:SetVertTile(true)
    -- The fade covers the upper half.
    part(5, 0.8, Theme.fade)
    for _, g in ipairs(GLOW) do
        local t = part(5, 0.7, Theme.fade)
        if g[3] then t:SetWidth(9) else t:SetHeight(9) end
        t:SetTexCoord(unpack(g[4]))
    end
    return parts
end
-- Lays the edge lines and the parts of the look "like Blizzard" over a frame. With round or slanted
-- bar ends the parts lie on the health bar only and are cut like it (Styles.lua, Slant.lua).
local function place(holder, owner, edges, parts)
    local f, size = holder.frame, edgeSize(holder)
    for i, t in ipairs(edges) do
        if t.vertical then t:SetWidth(size) else t:SetHeight(size) end
        if i <= 2 then
            local side = i == 1 and "TOP" or "BOTTOM"
            t:ClearAllPoints()
            t:SetPoint(side .. "LEFT", owner, side .. "LEFT", 0, 0)
            t:SetPoint(side .. "RIGHT", owner, side .. "RIGHT", 0, 0)
        end
    end
    -- "Plakat" at party and raid: a line above and one below the slanted bar.
    if edges[2] and OF.Slant.Lines(f, edges[1], edges[2]) then
        for i = 1, 2 do edges[i]:SetHeight(math.max(1, math.min(4, cfg().edge or 2))) end
    end
    if not parts then return end
    local cut = f and f.healthCut
    local box = cut and cut.on and (f.health or f.healthBar) or owner
    parts[1]:SetAllPoints(box)
    parts[2]:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
    parts[2]:SetPoint("BOTTOMRIGHT", box, "RIGHT", 0, 0)
    for i, g in ipairs(GLOW) do
        for n = 1, 2 do parts[2 + i]:SetPoint(g[n], box, g[n], 0, 0) end
    end
end
-- Shows the parts of the chosen look. A hidden part has no image: Blizzard sets colour and
-- alpha of these textures on every aura update, so alpha cannot hide them.
local function showPart(t, on)
    if on then t:SetTexture(unpack(t.file)) else t:SetTexture(nil) end
end
local function setLook(edges)
    local on = blizzardLook()
    if edges.wash then showPart(edges.wash, not on) end
    for _, t in ipairs(edges.parts or {}) do showPart(t, on) end
    if edges.pulse then
        if on and cfg().pulse then edges.pulse:Play() else edges.pulse:Stop() end
    end
end

local function build(b, w, h, fill, holder)
    b:SetSize(w, h)
    b:EnableMouse(false)
    local S = Enum.CustomAuraButtonDispelTypeTextureStyle
    if not S then return end
    local edges = {}
    buttonsOf(holder)[b] = edges
    -- The wash: anchored, never measured (the fill's size follows secret values).
    local wash = b:CreateTexture(nil, "OVERLAY", nil, 6)
    wash.onFill = cfg().area ~= "frame" and fill ~= nil
    wash:SetAllPoints(wash.onFill and fill or holder.frame and holder.frame.slant and holder.frame.health or b)
    wash.file = { Theme.bar }
    b:AddDispelTypeTexture(wash, { style = S.PreserveAsset, customDispelColorMap = washColors() })
    -- Round bar ends cut the wash too (Styles.lua).
    edges.wash = wash
    if holder.frame and OF.CutHealth then OF.CutHealth(holder.frame) end
    -- 2 px lines on the frame's edge.
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
        { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil } }) do
        local t = b:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(Theme.bar)
        t:SetPoint(e[1], b, e[1], 0, 0)
        t:SetPoint(e[2], b, e[2], 0, 0)
        t.vertical = e[3] ~= nil
        edges[#edges + 1] = t
        b:AddDispelTypeTexture(t, { style = S.PreserveAsset })
    end
    edges.parts = blizzardParts(b, function(t, alpha)
        b:AddDispelTypeTexture(t, { style = S.PreserveAsset, customDispelColorMap = Theme:DispelColorMap(alpha) or {} })
    end)
    place(holder, b, edges, edges.parts)
    -- The pulse: the whole button fades to half and back, run by the engine.
    edges.pulse = b:CreateAnimationGroup()
    edges.pulse:SetLooping("BOUNCE")
    local a = edges.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.5)
    a:SetDuration(0.5)
    setLook(edges)
end

-- Size and edge thickness from the settings (Blizzard does not size the button).
local function resize(holder, w, h)
    if not holder.container then return end
    for b, edges in pairs(buttonsOf(holder)) do
        b:SetSize(w, h)
        place(holder, b, edges, edges.parts)
        setLook(edges)
    end
end

local function sizeOf(f) return f:GetWidth() or 100, f:GetHeight() or 20 end

-- The slot with its one button at the container's top left; a slot is not laid out by Blizzard.
local function addSlot(c, holder, f)
    local w, h = sizeOf(f)
    local b = c:AddAuraSlot(SLOT, filter(), {
        initializeFrame = function(b) ns.Debug.Guard("DispelGlow", build, b, w, h, healthFill(f), holder) end,
        sortMethod = AuraContainerSortMethod and (AuraContainerSortMethod.UnitFrameDebuff or AuraContainerSortMethod.Expiration),
        candidateFilters = candidates(),
    })
    if b then
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
    end
end

-- A container only while the colouring is on and the frame is in use. Out of combat.
local known = {}  -- key -> frame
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
    holder.frame = f
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    if not ok or not c then return end
    holder.container = c
    holders[key] = holder
    c:SetUnit(f:GetAttribute("unit") or f.unit)
    c:SetFlowLayoutAnchorPoint("TOPLEFT")
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    addSlot(c, holder, f)
    holder.bound = true
    holder:Show()
end

-- Blizzard's raid and party frames: the same button on each member frame; a post-hook on
-- CompactUnitFrame_SetUnit hands over the new unit. Member frames by name only (not nameplates).
-- Blizzard's code and attributes are not touched.
local compact = setmetatable({}, { __mode = "k" })
local MEMBER = { "^CompactRaidFrame%d", "^CompactRaidGroup%dMember%d", "^CompactPartyFrameMember%d" }

local memberCache = setmetatable({}, { __mode = "k" })  -- frame -> bool
local function isMember(frame)
    local known = memberCache[frame]
    if known ~= nil then return known end
    local ok = false
    -- A forbidden frame (a nameplate's unit frame: addons may not touch it) only answers IsForbidden.
    if type(frame.IsForbidden) == "function" and frame:IsForbidden() then
        memberCache[frame] = false
        return false
    end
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
        c:SetUnit(unit)
        addSlot(c, holder, frame)
        -- The button follows the frame size, out of combat; one waiting layout per frame.
        local queued = false
        local function relayout()
            queued = false
            local hd = compact[frame]
            if hd then resize(hd, sizeOf(frame)) end
        end
        frame:HookScript("OnSizeChanged", function()
            if queued then return end
            queued = true
            ns.Combat:Defer(relayout)
        end)
    elseif holder.unit ~= unit then
        -- Only on a real change.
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
        -- A hidden member BoroUI replaced: no colour, its events go off again (BlizzardOff.lua).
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
-- The wash textures of a frame (Styles.lua cuts them like the health bar).
function M.Washes(f)
    local holder = holders[f.key]
    local out = { holder and holder.sample }
    for _, edges in pairs(holder and holder.buttons or {}) do
        out[#out + 1] = edges.wash
        for _, t in ipairs(edges.parts or {}) do out[#out + 1] = t end
    end
    return out
end
M.WashColors = washColors  -- tests

function M.Build()
    for key in pairs(KEYS) do
        local f = OF.GetFrame(key)
        if f then ns.Debug.Guard("DispelGlow", create, key, f) end
    end
    hookCompact()
end

-- A raid member (Raid.lua).
function M.Attach(f) ns.Debug.Guard("DispelGlow", create, f.key, f) end

-- Settings or sizes changed (out of combat). match(f): only these frames; nil = all.
function M.Apply(match)
    ns.Combat:Defer(function()
        -- Switched on: frames in use get their container.
        for key, f in pairs(known) do
            if not holders[key] and needed(f) and (not match or match(f)) then ns.Debug.Guard("DispelGlow", create, key, f) end
        end
        for key, holder in pairs(holders) do
            local f, c = OF.GetFrame(key), holder.container
            if match and not (f and match(f)) then
                -- not in scope
            elseif f then
                pcall(c.SetAuraSlotFilterString, c, SLOT, filter())
                pcall(c.SetAuraSlotCandidateFilters, c, SLOT, candidates())
                resize(holder, sizeOf(f))
            end
            if not match or (f and match(f)) then setBound(holder, (f and needed(f)) and true or false) end
        end
        if match then return end
        for frame, holder in pairs(compact) do
            local c = holder.container
            pcall(c.SetAuraSlotFilterString, c, SLOT, filter())
            pcall(c.SetAuraSlotCandidateFilters, c, SLOT, candidates())
            -- Blizzard's raid and party frames: same edge width.
            resize(holder, sizeOf(frame))
            holder:SetShown((cfg().enabled and cfg().raid ~= false and frame.unit ~= nil) and true or false)
        end
    end)
end

-- The token means another unit now: the container looks again.
function M.Refresh(f)
    if not f then return end
    local holder = holders[f.key]
    -- A raid member got or lost its unit (out of combat).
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
    -- Friends only; for enemies the container goes invisible.
    c:SetAlpha(M.Friendly(f.unit) and 1 or 0)
    pcall(c.UpdateAllAuras, c)
end

-- Not attackable = friendly. Unknown or secret answers count as friendly.
function M.Friendly(unit)
    if not unit or type(UnitCanAttack) ~= "function" or not UnitExists or not UnitExists(unit) then return true end
    local ok, attack = pcall(UnitCanAttack, "player", unit)
    if not ok or not ns.IsPlain(attack) then return true end
    return not attack
end

-- Preview: a sample in the magic colour on every frame.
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
                s.parts = blizzardParts(s, function(t, alpha) t:SetVertexColor(col.r, col.g, col.b, alpha) end)
                samples[key] = s
                holder.sample = s.wash
                if holder.frame and OF.CutHealth then OF.CutHealth(holder.frame) end
            end
            s.wash:SetAlpha(blizzardLook() and 0 or washAlpha())
            for _, t in ipairs(s.parts) do showPart(t, blizzardLook()) end
            place(holder, s, s.edges, s.parts)
            s:Show()
        elseif s then
            s:Hide()
        end
    end
end

M._holders = holders  -- tests
M._samples = samples  -- tests
M._compact = compact

-- Element register.
OF.Elements:Register({ name = "dispel", order = 150, update = M.Refresh, events = { UNIT_FACTION = true } })

-- /boro perf site.
ns.Perf:Site("Auren", "DispelGlow-Knopf", function() return build end, function(fn) build = fn end)
ns.Perf:Site("Auren", "DispelGlow-Kachel", function() return attach end, function(fn) attach = fn end)
ns.Perf:Field("Auren", "DispelGlow.Refresh", M, "Refresh")
ns.Perf:Field("Auren", "DispelGlow.Apply", M, "Apply")
