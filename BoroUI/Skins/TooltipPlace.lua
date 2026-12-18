local _, ns = ...

-- Where the tooltip shows: Blizzard's place, at the mouse, or a fixed place (mover "Tooltip").
-- One post-hook on GameTooltip_SetDefaultAnchor; it only calls widget methods of GameTooltip.
-- Hiding unit and object tooltips in combat uses the data processor's pre call.
local T = ns.TooltipSkin
local cfg = T.Config

local P = {}
T.Place = P
local anchor

-- The anchor's corner that points away from the nearest screen corner.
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
    -- BoroUI's unit frames have their own switch (Status.lua).
    if ns.OwnFramesModule and ns.OwnFramesModule.showingTip then return end
    if cfg().combatHide and InCombatLockdown() and not IsShiftKeyDown() then return true end
end

function P.HideObject(tooltip)
    if tooltip ~= rawget(_G, "GameTooltip") then return end
    if cfg().combatHideObjects and InCombatLockdown() and not IsShiftKeyDown() then return true end
end

-- The handle exists only for the fixed place. The pre call is registered once, on first use.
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
