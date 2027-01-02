local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Weltkarte": a made-up map with invented places; marks, signs, note and the
-- line with the coordinates come from the functions of the real ones (Modules/WorldMap).
local V = {}
ns.WorldMapPreview = V
local M, Theme = ns:GetModule("MapExtras"), ns.Theme
local C = Theme.color
local W, H = 460, 170
-- Key, row as in Places.lua (kind, x, y, name), the setting that shows it.
local MARKS = {
    { "dungeon", { "d", 0.24, 0.30, "Das versunkene Archiv" }, "dungeons" },
    { "raid", { "r", 0.62, 0.24, "Feste der Eisenwacht" }, "raids" },
    { "flight", { "f", 0.42, 0.52 }, "travel" },
    { "boat", { "t", 0.10, 0.66 }, "travel" },
    { "spirit", { "s", 0.53, 0.72 }, "spirits" },
}

local function put(v, f, x, y)
    local k = M.Scale()
    f:SetScale(k)
    f:ClearAllPoints()
    f:SetPoint("CENTER", v.map, "TOPLEFT", x * W / k, -y * H / k)
end

local function draw(v)
    local o = ns.Config:Get("worldmap")
    local Over, parts = ns.HeadPreview.Over, v.parts
    for _, m in ipairs(MARKS) do
        local key, r = m[1], m[2]
        local b = v.marks[key]
        ns.MapPlaces.Dress(b, { r[1], r[2], r[3], r[4] and L(r[4]) })
        put(v, b, r[2], r[3])
        local on = o[m[3]]
        b:SetShown(on)
        Over(parts[key], on and b or nil)
    end
    M.DressSign(v.sign, L("Nebelwald"))
    put(v, v.sign, 0.88, 0.30)
    v.sign:SetShown(o.neighbors)
    Over(parts.sign, o.neighbors and v.sign or nil)
    -- An own crossing looks like a sign and shows with them (Points.lua).
    local point = o.points and o.neighbors
    M.DressSign(v.point, L("Alte Furt"))
    put(v, v.point, 0.78, 0.62)
    v.point:SetShown(point)
    Over(parts.point, point and v.point or nil)
    put(v, v.note, 0.33, 0.78)
    v.note:SetShown(o.notes)
    Over(parts.note, o.notes and v.note or nil)
    v.coords.text:SetText(M.Coords.Text(0.452, 0.618, 0.307, 0.544))
    v.coords:SetWidth((v.coords.text:GetStringWidth() or 150) + 20)
    v.coords:SetShown(o.coords)
    Over(parts.coords, o.coords and v.coords or nil)
    local named = o.entranceNames and v.marks.dungeon:IsShown() and v.marks.dungeon.label or nil
    Over(parts.names, named)
    local reason = not ns.Config:IsModuleEnabled("MapExtras")
        and "BoroUIs Zusätze auf der Weltkarte sind aus. Der Schalter steht oben neben dem Titel." or nil
    local note = ns.MapLeatrix.Which() and "Leatrix ist geladen: Was es selbst zeigt, zeichnet BoroUI im Spiel nicht." or nil
    return W, H, o.smallScale, reason, note
end

function V.Build(head, page)
    local v = ns.HeadPreview.New(head, page, draw, 240)
    v.map = CreateFrame("Frame", nil, v.stage)
    v.map:SetSize(W, H)
    v.map:SetPoint("TOPLEFT")
    Theme:Plate(v.map, { radius = Theme.radius.surface, fill = C.pitch, ring = C.hairStrong })
    -- Two patches of land.
    for _, land in ipairs({ { 0.16, 0.10, 0.52, 0.80 }, { 0.58, 0.16, 0.38, 0.62 } }) do
        local f = CreateFrame("Frame", nil, v.map)
        f:SetFrameLevel(v.map:GetFrameLevel())
        f:SetPoint("TOPLEFT", land[1] * W, -land[2] * H)
        f:SetSize(land[3] * W, land[4] * H)
        Theme:Plate(f, { radius = Theme.radius.popover, grad = Theme.grad.lift2, ring = C.hair })
    end
    v.marks = {}
    for _, m in ipairs(MARKS) do v.marks[m[1]] = ns.MapPlaces.Make(v.map) end
    v.sign = M.MakeSign(v.map)
    v.point = M.MakeSign(v.map)
    v.note = ns.MapNotes.Make(v.map)
    v.coords = M.Coords.Make(v.map)
    v.Part("place", "Größe und Platz"):SetAllPoints(v.stage)
    for _, key in ipairs({ "dungeon", "raid" }) do v.Part(key, "Auf der Karte", "Eingänge", { "Eingänge" }) end
    for _, key in ipairs({ "flight", "boat" }) do v.Part(key, "Auf der Karte", "Reisewege", { "Flugpunkte und Reisewege" }) end
    v.Part("names", "Auf der Karte", "Namen der Eingänge", { "Namen der Eingänge" })
    v.Part("spirit", "Auf der Karte", "Geistheiler", { "Geistheiler zeigen" })
    v.Part("sign", "Auf der Karte", "Nachbargebiet", { "Nachbargebiete beschriften", "Schilder der Nachbargebiete" })
    v.Part("note", "Notizen und eigene Punkte", "Notiz", { "Eigene Notizen zeigen" })
    v.Part("point", "Notizen und eigene Punkte", "Eigener Punkt", { "Eigene Punkte zeigen" })
    v.Part("coords", "Koordinaten und Wegpunkte", "Koordinaten", { "Koordinaten zeigen" })
    return v
end
