local ns = BoroUI_NS

-- Settings page "Minimap" (/boro minimap), a flat page. Shape and switches apply live; head band,
-- own frame and addon tray switch after /reload.
local Options = {}
ns.MinimapOptions = Options

local page

-- For the rows "Größe und Platz" (SizeRows.lua): the shapes and label, min, max, step.
Options.SHAPES = { { "square", "Eckig" }, { "rounded", "Abgerundet" }, { "round", "Rund" }, { "slant", "Schräg" } }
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
local HEAD_ON = "Kopfleiste zeigen"

-- Mover ids to areas.
function Options.AreaOf(id)
    if id == "Minimap" then return "shape" end
end

-- Whether a head item shows (cfg().show), and its switch.
local function shown(key) return function() return cfg().show[key] ~= false end end
local function show(key) return function(v) cfg().show[key] = v end end

-- The player's own offset of one element: getter and setter of one axis.
local function offset(key, axis)
    return function()
        local t = cfg().offsets and cfg().offsets[key]
        return t and t[axis] or 0
    end, function(v)
        local o = cfg()
        o.offsets = o.offsets or {}
        o.offsets[key] = o.offsets[key] or { x = 0, y = 0 }
        o.offsets[key][axis] = v
    end
end
local function offsetStep(parent, key, axis, changed)
    local get, set = offset(key, axis)
    return ns.UI.Stepper(parent, get, set, -200, 200, 1, px, changed or apply)
end
-- As two rows, seldom used.
local function offsetRows(s, f, key, name, changed)
    s.row(name .. ": Versatz X", offsetStep(f, key, "x", changed))
    s.row(name .. ": Versatz Y", offsetStep(f, key, "y", changed))
end

local CORNERS = { { "TOPLEFT", "Oben links" }, { "TOPRIGHT", "Oben rechts" }, { "BOTTOMLEFT", "Unten links" },
    { "BOTTOMRIGHT", "Unten rechts" } }

local function sizeAndPlace(s, f)
    local UI, Look = ns.UI, ns.MinimapLook
    s.area("shape", "Form und Größe")
    s.section("Größe und Platz")
    local size = ns.SizeRows.Minimap()
    s.steps(size.steps)
    s.rows(size)
    s.needs(function() return cfg().square and cfg().shape == "slant" end, "Form: Schräg")
    s.check("Etwas breiter als hoch", getter("slantWide"), setter("slantWide"), apply)
    s.needs(nil)
    -- A list that only writes: a look is many values, so none of them is "chosen".
    local looks, words = { { "", "Wählen …" } }, {}
    for _, p in ipairs(Look.PRESETS) do
        looks[#looks + 1] = { p[1], p[2] }
        words[#words + 1] = ns.L(p[2]) .. ": " .. ns.L(p[3])
    end
    s.row("Fertiger Look", UI.Dropdown(f, 160, looks, function() return "" end, function(v)
        if v == "" then return end
        Look.ApplyPreset(v)
    end, function() Options:Refresh() end))
    s.note("Stellt Form, Fläche, Rand, Kopf, Knöpfe und Infofelder auf einmal um.")
    s.note(table.concat(words, "\n"))
    s.also("Vorlagen")
    s.more(true)
    s.check("Minimap in BoroUIs Rahmen", getter("takeover"), setter("takeover"))
    s.reload()
    s.note("Ohne eigenen Rahmen bestimmt Blizzards Edit Mode Größe und Platz der Karte.")
    s.needs(function() return cfg().takeover and cfg().shape ~= "round" and cfg().shape ~= "slant" end, "„Eckig“ oder „Abgerundet“ und „Minimap in BoroUIs Rahmen“")
    -- The height follows the width until it is set.
    s.action("Höhe wie Breite", 160, "Die Karte wird wieder so hoch wie breit", function()
        cfg().mapHeight = nil
        apply()
        Options:Refresh()
    end)
    s.needs(nil)
    s.row("Zonenkarte andocken", UI.Choice(f, { { "off", "Aus" }, { "below", "Unter der Karte" },
        { "beside", "Neben der Karte" } }, function() return cfg().zoneDock or "off" end, setter("zoneDock"),
        function() if ns.MinimapZoneDock then ns.MinimapZoneDock.Apply() end end))
    s.note("Die Zonenkarte öffnet Blizzard mit der Taste „Zonenkarte“; BoroUI hängt sie dann an. "
        .. "Frei verschieben: Rechtsklick auf ihren Reiter, „Zonenkarte sperren“ abwählen, dann am Reiter ziehen.")
    s.check("Trotz anderem Minimap-Addon", getter("beside"), setter("beside"))
    s.reload()
    s.note("Ist SexyMap, BasicMinimap oder ElvUIs Minimap geladen, lässt BoroUI die Karte sonst in Ruhe.")
    s.also("Andere Minimap-Addons")
    s.also("Trotzdem BoroUIs Minimap verwenden")
    s.more(false)

    s.section("Hintergrund und Rand")
    s.row("Hintergrund", UI.Choice(f, { { "card", "Ganz" }, { "head", "Nur Kopf" }, { "glass", "Glas" },
        { "none", "Ohne" } }, getter("surface"), setter("surface"), apply))
    s.row("Rand", UI.Choice(f, { { "none", "Kein" }, { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        function() return cfg().rim == 0 and "none" or cfg().borderColor end, function(v)
            local o = cfg()
            if v == "none" then
                o.rim, o.borderColor = 0, "hair"
                return
            end
            -- A width the player has stays; after "Kein" it is the width of the ready looks.
            if o.rim == 0 then o.rim = 3 end
            o.borderColor = v
        end, apply))
    s.note("Ohne Rand werden die Ecken der Karte eckig. Bei der runden Karte ist der Rand der Ring.")
    s.more(true)
    s.row("Deckkraft", UI.Stepper(f, getter("cardAlpha"), setter("cardAlpha"), 0.2, 1, 0.05, pct, apply))
end

local function headBar(s, f)
    local UI = ns.UI
    s.area("head", "Kopfleiste")
    s.section("Kopfleiste", "Das Band mit Zone, Uhr und Knöpfen über oder unter der Karte")
    s.check(HEAD_ON, getter("head"), setter("head"))
    s.reload()
    s.needs(getter("head"), HEAD_ON)
    s.row("Platz", UI.Choice(f, { { "top", "Über der Karte" }, { "bottom", "Unter der Karte" },
        { "over", "Auf der Karte" }, { "ring", "Am Ring (runde Karte)" } },
        getter("headPos"), setter("headPos"), apply))
    s.note("Runde Karte: „Auf der Karte“ wirkt wie „Am Ring“, weil ein Band am oberen Rand nicht in den Kreis passt.")
    s.note("Schräge Karte: Name und Uhr stehen frei über oder unter der Karte; „Auf der Karte“ gilt als darüber, „Am Ring“ als darunter.")
    s.more(true)
    s.row("Hintergrund", UI.Choice(f, { { "band", "Dunkles Band" }, { "dark", "Dunkel" }, { "flat", "Ohne" } },
        getter("headStyle"), setter("headStyle"), apply))
    s.also("Hintergrund des Kopfs")
    s.row("Farbige Linie", UI.Choice(f, { { "zone", "Gebietsart" }, { "class", "Klasse" }, { "gold", "Gold" },
        { "none", "Aus" } }, getter("accentLine"), setter("accentLine"), apply))
    -- Does something only while the round map has its ring.
    s.needs(function() return cfg().head and ns.MinimapLook.Ring() end, "eine runde Karte mit Kopfleiste am Ring")
    s.row("Textfeld am Ring", UI.Choice(f, { { "bottom", "Unten" }, { "top", "Oben" } },
        function() return cfg().ringFieldPos or "bottom" end, setter("ringFieldPos"), apply))
    s.note("Das Textfeld trägt Zonenname, Uhr und Infofelder an der runden Karte.")
    s.more(false)

    s.needs(nil)
    s.sub("Zonenname")
    s.check("Zonenname zeigen", shown("zone"), show("zone"), apply)
    s.needs(shown("zone"))
    s.more(true)
    s.row("Farbe", UI.Choice(f, { { "text", "Hell" }, { "tint", "Leicht getönt" }, { "pvp", "PvP-Farbe" },
        { "accent", "Akzent" } }, getter("zoneColor"), setter("zoneColor"), apply))
    s.row("Unterzone", UI.Choice(f, { { "off", "Wie Blizzard" }, { "line", "Zweite Zeile" }, { "tip", "Nur im Tooltip" } },
        getter("zoneSub"), setter("zoneSub"), apply))
    s.note("Zweite Zeile und Tooltip zeigen oben das Gebiet, in Instanzen deren Namen; mit der zweiten Zeile wird die Kopfleiste höher.")
    s.row("Größe des Zonennamens", UI.Stepper(f, getter("zoneSize"), setter("zoneSize"), 10, 24, 0.5, pt, apply))
    offsetRows(s, f, "zone", "Zonenname")
    s.more(false)

    s.needs(nil)
    local mm = ns:GetModule("Minimap")
    s.sub("Uhr")
    s.check("Uhr zeigen", shown("clock"), show("clock"), apply)
    s.needs(shown("clock"))
    s.more(true)
    s.row("Größe der Uhr", UI.Stepper(f, getter("clockSize"), setter("clockSize"), 9, 20, 0.5, pt, apply))
    offsetRows(s, f, "clock", "Uhr")
    s.check("24-Stunden-Anzeige", function() return mm:GetClock("military") end,
        function(v) mm:SetClock("military", v) end)
    s.check("Ortszeit statt Serverzeit", function() return mm:GetClock("local") end,
        function(v) mm:SetClock("local", v) end)
end

-- Always, only under the pointer, or never.
local WHEN = { { "always", "Immer" }, { "hover", "Maus darüber" }, { "never", "Nie" } }
local ON = { { "always", "Immer" }, { "never", "Nie" } }
-- "All only under the pointer" wins over the single choices.
local function single() return not cfg().buttonHover end

-- The column "Zeigen" of a button. isOn, setOn: where the button keeps on and off.
local function whenChoice(key, isOn, setOn, changed)
    return function(line)
        return ns.UI.Choice(line, WHEN, function()
            if not isOn() then return "never" end
            return type(cfg().buttonMode) == "table" and cfg().buttonMode[key] == "hover" and "hover" or "always"
        end, function(v)
            local o = cfg()
            if type(o.buttonMode) ~= "table" then o.buttonMode = {} end
            setOn(v ~= "never")
            o.buttonMode[key] = v == "hover" and "hover" or nil
        end, changed or apply), single
    end
end
local function onChoice(key)
    return function(line)
        return ns.UI.Choice(line, ON, function() return shown(key)() and "always" or "never" end,
            function(v) show(key)(v ~= "never") end, apply)
    end
end
local function axis(key, a) return function(line) return offsetStep(line, key, a) end end

local function applyBoro()
    apply()
    if ns.MinimapButton then ns.MinimapButton:Apply() end
end

local function buttons(s, f)
    local UI = ns.UI
    local PLACE = "Der Platz: X verschiebt waagerecht (negativ nach links), Y senkrecht (negativ nach unten). Knöpfe am Ring der runden Karte folgen ihm nicht."
    s.area("buttons", "Knöpfe")
    s.section("Knöpfe", "Welche Knöpfe an der Karte stehen, wann und wo")
    Options.buttonTable = ns.RowTable.Add(s, f, { first = "Knopf", apply = applyBoro,
        cols = { { "Zeigen", 120 }, { "Versatz X", 120, extra = true }, { "Versatz Y", 120, extra = true } },
        rows = {
            { label = "Lupe", also = "Lupe (Verfolgung)", help = PLACE,
                whenChoice("tracking", shown("tracking"), show("tracking")), axis("tracking", "x"), axis("tracking", "y") },
            { label = "Kalender", help = PLACE,
                whenChoice("calendar", shown("calendar"), show("calendar")), axis("calendar", "x"), axis("calendar", "y") },
            { label = "Addon-Fach", also = "Addon-Fach (Zahl)", help = PLACE,
                whenChoice("compartment", shown("compartment"), show("compartment")), axis("compartment", "x"), axis("compartment", "y") },
            { label = "Zoom-Knöpfe", also = "Zoom-Knöpfe (+ / –)", help = PLACE, onChoice("zoom"), axis("zoom", "x"), axis("zoom", "y") },
            { label = "Tag / Nacht", also = "Tag / Nacht (Sonne, Mond)", onChoice("diel") },
            { label = "Erweiterung", also = "Erweiterungsknopf zeigen", help = "Blizzards Knopf für die Erweiterungsübersicht", onChoice("landing") },
            { label = "Ereignis", also = "Ereignisknopf zeigen", help = "Blizzards Knopf für laufende Ereignisse", onChoice("event") },
            { label = "Post, Handwerk", also = "Post und Handwerk", help = "Das Symbol für neue Post und Handwerksaufträge zeigt sich von selbst.",
                [2] = axis("mail", "x"), [3] = axis("mail", "y") },
            { label = "BoroUI-Knopf", help = "Öffnet die Einstellungen; ziehen verschiebt ihn am Rand der Karte",
                whenChoice("boro", function() return cfg().button ~= false end, function(on) cfg().button = on end, applyBoro) },
        } })
    s.check("Alle nur bei Maus auf der Karte", getter("buttonHover"), setter("buttonHover"), applyBoro)
    s.also("Alle Knöpfe nur zeigen, wenn die Maus auf der Karte ist")
    s.note("Ist er an, gilt „Maus darüber“ für jeden Knopf, auch für den BoroUI-Knopf; was auf „Nie“ steht, bleibt weg.")
    s.row("Platz der Knöpfe", UI.Choice(f, { { "head", "Kopfleiste" }, { "foot", "Fußleiste" } },
        function() return cfg().buttonsPos or "head" end, setter("buttonsPos"), apply))
    s.more(true)
    s.row("Ecke für Post, Handwerk", UI.Choice(f, { CORNERS[1], CORNERS[2], CORNERS[3], CORNERS[4], { "head", "Kopfleiste" } },
        getter("indicatorPos"), setter("indicatorPos"), apply))
    s.note("Am Ring sitzt das Symbol immer auf dem Ring, gegenüber den Knöpfen.")
    s.needs(function() return shown("landing")() or shown("event")() end, "Erweiterung oder Ereignis")
    s.row("Ecke für Erweiterung, Ereignis", UI.Choice(f, CORNERS, getter("extraPos"), setter("extraPos"), apply))
    s.also("Erweiterung und Ereignis")
    s.needs(ns.MinimapLook.Ring, "eine runde Karte mit Kopfleiste am Ring")
    s.row("Seite auf dem Ring", UI.Choice(f, { { "right", "Rechts" }, { "left", "Links" } },
        function() return cfg().ringSide or "right" end, setter("ringSide"), apply))
    s.needs(function() return cfg().button ~= false end, "BoroUI-Knopf")
    s.action("BoroUI-Knopf zurücksetzen", 200, "Setzt den Knopf an seinen Platz am Rand der Karte",
        function() if ns.MinimapButton then ns.MinimapButton:Reset() end end)
    s.also("Knopf zurücksetzen")
end

local PLACES = { off = "Aus", head = "Kopf", foot = "Fuß", badge = "Marke" }
local function fields(s, f)
    local UI, F = ns.UI, ns.MinimapFields
    s.area("fields", "Infofelder")
    s.section("Infofelder", "Kleine Anzeigen in der Kopfleiste oder in einer Fußleiste auf der anderen Seite der Karte; jedes mit Tooltip und Klick")
    local rows = {}
    for _, key in ipairs(F.KEYS) do
        local def, choices = F.DEFS[key], {}
        for _, p in ipairs(def.places) do choices[#choices + 1] = { p, PLACES[p] } end
        rows[#rows + 1] = { label = def.label, function(line)
            return UI.Choice(line, choices, function() return F.Place(key) end, function(v) F.SetPlace(key, v) end, apply)
        end }
    end
    -- Wide enough for the four places side by side.
    Options.fieldTable = ns.RowTable.Add(s, f, { first = "Feld", apply = apply, cols = { { "Platz", 240 } }, rows = rows })
    s.action("Reihenfolge der Felder …", 200, "Ziehen in der Tabelle auf der Seite „Infoleiste“; die Reihenfolge gilt für Leiste und Minimap",
        function()
            ns.Settings:Open("hud")
            ns.Settings.Page("hud").ShowSection("Felder")
        end)
    s.also("Reihenfolge")
    -- The info bar shows the same fields.
    local function placed(key)
        return function()
            local bar = ns.Config:Get("infobar")
            return F.Place(key) ~= "off" or bar.enabled and bar.fields[key]
        end
    end
    s.more(true)
    s.needs(placed("latency"), "das Feld in Leiste oder Minimap")
    s.row("Latenz zeigt", UI.Choice(f, { { "world", "Welt" }, { "home", "Heim" }, { "both", "Beide" } },
        getter("latencyKind"), setter("latencyKind"), apply))
    s.needs(placed("reset"), "das Feld in Leiste oder Minimap")
    s.row("Reset zeigt", UI.Choice(f, { { "daily", "Täglich" }, { "weekly", "Wöchentlich" } },
        getter("resetKind"), setter("resetKind"), apply))
    s.needs(function() return F.Place("difficulty") == "badge" end, "Schwierigkeit als Marke")
    s.row("Marke der Schwierigkeit", UI.Choice(f, { { "TOPLEFT", "Oben links" }, { "TOP", "Oben Mitte" },
        { "TOPRIGHT", "Oben rechts" }, { "BOTTOMLEFT", "Unten links" }, { "BOTTOMRIGHT", "Unten rechts" } },
        getter("difficultyPos"), setter("difficultyPos"), apply))
end

local function zoom(s, f)
    local UI, L = ns.UI, ns.L
    s.area("zoom", "Zoom und Drehung")
    s.section("Zoom und Drehung")
    s.check("Zoomen mit dem Mausrad", getter("wheelZoom"), setter("wheelZoom"), apply)
    s.more(true)
    s.row("Automatisch herauszoomen", UI.Stepper(f, getter("autoZoom"), setter("autoZoom"), 0, 60, 5,
        function(v) return v == 0 and L("Aus") or ("%d\194\160s"):format(v) end, apply))
    s.more(false)
    local function north() if ns.MinimapNorth then ns.MinimapNorth.Apply() end end
    s.row("Karte drehen", UI.Choice(f, { { "edit", "Wie im Edit Mode" }, { "on", "Drehen" }, { "off", "Norden oben" } },
        function() return cfg().rotate or "edit" end, setter("rotate"), north))
    s.note("„Drehen“ und „Norden oben“ setzt BoroUI außerhalb des Kampfes und nach jedem Edit Mode wieder; „Wie im Edit Mode“ lässt Blizzards Einstellung gelten.")
    s.check("Koordinaten unten auf der Karte", getter("coords"), setter("coords"), apply)
    s.more(true)
    s.row("Zoomstufe", UI.Stepper(f, getter("mapZoom"), setter("mapZoom"), 0, 5, 1,
        function(v) return v == 0 and L("Weit") or ("%s %d"):format(L("Zoom"), v) end, function()
            if Minimap and Minimap.SetZoom then Minimap:SetZoom(cfg().mapZoom or 0) end
        end))
    s.needs(getter("coords"), "Koordinaten unten auf der Karte")
    offsetRows(s, f, "coords", "Koordinaten")
    s.needs(nil)
    s.row("Nordmarke", UI.Choice(f, { { "off", "Aus" }, { "turn", "Beim Drehen" }, { "always", "Immer" } }, function()
        if cfg().north == false then return "off" end
        return cfg().northAlways and "always" or "turn"
    end, function(v) cfg().north, cfg().northAlways = v ~= "off", v == "always" end, north))
    s.note("Die Nordmarke wandert mit, solange die Karte sich dreht; in Instanzen nennt das Spiel keine Blickrichtung, dann fehlt sie.")
    s.needs(function() return cfg().north ~= false end, "Nordmarke")
    offsetRows(s, f, "north", "Nordmarke", north)
end

local function behaviour(s, f)
    local UI = ns.UI
    local mm = ns:GetModule("Minimap")
    local function situ() if mm.SituationAlpha then mm.SituationAlpha() end end
    local MODES = { { "none", "Normal" }, { "fade", "Abdunkeln" }, { "hide", "Ausblenden" } }
    s.area("behavior", "Verhalten")
    s.section("Verhalten")
    s.row("Im Kampf", UI.Choice(f, MODES, getter("combatMode"), setter("combatMode"), situ))
    s.note("Ausgeblendet nimmt die Karte auch keine Klicks an.")
    -- One choice for all instances; where the three differ, no step fits.
    s.row("In Instanzen", UI.Choice(f, MODES, function()
        local o = cfg()
        return o.pvpMode == o.instanceMode and o.scenarioMode == o.instanceMode and o.instanceMode or nil
    end, function(v)
        local o = cfg()
        o.instanceMode, o.pvpMode, o.scenarioMode = v, v, v
    end, situ))
    s.note("Instanzen: Dungeons, Raids, Schlachtfelder, Arenen, Szenarien und Tiefen.")
    s.more(true)
    s.row("Mittelklick", UI.Choice(f, { { "micro", "Mikromenü" }, { "ping", "Ping" }, { "tracking", "Verfolgung" }, { "calendar", "Kalender" },
        { "map", "Weltkarte" }, { "none", "Nichts" } }, getter("middleClick"), setter("middleClick"), apply))
    s.also("Klicks auf die Karte")
    s.row("Rechtsklick", UI.Choice(f, { { "tray", "Addon-Tasche" }, { "tracking", "Verfolgung" }, { "micro", "Mikromenü" },
        { "calendar", "Kalender" }, { "map", "Weltkarte" }, { "none", "Nichts" } },
        function() return cfg().rightClick or "tray" end, setter("rightClick"), apply))
    s.needs(function()
        local o = cfg()
        return o.combatMode == "fade" or o.instanceMode == "fade" or o.pvpMode == "fade" or o.scenarioMode == "fade"
    end, "„Abdunkeln“ im Kampf oder in Instanzen")
    s.row("Deckkraft, wenn abgedunkelt", UI.Stepper(f, getter("combatAlpha"), setter("combatAlpha"), 0.1, 0.9, 0.05, pct, situ))
    s.needs(nil)
    s.row("Zeigen", UI.Choice(f, { { "off", "Immer" }, { "all", "Maus darüber: ganze Karte" }, { "bars", "Maus darüber: nur Leisten" } },
        getter("hover"), setter("hover"), situ))
    s.note("Tastenbelegung „Minimap ein/aus“: im Spielmenü unter Optionen, Tastaturbelegung, Addons (BoroUI), oder /boro minimap toggle.")
    s.also("Einblenden")
    s.also("Unter der Maus")
    -- Who pinged.
    s.row("Pings", UI.Choice(f, { { "off", "Aus" }, { "others", "Nur andere" }, { "all", "Alle" } }, function()
        if not cfg().pingName then return "off" end
        return cfg().pingOwn == false and "others" or "all"
    end, function(v)
        cfg().pingName = v ~= "off"
        if v ~= "off" then cfg().pingOwn = v == "all" end
    end, apply))
    s.note("Zeigt kurz unten auf der Karte, wer gepingt hat. In Instanzen kann das Spiel den Namen verbergen; eigene Pings lassen sich nur ausnehmen, wo das Spiel den Pingenden offen nennt.")
end

local function build()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    sizeAndPlace(s, f)
    headBar(s, f)
    buttons(s, f)
    ns.MinimapTrayOptions.Section(s, f)
    fields(s, f)
    zoom(s, f)
    behaviour(s, f)
    ns.FlatHead.Attach(s, f, {
        title = "Minimap",
        switch = { label = "Minimap mit BoroUI-Skin", reload = true,
            get = function() return ns.Config:IsModuleEnabled("Minimap") end,
            set = function(v) ns.Config:SetModuleEnabled("Minimap", v) end, onChange = ns.Settings.RefreshNav,
            hint = "Eckige Karte mit Kopfleiste, Knöpfen und Addon-Tasche. Ein- und Ausschalten wirkt nach /reload." },
        buttons = { { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("Minimap") end,
            "Die Karte mit ihrer Kopfleiste an ihren Platz ziehen" } },
        preview = ns.MinimapPreview.Build,
    })
    return s.finish()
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
