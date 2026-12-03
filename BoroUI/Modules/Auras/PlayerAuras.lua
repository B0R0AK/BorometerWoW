local _, ns = ...

-- Borometer's own buff and debuff windows (wish 30.11.2026: size and grid, time and stacks,
-- sorting and filters, border and expiry for buffs and debuffs). Built on Blizzard's
-- CustomAuraContainerTemplate (Blizzard_AuraContainer, 12.1; read from Forever's UI code): Blizzard
-- finds, sorts, filters, lays out and updates the auras in secure code, also in combat when aura
-- data is secret; Borometer only builds the look of each button (initializeFrame) and passes
-- options. Rules from that code: display regions are children of the button; nothing is anchored
-- to the container (it carries forbidden layout aspects); buttons may not be touched while auras
-- are secret, so style changes wait for the end of combat. Blizzard's BuffFrame and DebuffFrame
-- are hidden while this is on. If the container cannot be created (older client), Blizzard's
-- frames stay and nothing else changes.
local M = ns:NewModule("PlayerAuras")
ns.PlayerAurasModule = M
local Theme = ns.Theme
local C = Theme.color

-- Shared additions (wish 30.11.2026): fonts and outlines of time and stacks, time format, a
-- duration bar under the icon, a surface behind the window and fading until the mouse is over it.
-- Outlines "all": the look's outline over a thin one, as before the outline was a setting.
local EXTRA = { timerFont = "body", timerEdge = "all", countFont = "display", countEdge = "all",
    timerFormat = "short", bar = false, barHeight = 3, bg = false, bgAlpha = 0.6, fade = false }

local KIND_DEFAULTS = {
    buffs = { size = 32, perRow = 12, spacing = 4, rowSpacing = 16, growX = "left", growY = "down", max = 40,
        sort = "time", reverse = false, ownOnly = false, hidePermanent = false, timer = true, timerPos = "below",
        timerSize = 11, countPos = "BOTTOMRIGHT", countSize = 13, dispel = false, swipe = false, expiry = true,
        enchants = true },
    debuffs = { size = 40, perRow = 8, spacing = 5, rowSpacing = 16, growX = "left", growY = "down", max = 16,
        sort = "time", reverse = false, ownOnly = false, hidePermanent = false, timer = true, timerPos = "below",
        timerSize = 12, countPos = "BOTTOMRIGHT", countSize = 14, dispel = true, swipe = true, expiry = true },
    -- Highlight: short own buffs (procs) large in a window of their own, in addition to the buff
    -- window (Blizzard's container has no "longer than" filter, so they show in both).
    highlight = { size = 46, perRow = 6, spacing = 6, rowSpacing = 18, growX = "right", growY = "down", max = 6,
        sort = "time", reverse = false, ownOnly = true, hidePermanent = true, maxDur = 30, timer = true,
        timerPos = "below", timerSize = 14, countPos = "BOTTOMRIGHT", countSize = 16, dispel = false, swipe = true,
        expiry = true, enchants = false },
}
for _, d in pairs(KIND_DEFAULTS) do for k, v in pairs(EXTRA) do if d[k] == nil then d[k] = v end end end
ns.Config:Register("playerauras", { enabled = true, highlightOn = false, buffs = {}, debuffs = {}, highlight = {} })

local function cfg() return ns.Config:Get("playerauras") end
local function kcfg(kind)
    local c = cfg()
    c[kind] = c[kind] or {}
    for k, v in pairs(KIND_DEFAULTS[kind]) do
        if c[kind][k] == nil then c[kind][k] = v end
    end
    return c[kind]
end
M.KindConfig = kcfg

local FILTER = { buffs = "HELPFUL", debuffs = "HARMFUL", highlight = "HELPFUL" }
local GROUP = "all"
local holders, containers, buttons = {}, {}, { buffs = {}, debuffs = {}, highlight = {} }
local active = false

local function sortMethod(o)
    local S = AuraContainerSortMethod
    if not S then return nil end
    if o.sort == "name" then return S.Name end
    if o.sort == "default" then return S.Default end
    return S.Expiration
end

local function sortDirection(o)
    local D = AuraContainerSortDirection
    return D and (o.reverse and D.Reverse or D.Normal) or nil
end

local function candidateFilters(o)
    local f = {}
    if o.ownOnly then f.isFromPlayerOrPlayerPet = true end
    -- Any maxDuration hides permanent auras (Blizzard's note); one day keeps every timed aura.
    if o.hidePermanent then f.maxDuration = 86400 end
    if o.maxDur and o.maxDur > 0 then f.maxDuration = o.maxDur end
    return next(f) and f or nil
end

local function lineGap(o)
    return o.timer and o.timerPos == "below" and math.max(o.rowSpacing, o.timerSize + 4) or o.rowSpacing
end

local function layoutOptions(o)
    return { elementSpacing = o.spacing, lineSpacing = lineGap(o), elementWidth = o.size, elementHeight = o.size }
end

local function ringColor()
    local b = ns.Config:Get("auralook").border
    if b == "accent" then return C.gold end
    if b == "none" then return { 0, 0, 0, 0 } end
    return C.hairStrong
end

local function timerInk()
    local d = ns.Config:Get("auralook").durationColor
    return (d == "accent" and C.lite) or (d == "white" and C.inkHi) or C.inkSoft
end

-- Font of a text: "all" (and nil) is the text's own face; "body", "display" BoroUI's two faces.
local function face(key, fallback)
    if key == "display" then return Theme.display end
    if key == "body" then return Theme.body end
    if key == nil or key == "all" then return fallback end
    return ns.Look and ns.Look:FontPath(key) or fallback
end

-- Font, size and outline of the time or the stack count (settings page 02.12.2026): the outline is
-- a key of Look.OUTLINE_LIST (the older "outline", "thick", "shadow", "none" are in it), "all"
-- the look's setting over a thin outline.
local function setFont(fs, file, size, edge)
    Theme:ApplyOutline(fs, file, size, edge ~= "all" and edge or nil, "OUTLINE")
end

-- Long time format ("1 Min 30 Sek"): Blizzard's seconds formatter with whole words and two units.
local longFormatter
local function formatter(o)
    if o.timerFormat ~= "long" then return nil end
    if longFormatter == nil then
        longFormatter = false
        if C_StringUtil and C_StringUtil.CreateSecondsFormatter then
            local ok, f = pcall(C_StringUtil.CreateSecondsFormatter)
            if ok and f then
                pcall(f.SetDefaultAbbreviation, f, Enum.SecondsFormatterAbbreviation and Enum.SecondsFormatterAbbreviation.Truncate)
                pcall(f.SetDesiredUnitCount, f, 2)
                pcall(f.SetMinInterval, f, Enum.SecondsFormatterInterval and Enum.SecondsFormatterInterval.Seconds)
                longFormatter = f
            end
        end
    end
    return longFormatter or nil
end

-- The look of one button, from the settings; also used to restyle existing buttons (out of combat).
local function style(b, kind)
    local o, p = kcfg(kind), b.bm
    b:SetSize(o.size, o.size)
    local crop = ns.Config:Get("auralook").crop
    if crop then p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else p.icon:SetTexCoord(0, 1, 0, 1) end
    p.plate:SetRing(ringColor())

    p.timer:ClearAllPoints()
    if o.timerPos == "on" then
        p.timer:SetPoint("CENTER", b, "CENTER", 0, 0)
    else
        p.timer:SetPoint("TOP", b, "BOTTOM", 0, -2)
    end
    local ink = timerInk()
    setFont(p.timer, face(o.timerFont, Theme.body), o.timerSize, o.timerEdge)
    p.timer:SetTextColor(ink[1], ink[2], ink[3])
    if o.timer then
        -- Long format: Blizzard's seconds formatter handed to the button's text binding.
        local fmt = formatter(o)
        b:SetDurationText(p.timer, fmt and { textFormatter = fmt } or nil)
    else
        b:ClearDurationText()
        p.timer:SetText("")
    end
    -- Duration bar along the bottom edge: Blizzard fills it (the value is secret in combat).
    if type(b.SetDurationBar) == "function" then
        if o.bar then
            p.durBar:SetHeight(o.barHeight or 3)
            b:SetDurationBar(p.durBar)
            p.durBar:Show()
        else
            if type(b.ClearDurationBar) == "function" then b:ClearDurationBar() end
            p.durBar:Hide()
        end
    end

    p.count:ClearAllPoints()
    local cp = o.countPos
    local dx = cp:find("RIGHT") and -1 or (cp:find("LEFT") and 2 or 0)
    local dy = cp:find("BOTTOM") and 2 or (cp:find("TOP") and -1 or 0)
    p.count:SetPoint(cp, b, cp, dx, dy)
    setFont(p.count, face(o.countFont, Theme.display), o.countSize, o.countEdge)
    p.count:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])

    if o.swipe then b:SetDurationCooldown(p.cooldown) p.cooldown:Show() else b:ClearDurationCooldown() p.cooldown:Hide() end

    -- Dispel type: BoroUI's edges or Blizzard's borders and icons (Modules/Auras/DispelLook.lua).
    ns.DispelLook.Apply(b, p.top, p.edges, o.dispel)

    b:ClearPandemicRegions()
    b:ClearPandemicActiveAnimations()
    p.glow:Hide()
    if o.expiry then
        b:AddPandemicRegion(p.glow)
        b:AddPandemicActiveAnimation(p.pulse)
    end
end

local function build(b, kind)
    local p = {}
    b.bm = p
    p.plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
    p.icon = b:CreateTexture(nil, "ARTWORK")
    p.icon:SetPoint("TOPLEFT", 1, -1)
    p.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b:SetIcon(p.icon)
    if ns.SpellIDs then ns.SpellIDs.WatchAuraButton(b) end  -- aura ID on hover (SpellIDs.lua)
    p.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    p.cooldown:SetAllPoints(p.icon)
    p.cooldown:SetDrawEdge(false)
    p.cooldown:SetHideCountdownNumbers(true)
    p.cooldown:SetReverse(true)
    p.cooldown:SetSwipeColor(0, 0, 0, 0.6)
    -- Text sits above the swipe.
    local top = CreateFrame("Frame", nil, b)
    top:SetAllPoints(b)
    top:SetFrameLevel(p.cooldown:GetFrameLevel() + 2)
    -- Fonts first: Blizzard writes into the strings as soon as they are handed over (tested
    -- 30.11.2026: "FontString:SetText(): Font not set").
    p.timer = top:CreateFontString(nil, "OVERLAY")
    p.timer:SetFont(Theme.body, kcfg(kind).timerSize, Theme:Flags("OUTLINE"))
    p.count = top:CreateFontString(nil, "OVERLAY")
    p.count:SetFont(Theme.display, kcfg(kind).countSize, Theme:Flags("OUTLINE"))
    p.count:SetJustifyH("RIGHT")
    b:SetApplicationCount(p.count)
    p.durBar = CreateFrame("StatusBar", nil, top)
    p.durBar:SetStatusBarTexture(Theme.bar)
    p.durBar:SetStatusBarColor(C.amber[1], C.amber[2], C.amber[3], 1)
    p.durBar:SetPoint("BOTTOMLEFT", p.icon, "BOTTOMLEFT", 0, 0)
    p.durBar:SetPoint("BOTTOMRIGHT", p.icon, "BOTTOMRIGHT", 0, 0)
    p.durBar:SetHeight(3)
    p.durBar:Hide()
    local durLane = p.durBar:CreateTexture(nil, "BACKGROUND")
    durLane:SetAllPoints()
    durLane:SetColorTexture(0, 0, 0, 0.6)
    -- Dispel colour as a 2px frame around the icon (debuffs: magic, curse, poison, disease).
    p.edges = ns.DispelLook.Edges(top, b)
    p.top = top
    -- Expiry: Blizzard's pandemic window (the last part of the duration) shows a gold wash
    -- that pulses.
    p.glow = top:CreateTexture(nil, "OVERLAY", nil, -1)
    p.glow:SetTexture(Theme.bar)
    p.glow:SetBlendMode("ADD")
    p.glow:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    p.glow:SetAllPoints(p.icon)
    p.glow:SetAlpha(0)
    p.glow:Hide()
    p.pulse = p.glow:CreateAnimationGroup()
    p.pulse:SetLooping("BOUNCE")
    local a = p.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(0)
    a:SetToAlpha(0.35)
    a:SetDuration(0.6)
    if kind ~= "debuffs" and type(b.SetCancelAuraButtons) == "function" then b:SetCancelAuraButtons("RightButtonUp") end
    if type(b.SetTooltipAnchorPoint) == "function" then b:SetTooltipAnchorPoint("ANCHOR_BOTTOMLEFT") end
    buttons[kind][#buttons[kind] + 1] = b
    style(b, kind)
end

local function anchorPoint(o)
    return (o.growY == "up" and "BOTTOM" or "TOP") .. (o.growX == "left" and "RIGHT" or "LEFT")
end

local function flow(kind)
    local c, o = containers[kind], kcfg(kind)
    local F = AnchorUtil.FlowDirection
    c:SetFlowLayoutAnchorPoint(anchorPoint(o))
    c:SetFlowLayoutGrowthDirection(o.growX == "left" and F.Left or F.Right, o.growY == "up" and F.Up or F.Down)
    c:SetFlowLayoutMaximumLineSize(o.perRow * (o.size + o.spacing) - o.spacing + 0.5)
    c:ClearAllPoints()
    local pt = anchorPoint(o)
    c:SetPoint(pt, holders[kind], pt, 0, 0)
    local rows = math.max(1, math.ceil(math.min(o.max, o.perRow * 2) / o.perRow))
    local h = holders[kind]
    local w, ht = o.perRow * (o.size + o.spacing) - o.spacing, rows * (o.size + lineGap(o))
    local ow, oh = h.lastW, h.lastH
    h:SetSize(w, ht)
    h.lastW, h.lastH = w, ht
    -- The corner the icons start from stays where it is; the handle follows (Mover:Resized).
    if ow and (ow ~= w or oh ~= ht) then ns.Mover:Resized("PlayerAuras_" .. kind, w - ow, ht - oh, pt) end
    -- Surface behind the window, and fading until the mouse is over it (on the holder: the
    -- container and its buttons may not be touched while auras are secret).
    if h.bg then
        h.bg:SetShown(o.bg and true or false)
        h.bg:SetFill(C.pitch, o.bgAlpha)
    end
    if o.fade and not h.poll then
        h.poll = ns.Scheduler:Every(0.2, function()
            -- The frame's own IsMouseOver (the global MouseIsOver is gone in 12.x: the window
            -- stayed invisible, only tooltips came; tested 01.12.2026); 6 px of slack around it.
            -- Written only on a change (performance review 03.12.2026).
            local a = h:IsMouseOver(6, -6, -6, 6) and 1 or 0
            if h.fadeAlpha ~= a then
                h.fadeAlpha = a
                h:SetAlpha(a)
            end
        end, M)
    elseif not o.fade and h.poll then
        ns.Scheduler:Cancel(h.poll)
        h.poll = nil
        h.fadeAlpha = nil
        h:SetAlpha(1)
    end
end

local function create(kind)
    local o = kcfg(kind)
    local holder = CreateFrame("Frame", "BorometerAuraHolder_" .. kind, UIParent)
    holders[kind] = holder
    holder.bg = Theme:Plate(holder, { radius = Theme.radius.popover, fill = C.pitch, alpha = 0.6, ring = C.hair, inset = -6 })
    holder.bg:SetShown(false)
    local DEFAULTS = { buffs = { "TOPRIGHT", "TOPRIGHT", -240, -16 }, debuffs = { "TOPRIGHT", "TOPRIGHT", -240, -150 },
        highlight = { "CENTER", "CENTER", 0, -120 } }
    local LABELS = { buffs = "Buffs", debuffs = "Debuffs", highlight = "Hervorgehobene Buffs" }
    ns.Mover:Register(holder, "PlayerAuras_" .. kind, DEFAULTS[kind], LABELS[kind])
    local c = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    containers[kind] = c
    c:SetUnit("player")
    c:AddAuraGroup(GROUP, FILTER[kind], {
        initializeFrame = function(b) ns.Debug.Guard("PlayerAuras", build, b, kind) end,
        sortMethod = sortMethod(o), sortDirection = sortDirection(o),
        candidateFilters = candidateFilters(o), maxFrameCount = o.max, layout = layoutOptions(o),
    })
    if kind == "buffs" and o.enchants and AuraContainerItemEnchantmentSlot and type(c.AddItemEnchantment) == "function" then
        for _, slot in ipairs({ AuraContainerItemEnchantmentSlot.MainHand, AuraContainerItemEnchantmentSlot.OffHand }) do
            pcall(c.AddItemEnchantment, c, slot, {
                initializeFrame = function(b) ns.Debug.Guard("PlayerAuras", build, b, kind) end,
            })
        end
        if type(c.SetItemEnchantmentLayout) == "function" then
            pcall(c.SetItemEnchantmentLayout, c, layoutOptions(o))
        end
    end
    flow(kind)
end

-- Settings changed: group options on the container; the look of existing buttons out of combat.
local function applyKind(kind)
    local c, o = containers[kind], kcfg(kind)
    if not c then return end
    c:SetAuraGroupSortMethod(GROUP, sortMethod(o), sortDirection(o))
    c:SetAuraGroupCandidateFilters(GROUP, candidateFilters(o))
    c:SetAuraGroupMaxFrameCount(GROUP, o.max)
    c:SetAuraGroupLayout(GROUP, layoutOptions(o))
    if type(c.SetItemEnchantmentLayout) == "function" then pcall(c.SetItemEnchantmentLayout, c, layoutOptions(o)) end
    flow(kind)
    for _, b in ipairs(buttons[kind]) do ns.Debug.Guard("PlayerAuras", style, b, kind) end
end

function M:Apply()
    if not active then return end
    -- The window of the highlighted buffs, switched off in this session: no handle.
    ns.Mover:SetActive("PlayerAuras_highlight", cfg().highlightOn and true or false)
    ns.Combat:Defer(function()
        applyKind("buffs")
        applyKind("debuffs")
        applyKind("highlight")
    end)
end

function M:IsActive() return active end

-- Tests only: forget the built windows so OnEnable builds them again.
function M._reset()
    active = false
    buttons = { buffs = {}, debuffs = {}, highlight = {} }
end

-- Blizzard's buff and debuff frames stay hidden (Edit Mode and the panel code show them again).
local function hideBlizzard()
    for _, f in ipairs({ BuffFrame, DebuffFrame }) do
        if ns.Skin.IsWidget(f) and not f.bmHidden then
            f.bmHidden = true
            f:HookScript("OnShow", function(self) if active then ns.HideBase(self) end end)
        end
        if ns.Skin.IsWidget(f) then ns.HideBase(f) end
    end
end
M.HideBlizzard = hideBlizzard

function M:OnEnable()
    if active or not cfg().enabled then return end
    ns.Combat:Defer(function()
        if active then return end
        local ok, err = pcall(function()
            create("buffs")
            create("debuffs")
            if cfg().highlightOn then create("highlight") end
        end)
        if not ok then
            ns.Debug.Print(ns.L("Eigene Buff-Fenster nicht verfügbar, Blizzards bleiben: %s"):format(tostring(err)))
            return
        end
        active = true
        hideBlizzard()
        ns.Events:Register("ADDON_LOADED", M, function(_, _, addon)
            if addon == "Blizzard_BuffFrame" then hideBlizzard() end
        end)
    end)
end

function M:OnDisable()
    ns.Debug.Print("PlayerAuras: Ausschalten wirkt nach /reload.")
end

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf:Site("Auren", "Spieler-Aura", function() return build end, function(fn) build = fn end)
