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
    -- Title stays where Baganator puts it (tested 01.12.2026: moved to the left edge it lay under
    -- the character, warband and guild tabs, "Bags" read "gs").
    Skin.Window(frame, { scan = false, titleLeft = false })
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
    -- Category view (wish 01.12.2026, screenshot: gold section heads and labels, thick silver
    -- dividers). Read from Baganator's CategoryViews (Components.lua, BagLayout.lua) and
    -- ItemViewCommon/Layouts.lua: labels and section heads are buttons with a normal font object
    -- (GameFontNormal, gold), the section head has an arrow atlas; the divider is a texture with
    -- the "activities-divider" atlas. Gold stays for numbers and the choice (Glut rule).
    CategoryLabel = function(button)
        if type(button.SetNormalFontObject) == "function" then
            button:SetNormalFontObject(ns.Theme:FontObject("labelBold", "dim"))
        end
    end,
    CategorySectionHeader = function(button)
        if type(button.SetNormalFontObject) == "function" then
            button:SetNormalFontObject(ns.Theme:FontObject("headline", "text"))
        end
        if Skin.IsWidget(button.arrow) then Skin.Tint(button.arrow, ns.Theme.color.dim, true) end
    end,
    Divider = function(tex)
        local h = ns.Theme.color.hairStrong
        tex:SetTexture(ns.Theme.bar)
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(h[1], h[2], h[3], h[4] or 1)
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", 0, -1)
        tex:SetPoint("TOPRIGHT", 0, -1)
        tex:SetHeight(1)
    end,
    Dropdown = function(dd) Skin.Dropdown(dd) end,
    CheckBox = function(cb) Skin.CheckButton(cb) end,
    Slider = function(slider) if Skin.Slider then Skin.Slider(slider) end end,
    -- CornerWidget: item level and other corner texts keep Baganator's quality colours.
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
        ns.Debug.Print(L("Baganator nutzt den Skin \"%s\". Für das BoroUI-Design in Baganator "
            .. "unter Theme \"Blizzard\" wählen und neu laden."):format(tostring(current)))
        return
    end
    if type(api.GetAllFrames) == "function" then
        for _, details in ipairs(api.GetAllFrames()) do onRegion(details) end
    end
    api.RegisterListener(onRegion)
end)
