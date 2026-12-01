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
    { "level", "Stufe" }, { "text", "Lebenstext" } }
local LABEL_W, ROW = 150, 30

local function build()
    local UI = ns.UI
    panel = UI.Dialog("Einheitenfenster", "Spieler, Ziel, Ziel des Ziels", WIDTH, 100)
    controls = {}
    local y = -46 - 12
    -- One section head over the frame switches (cards, 01.12.2026: UI.Foldify splits the page by its
    -- section heads; the three frame names in one line are plain column titles, not heads).
    local first = UI.FieldHead(panel, "Rahmen je Fenster")
    first:SetPoint("TOPLEFT", PAD, y)
    y = y - 26
    local style = UI.Check(panel, WIDTH - PAD * 2, "BoroUI-Rahmen (Blizzards Rahmen und Porträtring aus)",
        function() return cfg().style end, function(v) cfg().style = v end,
        function() Options:Refresh() apply() end)
    style:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = style
    y = y - 34
    local top = y
    for i, f in ipairs(FRAMES) do
        local x, fy = PAD + (i - 1) * COL, top
        local h = Theme:Text(panel, nil, C.text, "labelBold")
        h:SetText(L(f[2]))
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
    y = y - 10
    local function getter(k) return function() return cfg()[k] end end
    local function setter(k) return function(v) cfg()[k] = v end end
    local function onChange() Options:Refresh() apply() end
    local function section(text)
        local h = UI.FieldHead(panel, text)
        h:SetPoint("TOPLEFT", PAD, y)
        y = y - 26
    end
    local function row(label, control)
        local fs = Theme:Text(panel, nil, C.inkSoft, "label")  -- field labels in soft ink, as on the settings pages
        fs:SetPoint("TOPLEFT", PAD, y - 5)
        fs:SetText(L(label))
        control:SetPoint("TOPLEFT", PAD + LABEL_W, y)
        controls[#controls + 1] = control
        y = y - ROW
    end
    local function pt(v) return ("%s pt"):format((v % 1 == 0) and ("%d"):format(v) or ("%.1f"):format(v)) end
    local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
    local function fontChoices()
        local out = { { "body", "Textschrift" }, { "display", "Überschrift (Anton)" } }
        for _, f in ipairs(ns.Look:FontChoices()) do if f[1] ~= "borometer" then out[#out + 1] = f end end
        return out
    end
    local function fontPreview(k) return ns.Look:FontPath(k) end

    section("Balken")
    row("Textur", UI.Dropdown(panel, 200, function() return ns.Look:BarChoices() end,
        getter("barTexture"), setter("barTexture"), onChange))
    row("Gegner und NPCs", UI.Choice(panel, { { "reaction", "Reaktion" }, { "accent", "Akzent" },
        { "blizzard", "Blizzard" } }, getter("npcColor"), setter("npcColor"), onChange))
    row("Kraft (Mana, Wut …)", UI.Choice(panel, { { "borometer", "Ruhig" }, { "blizzard", "Blizzard" } },
        getter("powerColor"), setter("powerColor"), onChange))
    y = y - 6

    section("Lebenstext")
    row("Anzeige", UI.Choice(panel, { { "blizzard", "Blizzard" }, { "numeric", "Zahl" }, { "percent", "Prozent" },
        { "both", "Beides" }, { "none", "Aus" } }, getter("text"), setter("text"), onChange))
    row("Schrift", UI.Dropdown(panel, 200, fontChoices, getter("textFont"), setter("textFont"), onChange, fontPreview))
    row("Größe", UI.Stepper(panel, getter("textSize"), setter("textSize"), 8, 16, 0.5, pt, onChange))
    row("Rand der Schrift", UI.Choice(panel, { { "outline", "Kontur" }, { "shadow", "Schatten" }, { "none", "Ohne" } },
        getter("textEdge"), setter("textEdge"), onChange))
    y = y - 6

    section("Namen")
    row("Schrift", UI.Dropdown(panel, 200, fontChoices, getter("nameFont"), setter("nameFont"), onChange, fontPreview))
    row("Größe", UI.Stepper(panel, getter("nameSize"), setter("nameSize"), 9, 18, 0.5, pt, onChange))
    row("Farbe", UI.Choice(panel, { { "text", "Hell" }, { "class", "Klasse" }, { "accent", "Akzent" } },
        getter("nameColor"), setter("nameColor"), onChange))
    y = y - 6

    section("Rahmen")
    row("Deckkraft", UI.Stepper(panel, getter("plateAlpha"), setter("plateAlpha"), 0.2, 1, 0.05, pct, onChange))
    row("Rahmenfarbe", UI.Choice(panel, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        getter("borderColor"), setter("borderColor"), onChange))
    local badge = UI.Check(panel, WIDTH - PAD * 2, "Stufe als Abzeichen", getter("badge"), setter("badge"), onChange)
    badge:SetPoint("TOPLEFT", PAD, y)
    controls[#controls + 1] = badge
    y = y - 30

    local note = Theme:Text(panel, nil, C.dimmer, "hint")
    note:SetPoint("TOPLEFT", PAD, y - 8)
    note:SetWidth(WIDTH - PAD * 2)
    note:SetWordWrap(true)
    note:SetJustifyH("LEFT")
    note:SetText(L("Klassenfarbe nur bei Spielern; ist die Klasse im Kampf geheim, bleibt Blizzards Grün. "
        .. "Position und Größe: Edit Mode. Änderungen im Kampf wirken nach dem Kampf. "
        .. "Rahmen ausschalten: Blizzards Balken kommen nach /reload ganz zurück."))
    local note2 = Theme:Text(panel, nil, C.dimmer, "hint")
    note2:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -6)
    note2:SetWidth(WIDTH - PAD * 2)
    note2:SetWordWrap(true)
    note2:SetJustifyH("LEFT")
    note2:SetText(L("Die Anzeige des Lebenstexts ist Blizzards Einstellung „Statustext“ und gilt auch für "
        .. "Gruppenfenster. Textur, Farben, Schriften und Rahmen gelten mit dem BoroUI-Rahmen."))
    panel:SetHeight(-y + 110)
    -- Sections as cards, like the other pages.
    UI.Foldify(panel)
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
