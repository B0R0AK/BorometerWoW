local _, ns = ...

-- Which Blizzard frames get a Borometer frame (Core/Holder.lua): unit frames, damage meter,
-- buffs and debuffs. Each is held once its owner addon has loaded.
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
    -- Added 01.12.2026 (wish: "Chat kommt auch ins Boroui"): the chat's place in BoroUI's move mode.
    -- ChatFrame1 keeps its parent (dock and docked windows hang on it); its size stays Blizzard's
    -- grip, its Edit Mode box goes. Not with Chattynator, which draws its own chat.
    { key = "chat", frame = "ChatFrame1", label = "Chat", point = "BOTTOMLEFT", noParent = true, fitSize = true,
        posFromFrame = true, pos = { "BOTTOMLEFT", "BOTTOMLEFT", 32, 95 }, size = { 430, 120 },
        skipIf = function() return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Chattynator") end },
    { key = "buffs", skipIf = function() return ns.Config:Get("playerauras").enabled end, frame = "BuffFrame", label = "Buffs", addon = "Blizzard_BuffFrame", point = "TOPRIGHT",
        pos = { "TOPRIGHT", "TOPRIGHT", -240, -16 }, size = { 280, 44 } },
    { key = "debuffs", skipIf = function() return ns.Config:Get("playerauras").enabled end, frame = "DebuffFrame", label = "Debuffs", addon = "Blizzard_BuffFrame", point = "TOPRIGHT",
        pos = { "TOPRIGHT", "TOPRIGHT", -240, -130 }, size = { 280, 44 } },
    -- Added 30.11.2026: the micro menu in a Borometer frame.
    { key = "micromenu", frame = "MicroMenuContainer", label = "Mikromenü", addon = "Blizzard_MicroMenu", point = "BOTTOMRIGHT",
        -- Above Blizzard's bag bar, which sits in the bottom right corner (tested 01.12.2026: on
        -- the corner itself the bag bar lay over it).
        pos = { "BOTTOMRIGHT", "BOTTOMRIGHT", -8, 56 }, size = { 300, 40 } },
    -- Added 01.12.2026 (wish: "Taschenleiste auch durch BoroUI übernehmen"): Blizzard's bag bar in a
    -- BoroUI frame, in the corner under the micro menu; moved with /boro unlock, its Edit Mode box
    -- goes (Core/Holder.lua).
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
    -- The damage meter leaves BoroUI's frame (01.12.2026): held, Blizzard's meter code ran tainted
    -- ("attempt to compare field 'specIconID' (a secret number value, while execution tainted by
    -- 'BoroUI')" in Edit Mode and in its row list) even without hooks on the meter. Its place is
    -- Edit Mode's again; switched on once more under Blizzard-Rahmen it is held as before. Done
    -- once per profile. (The error stayed: the layout still named BorometerHolder_meter as the
    -- meter's anchor. Core/EditAnchors.lua repairs that, also after a drag of the held meter.)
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
