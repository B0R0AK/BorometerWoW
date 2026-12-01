local _, ns = ...

-- Leatrix Maps (wish 30.11.2026). Its current source is not public, so this works from the
-- screenshot of 01.12.2026 and the known structure of Leatrix addons: the options window is the
-- global LeaMapsGlobalPanel (in UISpecialFrames, closed with Escape), a plain frame with its own
-- dark texture, Blizzard check buttons, UIPanelButtons, a dropdown and the red close button.
-- Skin.Window strips its own textures and walks the controls. Side panels of single options are
-- other LeaMaps* frames in UISpecialFrames; they are styled when they first show up.
-- The map: with Leatrix' "simple map frame" the title bar is gone, but Borometer's card on
-- WorldMapFrame still covered it (an empty dark strip above the map). While the border frame
-- is not visible, the card starts at the navigation bar.
local Skin = ns.Skin
local Theme = ns.Theme
local isWidget = Skin.IsWidget

local function panels()
    local done = false
    for _, name in ipairs(type(UISpecialFrames) == "table" and UISpecialFrames or {}) do
        if type(name) == "string" and name:find("^LeaMaps") then
            local f = _G[name]
            if isWidget(f) then
                Skin.Window(f, { noTitle = true, strip = true })
                done = true
            end
        end
    end
    return done
end

-- Two cards on the map: the full one (Skins/Windows.lua) and one from the navigation bar down.
local trimmed
local function simple(map)
    local border = map.BorderFrame
    if not isWidget(border) then return false end
    if not border:IsShown() or border:GetAlpha() < 0.05 then return true end
    local title = border.TitleContainer
    return isWidget(title) and (not title:IsShown() or title:GetAlpha() < 0.05)
end

local function fitMap()
    local map = WorldMapFrame
    if not isWidget(map) or not isWidget(map.NavBar) then return end
    local full = Skin.MapPlate
    if not trimmed then
        local anchor = CreateFrame("Frame", nil, map)
        anchor:SetPoint("LEFT", map, "LEFT")
        anchor:SetPoint("RIGHT", map, "RIGHT")
        anchor:SetPoint("BOTTOM", map, "BOTTOM")
        anchor:SetPoint("TOP", map.NavBar, "TOP", 0, 2)
        trimmed = Theme:Plate(map, { anchor = anchor, radius = Theme.radius.surface, grad = Theme.grad.lift1,
            ring = false, lit = true })
    end
    local on = simple(map)
    trimmed:SetShown(on)
    if full then full:SetShown(not on) end
end

Skin:Register("LeatrixMaps", "Leatrix_Maps", function()
    if isWidget(WorldMapFrame) then
        WorldMapFrame:HookScript("OnShow", function()
            fitMap()
            C_Timer.After(0, fitMap)
        end)
        if WorldMapFrame:IsShown() then fitMap() end
    end
    -- The panels are built at login or on first open; look again whenever one could exist.
    local tries = 0
    local handle
    handle = ns.Scheduler:Every(2, function()
        tries = tries + 1
        ns.Debug.Guard("Skin:LeatrixMaps", panels)
        if tries >= 30 then ns.Scheduler:Cancel(handle) end
    end, Skin)
    panels()
end)
