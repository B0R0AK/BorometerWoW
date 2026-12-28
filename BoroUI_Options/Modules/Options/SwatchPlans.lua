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
-- Head and shoulders in a portrait at x.
local function face(x) return { x + 8, 9, 8, 8, C.dim, 1, true }, { x + 5, 19, 14, 7, C.dim } end

local function signs(out)
    for i = 0, 3 do out[#out + 1] = { 6 + i * 19, 14, 8, 8, SIGN } end
    return out
end

-- A meter: head and three rows, or parts of them.
local function meter(out)
    for i = 0, 2 do out[#out + 1] = { 4, 13 + i * 7, 66 - i * 16, 5, C.amber } end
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
        round = bars(27, { { 0, 4, 28, 28, C.deep, 1, true }, { 2, 6, 24, 24, GROUND, 1, true }, face(2) }),
    },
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
    info = { off = fields(), light = fields(0.45), strong = fields(1) },
}
