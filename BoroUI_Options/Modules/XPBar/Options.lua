local ns = BoroUI_NS

-- The page "Erfahrungsbalken" of the settings window.
local Options = {}
ns.XPBarOptions = Options

-- Areas of the older page and what they are now.
local PLACES = { bar = { nil, "Größe und Platz" }, text = { nil, "Texte" }, modes = { nil, "Inhalt" } }
local page

local function cfg() return ns.Config:Get("xpbar") end
local function apply() if ns.XPBar then ns.XPBar:Apply() end end
local function getter(k) return function() return cfg()[k] end end
local function setter(k) return function(v) cfg()[k] = v end end

local function build()
    local UI, L = ns.UI, ns.L
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), places = PLACES })
    s.section("Größe und Platz")
    local size = ns.SizeRows.XPBar()
    s.steps(size.steps)
    s.rows(size)

    s.section("Aussehen")
    s.row("Design", UI.SwatchPick(f, "plan", { { "bar", "Balken" }, { "line", "Linie" } }, getter("design"), setter("design"),
        function() apply() s.refresh() end, UI.PLANS.xp))
    s.note("„Linie“: ohne Kasten und Teilstriche, die Enden schräg. Die Prozentzahl steht am linken Ende, der übrige Text kommt, wenn die Maus darüber ist.")
    s.needs(function() return cfg().design == "line" end, "Design: Linie")
    s.row("Dicke der Linie", UI.Stepper(f, getter("lineHeight"), setter("lineHeight"), 2, 10, 1, ns.Theme.Px, apply))
    s.needs(nil)
    s.row("Farbe", UI.Choice(f, { { "glut", "Glut" }, { "class", "Klasse" }, { "classic", "Klassisch" } },
        getter("color"), setter("color"), apply))
    s.row("Textur", UI.SwatchPick(f, "bar", function()
        local out = { { "metal", "Metall" } }
        for _, c in ipairs(ns.Look:BarChoices()) do if c[1] ~= "gradient" then out[#out + 1] = c end end
        return out
    end, getter("texture"), setter("texture"), apply))
    s.wide()
    s.needs(function() return cfg().design ~= "line" end, "Design: Balken")
    s.row("Hintergrund und Rand", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" },
        { "none", "Ohne" } }, getter("borderColor"), setter("borderColor"), apply))
    s.needs(nil)

    s.section("Inhalt")
    s.row("Balken zeigt", UI.Choice(f, { { "auto", "Automatisch" }, { "xp", "Erfahrung" }, { "rep", "Ruf" },
        { "honor", "Ehre" } }, getter("mode"), setter("mode"), apply))
    s.note("„Automatisch“ zeigt Erfahrung und auf Höchststufe, was darunter gewählt ist.")
    s.row("Auf Höchststufe", UI.Choice(f, { { "rep", "Beobachteten Ruf" }, { "hide", "Nichts" } },
        getter("atMax"), setter("atMax"), apply))
    s.row("Zweiter Balken", UI.Choice(f, { { "none", "Keiner" }, { "rep", "Ruf" }, { "honor", "Ehre" } },
        getter("secondBar"), setter("secondBar"), apply))
    s.note("Ein schmaler Balken unter (senkrecht: neben) dem ersten")
    -- What lies behind the fill: rested XP, quest XP ready to turn in, every quest.
    s.check("Erholte Erfahrung zeigen", getter("restedBar"), setter("restedBar"), apply)
    s.note("Kühler Ton mit feiner Endmarke hinter der Füllung")
    s.row("Quest-Erfahrung", UI.Choice(f, { { "off", "Aus" }, { "done", "Fertige Quests" }, { "all", "Alle Quests" } },
        function() return not cfg().questBar and "off" or cfg().questAll and "all" or "done" end,
        function(v) cfg().questBar, cfg().questAll = v ~= "off", v == "all" end, apply))
    s.note("Fertige Quests (noch nicht abgegeben): Bronze direkt hinter der Füllung, Marke in Bernstein. Übrige Quests: dieselbe Bronze, blasser.")

    s.section("Texte")
    s.row("Zeigen", UI.Choice(f, { { "always", "Immer" }, { "hover", "Maus darüber" }, { "off", "Aus" } },
        getter("text"), setter("text"), apply))
    s.needs(function() return cfg().text ~= "off" end, "Zeigen: nicht „Aus“")
    s.row("Platz", UI.Choice(f, { { "inside", "Im Balken" }, { "above", "Oben" }, { "below", "Unten" } },
        getter("textPos"), setter("textPos"), apply))
    s.note("Im Balken ab 14\194\160px Höhe, sonst daneben.")
    s.row("Vorlage", UI.Dropdown(f, 240, ns.XPText.Choices(), getter("textPreset"), setter("textPreset"), apply))
    s.fine()
    -- Typing in the field chooses the own template.
    local box = UI.Input(f, 160, "z. B. {prozent} · {quest}")
    box:SetMaxLetters(120)
    local function save()
        local o = cfg()
        o.textCustom = box:GetText() or ""
        if o.textPreset ~= "custom" then
            o.textPreset = "custom"
            Options:Refresh()
        end
        apply()
    end
    box:HookScript("OnTextChanged", function(_, user) if user then UI.Edit(box, save, box) end end)
    function box:Refresh() if not self:HasFocus() then self:SetText(cfg().textCustom or "") end end
    Options.templateBox = box  -- tests
    s.row("Eigene Vorlage", box)
    s.note("Platzhalter: {aktuell} {max} {fehlend} {prozent} {stufe} {quest} {questprozent} {alle} {erholt} {erholtprozent} {nachabgabe} {sitzung} {prostunde} {zeit}")
    s.row("Schriftgröße", UI.Stepper(f, getter("textSize"), setter("textSize"), 0, 20, 0.5,
        function(v) return v == 0 and L("Automatisch") or ("%s pt"):format(v) end, apply))
    s.row("Zahlen", UI.Choice(f, { { "full", "12.345" }, { "short", "12.3k" } }, getter("numberFormat"),
        setter("numberFormat"), apply))
    s.fineEnd()

    s.section("Verhalten")
    s.check("Im Kampf ausblenden", getter("hideInCombat"), setter("hideInCombat"), apply)
    s.check("Tooltip zeigen", getter("tooltip"), setter("tooltip"), apply)
    s.note("Mit Erfahrung pro Stunde und Zeit bis zur Stufe")
    s.check("Kurze Meldung bei Erfahrungsgewinn", getter("gainText"), setter("gainText"), apply)
    s.search("Kurze Meldung bei Erfahrungsgewinn am Balken", f.cells[#f.cells])
    s.fine()
    s.action("Sitzung zurücksetzen", 200, "Erfahrung dieser Sitzung und pro Stunde neu zählen (auch per Rechtsklick auf den Balken)",
        function() if ns.XPBar and ns.XPBar.ResetSession then ns.XPBar.ResetSession() end end)
    s.fineEnd()

    ns.FlatHead.Attach(s, f, {
        title = "Erfahrungsbalken",
        preview = ns.XPPreview.Build,
        switch = { label = "Erfahrungsbalken von BoroUI", reload = true, onChange = ns.Settings.RefreshNav,
            get = function() return ns.Config:IsModuleEnabled("XPBar") end,
            set = function(v) ns.Config:SetModuleEnabled("XPBar", v) end,
            hint = "Ein Balken für Erfahrung, Ruf und Ehre; Blizzards Balken ist dann aus" },
        buttons = {
            { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("XPBar") end,
                "Den Balken in BoroUIs Bearbeitungsmodus an seinen Platz ziehen" },
        },
    })
    return s.finish()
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
