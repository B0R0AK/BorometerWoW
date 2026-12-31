local ns = BoroUI_NS

-- Small signs for the sidebar, the cards and the top bar, drawn from plain strokes on a field of 14 by 14.
local G = {}
ns.Signs = G
local Theme = ns.Theme
local RING = "Interface\\AddOns\\BoroUI\\Media\\sign-ring.tga"  -- tools/gen-media.py

-- { x, y, width, height } from the top left: a stroke; "box": only its edge; "ring": a circle that wide.
local SHAPES = {
    size = { { "box", 1, 1, 12, 12 }, { 7, 7, 4, 4 } },
    text = { { 2, 2, 10, 2 }, { 6, 2, 2, 10 } },
    look = { { "ring", 1, 1, 12 }, { 7, 3, 3, 8 } },
    sliders = { { 1, 3, 12, 1 }, { 8, 2, 3, 3 }, { 1, 7, 12, 1 }, { 3, 6, 3, 3 }, { 1, 11, 12, 1 }, { 7, 10, 3, 3 } },
    bar = { { "box", 0, 4, 14, 6 }, { 2, 6, 6, 2 } },
    squares = { { "box", 0, 5, 4, 4 }, { "box", 5, 5, 4, 4 }, { "box", 10, 5, 4, 4 } },
    icon = { { "box", 1, 1, 9, 9 }, { 5, 5, 8, 8 } },
    clock = { { "ring", 1, 1, 12 }, { 6, 4, 1, 4 }, { 6, 7, 4, 1 } },
    window = { { "box", 1, 1, 12, 12 }, { 1, 1, 12, 3 } },
    person = { { "ring", 4, 0, 6 }, { "box", 2, 7, 10, 7 } },
    list = { { 1, 2, 2, 2 }, { 5, 2, 8, 2 }, { 1, 6, 2, 2 }, { 5, 6, 8, 2 }, { 1, 10, 2, 2 }, { 5, 10, 8, 2 } },
    tiles = { { 1, 1, 5, 5 }, { 8, 1, 5, 5 }, { 1, 8, 5, 5 }, { 8, 8, 5, 5 } },
    unit = { { "ring", 0, 3, 8 }, { 9, 4, 5, 3 }, { 9, 8, 5, 2 } },
    group = { { 1, 1, 12, 3 }, { 1, 5, 12, 3 }, { 1, 9, 12, 3 } },
    menu = { { 2, 3, 10, 2 }, { 2, 6, 10, 2 }, { 2, 9, 10, 2 } },
    swing = { { 1, 3, 12, 3 }, { 1, 8, 7, 3 } },
    chart = { { 1, 2, 12, 2 }, { 1, 6, 8, 2 }, { 1, 10, 5, 2 } },
    map = { { "ring", 0, 0, 14 }, { 6, 6, 2, 2 } },
    fields = { { "box", 0, 4, 14, 6 }, { 2, 6, 2, 2 }, { 6, 6, 2, 2 }, { 10, 6, 2, 2 } },
    line = { { "box", 0, 5, 14, 4 }, { 1, 6, 9, 2 } },
    tip = { { "box", 1, 1, 12, 9 }, { 3, 3, 8, 1 }, { 3, 6, 5, 1 } },
    bubble = { { "box", 1, 1, 12, 9 }, { 3, 10, 2, 3 } },
    atlas = { { "box", 1, 2, 12, 10 }, { 5, 2, 1, 10 }, { 9, 2, 1, 10 } },
    coin = { { "ring", 1, 1, 12 }, { 6, 4, 2, 6 } },
    -- The top bar: back and again (an arrow whose tail bends round), pick, a strip at the edge, the whole window.
    undo = { { 1, 4, 1, 2 }, { 2, 3, 1, 4 }, { 3, 2, 1, 6 }, { 4, 1, 1, 8 }, { 5, 4, 8, 2 }, { 11, 6, 2, 5 }, { 6, 11, 7, 2 } },
    redo = { { 12, 4, 1, 2 }, { 11, 3, 1, 4 }, { 10, 2, 1, 6 }, { 9, 1, 1, 8 }, { 1, 4, 8, 2 }, { 1, 6, 2, 5 }, { 1, 11, 7, 2 } },
    pick = { { "ring", 2, 2, 10 }, { 6, 0, 2, 4 }, { 6, 10, 2, 4 }, { 0, 6, 4, 2 }, { 10, 6, 4, 2 } },
    strip = { { "box", 0, 1, 14, 12 }, { 9, 3, 3, 8 } },
    whole = { { "box", 0, 1, 14, 12 }, { 2, 3, 10, 8 } },
    plain = { { "box", 2, 2, 10, 10 }, { 5, 6, 4, 2 } },
}

-- Page -> sign.
G.PAGES = {
    overview = "tiles", profiles = "person", look = "look", ownframes = "unit", groupframes = "group", castbars = "bar",
    actionbars = "squares", micromenu = "menu", auras = "icon", cooldowns = "clock", swing = "swing", meter = "chart",
    minimap = "map", questtracker = "list", hud = "fields", nameplates = "bar", xpbar = "line", tooltips = "tip", chat = "bubble",
    unitframes = "unit", windows = "window", character = "person", worldmap = "atlas", comfort = "coin", general = "sliders",
}

-- Words in a section's German name -> its sign; the first that fits.
local WORDS = {
    { "size", "Größe", "Platz", "Skalierung", "Raidstufe" }, { "text", "Text", "Schrift", "Sprache" },
    { "sliders", "Verhalten", "modus", "Filter" }, { "clock", "zeit", "Uhr", "Ticks" },
    { "look", "Aussehen", "Farb", "Färb", "Thema", "Hintergrund", "Flächen", "Rand", "Darstellung", "Verzierung" },
    { "person", "Porträt", "Profil", "Einheiten" }, { "bar", "Leben", "Kraft", "leiste", "Balken" },
    { "icon", "Auren", "Buff", "Symbol", "Knöpfe", "Gegenst" }, { "window", "Fenster", "Blizzard" }, { "map", "Karte", "Zoom" },
    { "list", "Aufbau", "Inhalt", "Quest", "Felder", "Infofelder", "Reihenfolge", "Befehle", "Geändert" },
}
function G.OfSection(name)
    for _, set in ipairs(WORDS) do
        for i = 2, #set do if name:find(set[i], 1, true) then return set[1] end end
    end
    return "plain"
end

-- A frame of 14 by 14 with the sign; SetInk(color) paints it.
function G.New(parent, key)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(14, 14)
    f.sign = key
    local parts = {}
    local function piece(file, x, y, w, h)
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetTexture(file)
        t:SetSize(w, h)
        t:SetPoint("TOPLEFT", x, -y)
        parts[#parts + 1] = t
    end
    for _, s in ipairs(SHAPES[key]) do
        local kind, x, y, w, h = s[1], s[2], s[3], s[4], s[5]
        if kind == "ring" then piece(RING, x, y, w, w)
        elseif kind == "box" then
            piece(Theme.bar, x, y, w, 1)
            piece(Theme.bar, x, y + h - 1, w, 1)
            piece(Theme.bar, x, y + 1, 1, h - 2)
            piece(Theme.bar, x + w - 1, y + 1, 1, h - 2)
        else piece(Theme.bar, s[1], s[2], s[3], s[4]) end
    end
    function f:SetInk(c) for _, t in ipairs(parts) do t:SetVertexColor(c[1], c[2], c[3], 1) end end
    return f
end
