local _, ns = ...

-- Size of the small world map (Paket 1, 02.12.2026). Read in Forever's sources (1.60.1) before
-- anything was built:
--   * scale: Blizzard's panel layout knows scaled panels (UIParentPanelManager.lua: every
--     SetPoint of a panel divides its offsets by frame:GetScale(), GetUIPanelWidth multiplies by
--     it), and WorldMapFrame has no "checkFit" that would set a scale of its own (RegisterUIPanel
--     in Blizzard_WorldMap.lua: area "left", maximizePoint "TOP"). The pointer maths of the canvas
--     uses the map's effective scale. So the SMALL map can be scaled.
--     The LARGE map cannot: Maximize computes its size from UIParent's size in the map's own
--     units (UpdateMaximizedSize) and anchors it "TOP"; scaled, it would not fit the screen. So
--     the scale is taken back to 1 the moment the map maximizes and set again when it minimizes.
--     Both moments are Blizzard's own signals (EventRegistry "WorldMapMaximized" /
--     "WorldMapMinimized", fired at the start of Maximize/Minimize, before sizes and anchors are
--     computed; callbacks run through securecallfunction, so nothing of BoroUI spreads into
--     Blizzard's code). No hook, no script, no field: one widget call, WorldMapFrame:SetScale.
--   * opacity: left out. While the map is open PlayerMovementFrameFader sets its alpha in every
--     frame (frame:SetAlpha(DeltaLerp(GetAlpha(), fadeOut and .5 or 1, ...))) once the player has
--     moved; an alpha of BoroUI's would be overwritten at once, and the .5 is fixed in Blizzard's
--     call. What can be chosen is Blizzard's own CVar mapFade (the switch on the page).
-- The scale is only set out of combat; in combat only the way back to 1 (needed for the large
-- map) is taken at once, and only while the client lets the frame be changed.
local M = ns:GetModule("MapExtras")
local P = M.AddPart({})
M.Window = P

P.MIN, P.MAX = 0.6, 1.4
local function cfg() return ns.Config:Get("worldmap") end

function P.Wanted()
    return math.max(P.MIN, math.min(P.MAX, tonumber(cfg().smallScale) or 1))
end

-- Whether BoroUI has scaled the map in this session: with the setting at 100 % and nothing set
-- yet, the map's scale is left alone (it may be another addon's).
local ours = false
function P.Forget() ours = false end   -- tests

local apply
apply = function()
    local map = rawget(_G, "WorldMapFrame")
    if not ns.Skin.IsWidget(map) or M.Leatrix() then return end
    local small = P.Wanted()
    if small == 1 and not ours then return end
    local maximized = type(map.IsMaximized) == "function" and map:IsMaximized() and true or false
    local want = maximized and 1 or small
    if math.abs((map:GetScale() or 1) - want) < 0.001 then return end
    if InCombatLockdown() then
        local locked = type(map.IsProtected) == "function" and map:IsProtected()
        if locked or want ~= 1 then
            ns.Combat:Defer(apply)
            return
        end
    end
    ours = true
    map:SetScale(want)
end
P.Apply = apply

function P.Reset()
    cfg().smallScale = 1
    apply()
end

function P.Enable()
    if not (EventRegistry and EventRegistry.RegisterCallback) then return end
    -- At once, not a frame later: Blizzard computes size and place right after these signals.
    for _, e in ipairs({ "WorldMapMaximized", "WorldMapMinimized", "WorldMapOnShow" }) do
        EventRegistry:RegisterCallback(e, function() ns.Debug.Guard("MapWindow", apply) end, P)
    end
end
