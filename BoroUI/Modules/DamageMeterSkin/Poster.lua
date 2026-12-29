local _, ns = ...

-- Row design "Plakat" for Blizzard's damage meter: no box, bars cut at a slant, the number large beside
-- the bar. Blizzard's bar still moves, but unseen: a texture of ours follows its fill and carries the
-- masks (pictures that cut another texture). No value is read (secret: hidden from addons in combat).
local DMS, Theme = ns.DamageMeterSkin, ns.Theme
local function cfg() return ns.Config:Get("meter") end

DMS.POSTER = {
    barCut = true, barTexture = "flat", barRound = false, sheen = false, edge = false, edgeWidth = 3, self = "edge",
    fill = 0.62, lightCap = 0.42, laneColor = "pitch", laneAlpha = 0.6,
    nameFont = "caps", nameSize = 13, nameColor = "text", valueFont = "display", valueSize = 18, valueColor = "gold",
    textEdge = "slugthick", headEdge = "slugthick",
    headLow = true, header = "theme", headerAlpha = 0, headLine = "none", sessionPill = false, showArrow = false,
    headIcons = "own", titleFont = "caps", titleSize = 14, titleColor = "dim",
    chrome = "flat", cardAlpha = 0, border = false,
    -- beside: the bar ends before the number.
    row = { on = true, icon = { show = false, side = "left", size = 0 }, bar = { mode = "full", h = 10, gap = 4 },
        name = { point = "LEFT", x = 3, y = 0, fromBar = true }, value = { point = "RIGHT", x = -2, y = 0, fromBar = true, beside = true },
        iconSet = "spec", nameMode = "full" },
    spellRow = { on = true, icon = { show = true, side = "left", size = 0 }, bar = { mode = "full", h = 10, gap = 4 },
        name = { point = "LEFT", x = 3, y = 0, fromBar = true }, value = { point = "RIGHT", x = -2, y = 0, fromBar = true, beside = true } },
    bdBg = "pitch", breakdownAlpha = 0.8, bdBorder = "hair", bdShadow = false,
}

-- Choosing the design keeps the settings it replaces (`before`); leaving it puts them back.
function DMS.IsPoster() return cfg().before ~= nil end
-- o: other meter settings than those in use (base profile "Plakat").
function DMS.SetPoster(on, o)
    o = o or cfg()
    if on == (o.before ~= nil) then return end
    local before = o.before or {}
    for k, v in pairs(DMS.POSTER) do
        if on then before[k], o[k] = ns.Copy(o[k]), ns.Copy(v) else o[k] = before[k] end
    end
    o.before = on and before or nil
    -- What the texts and symbols say stays the player's choice.
    if on and before.row then o.row.iconSet, o.row.nameMode = before.row.iconSet, before.row.nameMode end
end

-- Whether a row is cut: only in BoroUI's own row layout, which knows the bar's height.
function DMS.IsCut(entry)
    local r = DMS.LayoutOf(entry)
    return cfg().barCut == true and r ~= nil and r.on == true
end
-- Height of the bar in a row `h` high, and how far its ends lean.
function DMS.BarHeight(r, h)
    if r.bar.mode == "bottom" or r.bar.mode == "top" then return math.max(1, r.bar.h or 4) end
    return h - 2
end
function DMS.RowLean(r, h) return ns.OwnFramesModule.Slant.Lean(DMS.BarHeight(r, h)) end

-- The largest font size a cut row `h` high can show; a row clips what is taller. With its brackets a
-- line of the title font is as high as its size; 3 is for the outline. The game multiplies by `scale`.
function DMS.FitSize(h, scale) return math.max(6, math.floor((h - 3) / 1.03 / scale)) end

-- Room for the number beside the bar. The real one may be secret, so a made-up one is measured, in
-- the same font and in the format chosen in Edit Mode (entry.numberDisplayType, only read).
local FORMAT = { [0] = "MINIMAL", "COMPACT", "COMPLETE" }
local probe
local rooms = setmetatable({}, { __mode = "k" })  -- entry -> what was measured and the result
function DMS.ValueRoom(entry, r, w, scale)
    local kind = DMS.IsSpellRow(entry) and 2 or entry.numberDisplayType  -- spell rows: always the long format
    if not ns.IsPlain(kind) or not FORMAT[kind] then kind = 0 end
    if not ns.IsPlain(scale) or type(scale) ~= "number" then scale = 1 end
    local m = rooms[entry] or {}
    rooms[entry] = m
    local o = DMS.SettingsOf(entry)
    local size = math.min(o.valueSize, DMS._deco[entry].fit or o.valueSize)
    if m.gen == DMS.generation and m.kind == kind and m.scale == scale and m.w == w and m.size == size then return m.room end
    probe = probe or UIParent:CreateFontString()
    probe:Hide()
    probe:SetFont(DMS.ValueFile(o, r.value), size, "")
    local text = rawget(_G, "DAMAGE_METER_ENTRY_FORMAT_" .. FORMAT[kind])
    local short = type(AbbreviateLargeNumbers) == "function" and AbbreviateLargeNumbers or function() return "888K" end
    -- An amount and an amount per second of usual length.
    local ok, line = pcall(string.format, text or "%s", short(888888), short(8888), 88)
    probe:SetText(ok and line or short(888888))
    local wide = probe:GetStringWidth() or 0
    if wide == 0 then wide = size * (2.2 + 2.4 * kind) end  -- not measured yet
    -- At most half of the row; a longer number stands on the bar's end.
    m.room = math.floor(math.min(wide * scale + 8, (w or 260) / 2) + 0.5)
    m.gen, m.kind, m.scale, m.w, m.size = DMS.generation, kind, scale, w, size
    return m.room
end

-- Cuts a row whose bar is h high, or gives it back (nil). Blizzard sets its rows up on every refresh:
-- nothing happens then unless height or settings changed.
local cuts = setmetatable({}, { __mode = "k" })  -- entry -> its masks (Slant.Kit), and for which height
function DMS.CutRow(entry, h)
    local c, d = cuts[entry], DMS._deco[entry]
    local Slant = ns.OwnFramesModule.Slant
    if not h then
        if c and c.h then
            c.h = nil
            Slant.Undo(c.kit)
            d.lane:Hide()
            d.fill:Hide()
            d.lean = nil
            d.edge:SetWidth(cfg().edgeWidth or 3)
            d.hover:SetAllPoints(entry)
        end
        return
    end
    c = c or { kit = Slant.Kit(entry) }
    cuts[entry] = c
    if c.h == h and c.gen == DMS.generation then return end
    c.h, c.gen = h, DMS.generation
    local kit, bar = c.kit, entry.StatusBar
    -- Our fill reaches as far as Blizzard's and has the masks of the lane. In the game a mask that hung on
    -- the moving end left only the first bit of the fill, so that end stays straight.
    if not d.fill then
        d.fill = bar:CreateTexture(nil, "BORDER")
        d.fill:SetPoint("TOPLEFT", bar, "TOPLEFT")
        d.fill:SetPoint("BOTTOMRIGHT", bar:GetStatusBarTexture(), "BOTTOMRIGHT")
    end
    local file = DMS.FillFile(DMS.SettingsOf(entry))
    if c.file ~= file then
        c.file = file
        Slant.Cut(kit, {})  -- the picture goes on without a mask
        d.fill:SetTexture(file)
    end
    d.fill:Show()
    local ends = { Slant.Ends(kit, "bar", bar, h) }
    -- The colour edge follows the slant: a narrow strip that leans like the bar.
    d.lean = Slant.Lean(h)
    d.edge:SetWidth(d.lean + (cfg().edgeWidth or 3))
    d.hover:SetAllPoints(bar)
    Slant.Cut(kit, { [d.lane] = ends, [d.wash] = ends, [d.hover] = ends, [d.fill] = ends,
        [d.sheenTop] = ends, [d.sheenBottom] = ends, [d.edge] = { Slant.Ends(kit, "edge", d.edge, h) } })
end
