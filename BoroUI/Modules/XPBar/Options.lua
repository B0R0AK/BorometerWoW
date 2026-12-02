local _, ns = ...

-- The page "Erfahrungsbalken" (key "xpbar", /boro xp; redesign 02.12.2026 like the pages of
-- "Boroframes", wishes: "dass jeder Button klar ist, was er macht" and "warum muss ich in mehreren
-- Bereichen klicken"): a page of the settings window on its sheet (Settings.Sheet) instead of an
-- embedded dialog. A head with the module's switch and the move tile, then areas by the thing
-- edited: Balken (size, look, second bar), Text (what, where, font, colours), Modi (what the bar
-- shows, at max level, in combat, tooltip). Everything applies live. 02.12.2026: the parts behind
-- the fill (rested, quests), the text kit (template, own template) and the note on a gain.
local Options = {}
ns.XPBarOptions = Options

Options.AREAS = { { "bar", "Balken" }, { "text", "Text" }, { "modes", "Modi" } }
Options.area = "bar"
local page

local function cfg() return ns.Config:Get("xpbar") end
local function apply() if ns.XPBar then ns.XPBar:Apply() end end
local function getter(k) return function() return cfg()[k] end end
local function setter(k) return function(v) cfg()[k] = v end end
local function px(v) return ("%d\194\160px"):format(v) end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode).
function Options.AreaOf(id)
    if id == "XPBar" then return "bar" end
end

local function build()
    local UI = ns.UI
    local Head = ns.PageHead
    local L = ns.L
    local s, f = Head.Sheet({
        page = "xpbar", areas = Options.AREAS,
        get = function() return Options.area end, set = function(k) Options.area = k end,
        switch = { label = "Erfahrungsbalken von BoroUI",
            get = function() return ns.Config:IsModuleEnabled("XPBar") end,
            set = function(v) ns.Config:SetModuleEnabled("XPBar", v) end,
            hint = "Ein Balken für Erfahrung, Ruf und Ehre; Blizzards Balken ist dann aus. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "move", "Balken verschieben", "Den Balken an seinen Platz ziehen; im Edit Mode geht es ebenso",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
        },
    })

    -- Balken: size, look and the thin second bar.
    s.area("bar", "Balken")
    s.section("Größe")
    s.row("Breite", UI.Stepper(f, getter("width"), setter("width"), 200, 1600, 20, px, apply))
    s.row("Höhe", UI.Stepper(f, getter("height"), setter("height"), 6, 30, 2, px, apply))
    s.row("Ausrichtung", UI.Choice(f, { { "horizontal", "Waagerecht" }, { "vertical", "Senkrecht" } },
        getter("orientation"), setter("orientation"), apply))
    s.section("Aussehen", "Füllung, Fläche und Rahmen des Balkens")
    s.row("Farbe", UI.Choice(f, { { "glut", "Glut" }, { "class", "Klasse" }, { "classic", "Klassisch" } },
        getter("color"), setter("color"), apply))
    s.row("Textur", UI.Dropdown(f, 220, function()
        local out = { { "metal", "Metall" } }
        for _, c in ipairs(ns.Look:BarChoices()) do if c[1] ~= "gradient" then out[#out + 1] = c end end
        return out
    end, getter("texture"), setter("texture"), apply))
    s.row("Teilstriche", UI.Choice(f, { { 0, "Keine" }, { 10, "10" }, { 20, "20" } }, getter("ticks"), setter("ticks"), apply))
    s.check("Glühen am Ende der Füllung", getter("glow"), setter("glow"), apply)
    s.sub("Fläche und Rahmen")
    s.row("Deckkraft", UI.Stepper(f, getter("plateAlpha"), setter("plateAlpha"), 0.2, 1, 0.05, pct, apply))
    s.row("Rahmenfarbe", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        getter("borderColor"), setter("borderColor"), apply))
    -- What lies behind the fill (02.12.2026): rested XP, quest XP ready to turn in, every quest.
    s.section("Abschnitte hinter der Füllung", "Was noch kommt, in eigenen, ruhigen Tönen")
    s.check("Erholte Erfahrung im Balken zeigen", getter("restedBar"), setter("restedBar"), apply)
    s.check("Erfahrung aus fertigen Quests zeigen", getter("questBar"), setter("questBar"), apply)
    s.check("Auch alle übrigen Quests im Log zeigen (leiser)", getter("questAll"), setter("questAll"), apply)
    s.note("Erholt: kühler Ton mit feiner Endmarke. Fertige Quests (noch nicht abgegeben): Bronze direkt hinter der Füllung, Marke in Bernstein. Übrige Quests: dieselbe Bronze, blasser.")
    s.section("Zweiter Balken", "Ein schmaler Balken unter (senkrecht: neben) dem ersten")
    s.row("Zeigt", UI.Choice(f, { { "none", "Keiner" }, { "rep", "Ruf" }, { "honor", "Ehre" } },
        getter("secondBar"), setter("secondBar"), apply))
    s.row("Höhe", UI.Stepper(f, getter("secondHeight"), setter("secondHeight"), 2, 12, 1, px, apply))

    -- Text: when and where, the parts, the type, the colours.
    s.area("text", "Text")
    s.section("Anzeige", "Wann und wo der Text steht")
    s.row("Zeigen", UI.Choice(f, { { "always", "Immer" }, { "hover", "Bei Maus darüber" }, { "off", "Aus" } },
        getter("text"), setter("text"), apply))
    s.row("Ort", UI.Dropdown(f, 220, { { "inside", "Im Balken" }, { "outside", "Daneben (zur Bildschirmmitte)" },
        { "above", "Oben" }, { "below", "Unten" }, { "left", "Links" }, { "right", "Rechts" } },
        getter("textPos"), setter("textPos"), apply))
    s.note("Im Balken ab 14\194\160px Höhe, sonst daneben.")
    -- Text kit (02.12.2026): a ready template, the parts below, or an own template.
    s.section("Vorlage", "Was im Text steht: fertige Vorlage, Teile oder eigene Vorlage")
    local XT = ns.XPText
    s.row("Vorlage", UI.Dropdown(f, 240, XT.Choices(), getter("textPreset"), setter("textPreset"), apply))
    local box = UI.Input(f, 300, "z. B. {prozent} · {quest}")
    box:SetMaxLetters(120)
    -- Typing in the field chooses the own template.
    local function save()
        local o = cfg()
        o.textCustom = box:GetText() or ""
        if o.textPreset ~= "custom" then
            o.textPreset = "custom"
            if page and page.Refresh then page.Refresh() end
        end
        apply()
    end
    box:HookScript("OnTextChanged", function(_, user) if user then save() end end)
    box.Refresh = function() if not box:HasFocus() then box:SetText(cfg().textCustom or "") end end
    Options.templateBox = box  -- tests
    s.row("Eigene Vorlage", box)
    s.note("Platzhalter: {aktuell} {max} {fehlend} {prozent} {stufe} {quest} {questprozent} {alle} {erholt} {erholtprozent} {nachabgabe} {sitzung} {prostunde} {zeit}")
    s.sub("Teile")
    for _, sw in ipairs({ { "level", "Stufe" }, { "numbers", "Zahlen" }, { "percent", "Prozent" },
        { "quest", "Quest-Erfahrung" }, { "rested", "Erholt" } }) do
        local key = sw[1]
        s.check(sw[2], function() return cfg().show[key] end, function(v) cfg().show[key] = v end, apply)
    end
    s.note("Die Teile gelten mit der Vorlage „Teile wie gewählt“.")
    -- Font and outline from the lists of the designers (Look:TextFontChoices, Look.OUTLINE_LIST).
    s.section("Schrift")
    s.row("Schrift", UI.Dropdown(f, 220, function() return ns.Look:TextFontChoices() end, getter("textFont"),
        setter("textFont"), apply, function(k) return ns.Look:FontPath(k) end))
    s.row("Größe", UI.Stepper(f, getter("textSize"), setter("textSize"), 0, 20, 0.5,
        function(v) return v == 0 and L("Automatisch") or ("%s pt"):format(v) end, apply))
    s.row("Kontur", UI.Dropdown(f, 240, function() return ns.Look:OutlineChoices() end,
        function() return cfg().textEdge or "shadow" end, setter("textEdge"), apply))
    s.section("Farben und Zahlen")
    s.row("Stufe", UI.Choice(f, { { "text", "Hell" }, { "accent", "Akzent" } }, getter("levelColor"),
        setter("levelColor"), apply))
    s.row("Prozent", UI.Choice(f, { { "accent", "Akzent" }, { "text", "Hell" } }, getter("percentColor"),
        setter("percentColor"), apply))
    s.row("Zahlen", UI.Choice(f, { { "full", "12.345" }, { "short", "12.3k" } }, getter("numberFormat"),
        setter("numberFormat"), apply))

    -- Modi: what the bar shows and when.
    s.area("modes", "Modi")
    s.section("Inhalt", "Was der Balken zeigt")
    s.row("Balken zeigt", UI.Choice(f, { { "auto", "Automatisch" }, { "xp", "Erfahrung" }, { "rep", "Ruf" },
        { "honor", "Ehre" } }, getter("mode"), setter("mode"), apply))
    s.row("Auf Höchststufe", UI.Choice(f, { { "rep", "Beobachteten Ruf" }, { "hide", "Nichts" } },
        getter("atMax"), setter("atMax"), apply))
    s.note("„Automatisch“ zeigt Erfahrung und auf Höchststufe, was darunter gewählt ist.")
    s.section("Verhalten")
    s.check("Im Kampf ausblenden", getter("hideInCombat"), setter("hideInCombat"), apply)
    s.check("Tooltip mit Erfahrung pro Stunde und Zeit bis zur Stufe", getter("tooltip"), setter("tooltip"), apply)
    s.check("Kurze Meldung bei Erfahrungsgewinn am Balken", getter("gainText"), setter("gainText"), apply)
    s.action("Sitzung zurücksetzen", 200, "Erfahrung dieser Sitzung und pro Stunde neu zählen (auch per Rechtsklick auf den Balken)",
        function() if ns.XPBar and ns.XPBar.ResetSession then ns.XPBar.ResetSession() end end)

    return Head.Finish(s, f, Options.area)
end

function Options:Refresh()
    if page and page.Refresh then page.Refresh() end
end

-- As a page of the settings window (Settings.lua).
function Options:Frame()
    if not page then page = build() end
    return page
end

function Options:Toggle()
    ns.Settings:Toggle("xpbar")
end
