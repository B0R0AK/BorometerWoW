local ns = BoroUI_NS
local L = ns.L

-- The page "Damage Meter" of the settings window; everything applies live. With Details loaded only
-- the Details part shows.
local Options = {}
ns.MeterOptions = Options
local DMS = ns.DamageMeterSkin

-- Without Details its chip is greyed and the area says the addon is not loaded.
Options.AREAS = { { "general", "Allgemein" }, { "rows", "Zeilen" }, { "head", "Kopf" }, { "window", "Fenster" },
    { "breakdown", "Aufschlüsselung" }, { "link", "Mehrere Fenster" }, { "details", "Details" },
    { "blizzard", "Blizzards Layout" } }
Options.area = "general"
local page

local function cfg() return ns.Config:Get("meter") end

local function apply()
    if ns.DamageMeterSkin and ns.DamageMeterSkin.ApplyAll then ns.DamageMeterSkin.ApplyAll() end
end

local function setter(key) return function(v) cfg()[key] = v end end
local function getter(key) return function() return cfg()[key] end end
-- Head and frame settings go to all windows (1) or only to window 2 or 3.
local target = 1
local function winGet(key)
    return function()
        local own = (cfg().win or {})[target]
        if own and own[key] ~= nil then return own[key] end
        return cfg()[key]
    end
end
local function winSet(key)
    return function(v)
        local o = cfg()
        if target == 1 then o[key] = v return end
        o.win = o.win or {}
        o.win[target] = o.win[target] or {}
        o.win[target][key] = v
    end
end
Options._target, Options._winSet = function(n) target = n end, winSet  -- tests
local pct = ns.Theme.Pct
local function pt(v) return ("%s pt"):format((v % 1 == 0) and ("%d"):format(v) or ("%.1f"):format(v)) end

-- Is Details loaded?
local function D_LOADED()
    return (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Details")) and true or false
end
Options.DetailsLoaded = D_LOADED

-- Mover ids to page areas.
function Options.AreaOf(id)
    if id == "Holder_meter" then return D_LOADED() and "details" or "window" end
end

-- Widths of the colour edge.
local EDGE = { narrow = 3, wide = 6 }

-- Area "Zeilen".
local function buildRows(s, f, onChange)
    local UI = ns.UI
    s.section("Balken", "Farbe, Füllung und Form der Balken")
    s.row("Farbe", UI.Choice(f, { { "class", "Klasse" }, { "amber", "Akzent" }, { "series", "Reihenfarben" } },
        getter("colorMode"), setter("colorMode"), onChange))
    local function barChoices()
        local out = ns.Look:BarChoices()
        table.insert(out, 3, { "fade", "Auslaufend" })
        return out
    end
    s.row("Textur", UI.Dropdown(f, 220, barChoices, getter("barTexture"), setter("barTexture"), onChange))
    s.fine()
    s.row("Füllung", UI.Stepper(f, getter("fill"), setter("fill"), 0.3, 1, 0.05, pct, onChange))
    s.fineEnd()
    s.row("Farbkante", UI.Choice(f, { { "off", "Aus" }, { "narrow", "Schmal" }, { "wide", "Breit" } },
        function()
            if not cfg().edge then return "off" end
            return (cfg().edgeWidth or EDGE.narrow) < 5 and "narrow" or "wide"
        end,
        function(v)
            cfg().edge = v ~= "off"
            if EDGE[v] then cfg().edgeWidth = EDGE[v] end
        end, onChange))

    s.section("Symbole und eigene Zeile")
    s.row("Symbole", UI.Choice(f, { { "frame", "Mit Rand" }, { "round", "Rund" }, { "plain", "Ohne Rand" },
        { "hide", "Aus" } }, getter("iconStyle"), setter("iconStyle"), onChange))
    s.row("Eigene Zeile", UI.Choice(f, { { "off", "Aus" }, { "edge", "Goldkante" }, { "wash", "Schimmer" } },
        getter("self"), setter("self"), onChange))
    s.check("Rang vor dem Namen zeigen (1., 2., 3.)", getter("rank"), setter("rank"), onChange)

    s.section("Namen und Zahlen", "Größe und Farbe; Schrift, Kontur und Größe je Text im Zeilen-Designer")
    -- One size for both texts of a row; shows the names' size.
    s.row("Textgröße der Zeilen", UI.Stepper(f, getter("nameSize"),
        function(v) cfg().nameSize, cfg().valueSize = v, v end, 9, 20, 0.5, pt, onChange))
    s.sub("Namen")
    s.row("Farbe", UI.Choice(f, { { "text", "Hell" }, { "row", "Zeilenfarbe" } },
        getter("nameColor"), setter("nameColor"), onChange))
    s.sub("Zahlen")
    s.row("Farbe", UI.Choice(f, { { "white", "Weiß" }, { "gold", "Akzent" }, { "row", "Zeilenfarbe" } },
        getter("valueColor"), setter("valueColor"), onChange))
end

local function buildDetails(s, f)
    local UI = ns.UI
    -- Details: the standard look; each button acts on its click only, after combat.
    s.section("Details", "BoroUIs Vorgabe für Details: Zeilen 30 px ohne Symbole, flache Balken in Klassenfarbe, durchsichtig")
    local function run(fn)
        return function()
            if ns.DetailsSkin and Details then fn() else ns.Debug.Print(L("Details ist nicht geladen.")) end
        end
    end
    s.action("BoroUI-Skin auf alle Details-Fenster anwenden", 320,
        "Nur das Aussehen: jedes Details-Fenster bekommt den Skin „BoroUI“; Größe, Platz und Inhalt bleiben, eigene Änderungen am Aussehen nicht",
        run(function() ns.DetailsSkin.ApplyToAll() end))
    s.action("Zwei gekoppelte Details-Fenster", 280,
        "Aussehen und Fenster: ein zweites Fenster unter dem ersten, beide im Skin und in den Größen der Vorlage",
        run(function() ns.DetailsSkin.CreateLinked() end))
    -- Profile template: two clicks, the second says what happens.
    local prof
    prof = s.action("Details-Profil „BoroUI“ anlegen", 280,
        "Alles: zweimal klicken, legt das Profil in Details an (zwei Fenster, Zahlenformat, Segmente) und schaltet darauf um",
        run(function()
            local P = ns.DetailsProfile
            if prof.confirm.Click() then return end
            -- One profile per colour theme; the click acts on the theme in use.
            local name = P.Name()
            if P.Exists() then
                prof.confirm.Arm(L("„%s“ überschreiben?"):format(name), function() P.Create(true) end,
                    L("Details hat schon ein Profil „%s“: der zweite Klick füllt es neu mit der Vorlage und schaltet darauf um."):format(name))
            else
                prof.confirm.Arm(L("„%s“ anlegen und umschalten?"):format(name), function() P.Create(false) end,
                    L("Details schaltet auf das neue Profil um; dein jetziges Profil bleibt gespeichert (Details, Optionen, Profile)."))
            end
        end))
    -- The button names the profile of the colour theme in use.
    prof.confirm = ns.DesignKit.Confirm(prof, function()
        return L("Details-Profil „%s“ anlegen"):format(ns.DetailsProfile.Name())
    end, 6, prof.hintText)
    prof.confirm.Disarm()
    -- The skin's ground.
    s.row("Hintergrund", UI.Stepper(f, function() return ns.DetailsSkin and ns.DetailsSkin.Ground() or 0 end,
        function(v) if ns.DetailsSkin then ns.DetailsSkin.SetGround(v) else ns.Config:Get("detailsskin").bgAlpha = v end end,
        0, 1, 0.05, function(v) return v == 0 and L("Durchsichtig") or pct(v) end))
end

local function build()
    local UI = ns.UI
    local Head = ns.PageHead
    local details = D_LOADED()
    local function onChange() apply() end
    local tiles
    if details then
        tiles = {
            { "details", "Skin auf alle Details-Fenster", "Der BoroUI-Skin für jedes Details-Fenster",
                function() if ns.DetailsSkin and Details then ns.DetailsSkin.ApplyToAll() end end },
            { "linked", "Zwei Details-Fenster koppeln", "Ein zweites Fenster, an das erste gehängt",
                function() if ns.DetailsSkin and Details then ns.DetailsSkin.CreateLinked() end end },
        }
    else
        tiles = {
            { "designer", "Zeilen-Designer", "Symbol, Balken, Name und Zahl einer Zeile frei anordnen",
                function() DMS.RowDesigner.Open() end, hot = true },
            -- Blizzard's own command opens the Edit Mode.
            { "editmode", "Edit Mode öffnen", "Blizzards eigene Einstellungen des Meters in Blizzards Fenster ändern",
                function() Head.CloseSettings() end, macro = _G.SLASH_EDITMODE1 or "/editmode" },
            ns.BlizzardPage.MoveTile("Fenster verschieben", "Das Meter mit BoroUIs Rahmen an seinen Platz ziehen",
                "Holder_meter", "meter", "Geht nur mit „BoroUI platziert das Meter (riskant)“ (Bereich „Fenster“)"),
        }
    end
    local areas = details and { { "details", "Details" } } or Options.AREAS
    local s, f = Head.Sheet({
        page = "meter", areas = areas,
        get = function() return Options.area end, set = function(k) Options.area = k end,
        switch = { label = "Damage Meter mit BoroUI-Skin",
            get = function() return ns.Config:IsModuleEnabled("DamageMeterSkin") end,
            set = function(v) ns.Config:SetModuleEnabled("DamageMeterSkin", v) end,
            hint = details and "Details ist geladen: BoroUI setzt nur das Aussehen über den Skin. Ein- und Ausschalten wirkt nach /reload."
                or "Blizzards eingebautes Meter in BoroUIs Farben und Flächen. Ein- und Ausschalten wirkt nach /reload." },
        tiles = tiles,
    })

    if details then
        -- With Details loaded the Blizzard meter's settings are hidden.
        s.area("details", "Details")
        buildDetails(s, f)
        s.note("Größe, Zeilen, Inhalt, Schriftgrößen und Fenster stellst du in Details' eigenen Optionen ein (/details). "
            .. "Blizzards Meter-Einstellungen sind ausgeblendet, solange Details läuft.")
        return Head.Finish(s, f, "details")
    end

    -- Area "Allgemein".
    s.area("general", "Allgemein")
    -- The whole look in one click, at the top where it is found.
    s.section("Vorlage", "Ein Klick setzt Zeilen, Kopf und Fenster zusammen; danach lässt sich alles einzeln ändern")
    for _, t in ipairs({
        { "strip", "Vorlage „Streifen“ anwenden",
            "Runde Symbole, Name und Zahl über einem schmalen Balken, das Fenster ohne Karte; der Kopf behält seine Einstellungen" },
        { "lean", "Vorlage „Schmal“ anwenden",
            "Kein Kopfblock, gedämpfte Balken mit Farbkante, goldene Zahlen, durchsichtig" },
        { "details", "Vorlage „Details“ anwenden",
            "Wie BoroUIs Vorgabe für Details: ohne Symbole, flache Balken, durchsichtig, Kopf und Schriften wie in Details" },
    }) do
        s.action(t[2], 240, t[3], function()
            DMS.RowDesigner.Preset(t[1])
            Options:Refresh()
        end)
    end
    s.section("Sichtbarkeit", "Wann das Meter zu sehen ist; mit der Maus darüber immer ganz")
    local function vis() if ns.MeterVisibility then ns.MeterVisibility:Apply() end Options:Refresh() end
    s.row("Zeigen", UI.Choice(f, { { "always", "Immer" }, { "combat", "Im Kampf" }, { "group", "In Gruppe" },
        { "fade", "Abdunkeln" } }, getter("visibility"), setter("visibility"), vis))
    s.fine()
    s.needs(function() return cfg().visibility == "fade" end)
    s.row("Abgedunkelt", UI.Stepper(f, getter("fadeAlpha"), setter("fadeAlpha"), 0.1, 0.9, 0.05, pct, vis))
    s.fineEnd()
    s.bare()
    local reset
    reset = s.action("Alle Meter-Einstellungen zurücksetzen", 280, "Noch einmal klicken; Farben, Zeilen, Kopf und Fenster auf BoroUIs Vorgabe",
        function()
            if reset.confirm.Click() then return end
            reset.confirm.Arm(L("Wirklich zurücksetzen?"), function() Options:Reset() end)
        end)
    reset.confirm = ns.DesignKit.Confirm(reset, "Alle Meter-Einstellungen zurücksetzen")

    s.area("rows", "Zeilen")
    buildRows(s, f, onChange)

    s.area("head", "Kopf")
    -- "Fenster 2" and "Fenster 3" store just what differs; the rest follows all windows.
    -- The row stands once and shows in both areas it counts for, "Kopf" and "Fenster".
    local both = s.bare()
    s.row("Gilt für", UI.Choice(f, { { 1, "Alle Fenster" }, { 2, "Fenster 2" }, { 3, "Fenster 3" } },
        function() return target end, function(v) target = v end, function() Options:Refresh() end))
    local onArea = f.onArea
    f.onArea = function(k)
        both.area = k == "window" and "window" or "head"
        onArea(k)
    end
    s.section("Kopf", "Die Leiste mit Art, Sitzung und Knöpfen über den Zeilen")
    s.row("Zeigen", UI.Choice(f, { { "always", "Immer" }, { "hover", "Maus darüber" } },
        getter("headMode"), setter("headMode"), vis))
    s.note("„Zeigen“ gilt immer für alle Fenster.")
    -- Style "only head" has no fill and no frame: their rows are greyed out.
    local function notBare() return winGet("chrome")() ~= "bare" end
    s.needs(notBare)
    -- "Durchsichtig" is an opacity of 0; a colour chosen after it needs a visible one again.
    s.row("Kopf-Hintergrund", UI.Choice(f, { { "theme", "Farbthema" }, { "dark", "Dunkel" }, { "clear", "Durchsichtig" } },
        function()
            local bg = winGet("header")()
            return (winGet("headerAlpha")() or 1) <= 0 and "clear" or bg
        end,
        function(v)
            if v == "clear" then winSet("headerAlpha")(0) return end
            winSet("header")(v)
            if (winGet("headerAlpha")() or 1) <= 0 then winSet("headerAlpha")(0.96) end
        end, onChange))
    s.needs(nil)
    s.check("Kampfzeit zeigen", winGet("timer"), winSet("timer"), onChange)
    s.row("Knöpfe im Kopf", UI.Choice(f, { { "all", "Alle" }, { "noarrow", "Ohne Pfeil" },
        { "gear", "Nur Zahnrad" }, { "none", "Keine" } },
        function()
            local arrow, gear, mini = winGet("showArrow")(), winGet("showGear")(), winGet("showMinimize")()
            if arrow and gear and mini then return "all" end
            if not arrow and gear and mini then return "noarrow" end
            if not arrow and not mini then return gear and "gear" or "none" end
        end,
        function(v)
            winSet("showArrow")(v == "all")
            winSet("showGear")(v ~= "none")
            winSet("showMinimize")(v == "all" or v == "noarrow")
        end, onChange))
    s.note("Pfeil vor dem Titel, Zahnrad und Minimieren; unsichtbar bleiben sie klickbar.")
    s.row("Titel: Größe", UI.Stepper(f, winGet("titleSize"), winSet("titleSize"), 11, 21, 0.5, pt, onChange))

    s.area("window", "Fenster")
    s.section("Fenster", "Fläche und Rand um die Zeilen")
    s.row("Stil", UI.Choice(f, { { "card", "BoroUI-Karte" }, { "bare", "Nur Kopf" }, { "flat", "Flach" } },
        winGet("chrome"), winSet("chrome"), onChange))
    s.needs(notBare)
    s.fine()
    s.row("Deckkraft", UI.Stepper(f, winGet("cardAlpha"), winSet("cardAlpha"), 0, 1, 0.05,
        function(v) return v <= 0 and L("Durchsichtig") or pct(v) end, onChange))
    s.fineEnd()
    s.row("Rand", UI.Choice(f, { { "none", "Kein" }, { "hair", "Fein" }, { "accent", "Akzent" } },
        function() return winGet("border")() and winGet("borderColor")() or "none" end,
        function(v)
            winSet("border")(v ~= "none")
            if v ~= "none" then winSet("borderColor")(v) end
        end, onChange))
    s.needs(nil)

    s.action("Fenster 2 und 3 wieder wie alle", 240, "Löscht die eigenen Kopf- und Fenstereinstellungen von Fenster 2 und 3",
        function()
            cfg().win = {}
            Options:Refresh()
            onChange()
        end)

    ns.BlizzardPage.Meter(s, f)

    s.area("breakdown", "Aufschlüsselung")
    s.section("Aufschlüsselung", "Die Zauber eines Spielers neben dem Meter")
    s.row("Deckkraft", UI.Stepper(f, getter("breakdownAlpha"), setter("breakdownAlpha"), 0.3, 1, 0.05, pct, onChange))
    s.action("Zeilen wie das Meter", 200, "Farbe, Textur, Symbole und Schriftgrößen wieder vom Meter", function()
        local o = cfg()
        o.bdColorMode, o.bdBarTexture, o.bdIconStyle, o.bdNameSize, o.bdValueSize = nil, nil, nil, nil, nil
        Options:Refresh()
        apply()
    end)

    s.area("link", "Mehrere Fenster")
    s.section("Fenster koppeln", "Fenster 2 und 3 hängen an ihrem Vorgänger und ziehen mit")
    local function link() if ns.MeterLink then ns.MeterLink:Apply() end end
    -- Works only while BoroUI places the meter: dimmed otherwise.
    s.enable(s.check("Fenster 1 unten rechts über dem Mikromenü (nur mit „BoroUI platziert das Meter (riskant)“)",
        getter("corner"), setter("corner"), onChange), function() return ns.BlizzardPage.HolderOn("meter") end)
    local SIDE = { { "free", "Frei" }, { "below", "Darunter" }, { "above", "Darüber" }, { "right", "Rechts" },
        { "left", "Links" } }
    for i = 2, 3 do
        s.row(L("Fenster %d an %d"):format(i, i - 1), UI.Choice(f, SIDE,
            function() return (cfg().link or {})[i] or "free" end,
            function(v)
                cfg().link = cfg().link or {}
                cfg().link[i] = v ~= "free" and v or nil
            end, link))
    end

    s.area("details", "Details")
    s.bare()
    s.note("Addon nicht geladen: Details läuft gerade nicht, die Knöpfe hier wirken erst mit Details.")
    buildDetails(s, f)
    s.note("Details stellt Größe, Zeilen und Inhalt in seinen eigenen Optionen ein (/details); der BoroUI-Skin setzt "
        .. "nur das Aussehen.")
    -- The chip in ash, like the skins of addons that are not loaded.
    for _, c in ipairs(f.chips and f.chips.chips or {}) do
        if c.key == "details" then
            c:SetMuted(true)
            f.detailsChip = c  -- tests
        end
    end

    s.area("blizzard", "Blizzards Layout")
    ns.MeterLayoutOptions.Card(s, f)

    return Head.Finish(s, f, Options.area)
end

function Options:Refresh()
    if page and page.Refresh then page.Refresh() end
end

-- Back to the registered defaults.
function Options:Reset()
    ns.Config:Backup("vor: Meter zurücksetzen")
    wipe(cfg())
    ns.Config:Register("meter", ns.Config:Defaults("meter"))
    -- Without it the next login would take the profile for an old one and lay a look over it.
    cfg().lookVersion = ns.DamageMeterSkin.LOOK_VERSION
    self:Refresh()
    apply()
    -- Linked windows, visibility and the corner have their own appliers.
    if ns.MeterLink then ns.MeterLink:Apply() end
    if ns.MeterVisibility then ns.MeterVisibility:Apply() end
    ns.Mover:Reapply()
end

-- The page frame for the settings window.
function Options:Frame()
    if not page then page = build() end
    return page
end

function Options:Toggle()
    ns.Settings:Toggle("meter")
end
