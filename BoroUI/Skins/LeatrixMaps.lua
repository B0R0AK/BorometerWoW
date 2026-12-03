local _, ns = ...

-- Leatrix Maps: its options window and side panels as BoroUI windows.
-- Sets no script on the map.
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
