local _, ns = ...

-- The page "Tooltips" (key "tooltips", group "Fenster und Blizzard"; redesign 02.12.2026, wish:
-- "die Tooltips redesignen"): how Blizzard's tooltips look (Skins/Tooltips.lua) and where they
-- show (Skins/TooltipPlace.lua). The head carries the switch of the skin "Tooltips" (the same one
-- as in the list on "Fenster und Skins") and the tile into the move mode. The areas "Einheiten",
-- "Gegenstände" and "Auren und IDs" hold what BoroUI adds to tooltips (Modules/Tooltips/,
-- Modules/SpellIDs/); they work with the skin on or off.
local P = {}
ns.TooltipsPage = P

P.AREAS = { { "look", "Aussehen" }, { "place", "Platz" }, { "units", "Einheiten" }, { "items", "Gegenstände" },
    { "auras", "Auren und IDs" } }
P.area = "look"

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode).
function P.AreaOf(id)
    if id == "Tooltip" then return "place" end
end

local function cfgGet(key) return function() return ns.Config:Get("tooltips")[key] end end
local function cfgSet(key) return function(v) ns.Config:Get("tooltips")[key] = v end end
local function infoGet(key) return function() return ns.Config:Get("tipinfo")[key] end end
local function infoSet(key) return function(v) ns.Config:Get("tipinfo")[key] = v end end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
local function skinOn() return ns.Config:Get("skins").enabled.Tooltips ~= false end

-- What BoroUI adds to tooltips. A change works with the next tooltip.
local function tips() if ns.Tips then ns.Tips.Apply() end end

function P.Units(s, f)
    local UI = ns.UI
    s.area("units", "Einheiten")
    s.section("Name", "Die oberste Zeile im Tooltip eines Spielers")
    s.check("Spielernamen in Klassenfarbe", infoGet("classColor"), infoSet("classColor"), tips)
    s.check("Titel im Namen zeigen", infoGet("title"), infoSet("title"), tips)
    s.row("Realm im Namen", UI.Choice(f, { { "show", "Zeigen" }, { "short", "Kurz (*)" }, { "hide", "Ausblenden" } },
        infoGet("realm"), infoSet("realm"), tips))
    s.note("Ohne Titel oder mit anderem Realm schreibt BoroUI die Namenszeile aus Name, Titel und Realm neu; "
        .. "Blizzards Zusätze in dieser Zeile entfallen dann.")
    s.section("Gilde, Fraktion und PvP", "Die Zeilen unter dem Namen eines Spielers")
    s.check("Eigene Gilde hervorheben", infoGet("guildOwn"), infoSet("guildOwn"), tips)
    s.check("Gildenrang zeigen", infoGet("guildRank"), infoSet("guildRank"), tips)
    s.row("Fraktions- und PvP-Zeile", UI.Choice(f, { { "show", "Wie Blizzard" }, { "dim", "Leise" }, { "hide", "Ausblenden" } },
        infoGet("faction"), infoSet("faction"), tips))
    s.note("BoroUI erkennt diese Zeilen nur, wenn ihr Text frei lesbar ist und genau dem entspricht, was das Spiel "
        .. "als Gilde, Fraktion oder „PvP“ meldet. In Instanzen und im Kampf bleiben sie Blizzards.")
    s.section("Ziel", "Wen die Einheit gerade anvisiert")
    s.check("Ziel der Einheit zeigen", infoGet("target"), infoSet("target"), tips)
    s.note("Eine Zeile „Ziel: Name“ in Klassen- oder Reaktionsfarbe; zielt die Einheit auf dich, steht dort „DICH“. "
        .. "Solange der Tooltip offen ist, fragt BoroUI viermal je Sekunde nach. Gibt das Spiel einen Namen nicht frei "
        .. "(in Instanzen, im Kampf), fehlt die Zeile.")
end

function P.More(s)
    s.section("Reittier und Gruppe", "Zusätzliche Zeilen im Tooltip eines Spielers oder Gegners")
    s.check("Reittier aufgesessener Spieler zeigen", infoGet("mount"), infoSet("mount"), tips)
    s.check("Zeigen, wer aus der Gruppe die Einheit im Ziel hat", infoGet("targetedBy"), infoSet("targetedBy"), tips)
    s.note("Beides wird einmal beim Aufbau des Tooltips ermittelt. Das Reittier steht nur da, wenn das Spiel die "
        .. "Auren freigibt (nicht im Kampf); „Im Ziel von“ fehlt in Instanzen, wo das Spiel den Vergleich sperrt. "
        .. "Mehr als zehn Namen werden als „+N“ gezählt.")
end

function P.Items(s)
    s.area("items", "Gegenstände")
    s.section("Vergleich", "Blizzards Vergleich mit dem, was du trägst")
    s.check("Gegenstände immer vergleichen (ohne Umschalt)", function() return ns.TipsItem.GetCompare() end,
        function(v) ns.TipsItem.SetCompare(v) end)
    s.note("Das ist Blizzards eigene Einstellung (alwaysCompareItems), sie gilt für alle Charaktere. Im Kampf "
        .. "geändert, wirkt sie nach dem Kampf.")
    s.section("Besitz", "Wie viel du von einem Gegenstand hast")
    s.check("Anzahl in Taschen und Bank zeigen", infoGet("itemCount"), infoSet("itemCount"), tips)
    s.note("Eine Zeile „Im Besitz: 12 (Bank 30)“: Taschen und Angelegtes, dahinter Bank mit Reagenzienbank und die "
        .. "Kriegsmeuten-Bank, soweit das Spiel sie kennt.")
end

function P.Auras(s)
    s.area("auras", "Auren und IDs")
    s.section("Auren", "Buffs und Debuffs unter der Maus")
    s.check("Quelle einer Aura zeigen („Von: Name“)", infoGet("auraSource"), infoSet("auraSource"), tips)
    s.note("Nur außerhalb von Kampf und Sperren: dort sind Auren für Addons geheim, die Zeile fehlt dann.")
    s.section("IDs", "Für die Filter von Zeitleisten, Färbung und Auren")
    s.check("IDs in Tooltips zeigen (Auren, Zauber, Gegenstände, NPCs)", function() return ns.Config:Get("spellids").tooltips end,
        function(v) ns.Config:Get("spellids").tooltips = v end)
    s.note("Eine leise Zeile unter dem Tooltip. „/boro auras“ listet Buffs und Debuffs auf dir mit ihrer ID "
        .. "(Seite „Werkzeuge“).")
end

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
    s.check("Leben in Prozent unter dem Tooltip", infoGet("healthText"), infoSet("healthText"), tips)
    s.note("Die Zahl rechnet das Spiel selbst aus und BoroUI zeigt sie nur an; sie steht unter der rechten Ecke des "
        .. "Tooltips und folgt der Einheit viermal je Sekunde.")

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
    s.check("Auch Welt-Objekte im Kampf ausblenden (Briefkasten, Kisten, Erze)", cfgGet("combatHideObjects"),
        cfgSet("combatHideObjects"), apply)
    s.note("Gilt für Einheiten (Welt, Einheitenfenster) und auf Wunsch für Objekte in der Welt. Zauber und Gegenstände "
        .. "bleiben: ihr Tooltip lässt sich nicht sauber von dem im Zauberbuch oder in der Tasche unterscheiden.")

    P.Units(s, f)
    P.More(s)
    P.Items(s, f)
    P.Auras(s, f)

    return Head.Finish(s, f, P.area)
end
