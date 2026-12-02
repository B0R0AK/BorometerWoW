local _, ns = ...
local L = ns.L

-- The page "Damage Meter" (key "meter", /boro meter; redesign 02.12.2026 like "Unitframes", wishes:
-- "dass jeder Button klar ist, was er macht" and "warum muss ich in mehreren Bereichen klicken"):
-- a page of the settings window on its sheet (Settings.Sheet) instead of an embedded dialog. A head
-- with the skin's switch and three tiles (row designer as the one hot button, Blizzard's Edit Mode,
-- move), then areas cut by the part of the meter: Allgemein (what Blizzard sets, visibility,
-- reset), Zeilen, Kopf, Fenster, Aufschlüsselung, Mehrere Fenster, Details. With Details loaded the
-- page only carries the Details part. Everything applies live (no /reload).
-- Blizzard's own twelve meter settings (size, bar height, padding, transparency, numbers, text
-- size, visibility, spec icon, class color) stand in "Fenster" and "Zeilen" as Blizzard's active
-- Edit Mode layout holds them (LayoutOptions.lua); changing them from here is behind a switch.
local Options = {}
ns.MeterOptions = Options
local DMS = ns.DamageMeterSkin

Options.AREAS = { { "general", "Allgemein" }, { "rows", "Zeilen" }, { "head", "Kopf" }, { "window", "Fenster" },
    { "breakdown", "Aufschlüsselung" }, { "link", "Mehrere Fenster" }, { "details", "Details" } }
Options.area = "general"
local page

local function cfg() return ns.Config:Get("meter") end

local function apply()
    if ns.DamageMeterSkin and ns.DamageMeterSkin.ApplyAll then ns.DamageMeterSkin.ApplyAll() end
end

local function setter(key) return function(v) cfg()[key] = v end end
local function getter(key) return function() return cfg()[key] end end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
local function pt(v) return ("%s pt"):format((v % 1 == 0) and ("%d"):format(v) or ("%.1f"):format(v)) end
local function px(v) return ("%d\194\160px"):format(v) end

-- Details! loaded (then the Blizzard meter's settings are hidden).
local function D_LOADED()
    return (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Details")) and true or false
end
Options.DetailsLoaded = D_LOADED

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode).
function Options.AreaOf(id)
    if id == "Holder_meter" then return D_LOADED() and "details" or "window" end
end

-- Lines of the meter rows ("Zeilen").
local function buildRows(s, f, onChange)
    local UI = ns.UI
    s.bare()
    s.action("Vorlage „Streifen“ anwenden", 240, "Runde Symbole, Name und Zahl über einem schmalen Balken, das Fenster ohne Karte",
        function()
            DMS.RowDesigner.Preset("strip")
            Options:Refresh()
        end)
    -- The Details look (DetailsLook.lua): the default of new profiles, for a stored profile on click.
    s.action("Vorlage „Details“ anwenden", 240,
        "Wie BoroUIs Details-Standard: ohne Symbole, flache Balken, durchsichtig, Kopf und Schriften wie in Details; ersetzt Zeilen, Kopf und Fenster",
        function()
            DMS.RowDesigner.Preset("details")
            Options:Refresh()
        end)

    s.section("Balken", "Farbe, Füllung und Form der Balken")
    s.row("Farbe", UI.Choice(f, { { "class", "Klasse" }, { "amber", "Akzent" }, { "series", "Reihenfarben" } },
        getter("colorMode"), setter("colorMode"), onChange))
    local function barChoices()
        local out = ns.Look:BarChoices()
        table.insert(out, 3, { "fade", "Auslaufend" })
        return out
    end
    s.row("Textur", UI.Dropdown(f, 220, barChoices, getter("barTexture"), setter("barTexture"), onChange))
    s.row("Füllung", UI.Stepper(f, getter("fill"), setter("fill"), 0.3, 1, 0.05, pct, onChange))
    s.row("Helle Farben dämpfen", UI.Stepper(f, getter("lightCap"), setter("lightCap"), 0.4, 1, 0.05,
        function(v) return v >= 1 and L("Aus") or pct(v) end, onChange))
    s.check("Metallglanz auf der Füllung", getter("sheen"), setter("sheen"), onChange)
    s.check("Runde Balken", getter("barRound"), setter("barRound"), onChange)
    s.sub("Bahn unter dem Balken")
    s.row("Deckkraft", UI.Stepper(f, getter("laneAlpha"), setter("laneAlpha"), 0, 1, 0.05, pct, onChange))
    s.row("Farbe", UI.Choice(f, { { "comb", "Warm" }, { "pitch", "Schwarz" }, { "row", "Zeilenfarbe" } },
        getter("laneColor"), setter("laneColor"), onChange))
    s.sub("Farbkante")
    s.check("Farbkante links zeigen", getter("edge"), setter("edge"), onChange)
    s.row("Breite", UI.Stepper(f, getter("edgeWidth"), setter("edgeWidth"), 1, 8, 1, px, onChange))

    s.section("Symbole und eigene Zeile")
    s.row("Symbole", UI.Choice(f, { { "frame", "Mit Rahmen" }, { "round", "Rund" }, { "plain", "Ohne Rahmen" },
        { "hide", "Aus" } }, getter("iconStyle"), setter("iconStyle"), onChange))
    s.row("Eigene Zeile", UI.Choice(f, { { "off", "Aus" }, { "edge", "Goldkante" }, { "wash", "Schimmer" },
        { "both", "Beides" } }, getter("self"), setter("self"), onChange))

    -- Fonts from the designers' list (Look:TextFontChoices), the outline from Look.OUTLINE_LIST.
    s.section("Namen und Zahlen", "Schrift, Größe und Farbe; Schrift und Kontur je Text auch im Zeilen-Designer")
    local function fonts() return ns.Look:TextFontChoices() end
    local function fontPreview(key) return ns.Look:FontPath(key) end
    s.sub("Namen")
    s.row("Schrift", UI.Dropdown(f, 220, fonts, getter("nameFont"), setter("nameFont"), onChange, fontPreview))
    s.row("Größe", UI.Stepper(f, getter("nameSize"), setter("nameSize"), 9, 20, 0.5, pt, onChange))
    s.row("Farbe", UI.Choice(f, { { "text", "Hell" }, { "row", "Zeilenfarbe" } },
        getter("nameColor"), setter("nameColor"), onChange))
    s.sub("Zahlen")
    s.row("Schrift", UI.Dropdown(f, 220, fonts,
        function() return cfg().valueFont or (cfg().numberFont == "body" and "body" or "display") end,
        setter("valueFont"), onChange, fontPreview))
    s.row("Größe", UI.Stepper(f, getter("valueSize"), setter("valueSize"), 9, 24, 1, pt, onChange))
    s.row("Farbe", UI.Choice(f, { { "white", "Weiß" }, { "gold", "Akzent" }, { "row", "Zeilenfarbe" } },
        getter("valueColor"), setter("valueColor"), onChange))
    s.sub("Beide")
    s.row("Kontur", UI.Dropdown(f, 240, function() return ns.Look:OutlineChoices() end,
        function() return DMS.TextEdge(cfg()) end, setter("textEdge"), onChange))
end

local function buildDetails(s, f)
    local UI = ns.UI
    -- One standard (02.12.2026): the look of the profile template "BoroUI" (Skins/Details.lua,
    -- D.Template). The skin "BoroUI" in Details' own skin choice carries it; BoroUI changes no Details
    -- window on its own. Each button acts on its click only, after combat; from the narrowest to the
    -- widest: the look, the look with two windows, the whole profile.
    s.section("Details", "BoroUIs Standard für Details: Zeilen 30 px ohne Symbole, flache Balken in Klassenfarbe, durchsichtig")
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
    -- The profile template (Skins/DetailsProfile.lua): two clicks, the second says what happens.
    local prof
    prof = s.action("Details-Profil „BoroUI“ anlegen", 280,
        "Alles: zweimal klicken, legt in Details das Profil „BoroUI“ an (zwei Fenster, Zahlenformat, Segmente) und schaltet darauf um",
        run(function()
            local P = ns.DetailsProfile
            if prof.confirm.Click() then return end
            if P.Exists() then
                prof.confirm.Arm(L("„BoroUI“ überschreiben?"), function() P.Create(true) end,
                    L("Details hat schon ein Profil „BoroUI“: der zweite Klick füllt es neu mit der Vorlage und schaltet darauf um."))
            else
                prof.confirm.Arm(L("Anlegen und umschalten?"), function() P.Create(false) end,
                    L("Details schaltet auf das neue Profil um; dein jetziges Profil bleibt gespeichert (Details, Optionen, Profile)."))
            end
        end))
    prof.confirm = ns.DesignKit.Confirm(prof, "Details-Profil „BoroUI“ anlegen", 6, prof.hintText)
    -- The skin's ground (not the profile's): the template's (clear) until the player moves it.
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
            -- Size, bar height and rows are Blizzard's: its own command opens the Edit Mode.
            { "editmode", "Edit Mode öffnen", "Blizzards eigene Einstellungen des Meters in Blizzards Fenster ändern",
                function() Head.CloseSettings() end, macro = _G.SLASH_EDITMODE1 or "/editmode" },
            { "move", "Fenster verschieben", "Das Meter mit BoroUIs Rahmen an seinen Platz ziehen",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
        }
    end
    local areas = details and { { "details", "Details" } } or Options.AREAS
    local s, f = Head.Sheet({
        page = "meter", areas = areas,
        get = function() return Options.area end, set = function(k) Options.area = k end,
        switch = { label = "Damage Meter im BoroUI-Design",
            get = function() return ns.Config:IsModuleEnabled("DamageMeterSkin") end,
            set = function(v) ns.Config:SetModuleEnabled("DamageMeterSkin", v) end,
            hint = details and "Details ist geladen: BoroUI setzt nur das Aussehen über den Skin. Ein- und Ausschalten wirkt nach /reload."
                or "Blizzards eingebautes Meter in BoroUIs Farben und Flächen. Ein- und Ausschalten wirkt nach /reload." },
        tiles = tiles,
    })

    if details then
        -- With Details loaded the meter in use is Details (wish 01.12.2026: "die normalen Settings
        -- für den Blizzard Meter ausblenden, sodass man Änderungen nur in Details macht").
        s.area("details", "Details")
        buildDetails(s, f)
        s.note("Größe, Zeilen, Inhalt, Schriftgrößen und Fenster stellst du in Details' eigenen Optionen ein (/details). "
            .. "Blizzards Meter-Einstellungen sind ausgeblendet, solange Details läuft.")
        return Head.Finish(s, f, "details")
    end

    -- Allgemein: what Blizzard sets, visibility, reset.
    s.area("general", "Allgemein")
    s.bare()
    ns.MeterLayoutOptions.General(s, f)
    local reset
    reset = s.action("Alle Meter-Einstellungen zurücksetzen", 280, "Zweimal klicken; Farben, Zeilen, Kopf und Fenster auf BoroUIs Standard",
        function()
            if reset.confirm.Click() then return end
            reset.confirm.Arm(L("Wirklich zurücksetzen?"), function() Options:Reset() end)
        end)
    reset.confirm = ns.DesignKit.Confirm(reset, "Alle Meter-Einstellungen zurücksetzen")
    s.section("Sichtbarkeit", "Wann das Meter zu sehen ist; mit der Maus darüber immer ganz")
    local function vis() if ns.MeterVisibility then ns.MeterVisibility:Apply() end Options:Refresh() end
    s.row("Zeigen", UI.Choice(f, { { "always", "Immer" }, { "combat", "Im Kampf" }, { "group", "In Gruppe" },
        { "fade", "Abdunkeln" } }, getter("visibility"), setter("visibility"), vis))
    s.row("Abgedunkelt", UI.Stepper(f, getter("fadeAlpha"), setter("fadeAlpha"), 0.1, 0.9, 0.05, pct, vis))

    s.area("rows", "Zeilen")
    buildRows(s, f, onChange)

    ns.MeterLayoutOptions.Card(s, f, "rows")

    s.area("head", "Kopf")
    s.section("Kopf", "Die Leiste mit Art, Sitzung und Knöpfen über den Zeilen")
    s.row("Zeigen", UI.Choice(f, { { "always", "Immer" }, { "hover", "Bei Maus darüber" } },
        getter("headMode"), setter("headMode"), vis))
    s.row("Hintergrund", UI.Choice(f, { { "dark", "Dunkel" }, { "clear", "Durchsichtig" } },
        getter("header"), setter("header"), onChange))
    s.row("Deckkraft", UI.Stepper(f, getter("headerAlpha"), setter("headerAlpha"), 0.2, 1, 0.05, pct, onChange))
    s.row("Linie darunter", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "none", "Ohne" } },
        getter("headLine"), setter("headLine"), onChange))
    s.check("Feld um die Sitzung (Aktuell, Gesamt)", getter("sessionPill"), setter("sessionPill"), onChange)
    s.sub("Titel")
    s.row("Schrift", UI.Choice(f, { { "display", "Anton" }, { "body", "Textschrift" } },
        getter("titleFont"), setter("titleFont"), onChange))
    s.row("Größe", UI.Stepper(f, getter("titleSize"), setter("titleSize"), 11, 21, 0.5, pt, onChange))

    s.area("window", "Fenster")
    s.section("Fenster", "Fläche und Rahmen um die Zeilen")
    s.row("Stil", UI.Choice(f, { { "card", "BoroUI-Karte" }, { "bare", "Nur Kopf" }, { "flat", "Flach" } },
        getter("chrome"), setter("chrome"), onChange))
    s.row("Deckkraft", UI.Stepper(f, getter("cardAlpha"), setter("cardAlpha"), 0, 1, 0.05,
        function(v) return v <= 0 and L("Durchsichtig") or pct(v) end, onChange))
    s.row("Hintergrund", UI.Choice(f, { { "comb", "Warm" }, { "pitch", "Schwarz" } },
        getter("windowBg"), setter("windowBg"), onChange))
    s.sub("Rahmen")
    s.check("Rahmenlinie ums Fenster", getter("border"), setter("border"), onChange)
    s.row("Farbe", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" } },
        getter("borderColor"), setter("borderColor"), onChange))

    ns.MeterLayoutOptions.Card(s, f, "window")

    -- The breakdown beside the meter (wish 01.12.2026): its own card and rows; "Wie Meter" (stored
    -- as nil) follows the meter's settings.
    s.area("breakdown", "Aufschlüsselung")
    s.section("Aufschlüsselung", "Die Zauber eines Spielers neben dem Meter")
    local function opt(key, meterKey)
        return function() local v = cfg()[key] if v == nil then return meterKey and cfg()[meterKey] or "meter" end return v end,
            function(v) cfg()[key] = (v ~= "meter") and v or nil end
    end
    s.row("Fläche", UI.Choice(f, { { "card", "Metall" }, { "comb", "Warm" }, { "pitch", "Schwarz" } },
        getter("bdBg"), setter("bdBg"), onChange))
    s.row("Deckkraft", UI.Stepper(f, getter("breakdownAlpha"), setter("breakdownAlpha"), 0.3, 1, 0.05, pct, onChange))
    s.row("Rand", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "none", "Ohne" } },
        getter("bdBorder"), setter("bdBorder"), onChange))
    s.check("Schatten", getter("bdShadow"), setter("bdShadow"), onChange)
    s.sub("Zeilen")
    local g, st = opt("bdColorMode")
    s.row("Balkenfarbe", UI.Choice(f, { { "meter", "Wie Meter" }, { "class", "Klasse" }, { "amber", "Akzent" },
        { "series", "Reihenfarben" } }, g, st, onChange))
    local function bdBars()
        local out = { { "meter", "Wie Meter" } }
        for _, c in ipairs(ns.Look:BarChoices()) do out[#out + 1] = c end
        table.insert(out, 4, { "fade", "Auslaufend" })
        return out
    end
    g, st = opt("bdBarTexture")
    s.row("Textur", UI.Dropdown(f, 220, bdBars, g, st, onChange))
    g, st = opt("bdIconStyle")
    s.row("Symbole", UI.Choice(f, { { "meter", "Wie Meter" }, { "frame", "Mit Rahmen" }, { "plain", "Ohne Rahmen" },
        { "hide", "Aus" } }, g, st, onChange))
    g, st = opt("bdNameSize", "nameSize")
    s.row("Namen", UI.Stepper(f, g, st, 9, 20, 0.5, pt, onChange))
    g, st = opt("bdValueSize", "valueSize")
    s.row("Zahlen", UI.Stepper(f, g, st, 9, 24, 1, pt, onChange))
    s.action("Zeilen wie das Meter", 200, "Farbe, Textur, Symbole und Schriftgrößen wieder vom Meter", function()
        local o = cfg()
        o.bdColorMode, o.bdBarTexture, o.bdIconStyle, o.bdNameSize, o.bdValueSize = nil, nil, nil, nil, nil
        Options:Refresh()
        apply()
    end)

    s.area("link", "Mehrere Fenster")
    s.section("Fenster koppeln", "Fenster 2 und 3 hängen an ihrem Vorgänger und ziehen mit")
    local function link() if ns.MeterLink then ns.MeterLink:Apply() end end
    s.check("Fenster 1 unten rechts über dem Mikromenü (nur mit BoroUIs Rahmen: Blizzard-Rahmen → Damage Meter)",
        getter("corner"), setter("corner"), onChange)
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
    s.row("Abstand", UI.Stepper(f, function() return cfg().linkGap or 0 end,
        function(v) cfg().linkGap = v end, 0, 12, 1, px, link))

    s.area("details", "Details")
    buildDetails(s, f)
    s.note("Details stellt Größe, Zeilen und Inhalt in seinen eigenen Optionen ein (/details); der BoroUI-Skin setzt "
        .. "nur das Aussehen.")

    return Head.Finish(s, f, Options.area)
end

function Options:Refresh()
    if page and page.Refresh then page.Refresh() end
end

-- Back to the defaults registered in Entries.lua.
function Options:Reset()
    wipe(cfg())
    ns.Config:Register("meter", ns.Config:Defaults("meter"))
    self:Refresh()
    apply()
end

-- As a page of the settings window (Settings.lua).
function Options:Frame()
    if not page then page = build() end
    return page
end

function Options:Toggle()
    ns.Settings:Toggle("meter")
end
