local _, ns = ...

-- Action bars: which buttons get BoroUI's look and texts, and when they are looked over again.
-- Hookless: follows Blizzard's events one frame later; Blizzard's regions only out of combat.
local Skin = ns.Skin
local isWidget = Skin.IsWidget
local AS = ns.ActionButtonSkin

local AB = {}
ns.ActionBarSkin = AB

-- Blizzard's button name prefixes, plus stance, pet and possess bar.
AB.PREFIXES = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarLeftButton",
    "MultiBarRightButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button", "StanceButton",
    "PetActionButton", "PossessButton" }

local function cfg() return ns.Config:Get("actionbars") end

local function styleOne(b)
    if not AS.Usable(b) then return end
    AS.Style(b)
    Skin.ActionText(b)
    ns.ActionStateSkin.Prepare(b)
    ns.ActionCooldownSkin.Prepare(b)
end

-- Extra action button and zone ability (Retail only); their frame art is hidden by alpha.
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
    ns.ActionStateSkin.Sync()
end
function AB.Apply()
    if not AB.on then return end
    ns.Combat:Defer(full)
end

-- One pass per frame however many events arrive.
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
    ns.ActionStateSkin.Sync()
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
    ns.ActionStateSkin.Start()
    ns.ActionCooldownSkin.Start()
    local function slots() later() end
    local function everything() later("full") end
    for _, e in ipairs(SLOT_EVENTS) do ns.Events:Register(e, owner, slots) end
    for _, e in ipairs(FULL_EVENTS) do ns.Events:Register(e, owner, everything) end
    if rawget(_G, "ZoneAbilityFrame") or rawget(_G, "ExtraActionButton1") then
        for _, e in ipairs(EXTRA_EVENTS) do ns.Events:Register(e, owner, function() later("extras") end) end
    end
    ns.Events:Register("UPDATE_BINDINGS", owner, function() later("text") end)
    -- Blizzard writes the key texts anew when a gamepad comes or goes. pcall: an older client may not know the event.
    pcall(ns.Events.Register, ns.Events, "GAME_PAD_ACTIVE_CHANGED", owner, function() later("text") end)
    ns.Events:Register("ACTIONBAR_SHOWGRID", owner, function() AS.SetGrid(true) end)
    ns.Events:Register("ACTIONBAR_HIDEGRID", owner, function() AS.SetGrid(false) end)
    ns.Events:Register("PLAYER_REGEN_DISABLED", owner, function() AS.SetFight(true) end)
    ns.Events:Register("PLAYER_REGEN_ENABLED", owner, function() AS.SetFight(false) end)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", everything, owner)
    end
end)
