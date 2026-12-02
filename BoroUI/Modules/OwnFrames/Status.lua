local _, ns = ...
local L = ns.L

-- State on the unit frames (wishes 02.12.2026, unit frames phase A):
--   tooltip      the unit's tooltip on mouse over, on every frame; in combat by its own setting
--   status text  "Tot" or "Geist" instead of the health text
--   status icon  incoming resurrection, summon (pending, accepted, declined) or another phase, in
--                the middle of the group, target and focus frames (Blizzard's raid frame atlases)
--   target ring  the current target gets a light edge on the party and boss frames
--   hover ring   a cool edge while the mouse is over a party or boss frame
-- 12.x secrets: an answer is only tested when it is plain. A secret boolean goes to the engine
-- (SetAlphaFromBoolean); a secret status is never compared, the symbol then falls back to the
-- plain "pending" look or stays off. Nothing polls: unit events, PLAYER_TARGET_CHANGED and the
-- frame's full update.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

local function cfg() return ns.Config:Get("ownframes") end
local function isGroup(key) return OF.IsGroupKey(key) end
local function isBoss(key) return key:find("^boss") ~= nil end
local function wantsIcon(key) return isGroup(key) or key == "target" or key == "focus" end

-- "Tot" or "Geist" for the health text, or nil (updateHealth keeps its text then).
function OF.StatusText(f)
    if cfg().statusText == false then return nil end
    local u = f.unit
    local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost(u)
    if not plain(dead) or not dead then return nil end
    local ghost = UnitIsGhost and UnitIsGhost(u)
    if plain(ghost) and ghost then return L("Geist") end
    return L("Tot")
end

-- A boolean that may be secret onto a region's alpha. Returns false when it is plain false.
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

-- Same order as Blizzard's raid frames: summon, resurrection, phase.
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
    -- UnitPhaseReason: nil in the same phase. A truth test on a secret non-boolean is allowed.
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
    if self.hoverRing and o.hover ~= false then self.hoverRing:Show() end
    if o.tooltip == false or not GameTooltip then return end
    if InCombatLockdown() and o.tooltipCombat == false then return end
    if not UnitExists(self.unit) then return end
    if GameTooltip_SetDefaultAnchor then
        GameTooltip_SetDefaultAnchor(GameTooltip, self)
    else
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    end
    GameTooltip:SetUnit(self.unit)
    GameTooltip:Show()
    self.tooltipShown = true
end

local function onLeave(self)
    if self.hoverRing then self.hoverRing:Hide() end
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
    Theme:Plate(r, { radius = Theme.radius.control, fill = C.comb, alpha = 0, ring = color, keepRing = true })
    return r
end

-- Built with the frame (OwnFrames build): the symbol on the text layer, the rings on their own
-- levels under the texts and the threat edge.
function OF.BuildStatus(f, layer)
    f.statusIcon = layer:CreateTexture(nil, "OVERLAY")
    f.statusIcon:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.statusIcon:SetSize(18, 18)
    f.statusIcon:SetAlpha(0)
    if isGroup(f.key) or isBoss(f.key) then
        -- The current target is a selection: light (lite) edge; hover in the cool control edge.
        f.hoverRing = ring(f, C.ctlEdgeHi, 22)
        f.hoverRing:Hide()
        f.targetRing = ring(f, C.lite, 23)
        f.targetRing:SetAlpha(0)
    end
    f:HookScript("OnEnter", onEnter)
    f:HookScript("OnLeave", onLeave)
end

-- From the frame layout: the symbol's size follows the health bar.
function OF.LayoutStatus(f, o)
    if not f.statusIcon then return end
    local s = math.max(12, math.min(24, (o.health or 20) - 2))
    f.statusIcon:SetSize(s, s)
end

-- Events: resurrection and summon come for any unit; one pass over the frames of that unit.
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

-- Element register (Elements.lua): target ring and status symbol; the symbol follows flags and phase.
OF.Elements:Register({ name = "status", order = 160, buildOrder = 20, layoutOrder = 100, build = OF.BuildStatus,
    layout = OF.LayoutStatus, update = OF.UpdateStatus, events = { UNIT_FLAGS = true, UNIT_PHASE = true } })

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf.Tag(owner, "Unitframes")
