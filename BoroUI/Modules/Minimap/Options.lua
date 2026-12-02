local _, ns = ...

-- The page "Minimap" (key "minimap", /boro minimap; redesign 02.12.2026 like the pages of
-- "Boroframes", wishes: "dass jeder Button klar ist, was er macht" and "warum muss ich in mehreren
-- Bereichen klicken"): a page of the settings window on its sheet (Settings.Sheet) instead of an
-- embedded dialog. A head with the module's switch and two tiles (move the map, open the addon
-- tray), then areas cut by the part of the map: Form und Größe (shape, own frame, rim), Kopfleiste
-- (band, zone name, clock), Knöpfe (Blizzard's buttons, mail corner, BoroUI's button, addon
-- tray), Zoom und Sichtbarkeit. Shape and switches apply live; the head band, the own frame and
-- the addon tray are built once and switch after /reload.
local Options = {}
ns.MinimapOptions = Options

Options.AREAS = { { "shape", "Form und Größe" }, { "head", "Kopfleiste" }, { "buttons", "Knöpfe" },
    { "zoom", "Zoom und Sichtbarkeit" } }
Options.area = "shape"
local page

local function cfg() return ns.Config:Get("minimap") end
local function apply()
    local m = ns:GetModule("Minimap")
    if m and m.Apply and m:IsEnabled() then m:Apply() end
end
Options.Apply = apply

local function getter(k) return function() return cfg()[k] end end
local function setter(k) return function(v) cfg()[k] = v end end
local function px(v) return ("%d\194\160px"):format(v) end
local function pt(v) return ("%s pt"):format((v % 1 == 0) and ("%d"):format(v) or ("%.1f"):format(v)) end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode).
function Options.AreaOf(id)
    if id == "Minimap" then return "shape" end
end

-- A switch of Blizzard's head items (cfg().show).
local function showCheck(s, key, label)
    return s.check(label, function() return cfg().show[key] ~= false end,
        function(v) cfg().show[key] = v end, apply)
end

-- A switch that works after /reload (head band, own frame, addon tray): marked while it differs.
local function reloadCheck(s, key, label)
    local start = cfg()[key]
    local c = s.check(label, getter(key), setter(key))
    c.Refresh0 = c.Refresh
    function c:Refresh() self:Refresh0(cfg()[key] ~= start and ns.L("nach /reload") or nil) end
    return c
end

local CORNERS = { { "TOPLEFT", "Oben links" }, { "TOPRIGHT", "Oben rechts" }, { "BOTTOMLEFT", "Unten links" },
    { "BOTTOMRIGHT", "Unten rechts" } }

local function build()
    local UI = ns.UI
    local Head = ns.PageHead
    local L = ns.L
    local function fonts() return ns.Look:TextFontChoices() end
    local function fontPreview(k) return ns.Look:FontPath(k) end
    local s, f = Head.Sheet({
        page = "minimap", areas = Options.AREAS,
        get = function() return Options.area end, set = function(k) Options.area = k end,
        switch = { label = "Minimap im BoroUI-Design",
            get = function() return ns.Config:IsModuleEnabled("Minimap") end,
            set = function(v) ns.Config:SetModuleEnabled("Minimap", v) end,
            hint = "Eckige Karte mit Kopfleiste, Knöpfen und Addon-Tasche. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "move", "Minimap verschieben", "Die Karte mit ihrer Kopfleiste an ihren Platz ziehen",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
        },
    })

    -- Form und Größe: the map's cut, its own frame and the rim around it.
    s.area("shape", "Form und Größe")
    s.section("Form", "Breite Formen zeigen oben und unten weniger von der Karte")
    s.row("Form", UI.Choice(f, { { "square", "Quadrat" }, { "43", "4:3" }, { "169", "16:9" }, { "21", "2:1" },
        { "219", "21:9" } }, getter("shape"), setter("shape"), apply))
    s.section("Eigener Rahmen", "Größe und Ort unabhängig von Blizzards Edit Mode")
    reloadCheck(s, "takeover", "Minimap in BoroUIs Rahmen")
    s.row("Größe", UI.Stepper(f, getter("mapSize"), setter("mapSize"), 120, 480, 10, px, apply))
    s.row("Skalierung", UI.Stepper(f, getter("mapScale"), setter("mapScale"), 0.5, 2, 0.05, pct, apply))
    s.row("Symbole auf der Karte", UI.Stepper(f, getter("iconScale"), setter("iconScale"), 0.6, 2, 0.05, pct, apply))
    s.note("Ohne eigenen Rahmen bestimmt Blizzards Edit Mode Größe und Ort der Karte.")
    -- The card (redesign 02.12.2026, Look.lua): map and head band on one surface, or the band alone.
    s.section("Fläche und Rand", "Karte und Kopfleiste als eine Fläche, wie Quest-Tracker und Chat")
    s.row("Fläche", UI.Choice(f, { { "card", "Karte" }, { "head", "Nur Kopf" }, { "glass", "Glas" },
        { "none", "Ohne" } }, getter("surface"), setter("surface"), apply))
    s.row("Deckkraft", UI.Stepper(f, getter("cardAlpha"), setter("cardAlpha"), 0.2, 1, 0.05, pct, apply))
    s.row("Rand", UI.Stepper(f, getter("rim"), setter("rim"), 0, 6, 1, px, apply))
    s.row("Linie", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        getter("borderColor"), setter("borderColor"), apply))
    s.note("Ab 3\194\160px Rand runden sich die Ecken wie beim Quest-Tracker, darunter werden sie eckig.")

    -- Kopfleiste: the band, the zone name and the clock in it.
    s.area("head", "Kopfleiste")
    s.section("Lage und Stil", "Das Band mit Zone, Uhr und Knöpfen über oder unter der Karte")
    reloadCheck(s, "head", "Kopfleiste zeigen")
    s.row("Ort", UI.Choice(f, { { "top", "Über der Karte" }, { "bottom", "Unter der Karte" } },
        getter("headPos"), setter("headPos"), apply))
    s.check("Gespiegelt (Zone rechts, Uhr und Kalender links)", getter("headMirror"), setter("headMirror"), apply)
    s.row("Höhe", UI.Stepper(f, getter("headHeight"), setter("headHeight"), 18, 40, 1, px, apply))
    s.row("Band", UI.Choice(f, { { "band", "Dunkles Band" }, { "dark", "Dunkel" }, { "flat", "Ohne" } },
        getter("headStyle"), setter("headStyle"), apply))
    s.row("Zustandskante", UI.Choice(f, { { "zone", "Gebietsart" }, { "class", "Klasse" }, { "gold", "Gold" },
        { "none", "Aus" } }, getter("accentLine"), setter("accentLine"), apply))
    s.row("Kontur der Texte", UI.Dropdown(f, 220, function() return ns.Look:OutlineChoices(true) end,
        getter("textEdge"), setter("textEdge"), apply))
    s.section("Zonenname")
    showCheck(s, "zone", "Zonenname zeigen")
    s.check("Verkleinern statt abschneiden", getter("zoneFit"), setter("zoneFit"), apply)
    s.row("Ort", UI.Choice(f, { { "side", "Neben den Knöpfen" }, { "center", "Mittig" } },
        getter("zoneAlign"), setter("zoneAlign"), apply))
    s.row("Schrift", UI.Dropdown(f, 220, fonts, getter("zoneFont"), setter("zoneFont"), apply, fontPreview))
    s.row("Größe", UI.Stepper(f, getter("zoneSize"), setter("zoneSize"), 10, 24, 0.5, pt, apply))
    s.row("Farbe", UI.Choice(f, { { "text", "Hell" }, { "tint", "Leicht getönt" }, { "pvp", "PvP-Farbe" },
        { "accent", "Akzent" } }, getter("zoneColor"), setter("zoneColor"), apply))
    s.section("Uhr")
    local mm = ns:GetModule("Minimap")
    showCheck(s, "clock", "Uhr zeigen")
    s.check("24-Stunden-Anzeige", function() return mm:GetClock("military") end,
        function(v) mm:SetClock("military", v) end)
    s.check("Ortszeit statt Serverzeit", function() return mm:GetClock("local") end,
        function(v) mm:SetClock("local", v) end)
    s.row("Schrift", UI.Dropdown(f, 220, fonts, getter("clockFont"), setter("clockFont"), apply, fontPreview))
    s.row("Größe", UI.Stepper(f, getter("clockSize"), setter("clockSize"), 9, 20, 0.5, pt, apply))

    -- Knöpfe: Blizzard's buttons in the band, the mail corner, BoroUI's own button, the tray.
    s.area("buttons", "Knöpfe")
    s.section("Knöpfe in der Kopfleiste", "Welche von Blizzards Knöpfen die Leiste zeigt")
    showCheck(s, "tracking", "Lupe (Verfolgung)")
    showCheck(s, "calendar", "Kalender")
    showCheck(s, "compartment", "Addon-Fach (Zahl)")
    showCheck(s, "zoom", "Zoom-Knöpfe (+ / –)")
    showCheck(s, "diel", "Tag / Nacht (Sonne, Mond)")
    s.row("Hintergrund", UI.Choice(f, { { "plates", "Kästen" }, { "plain", "Nur unter der Maus" } },
        getter("headButtons"), setter("headButtons"), apply))
    s.row("Größe", UI.Stepper(f, getter("headItemScale"), setter("headItemScale"), 0.6, 1.6, 0.05, pct, apply))
    s.section("Post und Handwerk", "Das Symbol für neue Post und Handwerksaufträge")
    s.row("Ecke", UI.Choice(f, CORNERS, getter("indicatorPos"), setter("indicatorPos"), apply))
    -- Blizzard's expansion button (both clients) and event button (Forever): where the client
    -- has neither, the card has only its corner setting.
    s.section("Erweiterung und Ereignis", "Blizzards Knöpfe für die Erweiterungsübersicht und laufende Ereignisse")
    showCheck(s, "landing", "Erweiterungsknopf zeigen")
    showCheck(s, "event", "Ereignisknopf zeigen")
    s.row("Ecke", UI.Choice(f, CORNERS, getter("extraPos"), setter("extraPos"), apply))
    s.section("BoroUI-Knopf", "Öffnet die Einstellungen; ziehen verschiebt ihn am Rand der Karte")
    s.check("BoroUI-Knopf auf der Karte", function() return cfg().button ~= false end,
        function(v) cfg().button = v end, function() if ns.MinimapButton then ns.MinimapButton:Apply() end end)
    s.action("Knopf zurücksetzen", 170, "Setzt den Knopf an seinen Platz am Rand der Karte",
        function() if ns.MinimapButton then ns.MinimapButton:Reset() end end)
    s.section("Addon-Tasche", "Knöpfe anderer Addons gesammelt; Rechtsklick auf die Karte öffnet sie")
    reloadCheck(s, "tray", "Addon-Tasche verwenden")
    s.row("Je Reihe", UI.Stepper(f, getter("trayColumns"), setter("trayColumns"), 2, 10, 1,
        function(v) return ("%d"):format(v) end, apply))
    s.row("Größe", UI.Stepper(f, getter("traySize"), setter("traySize"), 20, 44, 2, px, apply))

    -- Zoom und Sichtbarkeit: the map's scale and when it steps back.
    s.area("zoom", "Zoom und Sichtbarkeit")
    s.section("Zoom und Koordinaten")
    s.row("Maßstab", UI.Stepper(f, getter("mapZoom"), setter("mapZoom"), 0, 5, 1,
        function(v) return v == 0 and L("Weit") or ("%s %d"):format(L("Zoom"), v) end, function()
            if Minimap and Minimap.SetZoom then Minimap:SetZoom(cfg().mapZoom or 0) end
        end))
    s.row("Automatisch herauszoomen", UI.Stepper(f, getter("autoZoom"), setter("autoZoom"), 0, 60, 5,
        function(v) return v == 0 and L("Aus") or ("%d\194\160s"):format(v) end, apply))
    s.check("Zoomen mit dem Mausrad", getter("wheelZoom"), setter("wheelZoom"), apply)
    s.check("Koordinaten unten auf der Karte", getter("coords"), setter("coords"), apply)
    s.section("Kampf und Instanzen", "Die Karte abdunkeln oder ausblenden; ausgeblendet nimmt sie auch keine Klicks an")
    local function situ() if mm.SituationAlpha then mm.SituationAlpha() end end
    local MODES = { { "none", "Normal" }, { "fade", "Abdunkeln" }, { "hide", "Ausblenden" } }
    s.row("Im Kampf", UI.Choice(f, MODES, getter("combatMode"), setter("combatMode"), situ))
    s.row("In Dungeons und Raids", UI.Choice(f, MODES, getter("instanceMode"), setter("instanceMode"), situ))
    s.row("In Schlachtfeldern und Arenen", UI.Choice(f, MODES, getter("pvpMode"), setter("pvpMode"), situ))
    s.row("In Szenarien und Tiefen", UI.Choice(f, MODES, getter("scenarioMode"), setter("scenarioMode"), situ))
    s.row("Abgedunkelt", UI.Stepper(f, getter("combatAlpha"), setter("combatAlpha"), 0.1, 0.9, 0.05, pct, situ))
    -- Another minimap addon (SexyMap, BasicMinimap, ElvUI's minimap): BoroUI's module stands back
    -- unless this is on (the gate's "Trotzdem anzeigen" sets it).
    s.section("Andere Minimap-Addons", "Ist SexyMap, BasicMinimap oder ElvUIs Minimap geladen, lässt BoroUI die Karte in Ruhe")
    reloadCheck(s, "beside", "Trotzdem BoroUIs Minimap verwenden")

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
    ns.Settings:Toggle("minimap")
end
