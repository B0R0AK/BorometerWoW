local _, ns = ...
local L = ns.L

-- /bm frames: player, target and target-of-target frames. Applies live, out of combat.
local Options = {}
ns.UnitFrameOptions = Options
local Theme = ns.Theme
local C = Theme.color

local WIDTH, PAD, COL = 520, 16, 166
local panel, controls

local function cfg() return ns.Config:Get("unitframes") end
local function apply() if ns.UnitFrames then ns.UnitFrames:Apply() end end

local FRAMES = { { "player", "Spieler" }, { "target", "Ziel" }, { "tot", "Ziel des Ziels" } }
local SWITCHES = { { "classColor", "Leben in Klassenfarbe" }, { "portrait", "Porträt" }, { "name", "Name" },
    { "level", "Stufe" } }

local function build()
    local UI = ns.UI
    panel = UI.Dialog("Einheitenfenster", "Spieler, Ziel, Ziel des Ziels", WIDTH, 100)
    controls = {}
    local y = -46 - 12
    local style = UI.Check(panel, WIDTH - PAD * 2, "Borometer-Rahmen (Blizzards Rahmen und Porträtring aus)",
        function() return cfg().style end, function(v) cfg().style = v end,
        function() Options:Refresh() apply() end)
    style:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = style
    y = y - 34
    local top = y
    for i, f in ipairs(FRAMES) do
        local x, fy = PAD + (i - 1) * COL, top
        local h = UI.FieldHead(panel, f[2])
        h:SetPoint("TOPLEFT", x, fy)
        fy = fy - 24
        for _, sw in ipairs(SWITCHES) do
            local key, opt = f[1], sw[1]
            if cfg()[key][opt] ~= nil then
                local c = UI.Check(panel, COL - 8, sw[2],
                    function() return cfg()[key][opt] end, function(v) cfg()[key][opt] = v end,
                    function() Options:Refresh() apply() end)
                c:SetPoint("TOPLEFT", x, fy)
                controls[#controls + 1] = c
                fy = fy - 24
            end
        end
        y = math.min(y, fy)
    end
    local note = Theme:Text(panel, nil, C.dimmer, "hint")
    note:SetPoint("TOPLEFT", PAD, y - 8)
    note:SetPoint("RIGHT", panel, "RIGHT", -PAD, 0)
    note:SetWordWrap(true)
    note:SetJustifyH("LEFT")
    note:SetText(L("Klassenfarbe nur bei Spielern; ist die Klasse im Kampf geheim, bleibt Blizzards Grün. "
        .. "Position und Größe: Edit Mode. Änderungen im Kampf wirken nach dem Kampf. "
        .. "Rahmen ausschalten: Blizzards Balken kommen nach /reload ganz zurück."))
    panel:SetHeight(-y + 60)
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
    ns.Settings:Toggle("unitframes")
end
