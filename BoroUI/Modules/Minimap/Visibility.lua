local _, ns = ...

-- When the minimap steps back: combat, instances, PvP, scenarios (normal | dim | hide), hover
-- and a key binding. Hidden = alpha 0 and mouse off; never Show/Hide. The map's frames are
-- not protected; a protected foreign frame is skipped while locked.
local V = {}
ns.MinimapVisibility = V
local Skin = ns.Skin

local RANK = { none = 0, fade = 1, hide = 2 }
-- Instance kind -> its setting.
V.KIND = { party = "instanceMode", raid = "instanceMode", pvp = "pvpMode", arena = "pvpMode",
    scenario = "scenarioMode" }

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end
local function box()
    return (ns.MinimapTakeover and ns.MinimapTakeover:Holder()) or MinimapCluster
end

V.userHidden = false  -- the key binding, for the session only
V.over = false        -- the pointer is on the card (hover modes)

-- The strongest mode now: "none" | "fade" | "hide". `combat` is given at
-- PLAYER_REGEN_DISABLED, when InCombatLockdown() is not true yet.
function V.Mode(combat)
    local o = cfg()
    local best = "none"
    local function take(m)
        if RANK[m] and RANK[m] > RANK[best] then best = m end
    end
    if not combat then
        combat = InCombatLockdown()
        if not combat and type(UnitAffectingCombat) == "function" then
            local c = UnitAffectingCombat("player")
            combat = ns.IsPlain(c) and c and true or false
        end
    end
    if combat then take(o.combatMode) end
    if type(IsInInstance) == "function" then
        local inside, kind = IsInInstance()
        if ns.IsPlain(inside) and inside and ns.IsPlain(kind) and V.KIND[kind] then take(o[V.KIND[kind]]) end
    end
    return best
end

local function locked(f)
    return InCombatLockdown() and type(f.IsProtected) == "function" and f:IsProtected() and true or false
end

-- Frames whose mouse BoroUI switched off.
local off = setmetatable({}, { __mode = "k" })
local wheelOff = false

local function mouseOff(f)
    if not Skin.IsWidget(f) or off[f] or type(f.EnableMouse) ~= "function" or type(f.IsMouseEnabled) ~= "function" then
        return
    end
    if locked(f) or not f:IsMouseEnabled() then return end
    off[f] = true
    f:EnableMouse(false)
end
local function eachOff(...)
    for i = 1, select("#", ...) do mouseOff((select(i, ...))) end
end
local function kidsOff(f)
    if Skin.IsWidget(f) and type(f.GetChildren) == "function" then eachOff(f:GetChildren()) end
end

local function mouseAway()
    local M = mod()
    local cluster = MinimapCluster
    mouseOff(Minimap)
    kidsOff(Minimap)
    kidsOff(rawget(_G, "MinimapBackdrop"))
    kidsOff(M.head)
    kidsOff(M.foot)
    if cluster then
        -- Without the own frame the head items are the cluster's children.
        if not (ns.MinimapTakeover and ns.MinimapTakeover:Active()) then mouseOff(cluster) end
        eachOff(cluster.ZoneTextButton, cluster.Tracking, cluster.IndicatorFrame, GameTimeFrame,
            AddonCompartmentFrame, TimeManagerClockButton)
        kidsOff(cluster.Tracking)
        kidsOff(cluster.IndicatorFrame)
    end
    if not wheelOff and type(Minimap.EnableMouseWheel) == "function" then
        wheelOff = true
        Minimap:EnableMouseWheel(false)
    end
end

local function mouseBack()
    local later = false
    for f in pairs(off) do
        if locked(f) then
            later = true
        else
            off[f] = nil
            f:EnableMouse(true)
        end
    end
    if wheelOff then
        wheelOff = false
        Minimap:EnableMouseWheel(cfg().wheelZoom ~= false)
    end
    -- A protected frame comes back after the fight.
    if later then ns.Combat:Defer(mouseBack) end
end
function V.MouseOff() return next(off) ~= nil end  -- tests

-- "Only the bars": alpha of head band and foot bar.
local function barAlpha(a)
    local M = mod()
    if M.head then M.head:SetAlpha(a) end
    if M.back then M.back:SetAlpha(a) end
    if M.foot then M.foot:SetAlpha(a) end
    if M.head and not (ns.MinimapTakeover and ns.MinimapTakeover:Active()) and MinimapCluster then
        local c = MinimapCluster
        for _, f in ipairs({ c.ZoneTextButton, c.Tracking, GameTimeFrame, AddonCompartmentFrame, TimeManagerClockButton }) do
            if Skin.IsWidget(f) then f:SetAlpha(a) end
        end
    end
end
local barsDimmed = false

-- Applies alpha and mouse for this moment.
function V.Apply(combat)
    local b = box()
    if not b or not b.SetAlpha or not mod().started then return end
    local o = cfg()
    local mode = V.Mode(combat == true)
    local hidden = mode == "hide" or V.userHidden
    local hover = o.hover or "off"
    local alpha = 1
    if hidden then
        alpha = 0
    elseif hover == "all" and not V.over then
        alpha = 0   -- invisible, the mouse stays: the pointer brings it back
    elseif mode == "fade" and not (hover ~= "off" and V.over) then
        alpha = o.combatAlpha or 0.3
    end
    b:SetAlpha(alpha)
    V.hidden = hidden
    if hidden then mouseAway() else mouseBack() end
    local dim = not hidden and hover == "bars" and not V.over
    if dim or barsDimmed then
        barsDimmed = dim
        barAlpha(dim and 0 or 1)
    end
    -- The boxed buttons only under the pointer.
    ns.MinimapLook.HideSlots(not hidden and not V.over, barsDimmed)
    V.Watch()
end

-- Pointer on the card or the open tray: a light check while a hover mode is on.
local poll
local function check()
    local M = mod()
    local card = M.card or M.border
    local tray = rawget(_G, "BorometerAddonTray")
    local over = (card and card.IsMouseOver and card:IsMouseOver())
        or (tray and tray:IsShown() and tray:IsMouseOver()) or false
    over = over and true or false
    if over ~= V.over then
        V.over = over
        V.Apply()
    end
end
V.Check = check
function V.Watch()
    local L = ns.MinimapLook
    local buttons = false
    for _, key in ipairs({ "tracking", "calendar", "compartment", "boro" }) do
        if L.ButtonMode(key) == "hover" then buttons = true end
    end
    local want = ((cfg().hover or "off") ~= "off" or buttons) and not V.hidden
    if want and not poll then
        poll = ns.Scheduler:Every(0.2, check, V)
    elseif not want and poll then
        ns.Scheduler:Cancel(poll)
        poll = nil
        V.over = false
    end
end
function V.Watching() return poll ~= nil end

-- Key binding and /boro minimap toggle.
function V.Toggle()
    if not mod().started then return end
    V.userHidden = not V.userHidden
    V.Apply()
end

function V.Start()
    local M = mod()
    V.BindingNames()  -- the language is known now
    -- Protected frames can still be changed here: act at once.
    ns.Events:Register("PLAYER_REGEN_DISABLED", V, function() V.Apply(true) end)
    for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
        ns.Events:Register(e, V, function() C_Timer.After(0, V.Apply) end)
    end
    M.SituationAlpha = V.Apply
    V.Apply()
end

-- The binding needs a global function (Bindings.xml); it calls nothing protected.
function BoroUI_ToggleMinimap() ns.Debug.Guard("Minimap:Toggle", V.Toggle) end
BINDING_HEADER_BOROUI = "BoroUI"
function V.BindingNames()
    BINDING_NAME_BOROUI_MINIMAP_TOGGLE = ns.L("Minimap ein/aus")
end
V.BindingNames()
