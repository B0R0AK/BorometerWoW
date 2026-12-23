local _, ns = ...

-- The loot roll frames (need or greed) at a place of BoroUI. Blizzard stacks them on its
-- GroupLootContainer and sets their points in GroupLootContainer_Update; BoroUI sets them once more
-- right after. The container stays where Blizzard keeps it: other alerts (achievements, loot
-- toasts) hang on it. Nothing is written into Blizzard's tables, so no taint (the game blocking
-- actions after addon code touched its protected code).
local H = ns.Holder
local RP = {}
ns.LootRollPlace = RP

local ID = "Holder_rolls"
local SPEC = { key = "rolls", label = "Beute würfeln", noParent = true, noHook = true,
    pos = { "BOTTOM", "BOTTOM", 0, 280 }, size = { 277, 67 } }
H:Register(SPEC)

local holder

-- Before the player has dragged the handle: it stands on Blizzard's first roll frame.
local function follow(container, step)
    local l, b, w = container:GetLeft(), container:GetBottom(), container:GetWidth()
    local cs, us = container:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not (l and b and w and cs and us and us > 0) then return end
    local k = cs / us
    holder:ClearAllPoints()
    holder:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (l + w / 2) * k, (b + step / 2) * k - SPEC.size[2] / 2)
end

-- force: the handle is being dragged for the first time, no place is saved yet.
local function place(container, force)
    if not holder or not ns.Skin.IsWidget(container) or type(container.rollFrames) ~= "table" then return end
    local step = type(container.reservedSize) == "number" and container.reservedSize or 100
    if not (force or ns.Config:Get("movers")[ID]) then
        follow(container, step)
        return
    end
    -- In the upper half of the screen the stack grows down, else up like Blizzard's.
    local _, cy = holder:GetCenter()
    local screen = UIParent:GetHeight()
    local down = cy and screen and cy > screen / 2
    for i, f in pairs(container.rollFrames) do
        -- Protected frames may not be moved in combat (combat lockdown); roll frames are not protected.
        if ns.Skin.IsWidget(f) and not (InCombatLockdown() and f:IsProtected()) then
            f:ClearAllPoints()
            if down then
                f:SetPoint("TOP", holder, "TOP", 0, -step * (i - 1))
            else
                f:SetPoint("BOTTOM", holder, "BOTTOM", 0, step * (i - 1))
            end
        end
    end
    -- The empty container is a button: it would swallow clicks at Blizzard's place.
    container:EnableMouse(false)
end
function RP.Place(force) place(rawget(_G, "GroupLootContainer"), force) end

-- Called by Holders.lua once the game's frames exist.
function RP.Hold()
    if holder or not H:Config("rolls").enabled then return end
    if type(rawget(_G, "GroupLootContainer_Update")) ~= "function" then return end
    holder = _G.BorometerHolder_rolls
    ns.Mover:Register(holder, ID, SPEC.pos, SPEC.label)
    ns.Mover:OnDrag(ID, function() RP.Place(true) end)
    -- A hook (BoroUI's function runs after Blizzard's) on a global function, not on a frame.
    hooksecurefunc("GroupLootContainer_Update", function(container) place(container) end)
    RP.Place()
end
