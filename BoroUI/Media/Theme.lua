local _, ns = ...

-- Design tokens, taken from Borometer's DESIGN.md and the values in its styles.css.
local Theme = {}
ns.Theme = Theme

local function hex(h, a)
    return {
        tonumber(h:sub(1, 2), 16) / 255,
        tonumber(h:sub(3, 4), 16) / 255,
        tonumber(h:sub(5, 6), 16) / 255,
        a,
    }
end
local function rgba(r, g, b, a) return { r / 255, g / 255, b / 255, a } end

Theme.color = {
    -- surfaces, darkest first
    pitch = hex("0c0804"), comb = hex("17100a"), comb2 = hex("20170c"), raise = hex("2c1f0f"),
    ridge = hex("3d2c16"), ridgeSoft = hex("291d0f"),
    -- ink: text, ink-soft, dim (smoke), dimmer (ash, carries the 11 pt type)
    text = hex("f4ece1"), inkSoft = hex("d9cdbb"), dim = hex("b3a189"), dimmer = hex("a08d74"),
    inkHi = hex("ffffff"), inkOnGold = hex("180d02"),
    -- the glow: lite (active ink), gold (numbers, selection), amber (fills), hot foot, deep bronze
    amber = hex("c8791e"), gold = hex("e0a64a"), lite = hex("efc078"), deep = hex("8a5314"),
    hotFoot = hex("b36d1e"),
    pos = hex("8cc169"), neg = hex("e0644f"), info = hex("6fa8d8"), danger = hex("b4352a"),
    -- cool blues of the unit frames: the edge of an overshield, the power bar preview
    overshield = hex("8cd9ff"), power = hex("4580eb"),
    -- hit kinds
    catNormal = hex("6b5f4f"), catHeavy = hex("cbbca6"), catCritHeavy = hex("d35503"), catShield = hex("6f8f99"),
    -- cool lines: control ring, hairlines (cool grey at low alpha, never brown)
    ctlEdge = rgba(198, 214, 226, 0.45), ctlEdgeHi = rgba(198, 214, 226, 0.72),
    hair = rgba(198, 214, 226, 0.101), hairStrong = rgba(198, 214, 226, 0.158),
    -- washes
    well = rgba(0, 0, 0, 0.34), wellDeep = rgba(0, 0, 0, 0.44),
    tint = rgba(224, 166, 74, 0.12), tintSoft = rgba(224, 166, 74, 0.045), pickWash = rgba(224, 166, 74, 0.18),
    litEdge = rgba(224, 166, 74, 0.26), ember = rgba(200, 121, 30, 0.16),
    thumb = hex("4f3a1c"),
}

-- Nameplates (the small frames over units in the world). Reaction: how a unit stands to the player.
Theme.reaction = { hostile = hex("d6402f"), neutral = hex("ecc644"), friendly = Theme.color.pos,
    player = Theme.color.info, tapped = Theme.color.catNormal }
-- Threat: safe (a tank holds the unit), warn (about to change), danger (the wrong one has it).
-- Both warnings are orange: red would not show on the red bar of a hostile unit.
Theme.threat = { safe = Theme.color.pos, warn = hex("ffc07a"), danger = hex("ff8a00") }
-- Level of a unit against the player's: from "gives nothing" to "far too strong".
Theme.difficulty = { trivial = hex("8a8a8a"), easy = hex("58b85c"), fair = hex("f2d23c"), hard = hex("f08a32"),
    impossible = hex("e8483c") }
-- Small signs on a nameplate: the edge of the level box by kind of unit, quest sign, execute mark,
-- absorb shield, the light under the pointer, the focus sign, the mark "this cast is aimed at you",
-- and the cast bar while the player's interrupt is not ready.
Theme.plateSign = { elite = Theme.color.gold, rare = hex("c3ccd6"), boss = hex("e8483c"), quest = hex("f2d23c"),
    execute = Theme.color.inkHi, shield = Theme.color.overshield, hover = Theme.color.inkHi, focus = hex("c6d6e2"),
    aimed = Theme.threat.danger, kickAway = Theme.color.deep,
    cast = Theme.color.lite }  -- a cast that can be interrupted: lighter than the orange of a threat bar

-- Twelve series colors for abilities (rank 1 is sky blue: gold is never a series color).
Theme.series = {
    hex("6baffa"), hex("8e2dc3"), hex("0094c1"), hex("e60012"), hex("5c5898"), hex("51ac61"),
    hex("b6007f"), hex("8d7af7"), hex("447700"), hex("e052ac"), hex("3c4dff"), hex("ac5f66"),
}
Theme.seriesRest = hex("bcb6b1")

-- Power bars by power type, in quieter tones than Blizzard's; other types keep Blizzard's colour.
Theme.power = {
    MANA = { 0.27, 0.50, 0.92 }, RAGE = { 0.80, 0.27, 0.22 }, ENERGY = { 0.90, 0.78, 0.35 },
    FOCUS = { 0.85, 0.52, 0.25 }, RUNIC_POWER = { 0.30, 0.72, 0.88 },
}

-- Vertical gradients as { top, bottom } (CSS linear-gradient(180deg, top, bottom)).
Theme.grad = {
    -- Lifted with the surfaces: bronze plates, lighter on top.
    lift1 = { hex("21170c"), hex("18110a") },     -- cards
    lift2 = { hex("2b1e0f"), hex("1d140b") },     -- buttons at rest
    lift3 = { hex("382811"), hex("261a0d") },     -- buttons under the pointer
    surfOn = { hex("3d2a12"), hex("2a1c0c") },    -- active toggle
    surfTip = { hex("241a0d"), hex("120c06") },   -- tooltips, menus
    hot = { hex("efc078"), hex("b36d1e") },       -- the hot button: lite -> amber -> hot foot
    bar = { hex("20160b"), hex("140d07") },       -- bars, strips
}

-- Fonts: Anton for numbers and headings, Source Sans 3 for text. Never Anton on running text.
local FONTS = "Interface\\AddOns\\BoroUI\\Media\\Fonts\\"
Theme.display = FONTS .. "Anton.ttf"
-- Anton with capitals only: text Lua may not read (secret names) shows in capitals too.
Theme.caps = FONTS .. "BoroCaps.ttf"
Theme.body = FONTS .. "BoroSans-Regular.ttf"
Theme.bodyBold = FONTS .. "BoroSans-SemiBold.ttf"
Theme.font = Theme.body

-- Type scale (px): 11 · 11.5 · 12.5 · 13.5 · 15 · 17 · 21 · 30 · 40 · 60. Nothing below 11.
Theme.fs = { micro = 11, xs = 11.5, sm = 12.5, base = 13.5, md = 15, lg = 17, xl = 21, x2 = 30, x3 = 40, hero = 60 }
-- Older names, kept for existing callers.
Theme.fontSize = { small = Theme.fs.xs, normal = Theme.fs.sm, large = Theme.fs.lg }

-- Roles from DESIGN.md (Typography / Hierarchy): font, size, default ink, outline.
Theme.roles = {
    hero = { Theme.display, Theme.fs.hero, "lite", "OUTLINE" },
    number = { Theme.display, Theme.fs.x3, "lite", "OUTLINE" },
    verdict = { Theme.display, Theme.fs.xl, "lite", "OUTLINE" },
    -- Heads without outline: Anton with OUTLINE in WoW turned blotchy.
    section = { Theme.display, Theme.fs.lg, "text", "" },   -- head of a window / area
    headline = { Theme.display, Theme.fs.md, "text", "" },  -- field heads, numbers in lists
    value = { Theme.display, 14, "inkHi", "OUTLINE" },             -- DPS in a meter row
    body = { Theme.body, Theme.fs.base, "text", "" },
    label = { Theme.body, Theme.fs.sm, "text", "" },
    labelBold = { Theme.bodyBold, Theme.fs.sm, "text", "" },
    hint = { Theme.body, Theme.fs.xs, "dim", "" },
    -- Words of buttons and tabs in the window style "Plakat"; plain text otherwise (Media/Look.lua).
    word = { Theme.body, Theme.fs.sm, "text", "" },
    wordmark = { Theme.display, Theme.fs.sm, "text", "OUTLINE" },
}

-- Debuff type colours.
Theme.dispel = {
    Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Magic = { 0.2, 0.6, 1 }, Poison = { 0, 0.6, 0 },
    Bleed = { 0.8, 0, 0 },
}
-- The colours as a map for Blizzard's aura buttons; "None" (a debuff without a type) is transparent, or `none`.
function Theme:DispelColorMap(alpha, none)
    if not CreateColor then return nil end
    local map = { None = CreateColor(none and none[1] or 0, none and none[2] or 0, none and none[3] or 0, none and 1 or 0) }
    for name, c in pairs(self.dispel) do map[name] = CreateColor(c[1], c[2], c[3], alpha or 1) end
    return map
end
Theme.bar = "Interface\\Buttons\\WHITE8X8"
Theme.edge = "Interface\\Buttons\\WHITE8X8"
Theme.clear = "Interface\\AddOns\\BoroUI\\Media\\clear.tga"  -- nothing to see
Theme.ring = "Interface\\AddOns\\BoroUI\\Media\\ring.tga"
Theme.glow = "Interface\\AddOns\\BoroUI\\Media\\glow.tga"
-- A fade from the top edge down, and thin stripes that repeat (debuff colour "like Blizzard").
Theme.fade = "Interface\\AddOns\\BoroUI\\Media\\fade.tga"
Theme.hatch = "Interface\\AddOns\\BoroUI\\Media\\hatch.tga"
Theme.pad = 2

-- Corner radii (DESIGN.md, Shapes) and their nine-slice textures (tools/gen-media.py).
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
-- pill and bar: round ends for controls 32 and bars 56 high.
Theme.radius = { mark = 0, control = 5, nest = 6, popover = 9, surface = 11, pill = 14, bar = 26 }
Theme.shape = {}
for _, r in ipairs({ 5, 6, 9, 11 }) do
    Theme.shape[r] = { fill = MEDIA .. "round" .. r .. ".tga", ring = MEDIA .. "ring" .. r .. ".tga", margin = r + 2 }
end
-- Drawn in one size only: the look's test "sharp" leaves them as they are.
for _, r in ipairs({ 14, 26 }) do
    Theme.shape[r] = { fill = MEDIA .. "round" .. r .. ".tga", ring = MEDIA .. "ring" .. r .. ".tga", margin = r + 2,
        oneSize = true }
end
-- A full circle (Theme:Plate with round = true): one stretched picture, no margin.
Theme.shape.round = { fill = MEDIA .. "disc.tga", ring = MEDIA .. "disc-ring.tga" }
-- Slanted cuts of the style "Plakat" (Media/PosterHead.lua, tooltips): room right of a title, how far an end
-- leans (in heights; the lean of the pictures, tools/gen-media.py), width of a gold edge.
Theme.banner = { pad = 14, lean = 0.36, edge = 2, cut = MEDIA .. "uf-cut-%s-64.tga" }
Theme.shadow = { file = MEDIA .. "shadow.tga", margin = 24 }
-- Minimap shapes: the mask texture, and for the round map its fill and ring. "rounded" (a square
-- with a slight radius) is the mask of the cooldown icons.
Theme.minimapShape = {
    square = { mask = Theme.bar },
    round = { mask = MEDIA .. "maskround.tga", round = true,
        fill = MEDIA .. "maskround.tga", ring = MEDIA .. "ringround.tga" },
    rounded = { mask = MEDIA .. "maskrounded.tga",
        fill = MEDIA .. "maskrounded.tga", ring = MEDIA .. "ringrounded.tga" },
    -- A parallelogram; lean: the share of its width it leans (the lean of the pictures, tools/gen-media.py).
    -- slantWide: the same, a little wider than high; the mask on the square map frame is a band.
    slant = { mask = MEDIA .. "map-slant.tga", lean = 0.12, aspect = 1.12,
        fill = MEDIA .. "map-slant.tga", ring = MEDIA .. "map-slant-ring.tga" },
}
Theme.minimapShape.slant.wide = { mask = MEDIA .. "map-slant-wide.tga", lean = 0.12,
    fill = MEDIA .. "map-slant.tga", ring = MEDIA .. "map-slant-ring.tga" }
-- A map that is wider or taller than a square: the map frame stays square (the engine draws the
-- terrain off centre otherwise) and a mask cuts it to the format (tools/gen-masks.py).
-- Eckig: a band, the short side 40 to 98 percent of the long one in steps of 2.
-- Rounded: one mask per side ratio, with fill and ring for the art over the visible map.
Theme.MAP_ASPECTS = { 125, 160, 200, 250 }  -- long side to short side, in percent
Theme.MAP_CROP_MIN, Theme.MAP_CROP_STEP = 40, 2
local cut = {}
-- The shape of a visible map w wide and h high: `mask` goes on the square map frame.
function Theme:MapShape(key, w, h)
    local s = self.minimapShape[key] or self.minimapShape.square
    if s.wide and w ~= h then return s.wide end
    if s.round or s.lean or type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return s end
    local side = w > h and "w" or "h"
    local tag
    if key == "rounded" then
        local ratio = math.max(w, h) / math.min(w, h) * 100
        local best, gap = nil, ratio - 100
        for _, a in ipairs(self.MAP_ASPECTS) do
            if math.abs(ratio - a) < gap then best, gap = a, math.abs(ratio - a) end
        end
        if not best then return s end
        tag = "rounded-" .. side .. best
        if not cut[tag] then
            cut[tag] = { mask = MEDIA .. "crop" .. tag .. ".tga", fill = MEDIA .. "mask" .. tag .. ".tga",
                ring = MEDIA .. "ring" .. tag .. ".tga" }
        end
    else
        local step = self.MAP_CROP_STEP
        local pp = math.floor(math.min(w, h) / math.max(w, h) * 100 / step + 0.5) * step
        if pp >= 100 then return s end
        tag = side .. math.max(self.MAP_CROP_MIN, pp)
        if not cut[tag] then cut[tag] = { mask = MEDIA .. "crop-" .. tag .. ".tga" } end
    end
    return cut[tag]
end

-- Applies a type role to a FontString: font, size, ink, contour and the dark shadow every text has.
function Theme:Flags(default)
    return self.outline or default or ""
end

-- Drop shadow of a text: 0 none, 1 thin (1 px), 2 thick (2 px, full black).
function Theme:ApplyShadow(fs, level, alpha)
    if level == 0 then
        fs:SetShadowOffset(0, 0)
    elseif level == 2 then
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(2, -2)
    else
        fs:SetShadowColor(0, 0, 0, alpha or 1)
        fs:SetShadowOffset(1, -1)
    end
end

-- Capitals for heads. Lua's upper() skips German letters, so those are swapped first.
local UPPER = { ["ä"] = "Ä", ["ö"] = "Ö", ["ü"] = "Ü", ["ß"] = "SS" }
function Theme.Upper(text)
    return (tostring(text):gsub("\195[\164\182\188\159]", UPPER):upper())
end

function Theme:SetRole(fs, role, color, size)
    local r = self.roles[role] or self.roles.label
    local onGold = color == self.color.inkOnGold
    fs:SetFont(r[1], size or r[2], onGold and "" or r[4])
    local c = color or self.color[r[3]]
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    if onGold then
        fs:SetShadowOffset(0, 0)
    else
        self:ApplyShadow(fs, self.outlineShadow or 1, 0.9)
    end
end

-- Font objects for Blizzard buttons, which switch between them on their own.
local fontObjects = {}
function Theme:FontObject(role, ink)
    local key = role .. ":" .. ink
    if fontObjects[key] then return fontObjects[key] end
    local f = CreateFont("BorometerFont_" .. role .. "_" .. ink)
    local r = self.roles[role] or self.roles.label
    local c = self.color[ink]
    f:SetFont(r[1], r[2], ink == "inkOnGold" and "" or r[4])
    f:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    if ink == "inkOnGold" then
        f:SetShadowOffset(0, 0)
    else
        self:ApplyShadow(f, self.outlineShadow or 1, 0.9)
    end
    fontObjects[key] = f
    return f
end

function Theme:Text(parent, size, color, role)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    self:SetRole(fs, role or "label", color or self.color.text, size)
    fs:SetWordWrap(false)
    return fs
end

-- Anton text (numbers, headings).
function Theme:Display(parent, role, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    self:SetRole(fs, role or "headline", color)
    fs:SetWordWrap(false)
    return fs
end

-- Short numbers: 466 · 466.8k · 1.37M. Only for plain numbers, never secrets.
-- The bracket is decided after rounding: 999.6 gives 1.0k, 999960 gives 1.00M.
function Theme.Short(n)
    if type(n) ~= "number" or n ~= n then return "–" end
    local a = math.abs(n)
    if a < 10 then
        local s = ("%.1f"):format(n)
        if math.abs(tonumber(s)) < 10 then return s end
    end
    if a < 1000 then
        local r = math.floor(n + 0.5)
        if math.abs(r) < 1000 then return ("%d"):format(r) end
    end
    if a < 1e6 then
        local s = ("%.1fk"):format(n / 1e3)
        if math.abs(tonumber(s:sub(1, -2))) < 1000 then return s end
    end
    if a < 1e9 then
        local s = ("%.2fM"):format(n / 1e6)
        if math.abs(tonumber(s:sub(1, -2))) < 1000 then return s end
    end
    return ("%.2fB"):format(n / 1e9)
end

-- Whole numbers with a non-breaking space before the unit (slider values).
function Theme.Pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
function Theme.Px(v) return ("%d\194\160px"):format(v) end
function Theme.Sec(v) return ("%d\194\160s"):format(v) end

-- "|cffRRGGBB" from a colour token; read at print time so an accent change is followed.
function Theme:Code(c)
    local function b(v) return math.floor(v * 255 + 0.5) end
    return ("|cff%02x%02x%02x"):format(b(c[1]), b(c[2]), b(c[3]))
end

-- Tooltip lines: a head in the bright ink, body lines in the soft ink.
function Theme:TipHead(tip, text)
    local c = self.color.text
    tip:AddLine(text, c[1], c[2], c[3])
end
function Theme:TipLine(tip, text, wrap)
    local c = self.color.inkSoft
    tip:AddLine(text, c[1], c[2], c[3], wrap)
end

