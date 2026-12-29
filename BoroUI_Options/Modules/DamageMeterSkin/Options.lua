local ns = BoroUI_NS
local L = ns.L

-- The page "Damage Meter" of the settings window; everything applies live. With Details loaded only
-- the Details part shows.
local Options = {}
ns.MeterOptions = Options
local DMS = ns.DamageMeterSkin

-- The picks: what all windows share, and what window 2 and 3 have of their own.
Options.AREAS = { { "1", "Alle Fenster" }, { "2", "Fenster 2" }, { "3", "Fenster 3" } }
Options.area = "1"
local ALL, OWN = { "1" }, { "2", "3" }
-- Areas of the older page and what they are now.
local PLACES = { general = { "1", "Vorlage" }, rows = { "1", "Zeilen" }, head = { nil, "Kopf" }, window = { nil, "Fenster" },
    breakdown = { "1", "Aufschlüsselung" }, link = { "1", "Größe und Platz" }, details = { "1", "Details" },
    blizzard = { "1", "Blizzards Layout" }, visibility = { "1", "Verhalten" } }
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

-- Mover ids to picks.
function Options.AreaOf(id)
    if id == "Holder_meter" and not D_LOADED() then return "1" end
end

-- Widths of the colour edge.
local EDGE = { narrow = 3, wide = 6 }

local function buildRows(s, f, onChange)
    local UI = ns.UI
    s.section("Zeilen")
    s.row("Design der Zeilen", UI.SwatchPick(f, "plan", { { "own", "Eigenes" }, { "poster", "Plakat" } },
        function() return DMS.IsPoster() and "poster" or "own" end, DMS.RowDesigner.Preset, function() Options:Refresh() end, UI.PLANS.rows))
    s.note("„Plakat“: schräge Balken ohne Kasten, die Zahl groß daneben. „Eigenes“ bringt die Einstellungen von vorher zurück.")
    s.row("Farbe", UI.Choice(f, { { "class", "Klasse" }, { "amber", "Akzent" }, { "series", "Reihenfarben" } },
        getter("colorMode"), setter("colorMode"), onChange))
    local function barChoices()
        local out = ns.Look:BarChoices()
        table.insert(out, 3, { "fade", "Auslaufend" })
        return out
    end
    s.row("Textur", UI.SwatchPick(f, "bar", barChoices, getter("barTexture"), setter("barTexture"), onChange))
    s.wide()
    s.row("Symbole", UI.Choice(f, { { "frame", "Mit Rand" }, { "round", "Rund" }, { "plain", "Ohne Rand" },
        { "hide", "Aus" } }, getter("iconStyle"), setter("iconStyle"), onChange))
    s.row("Eigene Zeile", UI.Choice(f, { { "off", "Aus" }, { "edge", "Goldkante" }, { "wash", "Schimmer" } },
        getter("self"), setter("self"), onChange))
    s.fine()
    s.needs(function() return cfg().barCut == true end, "Design der Zeilen: Plakat")
    s.check("Eigene Zeile in Gold", getter("selfGold"), setter("selfGold"), onChange)
    s.note("Dein Balken ist golden, dein Name darauf dunkel.")
    s.needs(nil)
    s.row("Füllung", UI.Stepper(f, getter("fill"), setter("fill"), 0.3, 1, 0.05, pct, onChange))
    s.row("Farbkante", UI.Choice(f, { { "off", "Aus" }, { "narrow", "Schmal" }, { "wide", "Breit" } },
        function()
            if not cfg().edge then return "off" end
            return (cfg().edgeWidth or EDGE.narrow) < 5 and "narrow" or "wide"
        end,
        function(v)
            cfg().edge = v ~= "off"
            if EDGE[v] then cfg().edgeWidth = EDGE[v] end
        end, onChange))
    s.check("Rang vor dem Namen zeigen", getter("rank"), setter("rank"), onChange)
    s.fineEnd()
end

local function buildTexts(s, f, onChange)
    local UI = ns.UI
    s.section("Texte")
    s.only(ALL)
    -- One size for both texts of a row; shows the names' size.
    local function setLines(v) cfg().nameSize, cfg().valueSize = v, v end
    -- Only texts: row height and width are Blizzard's settings, which undo cannot put back.
    s.steps(ns.SizeSteps.Of({ values = function() return ns.SizeSteps.VALUES.meter end, apply = onChange, parts = {
        { "lines", { label = "Schriftgröße der Zeilen", get = getter("nameSize"), set = setLines, fmt = pt } },
        { "title", { label = "Schriftgröße des Titels", get = getter("titleSize"), set = setter("titleSize"), fmt = pt } } } }))
    s.row("Schriftgröße der Zeilen", UI.Stepper(f, getter("nameSize"), setLines, 9, 20, 0.5, pt, onChange))
    s.note("Schrift, Kontur und Größe je Text stehen im Zeilen-Designer")
    s.fine()
    s.only(nil)
    s.row("Schriftgröße des Titels", UI.Stepper(f, winGet("titleSize"), winSet("titleSize"), 11, 21, 0.5, pt, onChange))
    s.only(ALL)
    s.row("Farbe der Namen", UI.Choice(f, { { "text", "Hell" }, { "row", "Zeilenfarbe" } },
        getter("nameColor"), setter("nameColor"), onChange))
    s.row("Farbe der Zahlen", UI.Choice(f, { { "white", "Weiß" }, { "gold", "Akzent" }, { "row", "Zeilenfarbe" } },
        getter("valueColor"), setter("valueColor"), onChange))
    s.fineEnd()
end

-- "Details" is the other damage meter addon.
local function buildDetails(s, f)
    local UI = ns.UI
    -- Details: the standard look; each button acts on its click only, after combat.
    local function run(fn)
        return function()
            if ns.DetailsSkin and Details then fn() else ns.Debug.Print(L("Details ist nicht geladen.")) end
        end
    end
    local D = ns.DetailsSkin
    local function skin() return ns.Config:Get("detailsskin") end
    s.row("Skin für Details", UI.Choice(f, { { "plain", "BoroUI" }, { "poster", "BoroUI Plakat" } }, D.Design,
        function(v) skin().design = v end))
    s.note("„BoroUI Plakat“: große goldene Zahlen, Namen in Großbuchstaben, kein Kasten. Die Wahl ändert noch nichts an Details; erst der Knopf darunter wendet sie an")
    s.action("BoroUI-Skin auf alle Details-Fenster anwenden", 320,
        "Nur das Aussehen: jedes Details-Fenster bekommt den oben gewählten Skin; Größe, Platz und Inhalt bleiben, eigene Änderungen am Aussehen nicht",
        run(function() ns.DetailsSkin.ApplyToAll() end))
    s.action("Zwei gekoppelte Details-Fenster", 280,
        "Aussehen und Fenster: ein zweites Fenster unter dem ersten, beide im Skin und in den Größen der Vorlage",
        run(function() ns.DetailsSkin.CreateLinked() end))
    -- Profile template: two clicks, the second says what happens.
    local prof
    prof = s.action("Details-Profil „BoroUI“ anlegen", 280,
        nil,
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
    -- The sentence under the button changes with the first click: it says what the second one does.
    local box = s.text("Alles: zweimal klicken, legt das Profil in Details an (zwei Fenster, Zahlenformat, Segmente) und schaltet darauf um")
    function box:DynHeight() return 34 end
    prof.hintText = box.fs
    -- The button names the profile of the colour theme in use.
    prof.confirm = ns.DesignKit.Confirm(prof, function()
        return L("Details-Profil „%s“ anlegen"):format(ns.DetailsProfile.Name())
    end, 6, prof.hintText)
    prof.confirm.Disarm()
    -- The skin's ground.
    s.row("Hintergrund", UI.Stepper(f, function() return ns.DetailsSkin and ns.DetailsSkin.Ground() or 0 end,
        function(v) if ns.DetailsSkin then ns.DetailsSkin.SetGround(v) else ns.Config:Get("detailsskin").bgAlpha = v end end,
        0, 1, 0.05, function(v) return v == 0 and L("Durchsichtig") or pct(v) end))
    s.check("Eigene Zeile in Gold (Details)", D.SelfGold, D.SetSelfGold)
    s.note("Schaltet in Details „Use Different Color for You“ ein und setzt die Farbe auf Gold; gilt für alle Fenster des Details-Profils. Aus stellt deine Werte von vorher zurück")
    s.check("Schräge Balken (Versuch)", function() return skin().slant end, function(v) skin().slant = v end,
        ns.DetailsSlant.Apply)
    s.note("Schneidet die Balken der Fenster mit „BoroUI Plakat“ schräg. Ein Versuch: flackern die Balken oder fehlen sie, schalte ihn wieder aus")
end

-- Place of the meter: linked windows, Blizzard's Edit Mode, or BoroUI's own holder.
local function buildPlace(s, f, onChange)
    s.section("Größe und Platz")
    local function link() if ns.MeterLink then ns.MeterLink:Apply() end end
    local SIDE = { { "free", "Frei" }, { "below", "Darunter" }, { "above", "Darüber" }, { "right", "Rechts" },
        { "left", "Links" } }
    for i = 2, 3 do
        s.only({ "1", tostring(i) })
        s.row(L("Fenster %d an %d"):format(i, i - 1), ns.UI.Choice(f, SIDE,
            function() return (cfg().link or {})[i] or "free" end,
            function(v)
                cfg().link = cfg().link or {}
                cfg().link[i] = v ~= "free" and v or nil
            end, link))
        s.note("Das Fenster hängt an seinem Vorgänger und zieht mit")
    end
    s.only(ALL)
    ns.FlatHead.EditMode(s, f, "Größe und Platz des Meters in Blizzards Edit Mode ändern")
    s.fine()
    ns.BlizzardPage.Meter(s, f)
    -- Works only while BoroUI places the meter: dimmed otherwise.
    s.needs(function() return ns.BlizzardPage.HolderOn("meter") end, "BoroUI platziert das Meter")
    s.check("Fenster 1 unten rechts über dem Mikromenü", getter("corner"), setter("corner"), onChange)
    s.fineEnd()
end

local function buildTemplates(s)
    s.section("Vorlage")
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
    s.fine()
    local reset
    reset = s.action("Alle Meter-Einstellungen zurücksetzen", 280, "Noch einmal klicken; Farben, Zeilen, Kopf und Fenster auf BoroUIs Vorgabe",
        function()
            if reset.confirm.Click() then return end
            reset.confirm.Arm(L("Wirklich zurücksetzen?"), function() Options:Reset() end)
        end)
    reset.confirm = ns.DesignKit.Confirm(reset, "Alle Meter-Einstellungen zurücksetzen")
    s.fineEnd()
end

local function visibility()
    if ns.MeterVisibility then ns.MeterVisibility:Apply() end
    Options:Refresh()
end
-- Style "only head" has no fill and no frame: their rows are greyed out.
local function notBare() return winGet("chrome")() ~= "bare" end
local NOT_BARE = "Stil: nicht „Nur Kopf“"

local function buildHead(s, f, onChange)
    local UI = ns.UI
    s.section("Kopf")
    s.only(ALL)
    s.row("Zeigen", UI.Choice(f, { { "always", "Immer" }, { "hover", "Maus darüber" } },
        getter("headMode"), setter("headMode"), visibility))
    s.only(nil)
    s.needs(notBare, NOT_BARE)
    -- "Durchsichtig" is an opacity of 0; a colour chosen after it needs a visible one again.
    s.row("Hintergrund", UI.Choice(f, { { "theme", "Farbthema" }, { "dark", "Dunkel" }, { "clear", "Durchsichtig" } },
        function()
            local bg = winGet("header")()
            return (winGet("headerAlpha")() or 1) <= 0 and "clear" or bg
        end,
        function(v)
            if v == "clear" then winSet("headerAlpha")(0) return end
            winSet("header")(v)
            if (winGet("headerAlpha")() or 1) <= 0 then winSet("headerAlpha")(0.96) end
        end, onChange))
    s.search("Kopf-Hintergrund", f.cells[#f.cells])
    s.needs(nil)
    s.check("Kampfzeit zeigen", winGet("timer"), winSet("timer"), onChange)
    s.row("Knöpfe im Kopf", UI.Choice(f, { { "all", "Alle" }, { "noarrow", "Ohne Pfeil" },
        { "gear", "Nur Zahnrad" }, { "none", "Keine" } },
        function()
            local arrow, gear, mini = winGet("showArrow")(), winGet("showGear")(), winGet("showMinimize")()
            if arrow and gear and mini then return "all" end
            if not arrow and gear and mini then return "noarrow" end
            if not arrow and not mini then return gear and "gear" or "none" end
            return nil
        end,
        function(v)
            winSet("showArrow")(v == "all")
            winSet("showGear")(v ~= "none")
            winSet("showMinimize")(v == "all" or v == "noarrow")
        end, onChange))
    s.note("Pfeil vor dem Titel, Zahnrad und Minimieren; unsichtbar bleiben sie klickbar.")
end

local function buildWindow(s, f, onChange)
    local UI = ns.UI
    s.section("Fenster")
    s.only(nil)
    s.row("Stil", UI.SwatchPick(f, "plan", { { "card", "BoroUI-Karte" }, { "bare", "Nur Kopf" }, { "flat", "Flach" } },
        winGet("chrome"), winSet("chrome"), onChange, UI.PLANS.meter))
    s.needs(notBare, NOT_BARE)
    s.row("Deckkraft", UI.Stepper(f, winGet("cardAlpha"), winSet("cardAlpha"), 0, 1, 0.05,
        function(v) return v <= 0 and L("Durchsichtig") or pct(v) end, onChange))
    s.row("Rand", UI.Choice(f, { { "none", "Kein" }, { "hair", "Fein" }, { "accent", "Akzent" } },
        function() return winGet("border")() and winGet("borderColor")() or "none" end,
        function(v)
            winSet("border")(v ~= "none")
            if v ~= "none" then winSet("borderColor")(v) end
        end, onChange))
    s.needs(nil)
    s.only(OWN)
    s.action("Fenster 2 und 3 wieder wie alle", 240, "Löscht die eigenen Kopf- und Fenstereinstellungen von Fenster 2 und 3",
        function()
            cfg().win = {}
            Options:Refresh()
            onChange()
        end)

    s.only(ALL)
    s.section("Aufschlüsselung")
    s.row("Deckkraft", UI.Stepper(f, getter("breakdownAlpha"), setter("breakdownAlpha"), 0.3, 1, 0.05, pct, onChange))
    s.note("Die Zauber eines Spielers neben dem Meter")
    s.fine()
    s.action("Zeilen wie das Meter", 200, "Farbe, Textur, Symbole und Schriftgrößen wieder vom Meter", function()
        local o = cfg()
        o.bdColorMode, o.bdBarTexture, o.bdIconStyle, o.bdNameSize, o.bdValueSize = nil, nil, nil, nil, nil
        Options:Refresh()
        apply()
    end)
    s.fineEnd()
end

local function buildBehaviour(s, f)
    local UI = ns.UI
    s.section("Verhalten")
    s.row("Zeigen", UI.Choice(f, { { "always", "Immer" }, { "combat", "Im Kampf" }, { "group", "In Gruppe" },
        { "fade", "Abdunkeln" } }, getter("visibility"), setter("visibility"), visibility))
    s.note("Mit der Maus darüber immer ganz")
    s.fine()
    s.needs(function() return cfg().visibility == "fade" end, "Zeigen: Abdunkeln")
    s.row("Deckkraft, wenn abgedunkelt", UI.Stepper(f, getter("fadeAlpha"), setter("fadeAlpha"), 0.1, 0.9, 0.05, pct, visibility))
    s.fineEnd()
end

local function build()
    local details = D_LOADED()
    local function onChange() apply() end
    -- With Details loaded only its part stands here: Blizzard's meter rests.
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), areas = not details and Options.AREAS or nil,
        area = not details and Options.area or nil, shared = not details and "1" or nil, places = not details and PLACES or nil })
    local buttons
    if details then
        s.section("Details")
        buildDetails(s, f)
        s.text("Größe, Zeilen, Inhalt, Schriftgrößen und Fenster stellst du in Details' eigenen Optionen ein (/details). "
            .. "Blizzards Meter-Einstellungen sind ausgeblendet, solange Details läuft.")
    else
        target = tonumber(Options.area)
        buildPlace(s, f, onChange)
        s.only(ALL)
        buildTemplates(s)
        buildRows(s, f, onChange)
        buildHead(s, f, onChange)
        buildWindow(s, f, onChange)
        buildTexts(s, f, onChange)
        ns.MeterLayoutOptions.Card(s, f)
        s.section("Details")
        s.more(true)
        f.detailsNote = s.text("Details läuft gerade nicht; die Knöpfe hier wirken erst mit diesem Addon.")
        buildDetails(s, f)
        s.more(false)
        buildBehaviour(s, f)
        buttons = {
            { "designer", "Zeilen-Designer …", 130, function() DMS.RowDesigner.Open() end,
                "Symbol, Balken, Name und Zahl einer Zeile frei anordnen" },
            { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("Holder_meter") end,
                "Geht nur, solange BoroUI das Meter platziert" },
        }
    end
    local head = ns.FlatHead.Attach(s, f, {
        title = "Damage Meter",
        switch = { label = "Damage Meter mit BoroUI-Skin", reload = true, onChange = ns.Settings.RefreshNav,
            get = function() return ns.Config:IsModuleEnabled("DamageMeterSkin") end,
            set = function(v) ns.Config:SetModuleEnabled("DamageMeterSkin", v) end,
            hint = details and "Details ist geladen: BoroUI setzt nur das Aussehen über den Skin"
                or "Blizzards eingebautes Meter in BoroUIs Farben und Flächen" },
        buttons = buttons,
        onArea = function(k) Options.area, target = k, tonumber(k) end,
        preview = not details and ns.MeterPreview.Build or nil,
    })
    local move = head.buttons.move
    if move then
        function move:Refresh() self:SetEnabled(ns.BlizzardPage.HolderOn("meter") and true or false) end
        s.watch(move)
    end
    return s.finish()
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
