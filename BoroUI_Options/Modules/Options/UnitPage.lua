local ns = BoroUI_NS
local L = ns.L

-- Settings page "Spieler, Ziel, Fokus": one set of sections for every window, picked at the top.
-- What holds for all windows stands under the pick "Für alle", in the same sections; every section
-- of a window has a line that leads there.
local P = ns.OwnFramesPage
local WINDOWS = { "player", "target", "tot", "focus", "pet", "boss" }
P.AREAS = {}
for _, k in ipairs(WINDOWS) do P.AREAS[#P.AREAS + 1] = { k, P.NAMES[k] } end
P.AREAS[#P.AREAS + 1] = { "general", "Für alle" }
P.area = "player"
local ALL, CASTS = { "general" }, { "player", "target", "focus", "pet", "boss" }

-- The picked window; under "Für alle" the one picked before.
local window = "player"
local function key() return window end

local px = ns.Theme.Px
local function get(k) return function() return ns.Config:Get("ownframes")[k] end end
local function set(k) return function(v) ns.Config:Get("ownframes")[k] = v end end
local function round() return ns.OwnFramesModule.DesignName() == "round" end
local ROUND = "Design „Rund“"
local function poster() return ns.OwnFramesModule.IsPoster() end

local function sizeAndPlace(s, f, apply)
    local UI, OF = ns.UI, ns.OwnFramesModule
    s.section("Größe und Platz")
    local rows = ns.SizeRows.Unit(key)
    s.only(WINDOWS)
    s.steps(rows.steps)
    s.only(ALL)
    s.row("Design", UI.SwatchPick(f, "plan", OF.DesignChoices("player"), OF.DesignName, OF.PickDesign, apply, UI.PLANS.unit))
    s.note("„Plakat 1“ und „Plakat 2“ gelten auch für Gruppe und Zauberleisten. Den Raid stellst du je Raidstufe um, auf der Seite „Gruppe und Raid“.")
    s.note("„Plakat 2“: der Strich ist 40 % so hoch wie „Lebensbalken“ eingestellt.")
    s.note("Im Designer verschobene Texte gehören zu dem Design, in dem du sie verschoben hast; ein anderes Design zeigt seine eigenen Plätze.")
    s.row("Größe aller Fenster", UI.Stepper(f, function() return get("allScale")() or 0.85 end, set("allScale"),
        0.5, 1.5, 0.05, ns.Theme.Pct, apply))
    s.check("Schatten unter den Fenstern", get("shadow"), set("shadow"), apply)
    s.note("Nicht unter Gruppe und Raid: dort stehen die Fenster zu dicht.")
    s.only({ "pet" })
    s.check("Begleiterfenster zeigen", get("pet"), set("pet"))
    s.reload()
    s.only({ "boss" })
    s.check("Bossfenster zeigen (1–5)", get("boss"), set("boss"))
    s.reload()
    s.only(WINDOWS)
    s.rows(rows)
end

local function health(s, f, apply)
    local UI, OF, B = ns.UI, ns.OwnFramesModule, ns.OwnFramesBlocks
    s.section("Leben")
    s.only(ALL)
    -- One list over colour mode and fixed colour: a colour's name means mode "fixed".
    s.row("Lebensfarbe", UI.Dropdown(f, 220, { { "class", "Klasse" }, { "reaction", "Reaktion" }, { "gradient", "Nach Leben" },
        { "jade", "Jade" }, { "gold", "Gold" }, { "frost", "Frost" }, { "crimson", "Karmin" }, { "smoke", "Rauch" },
        { "dark", "Dunkel" } }, function()
        local mode = OF.ColorMode()
        return mode == "fixed" and get("fixedColor")() or mode
    end, function(v)
        local o = ns.Config:Get("ownframes")
        if OF.FIXED[v] then o.colorMode, o.fixedColor = "fixed", v else o.colorMode = v end
    end, apply))
    s.row("Balkentextur", UI.SwatchPick(f, "bar", function() return ns.Look:BarChoices() end, get("barTexture"),
        set("barTexture"), apply))
    s.check("Balken gleiten zum neuen Wert", get("smoothFill"), set("smoothFill"), apply)
    s.note("Leben und Kraft; das Spiel bewegt den Balken selbst")
    s.wide()
    s.check("Heilvorhersage: eingehende Heilung (eigene kräftiger) und Heilabsorption", get("healPrediction"),
        set("healPrediction"), apply)
    s.more(true)
    s.row("Hintergrund", B.ColorChoice(f, { { "comb", "Dunkel" }, { "pitch", "Schwarz" }, { "loss", "Verlust (rot)" } },
        get("lane"), set("lane"), get("laneRGB"), set("laneRGB"), apply))
    s.sub("Schilde und Heilung")
    local function swatch(field)
        return UI.ColorSwatch(f, get(field), set(field), function() apply() end, function() return get(field)() ~= nil end)
    end
    s.row("Schild", swatch("shieldRGB"))
    s.needs(function() return get("healPrediction")() ~= false end, "Heilvorhersage: eingehende Heilung (eigene kräftiger) und Heilabsorption")
    s.row("Heilabsorption", swatch("healAbsorbRGB"))
    s.row("Eingehende Heilung", swatch("healRGB"))
    s.needs(nil)
    s.action("Eigene Farben zurücksetzen", 210, "Schild, Heilabsorption, Heilung, Hintergrund, Balkenrand und Porträtring wieder in BoroUIs Farben",
        function()
            ns.Config:Backup("vor: Farben zurücksetzen")
            local o = ns.Config:Get("ownframes")
            o.shieldRGB, o.healAbsorbRGB, o.healRGB, o.laneRGB = nil, nil, nil, nil
            if o.lane == "custom" then o.lane = "comb" end
            for _, field in ipairs({ "barEdge", "ringEdge" }) do
                o[field .. "RGB"] = nil
                if o[field] == "custom" then o[field] = nil end
            end
            apply()
        end)
    s.more(false)
end

local function power(s, f, apply)
    local UI, OF = ns.UI, ns.OwnFramesModule
    s.section("Kraft")
    s.only(ALL)
    s.row("Kraftfarbe", UI.Choice(f, { { "type", "Nach Art" }, { "accent", "Akzent" } }, get("powerColor"), set("powerColor"), apply))
    s.only({ "player" })
    s.check("Funke am Ende des Kraftbalkens", get("powerSpark"), set("powerSpark"), apply)
    s.note("Ein helles Licht, das mit der Füllung wandert")
    s.check("Kosten des Zaubers am Kraftbalken des Spielers zeigen", get("manaCost"), set("manaCost"), apply)
    local function resources() if OF.ClassPower then OF.ClassPower.Apply() end s.refresh() end
    s.check("Klassenressourcen und Totems zeigen", get("classPower"), set("classPower"), resources)
    s.note("Blizzards Leisten (Combopunkte, Runen, Heilige Kraft, Totems …) am Spielerfenster")
    s.needs(function() return get("classPower")() ~= false end)
    -- "Frei": a place of its own in the edit mode.
    s.row("Platz der Ressourcen", UI.Choice(f, P.CLASSPOWER_POS[2], get("classPowerPos"), set("classPowerPos"), resources))
    s.note("„Frei“: die Leisten bekommen im Bearbeitungsmodus einen eigenen Platz, z. B. zwischen Spieler- und Zielfenster.")
    -- Forever only: there Blizzard has the combo points on its target frame.
    if rawget(_G, "ComboFrame") then
        s.row("Combopunkte", UI.Choice(f, { { "segments", "Segmente am Ziel" }, { "dots", "Punkte am Ziel" },
            { "row", "Reihe am Spieler" }, { "target", "Reihe am Ziel" } }, get("comboAt"), set("comboAt"), resources))
        s.note("Segmente und Punkte sitzen außen am Porträtring des Zielfensters (Design „Rund“). In einem anderen Design: eine Reihe an der Stelle der Klassenressourcen. „Reihe am Ziel“: in jedem Design unter dem Zielfenster, die Auren rücken darunter.")
    end
end

local function texts(s, f, apply)
    local UI, OF, B = ns.UI, ns.OwnFramesModule, ns.OwnFramesBlocks
    s.section("Texte")
    s.only(WINDOWS)
    -- at(): the window the rows read and write; "apply to all" sends it to the others one by one.
    local at, peers = ns.ApplyAll.Peers("Einheitenfenster", key, function() return OF.StoredFrames(B.SINGLES) end)
    local function o() return OF.FrameConfig(at()) end
    local function fget(k) return function() return o()[k] end end
    local function fset(k) return function(v) o()[k] = v end end
    s.peers(peers)
    s.check("Name", fget("showName"), fset("showName"), apply)
    s.check("Stufe", fget("showLevel"), fset("showLevel"), apply)
    -- A window with the text switched off (showHealth) reads as "Aus"; any other choice switches it on.
    s.row("Lebenstext", UI.Choice(f, { { "all", "Wie alle" }, { "percent", "Prozent" }, { "value", "Zahl" },
        { "both", "Beides" }, { "none", "Aus" } },
        function() return not OF.Slant.StackShown(o(), "showHealth", "health") and "none" or o().text or "all" end,
        function(v)
            o().text = v ~= "all" and v or nil
            if v ~= "none" then o().showHealth = true end
        end, apply))
    s.row("Anordnung", UI.Choice(f, { { "split", "Name links" }, { "reverse", "Name rechts" }, { "center", "Mitte" },
        { "tile", "Kachel" } }, fget("layout"), fset("layout"), apply))
    s.check("Kraft als Zahl", fget("showPower"), fset("showPower"), apply)
    s.note("Steht auf dem Kraftbalken, wenn er mindestens 8 px hoch ist")
    s.row("Schriftgröße", UI.Stepper(f, function() return o().textSize or 0 end, fset("textSize"), 0, 30, 1,
        function(v) return v == 0 and L("Automatisch") or ("%d pt"):format(v) end, apply))
    s.needs(poster, "Design „Plakat 1“ oder „Plakat 2“")
    s.row("Größe der Zahl", UI.Stepper(f, function() return o().numberSize or 0 end, fset("numberSize"), 0, 120, 1,
        function(v) return v == 0 and L("Automatisch") or ("%d pt"):format(v) end, apply))
    s.note("Automatisch: passend zur Größe des Fensters")
    s.needs(nil)
    s.peers(nil)
    s.only(ALL)
    s.row("Lebenstext", UI.Choice(f, { { "percent", "Prozent" }, { "value", "Zahl" }, { "both", "Beides" },
        { "none", "Aus" } }, get("text"), set("text"), apply))
    s.note("Gilt für alle Fenster, deren Lebenstext auf „Wie alle“ steht.")
    s.row("Namensfarbe", UI.Choice(f, { { "text", "Hell" }, { "class", "Klasse" } }, get("nameColor"), set("nameColor"), apply))
    -- One choice over statusText and statusAway; only AFK and DND without "Tot" is no step of it.
    s.row("Zustand statt Leben", UI.Choice(f, { { "off", "Aus" }, { "dead", "Tot und Geist" }, { "away", "Auch AFK und DND" } },
        function()
            local dead, away = get("statusText")() ~= false, get("statusAway")() == true
            if dead then return away and "away" or "dead" end
            return not away and "off" or nil
        end, function(v)
            set("statusText")(v ~= "off")
            set("statusAway")(v == "away")
        end, apply))
    s.more(true)
    s.action("Textplätze zurücksetzen", 200, "Setzt Name, Leben, Stufe und Ressource aller Fenster auf die Plätze des Designs", function()
        OF.ResetTextPlaces()
        apply()
    end)
    s.more(false)
end

local function portrait(s, f, apply)
    local UI, OF, B = ns.UI, ns.OwnFramesModule, ns.OwnFramesBlocks
    s.section("Porträt")
    s.needs(round, ROUND)
    s.only(WINDOWS)
    s.row("Größe des Porträts", UI.Stepper(f, function() return OF.FrameConfig(key()).portraitSize or 0 end,
        function(v) OF.FrameConfig(key()).portraitSize = v end, 0, 160, 1,
        function(v) return v == 0 and L("Automatisch") or px(v) end, apply))
    s.note("Automatisch: so hoch wie die Balken")
    s.only(ALL)
    s.more(true)
    s.row("Balkenende", UI.Choice(f, { { "soft", "Leicht rund" }, { "full", "Ganz rund" } },
        function() return get("barEnds")() or "soft" end, set("barEnds"), apply))
    for _, e in ipairs({ { "barEdge", "Rand der Balken" }, { "ringEdge", "Porträtring" } }) do
        local field = e[1]
        s.row(e[2], B.ColorChoice(f, { { "light", "Hell" }, { "dark", "Dunkel" } },
            function() return get(field)() or "light" end, set(field), get(field .. "RGB"), set(field .. "RGB"), apply))
    end
    s.more(false)
end

local function auras(s, f, apply)
    local UI, OF, B = ns.UI, ns.OwnFramesModule, ns.OwnFramesBlocks
    local function a() return ns.Config:Get("ownframes").auras end
    -- Under "Für alle" and "Boss" the pick is no field of this table.
    local function field() return key() == "focus" and "focus" or "target" end
    s.section("Auren")
    s.only({ "target", "focus" })
    s.check("Auren zeigen", function() return a()[field()] end, function(v) a()[field()] = v end, apply)
    s.note("Blizzards Aurenanzeige unter BoroUIs Fenster; Anzahl und Reihen wie bei Blizzard")
    s.needs(function() return a()[field()] end)
    s.row("Symbolgröße", UI.Stepper(f, function() return a().size end, function(v) a().size = v end, 14, 40, 1, px, apply))
    s.note("Gilt für Ziel und Fokus zusammen")
    s.needs(nil)
    s.join(true)
    s.only({ "boss" })
    if OF.BuildBossAuraOptions then OF.BuildBossAuraOptions(s, f) end
    s.only(ALL)
    B.DispelGlow(s, f)
    s.more(true)
    B.BuffTint(s, f)
    s.more(false)
    s.needs(nil)
    OF.AuraRolesLink(s)
    s.join(false)
    s.only({ "player" })
    s.action("Eigene Buffs und Debuffs …", 220, "Deine Buffs und Debuffs haben eigene Fenster: Seite „Buffs und Debuffs“",
        function() ns.Settings:Open("auras") end)
end

local function castBar(s, f)
    local CL = ns.CastLayout
    -- The target of target has no bar: its pick shows another window's values nowhere.
    local function bar() return key() == "tot" and "target" or key() end
    s.section("Zauberleiste")
    s.only(CASTS)
    CL.BuildBarCard(s, f, bar, { flat = CASTS })
    s.only(ALL)
    s.action("Für alle Zauberleisten …", 220, "Gleiches Aussehen, Ticks und Farben: Seite „Zauberleisten“",
        function() ns.Settings:Open("castbars") end)
end

local function behaviour(s, f, apply)
    local UI, B = ns.UI, ns.OwnFramesBlocks
    s.section("Verhalten")
    s.only(ALL)
    s.check("Aggro als farbiger Rand (gelb, orange, rot)", get("threat"), set("threat"), apply)
    s.check("Tooltip beim Überfahren", get("tooltip"), set("tooltip"), apply)
    s.note("Linksklick wählt das Ziel, Rechtsklick öffnet Blizzards Menü. Größe und Platz ändern sich nur außerhalb des Kampfes.")
    s.check("Symbole für Wiederbelebung, Beschwörung und andere Phase (Gruppe, Ziel, Fokus)", get("statusIcons"),
        set("statusIcons"), apply)
    s.check("Aktuelles Ziel in Gruppe und Boss hell umranden", get("targetBorder"), set("targetBorder"), apply)
    s.more(true)
    local function threat() return get("threat")() ~= false end
    s.needs(threat, "Aggro als farbiger Rand (gelb, orange, rot)")
    s.check("Aggro-Rand pulsiert leicht", get("threatPulse"), set("threatPulse"), apply)
    s.check("Aggro auch an Ziel, Fokus und Boss zeigen", get("threatEnemy"), set("threatEnemy"), apply)
    s.needs(function() return threat() and round() end, ROUND)
    s.row("Aggro im Design „Rund“", UI.Choice(f, { { "ring", "Nur Porträtring" }, { "all", "Ring und Balkenrand" } },
        function() return get("threatRound")() or "ring" end, set("threatRound"), apply))
    s.needs(nil)
    s.action("Tooltips im Kampf …", 190, "Steht auf der Seite „Tooltips“ unter „Platz“",
        function() ns.Settings:Open("tooltips", "place") end)
    s.action("Blizzards Fenster einstellen", 220, "Rand, Balken, Texte und Platz von Blizzards Fenstern; zu sehen, solange BoroUIs eigene aus sind",
        function() ns.Settings:Open("unitframes") end)
    s.more(false)
    -- Everything only the designer sets: the search finds each word at this button.
    s.only(nil)
    local open = s.action("Nur im Designer …", 200, "Das stellt nur der Designer ein, je Fenster",
        function() P.OpenDesigner(key()) end)
    for _, line in ipairs(B.DESIGNER_ONLY) do s.note(line) end
    for _, term in ipairs(B.DESIGNER_TERMS) do s.search(term, open, "Nur im Designer") end
end

function P.Build()
    local OF = ns.OwnFramesModule
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), areas = P.AREAS, area = P.area, shared = "general" })
    local function apply() OF:ApplyChanged() s.refresh() end
    sizeAndPlace(s, f, apply)
    health(s, f, apply)
    power(s, f, apply)
    texts(s, f, apply)
    portrait(s, f, apply)
    auras(s, f, apply)
    castBar(s, f)
    behaviour(s, f, apply)

    local head
    head = ns.FlatHead.Attach(s, f, {
        title = "Spieler, Ziel, Fokus",
        switch = { label = "Eigene Einheitenfenster (Blizzards aus)", reload = true,
            get = function() return ns.ModulesPage.FeatureOn("OwnFrames") end,
            set = function(v) ns.ModulesPage.SetFeature("OwnFrames", v) end, onChange = ns.Settings.RefreshNav,
            hint = "Spieler, Ziel, Fokus, Begleiter, Gruppe, Raid und Boss. Ein- und Ausschalten wirkt nach /reload." },
        buttons = {
            { "preview", "Im Spiel zeigen", 116, function() if OF.SetPreview then OF.SetPreview(not OF.IsPreview()) end end,
                "Alle Fenster mit Beispielwerten zeigen, bis zum Kampf" },
            { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne(P.MoverOf(P.area)) end,
                "Fenster, Zauberleisten und Ressourcen an ihren Platz ziehen" },
        },
        copy = {
            choices = function()
                local out = {}
                for _, k in ipairs(WINDOWS) do if k ~= key() then out[#out + 1] = { k, P.NAMES[k] } end end
                return out
            end,
            run = function(from)
                OF.CopyFrame(from, key(), "all")
                apply()
            end,
        },
        preview = function(parent, page) return ns.UnitPreview.Build(parent, page, key) end,
        onArea = function(k)
            P.area = k
            if k ~= "general" then window = k end
            head.copy:SetEnabled(k ~= "general")
        end,
    })
    local show = head.buttons.preview
    function show:SetOn(on) self.label:SetText(L(on and "Vorschau beenden" or "Im Spiel zeigen")) end
    P.WatchPreview(show)
    return s.finish()
end
