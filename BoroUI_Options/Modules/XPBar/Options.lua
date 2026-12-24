local ns = BoroUI_NS

-- The page "Erfahrungsbalken" of the settings window.
local Options = {}
ns.XPBarOptions = Options

Options.AREAS = { { "bar", "Balken" }, { "text", "Text" }, { "modes", "Inhalt und Verhalten" } }
-- Label and limits shared with the quick settings (QuickSettings.lua): label, min, max, step.
Options.WIDTH = { "Breite", 200, 1600, 20 }
Options.HEIGHT = { "Höhe", 6, 30, 2 }
Options.area = "bar"
local page

local function cfg() return ns.Config:Get("xpbar") end
local function apply() if ns.XPBar then ns.XPBar:Apply() end end
local function getter(k) return function() return cfg()[k] end end
local function setter(k) return function(v) cfg()[k] = v end end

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
            ns.BlizzardPage.MoveTile("Balken verschieben", "Den Balken in BoroUIs Bearbeitungsmodus an seinen Platz ziehen", "XPBar"),
        },
    })

    -- Balken: size and look.
    s.area("bar", "Balken")
    s.section("Größe")
    s.action("Platz und Größe …", 190, "Öffnet den Bearbeitungsmodus: Breite und Höhe stehen neben dem Balken",
        function() ns.BlizzardPage.MoveOne("XPBar") end)
    s.row("Ausrichtung", UI.Choice(f, { { "horizontal", "Waagerecht" }, { "vertical", "Senkrecht" } },
        getter("orientation"), setter("orientation"), apply))
    s.section("Aussehen", "Füllung, Fläche und Rand des Balkens")
    s.row("Farbe", UI.Choice(f, { { "glut", "Glut" }, { "class", "Klasse" }, { "classic", "Klassisch" } },
        getter("color"), setter("color"), apply))
    s.row("Textur", UI.Dropdown(f, 220, function()
        local out = { { "metal", "Metall" } }
        for _, c in ipairs(ns.Look:BarChoices()) do if c[1] ~= "gradient" then out[#out + 1] = c end end
        return out
    end, getter("texture"), setter("texture"), apply))
    s.row("Hintergrund und Rand", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" },
        { "none", "Ohne" } }, getter("borderColor"), setter("borderColor"), apply))
    -- What lies behind the fill: rested XP, quest XP ready to turn in, every quest.
    s.section("Abschnitte hinter der Füllung", "Was noch kommt, in eigenen, ruhigen Tönen")
    s.check("Erholte Erfahrung im Balken zeigen", getter("restedBar"), setter("restedBar"), apply)
    s.row("Quest-Erfahrung", UI.Choice(f, { { "off", "Aus" }, { "done", "Fertige Quests" }, { "all", "Alle Quests" } },
        function() return not cfg().questBar and "off" or cfg().questAll and "all" or "done" end,
        function(v) cfg().questBar, cfg().questAll = v ~= "off", v == "all" end, apply))
    s.note("Erholt: kühler Ton mit feiner Endmarke. Fertige Quests (noch nicht abgegeben): Bronze direkt hinter der Füllung, Marke in Bernstein. Übrige Quests: dieselbe Bronze, blasser.")

    -- Text: when, where, how large, and what it says.
    s.area("text", "Text")
    s.section("Anzeige", "Wann und wo der Text steht")
    s.row("Zeigen", UI.Choice(f, { { "always", "Immer" }, { "hover", "Maus darüber" }, { "off", "Aus" } },
        getter("text"), setter("text"), apply))
    local function textOn() return cfg().text ~= "off" end
    s.needs(textOn)
    s.fine()
    s.row("Textgröße", UI.Stepper(f, getter("textSize"), setter("textSize"), 0, 20, 0.5,
        function(v) return v == 0 and L("Automatisch") or ("%s pt"):format(v) end, apply))
    s.row("Zahlen", UI.Choice(f, { { "full", "12.345" }, { "short", "12.3k" } }, getter("numberFormat"),
        setter("numberFormat"), apply))
    s.fineEnd()
    s.row("Platz", UI.Choice(f, { { "inside", "Im Balken" }, { "above", "Oben" }, { "below", "Unten" } },
        getter("textPos"), setter("textPos"), apply))
    s.note("Im Balken ab 14\194\160px Höhe, sonst daneben.")
    -- Text kit: a ready template or an own one.
    s.section("Vorlage", "Was im Text steht: fertige oder eigene Vorlage")
    s.needs(textOn)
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
    box:HookScript("OnTextChanged", function(_, user) if user then UI.Edit(box, save, box) end end)
    box.Refresh = function() if not box:HasFocus() then box:SetText(cfg().textCustom or "") end end
    Options.templateBox = box  -- tests
    s.row("Eigene Vorlage", box)
    s.note("Platzhalter: {aktuell} {max} {fehlend} {prozent} {stufe} {quest} {questprozent} {alle} {erholt} {erholtprozent} {nachabgabe} {sitzung} {prostunde} {zeit}")
    -- What the bar shows and when.
    s.area("modes", "Inhalt und Verhalten")
    s.section("Inhalt", "Was der Balken zeigt")
    s.row("Balken zeigt", UI.Choice(f, { { "auto", "Automatisch" }, { "xp", "Erfahrung" }, { "rep", "Ruf" },
        { "honor", "Ehre" } }, getter("mode"), setter("mode"), apply))
    s.fine()
    s.row("Auf Höchststufe", UI.Choice(f, { { "rep", "Beobachteten Ruf" }, { "hide", "Nichts" } },
        getter("atMax"), setter("atMax"), apply))
    s.note("„Automatisch“ zeigt Erfahrung und auf Höchststufe, was darunter gewählt ist.")
    s.fineEnd()
    s.row("Zweiter Balken", UI.Choice(f, { { "none", "Keiner" }, { "rep", "Ruf" }, { "honor", "Ehre" } },
        getter("secondBar"), setter("secondBar"), apply))
    s.note("Ein schmaler Balken unter (senkrecht: neben) dem ersten")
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
