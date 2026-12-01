local _, ns = ...
local L = ns.L

-- /bm xp: size, text, colour and ticks of the experience bar. Applies live.
local Options = {}
ns.XPBarOptions = Options
local Theme = ns.Theme
local C = Theme.color

local WIDTH, PAD = 460, 16
local panel, controls

local function cfg() return ns.Config:Get("xpbar") end
local function apply() if ns.XPBar then ns.XPBar:Apply() end end

local function row(label, control, y)
    local fs = Theme:Text(panel, nil, C.text, "label")
    fs:SetPoint("TOPLEFT", PAD, y - 4)
    fs:SetText(L(label))
    control:SetPoint("TOPLEFT", PAD + 110, y)
    controls[#controls + 1] = control
end

local function choice(choices, key)
    return ns.UI.Choice(panel, choices, function() return cfg()[key] end,
        function(v) cfg()[key] = v end, apply)
end

local function build()
    local UI = ns.UI
    panel = UI.Dialog("Erfahrungsbalken", "Größe, Text, Farbe", WIDTH, 100)
    controls = {}
    local y = -46 - 12

    local h = UI.FieldHead(panel, "Größe")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 26
    row("Breite", UI.Stepper(panel, function() return cfg().width end, function(v) cfg().width = v end,
        200, 1600, 20, function(v) return ("%d\194\160px"):format(v) end, apply), y)
    y = y - 30
    row("Höhe", UI.Stepper(panel, function() return cfg().height end, function(v) cfg().height = v end,
        6, 30, 2, function(v) return ("%d\194\160px"):format(v) end, apply), y)
    y = y - 30
    row("Ausrichtung", choice({ { "horizontal", "Waagerecht" }, { "vertical", "Senkrecht" } }, "orientation"), y)
    y = y - 38

    h = UI.FieldHead(panel, "Anzeige")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 26
    row("Balken zeigt", choice({ { "auto", "Automatisch" }, { "xp", "Erfahrung" }, { "rep", "Ruf" }, { "honor", "Ehre" } },
        "mode"), y)
    y = y - 30
    row("Zweiter Balken", choice({ { "none", "Keiner" }, { "rep", "Ruf" }, { "honor", "Ehre" } }, "secondBar"), y)
    y = y - 30
    row("Höhe des zweiten", UI.Stepper(panel, function() return cfg().secondHeight end, function(v) cfg().secondHeight = v end,
        2, 12, 1, function(v) return ("%d\194\160px"):format(v) end, apply), y)
    y = y - 32
    local tip = UI.Check(panel, WIDTH - PAD * 2, "Tooltip mit Erfahrung pro Stunde und Zeit bis zur Stufe",
        function() return cfg().tooltip end, function(v) cfg().tooltip = v end,
        function() Options:Refresh() end)
    tip:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = tip
    y = y - 34

    h = UI.FieldHead(panel, "Text")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 26
    row("Zeigen", choice({ { "always", "Immer" }, { "hover", "Beim Zeigen" }, { "off", "Aus" } }, "text"), y)
    y = y - 32
    row("Ort", UI.Dropdown(panel, 200, function()
        return { { "inside", "Im Balken" }, { "outside", "Daneben (zur Bildschirmmitte)" }, { "above", "Oben" },
            { "below", "Unten" }, { "left", "Links" }, { "right", "Rechts" } }
    end, function() return cfg().textPos end, function(v) cfg().textPos = v end, apply), y)
    y = y - 30
    local hint = Theme:Text(panel, nil, C.dimmer, "hint")
    hint:SetPoint("TOPLEFT", PAD + 110, y + 2)
    hint:SetText(L("Im Balken ab 14\194\160px Höhe, sonst daneben."))
    y = y - 20
    local x = PAD
    for _, sw in ipairs({ { "level", "Stufe" }, { "numbers", "Zahlen" }, { "percent", "Prozent" }, { "rested", "Erholt" } }) do
        local key = sw[1]
        local c = UI.Check(panel, 100, sw[2], function() return cfg().show[key] end,
            function(v) cfg().show[key] = v end, function() Options:Refresh() apply() end)
        c:SetPoint("TOPLEFT", x, y)
        controls[#controls + 1] = c
        x = x + 104
    end
    y = y - 34

    h = UI.FieldHead(panel, "Aussehen")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 26
    row("Farbe", choice({ { "glut", "Glut" }, { "class", "Klasse" }, { "classic", "Klassisch" } }, "color"), y)
    y = y - 32
    row("Teilstriche", choice({ { 0, "Keine" }, { 10, "10" }, { 20, "20" } }, "ticks"), y)
    y = y - 32
    row("Textur", UI.Dropdown(panel, 200, function()
        local out = { { "metal", "Metall" } }
        for _, c in ipairs(ns.Look:BarChoices()) do if c[1] ~= "gradient" then out[#out + 1] = c end end
        return out
    end, function() return cfg().texture end, function(v) cfg().texture = v end, apply), y)
    y = y - 32
    local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
    row("Deckkraft", UI.Stepper(panel, function() return cfg().plateAlpha end, function(v) cfg().plateAlpha = v end,
        0.2, 1, 0.05, pct, apply), y)
    y = y - 32
    row("Rahmenfarbe", choice({ { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } }, "borderColor"), y)
    y = y - 32
    local function flag(label, key)
        local c = UI.Check(panel, WIDTH - PAD * 2, label, function() return cfg()[key] end,
            function(v) cfg()[key] = v end, function() Options:Refresh() apply() end)
        c:SetPoint("TOPLEFT", PAD, y)
        controls[#controls + 1] = c
        y = y - 26
    end
    flag("Erholte Erfahrung im Balken zeigen", "restedBar")
    flag("Glühen am Ende der Füllung", "glow")
    y = y - 8

    h = UI.FieldHead(panel, "Schrift")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 26
    row("Schrift", UI.Dropdown(panel, 200, function()
        local out = { { "body", "Textschrift" }, { "display", "Überschrift (Anton)" } }
        for _, f in ipairs(ns.Look:FontChoices()) do if f[1] ~= "borometer" then out[#out + 1] = f end end
        return out
    end, function() return cfg().textFont end, function(v) cfg().textFont = v end, apply,
        function(k) return ns.Look:FontPath(k) end), y)
    y = y - 32
    row("Größe", UI.Stepper(panel, function() return cfg().textSize end, function(v) cfg().textSize = v end,
        0, 20, 0.5, function(v) return v == 0 and L("Automatisch") or ("%s pt"):format(v) end, apply), y)
    y = y - 32
    row("Rand der Schrift", choice({ { "shadow", "Schatten" }, { "outline", "Kontur" }, { "none", "Ohne" } },
        "textEdge"), y)
    y = y - 32
    row("Stufe", choice({ { "text", "Hell" }, { "accent", "Akzent" } }, "levelColor"), y)
    y = y - 32
    row("Prozent", choice({ { "accent", "Akzent" }, { "text", "Hell" } }, "percentColor"), y)
    y = y - 32
    row("Zahlen", choice({ { "full", "12.345" }, { "short", "12.3k" } }, "numberFormat"), y)
    y = y - 34

    h = UI.FieldHead(panel, "Höchststufe")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 26
    row("Dann zeigen", choice({ { "rep", "Beobachteten Ruf" }, { "hide", "Nichts" } }, "atMax"), y)
    y = y - 34
    local combat = UI.Check(panel, WIDTH - PAD * 2, "Im Kampf ausblenden",
        function() return cfg().hideInCombat end, function(v) cfg().hideInCombat = v end,
        function() Options:Refresh() apply() end)
    combat:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = combat
    y = y - 30
    local move = UI.Button(panel, "Verschieben", 120, function()
        if ns.Hub then ns.Hub:ToggleMovers() end
    end)
    move:SetPoint("TOPLEFT", PAD, y)
    local note = Theme:Text(panel, nil, C.dimmer, "hint")
    note:SetPoint("LEFT", move, "RIGHT", 10, 0)
    note:SetText(L("oder im Edit Mode ziehen"))
    y = y - 30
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
    ns.Settings:Toggle("xpbar")
end
