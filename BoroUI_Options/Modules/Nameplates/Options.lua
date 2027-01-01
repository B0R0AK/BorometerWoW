local ns = BoroUI_NS

-- Settings page "Namensplaketten": BoroUI's nameplates (the small frames over units in the world).
-- The rows of sizes, texts and cast bar belong to the chosen design; each design keeps its own values.
local P = ns.NameplatesPage

P.STYLES = { { "edge", "Rand" }, { "bar", "Balkenfarbe" } }
P.ROLES = { { "auto", "Automatisch" }, { "tank", "Tank" }, { "other", "Schaden oder Heilung" } }
P.TEXTS = { { "percent", "Prozent" }, { "value", "Wert" }, { "both", "Beides" } }
local ON = "BoroUIs Namensplaketten zeigen"
local OWN = "Design"

function P.Build()
    local UI, N, Theme = ns.UI, ns.Nameplates, ns.Theme
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    local px, pct = Theme.Px, Theme.Pct
    local function pt(v) return ("%s pt"):format(v) end
    local function o() return ns.Config:Get("nameplates") end
    -- The design whose rows show. Kept here: a row's default is asked with the defaults in place of the profile.
    local pick = o().design
    f.area = pick  -- the rows remember one default per design
    local function d() return o()[pick] or o().boro end
    local function own() return pick ~= "blizzard" end
    local function apply()
        pick = o().design
        f.area = pick
        N:Apply()
        s.refresh()
    end
    local function g(k) return function() return o()[k] end end
    local function st(k) return function(v) o()[k] = v end end
    local function dg(k) return function() return d()[k] end end
    local function dst(k) return function(v) d()[k] = v end end
    local function pg(part, k) return function() return d().parts[part][k] end end
    local function pst(part, k) return function(v) d().parts[part][k] = v end end
    local function step(get, set, min, max, by, fmt) return UI.Stepper(f, get, set, min, max, by, fmt, apply) end

    local function num(v) return ("%d\194\160%%"):format(v) end

    s.section("Design")
    s.row("Design", UI.Choice(f, N.DESIGNS, g("design"), st("design"), apply))
    s.note("Standard: Blizzards eigene Plaketten wie in WoW Forever, BoroUI zeichnet nichts. Block und Leiste (BoroUI): "
        .. "eckiger Balken, im Block steht alles in der Breite des Balkens, in der Leiste die Stufe links und die Zahl rechts. "
        .. "Klinge und Plakat (BoroStyle): große Zahl und Name in Großbuchstaben, über einer kräftigen schrägen Klinge oder "
        .. "über einem feinen Strich.")
    s.action("Blizzards Plaketten-Optionen …", 230, "Welche Einheiten Plaketten zeigen, Stapeln und „nur Name bei "
        .. "Freunden“ bleiben Blizzards Einstellungen; BoroUI stellt sie nicht um.", P.OpenBlizzard)
    s.note("Ob sich Plaketten stapeln oder überlappen, für Gegner und für Freunde getrennt, steht dort in der Auswahl zum Stapeln.")

    s.section("Größe")
    s.needs(own, OWN)
    s.row("Breite", step(dg("width"), dst("width"), 60, 260, 2, px))
    s.row("Höchstbreite bei langen Namen", step(g("maxWidth"), st("maxWidth"), 100, 340, 10, px))
    s.note("Die Plakette wächst mit dem Namen bis hierhin, erst dann wird er gekürzt. Im Kampf sind Namen von Gegnern "
        .. "für Addons verborgen: Eine Plakette, die erst dann erscheint, behält ihre Breite, der Name ragt darüber hinaus.")
    s.row("Höhe des Lebensbalkens", step(dg("height"), dst("height"), 2, 24, 1, px))
    s.row("Gesamtgröße", step(g("scale"), st("scale"), 0.5, 2, 0.05, pct))
    s.more(true)
    s.row("Größe von Bossen", step(g("scaleBoss"), st("scaleBoss"), 1, 1.6, 0.05, pct))
    s.row("Größe von Dienern und unwichtigen Gegnern", step(g("scaleMinor"), st("scaleMinor"), 0.5, 1, 0.05, pct))
    s.note("100 %: alle gleich groß")
    s.row("Nach oben oder unten rücken", step(g("offsetY"), st("offsetY"), -40, 40, 1, px))
    s.note("Sitzt BoroUIs Plakette neben der Klickfläche, rückt dieser Wert sie darüber.")
    s.more(false)

    s.section("Aussehen")
    s.needs(own, OWN)
    s.row("Balkentextur", UI.SwatchPick(f, "bar", function() return ns.Look:BarChoices() end, g("texture"), st("texture"), apply))
    s.note("Auch für die Zauberleiste und die schrägen Balken")
    s.row("Textrand", UI.Dropdown(f, 200, function() return ns.Look:OutlineChoices() end, g("textEdge"), st("textEdge"), apply))
    s.check("Weiche Bewegung", g("animate"), st("animate"), apply)
    s.note("Das Leben gleitet, neue Plaketten blenden ein")

    s.section("Lebensbalken")
    s.needs(own, OWN)
    s.row("Lebenstext", UI.Choice(f, P.TEXTS, g("healthText"), st("healthText"), apply))
    s.note("Der Wert ist gekürzt (12,3K). Leben ist für Addons verborgen; die Zahlen schreibt das Spiel selbst.")
    s.check("Lebenstext zeigen", pg("percent", "show"), pst("percent", "show"), apply)
    s.row("Größe des Lebenstexts", step(pg("percent", "size"), pst("percent", "size"), 8, 40, 1, pt))
    s.check("Klassenfarben für feindliche Spieler", g("classColor"), st("classColor"), apply)
    s.check("Absorbschild zeigen", pg("absorb", "show"), pst("absorb", "show"), apply)
    s.more(true)
    s.check("Hinrichten-Marke", pg("execute", "show"), pst("execute", "show"), apply)
    s.note("Ein Strich im Lebensbalken, ab dem dein Hinrichten-Zauber wirkt")
    s.row("Hinrichten-Marke bei", step(pg("execute", "at"), pst("execute", "at"), 5, 50, 1, num))
    s.more(false)

    s.section("Texte")
    s.needs(own, OWN)
    s.check("Name zeigen", pg("name", "show"), pst("name", "show"), apply)
    s.row("Größe des Namens", step(pg("name", "size"), pst("name", "size"), 7, 24, 1, pt))
    s.check("Stufe zeigen", pg("level", "show"), pst("level", "show"), apply)
    s.note("In Schwierigkeitsfarbe: grau gibt keine Erfahrung, gelb ist etwa deine Stufe, rot deutlich höher")
    s.row("Größe der Stufe", step(pg("level", "size"), pst("level", "size"), 6, 20, 1, pt))
    s.check("Elite, Selten und Boss kennzeichnen", pg("kind", "show"), pst("kind", "show"), apply)
    s.check("Quest-Zeichen an Gegnern deiner Quests", pg("quest", "show"), pst("quest", "show"), apply)
    s.row("Art des Quest-Zeichens", UI.Choice(f, N.QUEST_STYLES, pg("quest", "style"), pst("quest", "style"), apply))
    s.row("Größe des Quest-Zeichens", step(pg("quest", "size"), pst("quest", "size"), 8, 24, 1, pt))
    s.check("Quest-Fortschritt als Zahl", pg("questText", "show"), pst("questText", "show"), apply)
    s.note("Etwa „3/8“ unter dem Quest-Zeichen, nur außerhalb von Dungeons und Raids. Platz und Größe im Designer.")
    s.check("Beutezeichen", pg("loot", "show"), pst("loot", "show"), apply)
    s.note("Das Zeichen des Spiels an der Einheit, mit der du gerade etwas tun kannst, etwa ein Beutel an Beute. "
        .. "BoroUI zeichnet es selbst; es folgt Blizzards Einstellungen für weiche Ziele.")
    s.more(true)
    s.check("Raid-Symbol zeigen", pg("mark", "show"), pst("mark", "show"), apply)
    s.row("Größe des Raid-Symbols", step(pg("mark", "size"), pst("mark", "size"), 10, 40, 1, px))
    s.more(false)

    s.section("Ziel")
    s.needs(own, OWN)
    s.check("Ziel hervorheben", g("target"), st("target"), apply)
    s.row("Größe der Ziel-Plakette", step(g("targetScale"), st("targetScale"), 1, 1.6, 0.05, pct))
    s.row("Deckkraft der anderen Plaketten", step(g("dim"), st("dim"), 0.2, 1, 0.05, pct))
    s.note("Wirkt, solange du ein Ziel hast. 100 %: nichts wird abgedunkelt.")
    s.check("Combopunkte an der Plakette des Ziels", pg("combo", "show"), pst("combo", "show"), apply)
    s.note("Für Schurken und Druiden in Katzengestalt. Platz und Größe im Designer.")
    s.check("Fokus hervorheben", g("focus"), st("focus"), apply)
    s.check("Fokus-Zeichen", pg("focus", "show"), pst("focus", "show"), apply)
    s.note("Eine kleine helle Raute an der Plakette deines Fokus; braucht „Fokus hervorheben“")

    s.check("Unter der Maus hervorheben", g("mouseover"), st("mouseover"), apply)

    ns.NameplatesPage.More(s, f, { o = o, d = d, own = own, apply = apply, step = step, part = "light" })

    s.section("Zauberleiste")
    s.needs(own, OWN)
    s.check("Zauberleiste zeigen", pg("cast", "show"), pst("cast", "show"), apply)
    s.note("Zauber, die sich nicht unterbrechen lassen, haben eine eigene Farbe. Die Farben sind die der Seite „Zauberleisten“.")
    s.row("Höhe der Zauberleiste", step(pg("cast", "height"), pst("cast", "height"), 2, 16, 1, px))
    s.row("Schrift der Zauberleiste", step(pg("cast", "size"), pst("cast", "size"), 7, 18, 1, pt))
    s.check("Symbol des Zaubers", pg("cast", "icon"), pst("cast", "icon"), apply)
    s.check("Schild-Zeichen: nicht unterbrechbar", pg("cast", "shield"), pst("cast", "shield"), apply)
    s.note("Sitzt am Symbol des Zaubers")
    s.check("Ziel des Zaubers nennen", pg("cast", "target"), pst("cast", "target"), apply)
    s.check("Ziel des Zaubers in Klassenfarbe", g("castAimClass"), st("castAimClass"), apply)
    s.note("Der Name des Ziels steht dann am Ende der Zeile.")
    s.check("Marke, wenn der Zauber auf dich zielt", g("castAimMe"), st("castAimMe"), apply)
    s.note("Eine kleine orange Raute am linken Ende der Zauberleiste")
    s.check("Farbe nach deinem Unterbrecher", g("castKick"), st("castKick"), apply)
    s.note("Solange dein Unterbrecher nicht bereit ist, ist die Leiste dunkler. Nicht unterbrechbare Zauber behalten ihre Farbe.")
    s.row("Unterbrochene Zauber stehen lassen", step(g("castHold"), st("castHold"), 0, 3, 0.25, function(v) return ("%s\194\160s"):format(v) end))
    s.note("So lange bleibt die Leiste in der Warnfarbe stehen, mit dem Namen des Unterbrechers, wenn das Spiel ihn nennt. 0: aus.")

    s.section("Bedrohung")
    s.needs(own, OWN)
    s.check("Bedrohung zeigen", g("threat"), st("threat"), apply)
    s.note("Wer nicht tankt, sieht Orange, kurz bevor ein Gegner sich ihm zuwendet, und Rot, wenn er es getan hat. "
        .. "Ein Tank sieht Orange und Rot, wenn er einen Gegner verliert.")
    s.row("Bedrohung zeigen als", UI.Choice(f, P.STYLES, g("threatStyle"), st("threatStyle"), apply))
    s.note("Klinge und Plakat färben immer die Klinge oder den Strich")
    s.row("Meine Rolle", UI.Choice(f, P.ROLES, g("threatRole"), st("threatRole"), apply))
    s.note("Automatisch: die Rolle in der Gruppe, sonst der Talentbaum mit den meisten Punkten")
    s.check("Als Tank: sicher gehaltene Gegner grün", g("threatSafe"), st("threatSafe"), apply)
    s.more(true)
    s.check("Aggro-Wert als Zahl", pg("threatValue", "show"), pst("threatValue", "show"), apply)
    s.check("Aggro in Prozent", pg("threatPercent", "show"), pst("threatPercent", "show"), apply)
    s.note("Unter der Plakette; Platz und Größe im Designer. Die Zahlen schreibt das Spiel selbst.")
    s.more(false)

    ns.NameplatesPage.More(s, f, { o = o, d = d, own = own, apply = apply, step = step, part = "auras" })

    ns.NameplatesPage.More(s, f, { o = o, d = d, own = own, apply = apply, step = step, part = "friendly" })

    -- Built but not yet proven in the game: only under "Alles".
    s.section("Im Test")
    s.needs(own, OWN)
    s.more(true)
    s.check("Eigene Klickfläche", g("hitArea"), st("hitArea"), apply)
    s.note("Die Fläche, auf die die Maus reagiert, folgt BoroUIs Plakette statt Blizzards unsichtbarer. Das Spiel "
        .. "erlaubt die Änderung im Kampf nur in dem Moment, in dem eine Plakette erscheint.")
    s.check("Blizzards Zusatzanzeigen zeigen", g("widgets"), st("widgets"), apply)
    s.note("Questbalken und ähnliche Anzeigen, die Blizzard an manche Gegner hängt, bleiben sichtbar; sie stehen "
        .. "dort, wo Blizzards eigene Plakette sie hinsetzt.")
    s.check("Blizzards eigenes Zeichen am weichen Ziel", g("softIcon"), st("softIcon"), apply)
    s.note("Statt BoroUIs Beutezeichen: Blizzards Zeichen bleibt sichtbar, an seinem Platz an Blizzards Plakette.")
    s.more(false)

    ns.FlatHead.Attach(s, f, {
        title = "Namensplaketten",
        switch = { label = ON, get = g("enabled"), set = function(v) st("enabled")(v) N:Apply() end,
            onChange = ns.Settings.RefreshNav,
            hint = "Eigene Plaketten über Gegnern. Aus: Blizzards Plaketten, BoroUI fasst nichts an." },
        preview = ns.NameplatesPreview.Build,
        buttons = { { "designer", "Designer …", 84, function() ns.NameplateDesigner.Open() end,
            "Teile der Plakette mit der Maus anordnen" } },
    })
    s.watch({ Refresh = function() f.head.buttons.designer:SetEnabled(own()) end })
    -- The design can also change in the designer or by undo: the rows follow.
    local refresh = f.Refresh
    function f.Refresh()
        pick = o().design
        f.area = pick
        refresh()
    end
    return s.finish()
end

-- Opens Blizzard's nameplate options. Not in a fight: the game blocks its own settings window then.
function P.OpenBlizzard()
    local S = rawget(_G, "Settings")
    local id = type(S) == "table" and S.NAMEPLATE_OPTIONS_CATEGORY_ID
    if InCombatLockdown() or not (id and type(S.OpenToCategory) == "function") then
        ns.Debug.Print("Blizzards Plaketten-Optionen: Spielmenü, Optionen, Namensplaketten (nicht im Kampf).")
        return false
    end
    ns.FlatHead.CloseSettings()
    return (pcall(S.OpenToCategory, id))
end
