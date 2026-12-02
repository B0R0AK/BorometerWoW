local _, ns = ...
local L = ns.L

-- Cast bar cards of the unit frame page "Boro Frames" (Options/OwnFramesPage.lua): which bars show,
-- the designer, the place of each bar, the state colours.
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

-- Since the redesign of the page by window (02.12.2026, wish: "warum muss ich in mehreren Bereichen
-- klicken um Party Frames zu bearbeiten"): each window's area has its own card for its bar
-- (CL.BuildBarCard, `key` a bar key or a function giving one), the shared things (all like the
-- player's, the designer for all, the state colours) stand in the area "Zauberleisten"
-- (CL.BuildSharedOptions).
function CL.BuildBarCard(s, f, key, opts)
    opts = opts or {}
    local UI = ns.UI
    local function k() return type(key) == "function" and key() or key end
    local function cast() return CL.Config() end
    local function px(v) return ("%d\194\160px"):format(v) end
    local function ap() apply(s) end
    s.section(opts.title or "Zauberleiste", opts.note or "Am Fenster oder eigenständig mit eigenem Platz")
    if opts.choose then s.row(opts.choose[1], opts.choose[2]) end
    s.check("Zauberleiste zeigen", function() return cast()[k()] end, function(v) cast()[k()] = v end, ap)
    if k() == "player" and not opts.choose then
        s.check("Blizzards Zauberleiste ausblenden", function() return cast().hideBlizzardPlayer end,
            function(v) cast().hideBlizzardPlayer = v end, ap)
    end
    s.row("Lage", UI.Choice(f, CL.PLACE_CHOICES, function() return CL.PlaceChoice(k()) end,
        function(v) CL.SetPlaceChoice(k(), v) end, ap))
    s.row("Abstand zum Fenster", UI.Stepper(f, function() return CL.Place(k()).gap end,
        function(v) CL.Place(k()).gap = v end, -20, 60, 1, px, ap, { edit = true }))
    s.row("Breite, wenn eigenständig", UI.Stepper(f, function() return CL.Place(k()).width end,
        function(v) CL.Place(k()).width = v end, 40, 800, 1, px, ap, { edit = true }))
    s.action("Zauberleiste gestalten", 190, "Höhe, Symbol, Name, Restzeit, Funke und Latenz im Zauberleisten-Designer",
        function() if ns.CastDesigner then ns.CastDesigner.Open(k()) end end)
    s.note("Eigenständig: die Leiste bekommt einen eigenen Platz im Verschiebemodus (Rechtsklick: Breite, Höhe, Lage). Umstellen wirkt sofort, im Kampf erst danach.")
end

function CL.BuildSharedOptions(s, f)
    local UI = ns.UI
    local function cast() return CL.Config() end
    local function cs(k) return function(v) cast()[k] = v end end
    local function ap() apply(s) end
    s.section("Für alle Zauberleisten", "Zauber anderer laufen über Blizzards Zeitobjekte, auch im Kampf")
    s.check("Alle Zauberleisten sehen aus wie die des Spielers", function() return cast().shared ~= false end, cs("shared"), ap)
    s.check("Kurz aufleuchten, wenn ein Zauber gelingt", function() return cast().flash ~= false end, cs("flash"), ap)
    s.action("Zauberleisten gestalten", 190, "Öffnet den Zauberleisten-Designer mit der Leiste des Spielers",
        function() if ns.CastDesigner then ns.CastDesigner.Open("player") end end)
    s.sub("Zauberleiste je Fenster")
    s.note("Zeigen, Lage und Abstand stehen im Bereich des Fensters: Spieler, Ziel und Fokus, Begleiter, Boss.")

    s.section("Farben der Zauberleisten", "Je Zustand; nur das Spiel kennt im Kampf den Zustand, die Farbe setzt es selbst")
    local function color(state)
        return UI.ColorSwatch(f, function() return cast().colors[state] or CL.DEFAULT_COLORS[state] end, function(rgb)
            cast().colors[state] = rgb
        end, ap, function() return cast().colors[state] ~= nil end)
    end
    for _, st in ipairs(CL.STATES) do s.row(st[2], color(st[1])) end
    s.action("Farben der Zauberleisten zurücksetzen", 260, nil, function()
        wipe(cast().colors)
        ap()
    end)
end
