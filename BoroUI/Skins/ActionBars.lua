local _, ns = ...

-- Action bars (Blizzard_ActionBar, Forever 1.60.1; redesign 02.12.2026): which buttons get
-- BoroUI's look (Skins/ActionButton.lua) and texts (Skins/ActionText.lua), and when they are
-- looked over again. Layout stays with Edit Mode or with BoroUI's own arrangement
-- (Modules/ActionBars).
-- Hookless: Blizzard's updates are followed by the events that cause them, one frame later, so
-- Blizzard's own handler has run first:
--   slots (filled, emptied, paged)   ACTIONBAR_SLOT_CHANGED, ACTIONBAR_PAGE_CHANGED,
--                                    UPDATE_BONUS_ACTIONBAR, UPDATE_SHAPESHIFT_FORM(S), PET_BAR_UPDATE,
--                                    UPDATE_VEHICLE_ACTIONBAR, UPDATE_OVERRIDE_ACTIONBAR
--   a spell on the pointer           ACTIONBAR_SHOWGRID, ACTIONBAR_HIDEGRID (every slot shows)
--   key bindings                     UPDATE_BINDINGS (Blizzard's UpdateHotkeys anchors and sets the text)
--   bar art and button art           PLAYER_ENTERING_WORLD, EDIT_MODE_LAYOUTS_UPDATED, leaving Edit Mode
--                                    (UpdateButtonArt sets the pushed atlas again)
-- Everything that touches Blizzard's regions waits for the end of combat; only BoroUI's own
-- textures (the wells of empty slots) follow in combat too.
local Skin = ns.Skin
local isWidget = Skin.IsWidget
local AS = ns.ActionButtonSkin

local AB = {}
ns.ActionBarSkin = AB

-- ActionButtonUtil.ActionBarButtonNames (Shared/ActionButtonUtil.lua) plus stance, pet and
-- possess bar (ActionBarMixin:ActionBar_OnLoad names them).
AB.PREFIXES = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarLeftButton",
    "MultiBarRightButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button", "StanceButton",
    "PetActionButton", "PossessButton" }

local function cfg() return ns.Config:Get("actionbars") end

local function styleOne(b)
    if not AS.Usable(b) then return end
    AS.Style(b)
    Skin.ActionText(b)
end

-- Extra action button and zone ability (Retail; Forever has neither: ActionButtonUtil.
-- IsExtraActionButtonDisabled, Blizzard_ZoneAbility loads for mainline only). Their large frame
-- art ("style") is a texture Blizzard shows and hides itself; alpha survives that.
local function extras()
    local art = cfg().extraArt ~= false and 1 or 0
    local extra = rawget(_G, "ExtraActionButton1")
    if AS.Usable(extra) then
        styleOne(extra)
        if isWidget(extra.style) then extra.style:SetAlpha(art) end
    end
    local zone = rawget(_G, "ZoneAbilityFrame")
    if AS.Usable(zone) then
        if isWidget(zone.Style) then zone.Style:SetAlpha(art) end
        local box = zone.SpellButtonContainer
        if AS.Usable(box) and type(box.GetChildren) == "function" then
            for _, child in ipairs({ box:GetChildren() }) do
                if AS.Usable(child) and isWidget(child.Icon) then styleOne(child) end
            end
        end
    end
end

-- Every button there is, styled or styled again. Out of combat.
local function full()
    for _, prefix in ipairs(AB.PREFIXES) do
        for i = 1, 12 do
            local b = rawget(_G, prefix .. i)
            if isWidget(b) then ns.Debug.Guard("Skin:ActionBars", styleOne, b) end
        end
    end
    ns.Debug.Guard("Skin:ActionBars:extras", extras)
    -- The main bar's frame art (Edit Mode can also hide it per bar).
    local main = rawget(_G, "MainActionBar")
    if isWidget(main) then Skin.Hide(main.BorderArt) end
    AS.Slots()
end
function AB.Apply()
    if not AB.on then return end
    ns.Combat:Defer(full)
end

-- One pass per frame however many events arrive; what is wanted adds up until the pass runs.
local pending, want = false, {}
local function pass()
    pending = false
    local f, t, x = want.full, want.text, want.extras
    want.full, want.text, want.extras = nil, nil, nil
    if f then
        AB.Apply()
    else
        if t then Skin.ApplyActionText() end
        if x then ns.Combat:Defer(ns.Debug.Guard, "Skin:ActionBars:extras", extras) end
    end
    AS.Slots()
end
local function later(kind)
    if kind then want[kind] = true end
    if pending then return end
    pending = true
    C_Timer.After(0, pass)
end
AB.Later = later

local SLOT_EVENTS = { "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
    "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS", "PET_BAR_UPDATE", "UPDATE_VEHICLE_ACTIONBAR",
    "UPDATE_OVERRIDE_ACTIONBAR" }
local FULL_EVENTS = { "PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED" }
-- Zone ability buttons come from a pool when the zone grants an ability.
local EXTRA_EVENTS = { "SPELLS_CHANGED", "ZONE_CHANGED_NEW_AREA", "UPDATE_EXTRA_ACTIONBAR" }

local owner = ns.Perf.Tag({}, "Skins")
Skin:Register("ActionBars", "Blizzard_ActionBar", function()
    AB.on = true
    full()
    local function slots() later() end
    local function everything() later("full") end
    for _, e in ipairs(SLOT_EVENTS) do ns.Events:Register(e, owner, slots) end
    for _, e in ipairs(FULL_EVENTS) do ns.Events:Register(e, owner, everything) end
    if rawget(_G, "ZoneAbilityFrame") or rawget(_G, "ExtraActionButton1") then
        for _, e in ipairs(EXTRA_EVENTS) do ns.Events:Register(e, owner, function() later("extras") end) end
    end
    ns.Events:Register("UPDATE_BINDINGS", owner, function() later("text") end)
    ns.Events:Register("ACTIONBAR_SHOWGRID", owner, function() AS.SetGrid(true) end)
    ns.Events:Register("ACTIONBAR_HIDEGRID", owner, function() AS.SetGrid(false) end)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", everything, owner)
    end
end)
