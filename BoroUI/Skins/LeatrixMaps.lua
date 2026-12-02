local _, ns = ...

-- Leatrix Maps (wish 30.11.2026). Its current source is not public, so this works from the
-- screenshot of 01.12.2026 and the known structure of Leatrix addons: the options window is the
-- global LeaMapsGlobalPanel (in UISpecialFrames, closed with Escape), a plain frame with its own
-- dark texture, Blizzard check buttons, UIPanelButtons, a dropdown and the red close button.
-- Skin.Window strips its own textures and walks the controls. Side panels of single options are
-- other LeaMaps* frames in UISpecialFrames; they are styled when they first show up.
-- The map: with Leatrix' "simple map frame" the title bar is gone. The world map skin sees that
-- on every paint and starts its card at the navigation bar (Skins/WorldMap.lua, `simple`); this
-- file sets no script on the map.
local Skin = ns.Skin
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

Skin:Register("LeatrixMaps", "Leatrix_Maps", function()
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
