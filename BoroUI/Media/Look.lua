local _, ns = ...

-- Global look (Einstellungen > Aussehen): fonts, font size, accent colour, surfaces and corners for
-- everything Borometer draws. Applied once at login, before any module builds (ns:StartModules
-- calls Look:Apply first), by changing Theme's tokens in place: modules keep their references to
-- Theme.color / Theme.roles and read the new values when they build. Changing the look later
-- needs a /reload (the settings page says so and offers the button).
local Look = {}
ns.Look = Look
local Theme = ns.Theme

ns.Config:Register("look", {
    display = "borometer",  -- font for heads and numbers: borometer (Anton) | a key of FONTS | an LSM name
    body = "borometer",     -- font for text: borometer (Source Sans 3) | ...
    scale = 1,              -- all Borometer font sizes (0.8 .. 1.4)
    accent = "glut",        -- glut | class | frost | jade | amethyst | crimson
    alpha = 1,              -- opacity of surfaces (0.4 .. 1)
    corners = "round",      -- round | soft | square
    rings = true,           -- hairline rings around surfaces
    outline = "role",       -- text outline: role (Borometer's design) | a key of Look.OUTLINE_LIST
    outlineBlizzard = false, -- the same outline on Blizzard's standard fonts
})

-- Outlines (wish 30.11.2026: outlines for all texts, also "slug" outlines; 02.12.2026: per text in
-- the designers, "Schatten schmal, Schatten dick, Slug, Slug mit Schatten und weitere Konturen").
-- One list for the look's setting and every text of the designers: key, label, font flags (Warcraft
-- Wiki, TBFFlags: OUTLINE, THICKOUTLINE, MONOCHROME, SLUG, comma separated) and the drop shadow
-- (Theme:ApplyShadow: 0 none, 1 thin, 2 thick). SLUG renders the font with the Slug library; a
-- client that does not know it falls back to the same flags without it (Look:SetFlags).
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
    -- Slug without an outline, only the dark drop shadow (wish 02.12.2026: "Slug mit Shadow").
    { "slugshadow", "Slug mit Schatten", "SLUG", 1 },
    -- Without antialiasing: sharp pixel edges, best at small sizes and with the outline.
    { "mono", "Monochrom", "MONOCHROME", 1 },
    { "monooutline", "Monochrom mit Kontur", "OUTLINE, MONOCHROME", 0 },
}
local OUTLINE = {}
Look.OUTLINES = {}  -- key -> flags (older callers)
for _, e in ipairs(Look.OUTLINE_LIST) do
    OUTLINE[e[1]] = { flags = e[3], shadow = e[4] }
    Look.OUTLINES[e[1]] = e[3]
end
-- Stored values from before the list: "none" (Aus) kept the shadow every text has, "outline" and
-- "thick" too. They become the entries that look the same (once per profile, marker outlineV).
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

-- Accent ramps: lite (top of the hot ramp, selection ink), gold (numbers, rings of the hot
-- button), amber (fills), deep, hot foot (bottom of the hot ramp).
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

-- Theme's own values from before Look:Apply (the preview on the settings page "Aussehen" shows
-- every choice, also after another accent, font or size was applied at login): the Glut ramp,
-- the two faces, the type scale and the outline of each role.
local BASE = { ramp = {}, fs = {}, roleFlags = {}, display = Theme.display, body = Theme.body, bodyBold = Theme.bodyBold }
for i, k in ipairs({ "lite", "gold", "amber", "deep", "hotFoot" }) do
    local c = Theme.color[k]
    BASE.ramp[i] = { c[1], c[2], c[3] }
end
for k, v in pairs(Theme.fs) do BASE.fs[k] = v end
for k, r in pairs(Theme.roles) do BASE.roleFlags[k] = r[4] end
Look.BASE = BASE

-- The five colours of an accent (lite, gold, amber, deep, hot foot); Glut and an unknown class
-- give Theme's own ramp.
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
-- The file of a face choice of the look ("borometer": BoroUI's own face of that kind).
function Look.FaceFile(key, kind)
    return fontPath(key) or (kind == "display" and BASE.display or BASE.body)
end

function Look:FontPath(key)
    if key == "display" then return Theme.display end
    if key == "body" or key == "borometer" or key == nil then return Theme.bodyBold end
    return fontPath(key) or Theme.bodyBold
end

-- Bar textures: flat, Borometer's gradient, and LibSharedMedia's status bars when installed.
-- Blizzard's own textures every client has (12.x, read from the UI code): classic status bar,
-- raid frame health, and the raid frames' shield and heal absorb fills.
local BLIZZ_BARS = {
    blizzard = "Interface\\TargetingFrame\\UI-StatusBar",
    raid = "Interface\\RaidFrame\\UI-RaidFrame-HealthBar",
    shield = "Interface\\RaidFrame\\Shield-Fill",
    absorb = "Interface\\RaidFrame\\Absorb-Fill",
}
Look.BLIZZ_BARS = BLIZZ_BARS

function Look:BarChoices()
    local out = { { "flat", "Flach" }, { "gradient", "Verlauf" }, { "blizzard", "Blizzard" }, { "raid", "Blizzard Raid" },
        { "shield", "Blizzard Schild" }, { "absorb", "Blizzard Absorption" } }
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if lsm and type(lsm.List) == "function" then
        for _, name in ipairs(lsm:List("statusbar") or {}) do out[#out + 1] = { name, name } end
    end
    return out
end

function Look:BarPath(key)
    if key == "flat" or key == "gradient" or key == nil then return Theme.bar end
    if BLIZZ_BARS[key] then return BLIZZ_BARS[key] end
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    return lsm and lsm:Fetch("statusbar", key, true) or Theme.bar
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

-- Choices for the font of one text in the designers: "Wie alle" (the text's own font from the
-- look), BoroUI's two faces, the client's fonts and LibSharedMedia's.
function Look:TextFontChoices(withAll)
    local out = {}
    if withAll then out[1] = { "all", "Wie alle" } end
    out[#out + 1] = { "body", "BoroUI Text" }
    out[#out + 1] = { "display", "BoroUI Zahlen (Anton)" }
    for _, f in ipairs(self:FontChoices()) do if f[1] ~= "borometer" then out[#out + 1] = f end end
    return out
end

-- Texts whose outline was set per text: "Wie alle" puts their shadow back (weak keys; no field is
-- written into a font string, also Blizzard's own in the meter).
local touched = setmetatable({}, { __mode = "k" })

-- Font, size and outline of one text. key: an entry of OUTLINE_LIST, or nil ("Wie alle"): the
-- look's setting over the text's own flags (baseFlags) and shadow (baseShadow; nil leaves the
-- shadow as it is, unless a per-text outline changed it before).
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

local applied = false
function Look:Apply()
    if applied then return end
    applied = true
    local o = ns.Config:Get("look")

    -- Fonts: heads and numbers (display), text (body; bold falls back to the same file).
    local oldDisplay, oldBold = Theme.display, Theme.bodyBold
    local display, body = fontPath(o.display), fontPath(o.body)
    if display then Theme.display = display end
    if body then Theme.body, Theme.bodyBold = body, body end
    Theme.font = Theme.body
    local scale = math.max(0.8, math.min(1.4, tonumber(o.scale) or 1))
    for k, v in pairs(Theme.fs) do Theme.fs[k] = v * scale end
    for k, v in pairs(Theme.fontSize) do Theme.fontSize[k] = v * scale end
    for _, r in pairs(Theme.roles) do
        if r[1] == oldDisplay then r[1] = Theme.display
        elseif r[1] == oldBold then r[1] = Theme.bodyBold
        else r[1] = Theme.body end
        r[2] = r[2] * scale
    end

    -- Outline: every role takes the chosen flags; direct SetFont calls ask Theme:Flags. The
    -- shadow of the entry goes to every text through Theme:SetRole / ApplyOutline.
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

    -- Surfaces and corners are read by Theme:Plate.
    Theme.look = {
        alpha = math.max(0.4, math.min(1, tonumber(o.alpha) or 1)),
        corners = o.corners or "round",
        rings = o.rings ~= false,
    }
    -- What is in use now: the settings page compares with it ("waits for /reload").
    Look.inUse = {}
    for k, v in pairs(o) do Look.inUse[k] = v end
end

-- For tests: apply again after changing the settings.
function Look:_Reset() applied = false end
