local _, ns = ...
local L = ns.L

-- State on the unit frames: tooltip, "Tot"/"Geist" and away text, status icon (resurrection, summon,
-- phase), target ring, hover ring. Answers are only tested when plain; a secret boolean
-- goes to the engine (SetAlphaFromBoolean). Event driven, no poll.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local function cfg() return ns.Config:Get("ownframes") end
local function isGroup(key) return OF.IsGroupKey(key) end
local function isBoss(key) return key:find("^boss") ~= nil end
local function wantsIcon(key) return isGroup(key) or key == "target" or key == "focus" end

-- Is a maybe secret answer plainly true?
local function yes(fn, u)
    local v = fn and fn(u)
    return plain(v) and v == true
end

-- "Tot", "Geist", "Unbewusst", "AFK" or "DND" for the health text, or nil.
function OF.StatusText(f)
    local o, u = cfg(), f.unit
    local away = o.statusAway == true
    if away and yes(UnitIsUnconscious, u) then return L("Unbewusst") end
    if o.statusText ~= false and yes(UnitIsDeadOrGhost, u) then
        return yes(UnitIsGhost, u) and L("Geist") or L("Tot")
    end
    if not away then return nil end
    if yes(UnitIsAFK, u) then return L("AFK") end
    if yes(UnitIsDND, u) then return L("DND") end
    return nil
end

-- A maybe secret boolean onto a region's alpha. Returns false when it is plain false.
local function alphaFrom(region, v)
    if type(v) ~= "boolean" then region:SetAlpha(0) return false end
    if ns.IsSecret(v) then region:SetAlphaFromBoolean(v, 1, 0) return true end
    region:SetAlpha(v and 1 or 0)
    return v
end

local SUMMON_ATLAS = { "RaidFrame-Icon-SummonPending", "RaidFrame-Icon-SummonAccepted", "RaidFrame-Icon-SummonDeclined" }
local function summonAtlas(u)
    local S, E = C_IncomingSummon, Enum and Enum.SummonStatus
    local st = S and S.IncomingSummonStatus and S.IncomingSummonStatus(u)
    if plain(st) and E then
        if st == E.Accepted then return SUMMON_ATLAS[2] elseif st == E.Declined then return SUMMON_ATLAS[3] end
    end
    return SUMMON_ATLAS[1]
end

local function updateTargetRing(f)
    local r = f.targetRing
    if not r then return end
    if cfg().targetBorder == false or not UnitExists("target") or not UnitExists(f.unit) or not UnitIsUnit then
        r:SetAlpha(0)
        return
    end
    alphaFrom(r, UnitIsUnit("target", f.unit))
end

-- Order: summon, resurrection, phase.
local function updateIcon(f)
    local t = f.statusIcon
    if not t then return end
    local u = f.unit
    if cfg().statusIcons == false or not wantsIcon(f.key) or not UnitExists(u) then t:SetAlpha(0) return end
    local S = C_IncomingSummon
    local has = S and S.HasIncomingSummon and S.HasIncomingSummon(u)
    if type(has) == "boolean" and (ns.IsSecret(has) or has) then
        t:SetAtlas(ns.IsSecret(has) and SUMMON_ATLAS[1] or summonAtlas(u))
        alphaFrom(t, has)
        return
    end
    local res = UnitHasIncomingResurrection and UnitHasIncomingResurrection(u)
    if type(res) == "boolean" and (ns.IsSecret(res) or res) then
        t:SetAtlas("RaidFrame-Icon-Rez")
        alphaFrom(t, res)
        return
    end
    -- nil in the same phase. A truth test on a secret non-boolean is allowed.
    local phase = UnitPhaseReason and UnitPhaseReason(u)
    if phase then
        t:SetAtlas("RaidFrame-Icon-Phasing")
        t:SetAlpha(1)
        return
    end
    t:SetAlpha(0)
end

function OF.UpdateStatus(f)
    updateTargetRing(f)
    updateIcon(f)
end

local function onEnter(self)
    local o = cfg()
    -- Design "Rund": the ring and the bar edges light up instead of a square edge.
    if self.hoverRing and o.hover ~= false and not (OF.RoundHover and OF.RoundHover(self, true)) then
        self.hoverRing:Show()
    end
    if o.tooltip == false or not GameTooltip then return end
    if InCombatLockdown() and o.tooltipCombat == false and not IsShiftKeyDown() then return end
    if not UnitExists(self.unit) then return end
    if GameTooltip_SetDefaultAnchor then
        GameTooltip_SetDefaultAnchor(GameTooltip, self)
    else
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    end
    -- Tells the tooltip skin that this tooltip is a unit frame's, not one from the world.
    OF.showingTip = true
    GameTooltip:SetUnit(self.unit)
    OF.showingTip = nil
    GameTooltip:Show()
    self.tooltipShown = true
end

local function onLeave(self)
    if self.hoverRing then
        self.hoverRing:Hide()
        if OF.RoundHover then OF.RoundHover(self, false) end
    end
    if self.tooltipShown then
        self.tooltipShown = nil
        GameTooltip:Hide()
    end
end
OF._statusEnter, OF._statusLeave = onEnter, onLeave  -- tests

local function ring(f, color, level)
    local r = CreateFrame("Frame", nil, f)
    r:SetAllPoints(f)
    r:SetFrameLevel(f:GetFrameLevel() + level)
    r.plate = Theme:Plate(r, { radius = Theme.radius.control, fill = C.comb, alpha = 0, ring = color, keepRing = true })
    return r
end

-- Builds the symbol and the rings.
function OF.BuildStatus(f, layer)
    f.statusIcon = layer:CreateTexture(nil, "OVERLAY")
    f.statusIcon:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.statusIcon:SetSize(18, 18)
    f.statusIcon:SetAlpha(0)
    if isGroup(f.key) or isBoss(f.key) then
        -- Target: light edge; hover: cool edge.
        f.hoverRing = ring(f, C.ctlEdgeHi, 22)
        f.hoverRing:Hide()
        f.targetRing = ring(f, C.lite, 23)
        f.targetRing:SetAlpha(0)
    end
    f:HookScript("OnEnter", onEnter)
    f:HookScript("OnLeave", onLeave)
end

-- The symbol's size follows the health bar.
function OF.LayoutStatus(f, o)
    if not f.statusIcon then return end
    local s = math.max(12, math.min(24, (o.health or 20) - 2))
    f.statusIcon:SetSize(s, s)
    f.statusIcon:ClearAllPoints()
    if f.slant and f.slantAt.stack then
        f.statusIcon:SetPoint("TOPLEFT", f, "TOPLEFT", OF.Slant.StackSign(f.slantAt, "status", s))
    else
        f.statusIcon:SetPoint("CENTER")
    end
end

-- Resurrection and summon events: one pass over the frames of that unit.
local owner = {}
local function forUnit(_, _, unit)
    for _, f in pairs(OF.Frames()) do
        if f.unit == unit and f:IsVisible() then updateIcon(f) end
    end
end
ns.Events:Register("INCOMING_RESURRECT_CHANGED", owner, forUnit)
ns.Events:Register("INCOMING_SUMMON_CHANGED", owner, forUnit)
ns.Events:Register("PLAYER_TARGET_CHANGED", owner, function()
    for _, f in pairs(OF.Frames()) do
        if f.targetRing then updateTargetRing(f) end
    end
end)

-- Element register.
OF.Elements:Register({ name = "status", order = 160, buildOrder = 20, layoutOrder = 100, build = OF.BuildStatus,
    layout = OF.LayoutStatus, update = OF.UpdateStatus, events = { UNIT_FLAGS = true, UNIT_PHASE = true } })

-- /boro perf site.
ns.Perf.Tag(owner, "Unitframes")
