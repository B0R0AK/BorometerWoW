local _, ns = ...
local L = ns.L

-- Leaving a vehicle and landing early on a flight (wish 03.12.2026: "Vehicle button skinnen und
-- zu BoroUI hinzufügen"). Blizzard's button is MainMenuBarVehicleLeaveButton
-- (Blizzard_ActionBar/Shared/VehicleLeaveButton.xml and .lua; the same files in Retail and in WoW
-- Forever): a child of MainActionBar and an Edit Mode system. Read from Blizzard's source:
--   shown     MainMenuBarVehicleLeaveButtonMixin:Update on UPDATE_BONUS_ACTIONBAR,
--             UPDATE_MULTI_CAST_ACTIONBAR, UNIT_ENTERED_VEHICLE, UNIT_EXITED_VEHICLE and
--             VEHICLE_UPDATE: SetShown(isInEditMode or (CanExitVehicle() and
--             ActionBarController_GetCurrentActionBarState() == LE_ACTIONBAR_STATE_MAIN)).
--   placed    on EVERY show and hide (EditModeVehicleLeaveButtonSystem_OnShow/_OnHide ->
--             EditModeManagerFrame:UpdateActionBarLayout -> UpdateBottomActionBarPositions): in its
--             default position the button is cleared and anchored again, in Forever BOTTOMLEFT on
--             MainActionBar; also whenever another bottom bar shows or hides, in combat too.
--   click     UnitOnTaxi("player") and TaxiRequestEarlyLanding() (then Disable and a locked
--             highlight) or VehicleExit().
-- BoroUI's bars leave MainActionBar where Blizzard has it and only carry its buttons away, so the
-- leave button hung in the air there. Moving Blizzard's button is not safe: it is placed again on
-- every show, so BoroUI would have to follow each time (a hook on the button, or SetPoint behind
-- Blizzard's back in combat), and a field or hook on it would run VehicleExit tainted.
-- So BoroUI brings its OWN button and leaves Blizzard's alone: a plain button (not protected, so
-- it may show, hide and move in combat) whose click calls the same two functions. Neither is
-- protected (warcraft.wiki.gg, World of Warcraft API: no tag on VehicleExit and
-- TaxiRequestEarlyLanding; Blizzard calls VehicleExit from the unit menu and a key binding too).
-- Blizzard's button is touched exactly once, out of combat: SetParent into a hidden frame of
-- BoroUI, so it never shows beside BoroUI's. No field in its table, no script, no hook, none of
-- its Lua methods; it keeps running its own events. Switched off (skin "VehicleLeave"): nothing
-- of this exists and Blizzard's button is as it was.
-- The look: an action button tile (dark plate, light edge) with a sign of BoroUI's own, an arrow
-- down onto a line, in gold with an amber ring: the one glowing thing while it is there (Glut
-- rule). Under the pointer the plate lifts, pressed the sign sinks; after "request stop" it rests
-- in ash until the client answers.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain

local V = {}
ns.VehicleLeaveSkin = V

V.SIZE = 38
V.ID = "VehicleLeave"
-- Left of BoroUI's bar 1 (bottom centre, twelve buttons of 38 with 4 between: 500 wide).
V.DEFAULT = { "BOTTOMRIGHT", "BOTTOM", -258, 40 }
V.EVENTS = { "UPDATE_BONUS_ACTIONBAR", "UPDATE_MULTI_CAST_ACTIONBAR", "VEHICLE_UPDATE", "PLAYER_ENTERING_WORLD" }
-- Unit events only for the player (the client filters; in a raid they come for every member).
V.UNIT_EVENTS = { "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" }
-- The sign, 18 x 23 around the button's centre: { x, y, w, h } from its top left.
local SIGN_W, SIGN_H = 18, 23
local SIGN = {
    { 7, 0, 4, 10 },                                                   -- stem
    { 1, 10, 16, 2 }, { 3, 12, 12, 2 }, { 5, 14, 8, 2 }, { 7, 16, 4, 2 },  -- head
    { 0, 21, 18, 2 },                                                  -- ground
}

local button, plate, wash, sign, parking
local shown, requested, over, down = false, false, false, false

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

local function onTaxi()
    if type(UnitOnTaxi) ~= "function" then return false end
    local t = UnitOnTaxi("player")
    return IsPlain(t) and t == true
end

-- Blizzard's own condition. A value that is not plain cannot be tested: the button then shows
-- (a click that leads nowhere is better than no way out).
local function canLeave()
    if type(CanExitVehicle) ~= "function" then return false end
    local can = CanExitVehicle()
    if can == nil then return false end
    if IsPlain(can) and not can then return false end
    local state, main = rawget(_G, "ActionBarController_GetCurrentActionBarState"), rawget(_G, "LE_ACTIONBAR_STATE_MAIN")
    if type(state) == "function" and main ~= nil then
        local s = state()
        if IsPlain(s) and s ~= main then return false end
    end
    return true
end
V.CanLeave = canLeave

local function paint()
    local ink, ring, fill = C.gold, C.amber, Theme.grad.lift2
    if requested then
        ink, ring = C.dimmer, C.hairStrong
    elseif down then
        ink, fill = C.lite, Theme.grad.surfOn
    elseif over then
        ink, fill = C.lite, Theme.grad.lift3
    end
    plate:SetFill(fill)
    plate:SetRing(ring)
    wash:SetShown(over and not requested)
    local dy = (down and not requested) and -1 or 0
    sign:ClearAllPoints()
    sign:SetPoint("CENTER", button, "CENTER", 0, dy)
    for i = 1, #sign.blocks do sign.blocks[i]:SetVertexColor(ink[1], ink[2], ink[3], 1) end
end

local function tooltip(self)
    local tip = rawget(_G, "GameTooltip")
    if not usable(tip) then return end
    tip:SetOwner(self, "ANCHOR_RIGHT")
    if onTaxi() then
        local title, text = rawget(_G, "TAXI_CANCEL"), rawget(_G, "TAXI_CANCEL_DESCRIPTION")
        tip:SetText(type(title) == "string" and title or L("Landung anfordern"))
        tip:AddLine(type(text) == "string" and text or L("Landet beim nächsten Flugmeister."), C.inkSoft[1], C.inkSoft[2],
            C.inkSoft[3], true)
    else
        local title = rawget(_G, "LEAVE_VEHICLE")
        tip:SetText(type(title) == "string" and title or L("Fahrzeug verlassen"))
    end
    tip:Show()
end

-- The click, as Blizzard's OnClicked: on a flight the landing is asked for and the button rests
-- until the client's next update; otherwise the vehicle is left.
local function click()
    if requested then return end
    if onTaxi() then
        if type(TaxiRequestEarlyLanding) == "function" then TaxiRequestEarlyLanding() end
        requested = true
        paint()
    elseif type(VehicleExit) == "function" then
        VehicleExit()
    end
end

local function update()
    if not button then return end
    local on = canLeave()
    -- Blizzard enables its button again on every update while leaving is possible.
    if requested then
        requested = false
        if on then paint() end
    end
    if on ~= shown then
        shown = on
        if not on then over, down = false, false end
        button:SetShown(on)
        if on then paint() end
    end
end
V.Update = update

-- Blizzard's controller sets its bar state on the same events; once more one frame later, when
-- every handler of Blizzard's has run. One pass however many events arrive.
local pending = false
local function now()
    pending = false
    ns.Debug.Guard("Skin:VehicleLeave", update)
end
local function onEvent(_, event, unit)
    if (event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE") and IsPlain(unit) and unit ~= "player" then return end
    ns.Debug.Guard("Skin:VehicleLeave", update)
    if pending then return end
    pending = true
    C_Timer.After(0, now)
end

local function build()
    button = CreateFrame("Button", "BorometerVehicleLeave", UIParent)
    button:SetSize(V.SIZE, V.SIZE)
    button:SetFrameStrata("MEDIUM")
    button:Hide()
    plate = Theme:Plate(button, { radius = R.control, grad = Theme.grad.lift2, ring = C.amber, keepRing = true, lit = true })
    wash = Theme:Plate(button, { radius = R.control, fill = C.pickWash, ring = false, base = 1 })
    wash:SetShown(false)
    sign = CreateFrame("Frame", nil, button)
    sign:SetSize(SIGN_W, SIGN_H)
    sign:SetPoint("CENTER", button, "CENTER", 0, 0)
    sign.blocks = {}
    for i, b in ipairs(SIGN) do
        local t = sign:CreateTexture(nil, "ARTWORK")
        t:SetTexture(Theme.bar)
        t:SetSize(b[3], b[4])
        t:SetPoint("TOPLEFT", sign, "TOPLEFT", b[1], -b[2])
        sign.blocks[i] = t
    end
    button.searchText = L("Fahrzeug verlassen")
    button:SetScript("OnEnter", function(self)
        over = true
        paint()
        tooltip(self)
    end)
    button:SetScript("OnLeave", function()
        over, down = false, false
        paint()
        local tip = rawget(_G, "GameTooltip")
        if usable(tip) then tip:Hide() end
    end)
    button:SetScript("OnMouseDown", function() down = true paint() end)
    button:SetScript("OnMouseUp", function() down = false paint() end)
    button:SetScript("OnClick", click)
    paint()
    ns.Mover:Register(button, V.ID, V.DEFAULT, "Fahrzeug verlassen")
end

-- Blizzard's button out of sight: one widget call, out of combat (the skin runs through
-- ns.Combat:Defer). Blizzard goes on showing and hiding it under the hidden parent.
local function park()
    local b = rawget(_G, "MainMenuBarVehicleLeaveButton")
    if parking or not usable(b) or type(b.SetParent) ~= "function" then return end
    parking = CreateFrame("Frame", nil, UIParent)
    parking:Hide()
    b:SetParent(parking)
end

function V.Parts() return button, plate, sign, wash, parking end  -- tests

local owner = ns.Perf.Tag({}, "Skins")
-- Asks the switch itself too: whoever calls this, switched off nothing is built or parked.
function V.Start()
    if V.on or not ns.Config:IsModuleEnabled("Skins") or not Skin:IsEnabled("VehicleLeave") then return end
    -- Without the client's functions (a client without vehicles) there is nothing to offer.
    if type(CanExitVehicle) ~= "function" or type(VehicleExit) ~= "function" then return end
    V.on = true
    build()
    park()
    for _, e in ipairs(V.EVENTS) do ns.Events:Register(e, owner, onEvent) end
    local units = CreateFrame("Frame")
    for _, e in ipairs(V.UNIT_EVENTS) do units:RegisterUnitEvent(e, "player") end
    units:SetScript("OnEvent", onEvent)
    update()
end
Skin:Register("VehicleLeave", nil, V.Start)
