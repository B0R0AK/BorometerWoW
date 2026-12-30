local _, ns = ...

-- Row skin for Blizzard's damage meter. Rows are pooled: hook each once. Secret values: only call
-- setters, never read; taint: no keys in Blizzard's frames.
local Theme = ns.Theme
local C = Theme.color

local DMS = {}
ns.DamageMeterSkin = DMS

local hooked = setmetatable({}, { __mode = "k" })
local lastColor = setmetatable({}, { __mode = "k" })

-- `role` from Theme.roles; a number is a size.
function DMS.Font(fs, role, color)
    if not fs then return end
    if type(role) == "number" then
        Theme:SetRole(fs, "label", color, role)
    else
        Theme:SetRole(fs, role, color)
    end
end

-- Meter skin settings; new profiles start with the Details look laid over these.
ns.Config:Register("meter", ns.MeterDetailsLook.Defaults({
    colorMode = "class",   -- class (Blizzard's class colors when wanted) | amber | series
    fill = 0.62,           -- share of the row color mixed into comb (DESIGN.md overlay: 62 %)
    edge = true,           -- left edge in the full row color
    sheen = true,          -- metal sheen on the fill (light top line, dark bottom line)
    self = "edge",         -- own row: off | edge (gold edge, lite name) | wash (gold wash) | both
    selfGold = false,      -- cut rows (design "Plakat"): the own bar in gold
    numberFont = "display", -- display (Anton) | body
    nameSize = 12.5, valueSize = 14, outline = true,
    -- Row designer: off = Blizzard's layout; points are anchor points of the row, offsets in px.
    barCut = false,        -- bars cut at a slant (Poster.lua); needs the own row layout below
    row = { on = false, icon = { show = true, side = "left", size = 0 }, bar = { mode = "full", h = 4, gap = 2 },
        name = { point = "LEFT", x = 4, y = 0 }, value = { point = "RIGHT", x = -4, y = 0 },
        iconSet = "spec", nameMode = "full" },
    -- The same for the breakdown's spell rows.
    spellRow = { on = false, icon = { show = true, side = "left", size = 0 }, bar = { mode = "full", h = 4, gap = 2 },
        name = { point = "LEFT", x = 4, y = 0 }, value = { point = "RIGHT", x = -4, y = 0 } },
    header = "theme",      -- theme | dark | clear
    titleSize = 15,
    border = true,         -- hairline ring around the window
    link = {},             -- [2], [3]: below | above | right | left | nil (Link.lua)
    linkGap = 0,
    corner = false,
    barRound = false,      -- rounded bar ends (fill and lane), wish 01.12.2026
    cardAlpha = 1,         -- the window's background on top of Edit Mode's transparency        -- window 1 bottom right above the micro menu (DamageMeterSkin.lua)
    barTexture = "flat",   -- flat | gradient | a LibSharedMedia status bar
    laneAlpha = 1,         -- the lane (track) under the fill
    edgeWidth = 3,
    nameFont = "body", nameColor = "text",       -- body | display | font key; text | row
    valueFont = nil, valueColor = "white",       -- valueFont nil: numberFont decides; white | gold | row
    textEdge = nil,        -- outline | thick | shadow | none (nil: from the old `outline` switch)
    headerAlpha = 0.96, titleFont = "display", sessionPill = true,
    headButtons = 1,       -- opacity of the buttons in the head (settings, minimize, arrow)
    timer = true,          -- show the fight's time in the head
    titleColor = "text",   -- text | dim | accent
    showGear = true, showMinimize = true, showArrow = true,  -- false hides the button; it still takes clicks
    hover = false,         -- lighten the row under the mouse
    rank = true,           -- place number before the name ("1. Name")
    win = {},              -- [2], [3]: own head and frame settings of that window
    windowBg = "comb",     -- comb | pitch (style "flat")
    -- Window style: card | flat.
    chrome = "card",
    borderColor = "hair",  -- hair | accent
    breakdownAlpha = 0.95,
    -- Visibility: always | combat | group | fade; head always | hover.
    visibility = "always", fadeAlpha = 0.35, headMode = "always",
    -- BoroUI may write Blizzard's Edit Mode layout; off by default.
    blizzWrite = false,
    lightCap = 0.55,       -- brightness limit of the fill (light class colours); 1 = off
    laneColor = "comb",    -- comb | pitch | row (the row colour, faint)
    iconStyle = "frame",   -- frame (slot with hairline) | round (circle with a metal ring) | plain | hide
    headLine = "hair",     -- line under the head: hair | accent | none
    -- Breakdown; nil = like the meter.
    bdHead = false,        -- head with name, kind and sum (Breakdown.lua)
    bdBg = "card",         -- card (metal lift) | comb | pitch | clear (no box)
    bdBorder = "hair",     -- hair | accent | none
    bdShadow = true,
    bdColorMode = nil,     -- nil (like the meter) | class | amber | series | bronze
    bdNameSize = nil, bdValueSize = nil,
    bdIconStyle = nil,     -- nil | frame | plain | hide
    bdBarTexture = nil,    -- nil | flat | gradient | fade | LibSharedMedia
}))

local function cfg() return ns.Config:Get("meter") end
DMS.Config = cfg

-- Spell rows read their own settings where set, the meter's otherwise.
local spellRows = setmetatable({}, { __mode = "k" })
local BD_KEYS = { colorMode = "bdColorMode", nameSize = "bdNameSize", valueSize = "bdValueSize",
    iconStyle = "bdIconStyle", barTexture = "bdBarTexture" }
local bdView = setmetatable({}, { __index = function(_, k)
    local o = cfg()
    local own = BD_KEYS[k]
    if own and o[own] ~= nil then return o[own] end
    return o[k]
end })
local function settingsOf(entry) return spellRows[entry] and bdView or cfg() end
function DMS.IsSpellRow(entry) return spellRows[entry] == true end

-- Mixes a colour into comb (opaque).
function DMS.Mix(c, share)
    local mix = share or cfg().fill
    local base = C.comb
    return {
        c[1] * mix + base[1] * (1 - mix),
        c[2] * mix + base[2] * (1 - mix),
        c[3] * mix + base[3] * (1 - mix),
    }
end

-- Flat panel from two textures on `owner`, placed relative to `anchor`.
function DMS.Box(owner, anchor, left, top, right, bottom, fill, alpha)
    local r = C.ridge
    local edge = owner:CreateTexture(nil, "BACKGROUND", nil, 1)
    edge:SetColorTexture(r[1], r[2], r[3], 1)
    edge:SetPoint("TOPLEFT", anchor, "TOPLEFT", left, top)
    edge:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", right, bottom)
    local bg = owner:CreateTexture(nil, "BACKGROUND", nil, 2)
    bg:SetColorTexture(fill[1], fill[2], fill[3], alpha or 1)
    bg:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
    return edge, bg
end

function DMS.Tint(texture, color, desaturate)
    if not texture then return end
    if desaturate then texture:SetDesaturated(true) end
    texture:SetVertexColor(color[1], color[2], color[3])
end

local deco = setmetatable({}, { __mode = "k" })  -- entry -> our regions

local function line(bar, layer)
    local t = bar:CreateTexture(nil, layer)
    t:SetTexture(Theme.bar)
    return t
end

local plain = ns.IsPlain
local function isSelf(entry)
    local v = entry.isLocalPlayer
    return plain(v) and v == true
end
-- The own row as a golden bar: only on a cut row.
local function isGold(entry) return cfg().selfGold == true and isSelf(entry) and DMS.IsCut(entry) end
-- Do the texts stand on the bar? On a golden one the name is dark then.
local function onBar(entry) return DMS.LayoutOf(entry).bar.mode == "full" end

-- Paints the lane under the fill. A cut row shows a lane of our own: Blizzard gives its track a new
-- picture all the time, and a mask (it cuts a texture into a shape) must not be in the way of that.
local function tintLane(entry, c)
    local track, a = entry.StatusBar.Background, cfg().laneAlpha or 1
    if DMS.IsCut(entry) then
        local d = deco[entry]
        -- A short golden bar leaves the dark name on its lane: dark gold keeps it readable.
        if isGold(entry) and onBar(entry) then c, a = DMS.Mix(C.gold, 0.66), 1 end
        if not d.lane then
            d.lane = line(entry.StatusBar, "BACKGROUND")
            d.lane:SetAllPoints(entry.StatusBar)
        end
        track:SetColorTexture(0, 0, 0, 0)
        d.lane:SetVertexColor(c[1], c[2], c[3], a)
        d.lane:Show()
    elseif cfg().barRound then
        track:SetVertexColor(c[1], c[2], c[3], a)
    else
        track:SetColorTexture(c[1], c[2], c[3], a)
    end
end

-- Colour of the lane, without the row's own.
local function laneInk() return cfg().laneColor == "pitch" and C.pitch or C.comb end

-- Post-hook of UpdateStyle: Blizzard re-sets the track there, so it is redone each time.
local function restyle(entry)
    local bar = entry.StatusBar
    local track = bar.Background
    local round = cfg().barRound and not DMS.IsCut(entry) and Theme.shape[5]
    if round then
        -- Rounded lane.
        track:SetTexture(round.fill)
        track:SetTextureSliceMargins(round.margin, round.margin, round.margin, round.margin)
        track:SetTextureSliceMode(Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0)
    else
        track:SetTextureSliceMargins(0, 0, 0, 0)
        track:SetVertexColor(1, 1, 1, 1)
    end
    tintLane(entry, laneInk())
    track:ClearAllPoints()
    track:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    if cfg().laneColor == "row" and DMS.PaintLane then DMS.PaintLane(entry) end
    -- BoroUI's own row layout on top.
    if DMS.ApplyRowDesign then DMS.ApplyRowDesign(entry) end
end

-- Post-hook of SetStatusBarColor; `color` comes from non-secret fields. Rows without a colour are
-- amber, enemies stay red.
local function pick(entry, color)
    if color == DAMAGE_METER_STATUS_BAR_ENEMY_COLOR then return C.neg end
    local mode = settingsOf(entry).colorMode
    if mode == "series" then
        local i = entry.index
        if plain(i) and type(i) == "number" and i >= 1 then
            return Theme.series[(math.floor(i) - 1) % #Theme.series + 1]
        end
        return Theme.seriesRest
    end
    if mode == "amber" then return C.amber end
    -- The game does not name a spell's school, so all spells share one quiet colour.
    if mode == "bronze" then return C.deep end
    -- The own row is never grey.
    if color == DAMAGE_METER_STATUS_BAR_CREATURE_COLOR then return isSelf(entry) and C.amber or Theme.seriesRest end
    if not entry.isClassColorDesired or color == DAMAGE_METER_STATUS_BAR_DEFAULT_COLOR or not color then
        return C.amber
    end
    local r, g, b = color:GetRGB()
    return { r, g, b }
end

local function textEdge(o)
    if o.textEdge then return o.textEdge end
    -- A string in the old switch names the outline.
    if type(o.outline) == "string" then return o.outline end
    return o.outline == false and "none" or "outline"
end
DMS.TextEdge = textEdge

local function face(key, fallback)
    if key == nil then return fallback end
    if key == "caps" then return Theme.caps end  -- a font whose small letters look like capitals
    return ns.Look and ns.Look:FontPath(key) or fallback
end

-- Font file of the numbers. ve: the value's own settings in the row layout.
function DMS.ValueFile(o, ve)
    return face((ve and ve.font) or o.valueFont or (o.numberFont == "body" and "body" or "display"), Theme.display)
end
function DMS.SettingsOf(entry) return settingsOf(entry) end

-- Font and outline of one row text.
local function rowFont(fs, file, size, e, edgeMode, flags)
    if e and e.outline then
        Theme:ApplyOutline(fs, file, size, e.outline)
    elseif ns.Look and ns.Look.OutlineSpec(edgeMode) then
        Theme:ApplyOutline(fs, file, size, edgeMode)
    else
        fs:SetFont(file, size, flags)
        fs:SetShadowOffset(0, 0)
    end
end

-- Picture of the fill. "gradient" is painted as a colour gradient: it needs the plain one.
function DMS.FillFile(o)
    return o.barTexture ~= "gradient" and ns.Look and ns.Look:BarPath(o.barTexture) or Theme.bar
end

local function paint(entry, color)
    local d = deco[entry]
    if not d then return end
    local o = settingsOf(entry)
    local c = pick(entry, color)
    local m = DMS.Mix(c, c == C.deep and 1 or nil)
    -- Keep the fill dark enough for light text.
    local lum = 0.299 * m[1] + 0.587 * m[2] + 0.114 * m[3]
    local cap = o.lightCap or 0.55
    if cap < 1 and lum > cap then
        local k = cap / lum
        m = { m[1] * k, m[2] * k, m[3] * k }
    end
    -- Fill texture on Blizzard's own fill object, so its anchors stay.
    local fill = entry.StatusBar:GetStatusBarTexture()
    local tex = DMS.FillFile(o)
    -- Rounded ends: BoroUI's round shape as a nine-slice.
    local round = o.barRound and not DMS.IsCut(entry) and Theme.shape[5]
    if round then tex = round.fill end
    if d.tex ~= tex then
        fill:SetTexture(tex)
        if round then
            fill:SetTextureSliceMargins(round.margin, round.margin, round.margin, round.margin)
            fill:SetTextureSliceMode(Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0)
        elseif d.round5 then
            fill:SetTextureSliceMargins(0, 0, 0, 0)
        end
        d.round5 = round and true or nil
        d.tex = tex
    end
    -- A cut row shows a fill of our own (Poster.lua); Blizzard's only moves its end.
    if d.lean then
        fill:SetVertexColor(0, 0, 0, 0)
        fill = d.fill
    end
    local gold = isGold(entry)
    if gold ~= (d.gold or false) then
        d.gold = gold
        tintLane(entry, laneInk())
    end
    d.sheenTop:SetShown(o.sheen and not round)
    d.sheenBottom:SetShown(o.sheen and not round)
    if gold or o.barTexture == "fade" or o.barTexture == "gradient" then
        -- Colour objects kept per row.
        d.c1 = d.c1 or CreateColor(0, 0, 0, 1)
        d.c2 = d.c2 or CreateColor(0, 0, 0, 1)
    end
    if gold then
        fill:SetVertexColor(1, 1, 1, 1)
        d.c1:SetRGBA(C.gold[1], C.gold[2], C.gold[3], 1)
        d.c2:SetRGBA(C.lite[1], C.lite[2], C.lite[3], 1)
        fill:SetGradient("HORIZONTAL", d.c1, d.c2)
    elseif o.barTexture == "fade" then
        -- Fades out to the right.
        fill:SetVertexColor(1, 1, 1, 1)
        d.c1:SetRGBA(m[1], m[2], m[3], 1)
        d.c2:SetRGBA(m[1], m[2], m[3], 0.2)
        fill:SetGradient("HORIZONTAL", d.c1, d.c2)
    elseif o.barTexture == "gradient" then
        fill:SetVertexColor(1, 1, 1, 1)
        d.c1:SetRGBA(m[1] * 0.72, m[2] * 0.72, m[3] * 0.72, 1)
        d.c2:SetRGBA(math.min(1, m[1] * 1.18), math.min(1, m[2] * 1.18), math.min(1, m[3] * 1.18), 1)
        fill:SetGradient("VERTICAL", d.c1, d.c2)
    else
        fill:SetVertexColor(m[1], m[2], m[3], 1)  -- sets every vertex: also undoes a gradient
    end
    d.edge:SetWidth((d.lean or 0) + (o.edgeWidth or 3))
    if o.laneColor == "row" then tintLane(entry, DMS.Mix(c, 0.22)) end
    if d.iconFrame then
        local style = o.iconStyle or "frame"
        -- The row designer may hide the symbol; then it stays hidden.
        local r = DMS.LayoutOf and DMS.LayoutOf(entry)
        local off = r and r.on and type(r.icon) == "table" and r.icon.show == false
        d.iconFrame:SetAlpha((style == "hide" or off) and 0 or 1)
        if d.iconPlate then d.iconPlate:SetShown(style == "frame" and not d.slant) end
        DMS.RoundIcon(d, style == "round" and not d.slant)
    end

    local me = isSelf(entry) and o.self ~= "off"
    local goldEdge = me and (o.self == "edge" or o.self == "both")
    local edgeColor = goldEdge and C.gold or c
    d.edge:SetVertexColor(edgeColor[1], edgeColor[2], edgeColor[3], 1)
    d.edge:SetShown(o.edge or goldEdge)
    d.wash:SetShown(me and (o.self == "wash" or o.self == "both"))

    -- Fonts and inks of name and value.
    local bar = entry.StatusBar
    local edgeMode = textEdge(o)
    local flags = (edgeMode == "outline" and "OUTLINE") or (edgeMode == "thick" and "THICKOUTLINE") or ""
    -- One reused table per row for the lifted colour.
    local lifted = d.lifted
    if not lifted then
        lifted = {}
        d.lifted = lifted
    end
    lifted[1], lifted[2], lifted[3] = c[1] + (1 - c[1]) * 0.35, c[2] + (1 - c[2]) * 0.35, c[3] + (1 - c[3]) * 0.35
    -- Names in the row colour keep it on the own row too.
    local nameInk = (o.nameColor == "row" and lifted) or (goldEdge and C.lite) or C.text
    local dark = gold and onBar(entry)
    if dark then nameInk = C.pitch end
    -- Font and outline per text from the row designer; never touches text or values.
    local lay = DMS.LayoutOf and DMS.LayoutOf(entry)
    local ne, ve = lay and lay.name, lay and lay.value
    -- A cut row caps the sizes (RowDesign.lua).
    local cap = d.fit or math.huge
    local nameSize, valueSize = math.min(o.nameSize, cap), math.min(o.valueSize, cap)
    Theme:SetRole(bar.Name, "labelBold", nameInk, nameSize)
    local nameFile = face((ne and ne.font) or o.nameFont, Theme.bodyBold)
    local valueInk = (o.valueColor == "gold" and C.gold) or (o.valueColor == "row" and lifted) or C.inkHi
    -- A number on the golden bar itself is light, gold on gold could not be read.
    if dark and not (ve and ve.beside) then valueInk = C.text end
    Theme:SetRole(bar.Value, "value", valueInk, valueSize)
    rowFont(bar.Name, nameFile, nameSize, not dark and ne or nil, dark and "none" or edgeMode, dark and "" or flags)
    rowFont(bar.Value, DMS.ValueFile(o, ve), valueSize, ve, edgeMode, flags)
    if d.small then rowFont(d.small, Theme.body, DMS.SmallSize(valueSize), nil, edgeMode, flags) end
end

local function recolor(entry, color)
    -- Blizzard skips SetVertexColor when the colour did not change.
    if lastColor[entry] == color then return end
    lastColor[entry] = color
    paint(entry, color)
end

-- Paints a sample row of the designer.
function DMS.PaintRow(entry) paint(entry, entry.statusBarColor) end

-- Lane in the row colour after Blizzard re-set the track.
function DMS.PaintLane(entry)
    if deco[entry] then tintLane(entry, DMS.Mix(pick(entry, entry.statusBarColor), 0.22)) end
end

-- After Init: repaint only when colour, own row, place (series) or settings changed.
local sig = setmetatable({}, { __mode = "k" })
DMS.generation = 0
function DMS.SettingsChanged() DMS.generation = DMS.generation + 1 end
local function reinit(entry)
    -- Init re-sets icon and name on every call.
    if DMS.ApplyIdentity and not spellRows[entry] then DMS.ApplyIdentity(entry) end
    DMS.SplitValue(entry)
    local col = entry.statusBarColor
    local idx = entry.index
    if (col ~= nil and ns.IsSecret(col)) or (idx ~= nil and ns.IsSecret(idx)) then paint(entry, col) return end
    local me = isSelf(entry)
    -- The place only matters in the mode "series".
    if settingsOf(entry).colorMode ~= "series" then idx = nil end
    local s = sig[entry]
    if s and s[1] == col and s[2] == me and s[3] == idx and s[4] == DMS.generation then return end
    s = s or {}
    s[1], s[2], s[3], s[4] = col, me, idx, DMS.generation
    sig[entry] = s
    paint(entry, col)
end

-- Entry point for breakdown rows.
function DMS.SkinSpellEntry(entry)
    if not entry then return end
    if not spellRows[entry] then
        spellRows[entry] = true
        if hooked[entry] then paint(entry, entry.statusBarColor) end
    end
    DMS.SkinEntry(entry)
end

function DMS.SkinEntry(entry)
    if not entry or hooked[entry] then return end
    local bar = entry.StatusBar
    if not bar then return end
    hooked[entry] = true

    bar:SetStatusBarTexture(Theme.bar)
    -- Hide Blizzard's shadow edge.
    bar.BackgroundEdge:SetTexture(nil)
    local d = {}
    -- Left edge.
    d.edge = line(bar, "OVERLAY")
    d.edge:SetWidth(3)
    d.edge:SetPoint("TOPLEFT", bar, "TOPLEFT")
    d.edge:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT")
    -- Gold wash over the own row.
    d.wash = line(bar, "ARTWORK")
    d.wash:SetAllPoints(bar)
    d.wash:SetGradient("HORIZONTAL", CreateColor(C.gold[1], C.gold[2], C.gold[3], 0.18),
        CreateColor(C.gold[1], C.gold[2], C.gold[3], 0.045))
    -- Sheen on the fill. Its size is secret: never read these regions.
    local fill = bar:GetStatusBarTexture()
    d.sheenTop = line(bar, "ARTWORK")
    d.sheenTop:SetVertexColor(1, 1, 1, 0.5)
    Theme:PixelLine(d.sheenTop, true)
    d.sheenTop:SetPoint("TOPLEFT", fill, "TOPLEFT")
    d.sheenTop:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    d.sheenBottom = line(bar, "ARTWORK")
    d.sheenBottom:SetVertexColor(0, 0, 0, 0.4)
    Theme:PixelLine(d.sheenBottom, true)
    d.sheenBottom:SetPoint("BOTTOMLEFT", fill, "BOTTOMLEFT")
    d.sheenBottom:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    -- A light veil over the row under the mouse. A "hook" runs our code after Blizzard's own.
    d.hover = line(bar, "OVERLAY")
    d.hover:SetAllPoints(entry)
    d.hover:SetVertexColor(1, 1, 1, 0.08)
    d.hover:Hide()
    entry:HookScript("OnEnter", function() d.hover:SetShown(cfg().hover == true) end)
    entry:HookScript("OnLeave", function() d.hover:Hide() end)
    deco[entry] = d

    -- Icon as a cropped slot with a hairline.
    local iconFrame = ns.Skin.IsWidget(entry.Icon) and entry.Icon or nil
    local icon = iconFrame and ns.Skin.IsWidget(iconFrame.Icon) and iconFrame.Icon or nil
    if icon and type(icon.SetTexCoord) == "function" then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        d.iconPlate = Theme:Plate(iconFrame, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
        d.iconFrame = iconFrame
        d.icon = icon
    end

    hooksecurefunc(entry, "UpdateStyle", restyle)
    -- An automatic icon size follows the row height.
    if type(entry.SetBarHeight) == "function" then hooksecurefunc(entry, "SetBarHeight", restyle) end
    hooksecurefunc(entry, "SetStatusBarColor", recolor)
    if type(entry.Init) == "function" then hooksecurefunc(entry, "Init", reinit) end
    -- Blizzard calls it right after Init, and it writes the whole text again.
    if type(entry.SetNumberDisplayType) == "function" then hooksecurefunc(entry, "SetNumberDisplayType", DMS.SplitValue) end

    restyle(entry)
    -- Recolour: Blizzard only recolours on a change.
    local color = entry.statusBarColor
    lastColor[entry] = color
    paint(entry, color)
end

-- Round icon: mask and metal ring, made on first use.
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
function DMS.RoundIcon(d, on)
    local frame, icon = d.iconFrame, d.icon
    if not (frame and icon) then return end
    if on and not d.round and type(frame.CreateMaskTexture) == "function" then
        local r = {}
        r.mask = frame:CreateMaskTexture()
        r.mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        r.mask:SetAllPoints(icon)
        r.rim = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
        r.rim:SetTexture(CIRCLE)
        r.rim:SetPoint("TOPLEFT", icon, "TOPLEFT", -3, 3)
        r.rim:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 3, -3)
        r.gap = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
        r.gap:SetTexture(CIRCLE)
        r.gap:SetPoint("TOPLEFT", icon, "TOPLEFT", -1, 1)
        r.gap:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 1, -1)
        d.round = r
    end
    local r = d.round
    if not r then return end
    if on ~= r.on then
        r.on = on
        if on then icon:AddMaskTexture(r.mask) else icon:RemoveMaskTexture(r.mask) end
    end
    local rim, gap = C.ctlEdgeHi, C.pitch
    r.rim:SetVertexColor(rim[1], rim[2], rim[3], 1)
    r.gap:SetVertexColor(gap[1], gap[2], gap[3], 1)
    r.rim:SetShown(on)
    r.gap:SetShown(on)
end

-- Re-applies the settings to every skinned row.
function DMS.ApplyRows()
    DMS.SettingsChanged()
    for entry in pairs(hooked) do
        restyle(entry)
        if DMS.ApplyIdentity and not spellRows[entry] then DMS.ApplyIdentity(entry, true) end
        DMS.SplitValue(entry)
        paint(entry, entry.statusBarColor)
    end
end

DMS._deco = deco  -- also for Poster.lua
DMS._hooked = hooked  -- tests only

-- /boro perf: measured only while the profiler runs.
ns.Perf:Site("Meter", "Meter-Zeile malen", function() return paint end, function(fn) paint = fn end)
ns.Perf:Field("Meter", "Meter-Zeile Name/Symbol", DMS, "ApplyIdentity")
ns.Perf:Field("Meter", "Meter-Zeile bauen", DMS, "SkinEntry")
