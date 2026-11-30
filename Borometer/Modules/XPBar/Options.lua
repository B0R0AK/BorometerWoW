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
    y = y - 38

    h = UI.FieldHead(panel, "Text")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 26
    row("Zeigen", choice({ { "always", "Immer" }, { "hover", "Beim Zeigen" }, { "off", "Aus" } }, "text"), y)
    y = y - 32
    row("Ort", choice({ { "inside", "Im Balken" }, { "outside", "Daneben" } }, "textPos"), y)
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
    y = y - 34
    local combat = UI.Check(panel, WIDTH - PAD * 2, "Im Kampf ausblenden",
        function() return cfg().hideInCombat end, function(v) cfg().hideInCombat = v end,
        function() Options:Refresh() apply() end)
    combat:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = combat
    y = y - 30
    local move = UI.Button(panel, "Verschieben", 120, function()
        panel:Hide()
        if ns.Hub then ns.Hub:ToggleMovers() end
    end)
    move:SetPoint("TOPLEFT", PAD, y)
    local note = Theme:Text(panel, nil, C.dimmer, "hint")
    note:SetPoint("LEFT", move, "RIGHT", 10, 0)
    note:SetText(L("oder im Edit Mode ziehen"))
    y = y - 30
    panel:SetHeight(-y + 16)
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
