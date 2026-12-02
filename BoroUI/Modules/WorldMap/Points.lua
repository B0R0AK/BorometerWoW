local _, ns = ...
local L = ns.L

-- Own points (wish 02.12.2026: dungeon and raid entrances and zone crossings like Leatrix Maps,
-- but BoroUI's own and without anyone else's data). Where the game itself knows an entrance
-- (C_EncounterJournal.GetDungeonEntrancesForMap) MapExtras.lua draws it; where it knows a
-- neighbour zone (the zone shapes, MapData.lua) a sign marks the middle of the border. What the
-- game does not know (the exact place of a path, a cave, an entrance Forever's data lacks) the
-- player collects himself, where he stands:
--   /boro note dungeon <Name>   /boro note raid <Name>   /boro note pass <Gebiet>
--   /boro note export           every note and point as text lines (then /boro copy)
-- A point is a note with a kind (Notes.lua: same list in BorometerDB.mapNotes for the account,
-- same menu: waypoint, rename, delete). A crossing leads to the zone of its name, found through
-- the client's map list (Waypoint.FindMap); a left click opens that zone like the signs do
-- (C_Map.OpenWorldMap, not in combat), the right click opens the menu.
-- On the map: buttons from a pool on BoroUI's overlay, each on its 1 px anchor in BoroUI's mirror
-- frame inside the canvas (MapExtras.lua). No pin, no data provider, no hook.
-- Switches: the kind's switch on the page (dungeons, raids, neighbours) and "points"; Leatrix
-- does not hide them, they are the player's own.
local M = ns:GetModule("MapExtras")
local Theme = ns.Theme
local C = Theme.color

local P = M.AddPart({})
ns.MapPoints = P

local POINT_ANCHORS = 600   -- after signs (1+), entrances (100+) and notes (300+)
local MARK, SIGN_H = 22, 18
local ALIASES = { dungeon = "dungeon", raid = "raid", pass = "crossing", crossing = "crossing", ["übergang"] = "crossing" }
P.ALIASES = ALIASES

local function cfg() return ns.Config:Get("worldmap") end
local function say(text, ...) ns.Debug.Print(L(text):format(...)) end

local KIND_TEXT = { dungeon = "Dungeoneingang", raid = "Raideingang", crossing = "Gebietsübergang" }
P.KIND_TEXT = KIND_TEXT

-- The zone a crossing leads to, by its name; nil when no map of that name is known.
function P.Resolve(note)
    if type(note) ~= "table" or note.kind ~= "crossing" then return end
    local id = ns.Waypoint and ns.Waypoint.FindMap(note.text)
    note.target = type(id) == "number" and id or nil
    return note.target
end

local function wanted(kind)
    local o = cfg()
    if not o.points then return false end
    if kind == "raid" then return o.raids end
    if kind == "crossing" then return o.neighbors end
    return o.dungeons
end
P.Wanted = wanted

function P.Count(mapID)
    local n = 0
    for _, note in ipairs(ns.MapNotes.List(mapID)) do if note.kind then n = n + 1 end end
    return n
end

-- Export: one line per note, "mapID;x;y;kind;text" with x and y in percent of the map.
function P.Lines()
    local out = {}
    for _, e in ipairs(ns.MapNotes.All()) do
        local n = e.note
        out[#out + 1] = ("%d;%.2f;%.2f;%s;%s"):format(e.mapID, n.x * 100, n.y * 100, n.kind or "note", n.text or "")
    end
    return out
end

-- Handles "/boro note dungeon|raid|pass … | export". false: not a command of this file.
function P.Command(text)
    local word, rest = strtrim(tostring(text or "")):match("^(%S+)%s*(.*)$")
    word = word and word:lower()
    if word == "export" then
        local lines = P.Lines()
        say("Notizen und eigene Punkte: %d Zeilen (Karte;x;y;Art;Text). /boro copy macht sie markierbar.", #lines)
        for _, line in ipairs(lines) do ns.Debug.Print(line) end
        return true
    end
    local kind = word and ALIASES[word]
    if not kind then return false end
    if rest == "" then rest = L(KIND_TEXT[kind]) end
    local target
    if kind == "crossing" and ns.Waypoint then
        local id = ns.Waypoint.FindMap(rest)
        target = type(id) == "number" and id or nil
    end
    local note, mapID = ns.MapNotes.AddHere(rest, nil, kind, target)
    if not note then
        say("Punkt: hier gibt es keinen Platz auf einer Karte (Instanz?).")
        return true
    end
    say("%s gesetzt: %s %.1f, %.1f – %s", L(KIND_TEXT[kind]), ns.Waypoint.MapName(mapID), note.x * 100, note.y * 100,
        note.text)
    if kind == "crossing" and not note.target then
        say("Kein Gebiet namens „%s“ gefunden; der Punkt öffnet beim Klick keine Karte.", note.text)
    end
    return true
end

-- On the map --------------------------------------------------------------------------------------
local function paint(b, hover)
    local crossing = b.note and b.note.kind == "crossing"
    b.plate:SetShown(crossing and cfg().signStyle ~= "text")
    b.plate:SetRing(hover and C.ctlEdgeHi or C.hairStrong)
    local c = hover and C.inkHi or C.inkSoft
    b.text:SetTextColor(c[1], c[2], c[3], 1)
end

local function tooltip(self)
    paint(self, true)
    local n = self.note
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(n and n.text or "", C.text[1], C.text[2], C.text[3], 1, true)
    GameTooltip:AddLine(L("Eigener Punkt: %s"):format(L(KIND_TEXT[n and n.kind] or "Notiz")), C.dim[1], C.dim[2], C.dim[3])
    if n and n.kind == "crossing" and n.target then
        GameTooltip:AddLine(L("Klick öffnet %s; Rechtsklick: Menü"):format(ns.Waypoint.MapName(n.target)),
            C.dim[1], C.dim[2], C.dim[3], true)
    else
        GameTooltip:AddLine(L("Klick: Wegpunkt, Umbenennen, Löschen"), C.dim[1], C.dim[2], C.dim[3], true)
    end
    GameTooltip:Show()
end

local pool = ns.Pool:New(function()
    local b = CreateFrame("Button")
    b:SetSize(MARK, MARK)
    if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.82, ring = C.hairStrong,
        keepRing = true })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.text = Theme:Text(b, nil, C.inkSoft, "labelBold")
    b:SetScript("OnEnter", tooltip)
    b:SetScript("OnLeave", function(self)
        paint(self, false)
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function(self, button)
        local n = self.note
        if button ~= "RightButton" and n and n.kind == "crossing" and n.target then
            if M.OpenZone(n.target) then return end
        end
        if ns.MapNotesUI then ns.MapNotesUI.Menu(self, self.mapID, n) end
    end)
    return b
end, function(b)
    b:Hide()
    b.note, b.mapID = nil, nil
end)

local shown = {}   -- note -> its button, while drawn
function P.Button(note) return shown[note] end

-- A crossing as a sign "› Zone" (like the neighbour signs), an entrance as Blizzard's symbol with
-- its name under it (like the journal's entrances).
local function dress(b, note)
    b.text:ClearAllPoints()
    if note.kind == "crossing" then
        b.icon:Hide()
        b.text:SetPoint("CENTER", 0, 0)
        b.text:SetText("› " .. (note.text or ""))
        M.Ink(b.text, Theme.bodyBold, Theme.fs.sm, cfg().signStyle == "text")
        b:SetSize((b.text:GetStringWidth() or 40) + 14, SIGN_H)
        b.text:Show()
    else
        b.icon:SetAtlas(note.kind == "raid" and "Raid" or "Dungeon")
        b.icon:Show()
        b:SetSize(MARK, MARK)
        b.text:SetPoint("TOP", b, "BOTTOM", 0, -1)
        b.text:SetText(note.text or "")
        M.Ink(b.text, Theme.body, Theme.fs.xs, true)
        b.text:SetShown(cfg().entranceNames and true or false)
    end
    paint(b, false)
end

function P.Refresh()
    pool:ReleaseAll()
    wipe(shown)
    local map, canvas, mapID, w, h = M.ShownMap()
    if not map or not cfg().points then return end
    local o
    local level = canvas:GetFrameLevel() + 2003
    local i = 0
    for _, note in ipairs(ns.MapNotes.List(mapID)) do
        if note.kind and wanted(note.kind) then
            o = o or M.LayerFor(map, canvas)
            i = i + 1
            local b = pool:Acquire()
            b:SetParent(o.clip)
            b.note, b.mapID = note, mapID
            dress(b, note)
            M.Place(b, o, POINT_ANCHORS + i, note.x, note.y, w, h, level)
            shown[note] = b
        end
    end
end
