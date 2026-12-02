local _, ns = ...

-- The page "Weltkarte" (key "worldmap"; redesign 02.12.2026 like the pages of "Boroframes", wish:
-- "dass jeder Button klar ist, was er macht"): BoroUI's additions on Blizzard's world map
-- (Modules/WorldMap/MapExtras.lua) and how they look. The look of the window itself (card,
-- navigation, quest log) is the skin "Weltkarte"; the page leads to its switch.
local P = {}
ns.WorldMapPage = P

local function cfgGet(key) return function() return ns.Config:Get("worldmap")[key] end end
local function cfgSet(key) return function(v) ns.Config:Get("worldmap")[key] = v end end

function P.Build()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "worldmap",
        switch = { label = "Zusätze auf der Weltkarte",
            get = function() return ns.Config:IsModuleEnabled("MapExtras") end,
            set = function(v) ns.Config:SetModuleEnabled("MapExtras", v) end,
            hint = "Dungeoneingänge und beschriftete Nachbargebiete auf Blizzards Karte. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "open", "Weltkarte öffnen", "Die Zusätze gleich auf der Karte ansehen",
                function()
                    Head.CloseSettings()
                    if ToggleWorldMap then ToggleWorldMap() end
                end },
        },
    })
    local function mapx() local m = ns:GetModule("MapExtras") if m and m.Apply then m:Apply() end end

    local UI = ns.UI
    s.section("Auf der Karte", "Was BoroUI auf Blizzards Weltkarte zeichnet")
    s.check("Dungeoneingänge zeigen (Blizzards Kartensymbole)", cfgGet("dungeons"), cfgSet("dungeons"), mapx)
    s.check("Angrenzende Gebiete an der Grenze beschriften (Klick öffnet sie)", cfgGet("neighbors"),
        cfgSet("neighbors"), mapx)
    s.check("Namen unter den Dungeoneingängen zeigen", cfgGet("entranceNames"), cfgSet("entranceNames"), mapx)

    -- Paket 1 (02.12.2026): coordinates (Modules/WorldMap/Coords.lua).
    s.section("Koordinaten", "Wo du stehst und worauf die Maus zeigt, als leise Zeile unten an der Karte")
    s.check("Koordinaten von Spieler und Maus an der Karte zeigen", cfgGet("coords"), cfgSet("coords"), mapx)
    s.row("Nachkommastellen", UI.Choice(f, { { 0, "0" }, { 1, "1" }, { 2, "2" } }, cfgGet("coordDecimals"),
        cfgSet("coordDecimals"), mapx))
    s.check("Blizzards eigene Koordinaten an der Karte zeigen (Einstellung des Spiels)",
        function() return GetCVar("worldMapShowPlayerCoords") == "1" end,
        function(v)
            ns.Combat:Defer(SetCVar, "worldMapShowPlayerCoords", v and "1" or "0")
            ns.Combat:Defer(SetCVar, "worldMapShowCursorCoords", v and "1" or "0")
        end)
    s.note("In Instanzen und auf Karten, auf denen du nicht stehst, zeigt die Zeile für den Spieler einen Strich. "
        .. "Blizzards eigene Anzeige kennt höchstens eine Nachkommastelle; beide zugleich zeigen dasselbe doppelt.")

    -- Waypoints by command (Modules/WorldMap/Waypoint.lua).
    s.section("Wegpunkte", "Blizzards Kartenmarkierung per Befehl setzen")
    s.note("/boro way 45.2 61.8 setzt die Markierung im Gebiet, in dem du stehst. /boro way Elwynn 45 61 oder "
        .. "/boro way 1429 45 61 nimmt ein Gebiet nach Name oder Karten-ID. /boro way clear entfernt sie.")
    s.check("Kurzer Befehl /way (nur solange kein anderes Addon ihn hat)", cfgGet("wayShort"), cfgSet("wayShort"), mapx)
    local wayNote = s.note("")
    function wayNote:Refresh()
        local state = ns.Waypoint and ns.Waypoint.ShortState() or "off"
        self:SetText(ns.L(state == "on" and "/way gehört gerade BoroUI."
            or state == "taken" and "/way gehört einem anderen Addon; BoroUI lässt ihn dort. /boro way geht immer."
            or "/way ist aus; Ausschalten wirkt ganz erst nach /reload."))
    end
    s.watch(wayNote)

    s.section("Aussehen der Schilder und Symbole", "Gilt für BoroUIs Schilder der Nachbargebiete und die Eingangssymbole")
    s.row("Schilder der Nachbargebiete", UI.Choice(f, { { "plate", "Dunkle Platte" }, { "text", "Nur Schrift" } },
        cfgGet("signStyle"), cfgSet("signStyle"), mapx))
    s.row("Größe von Schildern und Symbolen", UI.Stepper(f,
        function() return math.floor((ns.Config:Get("worldmap").pinScale or 1) * 100 + 0.5) end,
        function(v) ns.Config:Get("worldmap").pinScale = v / 100 end, 70, 160, 10,
        function(v) return ("%d %%"):format(v) end, mapx))
    s.row("Kontur der Schrift auf der Karte", UI.Dropdown(f, 200, function() return ns.Look:OutlineChoices(true) end,
        cfgGet("textEdge"), cfgSet("textEdge"), mapx))

    -- Size of the small map and Blizzard's fade while walking (Modules/WorldMap/MapWindow.lua).
    s.section("Größe und Durchsicht", "Die kleine Karte größer oder kleiner; durchsichtig beim Laufen")
    local function window() local w = ns:GetModule("MapExtras").Window if w then w.Apply() end end
    s.row("Größe der kleinen Karte", UI.Stepper(f,
        function() return math.floor((ns.Config:Get("worldmap").smallScale or 1) * 100 + 0.5) end,
        function(v) ns.Config:Get("worldmap").smallScale = v / 100 end, 60, 140, 5,
        function(v) return ("%d %%"):format(v) end, window))
    s.action("Größe zurücksetzen", 200, "Die kleine Karte wieder in Blizzards Größe (100 %)", function()
        local w = ns:GetModule("MapExtras").Window
        if w then w.Reset() end
        s.refresh()
    end)
    s.check("Karte beim Laufen durchsichtig (Einstellung des Spiels)",
        function() return GetCVar("mapFade") == "1" end,
        function(v) ns.Combat:Defer(SetCVar, "mapFade", v and "1" or "0") end)
    s.note("Die Größe gilt für die kleine Karte; die große füllt immer den Bildschirm. Sie wird außerhalb des Kampfes "
        .. "gesetzt, der Platz stimmt nach dem nächsten Öffnen. Eine feste Deckkraft bietet BoroUI nicht an: beim Laufen "
        .. "setzt Blizzard die Deckkraft der Karte in jedem Bild selbst (halb durchsichtig, solange die Maus nicht "
        .. "auf der Karte ist). Mit Leatrix Maps bleibt die Größe dessen Sache.")

    s.section("Fenster der Karte")
    s.note("Platte, Titelband, Navigationsleiste, Knöpfe an der Karte und das Questlog daneben gehören zum Skin "
        .. "„Weltkarte“. Ein- und Ausschalten wirkt nach /reload.")
    s.action("Zu „Fenster und Skins“", 200, "Dort steht der Schalter des Skins „Weltkarte“ und das Aussehen aller Fenster",
        function() ns.Settings:Open("windows") end)

    s.section("Gut zu wissen")
    s.note("Mit Leatrix Maps oder Leatrix Plus zeichnet BoroUI beides nicht selbst: Leatrix zeigt Eingänge und "
        .. "Übergänge genauer. Blizzards eigene Eingangssymbole schaltest du auf der Weltkarte im Filtermenü oben rechts.")
    s.note("Das Fenster der Karte verschieben: Seite „Werkzeuge“, Karte „Blizzard-Fenster ziehen“.")
    return Head.Finish(s, f, nil)
end
