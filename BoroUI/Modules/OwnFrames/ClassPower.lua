local _, ns = ...

-- Class resources and totems under BoroUI's player frame (wish 02.12.2026, unit frames phase A).
-- BoroUI hides Blizzard's player frame (OwnFrames.lua, disableBlizzard), and with it went
-- everything Blizzard hangs below it: combo points, holy power, chi, arcane charges, soul shards,
-- essence, runes and the totem bar. They all live in one Blizzard container,
-- PlayerBottomManagedFrameContainer (a vertical layout frame whose parent is PlayerFrame);
-- Blizzard's own code shows, fills and lays out the bars in it. Instead of drawing our own points,
-- the container is moved once, out of combat, into a holder under (or above) BoroUI's player
-- frame. Blizzard keeps filling it; no Blizzard function is replaced, nothing reads power values.
--   PetFrame  Blizzard's pet frame is managed by the same container (and secure). It goes to a
--             hidden parent, so the container never holds a protected frame and can be placed in
--             combat; whenever Blizzard puts it back (Edit Mode), it is moved out again.
--   anchor    Blizzard re-anchors the container to PlayerFrame in PlayerFrame_ToPlayerArt and
--             ToVehicleArt; a post-hook on its SetPoint puts it back under BoroUI's frame.
-- Forever (camelot): runes, shards, holy power, chi, arcane charges and essence are not loaded
-- there; the container and the totem bar are. Its combo points sit on Blizzard's target frame
-- (ComboFrame, a ring around the portrait) and are left alone; the designer's "Zweite Kraft"
-- shows them as a bar.
local OF = ns.OwnFramesModule
local M = {}
OF.ClassPower = M

local function cfg() return ns.Config:Get("ownframes") end
local holder, container, hidden
local busy = false

-- Free place (wish 02.12.2026: "Klassenressource frei platzierbar", e.g. between player and
-- target): an anchor of its own in the move mode (page "ownframes" through the Unit_ prefix),
-- registered the first time it is used; the holder hangs in it instead of at the player frame.
local MOVER_ID = "Unit_classpower"
local anchor
local function anchorFor(w)
    if not anchor then
        anchor = CreateFrame("Frame", "BorometerClassPowerAnchor", UIParent)
        anchor:SetSize(w, 24)
        ns.Mover:Register(anchor, MOVER_ID, { "CENTER", "CENTER", 0, -150 }, "Klassenressourcen")
    end
    return anchor
end
M.MOVER_ID = MOVER_ID

local function petOut()
    local pet = PetFrame
    if not ns.Skin.IsWidget(pet) or not container then return end
    if pet:GetParent() == container or pet:GetParent() == container.BottomManagedLayoutContainer then
        ns.Combat:Defer(function() pet:SetParent(hidden) end)
    end
end

-- Holder and container in place; called on adoption, on every Apply and after Blizzard's anchors.
local function place()
    if not (holder and container) then return end
    local f = OF.GetFrame("player")
    local o = cfg()
    holder:SetShown((o.classPower ~= false and f ~= nil) and true or false)
    if not f then return end
    local above = o.classPowerPos == "above"
    local free = o.classPowerPos == "free"
    local w = math.max(40, OF.Geometry and OF.Geometry("player").w or OF.FrameConfig("player").width or 200)
    holder:ClearAllPoints()
    if free then
        local a = anchorFor(w)
        a:SetSize(w, 24)
        a:Show()
        -- Switched off, the free place has no handle either.
        ns.Mover:SetActive(MOVER_ID, o.classPower ~= false)
        if holder:GetParent() ~= a then holder:SetParent(a) end
        holder:SetPoint("TOP", a, "TOP", 0, 0)
    else
        if anchor then
            anchor:Hide()
            ns.Mover:SetActive(MOVER_ID, false)
        end
        if holder:GetParent() ~= f then holder:SetParent(f) end
        local CB = ns.CastBarModule
        local cast = CB and CB.BelowFrame and CB.BelowFrame("player")
        if above then
            holder:SetPoint("BOTTOM", f, "TOP", 0, 4)
        else
            holder:SetPoint("TOP", cast or f, "BOTTOM", 0, -4)
        end
    end
    holder:SetSize(w, 4)
    busy = true
    container:ClearAllPoints()
    if above then
        container:SetPoint("BOTTOM", holder, "BOTTOM", 0, 0)
    else
        container:SetPoint("TOP", holder, "TOP", 0, 0)
    end
    busy = false
end
M.Place = place

-- Once, out of combat (from disableBlizzard at login).
function M.Adopt(f, hiddenParent)
    local c = PlayerBottomManagedFrameContainer
    if container or not f or not ns.Skin.IsWidget(c) then return end
    container, hidden = c, hiddenParent
    holder = CreateFrame("Frame", "BorometerClassPower", f)
    holder:SetSize(200, 4)
    c:SetParent(holder)
    petOut()
    hooksecurefunc(c, "SetPoint", function()
        if busy then return end
        place()
    end)
    if type(c.UpdateFrame) == "function" then
        hooksecurefunc(c, "UpdateFrame", function(_, frame)
            if frame == PetFrame then petOut() end
        end)
    end
    place()
    -- The bars set themselves up on PLAYER_ENTERING_WORLD; the layout follows when shown.
    if c:IsShown() and type(c.Layout) == "function" then pcall(c.Layout, c) end
end

function M.Apply()
    ns.Combat:Defer(place)
end

M._state = function() return holder, container, anchor end  -- tests
