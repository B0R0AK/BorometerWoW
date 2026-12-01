local _, ns = ...
local L = ns.L

-- /bm minimap: shape and Blizzard's small buttons. Shape and switches apply live; the head band
-- and the addon tray are built once and switch after /reload. Size and position of the minimap
-- stay with Blizzard's Edit Mode.
local Options = {}
ns.MinimapOptions = Options
local Theme = ns.Theme
local C = Theme.color

local WIDTH, PAD = 420, 16
local panel, controls

local function cfg() return ns.Config:Get("minimap") end
local function apply()
    local m = ns:GetModule("Minimap")
    if m and m.Apply and m:IsEnabled() then m:Apply() end
end

local SWITCHES = {
    { "zone", "Zonenname" }, { "clock", "Uhr" }, { "calendar", "Kalender" },
    { "tracking", "Lupe (Verfolgung)" }, { "compartment", "Addon-Fach (Zahl)" },
    { "zoom", "Zoom-Knöpfe (+ / –)" }, { "diel", "Tag / Nacht (Sonne, Mond)" },
}

local function build()
    local UI = ns.UI
    panel = UI.Dialog("Minimap", "Form und Knöpfe", WIDTH, 100)
    controls = {}
    local y = -46 - 12
    local pending  -- line of a short switch alone in the left half

    local h = UI.FieldHead(panel, "Form")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 24
    local shape = UI.Choice(panel, { { "square", "Quadrat" }, { "43", "4:3" }, { "169", "16:9" }, { "21", "2:1" },
        { "219", "21:9" } },
        function() return cfg().shape end, function(v) cfg().shape = v end, apply)
    shape:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = shape
    y = y - 38

    h = UI.FieldHead(panel, "Kopfleiste")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 24
    for _, sw in ipairs(SWITCHES) do
        local key = sw[1]
        local c = UI.Check(panel, WIDTH - PAD * 2, sw[2],
            function() return cfg().show[key] ~= false end,
            function(v) cfg().show[key] = v end,
            function()
                Options:Refresh()
                apply()
            end)
        c:SetPoint("TOPLEFT", PAD, y)
        controls[#controls + 1] = c
        y = y - 24
    end
    y = y - 6

    h = UI.FieldHead(panel, "Aufbau")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 24
    for _, sw in ipairs({ { "head", "Kopfleiste über der Karte" }, { "tray", "Addon-Tasche (Rechtsklick)" } }) do
        local key = sw[1]
        local start = cfg()[key]
        local c = UI.Check(panel, WIDTH - PAD * 2, sw[2],
            function() return cfg()[key] end,
            function(v) cfg()[key] = v end,
            function() Options:Refresh() end)
        c.Refresh0 = c.Refresh
        function c:Refresh() self:Refresh0(cfg()[key] ~= start and "nach /reload" or nil) end
        c:SetPoint("TOPLEFT", PAD, y)
        controls[#controls + 1] = c
        y = y - 24
    end
    local knob = UI.Check(panel, WIDTH - PAD * 2, "BoroUI-Knopf auf der Karte (ziehen zum Verschieben)",
        function() return cfg().button ~= false end,
        function(v) cfg().button = v end,
        function()
            Options:Refresh()
            if ns.MinimapButton then ns.MinimapButton:Apply() end
        end)
    knob:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = knob
    y = y - 28
    local reset = UI.Button(panel, "Knopf an den Rand", 150, function()
        if ns.MinimapButton then ns.MinimapButton:Reset() end
    end)
    reset:SetPoint("TOPLEFT", PAD, y)
    y = y - 40

    -- More settings (30.11.2026): look of the card, map behaviour, clock, addon tray.
    local LABEL_W = 150
    local function getter(k) return function() return cfg()[k] end end
    local function setter(k) return function(v) cfg()[k] = v end end
    local function onChange() Options:Refresh() apply() end
    local function section(text)
        pending = nil
        local hd = UI.FieldHead(panel, text)
        hd:SetPoint("TOPLEFT", PAD, y)
        y = y - 26
    end
    local function row(label, control)
        pending = nil
        local fs = Theme:Text(panel, nil, C.inkSoft, "label")  -- field labels in soft ink, as on the settings pages
        fs:SetPoint("TOPLEFT", PAD, y - 5)
        fs:SetText(L(label))
        control:SetPoint("TOPLEFT", PAD + LABEL_W, y)
        controls[#controls + 1] = control
        y = y - 30
    end
    -- Short switches in pairs (wish 01.12.2026: use the width, as on the other pages).
    local function check(label, get, set, onChg)
        local short = #L(label) <= 30
        local half = math.floor((WIDTH - PAD * 2) / 2)
        local c = UI.Check(panel, short and half - 8 or WIDTH - PAD * 2, label, get, set,
            function() Options:Refresh() if onChg then onChg() else apply() end end)
        if pending and short then
            c:SetPoint("TOPLEFT", PAD + half, pending)
            pending = nil
        else
            c:SetPoint("TOPLEFT", PAD, y)
            pending = short and y or nil
            y = y - 24
        end
        controls[#controls + 1] = c
    end
    local function px(v) return ("%d\194\160px"):format(v) end
    local function pt(v) return ("%s pt"):format((v % 1 == 0) and ("%d"):format(v) or ("%.1f"):format(v)) end
    local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
    local function fontChoices()
        local out = { { "display", "Überschrift (Anton)" }, { "body", "Textschrift" } }
        for _, f in ipairs(ns.Look:FontChoices()) do if f[1] ~= "borometer" then out[#out + 1] = f end end
        return out
    end

    section("Eigener Rahmen")
    local startTake = cfg().takeover
    local take = UI.Check(panel, WIDTH - PAD * 2, "Minimap in BoroUIs Rahmen (Größe und Ort unabhängig vom Edit Mode)",
        function() return cfg().takeover end, function(v) cfg().takeover = v end,
        function() Options:Refresh() end)
    take.Refresh0 = take.Refresh
    function take:Refresh() self:Refresh0(cfg().takeover ~= startTake and L("nach /reload") or nil) end
    take:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = take
    y = y - 26
    row("Größe der Karte", UI.Stepper(panel, getter("mapSize"), setter("mapSize"), 120, 480, 10, px, onChange))
    row("Skalierung", UI.Stepper(panel, getter("mapScale"), setter("mapScale"), 0.5, 2, 0.05, pct, onChange))
    row("Symbole auf der Karte", UI.Stepper(panel, getter("iconScale"), setter("iconScale"), 0.6, 2, 0.05, pct, onChange))
    row("Maßstab der Karte", UI.Stepper(panel, getter("mapZoom"), setter("mapZoom"), 0, 5, 1,
        function(v) return v == 0 and L("Weit") or ("%s %d"):format(L("Zoom"), v) end, function()
            if Minimap.SetZoom then Minimap:SetZoom(ns.Config:Get("minimap").mapZoom or 0) end
        end))
    local mover = UI.Button(panel, "Verschieben", 120, function()
        if ns.Hub then ns.Hub:ToggleMovers() end
    end)
    mover:SetPoint("TOPLEFT", PAD + LABEL_W, y)
    y = y - 34
    y = y - 6

    section("Aussehen")
    row("Höhe der Kopfleiste", UI.Stepper(panel, getter("headHeight"), setter("headHeight"), 18, 40, 1, px, onChange))
    row("Kopfleiste", UI.Choice(panel, { { "band", "Metall" }, { "dark", "Dunkel" }, { "glass", "Glas" } },
        getter("headStyle"), setter("headStyle"), onChange))
    row("Akzentlinie", UI.Choice(panel, { { "none", "Aus" }, { "gold", "Gold" }, { "class", "Klasse" }, { "zone", "Zonenfarbe" } },
        getter("accentLine"), setter("accentLine"), onChange))
    row("Knöpfe im Kopf", UI.Choice(panel, { { "plates", "Auf Flächen" }, { "plain", "Schlicht" } },
        getter("headButtons"), setter("headButtons"), onChange))
    check("Zonenname verkleinern, statt ihn abzuschneiden", getter("zoneFit"), setter("zoneFit"))
    row("Schrift des Zonennamens", UI.Dropdown(panel, 200, fontChoices, getter("zoneFont"), setter("zoneFont"), onChange,
        function(k) return ns.Look:FontPath(k) end))
    row("Zonenname", UI.Choice(panel, { { "side", "Neben den Knöpfen" }, { "center", "Mittig" } },
        getter("zoneAlign"), setter("zoneAlign"), onChange))
    row("Größe des Zonennamens", UI.Stepper(panel, getter("zoneSize"), setter("zoneSize"), 10, 24, 0.5, pt, onChange))
    row("Farbe des Zonennamens", UI.Choice(panel, { { "pvp", "PvP-Farbe" }, { "text", "Hell" }, { "accent", "Akzent" } },
        getter("zoneColor"), setter("zoneColor"), onChange))
    row("Schrift der Uhr", UI.Dropdown(panel, 200, fontChoices, getter("clockFont"), setter("clockFont"), onChange,
        function(key) return ns.Look:FontPath(key) end))
    row("Größe der Uhr", UI.Stepper(panel, getter("clockSize"), setter("clockSize"), 9, 20, 0.5, pt, onChange))
    row("Rahmenfarbe", UI.Choice(panel, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        getter("borderColor"), setter("borderColor"), onChange))
    row("Deckkraft", UI.Stepper(panel, getter("cardAlpha"), setter("cardAlpha"), 0.2, 1, 0.05, pct, onChange))
    y = y - 6

    section("Knöpfe")
    row("Kopfleiste", UI.Choice(panel, { { "top", "Über der Karte" }, { "bottom", "Unter der Karte" } },
        getter("headPos"), setter("headPos"), onChange))
    check("Gespiegelt (Zone rechts, Uhr und Kalender links)", getter("headMirror"), setter("headMirror"))
    row("Größe der Knöpfe", UI.Stepper(panel, getter("headItemScale"), setter("headItemScale"), 0.6, 1.6, 0.05, pct, onChange))
    row("Post- und Handwerkssymbol", UI.Choice(panel, { { "TOPLEFT", "Oben links" }, { "TOPRIGHT", "Oben rechts" },
        { "BOTTOMLEFT", "Unten links" }, { "BOTTOMRIGHT", "Unten rechts" } }, getter("indicatorPos"), setter("indicatorPos"), onChange))
    y = y - 6

    section("Kampf und Instanzen")
    local MODES = { { "none", "Normal" }, { "fade", "Abdunkeln" }, { "hide", "Ausblenden" } }
    local mm0 = ns:GetModule("Minimap")
    local function situ() Options:Refresh() if mm0.SituationAlpha then mm0.SituationAlpha() end end
    row("Im Kampf", UI.Choice(panel, MODES, getter("combatMode"), setter("combatMode"), situ))
    row("In Dungeons und Raids", UI.Choice(panel, MODES, getter("instanceMode"), setter("instanceMode"), situ))
    row("Deckkraft beim Abdunkeln", UI.Stepper(panel, getter("combatAlpha"), setter("combatAlpha"), 0.1, 0.9, 0.05, pct, situ))
    y = y - 6

    section("Karte")
    check("Zoomen mit dem Mausrad", getter("wheelZoom"), setter("wheelZoom"))
    row("Automatisch herauszoomen", UI.Stepper(panel, getter("autoZoom"), setter("autoZoom"), 0, 60, 5,
        function(v) return v == 0 and L("Aus") or ("%d\194\160s"):format(v) end, onChange))
    check("Koordinaten unten auf der Karte", getter("coords"), setter("coords"))
    y = y - 6

    section("Uhr")
    local mm = ns:GetModule("Minimap")
    check("24-Stunden-Anzeige", function() return mm:GetClock("military") end,
        function(v) mm:SetClock("military", v) end, function() end)
    check("Ortszeit statt Serverzeit", function() return mm:GetClock("local") end,
        function(v) mm:SetClock("local", v) end, function() end)
    y = y - 6

    section("Addon-Tasche")
    row("Spalten", UI.Stepper(panel, getter("trayColumns"), setter("trayColumns"), 2, 10, 1,
        function(v) return ("%d"):format(v) end, onChange))
    row("Knopfgröße", UI.Stepper(panel, getter("traySize"), setter("traySize"), 20, 44, 2, px, onChange))
    y = y - 6
    panel:SetHeight(-y + 16)
    -- Fold-out sections like the other settings pages (wish 01.12.2026).
    ns.UI.Foldify(panel)
end

function Options:Refresh()
    if not panel then return end
    for _, c in ipairs(controls) do c:Refresh() end
end

-- As a page of the settings window (Settings.lua).
function Options:Frame()
    if not panel then build() end
    panel.OnPage = function() Options:Refresh() end
    return panel
end

function Options:Toggle()
    ns.Settings:Toggle("minimap")
end
