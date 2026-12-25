local ns = BoroUI_NS

-- Settings page "Tooltips": look and place of Blizzard's tooltips, and what BoroUI adds.
local P = {}
ns.TooltipsPage = P

P.AREAS = { { "look", "Aussehen" }, { "place", "Platz" }, { "units", "Einheiten" }, { "items", "Gegenstände" },
    { "auras", "Auren und IDs" } }
P.area = "look"

-- Mover ids to areas.
function P.AreaOf(id)
    if id == "Tooltip" then return "place" end
end

local function cfgGet(key) return function() return ns.Config:Get("tooltips")[key] end end
local function cfgSet(key) return function(v) ns.Config:Get("tooltips")[key] = v end end
local function infoGet(key) return function() return ns.Config:Get("tipinfo")[key] end end
local function infoSet(key) return function(v) ns.Config:Get("tipinfo")[key] = v end end
local pct = ns.Theme.Pct
local function skinOn() return ns.Config:Get("skins").enabled.Tooltips ~= false end

-- A change works with the next tooltip.
local function tips() if ns.Tips then ns.Tips.Apply() end end

function P.Units(s, f)
    local UI = ns.UI
    -- The added lines (Modules/Tooltips) run without the skin: free under the gate.
    s.area("units", "Einheiten", { free = true })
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
    s.section("Stufe und Art", "Die Zeilen unter dem Namen einer Kreatur")
    s.check("Stufe und Art in einer Zeile („Level 51 · Humanoid“)", infoGet("kindLine"), infoSet("kindLine"), tips)
    s.check("Volk, Klasse und Fraktion eines Spielers in einer Zeile („Undead Priest · Horde“)", infoGet("playerLine"),
        infoSet("playerLine"), tips)
    s.note("Die Zeile steht leise unter der Kopfzeile; die Stufe eines Spielers steht dann als Zahl im Kopf. BoroUI fasst "
        .. "nur zusammen, wenn die Texte frei lesbar sind; sonst bleiben Blizzards Zeilen.")
end

function P.More(s)
    s.section("Ziel, Reittier und Gruppe", "Zusätzliche Zeilen im Tooltip eines Spielers oder Gegners")
    s.check("Ziel der Einheit zeigen", infoGet("target"), infoSet("target"), tips)
    s.note("Eine Zeile „Ziel: Name“ in Klassen- oder Reaktionsfarbe; zielt die Einheit auf dich, steht dort „DICH“. "
        .. "Solange der Tooltip offen ist, fragt BoroUI viermal je Sekunde nach. Gibt das Spiel einen Namen nicht frei "
        .. "(in Instanzen, im Kampf), fehlt die Zeile.")
    s.check("Reittier aufgesessener Spieler zeigen", infoGet("mount"), infoSet("mount"), tips)
    s.check("Zeigen, wer aus der Gruppe die Einheit im Ziel hat", infoGet("targetedBy"), infoSet("targetedBy"), tips)
    s.note("Reittier und Gruppe werden einmal beim Aufbau des Tooltips ermittelt. Das Reittier steht nur da, wenn das Spiel die "
        .. "Auren freigibt (nicht im Kampf); „Im Ziel von“ fehlt in Instanzen, wo das Spiel den Vergleich sperrt. "
        .. "Mehr als zehn Namen werden als „+N“ gezählt.")
end

function P.Items(s)
    s.area("items", "Gegenstände", { free = true })
    s.section("Vergleich und Besitz", "Blizzards Vergleich mit dem, was du trägst, und wie viel du von einem Gegenstand hast")
    s.check("Gegenstände immer vergleichen (ohne Umschalt)", function() return ns.TipsItem.GetCompare() end,
        function(v) ns.TipsItem.SetCompare(v) end)
    s.note("Das ist Blizzards eigene Einstellung (alwaysCompareItems), sie gilt für alle Charaktere. Im Kampf "
        .. "geändert, wirkt sie nach dem Kampf.")
    s.check("Anzahl in Taschen und Bank zeigen", infoGet("itemCount"), infoSet("itemCount"), tips)
    s.note("Eine leise Zeile „Im Besitz … 12 (Bank 30)“ im Fuß: Taschen und Angelegtes, dahinter Bank mit Reagenzienbank "
        .. "und die Kriegsmeuten-Bank, soweit das Spiel sie kennt.")
    s.check("Art, Bindung und Gegenstandsstufe leiser", infoGet("quietLines"), infoSet("quietLines"), tips)
    s.note("„Neck“, „Soulbound“ und „Item Level“ stehen gedämpft, Werte und Effekte bleiben hell. BoroUI erkennt die "
        .. "Zeilen an Blizzards Zeilentyp, nie am Text.")
    s.check("Bei Questgegenständen zeigen, welche Quest sie braucht", infoGet("questItem"), infoSet("questItem"), tips)
    s.note("„Benötigt für: Quest (3/8)“ oder „Keine aktive Quest braucht das“. Ein Hinweis aus dem Questlog, keine "
        .. "Garantie: Ein Gegenstand kann zu einer Quest gehören, die du noch nicht angenommen hast.")
end

function P.Auras(s)
    s.area("auras", "Auren und IDs", { free = true })
    s.section("Quelle und IDs", "Buffs und Debuffs unter der Maus; IDs für die Filter von Zeitleisten, Färbung und Auren")
    s.check("Quelle einer Aura zeigen („Von: Name“)", infoGet("auraSource"), infoSet("auraSource"), tips)
    s.note("Nur außerhalb von Kampf und Sperren: dort sind Auren für Addons geheim, die Zeile fehlt dann.")
    s.check("IDs in Tooltips zeigen (Auren, Zauber, Gegenstände, NPCs)", function() return ns.Config:Get("spellids").tooltips end,
        function(v) ns.Config:Get("spellids").tooltips = v end)
    s.note("Eine leise Zeile im Fuß des Tooltips. „/boro auras“ listet Buffs und Debuffs auf dir mit ihrer ID "
        .. "(Seite „Befehle und Diagnose“).")
end

function P.Build()
    local UI, Head = ns.UI, ns.PageHead
    local s, f
    local function apply()
        if ns.TooltipSkin then ns.TooltipSkin.Apply() end
        if s then s.refresh() end
    end
    s, f = Head.Sheet({
        page = "tooltips", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Tooltips mit BoroUI-Skin", get = skinOn,
            set = function(v) ns.Config:Get("skins").enabled.Tooltips = v and true or false end,
            hint = "Fläche, Schrift, Lebensbalken und Platz aller Tooltips. Ein- und Ausschalten wirkt nach /reload; "
                .. "die Zeilen aus „Einheiten“, „Gegenstände“ und „Auren und IDs“ kommen auch ohne den Skin dazu." },
        tiles = {
            ns.BlizzardPage.MoveTile("Tooltip-Platz setzen", "Bei „An fester Stelle“: den Griff „Tooltip“ dorthin ziehen, wo er erscheinen soll",
                "Tooltip"),
        },
    })

    s.area("look", "Aussehen")
    s.section("Hintergrund", "Die Platte hinter dem Text; Blizzards Rand ist unsichtbar")
    s.row("Deckkraft", UI.Stepper(f, cfgGet("alpha"), cfgSet("alpha"), 0.4, 1, 0.05, pct, apply))
    s.row("Größe der Tooltips", UI.Stepper(f, cfgGet("scale"), cfgSet("scale"), 0.6, 1.6, 0.05, pct, apply))
    s.check("Kopfzeile mit Linie: Zahl rechts, Farbe als Linie darunter", cfgGet("band"), cfgSet("band"), apply)
    s.note("Rechts neben dem Namen steht in Gold die Gegenstandsstufe oder die Stufe der Einheit, darunter eine feine "
        .. "Linie: bei Gegenständen in ihrer Qualität (ab Ungewöhnlich), bei Einheiten in Klassen- oder Reaktionsfarbe. "
        .. "Gibt das Spiel einen Wert gerade nicht frei (im Kampf, in Instanzen) oder ist der Name zu lang, fehlt die "
        .. "Zahl und die Linie bleibt neutral. Kurze Hinweise mit einer Zeile bleiben schlicht. Ohne Kopfzeile trägt "
        .. "der Rand die Farbe. Die Größe gilt für den Tooltip, die Vergleichs-Tooltips und angeklickte Links.")
    s.needs(cfgGet("band"))
    s.row("Zeilenabstand", UI.Stepper(f, cfgGet("lineGap"), cfgSet("lineGap"), 2, 8, 1,
        function(v) return ("%d\194\160px"):format(v) end, apply))
    s.needs(nil)
    s.note("Mehr Luft zwischen den Zeilen, auch um die Linie unter der Kopfzeile; der Tooltip wird etwas höher. "
        .. "Blizzards Abstand ist 2 px. Ohne Kopfzeile gilt Blizzards Abstand.")
    s.section("Schrift", "Textschrift für alle Zeilen, die Kopfzeile etwas größer und halbfett")
    s.check("BoroUI-Schrift in Tooltips (Ausschalten wirkt nach /reload)", cfgGet("font"), cfgSet("font"), apply)
    s.fine()
    s.needs(cfgGet("font"))
    s.row("Schriftgröße", UI.Stepper(f, cfgGet("size"), cfgSet("size"), 10, 18, 1,
        function(v) return ("%d pt"):format(v) end, apply))
    s.note("Die Größe gilt für die Fließzeilen; die Kopfzeile ist 2 pt größer, Kleingedrucktes 2 pt kleiner. Die Kontur "
        .. "kommt aus „Schrift und Farben“. Die Farben der Zeilen bleiben Blizzards: sie tragen Bedeutung "
        .. "(Qualität, Werte, Voraussetzungen).")
    s.fineEnd()
    s.section("Lebensbalken", "Der Balken am Tooltip einer Einheit")
    s.row("Lebensbalken", UI.Choice(f, { { "track", "Linie unter der Kopfzeile" }, { "below", "Unter dem Tooltip" },
        { "off", "Aus" } }, cfgGet("bar"), cfgSet("bar"), apply))
    s.note("Mit Kopfzeile zeigt die 2 px hohe Linie unter dem Namen das Leben; ohne Kopfzeile liegt sie unten in der "
        .. "Platte. BoroUI ändert nur Aussehen und Platz. Wert und Farbe setzt das Spiel selbst; im Kampf ist der Wert "
        .. "für Addons geheim.")
    s.check("Leben in Prozent am Tooltip", infoGet("healthText"), infoSet("healthText"), tips)
    s.note("Die Zahl rechnet das Spiel selbst aus und BoroUI zeigt sie nur an; sie folgt der Einheit viermal je "
        .. "Sekunde. Mit Kopfzeile steht sie rechts im Kopf, anstelle der Stufe; ohne Kopfzeile unter der rechten Ecke "
        .. "des Tooltips. Dort steht sie auch, wenn das Spiel die Breite des Namens nicht freigibt.")
    s.section("Fuß", "Zeilen, die Addons unter Blizzards eigene Zeilen setzen")
    s.check("Zeilen anderer Addons absetzen", infoGet("foot"), infoSet("foot"), tips)
    s.note("Eine feine Linie trennt Blizzards Zeilen von denen, die Addons anfügen (auch BoroUIs eigene: IDs, Besitz, "
        .. "Ziel). Verschieben oder sortieren kann BoroUI fremde Zeilen nicht; die Linie erscheint einen Wimpernschlag "
        .. "nach dem Tooltip. Nur am Haupt-Tooltip und an angeklickten Links, nur mit dem Tooltip-Skin.")

    s.area("place", "Platz")
    s.section("Wo der Tooltip erscheint", "Gilt für Tooltips ohne eigenen Platz: Einheiten in der Welt, Einheitenfenster, Aktionsleisten")
    s.row("Platz", UI.Choice(f, { { "blizzard", "Wie Blizzard" }, { "mouse", "An der Maus" },
        { "fixed", "An fester Stelle" } }, cfgGet("anchor"), cfgSet("anchor"), apply))
    s.note("„Wie Blizzard“: unten rechts, verschiebbar in Blizzards Edit Mode. „An fester Stelle“: der Griff "
        .. "„Tooltip“ im Bearbeitungsmodus; der Tooltip wächst von dort in den Schirm hinein. Tooltips, die an "
        .. "ihrem Knopf hängen (Taschen, Menüs, Minimap), bleiben dort.")
    -- The unit frames' part is stored with BoroUI's unit frames, as "show in combat".
    s.row("Im Kampf ausblenden", UI.Choice(f, { { "none", "Nichts" }, { "units", "Einheiten" }, { "all", "Alles" } }, function()
        local o = ns.Config:Get("tooltips")
        local world, frames = o.combatHide == true, ns.Config:Get("ownframes").tooltipCombat == false
        if world ~= frames then return nil end  -- the two differ: no step fits
        if o.combatHideObjects then return world and "all" or nil end
        return world and "units" or "none"
    end, function(v)
        local o = ns.Config:Get("tooltips")
        o.combatHide, o.combatHideObjects = v ~= "none", v == "all"
        ns.Config:Get("ownframes").tooltipCombat = v == "none"
    end, apply))
    s.note("„Einheiten“: Spieler und Gegner in der Welt und BoroUIs Einheitenfenster. „Alles“ nimmt Welt-Objekte dazu "
        .. "(Briefkasten, Kisten, Erze). Umschalt zeigt sie trotzdem. Zauber und Gegenstände bleiben: ihr Tooltip lässt "
        .. "sich nicht sauber von dem im Zauberbuch oder in der Tasche unterscheiden.")

    P.Units(s, f)
    P.More(s)
    P.Items(s, f)
    P.Auras(s, f)

    return Head.Finish(s, f, P.area)
end
