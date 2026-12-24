local _, ns = ...

-- Which Blizzard frames get a Borometer holder (Core/Holder.lua).
local M = ns:NewModule("Holders")
local H = ns.Holder

local SPECS = {
    { key = "player", skipIf = function() return ns.Config:Get("ownframes").enabled end, frame = "PlayerFrame", label = "Spielerfenster", protected = true, point = "TOPLEFT",
        pos = { "TOPLEFT", "TOPLEFT", 260, -40 }, size = { 232, 100 } },
    { key = "target", skipIf = function() return ns.Config:Get("ownframes").enabled end, frame = "TargetFrame", label = "Zielfenster", protected = true, point = "TOPLEFT",
        pos = { "TOPLEFT", "TOPLEFT", 520, -40 }, size = { 232, 100 } },
    { key = "focus", skipIf = function() return ns.Config:Get("ownframes").enabled end, frame = "FocusFrame", label = "Fokusfenster", protected = true, point = "TOPLEFT",
        pos = { "TOPLEFT", "TOPLEFT", 520, -180 }, size = { 232, 100 } },
    { key = "meter", frame = "DamageMeter", label = "Damage Meter", addon = "Blizzard_DamageMeter", point = "TOPLEFT",
        pos = { "BOTTOMRIGHT", "BOTTOMRIGHT", -320, 200 }, size = { 280, 40 }, keepBox = true, fitSize = true, noHook = true, default = false },
    -- The chat's place in BoroUI's move mode.
    { key = "chat", frame = "ChatFrame1", label = "Chat", point = "BOTTOMLEFT", noParent = true, ownDrag = true, fitSize = true,
        posFromFrame = true, pos = { "BOTTOMLEFT", "BOTTOMLEFT", 32, 95 }, size = { 430, 120 },
        skipIf = function() return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Chattynator") end },
    { key = "buffs", skipIf = function() return ns.Config:Get("playerauras").enabled end, frame = "BuffFrame", label = "Buffs", addon = "Blizzard_BuffFrame", point = "TOPRIGHT",
        pos = { "TOPRIGHT", "TOPRIGHT", -240, -16 }, size = { 280, 44 } },
    { key = "debuffs", skipIf = function() return ns.Config:Get("playerauras").enabled end, frame = "DebuffFrame", label = "Debuffs", addon = "Blizzard_BuffFrame", point = "TOPRIGHT",
        pos = { "TOPRIGHT", "TOPRIGHT", -240, -130 }, size = { 280, 44 } },
    -- The micro menu.
    { key = "micromenu", frame = "MicroMenuContainer", label = "Mikromenü", addon = "Blizzard_MicroMenu", point = "BOTTOMRIGHT",
        -- Above Blizzard's bag bar, which sits in the bottom right corner.
        pos = { "BOTTOMRIGHT", "BOTTOMRIGHT", -8, 56 }, size = { 300, 40 } },
    -- Blizzard's bag bar, in the corner under the micro menu.
    { key = "bagbar", frame = "BagsBar", label = "Taschenleiste", addon = "Blizzard_MainMenuBarBagButtons",
        point = "BOTTOMRIGHT", pos = { "BOTTOMRIGHT", "BOTTOMRIGHT", -8, 8 }, size = { 240, 44 } },
    -- Small parts of Blizzard's screen. They stay where Blizzard keeps them (noParent); only their place
    -- follows the holder. No hook and no script on them (noHook): they are placed again after events. late: held once Edit Mode has put them where the player's layout wants them.
    { key = "loot", frame = "LootFrame", label = "Beutefenster", point = "TOPLEFT", noParent = true, noHook = true, fitSize = true,
        events = { "LOOT_OPENED" },
        -- With BoroUI's own loot window the handle in the move mode has that window's size.
        fitFrame = function() return ns.Loot.Frame() end,
        posFromFrame = true, late = true, pos = { "TOPLEFT", "TOPLEFT", 16, -116 }, size = { 220, 280 },
        -- "Open loot window at mouse" is the player's choice; then Blizzard places it.
        free = function() return GetCVarBool and GetCVarBool("lootUnderMouse") end },
    { key = "durability", frame = "DurabilityFrame", label = "Haltbarkeit", addon = "Blizzard_DurabilityFrame",
        point = "TOPRIGHT", noParent = true, noHook = true, fitSize = true, posFromFrame = true, late = true,
        events = { "UPDATE_INVENTORY_ALERTS" },
        pos = { "TOPRIGHT", "TOPRIGHT", -220, -260 }, size = { 60, 75 } },
    { key = "queue", frame = "QueueStatusButton", label = "Gruppensuche", addon = "Blizzard_QueueStatusFrame",
        point = "BOTTOMRIGHT", noParent = true, noHook = true, fitSize = true, posFromFrame = true, late = true,
        pos = { "BOTTOMRIGHT", "BOTTOMRIGHT", -310, 6 }, size = { 45, 45 } },
    { key = "control", frame = "LossOfControlFrame", label = "Kontrollverlust", point = "CENTER", noParent = true,
        noHook = true, fitSize = true, posFromFrame = true, late = true, pos = { "CENTER", "CENTER", 0, 0 }, size = { 256, 58 } },
    -- Breath, fatigue and feign death.
    { key = "timers", frame = "MirrorTimerContainer", label = "Dauerbalken", addon = "Blizzard_MirrorTimer", point = "TOP",
        noParent = true, noHook = true, fitSize = true, posFromFrame = true, late = true,
        pos = { "TOP", "TOP", 0, -120 }, size = { 210, 60 } },
    -- Pet and possess bar are protected (the game blocks moving them in combat): placed after combat.
    -- No hook and no script on them: that could taint the action bars (make the game block their buttons).
    { key = "petbar", frame = "PetActionBar", label = "Begleiterleiste", protected = true, point = "BOTTOM",
        noParent = true, noHook = true, fitSize = true, posFromFrame = true, late = true,
        pos = { "BOTTOM", "BOTTOM", 0, 216 }, size = { 330, 32 } },
    { key = "possessbar", frame = "PossessActionBar", label = "Besessenheitsleiste", protected = true, point = "BOTTOM",
        noParent = true, noHook = true, fitSize = true, posFromFrame = true, late = true,
        pos = { "BOTTOM", "BOTTOM", -240, 216 }, size = { 70, 32 } },
}
M.SPECS = SPECS
for _, s in ipairs(SPECS) do H:Register(s) end

-- ready: Edit Mode has applied the player's layout (its event came, or two seconds passed in the world).
local ready = false
local function holdAll()
    for _, s in ipairs(SPECS) do
        if (not s.late or ready) and (not s.addon or (C_AddOns and C_AddOns.IsAddOnLoaded(s.addon)) or _G[s.frame]) then
            H:Hold(s)
        end
    end
    -- The loot roll frames have their own way (LootRolls.lua).
    if ns.LootRollPlace then ns.LootRollPlace.Hold() end
end
M.HoldAll = holdAll  -- tests

function M:OnEnable()
    -- The damage meter leaves BoroUI's frame.
    local all = ns.Config:Get("holders")
    if not all.meterReleased then
        all.meterReleased = true
        if type(all.meter) == "table" then all.meter.enabled = false end
    end
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function()
        holdAll()
        H:Apply()
    end)
    ns.Events:Register("ADDON_LOADED", self, function() holdAll() end)
    local function late()
        ready = true
        holdAll()
    end
    ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", self, function() ns.Scheduler:After(0, late) end)
    ns.Events:Register("PLAYER_ENTERING_WORLD", late, function() ns.Scheduler:After(2, late) end)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", function() H:Apply() end, M)
        -- One frame later: Edit Mode shows its boxes while it opens.
        EventRegistry:RegisterCallback("EditMode.Enter", function() ns.Scheduler:After(0, function() H:QuietBoxes() end) end, M)
    end
    holdAll()
end

function M:OnDisable()
    ns.Debug.Print("Holders: Ausschalten wirkt nach /reload.")
end
