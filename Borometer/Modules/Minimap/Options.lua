local _, ns = ...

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

    local h = UI.FieldHead(panel, "Form")
    h:SetPoint("TOPLEFT", PAD, y)
    y = y - 24
    local shape = UI.Choice(panel, { { "square", "Quadrat" }, { "43", "Rechteck 4:3" }, { "169", "Breit 16:9" } },
        function() return cfg().shape end, function(v) cfg().shape = v end, apply)
    shape:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = shape
    y = y - 32
    local mode = UI.Choice(panel, { { "mask", "Methode: Maske" }, { "size", "Größe (Test)" } },
        function() return cfg().shapeMode end, function(v) cfg().shapeMode = v end, apply)
    mode:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = mode
    y = y - 30
    local note = Theme:Text(panel, nil, C.dimmer, "hint")
    note:SetPoint("TOPLEFT", PAD, y + 4)
    note:SetPoint("RIGHT", panel, "RIGHT", -PAD, 0)
    note:SetWordWrap(true)
    note:SetJustifyH("LEFT")
    note:SetText("Maske: Karte oben und unten beschnitten, Addon-Symbole können im Streifen liegen. "
        .. "Größe: die Karte selbst wird niedriger; ob das Spiel sie verzerrt, bitte prüfen.")
    y = y - 40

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
    local knob = UI.Check(panel, WIDTH - PAD * 2, "Borometer-Knopf auf der Karte (ziehen zum Verschieben)",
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
    y = y - 30
    panel:SetHeight(-y + 16)
end

function Options:Refresh()
    if not panel then return end
    for _, c in ipairs(controls) do c:Refresh() end
end

function Options:Toggle()
    if not panel then build() end
    if panel:IsShown() then panel:Hide() return end
    panel:Show()
    self:Refresh()
end
