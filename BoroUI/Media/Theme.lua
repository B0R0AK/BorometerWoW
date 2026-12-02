local _, ns = ...

-- Design tokens, taken from Borometer's DESIGN.md ("Glühendes Metall", dark theme) and the values in
-- its styles.css. Gold glows only on what counts (the big number, the active choice, the one hot
-- button); everything else is metal: stepped surfaces, hairlines, a gold light edge on top.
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
    -- surfaces, darkest first: pitch (title/status bars), comb (fields, rails), comb2 (content), raise.
    -- Lifted for the game (design revision 02.12.2026, wish: "diesen Metall Ton und Braun Ton von
    -- Borometer"): DESIGN.md's values (060402, 0f0a05, 171008, 211708, 2e2110, 1e1509) are made for
    -- an app window on a dark desktop; over the bright game world they read as plain black. Same
    -- hue (warm brown, about 30 degrees), same order of the steps, each about one step lighter.
    pitch = hex("0c0804"), comb = hex("17100a"), comb2 = hex("20170c"), raise = hex("2c1f0f"),
    ridge = hex("3d2c16"), ridgeSoft = hex("291d0f"),
    -- ink: text, ink-soft, dim (smoke), dimmer (ash, carries the 11 pt type)
    text = hex("f4ece1"), inkSoft = hex("d9cdbb"), dim = hex("b3a189"), dimmer = hex("a08d74"),
    inkHi = hex("ffffff"), inkOnGold = hex("180d02"),
    -- the glow: lite (active ink), gold (numbers, selection), amber (fills), hot foot, deep bronze
    amber = hex("c8791e"), gold = hex("e0a64a"), lite = hex("efc078"), deep = hex("8a5314"),
    hotFoot = hex("b36d1e"),
    pos = hex("8cc169"), neg = hex("e0644f"), info = hex("6fa8d8"), danger = hex("b4352a"),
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

-- Twelve series colors for abilities (rank 1 is sky blue: gold is never a series color).
Theme.series = {
    hex("6baffa"), hex("8e2dc3"), hex("0094c1"), hex("e60012"), hex("5c5898"), hex("51ac61"),
    hex("b6007f"), hex("8d7af7"), hex("447700"), hex("e052ac"), hex("3c4dff"), hex("ac5f66"),
}
Theme.seriesRest = hex("bcb6b1")

-- Vertical gradients as { top, bottom } (CSS linear-gradient(180deg, top, bottom)).
Theme.grad = {
    -- Lifted with the surfaces (02.12.2026, see Theme.color): bronze plates, lighter on top.
    lift1 = { hex("21170c"), hex("18110a") },     -- cards
    lift2 = { hex("2b1e0f"), hex("1d140b") },     -- buttons at rest
    lift3 = { hex("382811"), hex("261a0d") },     -- buttons under the pointer
    surfOn = { hex("3d2a12"), hex("2a1c0c") },    -- active toggle
    surfTip = { hex("241a0d"), hex("120c06") },   -- tooltips, menus
    hot = { hex("efc078"), hex("b36d1e") },       -- the hot button: lite -> amber -> hot foot
    bar = { hex("20160b"), hex("140d07") },       -- bars, strips
}

-- Fonts: Anton for numbers, headings and the word mark; Source Sans 3 (as "Boro Sans", see
-- Media/Fonts/README.md) for all other text. Never Anton on running text or buttons.
local FONTS = "Interface\\AddOns\\BoroUI\\Media\\Fonts\\"
Theme.display = FONTS .. "Anton.ttf"
Theme.body = FONTS .. "BoroSans-Regular.ttf"
Theme.bodyBold = FONTS .. "BoroSans-SemiBold.ttf"
Theme.font = Theme.body

-- Type scale (px): 11 · 11.5 · 12.5 · 13.5 · 15 · 17 · 21 · 30 · 40 · 60. Nothing below 11.
Theme.fs = { micro = 11, xs = 11.5, sm = 12.5, base = 13.5, md = 15, lg = 17, xl = 21, x2 = 30, x3 = 40, hero = 60 }
-- Older names, kept for existing callers.
Theme.fontSize = { small = Theme.fs.xs, normal = Theme.fs.sm, large = Theme.fs.lg }

-- Roles from DESIGN.md (Typography / Hierarchy): font, size, default ink, outline.
-- Display type carries a sharp dark contour; running text only the shadow (WoW's OUTLINE is
-- thicker than one device pixel and smears small text).
Theme.roles = {
    hero = { Theme.display, Theme.fs.hero, "lite", "OUTLINE" },
    number = { Theme.display, Theme.fs.x3, "lite", "OUTLINE" },
    verdict = { Theme.display, Theme.fs.xl, "lite", "OUTLINE" },
    -- Heads without outline (design revision 01.12.2026): Anton with OUTLINE in WoW turned
    -- blotchy; heads lie on a plate, the soft shadow of SetRole carries them.
    section = { Theme.display, Theme.fs.lg, "text", "" },   -- head of a window / area
    headline = { Theme.display, Theme.fs.md, "text", "" },  -- field heads, numbers in lists
    value = { Theme.display, 14, "inkHi", "OUTLINE" },             -- DPS in a meter row
    body = { Theme.body, Theme.fs.base, "text", "" },
    label = { Theme.body, Theme.fs.sm, "text", "" },
    labelBold = { Theme.bodyBold, Theme.fs.sm, "text", "" },
    hint = { Theme.body, Theme.fs.xs, "dim", "" },
    wordmark = { Theme.display, Theme.fs.sm, "text", "OUTLINE" },
}

-- Debuff type colours (owner, 02.12.2026: the classic values, above all for dispellable debuffs).
-- "None" is every other debuff (physical, bleeds). These win over Blizzard's 12.x colours.
Theme.dispel = {
    Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Magic = { 0.2, 0.6, 1 }, Poison = { 0, 0.6, 0 },
    Bleed = { 0.8, 0, 0 }, None = { 0.8, 0, 0 },
}
-- The colours as a map for Blizzard's aura buttons (customDispelColorMap); alpha: one for all
-- types; noneAlpha: for debuffs without a type (0 hides them).
function Theme:DispelColorMap(alpha, noneAlpha)
    if not CreateColor then return nil end
    local map = {}
    for name, c in pairs(self.dispel) do
        map[name] = CreateColor(c[1], c[2], c[3], name == "None" and (noneAlpha or alpha or 1) or (alpha or 1))
    end
    return map
end
Theme.bar = "Interface\\Buttons\\WHITE8X8"
Theme.edge = "Interface\\Buttons\\WHITE8X8"
Theme.ring = "Interface\\AddOns\\BoroUI\\Media\\ring.tga"
Theme.glow = "Interface\\AddOns\\BoroUI\\Media\\glow.tga"
Theme.pad = 2

-- Corner radii (DESIGN.md, Shapes) and their nine-slice textures (tools/gen-media.py).
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
Theme.radius = { mark = 0, control = 5, nest = 6, popover = 9, surface = 11 }
Theme.shape = {}
for _, r in ipairs({ 5, 6, 9, 11 }) do
    Theme.shape[r] = { fill = MEDIA .. "round" .. r .. ".tga", ring = MEDIA .. "ring" .. r .. ".tga", margin = r + 2 }
end
Theme.shadow = { file = MEDIA .. "shadow.tga", margin = 24 }
-- Minimap shapes: mask texture and the share of the height that stays visible.
Theme.minimapShape = {
    square = { mask = Theme.bar, keep = 1 },
    ["43"] = { mask = MEDIA .. "mask43.tga", keep = 0.75 },
    ["169"] = { mask = MEDIA .. "mask169.tga", keep = 0.5625 },
    -- Added 01.12.2026 (wish: better ultrawide maps): 2:1 and 21:9.
    ["21"] = { mask = MEDIA .. "mask21.tga", keep = 0.5 },
    ["219"] = { mask = MEDIA .. "mask219.tga", keep = 110 / 256 },
    -- Added 02.12.2026 (Paket 3, tools/gen-masks.py): round and the rounded square. `fill` and
    -- `ring` are the same outline for the pitch under the map, its hairline and the round card.
    round = { mask = MEDIA .. "maskround.tga", keep = 1, round = true,
        fill = MEDIA .. "maskround.tga", ring = MEDIA .. "ringround.tga" },
    rounded = { mask = MEDIA .. "maskrounded.tga", keep = 1,
        fill = MEDIA .. "maskrounded.tga", ring = MEDIA .. "ringrounded.tga" },
}

-- Applies a type role to a FontString: font, size, ink, contour and the dark shadow every text has.
-- Dark ink on gold gets neither contour nor shadow (it would smear).
-- Flags for a font: the look's outline setting (Media/Look.lua) wins over the given default.
function Theme:Flags(default)
    return self.outline or default or ""
end

-- Drop shadow of a text: 0 none, 1 thin (1 px), 2 thick (2 px, full black). The look's outline
-- setting (Media/Look.lua, Theme.outlineShadow) may set the level for every text.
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

-- Font objects for Blizzard buttons, which switch between their Normal/Highlight/Disabled font
-- objects on their own (hover included); a FontString colour set by hand is overwritten there.
-- Cached by role and ink; named, because CreateFont needs a global name.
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

local backdropInfo = { bgFile = Theme.bar, edgeFile = Theme.edge, edgeSize = 1 }

-- Flat panel with a 1px edge, for small helper frames (mover overlays). Real surfaces use
-- Theme:Plate (Media/Plate.lua). `edge` is a color table, alpha applies to the edge.
function Theme:Backdrop(frame, edge, edgeAlpha)
    edge = edge or self.color.hairStrong
    frame:SetBackdrop(backdropInfo)
    local bg = self.color.comb
    frame:SetBackdropColor(bg[1], bg[2], bg[3], 0.94)
    frame:SetBackdropBorderColor(edge[1], edge[2], edge[3], edgeAlpha or edge[4] or 1)
end

-- Short numbers (DESIGN.md, Punkt-Regel): 3.7 · 466 · 466.8k · 1.37M · 2.15B, always with a point,
-- never an unrounded float. Blizzard's AbbreviateNumbers leaves values below 1000 untouched
-- (tested 30.11.2026: the ring showed 3.6666666666667). Only for plain numbers, never secrets.
function Theme.Short(n)
    if type(n) ~= "number" or n ~= n then return "–" end
    local a = math.abs(n)
    if a < 10 then return ("%.1f"):format(n) end
    if a < 1000 then return ("%d"):format(math.floor(n + 0.5)) end
    if a < 1e6 then return ("%.1fk"):format(n / 1e3) end
    if a < 1e9 then return ("%.2fM"):format(n / 1e6) end
    return ("%.2fB"):format(n / 1e9)
end

