local _, ns = ...

-- Class resources and totems under BoroUI's player frame: Blizzard's container
-- (PlayerBottomManagedFrameContainer) is moved once, out of combat, into a holder.
-- No Blizzard function replaced, no power values read. A post-hook on its SetPoint keeps it
-- in place; Blizzard's PetFrame goes to a hidden parent so the container holds nothing protected.
local OF = ns.OwnFramesModule
local M = {}
OF.ClassPower = M

local function cfg() return ns.Config:Get("ownframes") end
local holder, container, hidden
local busy = false

-- Free place: an own anchor in the move mode, registered on first use.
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

-- Puts holder and container in place.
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
        -- Switched off: no handle.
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
    -- The layout follows when shown.
    if c:IsShown() and type(c.Layout) == "function" then pcall(c.Layout, c) end
end

function M.Apply()
    ns.Combat:Defer(place)
end

M._state = function() return holder, container, anchor end  -- tests
