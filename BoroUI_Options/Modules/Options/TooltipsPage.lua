local ns = BoroUI_NS

-- Settings page "Tooltips", a flat page: size, place and look of Blizzard's tooltips, and what BoroUI adds.
local P = {}
ns.TooltipsPage = P

-- Mover ids to areas.
function P.AreaOf(id)
    if id == "Tooltip" then return "place" end
end

local function cfg() return ns.Config:Get("tooltips") end
local function cfgGet(key) return function() return cfg()[key] end end
local function cfgSet(key) return function(v) cfg()[key] = v end end
local function infoGet(key) return function() return ns.Config:Get("tipinfo")[key] end end
local function infoSet(key) return function(v) ns.Config:Get("tipinfo")[key] = v end end
local pct = ns.Theme.Pct

local function apply() if ns.TooltipSkin then ns.TooltipSkin.Apply() end end
-- A change works with the next tooltip.
local function tips() if ns.Tips then ns.Tips.Apply() end end
-- A switch of BoroUI's added lines; old: its longer label from before.
local function info(s, label, key, old)
    s.check(label, infoGet(key), infoSet(key), tips)
    if old then s.also(old) end
end

local function look(s, f)
    local UI = ns.UI
    s.area("place", "Platz")
    s.section("Größe und Platz")
    local size = ns.SizeRows.Tooltip()
    s.steps(size.steps)
    s.rows(size)
    s.row("Platz", UI.Choice(f, { { "blizzard", "Wie Blizzard" }, { "mouse", "An der Maus" },
        { "fixed", "An fester Stelle" } }, cfgGet("anchor"), cfgSet("anchor"), apply))
    s.also("Wo der Tooltip erscheint")
    s.note("„Wie Blizzard“: unten rechts, verschiebbar in Blizzards Edit Mode. „An fester Stelle“: der Griff "
        .. "„Tooltip“ im Bearbeitungsmodus; der Tooltip wächst von dort in den Schirm hinein. Tooltips, die an "
        .. "ihrem Knopf hängen (Taschen, Menüs, Minimap), bleiben dort.")

    s.area("look", "Aussehen")
    s.section("Aussehen")
    s.row("Design", UI.Choice(f, { { "plain", "Wie bisher" }, { "poster", "Plakat" } }, cfgGet("design"), cfgSet("design"), apply))
    s.also("Design der Tooltips")
    s.note("„Plakat“: eine dunkle Fläche ohne Rahmen, links eine schmale schräge Kante in der Farbe der Einheit oder des "
        .. "Gegenstands. Der Name steht in Großbuchstaben, Stufe oder Gegenstandsstufe groß daneben, das Leben als dünner "
        .. "schräger Strich darunter. Der Tooltip wird dadurch nicht größer. Tooltips mit nur einer Zeile bleiben eine "
        .. "schlichte Fläche. Die Großbuchstaben brauchen „BoroUI-Schrift“.")
    s.row("Deckkraft", UI.Stepper(f, cfgGet("alpha"), cfgSet("alpha"), 0.4, 1, 0.05, pct, apply))
    s.also("Hintergrund")
    s.needs(function() return cfg().design ~= "poster" end, "Design „Wie bisher“")
    s.check("Kopfzeile mit Linie", cfgGet("band"), cfgSet("band"), apply)
    s.also("Kopfzeile mit Linie: Zahl rechts, Farbe als Linie darunter")
    s.note("Rechts neben dem Namen steht in Gold die Gegenstandsstufe oder die Stufe der Einheit, darunter eine feine "
        .. "Linie in Qualitäts-, Klassen- oder Reaktionsfarbe. Gibt das Spiel einen Wert gerade nicht frei (im Kampf, in "
        .. "Instanzen), fehlt die Zahl und die Linie bleibt neutral. Ohne Kopfzeile trägt der Rand die Farbe.")
    s.needs(nil)
    s.row("Lebensbalken", UI.Choice(f, { { "track", "Linie unter der Kopfzeile" }, { "below", "Unter dem Tooltip" },
        { "off", "Aus" } }, cfgGet("bar"), cfgSet("bar"), apply))
    s.note("Ohne Kopfzeile liegt die Linie unten in der Platte.")
    s.check("Leben in Prozent", infoGet("healthText"), infoSet("healthText"), tips)
    s.also("Leben in Prozent am Tooltip")
    s.note("Mit Kopfzeile rechts im Kopf, anstelle der Stufe (im Design „Plakat“ klein daneben); sonst unter der rechten Ecke des Tooltips.")
    s.more(true)
    s.needs(function() return cfg().band or cfg().design == "poster" end, "Kopfzeile mit Linie")
    s.row("Zeilenabstand", UI.Stepper(f, cfgGet("lineGap"), cfgSet("lineGap"), 2, 8, 1, ns.Theme.Px, apply))
    s.note("Blizzards Abstand ist 2 px.")
    s.needs(nil)
    info(s, "Zeilen anderer Addons absetzen", "foot")
    s.note("Eine feine Linie trennt Blizzards Zeilen von denen, die Addons anfügen (auch BoroUIs eigene: IDs, Besitz, Ziel).")

    s.section("Schrift")
    s.check("BoroUI-Schrift", cfgGet("font"), cfgSet("font"), apply)
    s.also("BoroUI-Schrift in Tooltips (Ausschalten wirkt nach /reload)")
    s.reload()
    s.needs(cfgGet("font"), "BoroUI-Schrift")
    s.row("Schriftgröße", UI.Stepper(f, cfgGet("size"), cfgSet("size"), 10, 18, 1,
        function(v) return ("%d pt"):format(v) end, apply))
    s.note("Gilt für die Fließzeilen; die Kopfzeile ist 2 pt größer, Kleingedrucktes 2 pt kleiner. Die Kontur "
        .. "kommt aus „Aussehen für alles“.")
end

-- The added lines (Modules/Tooltips) run without the skin: free under the gate.
local function units(s, f)
    local UI = ns.UI
    s.area("units", "Einheiten", { free = true })
    s.section("Einheiten", "Zeilen im Tooltip eines Spielers oder Gegners. Was das Spiel im Kampf oder in Instanzen nicht freigibt, bleibt Blizzards Zeile oder fehlt.")
    info(s, "Spielernamen in Klassenfarbe", "classColor")
    info(s, "Ziel der Einheit zeigen", "target")
    s.note("Eine Zeile „Ziel: Name“ in Klassen- oder Reaktionsfarbe; zielt die Einheit auf dich, steht dort „DICH“.")
    info(s, "Im Ziel der Gruppe zeigen", "targetedBy", "Zeigen, wer aus der Gruppe die Einheit im Ziel hat")
    s.note("Wer aus der Gruppe die Einheit im Ziel hat; mehr als zehn Namen werden als „+N“ gezählt.")
    info(s, "Reittier zeigen", "mount", "Reittier aufgesessener Spieler zeigen")
    s.note("Bei aufgesessenen Spielern, nicht im Kampf")
    info(s, "Gildenrang zeigen", "guildRank")
    s.more(true)
    info(s, "Eigene Gilde hervorheben", "guildOwn")
    info(s, "Titel im Namen zeigen", "title")
    s.row("Realm im Namen", UI.Choice(f, { { "show", "Zeigen" }, { "short", "Kurz (*)" }, { "hide", "Ausblenden" } },
        infoGet("realm"), infoSet("realm"), tips))
    s.note("Ohne Titel oder mit anderem Realm schreibt BoroUI die Namenszeile aus Name, Titel und Realm neu; "
        .. "Blizzards Zusätze in dieser Zeile entfallen dann.")
    s.row("Fraktions- und PvP-Zeile", UI.Choice(f, { { "show", "Wie Blizzard" }, { "dim", "Leise" }, { "hide", "Ausblenden" } },
        infoGet("faction"), infoSet("faction"), tips))
    info(s, "Stufe und Art in einer Zeile", "kindLine", "Stufe und Art in einer Zeile („Level 51 · Humanoid“)")
    s.note("„Level 51 · Humanoid“, leise unter dem Namen einer Kreatur")
    info(s, "Volk und Klasse in einer Zeile", "playerLine",
        "Volk, Klasse und Fraktion eines Spielers in einer Zeile („Undead Priest · Horde“)")
    s.note("„Undead Priest · Horde“; die Stufe eines Spielers steht dann als Zahl im Kopf.")
end

local function items(s)
    s.area("items", "Gegenstände", { free = true })
    s.section("Gegenstände")
    s.check("Immer vergleichen", function() return ns.TipsItem.GetCompare() end, function(v) ns.TipsItem.SetCompare(v) end)
    s.also("Gegenstände immer vergleichen (ohne Umschalt)")
    s.note("Mit dem, was du trägst, ohne Umschalt. Einstellung des Spiels, für alle Charaktere; im Kampf geändert wirkt sie danach.")
    info(s, "Anzahl im Besitz", "itemCount", "Anzahl in Taschen und Bank zeigen")
    s.note("Eine leise Zeile „Im Besitz … 12 (Bank 30)“ im Fuß: Taschen und Angelegtes, dahinter Bank mit Reagenzienbank "
        .. "und die Kriegsmeuten-Bank, soweit das Spiel sie kennt.")
    info(s, "Passende Quest zeigen", "questItem", "Bei Questgegenständen zeigen, welche Quest sie braucht")
    s.note("„Benötigt für: Quest (3/8)“ oder „Keine aktive Quest braucht das“. Ein Hinweis aus dem Questlog, keine "
        .. "Garantie: Ein Gegenstand kann zu einer Quest gehören, die du noch nicht angenommen hast.")
    info(s, "Nicht anlegbar zeigen", "cannotUse")
    s.note("Eine rote Zeile unter der Art, wenn dein Charakter den Gegenstand nicht anlegen kann; mit Grund, wenn das Spiel "
        .. "ihn nennt (eine Waffen- oder Rüstungsart, die er nicht erlernt hat).")
    info(s, "Schaden pro Sekunde groß", "dpsLine")
    s.note("Bei Waffen steht der Schaden pro Sekunde groß in Gold unter der Art. Blizzards eigene Zeilen bleiben darunter stehen.")
    info(s, "Zeilen anderer Addons beruhigen", "quietOthers")
    s.note("Was andere Addons an einen Gegenstand anfügen, steht unter der Überschrift „Andere Addons“ in einer ruhigen Farbe "
        .. "statt bunt; Texte und Reihenfolge bleiben. Farben, die ein Addon in seinen Text schreibt, bleiben auch. ID und "
        .. "„Im Besitz“ stehen als eine kleine Zeile ganz unten. Braucht BoroUIs Tooltip-Skin, die Überschrift auch „BoroUI-Schrift“.")
    s.more(true)
    info(s, "Nebenzeilen leiser", "quietLines", "Art, Bindung und Gegenstandsstufe leiser")
    s.note("„Neck“, „Soulbound“ und „Item Level“ stehen gedämpft, Werte und Effekte bleiben hell.")
end

local function auras(s)
    s.area("auras", "Auren und IDs", { free = true })
    s.section("Auren und IDs")
    info(s, "Quelle einer Aura zeigen", "auraSource", "Quelle einer Aura zeigen („Von: Name“)")
    s.note("„Von: Name“. Im Kampf und in Sperren sind Auren für Addons geheim, die Zeile fehlt dann.")
    s.check("IDs zeigen", function() return ns.Config:Get("spellids").tooltips end,
        function(v) ns.Config:Get("spellids").tooltips = v end)
    s.also("IDs in Tooltips zeigen (Auren, Zauber, Gegenstände, NPCs)")
    s.note("Auren, Zauber, Gegenstände und NPCs, als leise Zeile im Fuß. „/boro auras“ listet Buffs und Debuffs auf dir mit "
        .. "ihrer ID (Seite „Allgemein“).")
end

local function behaviour(s, f)
    s.area("place", "Platz")
    s.section("Verhalten")
    -- The unit frames' part is stored with BoroUI's unit frames, as "show in combat".
    s.row("Im Kampf ausblenden", ns.UI.Choice(f, { { "none", "Nichts" }, { "units", "Einheiten" }, { "all", "Alles" } }, function()
        local o = cfg()
        local world, frames = o.combatHide == true, ns.Config:Get("ownframes").tooltipCombat == false
        if world ~= frames then return nil end  -- the two differ: no step fits
        if o.combatHideObjects then return world and "all" or nil end
        return world and "units" or "none"
    end, function(v)
        local o = cfg()
        o.combatHide, o.combatHideObjects = v ~= "none", v == "all"
        ns.Config:Get("ownframes").tooltipCombat = v == "none"
    end, apply))
    s.note("„Einheiten“: Spieler und Gegner in der Welt und BoroUIs Einheitenfenster. „Alles“ nimmt Welt-Objekte dazu "
        .. "(Briefkasten, Kisten, Erze). Umschalt zeigt sie trotzdem. Zauber und Gegenstände bleiben: ihr Tooltip lässt "
        .. "sich nicht sauber von dem im Zauberbuch oder in der Tasche unterscheiden.")
end

function P.Build()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    look(s, f)
    units(s, f)
    items(s)
    auras(s)
    behaviour(s, f)
    ns.FlatHead.Attach(s, f, {
        title = "Tooltips",
        switch = { label = "Tooltips mit BoroUI-Skin", reload = true,
            get = function() return ns.Config:Get("skins").enabled.Tooltips ~= false end,
            set = function(v) ns.Config:Get("skins").enabled.Tooltips = v and true or false end, onChange = ns.Settings.RefreshNav,
            hint = "Fläche, Schrift, Lebensbalken und Platz aller Tooltips. Ein- und Ausschalten wirkt nach /reload; "
                .. "die Zeilen aus „Einheiten“, „Gegenstände“ und „Auren und IDs“ kommen auch ohne den Skin dazu." },
        buttons = { { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("Tooltip") end,
            "Bei „An fester Stelle“: den Griff „Tooltip“ dorthin ziehen, wo er erscheinen soll" } },
        preview = ns.TooltipPreview.Build,
    })
    return s.finish()
end
