local ns = BoroUI_NS

-- The small drawings of the designs in SwatchPick.lua: boxes { x, y, w, h, ink, alpha, round } in a
-- field of 76 x 36, x to the right and y down.
local C = ns.Theme.color
local LIFE, POWER, WORD, SIGN, GROUND = C.pos, C.power, C.inkHi, C.inkSoft, C.ridge

-- A unit frame: health, power and the name, from x to the right edge.
local function bars(x, out)
    out[#out + 1] = { x, 8, 76 - x, 14, LIFE }
    out[#out + 1] = { x, 23, 76 - x, 5, POWER }
    out[#out + 1] = { x + 4, 14, 22, 3, WORD }
    return out
end
-- "Plakat": a slanted bar, its ends drawn with the pictures that cut the real one.
local cut = ns.OwnFramesModule.Slant.Picture
local function slab(out, x, y, w, h, ink)
    out[#out + 1] = { x, y, h, h, ink, 1, nil, cut(1) }
    out[#out + 1] = { x + h, y, w - h * 2, h, ink }
    out[#out + 1] = { x + w - h, y, h, h, ink, 1, nil, cut(2) }
end
ns.UI.Slab = slab
-- The number: a 6 and a 5 of strokes.
local function digits()
    local out = {}
    for _, s in ipairs({ { 0, 9, 3, 18 }, { 3, 9, 6, 3 }, { 3, 16, 6, 3 }, { 3, 24, 6, 3 }, { 6, 19, 3, 5 },
        { 12, 9, 9, 3 }, { 12, 12, 3, 7 }, { 15, 16, 6, 3 }, { 18, 19, 3, 5 }, { 12, 24, 9, 3 } }) do
        out[#out + 1] = { s[1], s[2], s[3], s[4], WORD }
    end
    return out
end
local function poster()
    local out = digits()
    slab(out, 27, 9, 49, 13, LIFE)
    slab(out, 25, 23, 49, 4, POWER)
    out[#out + 1] = { 35, 14, 18, 3, WORD }
    return out
end
-- "Plakat 2": the number on top, name and class below it, then a thin line.
local function poster2()
    local out = digits()
    for _, b in ipairs(out) do b[2] = b[2] - 8 end
    out[#out + 1] = { 0, 21.5, 20, 3.5, WORD }
    out[#out + 1] = { 0, 27, 13, 1.5, C.dim }
    slab(out, 1, 30, 75, 3.5, LIFE)
    slab(out, 0, 34.2, 75, 1.5, POWER)
    return out
end
-- One tile of the raid, `part` of it filled; slanted: its lower right corner shows only when full.
local function tile(out, x, y, w, h, part, slanted, ink)
    local fill = w * part
    if not slanted then
        out[#out + 1] = { x, y, w, h, GROUND }
        out[#out + 1] = { x, y, fill, h, ink or LIFE }
        return
    end
    local tip, full = h / 3, part >= 1
    out[#out + 1] = { x, y, tip, h, ink or LIFE, 1, nil, cut(1) }
    out[#out + 1] = { x + tip, y, fill - tip * (full and 2 or 1), h, ink or LIFE }
    if full then out[#out + 1] = { x + w - tip, y, tip, h, ink or LIFE, 1, nil, cut(2) } end
end
ns.UI.RaidTile = tile
local function raid(slanted)
    local out = {}
    for i, part in ipairs({ 1, 0.6, 0.8, 1 }) do
        local x, y = (i - 1) % 2 * 39, math.floor((i - 1) / 2) * 19
        tile(out, x, y, 37, 17, part, slanted)
        out[#out + 1] = { slanted and x + 8 or x + 11, y + 4, 15, 3, WORD }
        out[#out + 1] = { slanted and x + 24 or x + 15, y + 11, 7, 3, WORD }
    end
    return out
end
-- Head and shoulders in a portrait at x.
local function face(x) return { x + 8, 9, 8, 8, C.dim, 1, true }, { x + 5, 19, 14, 7, C.dim } end

local function signs(out)
    for i = 0, 3 do out[#out + 1] = { 6 + i * 19, 14, 8, 8, SIGN } end
    return out
end

-- Action buttons: three with a symbol, one empty. slant: cut with the picture of the real ones.
local function slots(slant)
    local file, out = slant and "Interface\\AddOns\\BoroUI\\Media\\slot-slant-64.tga" or nil, {}
    local lean = slant and ns.ActionButtonSkin.LEAN or 0
    local size = 18 - lean * 6  -- the picture is one lean wider than the button
    for i, ink in ipairs({ C.amber, C.info, C.pos, C.pitch }) do
        local x = (i - 1) * (size + 1)
        out[#out + 1] = { x, 9, size * (1 + lean), size, GROUND, 1, nil, file }
        out[#out + 1] = { x + 1 + lean, 10, (size - 2) * (1 + lean), size - 2, ink, 1, nil, file }
    end
    return out
end

-- A meter: head and three rows, or parts of them.
local function meter(out)
    for i = 0, 2 do out[#out + 1] = { 4, 13 + i * 7, 66 - i * 16, 5, C.amber } end
    return out
end

-- The rows of "Plakat": slanted bars, the number beside them.
local function blades()
    local out = {}
    for i = 0, 2 do
        slab(out, 0, 1 + i * 12, 60, 10, GROUND)
        -- The end that moves is straight; only a full bar reaches the slant.
        if i == 0 then slab(out, 0, 1, 60, 10, C.amber)
        else
            out[#out + 1] = { 0, 1 + i * 12, 10, 10, C.amber, 1, nil, cut(1) }
            out[#out + 1] = { 10, 1 + i * 12, 48 - i * 14, 10, C.amber }
        end
        out[#out + 1] = { 6, 4.5 + i * 12, 16, 3, WORD }
        out[#out + 1] = { 64, 3 + i * 12, 12 - i * 2, 6, C.gold }
    end
    return out
end

-- The same as fine lines: name and number above them.
local function fineLines()
    local out = {}
    for i = 0, 2 do
        local y = i * 12
        slab(out, 0, y + 8, 76, 3, GROUND)
        slab(out, 0, y + 8, 76 - i * 18, 3, C.amber)
        out[#out + 1] = { 3, y + 3, 18, 4, WORD }
        out[#out + 1] = { 60 + i * 2, y + 1, 14 - i * 2, 6, C.gold }
    end
    return out
end

-- The experience bar: a box with ticks, or a thin slanted line with the number at its end.
local function xp(line)
    if line then
        local out = { { 0, 11, 6, 6, C.gold }, { 8, 11, 6, 6, C.gold } }
        slab(out, 0, 20, 76, 4, GROUND)
        slab(out, 0, 20, 50, 4, C.amber)
        return out
    end
    local out = { { 0, 12, 76, 12, GROUND }, { 1, 13, 48, 10, C.amber } }
    for i = 1, 5 do out[#out + 1] = { i * 12.7, 13, 0.8, 10, C.pitch } end
    return out
end

local function fields(alpha)
    local out = {}
    for i = 0, 1 do
        local x = i * 39
        if alpha then out[#out + 1] = { x, 9, 37, 18, GROUND, alpha } end
        out[#out + 1] = { x + 5, 15, 11, 6, WORD }
        out[#out + 1] = { x + 19, 16, 12, 4, C.dim }
    end
    return out
end

ns.UI.PLANS = {
    unit = {
        flat = bars(0, {}),
        portrait = bars(26, { { 0, 6, 24, 24, GROUND }, face(0) }),
        poster = poster(),
        poster2 = poster2(),
        round = bars(27, { { 0, 4, 28, 28, C.deep, 1, true }, { 2, 6, 24, 24, GROUND, 1, true }, face(2) }),
    },
    raid = { default = raid(), flat = raid(), poster = raid(true) },
    micro = {
        bar = signs({ { 0, 9, 76, 18, GROUND } }),
        buttons = signs({ { 1, 9, 18, 18, GROUND }, { 20, 9, 18, 18, GROUND }, { 39, 9, 18, 18, GROUND }, { 58, 9, 18, 18, GROUND } }),
        icons = signs({}),
    },
    meter = {
        card = meter({ { 0, 0, 76, 36, GROUND, 0.45 }, { 0, 0, 76, 10, GROUND }, { 4, 4, 20, 3, WORD } }),
        bare = meter({ { 0, 0, 76, 10, GROUND }, { 4, 4, 20, 3, WORD } }),
        flat = meter({ { 4, 4, 20, 3, WORD } }),
    },
    rows = { own = meter({ { 4, 4, 20, 3, WORD } }), blade = blades(), line = fineLines() },
    slots = { square = slots(), slant = slots(true) },
    xp = { bar = xp(), line = xp(true) },
    info = { off = fields(), light = fields(0.45), strong = fields(1) },
}
