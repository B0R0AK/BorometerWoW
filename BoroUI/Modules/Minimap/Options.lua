local _, ns = ...

-- Settings page "Minimap" (/boro minimap). Shape and switches apply live; head band, own frame
-- and addon tray switch after /reload.
local Options = {}
ns.MinimapOptions = Options

Options.AREAS = { { "shape", "Form und Größe" }, { "head", "Kopfleiste" }, { "buttons", "Knöpfe" },
    { "fields", "Infofelder" }, { "zoom", "Zoom und Drehung" }, { "behavior", "Verhalten" } }
Options.area = "shape"
local page

-- For the quick settings (QuickSettings.lua) too: the shapes and label, min, max, step.
Options.SHAPES = { { "square", "Eckig" }, { "rounded", "Abgerundet" }, { "round", "Rund" } }
Options.ICON_SCALE = { "Größe der Kartensymbole", 0.5, 2, 0.05 }
Options.MAP_SIZE = { "Breite", 120, 480, 10 }
Options.MAP_HEIGHT = { "Höhe", 120, 480, 10 }
Options.MAP_SCALE = { "Größe der ganzen Karte", 0.5, 2, 0.05 }

local function cfg() return ns.Config:Get("minimap") end
local function apply()
    local m = ns:GetModule("Minimap")
    if m and m.Apply and m:IsEnabled() then m:Apply() end
end
Options.Apply = apply

local function getter(k) return function() return cfg()[k] end end
local function setter(k) return function(v) cfg()[k] = v end end
local px = ns.Theme.Px
local function pt(v) return ("%s pt"):format((v % 1 == 0) and ("%d"):format(v) or ("%.1f"):format(v)) end
local pct = ns.Theme.Pct

-- Mover ids to areas.
function Options.AreaOf(id)
    if id == "Minimap" then return "shape" end
end

-- Whether a head item shows (cfg().show).
local function shown(key) return function() return cfg().show[key] ~= false end end

-- A switch of Blizzard's head items (cfg().show).
local function showCheck(s, key, label)
    return s.check(label, function() return cfg().show[key] ~= false end,
        function(v) cfg().show[key] = v end, apply)
end

-- A switch that works after /reload: marked while it differs.
local function reloadCheck(s, key, label)
    local start = cfg()[key]
    local c = s.check(label, getter(key), setter(key))
    c.Refresh0 = c.Refresh
    function c:Refresh() self:Refresh0(cfg()[key] ~= start and ns.L("nach /reload") or nil) end
    return c
end

-- Order of the info fields: a row per field with two buttons.
local PLACES = { off = "Aus", head = "Kopf", foot = "Fuß", badge = "Marke" }
local function orderList(f, onChange)
    local F, UI, Theme = ns.MinimapFields, ns.UI, ns.Theme
    local n = #F.KEYS
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(440, n * 28)
    box.rows = {}
    for i = 1, n do
        local r = CreateFrame("Frame", nil, box)
        r:SetSize(440, 26)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * 28)
        r.name = Theme:Text(r, nil, Theme.color.inkSoft, "label")
        r.name:SetPoint("LEFT", 0, 0)
        local function move(dir)
            return function()
                F.Move(r.key, dir)
                box:Refresh()
                onChange()
            end
        end
        r.up = UI.Button(r, "Nach oben", 100, move(-1))
        r.up:SetPoint("LEFT", 210, 0)
        r.down = UI.Button(r, "Nach unten", 100, move(1))
        r.down:SetPoint("LEFT", r.up, "RIGHT", 6, 0)
        box.rows[i] = r
    end
    function box:Refresh()
        local order = F.Order()
        for i, r in ipairs(self.rows) do
            r.key = order[i]
            r:SetShown(r.key ~= nil)
            if r.key then r.name:SetText(("%d   %s"):format(i, ns.L(F.DEFS[r.key].label))) end
        end
    end
    box:Refresh()
    return box
end

local CORNERS = { { "TOPLEFT", "Oben links" }, { "TOPRIGHT", "Oben rechts" }, { "BOTTOMLEFT", "Unten links" },
    { "BOTTOMRIGHT", "Unten rechts" } }

local function build()
    local UI = ns.UI
    local Head = ns.PageHead
    local L = ns.L
    local s, f = Head.Sheet({
        page = "minimap", areas = Options.AREAS,
        get = function() return Options.area end, set = function(k) Options.area = k end,
        switch = { label = "Minimap im BoroUI-Design",
            get = function() return ns.Config:IsModuleEnabled("Minimap") end,
            set = function(v) ns.Config:SetModuleEnabled("Minimap", v) end,
            hint = "Eckige Karte mit Kopfleiste, Knöpfen und Addon-Tasche. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            ns.BlizzardPage.MoveTile("Minimap verschieben", "Die Karte mit ihrer Kopfleiste an ihren Platz ziehen", "Minimap"),
        },
    })

    -- Form und Größe.
    s.area("shape", "Form und Größe")
    s.section("Vorlagen", "Vier fertige Looks; ein Klick stellt Form, Fläche, Rand, Kopf, Knöpfe und Infofelder um")
    for _, p in ipairs(ns.MinimapLook.PRESETS) do
        s.action(p[2], 240, p[3], function()
            ns.MinimapLook.ApplyPreset(p[1])
            Options:Refresh()
        end)
    end
    s.section("Form und Symbolgröße", "Eckig, mit runden Ecken oder als Kreis")
    s.row("Form", UI.Choice(f, Options.SHAPES, getter("shape"), setter("shape"), function() apply() Options:Refresh() end))
    s.note("Rund: Kopf- und Fußleiste stehen als eigene Bänder über und unter dem Kreis, Knöpfe und Marken rücken auf den Kreis.")
    local IS = Options.ICON_SCALE
    s.row(IS[1], UI.Stepper(f, getter("iconScale"), setter("iconScale"), IS[2], IS[3], IS[4], pct, apply))
    s.note("Bei 100\194\160% gilt Blizzards Wert aus dem Edit Mode (Minimap, Symbolgröße); jeder andere Wert ist BoroUIs und wird nach dem Edit Mode wieder gesetzt.")
    s.section("Größe und Platz", "Ein eigener Rahmen für die Karte, unabhängig von Blizzards Edit Mode")
    reloadCheck(s, "takeover", "Minimap in BoroUIs Rahmen")
    s.needs(getter("takeover"))
    s.action("Platz und Größe …", 190, "Breite, Höhe und Größe der ganzen Karte stehen neben der Karte im Verschiebemodus",
        function() ns.BlizzardPage.MoveOne("Minimap") end)
    -- The height follows the width until it is set; the round map has no height of its own.
    s.needs(function() return cfg().takeover and cfg().shape ~= "round" end)
    s.action("Höhe wie Breite", 190, "Die Karte wird wieder so hoch wie breit", function()
        cfg().mapHeight = nil
        apply()
        Options:Refresh()
    end)
    s.needs(getter("takeover"))
    s.note("Rund ist immer so hoch wie breit. Sonst ist die lange Seite höchstens 2,5-mal so lang wie die kurze; mit runden Ecken gibt es fünf feste Seitenverhältnisse.")
    s.note("Ohne eigenen Rahmen bestimmt Blizzards Edit Mode Größe und Platz der Karte.")
    -- Zone map at the card.
    s.needs(nil)
    s.sub("Zonenkarte")
    s.row("Zonenkarte andocken", UI.Choice(f, { { "off", "Aus" }, { "below", "Unter der Karte" },
        { "beside", "Neben der Karte" } }, function() return cfg().zoneDock or "off" end, setter("zoneDock"),
        function() if ns.MinimapZoneDock then ns.MinimapZoneDock.Apply() end end))
    s.note("Die Zonenkarte öffnet Blizzard mit der Taste „Zonenkarte“ (Tastaturbelegung, Oberfläche); BoroUI hängt sie dann an und setzt sie beim Abschalten an ihren alten Platz zurück. Im Kampf wartet die Änderung bis nach dem Kampf.")
    s.note("Frei verschieben: Rechtsklick auf den Reiter über der Zonenkarte, „Zonenkarte sperren“ abwählen, dann am Reiter ziehen. BoroUI ändert Blizzards Sperre nicht selbst.")
    -- Other minimap addons.
    s.sub("Andere Minimap-Addons")
    reloadCheck(s, "beside", "Trotzdem BoroUIs Minimap verwenden")
    s.note("Ist SexyMap, BasicMinimap oder ElvUIs Minimap geladen, lässt BoroUI die Karte in Ruhe.")
    -- Surface and rim.
    s.section("Hintergrund und Rand", "Karte und Kopfleiste als eine Fläche, wie Quest-Tracker und Chat")
    s.row("Hintergrund", UI.Choice(f, { { "card", "Ganz" }, { "head", "Nur Kopf" }, { "glass", "Glas" },
        { "none", "Ohne" } }, getter("surface"), setter("surface"), apply))
    s.fine()
    s.row("Deckkraft", UI.Stepper(f, getter("cardAlpha"), setter("cardAlpha"), 0.2, 1, 0.05, pct, apply))
    s.fineEnd()
    s.row("Rand", UI.Choice(f, { { "none", "Kein" }, { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        function() return cfg().rim == 0 and "none" or cfg().borderColor end, function(v)
            local o = cfg()
            if v == "none" then
                o.rim, o.borderColor = 0, "hair"
                return
            end
            -- A width the player has stays; after "Kein" it is the width of the ready looks.
            if o.rim == 0 then o.rim = ns.MinimapLook.RingPlate() and 10 or 3 end
            o.borderColor = v
        end, apply))
    s.note("Ohne Rand werden die Ecken der Karte eckig. Bei der runden Karte ist der Rand der Ring.")

    -- The player's own offset of one element, as two rows where the element has its settings.
    local function offsetRows(key, labelX, labelY, changed)
        for _, row in ipairs({ { "x", labelX }, { "y", labelY } }) do
            local axis = row[1]
            s.row(row[2], UI.Stepper(f, function()
                local t = cfg().offsets and cfg().offsets[key]
                return t and t[axis] or 0
            end, function(v)
                local o = cfg()
                o.offsets = o.offsets or {}
                o.offsets[key] = o.offsets[key] or { x = 0, y = 0 }
                o.offsets[key][axis] = v
            end, -200, 200, 1, px, changed or apply))
        end
    end

    -- Kopfleiste.
    s.area("head", "Kopfleiste")
    s.section("Platz und Stil", "Das Band mit Zone, Uhr und Knöpfen über oder unter der Karte")
    reloadCheck(s, "head", "Kopfleiste zeigen")
    s.needs(getter("head"))
    s.row("Platz", UI.Choice(f, { { "top", "Über der Karte" }, { "bottom", "Unter der Karte" },
        { "over", "Auf der Karte" }, { "ring", "Am Ring (runde Karte)" } },
        getter("headPos"), setter("headPos"), apply))
    s.note("Runde Karte: „Auf der Karte“ wirkt wie „Am Ring“, weil ein Band am oberen Rand nicht in den Kreis passt.")
    s.fine()
    -- These do something only while the round map has its ring.
    s.needs(function() return cfg().head and ns.MinimapLook.Ring() end)
    s.note("Das Textfeld trägt Zonenname, Uhr und Infofelder an der runden Karte.")
    s.row("Textfeld am Ring", UI.Choice(f, { { "bottom", "Plakette unten" }, { "top", "Plakette oben" }, { "free", "Frei" } },
        function() return cfg().ringField == "free" and "free" or cfg().ringFieldPos or "bottom" end, function(v)
            cfg().ringField = v == "free" and "free" or "plate"
            if v ~= "free" then cfg().ringFieldPos = v end
        end, apply))
    s.fineEnd()
    s.needs(getter("head"))
    s.row("Hintergrund des Kopfs", UI.Choice(f, { { "band", "Dunkles Band" }, { "dark", "Dunkel" }, { "flat", "Ohne" } },
        getter("headStyle"), setter("headStyle"), apply))
    s.fine()
    -- One line: at the head, and on the wide ring its edge (which knows no zone kind and stays gold).
    s.row("Farbige Linie", UI.Choice(f, { { "zone", "Gebietsart" }, { "class", "Klasse" }, { "gold", "Gold" },
        { "none", "Aus" } }, getter("accentLine"), function(v)
        cfg().accentLine = v
        cfg().ringLine = v == "none" and "off" or v == "zone" and "gold" or v
    end, apply))
    s.note("Am breiten Ring färbt sie auch dessen Rand; bei „Gebietsart“ ist er gold.")
    s.fineEnd()
    s.section("Zonenname")
    showCheck(s, "zone", "Zonenname zeigen")
    s.needs(shown("zone"))
    s.fine()
    s.row("Größe", UI.Stepper(f, getter("zoneSize"), setter("zoneSize"), 10, 24, 0.5, pt, apply))
    offsetRows("zone", "Versatz X (waagerecht)", "Versatz Y (senkrecht)")
    s.fineEnd()
    s.row("Farbe", UI.Choice(f, { { "text", "Hell" }, { "tint", "Leicht getönt" }, { "pvp", "PvP-Farbe" },
        { "accent", "Akzent" } }, getter("zoneColor"), setter("zoneColor"), apply))
    s.row("Unterzone", UI.Choice(f, { { "off", "Wie Blizzard" }, { "line", "Zweite Zeile" }, { "tip", "Nur im Tooltip" } },
        getter("zoneSub"), setter("zoneSub"), apply))
    s.note("Zweite Zeile und Tooltip zeigen oben das Gebiet, in Instanzen deren Namen; mit der zweiten Zeile wird die Kopfleiste höher.")
    s.section("Uhr")
    local mm = ns:GetModule("Minimap")
    showCheck(s, "clock", "Uhr zeigen")
    s.needs(shown("clock"))
    s.fine()
    s.row("Größe", UI.Stepper(f, getter("clockSize"), setter("clockSize"), 9, 20, 0.5, pt, apply))
    offsetRows("clock", "Versatz X (waagerecht)", "Versatz Y (senkrecht)")
    s.fineEnd()
    s.check("24-Stunden-Anzeige", function() return mm:GetClock("military") end,
        function(v) mm:SetClock("military", v) end)
    s.check("Ortszeit statt Serverzeit", function() return mm:GetClock("local") end,
        function(v) mm:SetClock("local", v) end)

    -- Knöpfe.
    s.area("buttons", "Knöpfe")
    s.section("Knöpfe in der Kopfleiste", "Welche von Blizzards Knöpfen die Leiste zeigt")
    -- Always, only under the pointer, or never. isOn, setOn: where the button keeps on and off.
    local WHEN = { { "always", "Immer" }, { "hover", "Unter der Maus" }, { "never", "Nie" } }
    local function when(key, label, isOn, setOn, changed)
        s.row(label, UI.Choice(f, WHEN, function()
            if not isOn() then return "never" end
            return type(cfg().buttonMode) == "table" and cfg().buttonMode[key] == "hover" and "hover" or "always"
        end, function(v)
            local o = cfg()
            if type(o.buttonMode) ~= "table" then o.buttonMode = {} end
            setOn(v ~= "never")
            o.buttonMode[key] = v == "hover" and "hover" or nil
        end, changed or apply))
    end
    local function whenHead(key, label)
        when(key, label, shown(key), function(on) cfg().show[key] = on end)
    end
    -- "All only under the pointer" wins over the single choices.
    s.check("Alle Knöpfe nur zeigen, wenn die Maus auf der Karte ist", getter("buttonHover"), setter("buttonHover"), apply)
    s.note("Ist er an, gilt „Unter der Maus“ für jeden Knopf, auch für den BoroUI-Knopf; was auf „Nie“ steht, bleibt weg.")
    local function single() return not cfg().buttonHover end
    s.needs(single)
    -- The place of a button does not hang on when it shows.
    local function offsets(key, labelX, labelY)
        s.fine()
        s.needs(nil)
        offsetRows(key, labelX, labelY)
        s.note("X verschiebt waagerecht (negativ nach links), Y senkrecht (negativ nach unten). Knöpfe am Ring der runden Karte folgen dem Versatz nicht.")
        s.fineEnd()
        s.needs(single)
    end
    whenHead("tracking", "Lupe (Verfolgung)")
    offsets("tracking", "Lupe: Versatz X", "Lupe: Versatz Y")
    whenHead("calendar", "Kalender")
    offsets("calendar", "Kalender: Versatz X", "Kalender: Versatz Y")
    whenHead("compartment", "Addon-Fach (Zahl)")
    offsets("compartment", "Addon-Fach: Versatz X", "Addon-Fach: Versatz Y")
    s.needs(nil)
    showCheck(s, "zoom", "Zoom-Knöpfe (+ / –)")
    offsets("zoom", "Zoom-Knöpfe: Versatz X", "Zoom-Knöpfe: Versatz Y")
    s.needs(nil)
    showCheck(s, "diel", "Tag / Nacht (Sonne, Mond)")
    s.row("Platz", UI.Choice(f, { { "head", "Kopfleiste" }, { "foot", "Fußleiste" } },
        function() return cfg().buttonsPos or "head" end, setter("buttonsPos"), apply))
    s.fine()
    s.needs(ns.MinimapLook.Ring)
    s.row("Seite auf dem Ring", UI.Choice(f, { { "right", "Rechts" }, { "left", "Links" } },
        function() return cfg().ringSide or "right" end, setter("ringSide"), apply))
    s.note("Zoom und BoroUI-Knopf sitzen beim breiten Ring (Feld „Plakette“) ebenfalls auf dem Ring; der Zoom erscheint wie bei Blizzard erst unter der Maus.")
    s.fineEnd()
    s.needs(nil)
    s.section("Post und Handwerk", "Das Symbol für neue Post und Handwerksaufträge")
    s.row("Ecke", UI.Choice(f, { CORNERS[1], CORNERS[2], CORNERS[3], CORNERS[4], { "head", "Kopfleiste" } },
        getter("indicatorPos"), setter("indicatorPos"), apply))
    s.fine()
    offsetRows("mail", "Versatz X (waagerecht)", "Versatz Y (senkrecht)")
    s.fineEnd()
    s.note("Am Ring sitzt das Symbol immer auf dem Ring, gegenüber den Knöpfen.")
    -- Expansion and event button.
    s.section("Erweiterung und Ereignis", "Blizzards Knöpfe für die Erweiterungsübersicht und laufende Ereignisse")
    showCheck(s, "landing", "Erweiterungsknopf zeigen")
    showCheck(s, "event", "Ereignisknopf zeigen")
    s.needs(function() return shown("landing")() or shown("event")() end)
    s.row("Ecke", UI.Choice(f, CORNERS, getter("extraPos"), setter("extraPos"), apply))
    s.section("BoroUI-Knopf", "Öffnet die Einstellungen; ziehen verschiebt ihn am Rand der Karte")
    s.needs(single)
    when("boro", "BoroUI-Knopf", function() return cfg().button ~= false end, function(on) cfg().button = on end,
        function()
            apply()
            if ns.MinimapButton then ns.MinimapButton:Apply() end
        end)
    s.needs(function() return cfg().button ~= false end)
    s.action("Knopf zurücksetzen", 170, "Setzt den Knopf an seinen Platz am Rand der Karte",
        function() if ns.MinimapButton then ns.MinimapButton:Reset() end end)
    s.section("Addon-Tasche", "Knöpfe anderer Addons gesammelt; Rechtsklick auf die Karte öffnet sie")
    reloadCheck(s, "tray", "Addon-Tasche verwenden")
    s.needs(getter("tray"))
    s.fine()
    s.row("Je Reihe", UI.Stepper(f, getter("trayColumns"), setter("trayColumns"), 2, 10, 1,
        function(v) return ("%d"):format(v) end, apply))
    s.check("Blizzards Addon-Fach einbeziehen", function() return cfg().trayCompartment ~= false end,
        setter("trayCompartment"), function() if ns.MinimapTray and ns.MinimapTray:Ready() then ns.MinimapTray:Scan() end end)
    s.fineEnd()
    -- Addon tray.
    local function trayModes() if ns.MinimapTray and ns.MinimapTray:Ready() then ns.MinimapTray:ApplyModes() end end
    s.check("Bei Maus darüber öffnen", getter("trayHover"), setter("trayHover"))
    s.note("Zusätzlich zum Rechtsklick öffnet die Tasche, wenn der Mauszeiger kurz auf der Karte ruht. Einträge aus Blizzards Addon-Fach erscheinen als Knöpfe; hat ein Addon schon einen Kartenknopf, steht es nur einmal da.")
    s.sub("Knöpfe der Tasche")
    s.needs(getter("tray"))
    Options.trayList = s.custom(ns.MinimapTrayOptions.List(f, s.inner), 24)
    s.action("Alphabetisch sortieren", 190, "Vergisst die eigene Reihenfolge der Knöpfe",
        function()
            ns.MinimapTrayList.ResetOrder()
            Options.trayList:Refresh()
            trayModes()
        end)
    s.note("„An der Karte“ lässt einen Knopf, wo sein Addon ihn hinsetzt; „Versteckt“ blendet ihn ganz aus. Die Liste zeigt die Knöpfe, die die Tasche in dieser Sitzung gesehen hat.")

    -- Infofelder.
    local F = ns.MinimapFields
    s.area("fields", "Infofelder")
    s.section("Felder", "Kleine Anzeigen in der Kopfleiste oder in einer Fußleiste auf der anderen Seite der Karte; jedes mit Tooltip und Klick")
    for _, key in ipairs(F.KEYS) do
        local def, choices = F.DEFS[key], {}
        for _, p in ipairs(def.places) do choices[#choices + 1] = { p, PLACES[p] } end
        s.row(def.label, UI.Choice(f, choices, function() return F.Place(key) end,
            function(v) F.SetPlace(key, v) end, apply))
    end
    s.note("Die Kopfleiste ist schmal: was nicht hineinpasst, steht besser in der Fußleiste. Felder ohne Inhalt nehmen keinen Platz ein.")
    s.section("Reihenfolge", "Von links nach rechts, in Kopf- und Fußleiste")
    Options.order = s.custom(orderList(f, apply), #F.KEYS * 28 + 4)
    s.section("Einzelne Felder")
    -- The info bar shows the same fields.
    local function placed(key)
        return function()
            local bar = ns.Config:Get("infobar")
            return F.Place(key) ~= "off" or bar.enabled and bar.fields[key]
        end
    end
    s.needs(placed("latency"))
    s.row("Latenz", UI.Choice(f, { { "world", "Welt" }, { "home", "Heim" }, { "both", "Beide" } },
        getter("latencyKind"), setter("latencyKind"), apply))
    s.needs(placed("reset"))
    s.row("Reset", UI.Choice(f, { { "daily", "Täglich" }, { "weekly", "Wöchentlich" } },
        getter("resetKind"), setter("resetKind"), apply))
    s.needs(function() return F.Place("difficulty") == "badge" end)
    s.row("Marke der Schwierigkeit", UI.Choice(f, { { "TOPLEFT", "Oben links" }, { "TOP", "Oben Mitte" },
        { "TOPRIGHT", "Oben rechts" }, { "BOTTOMLEFT", "Unten links" }, { "BOTTOMRIGHT", "Unten rechts" } },
        getter("difficultyPos"), setter("difficultyPos"), apply))

    -- Zoom und Drehung.
    s.area("zoom", "Zoom und Drehung")
    s.section("Zoom und Koordinaten")
    s.row("Zoomstufe", UI.Stepper(f, getter("mapZoom"), setter("mapZoom"), 0, 5, 1,
        function(v) return v == 0 and L("Weit") or ("%s %d"):format(L("Zoom"), v) end, function()
            if Minimap and Minimap.SetZoom then Minimap:SetZoom(cfg().mapZoom or 0) end
        end))
    s.row("Automatisch herauszoomen", UI.Stepper(f, getter("autoZoom"), setter("autoZoom"), 0, 60, 5,
        function(v) return v == 0 and L("Aus") or ("%d\194\160s"):format(v) end, apply))
    s.check("Zoomen mit dem Mausrad", getter("wheelZoom"), setter("wheelZoom"), apply)
    s.check("Koordinaten unten auf der Karte", getter("coords"), setter("coords"), apply)
    s.needs(getter("coords"))
    s.fine()
    offsetRows("coords", "Koordinaten: Versatz X", "Koordinaten: Versatz Y")
    s.fineEnd()
    -- Turning map and north mark.
    s.section("Drehung", "Die Karte mit dem Blick drehen oder Norden oben halten")
    local function north() if ns.MinimapNorth then ns.MinimapNorth.Apply() end end
    s.row("Karte drehen", UI.Choice(f, { { "edit", "Wie im Edit Mode" }, { "on", "Drehen" }, { "off", "Norden oben" } },
        function() return cfg().rotate or "edit" end, setter("rotate"), north))
    s.row("Nordmarke", UI.Choice(f, { { "off", "Aus" }, { "turn", "Beim Drehen" }, { "always", "Immer" } }, function()
        if cfg().north == false then return "off" end
        return cfg().northAlways and "always" or "turn"
    end, function(v) cfg().north, cfg().northAlways = v ~= "off", v == "always" end, north))
    s.needs(function() return cfg().north ~= false end)
    s.fine()
    offsetRows("north", "Nordmarke: Versatz X", "Nordmarke: Versatz Y", north)
    s.fineEnd()
    s.note("„Drehen“ und „Norden oben“ setzt BoroUI außerhalb des Kampfes und nach jedem Edit Mode wieder; „Wie im Edit Mode“ lässt Blizzards Einstellung gelten. Die Nordmarke wandert mit, solange die Karte sich dreht; in Instanzen nennt das Spiel keine Blickrichtung, dann fehlt sie.")

    -- Verhalten.
    s.area("behavior", "Verhalten")
    s.section("Kampf und Instanzen", "Die Karte abdunkeln oder ausblenden; ausgeblendet nimmt sie auch keine Klicks an")
    local function situ() if mm.SituationAlpha then mm.SituationAlpha() end end
    local MODES = { { "none", "Normal" }, { "fade", "Abdunkeln" }, { "hide", "Ausblenden" } }
    s.row("Im Kampf", UI.Choice(f, MODES, getter("combatMode"), setter("combatMode"), situ))
    -- One choice for all instances; where the three differ, no step fits.
    s.row("In Instanzen", UI.Choice(f, MODES, function()
        local o = cfg()
        return o.pvpMode == o.instanceMode and o.scenarioMode == o.instanceMode and o.instanceMode or nil
    end, function(v)
        local o = cfg()
        o.instanceMode, o.pvpMode, o.scenarioMode = v, v, v
    end, situ))
    s.note("Instanzen: Dungeons, Raids, Schlachtfelder, Arenen, Szenarien und Tiefen.")
    s.needs(function()
        local o = cfg()
        return o.combatMode == "fade" or o.instanceMode == "fade" or o.pvpMode == "fade" or o.scenarioMode == "fade"
    end)
    s.row("Deckkraft, wenn abgedunkelt", UI.Stepper(f, getter("combatAlpha"), setter("combatAlpha"), 0.1, 0.9, 0.05, pct, situ))
    s.needs(nil)
    s.sub("Unter der Maus")
    s.row("Einblenden", UI.Choice(f, { { "off", "Immer sichtbar" }, { "all", "Ganze Karte" }, { "bars", "Nur Leisten" } },
        getter("hover"), setter("hover"), situ))
    s.note("„Ganze Karte“ und „Nur Leisten“ zeigen sie erst, wenn der Mauszeiger darauf steht.")
    s.note("Tastenbelegung „Minimap ein/aus“: im Spielmenü unter Optionen, Tastaturbelegung, Addons (BoroUI), oder /boro minimap toggle.")
    s.section("Klicks auf die Karte", "Rechtsklick öffnet die Addon-Tasche; der Mittelklick öffnet das Mikromenü mit BoroUI oder ist frei wählbar")
    s.row("Mittelklick", UI.Choice(f, { { "micro", "Mikromenü" }, { "ping", "Ping" }, { "tracking", "Verfolgung" }, { "calendar", "Kalender" },
        { "map", "Weltkarte" }, { "none", "Nichts" } }, getter("middleClick"), setter("middleClick"), apply))
    s.row("Rechtsklick", UI.Choice(f, { { "tray", "Addon-Tasche" }, { "tracking", "Verfolgung" }, { "micro", "Mikromenü" },
        { "calendar", "Kalender" }, { "map", "Weltkarte" }, { "none", "Nichts" } },
        function() return cfg().rightClick or "tray" end, setter("rightClick"), apply))
    -- Who pinged.
    s.row("Pings", UI.Choice(f, { { "off", "Aus" }, { "others", "Nur andere" }, { "all", "Alle" } }, function()
        if not cfg().pingName then return "off" end
        return cfg().pingOwn == false and "others" or "all"
    end, function(v)
        cfg().pingName = v ~= "off"
        if v ~= "off" then cfg().pingOwn = v == "all" end
    end, apply))
    s.note("Pings zeigen, wer auf die Karte gepingt hat; der Name steht kurz unten auf der Karte. In Instanzen kann das Spiel den Namen verbergen; eigene Pings lassen sich nur ausnehmen, wo das Spiel den Pingenden offen nennt.")

    return Head.Finish(s, f, Options.area)
end

function Options:Refresh()
    if page and page.Refresh then page.Refresh() end
end

-- As a page of the settings window.
function Options:Frame()
    if not page then page = build() end
    return page
end

function Options:Toggle()
    ns.Settings:Toggle("minimap")
end
