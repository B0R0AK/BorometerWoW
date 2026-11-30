local _, ns = ...
local L = ns.L

-- Baganator (third-party bag addon, also built for Forever: its TOC lists 16001).
-- Uses Baganator's public skin API: Baganator.API.Skins.RegisterListener reports every region
-- it creates with a regionType, GetAllFrames returns the ones created before we hooked in.
-- Baganator draws its own theme on top of its "blizzard" skin; on any other Baganator skin
-- (Dark, ElvUI, GW2 …) two styles would fight, so we stay out and say so once.
-- API read from Baganator 855 (API/Main.lua, Skins/Initialize.lua, Skins/Dark.lua).
local Skin = ns.Skin

-- Baganator's "blizzard" skin re-applies its transparency setting to these on every settings
-- change (UpdateButtonFrameVisuals). A post-hook on SetAlpha keeps them hidden.
local FRAME_ART = { "Bg", "TopTileStreaks", "NineSlice", "TitleBg", "BotLeftCorner", "BotRightCorner",
    "BottomBorder", "LeftBorder", "RightBorder", "TopRightCorner", "TopLeftCorner", "TopBorder" }
local busy = false
local function stayHidden(region, alpha)
    if busy or alpha == 0 then return end
    busy = true
    region:SetAlpha(0)
    busy = false
end

local function skinFrame(frame)
    Skin.Window(frame, { scan = false })
    for _, key in ipairs(FRAME_ART) do
        local region = frame[key]
        if Skin.IsWidget(region) and Skin.Once(region) then
            region:SetAlpha(0)
            hooksecurefunc(region, "SetAlpha", stayHidden)
        end
    end
end

local HANDLERS = {
    ButtonFrame = skinFrame,
    ItemButton = function(button) Skin.ItemSlot(button) end,
    Button = function(button) Skin.Button(button) end,
    IconButton = function(button) Skin.Button(button) end,
    SearchBox = function(box) Skin.EditBox(box) end,
    EditBox = function(box) Skin.EditBox(box) end,
    TabButton = function(tab) Skin.Tab(tab) end,
    TopTabButton = function(tab) Skin.Tab(tab) end,
    SideTabButton = function(tab) Skin.SideTab(tab) end,
    TrimScrollBar = function(bar) Skin.ScrollBar(bar) end,
    InsetFrame = function(inset) Skin.Inset(inset) end,
    -- CheckBox, Slider, Dropdown, CornerWidget, Divider: Baganator's own look stays.
}

local function onRegion(details)
    local handler = type(details) == "table" and HANDLERS[details.regionType]
    if handler and Skin.IsWidget(details.region) then
        ns.Debug.Guard("Skin:Baganator:" .. details.regionType, handler, details.region)
    end
end

Skin:Register("Baganator", "Baganator", function()
    local api = Baganator and Baganator.API and Baganator.API.Skins
    if type(api) ~= "table" or type(api.RegisterListener) ~= "function" then
        ns.Debug.Print("Baganator: Skin-Schnittstelle fehlt (Version zu alt?), Skin übersprungen.")
        return
    end
    local current = type(api.GetCurrentSkin) == "function" and api.GetCurrentSkin()
    if current and current ~= "blizzard" then
        ns.Debug.Print(L("Baganator nutzt den Skin \"%s\". Für das Borometer-Design in Baganator "
            .. "unter Theme \"Blizzard\" wählen und neu laden."):format(tostring(current)))
        return
    end
    if type(api.GetAllFrames) == "function" then
        for _, details in ipairs(api.GetAllFrames()) do onRegion(details) end
    end
    api.RegisterListener(onRegion)
end)
