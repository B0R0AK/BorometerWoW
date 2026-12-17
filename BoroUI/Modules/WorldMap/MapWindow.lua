local _, ns = ...

-- Scale of the small world map. The large map cannot be scaled: the scale goes back to 1 when the
-- map maximizes. Set out of combat only; one widget call (WorldMapFrame:SetScale), no hook.
local M = ns:GetModule("MapExtras")
local P = M.AddPart({})
M.Window = P

P.MIN, P.MAX = 0.6, 1.4
local function cfg() return ns.Config:Get("worldmap") end

function P.Wanted()
    return math.max(P.MIN, math.min(P.MAX, tonumber(cfg().smallScale) or 1))
end

-- Whether BoroUI scaled the map this session; otherwise its scale is left alone.
local ours = false
function P.Forget() ours = false end   -- tests

local apply
apply = function()
    local map = rawget(_G, "WorldMapFrame")
    -- Leatrix Maps and UnrealWorld size the map themselves.
    if not ns.Skin.IsWidget(map) or M.Leatrix() or rawget(_G, "UnrealWorldAPI") then return end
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
    -- At once: Blizzard computes size and place right after these signals.
    for _, e in ipairs({ "WorldMapMaximized", "WorldMapMinimized", "WorldMapOnShow" }) do
        EventRegistry:RegisterCallback(e, function() ns.Debug.Guard("MapWindow", apply) end, P)
    end
end
