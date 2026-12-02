local _, ns = ...

-- Buffs and debuffs of every BoroUI unit frame (wish 01.12.2026: "im Designer Buffs und Debuffs
-- zum Konfigurieren und Filtern"; since 02.12.2026 the only aura rows of the group, the raid and
-- the bosses too). Each is a Blizzard AuraContainer of the frame's unit
-- (CustomAuraContainerTemplate): Blizzard finds, filters, sorts and updates the auras, also in
-- combat when they are secret; BoroUI only builds each icon's look and passes filter and layout.
-- Nothing reads aura data, nothing is anchored to a container.
-- The entries are described in AuraModel.lua. Without an entry nothing is built: target and focus
-- keep Blizzard's adopted aura row; with one that row is hidden on the frame.
-- Containers on demand: one is built and bound only while its element shows and the frame is in
-- use (a raid member has a unit; the party rows are not replaced by the raid frames). Otherwise
-- it is released: hidden and disabled, so Blizzard's container drops its unit events
-- (UpdateEventRegistrations). Built, bound and released out of combat only.
-- Filters (only what Blizzard's candidate filters allow on any unit):
--   debuffs  all | dispellable (any dispel type) | mine (what the player can dispel, "RAID") |
--            own (cast by the player)
--   buffs    all | own (cast by the player) | timed (no permanent ones)
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

local ALL_TYPES = { Magic = true, Curse = true, Poison = true, Disease = true, Bleed = true }
local value, rowsOf = OF.AuraValue, OF.AuraRows

local function filterString(key, e)
    if key == "buffs" then return "HELPFUL" end
    return value(e, key, "filter") == "mine" and "HARMFUL|RAID" or "HARMFUL"
end

-- Spell lists (wish 01.12.2026: "Buffs kann man nicht filtern"): e.only and e.without hold
-- { spell = id } entries (their ranks are found like the timer bars'). Blizzard matches spell IDs
-- for buffs on friendly units and debuffs on hostile ones; "only" on debuffs of a friendly frame
-- would hide everything, so it is left out there.
local function spellSet(list)
    if type(list) ~= "table" or #list == 0 then return nil end
    local set = {}
    for _, it in ipairs(list) do
        if type(it) == "table" and type(it.spell) == "number" then
            for sid in pairs(OF.SpellSet(it)) do set[sid] = true end
        end
    end
    return next(set) and set or nil
end

-- Is the frame's unit friendly now? Decided at run time (02.12.2026: a fixed list of frames hid
-- every buff on a hostile target and every debuff on a friendly one). UnitIsFriend against the
-- player is plain as a rule; a secret or missing answer falls back to the frame's usual side.
local function friendlyNow(frameKey, unit)
    if unit and UnitIsFriend and UnitExists and UnitExists(unit) then
        local fr = UnitIsFriend("player", unit)
        if ns.IsPlain(fr) then return fr and true or false end
    end
    return (OF.FRIENDLY_FRAMES and frameKey and OF.FRIENDLY_FRAMES[frameKey]) and true or false
end

local function candidates(key, e, frameKey, unit)
    local m = value(e, key, "filter")
    local c
    if key == "debuffs" then
        if m == "dispellable" then c = { includeDispelTypes = ALL_TYPES }
        elseif m == "own" then c = { isFromPlayerOrPlayerPet = true } end
    else
        if m == "own" then c = { isFromPlayerOrPlayerPet = true, maxDuration = 86400 }
        elseif m == "timed" then c = { maxDuration = 86400 } end
        -- Longest duration shown (wish 01.12.2026: no Mark of the Wild on the group, but damage
        -- cooldowns and HoTs): any filter, 0 = off. Hides permanent buffs as well.
        local md = type(e) == "table" and tonumber(e.maxDur) or 0
        if md and md > 0 then
            c = c or {}
            c.maxDuration = md
        end
    end
    local only = spellSet(type(e) == "table" and e.only)
    local without = spellSet(type(e) == "table" and e.without)
    -- Blizzard matches spell IDs only for buffs on friendly and debuffs on hostile units; elsewhere
    -- "only" would hide everything, so it is left out there.
    local friendly = friendlyNow(frameKey, unit)
    if only and ((key == "buffs" and friendly) or (key == "debuffs" and not friendly)) then
        c = c or {}
        c.includeSpellIDs = only
    end
    if without then
        c = c or {}
        c.excludeSpellIDs = without
    end
    return c
end
OF.AuraCandidates = candidates  -- tests

local function sortMethod(key)
    local S = AuraContainerSortMethod
    if not S then return 0 end
    return key == "debuffs" and (S.UnitFrameDebuff or S.Expiration) or S.Expiration
end

local function layoutOf(key, e)
    local sz, sp = value(e, key, "size"), value(e, key, "spacing") or 2
    return { elementSpacing = sp, lineSpacing = sp, elementWidth = sz, elementHeight = sz }
end

-- Icon look: plate, icon, swipe, stacks, optional time, dispel type edge.
local function styleIcon(h, b)
    if b.bmIcon then return end
    b:EnableMouse(true)
    b.bmPlate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b:SetIcon(icon)
    if ns.SpellIDs then ns.SpellIDs.WatchAuraButton(b) end  -- aura ID on hover (SpellIDs.lua)
    local cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    cd:SetDrawEdge(false)
    cd:SetHideCountdownNumbers(true)
    cd:SetReverse(true)
    cd:SetSwipeColor(0, 0, 0, 0.6)
    b:SetDurationCooldown(cd)
    local top = CreateFrame("Frame", nil, b)
    top:SetAllPoints(b)
    top:SetFrameLevel(cd:GetFrameLevel() + 2)
    local count = top:CreateFontString(nil, "OVERLAY")
    count:SetFont(Theme.display, 10, Theme:Flags("OUTLINE"))
    count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    count:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    b:SetApplicationCount(count)
    local time = top:CreateFontString(nil, "OVERLAY")
    time:SetFont(Theme.body, 9, Theme:Flags("OUTLINE"))
    time:SetPoint("CENTER", b, "CENTER", 0, 0)
    time:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    b:SetDurationText(time)
    if h.key == "debuffs" then
        -- BoroUI's edges or Blizzard's borders and icons (Modules/Auras/DispelLook.lua).
        ns.DispelLook.Apply(b, top, ns.DispelLook.Edges(top, b), true)
    end
    if type(b.SetTooltipAnchorPoint) == "function" then b:SetTooltipAnchorPoint("ANCHOR_BOTTOMRIGHT") end
    b.bmIcon, b.bmCount, b.bmTime = icon, count, time
    h.buttons[#h.buttons + 1] = b
    h.restyle(b)
end

local function holderOf(f, key, e)
    f.auraEls = f.auraEls or {}
    local h = f.auraEls[key]
    if h then return h end
    h = CreateFrame("Frame", nil, f)
    h:SetFrameLevel(f:GetFrameLevel() + 26)
    h.key, h.entry, h.buttons = key, e, {}
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, h, "CustomAuraContainerTemplate")
    if not ok or not c then return nil end
    h.container = c
    -- Blizzard places the buttons but leaves their size to us (0x0 otherwise; tested 01.12.2026).
    h.restyle = function(b)
        local en = h.entry
        local sz = value(en, key, "size")
        b:SetSize(sz, sz)
        b.bmCount:SetFont(Theme.display, math.max(8, math.floor(sz * 0.5)), Theme:Flags("OUTLINE"))
        b.bmTime:SetFont(Theme.body, math.max(7, math.floor(sz * 0.42)), Theme:Flags("OUTLINE"))
        b.bmTime:SetAlpha(value(en, key, "time") and 1 or 0)
    end
    c:SetUnit(f.unit)
    h.unit = f.unit
    c:AddAuraGroup(key, filterString(key, e), {
        initializeFrame = function(b) ns.Debug.Guard("AuraElements", styleIcon, h, b) end,
        sortMethod = sortMethod(key),
        candidateFilters = candidates(key, e, f.key, f.unit),
        maxFrameCount = value(e, key, "max"),
        layout = layoutOf(key, e),
    })
    f.auraEls[key] = h
    return h
end

local function place(f, h, key, e, o)
    local w, hh = f:GetWidth() or o.width, f:GetHeight() or o.health
    local x, y = OF.AuraPlace(key, e, w, hh, o.elements)
    local sz, per, sp = value(e, key, "size"), value(e, key, "perRow"), value(e, key, "spacing") or 2
    local left = value(e, key, "grow") == "left"
    -- Several rows (wish 02.12.2026): they fill downwards, or upwards from the block's bottom.
    local up = type(e) == "table" and e.growY == "up"
    local rows = rowsOf(e, key)
    h:ClearAllPoints()
    h:SetSize(per * (sz + sp), rows * (sz + sp))
    h:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
    local c, F = h.container, AnchorUtil and AnchorUtil.FlowDirection
    local pt = (up and "BOTTOM" or "TOP") .. (left and "RIGHT" or "LEFT")
    if c.SetFlowLayoutAnchorPoint then c:SetFlowLayoutAnchorPoint(pt) end
    if F and c.SetFlowLayoutGrowthDirection then
        c:SetFlowLayoutGrowthDirection(left and F.Left or F.Right, up and F.Up or F.Down)
    end
    if c.SetFlowLayoutMaximumLineSize then c:SetFlowLayoutMaximumLineSize(per * (sz + sp) + 0.5) end
    c:ClearAllPoints()
    c:SetPoint(pt, h, pt, 0, 0)
end

-- Is the frame in use? A raid member only with a unit; the party rows not while BoroUI's raid
-- frames stand in for them (they stay hidden then), except in the preview. Party and boss frames
-- count as in use without their unit: it arrives in combat, when nothing can be bound.
local function inUse(f)
    if f.managed then return f.unit ~= nil and f.unit ~= "none" end
    if f.def and f.def.group == "party" and OF.Raid and OF.Raid.TakesParty() then
        return (OF.IsPreview and OF.IsPreview()) and true or false
    end
    return true
end
OF.AuraInUse = inUse

local function wanted(f, e) return type(e) == "table" and e.show ~= false and inUse(f) end

local built = 0
local function bind(f, h)
    local c = h.container
    if h.unit ~= f.unit then
        c:SetUnit(f.unit)
        h.unit = f.unit
    end
    if h.released then
        h.released = nil
        if c.SetEnabled then pcall(c.SetEnabled, c, true) end
    end
    h:Show()
end
-- Hidden and disabled: no unit events until it is wanted again. The buttons stay Blizzard's.
local function release(h)
    if not h.released then
        h.released = true
        local c = h.container
        if c.SetEnabled then pcall(c.SetEnabled, c, false) end
    end
    h:Hide()
end

-- From the frame layout (out of combat).
function OF.LayoutAuraElements(f, o)
    local els = type(o.elements) == "table" and o.elements or {}
    local any = false
    for _, el in ipairs(OF.AURA_ELEMENTS) do
        local key = el.key
        local e = els[key]
        local h = f.auraEls and f.auraEls[key]
        if type(e) == "table" then any = true end
        if wanted(f, e) then
            if not h then
                h = holderOf(f, key, e)
                if h then built = built + 1 end
            end
            if h then
                h.entry = e
                local c = h.container
                pcall(c.SetAuraGroupFilterString, c, key, filterString(key, e))
                h.friendly = friendlyNow(f.key, f.unit)
                pcall(c.SetAuraGroupCandidateFilters, c, key, candidates(key, e, f.key, f.unit))
                pcall(c.SetAuraGroupMaxFrameCount, c, key, value(e, key, "max"))
                pcall(c.SetAuraGroupLayout, c, key, layoutOf(key, e))
                place(f, h, key, e, o)
                for _, b in ipairs(h.buttons) do ns.Debug.Guard("AuraElements", h.restyle, b) end
                bind(f, h)
            end
        elseif h then
            release(h)
        end
    end
    -- An element entry takes over from the older aura rows of this frame.
    f.auraTakenOver = any
    if f.auraHolder and any then f.auraHolder:Hide() end
end

-- Does a holder's state differ from what the settings and the frame's use ask for?
local function outOfStep(f, els)
    for _, el in ipairs(OF.AURA_ELEMENTS) do
        local h = f.auraEls and f.auraEls[el.key]
        local has = (h and not h.released) and true or false
        if wanted(f, els[el.key]) ~= has then return true end
    end
    return false
end

-- Full update: build or release when the frame's use changed (a raid member got or lost its
-- unit, preview), follow a new unit on the token (target, focus). Out of combat; in combat the
-- containers keep their state (Raid.lua hides stale icons and comes back after the fight).
function OF.UpdateAuraElements(f)
    local o = OF.FrameConfig(f.key)
    local els = type(o.elements) == "table" and o.elements or nil
    if not els and not f.auraEls then return end
    if not InCombatLockdown() and outOfStep(f, els or {}) then
        ns.Debug.Guard("AuraElements", OF.LayoutAuraElements, f, o)
    end
    if not f.auraEls then return end
    for _, h in pairs(f.auraEls) do
        if h:IsShown() then
            local c = h.container
            if h.unit ~= f.unit and not InCombatLockdown() then
                c:SetUnit(f.unit)
                h.unit = f.unit
            end
            -- A new unit on the same token (target, focus) may be the other side: the spell list
            -- follows, only when it changes.
            local fr = friendlyNow(f.key, f.unit)
            if fr ~= h.friendly and type(h.entry) == "table" and (h.entry.only ~= nil) then
                h.friendly = fr
                pcall(c.SetAuraGroupCandidateFilters, c, h.key, candidates(h.key, h.entry, f.key, f.unit))
            end
            pcall(c.UpdateAllAuras, c)
        end
    end
end

-- Containers built so far, and how many of them are bound now (tests, /boro bars).
function OF.AuraContainerCount()
    local bound = 0
    for _, f in pairs(OF.Frames()) do
        for _, h in pairs(f.auraEls or {}) do
            if not h.released then bound = bound + 1 end
        end
    end
    return built, bound
end

-- Element register (Elements.lua): a new faction can turn the unit to the other side (spell lists
-- per side); everything else is Blizzard's container.
OF.Elements:Register({ name = "auraElements", order = 130, layoutOrder = 70, layout = OF.LayoutAuraElements,
    update = OF.UpdateAuraElements, events = { UNIT_FACTION = true } })

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf:Site("Auren", "Aura-Symbol", function() return styleIcon end, function(fn) styleIcon = fn end)
