local ns = BoroUI_NS

-- Settings page "Weltkarte", a flat page: BoroUI's additions on Blizzard's world map.
local P = {}
ns.WorldMapPage = P

local function cfg() return ns.Config:Get("worldmap") end
local function cfgGet(key) return function() return cfg()[key] end end
local function cfgSet(key) return function(v) cfg()[key] = v end end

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
            if ns:GetModule("MapExtras").OpenZone(r.entry.mapID) then ns.FlatHead.CloseSettings() end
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

local function mapx() local m = ns:GetModule("MapExtras") if m and m.Apply then m:Apply() end end

-- A tooltip that says how things are right now; it stands behind the fixed text.
local function state(s, cell, text)
    local fixed = cell.help
    s.watch({ Refresh = function() cell.help = fixed .. "\n" .. text() end })
end

local function look(s, f)
    local function window() return ns:GetModule("MapExtras").Window end
    s.area("look", "Aussehen")
    s.section("Größe und Platz")
    s.row("Größe der kleinen Karte", ns.UI.Stepper(f,
        function() return math.floor((cfg().smallScale or 1) * 100 + 0.5) end,
        function(v) cfg().smallScale = v / 100 end, 60, 140, 5,
        function(v) return ns.Theme.Pct(v / 100) end, function() if window() then window().Apply() end end))
    s.note("Gilt für die kleine Karte; die große füllt immer den Bildschirm. Sie wird außerhalb des Kampfes "
        .. "gesetzt, der Platz stimmt nach dem nächsten Öffnen. Mit Leatrix Maps bleibt die Größe dessen Sache.")
    s.also("Größe und Deckkraft")
    s.action("Zu „Blizzards Fenster“", 200, "Dort steht der Schalter des Skins „Weltkarte“ und das Aussehen aller Fenster",
        function() ns.Settings:Open("windows") end)
    s.note("Platte, Titelband, Navigationsleiste und Knöpfe an der Karte gehören zum Skin „Weltkarte“, das Questlog "
        .. "daneben zum Skin „Questlog“. Das Fenster verschieben: Seite „Allgemein“, „Fenster ziehen“.")
    s.also("Fenster der Karte")
    s.more(true)
    s.action("Größe zurücksetzen", 200, "Die kleine Karte wieder in Blizzards Größe (100 %)", function()
        if window() then window().Reset() end
        s.refresh()
    end)
end

local function onMap(s, f)
    local UI = ns.UI
    s.area("map", "Auf der Karte")
    s.section("Auf der Karte", "Was BoroUI auf Blizzards Weltkarte zeichnet, aus den Daten des Spiels")
    s.row("Eingänge", UI.Choice(f, { { "none", "Aus" }, { "dungeons", "Dungeons" }, { "both", "Dungeons und Raids" } }, function()
        local o = cfg()
        if o.raids then return o.dungeons and "both" or nil end  -- raids alone: no step fits
        return o.dungeons and "dungeons" or "none"
    end, function(v)
        local o = cfg()
        o.dungeons, o.raids = v ~= "none", v == "both"
    end, mapx))
    s.note("Eingänge kennt das Spiel aus seinem Dungeonführer.")
    s.check("Nachbargebiete beschriften", cfgGet("neighbors"), cfgSet("neighbors"), mapx)
    s.also("Angrenzende Gebiete an der Grenze beschriften (Klick öffnet sie)")
    s.note("Klick öffnet das Gebiet. Das Schild sitzt in der Mitte der gemeinsamen Grenze und zeigt die Richtung; Wege kennt das Spiel nicht.")
    s.check("Flugpunkte und Reisewege", cfgGet("travel"), cfgSet("travel"), mapx)
    s.also("Flugpunkte, Schiffe, Zeppeline und Portale zeigen")
    s.note("Flugpunkte, Schiffe, Zeppeline und Portale. Ein Klick auf ein Schiff oder Portal öffnet das Ziel; was der "
        .. "anderen Fraktion gehört, bleibt weg.")
    s.check("Geistheiler zeigen", cfgGet("spirits"), cfgSet("spirits"), mapx)
    s.more(true)
    s.needs(function() return cfg().dungeons or cfg().raids or cfg().points end, "„Eingänge“ oder „Eigene Punkte zeigen“")
    s.check("Namen der Eingänge", cfgGet("entranceNames"), cfgSet("entranceNames"), mapx)
    s.also("Namen unter den Dungeoneingängen zeigen")
    s.needs(cfgGet("neighbors"), "Nachbargebiete beschriften")
    s.row("Schilder der Nachbargebiete", UI.Choice(f, { { "plate", "Dunkle Platte" }, { "text", "Nur Schrift" } },
        cfgGet("signStyle"), cfgSet("signStyle"), mapx))
end

local function own(s, f)
    s.area("own", "Eigenes")
    -- Own notes, kept for the account.
    s.section("Notizen und eigene Punkte", "Eigene Markierungen auf der Karte, für alle Charaktere")
    s.check("Eigene Notizen zeigen", cfgGet("notes"), cfgSet("notes"), mapx)
    s.also("Eigene Notizen auf der Karte zeigen")
    s.note("Setzen: Knopf „Notiz hier“ unten an der Karte oder /boro note <Text> (an deinem Standort), Alt+Klick "
        .. "(an der Maus). Ein Klick auf eine Notiz öffnet ihr Menü: Wegpunkt hierher, Umbenennen, Löschen. "
        .. "Notizen gelten für das ganze Konto, nicht je Profil.")
    s.check("Eigene Punkte zeigen", cfgGet("points"), cfgSet("points"), mapx)
    s.also("Eigene Punkte auf der Karte zeigen")
    s.note("/boro note dungeon <Name>, /boro note raid <Name> oder /boro note pass <Gebiet> setzt einen Punkt dort, "
        .. "wo du stehst. Ein Übergang führt in das Gebiet seines Namens: Klick öffnet es auf der Karte, Rechtsklick "
        .. "das Menü. /boro note export schreibt alle Notizen und Punkte als Textzeilen in den Chat (/boro copy macht "
        .. "sie markierbar). Die Punkte stehen in der Liste darunter.")
    s.more(true)
    s.needs(cfgGet("notes"), "Eigene Notizen zeigen")
    s.check("Alt+Klick setzt eine Notiz", cfgGet("noteAltClick"), cfgSet("noteAltClick"), mapx)
    s.also("Alt+Klick auf die Karte setzt eine Notiz")
    s.needs(nil)
    s.more(false)
    P.notes = notesList(s, f)
    s.custom(P.notes, ROW)

    s.section("Koordinaten und Wegpunkte")
    s.check("Koordinaten zeigen", cfgGet("coords"), cfgSet("coords"), mapx)
    s.also("Koordinaten von Spieler und Maus an der Karte zeigen")
    s.note("Von Spieler und Maus. In Instanzen und auf Karten, auf denen du nicht stehst, zeigt die Zeile für den Spieler einen Strich.")
    state(s, s.check("Kurzer Befehl /way", cfgGet("wayShort"), cfgSet("wayShort"), mapx) and s.note("/boro way 45.2 61.8 setzt "
        .. "die Markierung im Gebiet, in dem du stehst. /boro way Elwynn 45 61 oder /boro way 1429 45 61 nimmt ein Gebiet nach "
        .. "Name oder Karten-ID. /boro way clear entfernt sie."), function()
        local on = ns.Waypoint and ns.Waypoint.ShortState() or "off"
        return ns.L(on == "on" and "/way gehört gerade BoroUI."
            or on == "taken" and "/way gehört einem anderen Addon; BoroUI lässt ihn dort. /boro way geht immer."
            or "/way ist aus; Ausschalten wirkt ganz erst nach /reload.")
    end)
    s.also("Kurzer Befehl /way (nur solange kein anderes Addon ihn hat)")
    s.more(true)
    s.check("Blizzards Koordinaten zeigen", function() return GetCVar("worldMapShowPlayerCoords") == "1" end,
        function(v)
            ns.Combat:Defer(SetCVar, "worldMapShowPlayerCoords", v and "1" or "0")
            ns.Combat:Defer(SetCVar, "worldMapShowCursorCoords", v and "1" or "0")
        end)
    s.also("Blizzards eigene Koordinaten an der Karte zeigen (Einstellung des Spiels)")
    s.note("Einstellung des Spiels. Sie kennt höchstens eine Nachkommastelle; beide zugleich zeigen dasselbe doppelt.")
end

local function behaviour(s)
    s.section("Verhalten")
    s.check("Beim Laufen durchsichtig", function() return GetCVar("mapFade") == "1" end,
        function(v) ns.Combat:Defer(SetCVar, "mapFade", v and "1" or "0") end)
    s.also("Karte beim Laufen durchsichtig (Einstellung des Spiels)")
    s.note("Einstellung des Spiels. Eine feste Deckkraft bietet BoroUI nicht an: beim Laufen setzt Blizzard sie in jedem Bild selbst.")
    -- Who else draws the same things.
    s.more(true)
    s.check("Blizzards Eingangssymbole", function() return GetCVar("showDungeonEntrancesOnMap") == "1" end,
        function(v) ns.Combat:Defer(SetCVar, "showDungeonEntrancesOnMap", v and "1" or "0") mapx() end)
    s.also("Blizzards eigene Eingangssymbole (Einstellung des Spiels)")
    s.note("Einstellung des Spiels. Zeigt Blizzard die eigenen Symbole, zeichnet BoroUI keine.")
    s.also("Andere Quellen")
    state(s, s.check("Auch neben Leatrix Maps", cfgGet("withLeatrix"), cfgSet("withLeatrix"), mapx)
        and s.note("Sonst zeichnet BoroUI nicht noch einmal, was Leatrix schon zeigt (Eingänge, Übergänge). Mit Leatrix Plus "
        .. "zeichnet BoroUI keine Eingänge und Übergänge."), function()
        local R = ns.MapLeatrix
        if not R.Which() then return ns.L("Leatrix Maps ist nicht geladen; BoroUI zeichnet alles selbst.") end
        local function word(kind) return R.Shows(kind) and ns.L("Leatrix") or ns.L("BoroUI") end
        return ns.L("Leatrix ist geladen. Dungeons: %s, Raids: %s, Gebietsübergänge: %s"):format(word("dungeon"),
            word("raid"), word("crossing"))
    end)
    s.also("Auch zeigen, wenn Leatrix Maps dasselbe zeigt")
end

function P.Build()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    look(s, f)
    onMap(s, f)
    own(s, f)
    behaviour(s)
    ns.FlatHead.Attach(s, f, {
        title = "Weltkarte",
        preview = ns.WorldMapPreview.Build,
        switch = { label = "Zusätze auf der Weltkarte", reload = true,
            get = function() return ns.Config:IsModuleEnabled("MapExtras") end,
            set = function(v) ns.Config:SetModuleEnabled("MapExtras", v) end, onChange = ns.Settings.RefreshNav,
            hint = "Dungeoneingänge und beschriftete Nachbargebiete auf Blizzards Karte. Ein- und Ausschalten wirkt nach /reload." },
        buttons = { { "open", "Im Spiel zeigen", 110, function()
            ns.FlatHead.CloseSettings()
            ns.OpenMap()
        end, "Öffnet die Weltkarte" } },
    })
    return s.finish()
end
