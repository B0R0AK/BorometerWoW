local _, ns = ...

-- The list of the addon tray on the page "Minimap", area "Knöpfe" (Paket 3, 02.12.2026): one row
-- per button the tray has seen this session, in the tray's order, with its place (in the tray,
-- outside at the map, hidden) and two buttons to move it. The rows follow the buttons the tray
-- knows (TrayList.lua), so the list grows on the page's next refresh; its card follows through
-- DynHeight. Rows are made once per button and kept.
local TO = {}
ns.MinimapTrayOptions = TO

local ROW = 30

-- Places of a button; an entry of Blizzard's compartment has no place of its own on the map.
local BUTTON = { { "tray", "In der Tasche" }, { "map", "An der Karte" }, { "hide", "Versteckt" } }
local ENTRY = { { "tray", "In der Tasche" }, { "hide", "Nur im Addon-Fach" } }

local function applyTray()
    local T = ns.MinimapTray
    if T and T.Ready and T:Ready() then T:ApplyModes() end
end

-- f: the page's frame (its Relayout follows a changed height); width: the card's inner width.
function TO.List(f, width)
    local UI, Theme, TL = ns.UI, ns.Theme, ns.MinimapTrayList
    local C = Theme.color
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(width, ROW)
    local rows = {}
    local none = Theme:Text(box, nil, C.dimmer, "hint")
    none:SetPoint("TOPLEFT", 0, -4)
    none:SetText(ns.L("Noch keine Knöpfe gesehen: die Addon-Tasche einmal öffnen."))
    local height = 24

    local function row(key)
        local r = rows[key]
        if r then return r end
        r = CreateFrame("Frame", nil, box)
        r:SetSize(width, ROW - 2)
        r.name = Theme:Text(r, nil, C.inkSoft, "label")
        r.name:SetPoint("LEFT", 0, 0)
        r.name:SetWidth(150)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        local choices = key:find("^comp:") and ENTRY or BUTTON
        r.place = UI.Choice(r, choices, function() return TL.Mode(key) end,
            function(v) TL.SetMode(key, v) end, applyTray)
        r.place:SetPoint("LEFT", 156, 0)
        -- Too wide beside the two buttons: a dropdown instead (UI.Choice).
        r.place:FitTo(width - 156 - 204)
        local function move(dir)
            return function()
                if TL.Move(key, dir) then
                    box:Refresh()
                    applyTray()
                end
            end
        end
        r.down = UI.Button(r, "Nach unten", 96, move(1))
        r.down:SetPoint("RIGHT", r, "RIGHT", 0, 0)
        r.up = UI.Button(r, "Nach oben", 96, move(-1))
        r.up:SetPoint("RIGHT", r.down, "LEFT", -4, 0)
        r.key = key
        rows[key] = r
        return r
    end

    function box:Refresh()
        for _, r in pairs(rows) do r:Hide() end
        local keys = TL.Keys()
        for i, key in ipairs(keys) do
            local r = row(key)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -(i - 1) * ROW)
            r.name:SetText(TL.Label(key))
            r.place:Refresh()
            r:Show()
        end
        none:SetShown(#keys == 0)
        local h = #keys == 0 and 24 or #keys * ROW
        box:SetHeight(h)
        if h ~= height then
            height = h
            if f.Relayout then f.Relayout() end
        end
    end
    function box:DynHeight() return height end
    box.rows = rows  -- tests
    return box
end
