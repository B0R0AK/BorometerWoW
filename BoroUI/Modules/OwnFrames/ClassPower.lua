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

-- Combo points. In WoW Forever Blizzard shows them on its target frame, which is hidden while
-- BoroUI's frames are on, so BoroUI draws its own row. The count can be a secret value (a number
-- addons may show but not read in combat): each pip is a small bar that takes the count as it
-- is; pip 3 is full from 3 points on. Nothing is compared or counted here.
local PIPS, PIP_H, PIP_GAP = 5, 6, 3
local combo
local function comboWanted()
    local _, class = UnitClass("player")
    if class == "ROGUE" then return true end
    -- A druid has combo points only in cat form, where the main bar is energy.
    return class == "DRUID" and UnitPowerType("player") == (Enum.PowerType.Energy or 3)
end
local function comboUpdate()
    if not combo then return end
    local show = comboWanted() and UnitExists("target") and true or false
    combo:SetShown(show)
    if not show then return end
    local points = GetComboPoints("player", "target")
    for i = 1, PIPS do combo.pips[i]:SetValue(points) end
end
local function comboBuild()
    -- Only where Blizzard keeps the points on the target frame (Forever); Retail has its own bar.
    if combo or not rawget(_G, "ComboFrame") or type(GetComboPoints) ~= "function" then return end
    local Theme, C = ns.Theme, ns.Theme.color
    combo = CreateFrame("Frame", "BorometerComboPoints", holder)
    combo.pips = {}
    for i = 1, PIPS do
        local pip = CreateFrame("StatusBar", nil, combo)
        Theme:Plate(pip, { fill = C.pitch, alpha = 0.8, ring = false, inset = -1 })
        pip:SetStatusBarTexture(Theme.bar)
        pip:SetStatusBarColor(C.amber[1], C.amber[2], C.amber[3])
        pip:SetMinMaxValues(i - 1, i)
        combo.pips[i] = pip
    end
    combo:SetScript("OnEvent", comboUpdate)
    combo:RegisterEvent("PLAYER_TARGET_CHANGED")
    combo:RegisterEvent("PLAYER_ENTERING_WORLD")
    -- Points moved to a new target keep their count, so no power event fires.
    pcall(combo.RegisterEvent, combo, "COMBO_TARGET_CHANGED")
    combo:RegisterUnitEvent("UNIT_POWER_FREQUENT", "player")
    combo:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
end
local function comboPlace(w, above)
    if not combo then return end
    combo:ClearAllPoints()
    combo:SetPoint(above and "BOTTOM" or "TOP", holder, above and "BOTTOM" or "TOP", 0, 0)
    combo:SetSize(w, PIP_H)
    local pw = (w - (PIPS - 1) * PIP_GAP) / PIPS
    for i, pip in ipairs(combo.pips) do
        pip:ClearAllPoints()
        pip:SetPoint("LEFT", combo, "LEFT", (i - 1) * (pw + PIP_GAP), 0)
        pip:SetSize(pw, PIP_H)
    end
    comboUpdate()
end
M.Combo = function() return combo end  -- tests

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
    comboPlace(w, above)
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
    comboBuild()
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
M.BuildCombo = function() comboBuild() place() end  -- tests
