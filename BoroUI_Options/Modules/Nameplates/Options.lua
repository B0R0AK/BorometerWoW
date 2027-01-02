local ns = BoroUI_NS

-- Settings page "Namensplaketten": BoroUI's nameplates (the small frames over units in the world).
-- Left a plate to click (Designer.lua), right these rows: what holds for the whole plate. The values of a
-- part stand on its card (DesignerFields.lua).
local P = ns.NameplatesPage

P.STYLES = { { "edge", "Rand" }, { "bar", "Balkenfarbe" } }
P.ROLES = { { "auto", "Automatisch" }, { "tank", "Tank" }, { "other", "Schaden oder Heilung" } }
P.TEXTS = { { "percent", "Prozent" }, { "value", "Wert" }, { "both", "Beides" } }
local ON = "BoroUIs Namensplaketten zeigen"
local OWN = "Design"

function P.Build()
    local UI, N, D, Theme = ns.UI, ns.Nameplates, ns.NameplateDesigner, ns.Theme
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    local px, pct = Theme.Px, Theme.Pct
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
    local function step(get, set, min, max, by, fmt) return UI.Stepper(f, get, set, min, max, by, fmt, apply) end

    s.section("Design")
    s.row("Design", UI.Choice(f, N.DESIGNS, g("design"), st("design"), apply))
    s.note("Standard: Blizzards eigene Plaketten wie in WoW Forever, BoroUI zeichnet nichts. Block und Leiste (BoroUI): "
        .. "eckiger Balken, im Block steht alles in der Breite des Balkens, in der Leiste die Stufe links und die Zahl rechts. "
        .. "Klinge und Plakat (BoroStyle): große Zahl und Name in Großbuchstaben, über einer kräftigen schrägen Klinge oder "
        .. "über einem feinen Strich.")
    local standard = s.text("")
    s.watch({ Refresh = function()
        standard:SetText(own() and "" or ns.L("Standard: Blizzards eigene Plaketten. BoroUI zeichnet keine, hier gibt es nichts einzustellen."))
    end })
    s.action("Blizzards Plaketten-Optionen …", 230, "Welche Einheiten Plaketten zeigen, Stapeln und „nur Name bei "
        .. "Freunden“ bleiben Blizzards Einstellungen; BoroUI stellt sie nicht um.", P.OpenBlizzard)
    s.note("Ob sich Plaketten stapeln oder überlappen, für Gegner und für Freunde getrennt, steht dort in der Auswahl zum Stapeln.")
    s.needs(own, OWN)
    ns.DesignKit.PartsRow(s, "Texte, Symbole, Zauberleiste und Auren: im großen Fenster im Bild anklicken")
    s.more(true)
    s.action("Design zurücksetzen", 170, "Alle Teile, Plätze und Größen dieses Designs stehen wieder auf der Vorgabe; die anderen Designs bleiben.",
        D.Reset)
    s.more(false)

    s.section("Größe")
    s.needs(own, OWN)
    s.row("Breite", step(dg("width"), dst("width"), 60, 260, 2, px))
    s.row("Höchstbreite bei langen Namen", step(g("maxWidth"), st("maxWidth"), 100, 340, 10, px))
    s.note("Die Plakette wächst mit dem Namen bis hierhin, erst dann wird er gekürzt. Im Kampf sind Namen von Gegnern "
        .. "für Addons verborgen: Eine Plakette, die erst dann erscheint, behält ihre Breite, der Name ragt darüber hinaus.")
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
    s.check("Klassenfarben für feindliche Spieler", g("classColor"), st("classColor"), apply)

    s.section("Ziel")
    s.needs(own, OWN)
    s.check("Ziel hervorheben", g("target"), st("target"), apply)
    s.row("Größe der Ziel-Plakette", step(g("targetScale"), st("targetScale"), 1, 1.6, 0.05, pct))
    s.row("Deckkraft der anderen Plaketten", step(g("dim"), st("dim"), 0.2, 1, 0.05, pct))
    s.note("Wirkt, solange du ein Ziel hast. 100 %: nichts wird abgedunkelt.")
    s.check("Fokus hervorheben", g("focus"), st("focus"), apply)
    s.check("Unter der Maus hervorheben", g("mouseover"), st("mouseover"), apply)

    local x = { o = o, own = own, apply = apply, step = step }
    P.Light(s, f, x)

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

    P.Friendly(s, f, x)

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

    ns.PartValues.Attach(s, f, ns.PartLists.Nameplates)
    for _, el in ipairs(D.ELEMENTS) do s.part(el.key, el.label, D.WORDS[el.key]) end
    f.bench = D.Stage(f)

    ns.FlatHead.Attach(s, f, {
        title = "Namensplaketten",
        switch = { label = ON, get = g("enabled"), set = function(v) st("enabled")(v) N:Apply() end,
            onChange = ns.Settings.RefreshNav,
            hint = "Eigene Plaketten über Gegnern. Aus: Blizzards Plaketten, BoroUI fasst nichts an." },
    })
    -- The design can also change by undo: the rows follow.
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
