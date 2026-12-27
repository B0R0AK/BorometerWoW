local ns = BoroUI_NS

-- The addon tray's list on the page "Minimap": a row per button with its place and two
-- buttons to move it. Rows are made once and kept.
local TO = {}
ns.MinimapTrayOptions = TO

local ROW = 30

-- Places of a button.
local BUTTON = { { "tray", "In der Tasche" }, { "map", "An der Karte" }, { "hide", "Versteckt" } }
local ENTRY = { { "tray", "In der Tasche" }, { "hide", "Nur im Addon-Fach" } }

local function applyTray()
    local T = ns.MinimapTray
    if T and T.Ready and T:Ready() then T:ApplyModes() end
end

-- f: the page's frame; width: the card's inner width.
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
        -- Too wide: a dropdown instead.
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

-- The section "Addon-Tasche" of the page.
function TO.Section(s, f)
    local UI, Options = ns.UI, ns.MinimapOptions
    local function cfg() return ns.Config:Get("minimap") end
    local function getter(k) return function() return cfg()[k] end end
    local function setter(k) return function(v) cfg()[k] = v end end
    s.section("Addon-Tasche", "Knöpfe anderer Addons gesammelt; Rechtsklick auf die Karte öffnet sie")
    s.check("Addon-Tasche verwenden", getter("tray"), setter("tray"))
    s.reload()
    s.needs(getter("tray"))
    s.more(true)
    s.check("Bei Maus darüber öffnen", getter("trayHover"), setter("trayHover"))
    s.note("Zusätzlich zum Rechtsklick öffnet die Tasche, wenn der Mauszeiger kurz auf der Karte ruht.")
    s.row("Je Reihe", UI.Stepper(f, getter("trayColumns"), setter("trayColumns"), 2, 10, 1,
        function(v) return ("%d"):format(v) end, Options.Apply))
    s.check("Blizzards Addon-Fach einbeziehen", function() return cfg().trayCompartment ~= false end,
        setter("trayCompartment"), function() if ns.MinimapTray and ns.MinimapTray:Ready() then ns.MinimapTray:Scan() end end)
    s.note("Einträge aus Blizzards Addon-Fach erscheinen als Knöpfe; hat ein Addon schon einen Kartenknopf, steht es nur einmal da.")
    s.sub("Knöpfe der Tasche")
    Options.trayList = s.custom(TO.List(f, s.inner), 24)
    s.action("Alphabetisch sortieren", 190, "Vergisst die eigene Reihenfolge der Knöpfe",
        function()
            ns.MinimapTrayList.ResetOrder()
            Options.trayList:Refresh()
            applyTray()
        end)
    s.note("„An der Karte“ lässt einen Knopf, wo sein Addon ihn hinsetzt; „Versteckt“ blendet ihn ganz aus. Die Liste zeigt die Knöpfe, die die Tasche in dieser Sitzung gesehen hat.")
end
