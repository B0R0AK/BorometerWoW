local _, ns = ...

-- Global look: fonts, sizes, accent colour, surfaces and corners.
local Look = {}
ns.Look = Look
local Theme = ns.Theme

ns.Config:Register("look", {
    display = "borometer",  -- borometer (Anton) | a key of FONTS | an LSM name
    body = "borometer",     -- font for text: borometer (Source Sans 3) | ...
    scale = 1,              -- all Borometer font sizes (0.8 .. 1.4)
    accent = "glut",        -- glut | class | frost | jade | amethyst | crimson
    surface = "bronze",     -- colour of the surfaces: bronze | velvet | black
    alpha = 1,              -- opacity of surfaces (0.4 .. 1)
    corners = "round",      -- round | soft | square
    rings = true,           -- hairline rings around surfaces
    windows = "plain",      -- windows: plain | poster (large title over a slanted line, words instead of boxes)
    grain = false,          -- fine metal grain on the large surfaces
    sharp = false,          -- test: corners from pictures four times as large, drawn scaled down
    outline = "role",       -- text outline: role (Borometer's design) | a key of Look.OUTLINE_LIST
    outlineBlizzard = false, -- the same outline on Blizzard's standard fonts
    damageFont = false,     -- the damage numbers over enemies in the font for numbers
})

-- Outlines.
Look.OUTLINE_LIST = {
    { "none", "Keine", "", 0 },
    { "shadow", "Schatten schmal", "", 1 },
    { "shadowthick", "Schatten dick", "", 2 },
    { "outline", "Kontur dünn", "OUTLINE", 0 },
    { "thick", "Kontur dick", "THICKOUTLINE", 0 },
    { "outlineshadow", "Kontur dünn mit Schatten", "OUTLINE", 1 },
    { "thickshadow", "Kontur dick mit Schatten", "THICKOUTLINE", 1 },
    { "slug", "Slug", "OUTLINE, SLUG", 0 },
    { "slugthick", "Slug dick", "THICKOUTLINE, SLUG", 0 },
    -- Slug without an outline, only the dark drop shadow.
    { "slugshadow", "Slug mit Schatten", "SLUG", 1 },
    -- Without antialiasing: sharp pixel edges, best at small sizes and with the outline.
    { "mono", "Monochrom", "MONOCHROME", 1 },
    { "monooutline", "Monochrom mit Kontur", "OUTLINE, MONOCHROME", 0 },
}
local OUTLINE = {}
for _, e in ipairs(Look.OUTLINE_LIST) do
    OUTLINE[e[1]] = { flags = e[3], shadow = e[4] }
end
-- Older stored values ("none", "outline", "thick") kept the text shadow.
local LEGACY = { none = "shadow", outline = "outlineshadow", thick = "thickshadow" }
function Look.MigrateOutline(o)
    if o.outlineV == 2 then return end
    if LEGACY[o.outline] then o.outline = LEGACY[o.outline] end
    o.outlineV = 2
end

function Look.OutlineSpec(key) return key and OUTLINE[key] or nil end

-- Choices for an outline picker; withAll puts "Wie alle" (nil: the look's setting) first.
function Look:OutlineChoices(withAll)
    local out = {}
    if withAll then out[1] = { "all", "Wie alle" } end
    for _, e in ipairs(self.OUTLINE_LIST) do out[#out + 1] = { e[1], e[2] } end
    return out
end

-- Blizzard's standard font objects for "also Blizzard's fonts".
local BLIZZARD_FONTS = { "GameFontNormal", "GameFontHighlight", "GameFontDisable", "GameFontNormalSmall",
    "GameFontHighlightSmall", "GameFontDisableSmall", "GameFontNormalLarge", "GameFontHighlightLarge",
    "GameFontNormalMed3", "GameFontNormalHuge", "GameFontHighlightLeft", "GameFontNormalLeft",
    "GameFontHighlightSmallLeft", "GameFontHighlightMedium", "SystemFont_Shadow_Med1", "SystemFont_Shadow_Large",
    "SystemFont_Small2", "NumberFontNormal", "NumberFontNormalSmall", "GameTooltipText", "GameTooltipHeaderText",
    "GameTooltipTextSmall", "QuestFont", "QuestFontNormalSmall", "ChatFontNormal", "ChatFontSmall" }

-- Sets flags on a font object or string; SLUG unknown to the client: plain outline.
function Look:SetFlags(obj, file, size, flags)
    -- Already this font: no second call.
    local f0, s0, fl0 = obj:GetFont()
    if f0 == file and s0 == size and fl0 == flags then return end
    local ok = pcall(obj.SetFont, obj, file, size, flags)
    if not ok and flags:find("SLUG") then
        local plain = flags:gsub(",?%s*SLUG", ""):gsub("^%s*,%s*", "")
        pcall(obj.SetFont, obj, file, size, plain)
    end
end

local function blizzardOutline(flags)
    for _, name in ipairs(BLIZZARD_FONTS) do
        local f = _G[name]
        if type(f) == "table" and type(f.GetFont) == "function" then
            local file, size = f:GetFont()
            if file and size then Look:SetFlags(f, file, size, flags) end
        end
    end
end

-- Fonts that every client has, plus Borometer's own.
Look.FONTS = {
    { "borometer", "BoroUI" },
    { "friz", "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
    { "arial", "Arial Narrow", "Fonts\\ARIALN.TTF" },
    { "morpheus", "Morpheus", "Fonts\\MORPHEUS.TTF" },
    { "skurri", "Skurri", "Fonts\\SKURRI.TTF" },
}

-- Accent ramps: lite, gold, amber, deep, hot foot.
local function hex(s)
    return { tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255 }
end
Look.ACCENTS = {
    { "glut", "Glut" },
    { "class", "Klasse" },
    { "frost", "Frost", { "9fd0ff", "5aa9e6", "2f7fc0", "1c4f80", "2a6aa8" } },
    { "jade", "Jade", { "a8e6b0", "5cc070", "3a9a50", "1f5c2e", "2f8044" } },
    { "amethyst", "Amethyst", { "d3b0ff", "a77be6", "7f52c8", "4b2a80", "6a40a8" } },
    { "crimson", "Karmin", { "ff9f8f", "e0644f", "b8402e", "701f15", "9a3022" } },
}

-- Colours of the surfaces: Theme.color keys, then Theme.grad keys as top and bottom. Bronze is Theme's own.
Look.SURFACES = {
    { "bronze", "Bronze" },
    { "velvet", "Samtgrün", {
        pitch = "040b08", comb = "0a1610", comb2 = "0e1e16", raise = "14291e", ridge = "1d3a2b", ridgeSoft = "13271d",
        thumb = "28503b",
    }, {
        lift1 = { "0f2118", "0b1711" }, lift2 = { "142a1f", "0d1c14" }, lift3 = { "1a3728", "112419" },
        surfOn = { "1d3d2c", "13281d" }, surfTip = { "10231a", "06110c" }, bar = { "0e1f17", "09140e" },
    } },
    { "black", "Schwarz", {
        pitch = "050505", comb = "0d0d0e", comb2 = "131314", raise = "1b1b1d", ridge = "28282b", ridgeSoft = "19191b",
        thumb = "38383c",
    }, {
        lift1 = { "141415", "0e0e0f" }, lift2 = { "1b1b1d", "121213" }, lift3 = { "252527", "18181a" },
        surfOn = { "2a2a2d", "1b1b1d" }, surfTip = { "161617", "08080a" }, bar = { "131314", "0b0b0c" },
    } },
}
-- The colours of a choice as { color = { key = rgb }, grad = { key = { top, bottom } } }; nil for bronze.
function Look.Surface(key)
    for _, e in ipairs(Look.SURFACES) do
        if e[1] == key and e[3] then
            local out = { color = {}, grad = {} }
            for k, h in pairs(e[3]) do out.color[k] = hex(h) end
            for k, g in pairs(e[4]) do out.grad[k] = { hex(g[1]), hex(g[2]) } end
            return out
        end
    end
end

local function mix(c, t, a) return { c[1] + (t - c[1]) * a, c[2] + (t - c[2]) * a, c[3] + (t - c[3]) * a } end

-- Five colours of the accent ramp, or nil for Glut (Theme's own).
local function ramp(key)
    if key == "class" then
        local _, class = UnitClass("player")
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if not c then return nil end
        local base = { c.r, c.g, c.b }
        return { mix(base, 1, 0.35), base, mix(base, 0, 0.2), mix(base, 0, 0.55), mix(base, 0, 0.3) }
    end
    for _, a in ipairs(Look.ACCENTS) do
        if a[1] == key and a[3] then
            local out = {}
            for i, h in ipairs(a[3]) do out[i] = hex(h) end
            return out
        end
    end
end

-- Theme's own values from before Look:Apply.
local BASE = { ramp = {}, fs = {}, roleFlags = {}, display = Theme.display, body = Theme.body, bodyBold = Theme.bodyBold }
for i, k in ipairs({ "lite", "gold", "amber", "deep", "hotFoot" }) do
    local c = Theme.color[k]
    BASE.ramp[i] = { c[1], c[2], c[3] }
end
for k, v in pairs(Theme.fs) do BASE.fs[k] = v end
for k, r in pairs(Theme.roles) do BASE.roleFlags[k] = r[4] end
Look.BASE = BASE

-- The five colours of an accent; Glut and an unknown class give Theme's own ramp.
function Look.AccentRamp(key) return ramp(key) or BASE.ramp end

-- Font path for a choice: Borometer's own (nil), a client font, or one from LibSharedMedia.
local function fontPath(key)
    if key == nil or key == "borometer" then return nil end
    for _, f in ipairs(Look.FONTS) do
        if f[1] == key then return f[3] end
    end
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if lsm then return lsm:Fetch("font", key, true) end
end

-- Public: font path for a key of the pickers ("display"/"body" = the look's own faces).
function Look.FaceFile(key, kind)
    return fontPath(key) or (kind == "display" and BASE.display or BASE.body)
end

function Look:FontPath(key)
    if key == "display" then return Theme.display end
    if key == "body" or key == "borometer" or key == nil then return Theme.bodyBold end
    return fontPath(key) or Theme.bodyBold
end

-- Bar textures: flat, BoroUI's own (tools/gen-bars.py), Blizzard's, and LibSharedMedia's status
-- bars when installed. "gradient" is the older key of "Verlauf".
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
local BAR_MEDIA = MEDIA .. "bar-"
Look.OWN_BARS = { { "brushed", "Gebürstet", "gebuerstet" }, { "gradient", "Verlauf", "verlauf" }, { "glut", "Glut" }, { "glas", "Glas" }, { "stahl", "Stahl" },
    { "streifen", "Streifen" } }
local OWN_BARS = {}
for _, e in ipairs(Look.OWN_BARS) do OWN_BARS[e[1]] = BAR_MEDIA .. (e[3] or e[1]) .. ".tga" end
local BLIZZ_BARS = {
    blizzard = "Interface\\TargetingFrame\\UI-StatusBar",
    raid = "Interface\\RaidFrame\\UI-RaidFrame-HealthBar",
    shield = "Interface\\RaidFrame\\Shield-Fill",
    absorb = "Interface\\RaidFrame\\Absorb-Fill",
}
Look.BLIZZ_BARS = BLIZZ_BARS

function Look:BarChoices()
    local out = { { "flat", "Flach" } }
    for _, e in ipairs(self.OWN_BARS) do out[#out + 1] = { e[1], e[2] } end
    for _, e in ipairs({ { "blizzard", "Blizzard" }, { "raid", "Blizzard Raid" }, { "shield", "Blizzard Schild" },
        { "absorb", "Blizzard Absorption" } }) do out[#out + 1] = e end
    -- BoroMedia's bars by their LibSharedMedia name, so one setting means the same everywhere.
    local own = BorometerMedia and BorometerMedia.statusbar or {}
    local names = {}
    for name in pairs(own) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do out[#out + 1] = { name, name } end
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if lsm and type(lsm.List) == "function" then
        for _, name in ipairs(lsm:List("statusbar") or {}) do
            if not own[name] then out[#out + 1] = { name, name } end
        end
    end
    return out
end

function Look:BarPath(key)
    if key == "flat" or key == nil then return Theme.bar end
    if OWN_BARS[key] then return OWN_BARS[key] end
    if BLIZZ_BARS[key] then return BLIZZ_BARS[key] end
    local own = BorometerMedia and BorometerMedia.statusbar
    if own and own[key] then return own[key] end
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    return lsm and lsm:Fetch("statusbar", key, true) or Theme.bar
end

-- Height or width of a region in real pixels of the monitor; nil while its scale is unknown.
function Look.Pixels(region, units)
    local _, screen = GetPhysicalScreenSize()
    local scale = region:GetEffectiveScale()
    return ns.IsPlain(scale) and ns.IsPlain(screen) and scale and screen and units * scale * screen / 768 or nil
end

-- The picture for a unit frame's bar `h` high. A thin bar takes the quiet copy of BoroUI's own:
-- 32 rows squeezed into a few pixels would show stray lines.
local THIN = 13
function Look:BarFile(region, key, h)
    local path = self:BarPath(key)
    if OWN_BARS[key] and (self.Pixels(region, h) or THIN + 1) <= THIN then path = path:gsub("%.tga$", "-low.tga") end
    return path
end

-- BoroUI's own pictures carry their light and shade; a flat bar gets it from textures on top.
function Look.HasDepth(key) return OWN_BARS[key] ~= nil end

-- The groove: shade inside an empty bar, over its background and under the fill.
Look.GROOVE = MEDIA .. "uf-groove.tga"
function Look.Groove(bar)
    local t = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    t:SetTexture(Look.GROOVE)
    t:SetAllPoints(bar)
    return t
end

-- Choices for the font pickers: client fonts and, when installed, LibSharedMedia's.
function Look:FontChoices()
    local out = {}
    for _, f in ipairs(self.FONTS) do out[#out + 1] = { f[1], f[2] } end
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if lsm and type(lsm.List) == "function" then
        for _, name in ipairs(lsm:List("font") or {}) do
            local known = false
            for _, f in ipairs(self.FONTS) do if f[2] == name then known = true end end
            if not known then out[#out + 1] = { name, name } end
        end
    end
    return out
end

-- Choices for the font of one text in the designers.
function Look:TextFontChoices(withAll)
    local out = {}
    if withAll then out[1] = { "all", "Wie alle" } end
    out[#out + 1] = { "body", "BoroUI Text" }
    out[#out + 1] = { "display", "BoroUI Zahlen (Anton)" }
    for _, f in ipairs(self:FontChoices()) do if f[1] ~= "borometer" then out[#out + 1] = f end end
    return out
end

-- Texts whose outline was set per text: "Wie alle" puts their shadow back.
local touched = setmetatable({}, { __mode = "k" })

-- Font, size and outline of one text.
function Theme:ApplyOutline(fs, file, size, key, baseFlags, baseShadow)
    local spec = Look.OutlineSpec(key)
    if spec then
        Look:SetFlags(fs, file, size, spec.flags)
        self:ApplyShadow(fs, spec.shadow)
        touched[fs] = true
        return
    end
    Look:SetFlags(fs, file, size, self:Flags(baseFlags or ""))
    local level = self.outlineShadow or baseShadow
    if level == nil and touched[fs] then level = 1 end
    if level ~= nil then self:ApplyShadow(fs, level) end
    touched[fs] = nil
end
function Look.Touched(fs) return touched[fs] == true end

local function setColor(target, c, a)
    target[1], target[2], target[3] = c[1], c[2], c[3]
    if a then target[4] = a end
end

-- The game draws the damage numbers itself and reads this font file once, early at login.
function Look.DamageFont()
    local o = ns.Config:Get("look")
    if o.damageFont then DAMAGE_TEXT_FONT = Look.FaceFile(o.display, "display") end
end
-- As early as the saved settings are there; at login it runs once more for fonts of other addons.
ns.Events:Register("ADDON_LOADED", Look, function(_, _, addon)
    if addon == ns.name then Look.DamageFont() end
end)

local applied = false
function Look:Apply()
    if applied then return end
    applied = true
    local o = ns.Config:Get("look")

    -- Fonts: heads and numbers (display), text (body; bold falls back to the same file).
    local oldDisplay, oldBold = Theme.display, Theme.bodyBold
    local display, body = fontPath(o.display), fontPath(o.body)
    if display then Theme.display, Theme.caps = display, display end
    if body then Theme.body, Theme.bodyBold = body, body end
    Theme.font = Theme.body
    Look.DamageFont()
    local scale = math.max(0.8, math.min(1.4, tonumber(o.scale) or 1))
    for k, v in pairs(Theme.fs) do Theme.fs[k] = v * scale end
    for k, v in pairs(Theme.fontSize) do Theme.fontSize[k] = v * scale end
    for _, r in pairs(Theme.roles) do
        if r[1] == oldDisplay then r[1] = Theme.display
        elseif r[1] == oldBold then r[1] = Theme.bodyBold
        else r[1] = Theme.body end
        r[2] = r[2] * scale
    end

    -- Heads of the window style "Plakat": in capitals.
    local poster = o.windows == "poster"
    Theme.roles.section[1] = poster and Theme.caps or Theme.display
    if poster then Theme.roles.word[1] = Theme.caps end

    -- Outline: every role takes the chosen flags; direct SetFont calls ask Theme:Flags.
    Look.MigrateOutline(o)
    local spec = OUTLINE[o.outline]
    local flags = spec and spec.flags
    Theme.outline = flags
    Theme.outlineShadow = spec and spec.shadow
    if flags then
        for _, r in pairs(Theme.roles) do r[4] = flags end
        if o.outlineBlizzard then blizzardOutline(flags) end
    end

    -- Accent: the ramp and every token made from gold.
    local rp = ramp(o.accent)
    if rp then
        local C = Theme.color
        setColor(C.lite, rp[1]); setColor(C.gold, rp[2]); setColor(C.amber, rp[3])
        setColor(C.deep, rp[4]); setColor(C.hotFoot, rp[5])
        setColor(Theme.grad.hot[1], rp[1]); setColor(Theme.grad.hot[2], rp[5])
        for _, k in ipairs({ "tint", "tintSoft", "pickWash", "litEdge" }) do setColor(C[k], rp[2]) end
        setColor(C.ember, rp[3])
    end

    -- Colour of the surfaces: written into Theme's own tables, so every user sees it.
    local sf = Look.Surface(o.surface)
    if sf then
        for k, c in pairs(sf.color) do setColor(Theme.color[k], c) end
        for k, g in pairs(sf.grad) do
            setColor(Theme.grad[k][1], g[1]); setColor(Theme.grad[k][2], g[2])
        end
    end

    -- Surfaces and corners are read by Theme:Plate.
    Theme.look = {
        alpha = math.max(0.4, math.min(1, tonumber(o.alpha) or 1)),
        corners = o.corners or "round",
        rings = o.rings ~= false,
        grain = o.grain == true,
        sharp = o.sharp == true,
        poster = poster,
    }
    -- What is in use now: the settings page compares with it ("waits for /reload").
    Look.inUse = {}
    for k, v in pairs(o) do Look.inUse[k] = v end
end

-- For tests: apply again after changing the settings.
function Look:_Reset() applied = false end
