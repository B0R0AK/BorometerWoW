local _, ns = ...

-- The page "Tooltips" (key "tooltips", group "Fenster und Blizzard"; redesign 02.12.2026, wish:
-- "die Tooltips redesignen"): how Blizzard's tooltips look (Skins/Tooltips.lua) and where they
-- show (Skins/TooltipPlace.lua). The head carries the switch of the skin "Tooltips" (the same one
-- as in the list on "Fenster und Skins") and the tile into the move mode.
local P = {}
ns.TooltipsPage = P

P.AREAS = { { "look", "Aussehen" }, { "place", "Platz" } }
P.area = "look"

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode).
function P.AreaOf(id)
    if id == "Tooltip" then return "place" end
end

local function cfgGet(key) return function() return ns.Config:Get("tooltips")[key] end end
local function cfgSet(key) return function(v) ns.Config:Get("tooltips")[key] = v end end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
local function skinOn() return ns.Config:Get("skins").enabled.Tooltips ~= false end

function P.Build()
    local UI, Head, K = ns.UI, ns.PageHead, ns.DesignKit
    local s, f
    local function apply()
        if ns.TooltipSkin then ns.TooltipSkin.Apply() end
        if s then s.refresh() end
    end
    s, f = Head.Sheet({
        page = "tooltips", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Tooltips im BoroUI-Look", get = skinOn,
            set = function(v) ns.Config:Get("skins").enabled.Tooltips = v and true or false end,
            hint = "Fläche, Schrift, Lebensbalken und Platz aller Tooltips. Ein- und Ausschalten wirkt nach /reload; "
                .. "ohne den Skin fasst BoroUI keinen Tooltip an." },
        tiles = {
            { "move", "Tooltip-Platz setzen", "Bei „An fester Stelle“: den Griff „Tooltip“ dorthin ziehen, wo er erscheinen soll",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
        },
    })

    s.area("look", "Aussehen")
    s.section("Fläche", "Die Platte hinter dem Text; Blizzards Rahmen ist unsichtbar")
    s.row("Deckkraft", UI.Stepper(f, cfgGet("alpha"), cfgSet("alpha"), 0.4, 1, 0.05, pct, apply))
    s.row("Größe der Tooltips", UI.Stepper(f, cfgGet("scale"), cfgSet("scale"), 0.6, 1.6, 0.05, pct, apply))
    s.row("Farbe am Rand", UI.Choice(f, { { "quiet", "Leise Kante" }, { "off", "Aus" } },
        cfgGet("edge"), cfgSet("edge"), apply))
    s.note("„Leise Kante“ färbt den Ring bei Gegenständen in ihrer Qualität (ab Ungewöhnlich) und bei Einheiten in "
        .. "Klassen- oder Reaktionsfarbe. Gibt das Spiel den Wert gerade nicht frei (im Kampf, in Instanzen), bleibt "
        .. "der Ring neutral. Die Größe gilt für den Tooltip, die Vergleichs-Tooltips und angeklickte Links.")
    s.section("Schrift", "Textschrift für alle Zeilen, die Kopfzeile etwas größer und halbfett")
    s.check("BoroUI-Schrift in Tooltips (Ausschalten wirkt nach dem Neuladen)", cfgGet("font"), cfgSet("font"), apply)
    s.row("Schriftgröße", UI.Stepper(f, cfgGet("size"), cfgSet("size"), 10, 18, 1,
        function(v) return ("%d pt"):format(v) end, apply))
    local function textGet() local v = ns.Config:Get("tooltips").outline return v ~= "all" and v or nil end
    local function textSet(_, v) ns.Config:Get("tooltips").outline = v or "all" end
    s.row("Kontur", K.OutlinePicker(f, 220, textGet, textSet, apply))
    s.note("Die Größe gilt für die Fließzeilen; die Kopfzeile ist 2 pt größer, Kleingedrucktes 2 pt kleiner. „Wie alle“ "
        .. "nimmt die Kontur aus „Aussehen“. Die Farben der Zeilen bleiben Blizzards: sie tragen Bedeutung "
        .. "(Qualität, Werte, Voraussetzungen).")
    s.section("Lebensbalken", "Der Balken am Tooltip einer Einheit")
    s.row("Lebensbalken", UI.Choice(f, { { "track", "Spur in der Platte" }, { "below", "Unter dem Tooltip" },
        { "off", "Aus" } }, cfgGet("bar"), cfgSet("bar"), apply))
    s.note("BoroUI ändert nur Aussehen und Lage. Wert und Farbe setzt das Spiel selbst; im Kampf ist der Wert für "
        .. "Addons geheim.")

    s.area("place", "Platz")
    s.section("Wo der Tooltip erscheint", "Gilt für Tooltips ohne eigenen Platz: Einheiten in der Welt, Einheitenfenster, Aktionsleisten")
    s.row("Platz", UI.Choice(f, { { "blizzard", "Wie Blizzard" }, { "mouse", "An der Maus" },
        { "fixed", "An fester Stelle" } }, cfgGet("anchor"), cfgSet("anchor"), apply))
    s.row("Abstand zur Maus", UI.Stepper(f, cfgGet("mouseGap"), cfgSet("mouseGap"), 0, 60, 2,
        function(v) return ("%d px"):format(v) end, apply))
    s.note("„Wie Blizzard“: unten rechts, verschiebbar in Blizzards Edit Mode. „An fester Stelle“: der Griff "
        .. "„Tooltip“ im Verschiebemodus; der Tooltip wächst von dort in den Schirm hinein. Tooltips, die an "
        .. "ihrem Knopf hängen (Taschen, Menüs, Minimap), bleiben dort.")
    s.section("Im Kampf", "Weniger Tooltips, wenn es eng wird")
    s.check("Tooltips von Einheiten im Kampf ausblenden (Umschalt zeigt sie)", cfgGet("combatHide"), cfgSet("combatHide"), apply)
    s.note("Gilt nur für Einheiten (Welt, Einheitenfenster). Zauber und Gegenstände bleiben: ihr Tooltip lässt sich "
        .. "nicht sauber von dem im Zauberbuch oder in der Tasche unterscheiden.")

    return Head.Finish(s, f, P.area)
end
