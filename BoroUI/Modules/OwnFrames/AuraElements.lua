local _, ns = ...

-- Buff and debuff rows of the unit frames: Blizzard AuraContainers, BoroUI only styles and filters.
-- Reads no aura data. Built, bound and released out of combat only.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

local ALL_TYPES = { Magic = true, Curse = true, Poison = true, Disease = true, Bleed = true }
local value, rowsOf = OF.AuraValue, OF.AuraRows

-- Filter words the game itself checks (AuraUtil.AuraFilters), joined to the base word.
local WORDS = {
    debuffs = { mine = "RAID", groupdispel = "RAID_PLAYER_DISPELLABLE", cc = "CROWD_CONTROL" },
    buffs = { hots = "PLAYER|RAID_IN_COMBAT", defensive = "BIG_DEFENSIVE", external = "EXTERNAL_DEFENSIVE",
        important = "IMPORTANT", canapply = "RAID" },
}
-- name: one filter of the entry; without it the entry's main filter.
local function filterString(key, e, name)
    local base = key == "buffs" and "HELPFUL" or "HARMFUL"
    local word = WORDS[key][name or value(e, key, "filter")]
    if not word then return base end
    local s = base .. "|" .. word
    -- A client that does not know a word shows all rather than nothing.
    if AuraUtil and AuraUtil.IsValidFilterString and not AuraUtil.IsValidFilterString(s) then return base end
    return s
end
OF.AuraFilterString = filterString  -- tests

-- Spell lists of an entry (only / without) as ID sets.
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

-- Is the unit friendly now? A secret or missing answer falls back to the frame's usual side.
local function friendlyNow(frameKey, unit)
    if unit and UnitIsFriend and UnitExists and UnitExists(unit) then
        local fr = UnitIsFriend("player", unit)
        if ns.IsPlain(fr) then return fr and true or false end
    end
    return (OF.FRIENDLY_FRAMES and frameKey and OF.FRIENDLY_FRAMES[frameKey]) and true or false
end

local function candidates(key, e, frameKey, unit, name)
    local m = name or value(e, key, "filter")
    local c
    if key == "debuffs" then
        if m == "dispellable" then c = { includeDispelTypes = ALL_TYPES }
        elseif m == "own" then c = { isFromPlayerOrPlayerPet = true }
        elseif m == "boss" then c = { isBossAura = true } end
    else
        if m == "own" then c = { isFromPlayerOrPlayerPet = true, maxDuration = 86400 }
        elseif m == "timed" then c = { maxDuration = 86400 }
        elseif m == "stealable" then c = { isStealable = true } end
        -- Longest duration shown, 0 = off.
        local md = type(e) == "table" and tonumber(e.maxDur) or 0
        if md and md > 0 then
            c = c or {}
            c.maxDuration = md
        end
    end
    local only = spellSet(type(e) == "table" and e.only)
    local without = spellSet(type(e) == "table" and e.without)
    -- Blizzard matches spell IDs only for buffs on friendly and debuffs on hostile units.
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

-- The opposite of a filter, where the game can say it. It keeps an aura an earlier group
-- shows out of the later groups, so no icon stands twice.
local NOT = {
    debuffs = { dispellable = { excludeDispelTypes = ALL_TYPES }, own = { isFromPlayerOrPlayerPet = false },
        boss = { isBossAura = false } },
    buffs = { own = { isFromPlayerOrPlayerPet = false }, stealable = { isStealable = false } },
}
-- Several filters at once: one group each, as { filter = string, cand = table or nil }.
-- Filters with an opposite come first.
local function plans(key, e, frameKey, unit)
    local names, order = OF.AuraFilterList(key, e), {}
    for _, n in ipairs(names) do if NOT[key][n] then order[#order + 1] = n end end
    for _, n in ipairs(names) do if not NOT[key][n] then order[#order + 1] = n end end
    local list, before = {}, {}
    for i, n in ipairs(order) do
        local c = candidates(key, e, frameKey, unit, n)
        if next(before) then
            c = c or {}
            for k, v in pairs(before) do c[k] = v end
        end
        list[i] = { filter = filterString(key, e, n), cand = c }
        for k, v in pairs(NOT[key][n] or {}) do before[k] = v end
    end
    return list
end
OF.AuraPlans = plans  -- tests

-- Order of the icons: the entry's choice, else Blizzard's unit frame order for debuffs, time left for buffs.
local function sortMethod(key, e)
    local S = AuraContainerSortMethod
    if not S then return 0 end
    local usual = key == "debuffs" and (S.UnitFrameDebuff or S.Expiration) or S.Expiration
    local m = type(e) == "table" and e.sort
    if m == "time" then return S.Expiration or usual end
    if m == "name" then return S.Name or usual end
    if m == "blizzard" then return S.Default or usual end
    return usual
end
local function sortDirection(e)
    local D = AuraContainerSortDirection
    return D and ((type(e) == "table" and e.reverse) and D.Reverse or D.Normal) or nil
end

local function layoutOf(key, e, size)
    local sz, sp = size or value(e, key, "size"), value(e, key, "spacing") or 2
    return { elementSpacing = sp, lineSpacing = sp, elementWidth = sz, elementHeight = sz }
end

-- Own debuffs larger: a second group of the same container, shown first.
local OWN = "debuffsOwn"
-- Filters of the usual group and, with larger own debuffs, of the own group and its icon size.
local function groupFilters(key, e, frameKey, unit)
    local c = candidates(key, e, frameKey, unit)
    local big = key == "debuffs" and type(e) == "table" and tonumber(e.ownSize) or 0
    if big <= value(e, key, "size") or (c and c.isFromPlayerOrPlayerPet ~= nil) then return c end
    local rest, mine = {}, {}
    for k, v in pairs(c or {}) do rest[k], mine[k] = v, v end
    rest.isFromPlayerOrPlayerPet, mine.isFromPlayerOrPlayerPet = false, true
    return rest, mine, big
end
OF.AuraGroupFilters = groupFilters  -- tests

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
    b.bmIcon, b.bmCount, b.bmTime, b.bmSwipe = icon, count, time, cd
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
    -- Blizzard places the buttons but does not size them (0x0 otherwise).
    h.restyle = function(b)
        local en = h.entry
        local sz = b.bmOwn and tonumber(en.ownSize) or value(en, key, "size")
        b:SetSize(sz, sz)
        -- Switches of the entry: stack count, sweep over the icon, tooltip in combat.
        b.bmCount:SetAlpha(en.count == false and 0 or 1)
        b.bmSwipe:SetDrawSwipe(en.swipe ~= false)
        if type(b.SetHideTooltipInCombat) == "function" then b:SetHideTooltipInCombat(en.tipCombat == false) end
        -- Own buffs on the player frame: a right click removes them.
        if key == "buffs" and h.unit == "player" and type(b.SetCancelAuraButtons) == "function" then
            b:SetCancelAuraButtons(en.cancel and "RightButtonUp" or nil)
        end
        -- Mouse: tooltip and clicks, tooltip only (clicks reach the unit frame below), or none.
        b:EnableMouse(en.mouse ~= "none")
        if en.mouse ~= "none" and type(b.SetMouseClickEnabled) == "function" then
            pcall(b.SetMouseClickEnabled, b, en.mouse ~= "tip")
        end
        b.bmCount:SetFont(Theme.display, math.max(8, math.floor(sz * 0.5)), Theme:Flags("OUTLINE"))
        b.bmTime:SetFont(Theme.body, math.max(7, math.floor(sz * 0.42)), Theme:Flags("OUTLINE"))
        b.bmTime:SetAlpha(value(en, key, "time") and 1 or 0)
    end
    c:SetUnit(f.unit)
    h.unit = f.unit
    local first = plans(key, e, f.key, f.unit)[1]
    c:AddAuraGroup(key, first.filter, {
        initializeFrame = function(b) ns.Debug.Guard("AuraElements", styleIcon, h, b) end,
        sortMethod = sortMethod(key, e),
        sortDirection = sortDirection(e),
        candidateFilters = first.cand,
        maxFrameCount = value(e, key, "max"),
        layout = layoutOf(key, e),
    })
    f.auraEls[key] = h
    return h
end

-- Adds a group to the container, or brings an existing one (made) in step.
local function group(h, name, made, own, filter, cand, max, lay, sort, dir)
    local c = h.container
    if not made then
        return pcall(c.AddAuraGroup, c, name, filter, {
            initializeFrame = function(b)
                b.bmOwn = own
                ns.Debug.Guard("AuraElements", styleIcon, h, b)
            end,
            sortMethod = sort, sortDirection = dir, candidateFilters = cand, maxFrameCount = max, layout = lay,
        })
    end
    pcall(c.SetAuraGroupFilterString, c, name, filter)
    pcall(c.SetAuraGroupCandidateFilters, c, name, cand)
    pcall(c.SetAuraGroupMaxFrameCount, c, name, max)
    pcall(c.SetAuraGroupLayout, c, name, lay)
    pcall(c.SetAuraGroupSortMethod, c, name, sort, dir)
    return true
end

-- Brings the groups of a holder in step with its entry.
local function syncGroups(f, h, key, e)
    local c = h.container
    local list = plans(key, e, f.key, f.unit)
    local rest, mine, big = groupFilters(key, e, f.key, f.unit)
    -- Several filters: the first one in the usual group, no larger own debuffs.
    if #list > 1 then rest, mine = list[1].cand, nil end
    local lay, sort, dir, max = layoutOf(key, e), sortMethod(key, e), sortDirection(e), value(e, key, "max")
    if mine then
        local own = layoutOf(key, e, big)
        own.layoutIndex, lay.layoutIndex, lay.groupSpacing = 1, 2, lay.elementSpacing
        h.own = group(h, OWN, h.own, true, list[1].filter, mine, max, own, sort, dir)
    end
    if h.own then pcall(c.SetAuraGroupEnabled, c, OWN, mine ~= nil) end
    if #list > 1 then lay.layoutIndex = 1 end
    group(h, key, true, nil, list[1].filter, rest, max, lay, sort, dir)
    -- One more group per further filter, in a row behind the first; unused ones are switched off.
    h.more = h.more or 1
    for i = 2, math.max(#list, h.more) do
        local p = list[i]
        if p then
            local l = layoutOf(key, e)
            l.layoutIndex, l.groupSpacing = i, l.elementSpacing
            if not group(h, key .. i, i <= h.more, nil, p.filter, p.cand, max, l, sort, dir) then break end
            h.more = math.max(h.more, i)
        end
        pcall(c.SetAuraGroupEnabled, c, key .. i, p ~= nil)
    end
end

local function place(f, h, key, e, o)
    local w, hh = f:GetWidth() or o.width, f:GetHeight() or o.health
    local x, y = OF.AuraPlace(key, e, w, hh, o.elements)
    local sz, per, sp = value(e, key, "size"), value(e, key, "perRow"), value(e, key, "spacing") or 2
    local left = value(e, key, "grow") == "left"
    -- Several rows fill downwards, or upwards from the block's bottom.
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

-- Is the frame in use? Party and boss frames count without a unit: it may arrive in combat.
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
-- Hidden and disabled: no unit events until wanted again.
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
        -- An entry switched off does not take the auras over.
        if type(e) == "table" and e.show ~= false then any = true end
        if wanted(f, e) then
            if not h then
                h = holderOf(f, key, e)
                if h then built = built + 1 end
            end
            if h then
                h.entry = e
                h.friendly = friendlyNow(f.key, f.unit)
                syncGroups(f, h, key, e)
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

-- Full update: build or release on a change of use, follow a new unit. Out of combat.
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
            -- A new unit on the token may be the other side: the spell list follows.
            local fr = friendlyNow(f.key, f.unit)
            if fr ~= h.friendly and type(h.entry) == "table" and (h.entry.only ~= nil) then
                h.friendly = fr
                local list = plans(h.key, h.entry, f.key, f.unit)
                local rest, mine = groupFilters(h.key, h.entry, f.key, f.unit)
                if #list > 1 then rest, mine = list[1].cand, nil end
                pcall(c.SetAuraGroupCandidateFilters, c, h.key, rest)
                if mine and h.own then pcall(c.SetAuraGroupCandidateFilters, c, OWN, mine) end
                for i = 2, #list do pcall(c.SetAuraGroupCandidateFilters, c, h.key .. i, list[i].cand) end
            end
            pcall(c.UpdateAllAuras, c)
        end
    end
end

-- Containers built and bound (tests, /boro bars).
function OF.AuraContainerCount()
    local bound = 0
    for _, f in pairs(OF.Frames()) do
        for _, h in pairs(f.auraEls or {}) do
            if not h.released then bound = bound + 1 end
        end
    end
    return built, bound
end

-- Element register: a new faction can turn the unit to the other side.
OF.Elements:Register({ name = "auraElements", order = 130, layoutOrder = 70, layout = OF.LayoutAuraElements,
    update = OF.UpdateAuraElements, events = { UNIT_FACTION = true } })

-- /boro perf site.
ns.Perf:Site("Auren", "Aura-Symbol", function() return styleIcon end, function(fn) styleIcon = fn end)
