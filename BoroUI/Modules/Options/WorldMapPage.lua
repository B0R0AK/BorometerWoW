local _, ns = ...

-- Settings page "Weltkarte": BoroUI's additions on Blizzard's world map. Areas: Auf der Karte,
-- Eigenes (points, waypoints, notes, coordinates), Aussehen.
local P = {}
ns.WorldMapPage = P

P.AREAS = { { "map", "Auf der Karte" }, { "own", "Eigenes" }, { "look", "Aussehen" } }
P.area = "map"

local function cfgGet(key) return function() return ns.Config:Get("worldmap")[key] end end
local function cfgSet(key) return function(v) ns.Config:Get("worldmap")[key] = v end end

-- List of all map notes: "Zeigen" opens the zone, "Löschen" asks with a second click.
local ROW = 26
local function notesList(s, f)
    local UI, N, Theme = ns.UI, ns.MapNotes, ns.Theme
    local C = Theme.color
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, ROW)
    local rows, count = {}, 0
    local empty = Theme:Text(box, nil, C.dimmer, "hint")
    empty:SetPoint("TOPLEFT", 0, -6)
    empty:SetText(ns.L("Noch keine Notizen. „Notiz hier“ an der Karte, /boro note <Text> oder Alt+Klick auf die Karte setzt eine."))
    local function row(i)
        local r = rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, box)
        r:SetSize(s.inner, ROW)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
        r.text = Theme:Text(r, nil, C.inkSoft, "label")
        r.text:SetPoint("LEFT", 0, 0)
        r.text:SetWidth(s.inner - 200)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.delete = UI.Button(r, "Löschen", 110, function()
            if not r.sure then
                r.sure = true
                r.delete.label:SetText(ns.L("Wirklich löschen?"))
                return
            end
            N.Remove(r.entry.mapID, r.entry.note)
        end)
        r.delete:SetPoint("RIGHT", 0, 0)
        r.show = UI.Button(r, "Zeigen", 76, function()
            if ns:GetModule("MapExtras").OpenZone(r.entry.mapID) then ns.PageHead.CloseSettings() end
        end)
        r.show:SetPoint("RIGHT", r.delete, "LEFT", -6, 0)
        rows[i] = r
        return r
    end
    function box:Refresh()
        local all = N.All()
        count = #all
        for i, e in ipairs(all) do
            local r = row(i)
            r.entry, r.sure = e, false
            r.delete.label:SetText(ns.L("Löschen"))
            local kind = e.note.kind and ns.MapPoints and ns.MapPoints.KIND_TEXT[e.note.kind]
            r.text:SetText(("%s · %.1f, %.1f · %s%s"):format(e.name, e.note.x * 100, e.note.y * 100,
                kind and (ns.L(kind) .. ": ") or "", e.note.text))
            r:Show()
        end
        for i = count + 1, #rows do rows[i]:Hide() end
        empty:SetShown(count == 0)
        self:SetHeight(self:DynHeight())
    end
    function box:DynHeight() return math.max(1, count) * ROW end
    box.rows = rows
    P.onNotes = function()
        box:Refresh()
        if f.Relayout then f.Relayout() end
    end
    return box
end
if ns.MapNotes then ns.MapNotes.OnChange(function() if P.onNotes then P.onNotes() end end) end

function P.Build()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "worldmap", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Zusätze auf der Weltkarte",
            get = function() return ns.Config:IsModuleEnabled("MapExtras") end,
            set = function(v) ns.Config:SetModuleEnabled("MapExtras", v) end,
            hint = "Dungeoneingänge und beschriftete Nachbargebiete auf Blizzards Karte. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "open", "Weltkarte öffnen", "Die Zusätze gleich auf der Karte ansehen",
                function()
                    Head.CloseSettings()
                    ns.OpenMap()
                end },
        },
    })
    local function mapx() local m = ns:GetModule("MapExtras") if m and m.Apply then m:Apply() end end

    local UI = ns.UI
    s.area("map", "Auf der Karte")
    s.section("Auf der Karte", "Was BoroUI auf Blizzards Weltkarte zeichnet, aus den Daten des Spiels")
    s.check("Dungeoneingänge zeigen", cfgGet("dungeons"), cfgSet("dungeons"), mapx)
    s.check("Raideingänge zeigen", cfgGet("raids"), cfgSet("raids"), mapx)
    s.check("Angrenzende Gebiete an der Grenze beschriften (Klick öffnet sie)", cfgGet("neighbors"),
        cfgSet("neighbors"), mapx)
    s.check("Flugpunkte, Schiffe, Zeppeline und Portale zeigen", cfgGet("travel"), cfgSet("travel"), mapx)
    s.check("Geistheiler zeigen", cfgGet("spirits"), cfgSet("spirits"), mapx)
    s.needs(function()
        local o = ns.Config:Get("worldmap")
        return o.dungeons or o.raids or o.points
    end)
    s.check("Namen unter den Dungeoneingängen zeigen", cfgGet("entranceNames"), cfgSet("entranceNames"), mapx)
    s.note("Eingänge kennt das Spiel aus seinem Dungeonführer. Für Übergänge kennt es keine Wege: das Schild sitzt in "
        .. "der Mitte der gemeinsamen Grenze und zeigt die Richtung.")
    s.note("Eingänge, Gebietsdurchgänge, Flugpunkte, Reiseverbindungen und Geistheiler der alten Welt bringt BoroUI "
        .. "selbst mit, mit eigenen Symbolen. Klick auf einen Durchgang, ein Schiff oder ein Portal öffnet das Ziel "
        .. "auf der Karte. Flugpunkte und Verbindungen der anderen Fraktion bleiben weg.")

    -- Who else draws the same things.
    s.section("Andere Quellen", "Wenn Blizzard oder Leatrix Maps dasselbe auf der Karte zeigen")
    s.check("Blizzards eigene Eingangssymbole (Einstellung des Spiels)",
        function() return GetCVar("showDungeonEntrancesOnMap") == "1" end,
        function(v) ns.Combat:Defer(SetCVar, "showDungeonEntrancesOnMap", v and "1" or "0") mapx() end)
    s.note("Zeigt Blizzard die eigenen Symbole, tritt BoroUI zurück; die Schalter für Dungeons und Raids gelten nur "
        .. "für BoroUIs Symbole.")
    s.check("Auch zeigen, wenn Leatrix Maps dasselbe zeigt", cfgGet("withLeatrix"), cfgSet("withLeatrix"), mapx)
    local leaNote = s.note("")
    function leaNote:Refresh()
        local R = ns.MapLeatrix
        if not R.Which() then
            self:SetText(ns.L("Leatrix Maps ist nicht geladen; BoroUI zeichnet alles selbst."))
            return
        end
        local function word(kind) return R.Shows(kind) and ns.L("Leatrix") or ns.L("BoroUI") end
        self:SetText(ns.L("Leatrix ist geladen. Dungeons: %s, Raids: %s, Gebietsübergänge: %s"):format(word("dungeon"),
            word("raid"), word("crossing")))
    end
    s.watch(leaNote)

    -- Eigenes.
    s.area("own", "Eigenes")
    -- Own notes, kept for the account.
    s.section("Notizen und eigene Punkte", "Eigene Markierungen auf der Karte, für alle Charaktere")
    s.check("Eigene Notizen auf der Karte zeigen", cfgGet("notes"), cfgSet("notes"), mapx)
    s.needs(cfgGet("notes"))
    s.check("Alt+Klick auf die Karte setzt eine Notiz", cfgGet("noteAltClick"), cfgSet("noteAltClick"), mapx)
    s.note("Setzen: Knopf „Notiz hier“ unten an der Karte oder /boro note <Text> (an deinem Standort), Alt+Klick "
        .. "(an der Maus). Ein Klick auf eine Notiz öffnet ihr Menü: Wegpunkt hierher, Umbenennen, Löschen. "
        .. "Notizen gelten für das ganze Konto, nicht je Profil.")
    s.needs(nil)
    s.sub("Eigene Punkte")
    s.check("Eigene Punkte auf der Karte zeigen", cfgGet("points"), cfgSet("points"), mapx)
    s.note("/boro note dungeon <Name>, /boro note raid <Name> oder /boro note pass <Gebiet> setzt einen Punkt dort, "
        .. "wo du stehst. Ein Übergang führt in das Gebiet seines Namens: Klick öffnet es auf der Karte, Rechtsklick "
        .. "das Menü. /boro note export schreibt alle Notizen und Punkte als Textzeilen in den Chat (/boro copy macht "
        .. "sie markierbar). Die Punkte stehen in der Liste darunter.")
    P.notes = notesList(s, f)
    s.custom(P.notes, ROW)

    -- Coordinates.
    s.section("Koordinaten und Wegpunkte", "Wo du stehst und worauf die Maus zeigt, und Blizzards Kartenmarkierung per Befehl")
    s.check("Koordinaten von Spieler und Maus an der Karte zeigen", cfgGet("coords"), cfgSet("coords"), mapx)
    s.needs(cfgGet("coords"))
    s.row("Nachkommastellen", UI.Choice(f, { { 0, "0" }, { 1, "1" }, { 2, "2" } }, cfgGet("coordDecimals"),
        cfgSet("coordDecimals"), mapx))
    s.needs(nil)
    s.check("Blizzards eigene Koordinaten an der Karte zeigen (Einstellung des Spiels)",
        function() return GetCVar("worldMapShowPlayerCoords") == "1" end,
        function(v)
            ns.Combat:Defer(SetCVar, "worldMapShowPlayerCoords", v and "1" or "0")
            ns.Combat:Defer(SetCVar, "worldMapShowCursorCoords", v and "1" or "0")
        end)
    s.note("In Instanzen und auf Karten, auf denen du nicht stehst, zeigt die Zeile für den Spieler einen Strich. "
        .. "Blizzards eigene Anzeige kennt höchstens eine Nachkommastelle; beide zugleich zeigen dasselbe doppelt.")
    -- Waypoints by command.
    s.sub("Wegpunkte")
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

    -- Aussehen.
    s.area("look", "Aussehen")
    s.section("Aussehen der Schilder und Symbole", "Gilt für BoroUIs Schilder der Nachbargebiete und die Eingangssymbole")
    s.row("Schilder der Nachbargebiete", UI.Choice(f, { { "plate", "Dunkle Platte" }, { "text", "Nur Schrift" } },
        cfgGet("signStyle"), cfgSet("signStyle"), mapx))
    s.row("Größe der Schilder", UI.Stepper(f,
        function() return math.floor((ns.Config:Get("worldmap").pinScale or 1) * 100 + 0.5) end,
        function(v) ns.Config:Get("worldmap").pinScale = v / 100 end, 70, 160, 10,
        function(v) return ns.Theme.Pct(v / 100) end, mapx))
    s.row("Kontur der Schrift auf der Karte", UI.Dropdown(f, 200, function() return ns.Look:OutlineChoices(true) end,
        cfgGet("textEdge"), cfgSet("textEdge"), mapx))

    -- Size of the small map and Blizzard's fade while walking.
    s.section("Größe und Deckkraft", "Die kleine Karte größer oder kleiner; durchsichtig beim Laufen")
    local function window() local w = ns:GetModule("MapExtras").Window if w then w.Apply() end end
    s.row("Größe der kleinen Karte", UI.Stepper(f,
        function() return math.floor((ns.Config:Get("worldmap").smallScale or 1) * 100 + 0.5) end,
        function(v) ns.Config:Get("worldmap").smallScale = v / 100 end, 60, 140, 5,
        function(v) return ns.Theme.Pct(v / 100) end, window))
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
    s.note("Platte, Titelband, Navigationsleiste und Knöpfe an der Karte gehören zum Skin „Weltkarte“, das Questlog "
        .. "daneben zum Skin „Questlog“. Ein- und Ausschalten wirkt nach /reload.")
    s.action("Zu „Fenster und Skins“", 200, "Dort steht der Schalter des Skins „Weltkarte“ und das Aussehen aller Fenster",
        function() ns.Settings:Open("windows") end)

    s.note("Mit Leatrix Maps liest BoroUI dessen Schalter: was Leatrix schon zeigt (Eingänge, Übergänge), zeichnet "
        .. "BoroUI nicht noch einmal. Gelernte Punkte stammen aus dem, was Leatrix Maps auf deinem Rechner anzeigt, "
        .. "und liegen nur in deinen gespeicherten Daten. Mit Leatrix Plus zeichnet BoroUI keine Eingänge und Übergänge.")
    s.note("Das Fenster der Karte verschieben: Seite „Verschieben“, Karte „Blizzard-Fenster ziehen“.")
    return Head.Finish(s, f, P.area)
end
