local _, ns = ...

-- Row skin for Blizzard's damage meter (DamageMeterEntryTemplate and its source/spell variants).
-- Rows live in ScrollBox pools and are reused, so every frame is hooked exactly once (weak set).
-- Blizzard feeds bars and texts with secret values: this file only calls setters on them and
-- never reads sizes, points, values or texts. No keys are written into Blizzard's frames, so the
-- meter's own code keeps running untainted.
local Theme = ns.Theme
local C = Theme.color

local DMS = {}
ns.DamageMeterSkin = DMS

local hooked = setmetatable({}, { __mode = "k" })
local lastColor = setmetatable({}, { __mode = "k" })

-- `role` from Theme.roles (DESIGN.md typography); a number keeps the old (size) form.
function DMS.Font(fs, role, color)
    if not fs then return end
    if type(role) == "number" then
        Theme:SetRole(fs, "label", color, role)
    else
        Theme:SetRole(fs, role, color)
    end
end

-- Settings of the meter skin (/bm meter). Blizzard's Edit Mode already covers size, bar height,
-- padding, transparency, class color on/off, spec icon and text size; these are the rest.
-- Since 02.12.2026 new profiles start with the Details look (DetailsLook.lua, read from the Details
-- profile template) laid over the values below; the values below are the look before, and stay the
-- fallback for the keys the Details look does not set. Stored profiles keep what they hold.
ns.Config:Register("meter", ns.MeterDetailsLook.Defaults({
    colorMode = "class",   -- class (Blizzard's class colors when wanted) | amber | series
    fill = 0.62,           -- share of the row color mixed into comb (DESIGN.md overlay: 62 %)
    edge = true,           -- left edge in the full row color
    sheen = true,          -- metal sheen on the fill (light top line, dark bottom line)
    self = "edge",         -- own row: off | edge (gold edge, lite name) | wash (gold wash) | both
    numberFont = "display", -- display (Anton) | body
    nameSize = 12.5, valueSize = 14, outline = true,
    -- Row designer (RowDesign.lua): off = Blizzard's row layout; on = BoroUI places icon, bar,
    -- name and value. Points are anchor points of the row, offsets in px.
    -- iconSet: spec (Blizzard) | class | circle | classic | color; nameMode: full | first.
    row = { on = false, icon = { show = true, side = "left", size = 0 }, bar = { mode = "full", h = 4, gap = 2 },
        name = { point = "LEFT", x = 4, y = 0 }, value = { point = "RIGHT", x = -4, y = 0 },
        iconSet = "spec", nameMode = "full" },
    -- The same for the breakdown's spell rows (added 01.12.2026).
    spellRow = { on = false, icon = { show = true, side = "left", size = 0 }, bar = { mode = "full", h = 4, gap = 2 },
        name = { point = "LEFT", x = 4, y = 0 }, value = { point = "RIGHT", x = -4, y = 0 } },
    header = "dark",       -- dark | clear
    titleSize = 15,
    border = true,         -- hairline ring around the window
    link = {},             -- [2], [3]: below | above | right | left | nil (Link.lua)
    linkGap = 0,
    corner = false,
    barRound = false,      -- rounded bar ends (fill and lane), wish 01.12.2026
    cardAlpha = 1,         -- the window's background on top of Edit Mode's transparency        -- window 1 bottom right above the micro menu (DamageMeterSkin.lua)
    -- Added 30.11.2026 (wish: more settings for every element):
    barTexture = "flat",   -- flat | gradient | a LibSharedMedia status bar
    laneAlpha = 1,         -- the lane (track) under the fill
    edgeWidth = 3,
    nameFont = "body", nameColor = "text",       -- body | display | font key; text | row
    valueFont = nil, valueColor = "white",       -- valueFont nil: numberFont decides; white | gold | row
    textEdge = nil,        -- outline | thick | shadow | none (nil: from the old `outline` switch)
    headerAlpha = 0.96, titleFont = "display", sessionPill = true,
    windowBg = "comb",     -- comb | pitch (style "flat")
    -- Window style (redesign 01.12.2026: "passt so nicht ins BoroUI"): card = a BoroUI card with
    -- gradient, light edge and soft shadow, the head a light band, the head buttons on control
    -- plates; flat = the earlier flat colour.
    chrome = "card",
    borderColor = "hair",  -- hair | accent
    breakdownAlpha = 0.95,
    -- Added 30.11.2026 (Visibility.lua): always | combat | group | fade; dimmed alpha; head always | hover.
    visibility = "always", fadeAlpha = 0.35, headMode = "always",
    -- Added 02.12.2026 (BlizzLayout.lua): Blizzard's own meter settings may be written from BoroUI's
    -- page into Blizzard's active Edit Mode layout. Off by default, per profile.
    blizzWrite = false,
    -- Added 01.12.2026 (wish: more ways to make the meter nicer):
    lightCap = 0.55,       -- brightness limit of the fill (light class colours); 1 = off
    laneColor = "comb",    -- comb | pitch | row (the row colour, faint)
    iconStyle = "frame",   -- frame (slot with hairline) | round (circle with a metal ring) | plain | hide
    headLine = "hair",     -- line under the head: hair | accent | none
    -- Breakdown (spell rows beside the meter), added 01.12.2026; nil = like the meter.
    bdBg = "card",         -- card (metal lift) | comb | pitch
    bdBorder = "hair",     -- hair | accent | none
    bdShadow = true,
    bdColorMode = nil,     -- nil (like the meter) | class | amber | series
    bdNameSize = nil, bdValueSize = nil,
    bdIconStyle = nil,     -- nil | frame | plain | hide
    bdBarTexture = nil,    -- nil | flat | gradient | fade | LibSharedMedia
}))

local function cfg() return ns.Config:Get("meter") end
DMS.Config = cfg

-- Spell rows of the breakdown read their own settings where set, the meter's otherwise. One
-- view table, no allocation per paint.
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

-- A row's fill is its color mixed into comb (opaque).
function DMS.Mix(c, share)
    local mix = share or cfg().fill
    local base = C.comb
    return {
        c[1] * mix + base[1] * (1 - mix),
        c[2] * mix + base[2] * (1 - mix),
        c[3] * mix + base[3] * (1 - mix),
    }
end

-- Flat panel from two textures on `owner`, placed relative to `anchor`. Regions instead of a
-- backdrop frame: they sit under the owner's children and need no frame-level juggling.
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

-- Post-hook of UpdateStyle: Blizzard re-sets the track atlas and its anchors there on every
-- style, icon or suppress-icon change, so the track is redone each time.
local function restyle(entry)
    local bar = entry.StatusBar
    local track = bar.Background
    -- The lane (Bahn): comb, opaque by default, so the row reads as one plate with its fill on it.
    local p = cfg().laneColor == "pitch" and C.pitch or C.comb
    local round = cfg().barRound and Theme.shape[5]
    if round then
        -- Rounded lane: the same round shape, tinted.
        track:SetTexture(round.fill)
        track:SetTextureSliceMargins(round.margin, round.margin, round.margin, round.margin)
        track:SetTextureSliceMode(Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0)
        track:SetVertexColor(p[1], p[2], p[3], cfg().laneAlpha or 1)
    else
        track:SetTextureSliceMargins(0, 0, 0, 0)
        track:SetVertexColor(1, 1, 1, 1)
        track:SetColorTexture(p[1], p[2], p[3], cfg().laneAlpha or 1)
    end
    track:ClearAllPoints()
    track:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
    if cfg().laneColor == "row" and DMS.PaintLane then DMS.PaintLane(entry) end
    -- BoroUI's own row layout over Blizzard's (RowDesign.lua); the breakdown has its own.
    if DMS.ApplyRowDesign then DMS.ApplyRowDesign(entry) end
end

-- Post-hook of SetStatusBarColor. `color` is one of Blizzard's color tables, picked from
-- non-secret fields (classFilename, sourceDisplayType). In "class" mode Blizzard's class colors
-- stay when the player turned them on in Edit Mode; a row without its own color is amber
-- (DESIGN.md: "Balkenfüllung ohne eigene Farbe"). Enemies keep the signal red in every mode.
local plain = ns.IsPlain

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
    if color == DAMAGE_METER_STATUS_BAR_CREATURE_COLOR then return Theme.seriesRest end
    if not entry.isClassColorDesired or color == DAMAGE_METER_STATUS_BAR_DEFAULT_COLOR or not color then
        return C.amber
    end
    local r, g, b = color:GetRGB()
    return { r, g, b }
end

local deco = setmetatable({}, { __mode = "k" })  -- entry -> our regions

local function isSelf(entry)
    local v = entry.isLocalPlayer
    return plain(v) and v == true
end

local function line(bar, layer)
    local t = bar:CreateTexture(nil, layer)
    t:SetTexture(Theme.bar)
    return t
end

local function textEdge(o)
    if o.textEdge then return o.textEdge end
    -- A string in the old switch: the default of new profiles (DetailsLook.lua, Look.Defaults).
    if type(o.outline) == "string" then return o.outline end
    return o.outline == false and "none" or "outline"
end
DMS.TextEdge = textEdge

local function face(key, fallback)
    if key == nil then return fallback end
    return ns.Look and ns.Look:FontPath(key) or fallback
end

-- Font and outline of one of the row's two texts (no table per paint).
local function rowFont(fs, file, size, e, edgeMode, flags)
    if e and e.outline then
        Theme:ApplyOutline(fs, file, size, e.outline)
    elseif ns.Look and ns.Look.OutlineSpec(edgeMode) then
        -- The page's outline is a key of Look.OUTLINE_LIST (02.12.2026); the older four are in it
        -- and look as before (outline, thick: no shadow; shadow: 1 px; none: neither).
        Theme:ApplyOutline(fs, file, size, edgeMode)
    else
        fs:SetFont(file, size, flags)
        fs:SetShadowOffset(0, 0)
    end
end

local function paint(entry, color)
    local d = deco[entry]
    if not d then return end
    local o = settingsOf(entry)
    local c = pick(entry, color)
    local m = DMS.Mix(c)
    -- Light row colours (priest white, rogue yellow) left white text unreadable on the fill
    -- (tested 30.11.2026). The fill is held below a brightness that keeps light text legible.
    local lum = 0.299 * m[1] + 0.587 * m[2] + 0.114 * m[3]
    local cap = o.lightCap or 0.55
    if cap < 1 and lum > cap then
        local k = cap / lum
        m = { m[1] * k, m[2] * k, m[3] * k }
    end
    -- The fill: texture (flat, gradient or LibSharedMedia) on Blizzard's own fill texture object,
    -- so its anchors and our sheen lines stay; gradient = lighter top, darker foot.
    local fill = entry.StatusBar:GetStatusBarTexture()
    local tex = ns.Look and ns.Look:BarPath(o.barTexture) or Theme.bar
    -- Rounded ends: the fill takes BoroUI's round shape as a nine-slice (the ends keep their curve
    -- whatever the length; the colour and gradient go on top as before).
    local round = o.barRound and Theme.shape[5]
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
    d.sheenTop:SetShown(o.sheen and not round)
    d.sheenBottom:SetShown(o.sheen and not round)
    if o.barTexture == "fade" or o.barTexture == "gradient" then
        -- Colour objects kept per row (no new objects per paint).
        d.c1 = d.c1 or CreateColor(0, 0, 0, 1)
        d.c2 = d.c2 or CreateColor(0, 0, 0, 1)
    end
    if o.barTexture == "fade" then
        -- Runs out to the right: full colour at the start, a trace at the far end.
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
        fill:SetVertexColor(m[1], m[2], m[3])  -- sets every vertex: also undoes a gradient
    end
    d.edge:SetWidth(o.edgeWidth or 3)
    if o.laneColor == "row" then
        local lane = DMS.Mix(c, 0.22)
        if o.barRound then
            entry.StatusBar.Background:SetVertexColor(lane[1], lane[2], lane[3], o.laneAlpha or 1)
        else
            entry.StatusBar.Background:SetColorTexture(lane[1], lane[2], lane[3], o.laneAlpha or 1)
        end
    end
    if d.iconFrame then
        local style = o.iconStyle or "frame"
        -- The row designer may hide the symbol too (its dot, the Details look); then it stays hidden.
        local r = DMS.LayoutOf and DMS.LayoutOf(entry)
        local off = r and r.on and type(r.icon) == "table" and r.icon.show == false
        d.iconFrame:SetAlpha((style == "hide" or off) and 0 or 1)
        if d.iconPlate then d.iconPlate:SetShown(style == "frame") end
        DMS.RoundIcon(d, style == "round")
    end

    local me = isSelf(entry) and o.self ~= "off"
    local goldEdge = me and (o.self == "edge" or o.self == "both")
    local edgeColor = goldEdge and C.gold or c
    d.edge:SetVertexColor(edgeColor[1], edgeColor[2], edgeColor[3], 1)
    d.edge:SetShown(o.edge or goldEdge)
    d.wash:SetShown(me and (o.self == "wash" or o.self == "both"))
    d.sheenTop:SetShown(o.sheen and not o.barRound)
    d.sheenBottom:SetShown(o.sheen and not o.barRound)

    -- Fonts: names in the text face (semibold) by default, values in Anton or in the text face;
    -- each with its own face and ink. Ink "row" is the row colour lifted towards white.
    local bar = entry.StatusBar
    local edgeMode = textEdge(o)
    local flags = (edgeMode == "outline" and "OUTLINE") or (edgeMode == "thick" and "THICKOUTLINE") or ""
    -- One table per row for the lifted colour, reused (paint runs for every row in combat).
    local lifted = d.lifted
    if not lifted then
        lifted = {}
        d.lifted = lifted
    end
    lifted[1], lifted[2], lifted[3] = c[1] + (1 - c[1]) * 0.35, c[2] + (1 - c[2]) * 0.35, c[3] + (1 - c[3]) * 0.35
    local nameInk = goldEdge and C.lite or (o.nameColor == "row" and lifted) or C.text
    -- Font and outline per text from the row designer (RowDesign.lua, wish 02.12.2026): only
    -- SetFont and the shadow on Blizzard's font strings, never their text or values.
    local lay = DMS.LayoutOf and DMS.LayoutOf(entry)
    local ne, ve = lay and lay.name, lay and lay.value
    Theme:SetRole(bar.Name, "labelBold", nameInk, o.nameSize)
    local nameFile = face((ne and ne.font) or o.nameFont, Theme.bodyBold)
    local valueInk = (o.valueColor == "gold" and C.gold) or (o.valueColor == "row" and lifted) or C.inkHi
    Theme:SetRole(bar.Value, "value", valueInk, o.valueSize)
    local valueFace = (ve and ve.font) or o.valueFont or (o.numberFont == "body" and "body" or "display")
    local valueFile = face(valueFace, Theme.display)
    rowFont(bar.Name, nameFile, o.nameSize, ne, edgeMode, flags)
    rowFont(bar.Value, valueFile, o.valueSize, ve, edgeMode, flags)
end

local function recolor(entry, color)
    -- Blizzard skips SetVertexColor when the color did not change; then ours is still in place.
    if lastColor[entry] == color then return end
    lastColor[entry] = color
    paint(entry, color)
end

-- Lane in the row colour after Blizzard re-set the track (UpdateStyle).
function DMS.PaintLane(entry)
    if not deco[entry] then return end
    local lane = DMS.Mix(pick(entry, entry.statusBarColor), 0.22)
    entry.StatusBar.Background:SetColorTexture(lane[1], lane[2], lane[3], cfg().laneAlpha or 1)
end

-- After every Init (pooled rows change their source) the own-row state may have changed.
-- Blizzard calls Init for every visible row on each session update (several times a second in
-- combat). Repainting is only needed when what paint reads has changed: the row colour, "is it
-- me", the place (series colours) or the settings (performance review 01.12.2026).
local sig = setmetatable({}, { __mode = "k" })
local generation = 0
function DMS.SettingsChanged() generation = generation + 1 end
local function reinit(entry)
    -- Icon set and short name (RowDesign.lua): Init re-sets both on every call.
    if DMS.ApplyIdentity and not spellRows[entry] then DMS.ApplyIdentity(entry) end
    local col = entry.statusBarColor
    local idx = entry.index
    if (col ~= nil and ns.IsSecret(col)) or (idx ~= nil and ns.IsSecret(idx)) then paint(entry, col) return end
    local me = isSelf(entry)
    -- The place only decides the colour in the mode "series": elsewhere a change of place alone
    -- needs no repaint.
    if settingsOf(entry).colorMode ~= "series" then idx = nil end
    local s = sig[entry]
    if s and s[1] == col and s[2] == me and s[3] == idx and s[4] == generation then return end
    s = s or {}
    s[1], s[2], s[3], s[4] = col, me, idx, generation
    sig[entry] = s
    paint(entry, col)
end

-- Breakdown rows (DamageMeterSpellEntryMixin.Init) come through here.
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
    -- The shadow edge is only ever shown/hidden and alpha-set by Blizzard, never re-textured.
    bar.BackgroundEdge:SetTexture(nil)
    local d = {}
    -- Left edge, anchored to the bar (constant size).
    d.edge = line(bar, "OVERLAY")
    d.edge:SetWidth(3)
    d.edge:SetPoint("TOPLEFT", bar, "TOPLEFT")
    d.edge:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT")
    -- Gold wash over the own row (--pick-wash: from the left, fading to the right).
    d.wash = line(bar, "ARTWORK")
    d.wash:SetAllPoints(bar)
    d.wash:SetGradient("HORIZONTAL", CreateColor(0.878, 0.651, 0.290, 0.18), CreateColor(0.878, 0.651, 0.290, 0.045))
    -- Metal sheen on the fill (--fill-tex-kompakt). Anchored to the fill, whose size Blizzard sets
    -- from secret values: these regions inherit the secret aspect, we never read them.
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
    deco[entry] = d

    -- Class / spell icon as a Borometer slot: cropped, on pitch with a hairline.
    local iconFrame = ns.Skin.IsWidget(entry.Icon) and entry.Icon or nil
    local icon = iconFrame and ns.Skin.IsWidget(iconFrame.Icon) and iconFrame.Icon or nil
    if icon and type(icon.SetTexCoord) == "function" then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        d.iconPlate = Theme:Plate(iconFrame, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
        d.iconFrame = iconFrame
        d.icon = icon
    end

    hooksecurefunc(entry, "UpdateStyle", restyle)
    -- The row height comes from Edit Mode; an automatic icon size follows it.
    if type(entry.SetBarHeight) == "function" then hooksecurefunc(entry, "SetBarHeight", restyle) end
    hooksecurefunc(entry, "SetStatusBarColor", recolor)
    if type(entry.Init) == "function" then hooksecurefunc(entry, "Init", reinit) end

    restyle(entry)
    -- The new bar texture may come back white, and Blizzard only recolors on a change.
    local color = entry.statusBarColor
    lastColor[entry] = color
    paint(entry, color)
end

-- Round icon (wish 01.12.2026, a picture of a round-icon meter): the icon cut to a circle by a
-- mask, on a metal ring (two circles behind it: a light rim and a dark gap). Made on first use.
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

-- Re-applies the settings to every skinned row (options panel).
function DMS.ApplyRows()
    DMS.SettingsChanged()
    for entry in pairs(hooked) do
        restyle(entry)
        if DMS.ApplyIdentity and not spellRows[entry] then DMS.ApplyIdentity(entry, true) end
        paint(entry, entry.statusBarColor)
    end
end

-- Exposed for tests only.
DMS._hooked = hooked
DMS._deco = deco

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf:Site("Meter", "Meter-Zeile malen", function() return paint end, function(fn) paint = fn end)
ns.Perf:Field("Meter", "Meter-Zeile Name/Symbol", DMS, "ApplyIdentity")
ns.Perf:Field("Meter", "Meter-Zeile bauen", DMS, "SkinEntry")
