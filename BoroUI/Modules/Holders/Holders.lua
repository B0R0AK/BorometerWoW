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
    { key = "chat", frame = "ChatFrame1", label = "Chat", point = "BOTTOMLEFT", noParent = true, fitSize = true,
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
}
M.SPECS = SPECS
for _, s in ipairs(SPECS) do H:Register(s) end

local function holdAll()
    for _, s in ipairs(SPECS) do
        if not s.addon or (C_AddOns and C_AddOns.IsAddOnLoaded(s.addon)) or _G[s.frame] then H:Hold(s) end
    end
end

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
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", function() H:Apply() end, M)
    end
    holdAll()
end

function M:OnDisable()
    ns.Debug.Print("Holders: Ausschalten wirkt nach /reload.")
end
