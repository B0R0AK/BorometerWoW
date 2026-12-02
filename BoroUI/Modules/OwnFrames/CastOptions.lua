local _, ns = ...
local L = ns.L

-- Card "Zauberleisten" of the unit frame page (Settings.lua, buildOwnFrames; tidied 02.12.2026):
-- which bars show, the designer, the place of each bar, the state colours.
local CL = ns.CastLayout

local function apply(s)
    if ns.CastBarModule then ns.CastBarModule:Apply() end
    local OF = ns.OwnFramesModule
    if OF and OF.ClassPower then OF.ClassPower.Apply() end
    if s then s.refresh() end
end

-- One choice for mode and side: below | above (at the frame) | free (on its own).
function CL.PlaceChoice(key)
    local p = CL.Place(key)
    return p.mode == "free" and "free" or (p.side == "above" and "above" or "below")
end
function CL.SetPlaceChoice(key, v)
    local p = CL.Place(key)
    if v == "free" then p.mode = "free" else p.mode, p.side = "attached", v end
end
CL.PLACE_CHOICES = { { "below", "Unter dem Fenster" }, { "above", "Über dem Fenster" }, { "free", "Eigenständig" } }

function CL.BuildOptions(s, f)
    local UI = ns.UI
    local selected = "player"
    local function cast() return CL.Config() end
    local function cg(k) return function() return cast()[k] end end
    local function cs(k) return function(v) cast()[k] = v end end
    local function px(v) return ("%d\194\160px"):format(v) end
    local function ap() apply(s) end
    s.section("Zauberleiste", "Am Fenster oder eigenständig; Zauber anderer laufen über Blizzards Zeitobjekte, auch im Kampf")
    s.check("Spieler", cg("player"), cs("player"), ap)
    s.check("Ziel", cg("target"), cs("target"), ap)
    s.check("Fokus", cg("focus"), cs("focus"), ap)
    s.check("Begleiter", cg("pet"), cs("pet"), ap)
    s.check("Boss (1–5)", cg("boss"), cs("boss"), ap)
    s.check("Alle Zauberleisten wie die des Spielers", function() return cast().shared ~= false end, cs("shared"), ap)
    s.check("Blizzards Zauberleiste des Spielers ausblenden", cg("hideBlizzardPlayer"), cs("hideBlizzardPlayer"), ap)
    local designer = s.button("Designer öffnen", 160, function() if ns.CastDesigner then ns.CastDesigner.Open(selected) end end)
    designer:SetHot(false)
    s.skip(32)
    s.note("Höhe, Zaubersymbol, Name, Restzeit, Funke, Schild und Latenz setzt der Designer, für alle Leisten gemeinsam oder je Leiste.")
    local choices = {}
    for _, k in ipairs(CL.KEYS) do choices[#choices + 1] = { k, CL.LABELS[k] } end
    s.row("Leiste", UI.Dropdown(f, 220, choices, function() return selected end, function(v) selected = v end,
        function() s.refresh() end))
    s.row("Lage", UI.Choice(f, CL.PLACE_CHOICES, function() return CL.PlaceChoice(selected) end,
        function(v) CL.SetPlaceChoice(selected, v) end, ap))
    s.row("Abstand zum Fenster", UI.Stepper(f, function() return CL.Place(selected).gap end,
        function(v) CL.Place(selected).gap = v end, -20, 60, 1, px, ap, { edit = true }))
    s.row("Breite (eigenständig)", UI.Stepper(f, function() return CL.Place(selected).width end,
        function(v) CL.Place(selected).width = v end, 40, 800, 1, px, ap, { edit = true }))
    s.button("Verschieben", 140, function() if ns.Hub then ns.Hub:ToggleMovers() end end)
    s.skip(32)
    s.note("Eigenständige Leisten haben einen eigenen Platz im Verschiebemodus (Rechtsklick: Breite, Höhe, Lage). Das Umstellen wirkt sofort, im Kampf erst danach.")

    s.section("Farben der Zauberleisten", "Je Zustand; nur das Spiel kennt im Kampf den Zustand, die Farbe setzt es selbst")
    local function color(state)
        return UI.ColorSwatch(f, function() return cast().colors[state] or CL.DEFAULT_COLORS[state] end, function(rgb)
            cast().colors[state] = rgb
        end, ap, function() return cast().colors[state] ~= nil end)
    end
    for _, st in ipairs(CL.STATES) do s.row(st[2], color(st[1])) end
    s.check("Kurz aufleuchten, wenn ein Zauber gelingt", function() return cast().flash ~= false end, cs("flash"), ap)
    s.button("Farben zurücksetzen", 170, function()
        wipe(cast().colors)
        ap()
    end)
    s.skip(34)
end
