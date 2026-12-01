local _, ns = ...

-- Buffs and debuffs as designer elements on every unit frame (wish 01.12.2026: "im Designer Buffs
-- und Debuffs zum Konfigurieren und Filtern"). Each is a Blizzard AuraContainer of the frame's
-- unit (CustomAuraContainerTemplate, as in GroupAuras.lua): Blizzard finds, filters, sorts and
-- updates the auras, also in combat when they are secret; Borometer only builds each icon's look
-- and passes the filter. Without a designer entry nothing changes: the party keeps GroupAuras,
-- target and focus keep Blizzard's adopted aura row. With an entry that one is hidden on the frame
-- and this element takes over.
-- Filters (only what Blizzard's candidate filters allow on any unit):
--   debuffs  all | dispellable (any dispel type) | mine (what the player can dispel, "RAID") |
--            own (cast by the player)
--   buffs    all | own (cast by the player) | timed (no permanent ones)
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

OF.AURA_ELEMENTS = {
    { key = "debuffs", label = "Debuffs" },
    { key = "buffs", label = "Buffs" },
}
OF.AURA_FILTERS = {
    debuffs = { { "all", "Alle" }, { "dispellable", "Entfernbare" }, { "mine", "Meine Klasse" }, { "own", "Von mir" } },
    buffs = { { "all", "Alle" }, { "own", "Von mir" }, { "timed", "Mit Dauer" } },
}
OF.AURA_GROW = { { "right", "Nach rechts" }, { "left", "Nach links" } }
local ALL_TYPES = { Magic = true, Curse = true, Poison = true, Disease = true, Bleed = true }

-- Defaults: debuffs under the frame on the left, buffs under them.
local DEF = { debuffs = { size = 20, max = 6, perRow = 6, filter = "all" },
    buffs = { size = 16, max = 8, perRow = 8, filter = "own" },
    -- Private auras (PrivateAuras.lua): in the middle of the frame, like Blizzard's raid frames.
    private = { size = 24, max = 2, perRow = 2 } }
function OF.AuraDefault(key, w, h)
    local d = DEF[key]
    if key == "private" then
        local bw = d.max * (d.size + 2)
        return math.floor((w - bw) / 2 + 0.5), -math.floor((h - d.size) / 2 + 0.5), d.size, d.max, d.perRow
    end
    local y = key == "debuffs" and -(h + 4) or -(h + 4 + DEF.debuffs.size + 4)
    return 0, y, d.size, d.max, d.perRow
end

local function value(e, key, field)
    if type(e) == "table" and e[field] ~= nil then return e[field] end
    return DEF[key][field]
end
OF.AuraValue = value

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

local function candidates(key, e, frameKey)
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
    local friendly = OF.FRIENDLY_FRAMES and frameKey and OF.FRIENDLY_FRAMES[frameKey]
    if only and not (key == "debuffs" and friendly) then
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

-- Icon look (as GroupAuras): plate, icon, swipe, stacks, optional time, dispel type edge.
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
    if h.key == "debuffs" and Enum.CustomAuraButtonDispelTypeTextureStyle then
        for _, ed in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
            { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil } }) do
            local t = top:CreateTexture(nil, "OVERLAY")
            t:SetTexture(Theme.bar)
            t:SetPoint(ed[1], b, ed[1], 0, 0)
            t:SetPoint(ed[2], b, ed[2], 0, 0)
            if ed[3] then t:SetWidth(ed[3]) else t:SetHeight(ed[4]) end
            b:AddDispelTypeTexture(t, { style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset })
        end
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
    h:SetFrameLevel(f:GetFrameLevel() + 11)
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
        candidateFilters = candidates(key, e, f.key),
        maxFrameCount = value(e, key, "max"),
        layout = layoutOf(key, e),
    })
    f.auraEls[key] = h
    return h
end

local function place(f, h, key, e, o)
    local w, hh = f:GetWidth() or o.width, f:GetHeight() or o.health
    local x, y = OF.AuraDefault(key, w, hh)
    if e.x then x, y = e.x, e.y end
    local sz, per, sp = value(e, key, "size"), value(e, key, "perRow"), value(e, key, "spacing") or 2
    local left = value(e, key, "grow") == "left"
    local rows = math.max(1, math.ceil(value(e, key, "max") / math.max(1, per)))
    h:ClearAllPoints()
    h:SetSize(per * (sz + sp), rows * (sz + sp))
    h:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
    local c, F = h.container, AnchorUtil and AnchorUtil.FlowDirection
    local pt = left and "TOPRIGHT" or "TOPLEFT"
    if c.SetFlowLayoutAnchorPoint then c:SetFlowLayoutAnchorPoint(pt) end
    if F and c.SetFlowLayoutGrowthDirection then c:SetFlowLayoutGrowthDirection(left and F.Left or F.Right, F.Down) end
    if c.SetFlowLayoutMaximumLineSize then c:SetFlowLayoutMaximumLineSize(per * (sz + sp) + 0.5) end
    c:ClearAllPoints()
    c:SetPoint(pt, h, pt, 0, 0)
end

-- From the frame layout (out of combat).
function OF.LayoutAuraElements(f, o)
    local els = type(o.elements) == "table" and o.elements or {}
    local any = false
    for _, el in ipairs(OF.AURA_ELEMENTS) do
        local key = el.key
        local e = els[key]
        local h = f.auraEls and f.auraEls[key]
        if type(e) == "table" then
            any = true
            if e.show ~= false then
                h = holderOf(f, key, e)
                if h then
                    h.entry = e
                    local c = h.container
                    pcall(c.SetAuraGroupFilterString, c, key, filterString(key, e))
                    pcall(c.SetAuraGroupCandidateFilters, c, key, candidates(key, e, f.key))
                    pcall(c.SetAuraGroupMaxFrameCount, c, key, value(e, key, "max"))
                    pcall(c.SetAuraGroupLayout, c, key, layoutOf(key, e))
                    place(f, h, key, e, o)
                    for _, b in ipairs(h.buttons) do ns.Debug.Guard("AuraElements", h.restyle, b) end
                    h:Show()
                end
            elseif h then
                h:Hide()
            end
        elseif h then
            h:Hide()
        end
    end
    -- An element entry takes over from the older aura rows of this frame.
    f.auraTakenOver = any
    if f.auraHolder and any then f.auraHolder:Hide() end
end

-- Full update: follow a new unit on the token (target, focus, preview).
function OF.UpdateAuraElements(f)
    if not f.auraEls then return end
    for _, h in pairs(f.auraEls) do
        if h:IsShown() then
            local c = h.container
            if h.unit ~= f.unit and not InCombatLockdown() then
                c:SetUnit(f.unit)
                h.unit = f.unit
            end
            pcall(c.UpdateAllAuras, c)
        end
    end
end
