local _, ns = ...

-- Where the tooltip shows (redesign 02.12.2026): as Blizzard has it, at the mouse, or at a fixed
-- place that is set in the move mode (mover "Tooltip"). Part of the skin "Tooltips"
-- (Skins/Tooltips.lua); with the skin off nothing here is installed.
--
-- Blizzard sets the default place in the global GameTooltip_SetDefaultAnchor
-- (SharedTooltipTemplates.lua): SetOwner(parent, "ANCHOR_NONE"), then one SetPoint to the corner of
-- GameTooltipDefaultContainer. It is called by name from the tooltip's XML handler
-- (OnTooltipSetDefaultAnchor), from the unit frames and from the world cursor (SetWorldCursor), so
-- one post-hook on the global covers them all. The hook only calls widget methods of GameTooltip:
--   fixed   ClearAllPoints and one SetPoint to BoroUI's own anchor frame (never to Blizzard's
--           container, which GameTooltip_OnShow compares with in Edit Mode);
--   mouse   SetOwner(parent, "ANCHOR_CURSOR_RIGHT", gap, -gap); the engine follows the mouse, no
--           OnUpdate. Blizzard uses the same anchor for world objects (SetWorldCursor).
-- Hiding unit tooltips in combat uses the data processor's pre call for the type Unit, which may
-- end the processing (TooltipDataHandler.lua, CAN_TERMINATE): the tooltip is then never shown.
-- World objects (mailbox, chest, ore: the data type Object, which Blizzard itself treats like a
-- unit for the health bar, TooltipDataRules.HealthBar) can be hidden the same way, with a switch
-- of their own. Other tooltips (actions, items) cannot be told apart from their uses outside
-- combat and stay.
local T = ns.TooltipSkin
local cfg = T.Config

local P = {}
T.Place = P
local anchor

-- The corner of the anchor that points away from the nearest screen corner: the tooltip grows
-- into the screen from there.
local function corner()
    local x, y = anchor:GetCenter()
    local w, h = UIParent:GetSize()
    if not (x and y and w and h) then return "BOTTOMRIGHT" end
    return (y > h / 2 and "TOP" or "BOTTOM") .. (x > w / 2 and "RIGHT" or "LEFT")
end

local function place(tooltip, parent)
    if tooltip ~= rawget(_G, "GameTooltip") or not T.Usable(tooltip) then return end
    local o = cfg()
    if o.anchor == "fixed" and anchor then
        local c = corner()
        tooltip:ClearAllPoints()
        tooltip:SetPoint(c, anchor, c, 0, 0)
    elseif o.anchor == "mouse" then
        local gap = tonumber(o.mouseGap) or 0
        tooltip:SetOwner(T.Usable(parent) and parent or UIParent, "ANCHOR_CURSOR_RIGHT", gap, -gap)
    end
end
function P.OnDefaultAnchor(tooltip, parent)
    local ok, err = pcall(place, tooltip, parent)
    if not ok then T.lastError = tostring(err) end
end

-- true ends Blizzard's processing of this unit tooltip. Shift shows it anyway.
function P.HideUnit(tooltip)
    if tooltip ~= rawget(_G, "GameTooltip") then return end
    if cfg().combatHide and InCombatLockdown() and not IsShiftKeyDown() then return true end
end

function P.HideObject(tooltip)
    if tooltip ~= rawget(_G, "GameTooltip") then return end
    if cfg().combatHideObjects and InCombatLockdown() and not IsShiftKeyDown() then return true end
end

-- The handle in the move mode exists only while the fixed place is chosen. The pre call is
-- registered the first time the option is on (it cannot be taken back; with it Blizzard routes
-- every data tooltip through its callback delegate once more, so it is not there for nothing).
local preCall = {}
local function preCallFor(kind, option, fn)
    if preCall[kind] or not cfg()[option] then return end
    local D, types = rawget(_G, "TooltipDataProcessor"), Enum and Enum.TooltipDataType
    if D and D.AddTooltipPreCall and types and types[kind] then
        preCall[kind] = true
        D.AddTooltipPreCall(types[kind], fn)
    end
end
function T.ApplyPlace()
    if not anchor then return end
    ns.Mover:SetActive("Tooltip", cfg().anchor == "fixed")
    preCallFor("Unit", "combatHide", P.HideUnit)
    preCallFor("Object", "combatHideObjects", P.HideObject)
end

function T.InstallPlace()
    if anchor then return end
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetSize(180, 56)
    P.anchor = anchor
    -- Blizzard's own place (GameTooltipDefaultContainer: bottom right, -9 / 85).
    ns.Mover:Register(anchor, "Tooltip", { "BOTTOMRIGHT", "BOTTOMRIGHT", -13, 85 }, "Tooltip")
    T.ApplyPlace()
    if type(GameTooltip_SetDefaultAnchor) == "function" then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", P.OnDefaultAnchor)
    end
end
