local _, ns = ...
local L = ns.L

-- Own notes on the world map (Paket 1, 02.12.2026): a small symbol in the look of the map signs
-- with the note's text in its tooltip. Set without a right click: the button "Notiz hier" at the
-- map and /boro note <Text> at the player's place, Alt+click on the map at the pointer.
-- Where they are kept: BorometerDB.mapNotes, for the whole account and not per profile. A note is
-- about the world (a vendor, a cave), not about how the interface looks: every character sees
-- the same map, and switching, copying or resetting a profile must not lose or double them.
--   BorometerDB.mapNotes[mapID] = { { x = 0-1, y = 0-1, text = "…", at = <time> }, … }
-- Additive: a new key beside the profiles, no migration.
-- Own points (02.12.2026, Points.lua) are notes with a kind: kind = "dungeon" | "raid" |
-- "crossing", a crossing with target = the mapID it leads to. They share this list, the menu and
-- the page's list; this file draws only the notes without a kind.
-- How they hang on the map: like the signs (MapExtras.lua), buttons from a pool on BoroUI's
-- overlay, each on its 1 px anchor in BoroUI's mirror frame inside the canvas. No pin, no data
-- provider, no hook, nothing written into the map's tables.
-- Alt+click: the client's event GLOBAL_MOUSE_DOWN (registered only while the map is open) with
-- Alt held and the pointer over the map, its place from Coords.Cursor (BoroUI's own frame). The
-- click still reaches Blizzard's map as an ordinary left click (it has no meaning for Alt).
local M = ns:GetModule("MapExtras")
local Theme = ns.Theme
local C = Theme.color

local N = M.AddPart({})
ns.MapNotes = N

local MAX_TEXT, ICON = 80, 16
local NOTE_ANCHORS = 300   -- anchors of notes start here, after signs (1+) and entrances (100+)
N.MAX_TEXT = MAX_TEXT

local function cfg() return ns.Config:Get("worldmap") end
local function say(text, ...) ns.Debug.Print(L(text):format(...)) end

local function store()
    BorometerDB = BorometerDB or {}
    if type(BorometerDB.mapNotes) ~= "table" then BorometerDB.mapNotes = {} end
    return BorometerDB.mapNotes
end

local listeners = {}
function N.OnChange(fn) listeners[#listeners + 1] = fn end
local function changed()
    N.Refresh()
    if ns.MapPoints then ns.MapPoints.Refresh() end
    for _, fn in ipairs(listeners) do ns.Debug.Guard("MapNotes", fn) end
end

local function clean(text)
    text = strtrim(tostring(text or "")):gsub("[%c|]", " ")
    if text == "" then text = L("Notiz") end
    return text:sub(1, MAX_TEXT)
end

local NONE = {}   -- read only: every caller walks the list, none writes into it
function N.List(mapID) return store()[mapID] or NONE end

N.KINDS = { dungeon = true, raid = true, crossing = true }

-- kind and target only for own points (Points.lua); anything else is a plain note.
function N.Add(mapID, x, y, text, kind, target)
    if type(mapID) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then return end
    if x < 0 or x > 1 or y < 0 or y > 1 then return end
    local db = store()
    db[mapID] = db[mapID] or {}
    local note = { x = x, y = y, text = clean(text), at = time and time() or 0 }
    if N.KINDS[kind] then
        note.kind = kind
        if kind == "crossing" and type(target) == "number" then note.target = target end
    end
    table.insert(db[mapID], note)
    changed()
    return note
end

function N.Rename(note, text)
    if type(note) ~= "table" then return end
    note.text = clean(text)
    if note.kind == "crossing" and ns.MapPoints then ns.MapPoints.Resolve(note) end
    changed()
end

function N.Remove(mapID, note)
    local list = store()[mapID]
    if not list then return false end
    for i, n in ipairs(list) do
        if n == note then
            table.remove(list, i)
            if #list == 0 then store()[mapID] = nil end
            changed()
            return true
        end
    end
    return false
end

-- Every note with its map, by map name and place (the list on the settings page).
function N.All()
    local out = {}
    for mapID, list in pairs(store()) do
        if type(list) == "table" then
            local name = ns.Waypoint and ns.Waypoint.MapName(mapID) or tostring(mapID)
            for _, note in ipairs(list) do out[#out + 1] = { mapID = mapID, name = name, note = note } end
        end
    end
    table.sort(out, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        if a.note.y ~= b.note.y then return a.note.y < b.note.y end
        return a.note.x < b.note.x
    end)
    return out
end

-- A note where the player stands. Returns the note and its map, or nil where the client knows
-- no place (instances).
function N.AddHere(text, onMap, kind, target)
    local mapID = onMap or (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
    local x, y
    if mapID then x, y = M.Coords.Player(mapID) end
    if not x then return end
    return N.Add(mapID, x, y, text, kind, target), mapID
end

function N.Command(text)
    -- /boro note dungeon|raid|pass <Name>, /boro note export: own points (Points.lua).
    if ns.MapPoints and ns.MapPoints.Command(text) then return end
    local note, mapID = N.AddHere(text)
    if not note then
        say("Notiz: hier gibt es keinen Platz auf einer Karte (Instanz?).")
        return
    end
    say("Notiz gesetzt: %s %.1f, %.1f – %s", ns.Waypoint.MapName(mapID), note.x * 100, note.y * 100, note.text)
    return note
end

-- On the map --------------------------------------------------------------------------------------
local function paint(b, hover)
    b.plate:SetRing(hover and C.ctlEdgeHi or C.hairStrong)
    local c = hover and C.inkHi or C.text
    b.dot:SetVertexColor(c[1], c[2], c[3], 1)
end

local pool = ns.Pool:New(function()
    local b = CreateFrame("Button")
    b:SetSize(ICON, ICON)
    b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.82, ring = C.hairStrong,
        keepRing = true })
    b.dot = b:CreateTexture(nil, "OVERLAY")
    b.dot:SetTexture(Theme.bar)
    b.dot:SetSize(6, 6)
    b.dot:SetPoint("CENTER")
    b:SetScript("OnEnter", function(self)
        paint(self, true)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.note and self.note.text or "", C.text[1], C.text[2], C.text[3], 1, true)
        GameTooltip:AddLine(L("Notiz; Klick: Wegpunkt, Umbenennen, Löschen"), C.dim[1], C.dim[2], C.dim[3], true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        paint(self, false)
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function(self)
        if ns.MapNotesUI then ns.MapNotesUI.Menu(self, self.mapID, self.note) end
    end)
    return b
end, function(b)
    b:Hide()
    b.note, b.mapID = nil, nil
end)

local shown = {}   -- note -> its button, while drawn
function N.Button(note) return shown[note] end

local adders = setmetatable({}, { __mode = "k" })   -- overlay -> the button "Notiz hier"
local function adder(o)
    local b = adders[o]
    if b then return b end
    b = ns.UI.Button(o.clip, "Notiz hier", 90, function()
        local _, _, mapID = M.ShownMap()
        local note = mapID and N.AddHere(nil, mapID)
        if not note then
            say("Notiz: du stehst nicht auf dieser Karte. Alt+Klick setzt eine Notiz an der Maus.")
            return
        end
        if ns.MapNotesUI then ns.MapNotesUI.Prompt(N.Button(note), note) end
    end)
    b:SetHeight(20)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Notiz hier"), C.text[1], C.text[2], C.text[3])
        GameTooltip:AddLine(L("Setzt eine Notiz an deinen Standort. Alt+Klick auf die Karte setzt eine an der Maus."),
            C.dim[1], C.dim[2], C.dim[3], true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    adders[o] = b
    return b
end
N.Adder = function(canvas)   -- tests
    local o = M.Layer(canvas)
    return o and adders[o]
end

-- Alt+click on the map: only while the map is open.
local listening = false
local function onMouseDown(_, _, button)
    if ns.MapNotesUI then ns.MapNotesUI.ClickedElsewhere() end
    if button ~= "LeftButton" or not IsAltKeyDown() then return end
    local o = cfg()
    if not (o.notes and o.noteAltClick) then return end
    local map, _, mapID = M.ShownMap()
    if not map then return end
    -- Only a click on the map itself: not on a pin, a button or one of BoroUI's own symbols.
    if type(GetMouseFoci) == "function" then
        local focus = GetMouseFoci()
        focus = type(focus) == "table" and focus[1]
        if focus and focus ~= map.ScrollContainer then return end
    end
    local x, y = M.Coords.Cursor()
    if not x then return end
    local note = N.Add(mapID, x, y)
    if note and ns.MapNotesUI then ns.MapNotesUI.Prompt(N.Button(note), note) end
end
local function listen(on)
    if on == listening then return end
    listening = on
    if on then
        ns.Events:Register("GLOBAL_MOUSE_DOWN", N, onMouseDown)
    else
        ns.Events:Unregister("GLOBAL_MOUSE_DOWN", N)
    end
end
N.Listening = function() return listening end   -- tests

function N.Refresh()
    pool:ReleaseAll()
    wipe(shown)
    local map, canvas, mapID, w, h = M.ShownMap()
    local on = map ~= nil and cfg().notes
    listen(on and true or false)
    local o = map and (on and M.LayerFor(map, canvas) or M.Layer(canvas))
    if o and adders[o] and not on then adders[o]:Hide() end
    if not on then
        if ns.MapNotesUI then ns.MapNotesUI.Close() end
        return
    end
    local level = canvas:GetFrameLevel() + 2002
    local i = 0
    for _, note in ipairs(N.List(mapID)) do
        if not note.kind then
            i = i + 1
            local b = pool:Acquire()
            b:SetParent(o.clip)
            b.note, b.mapID = note, mapID
            paint(b, false)
            M.Place(b, o, NOTE_ANCHORS + i, note.x, note.y, w, h, level)
            shown[note] = b
        end
    end
    -- The button beside the coordinate line, or alone at the lower edge.
    local add = adder(o)
    local bar = M.Coords.Bar(canvas)
    add:ClearAllPoints()
    if bar and bar:IsShown() then
        add:SetPoint("LEFT", bar, "RIGHT", 6, 0)
    else
        add:SetPoint("BOTTOM", o.clip, "BOTTOM", 0, 6)
    end
    add:SetFrameLevel(canvas:GetFrameLevel() + 2100)
    add:Show()
end

function N.Enable()
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("WorldMapOnHide", function()
            listen(false)
            if ns.MapNotesUI then ns.MapNotesUI.Close() end
        end, N)
    end
end
