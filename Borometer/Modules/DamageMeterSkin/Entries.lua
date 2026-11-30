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
ns.Config:Register("meter", {
    colorMode = "class",   -- class (Blizzard's class colors when wanted) | amber | series
    fill = 0.62,           -- share of the row color mixed into comb (DESIGN.md overlay: 62 %)
    edge = true,           -- left edge in the full row color
    sheen = true,          -- metal sheen on the fill (light top line, dark bottom line)
    self = "edge",         -- own row: off | edge (gold edge, lite name) | wash (gold wash) | both
    numberFont = "display", -- display (Anton) | body
    nameSize = 12.5, valueSize = 14, outline = true,
    header = "dark",       -- dark | clear
    titleSize = 15,
    border = true,         -- hairline ring around the window
    link = {},             -- [2], [3]: below | above | right | left | nil (Link.lua)
    linkGap = 0,
})

local function cfg() return ns.Config:Get("meter") end
DMS.Config = cfg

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
    -- The lane (Bahn): opaque comb, so the row reads as one plate with its fill on it.
    local p = C.comb
    track:SetColorTexture(p[1], p[2], p[3], 1)
    track:ClearAllPoints()
    track:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
    track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
end

-- Post-hook of SetStatusBarColor. `color` is one of Blizzard's color tables, picked from
-- non-secret fields (classFilename, sourceDisplayType). In "class" mode Blizzard's class colors
-- stay when the player turned them on in Edit Mode; a row without its own color is amber
-- (DESIGN.md: "Balkenfüllung ohne eigene Farbe"). Enemies keep the signal red in every mode.
local function plain(v) return v ~= nil and not ns.IsSecret(v) end

local function pick(entry, color)
    if color == DAMAGE_METER_STATUS_BAR_ENEMY_COLOR then return C.neg end
    local mode = cfg().colorMode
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

local function paint(entry, color)
    local d = deco[entry]
    if not d then return end
    local o = cfg()
    local c = pick(entry, color)
    local m = DMS.Mix(c)
    entry.StatusBar:GetStatusBarTexture():SetVertexColor(m[1], m[2], m[3])

    local me = isSelf(entry) and o.self ~= "off"
    local goldEdge = me and (o.self == "edge" or o.self == "both")
    local edgeColor = goldEdge and C.gold or c
    d.edge:SetVertexColor(edgeColor[1], edgeColor[2], edgeColor[3], 1)
    d.edge:SetShown(o.edge or goldEdge)
    d.wash:SetShown(me and (o.self == "wash" or o.self == "both"))
    d.sheenTop:SetShown(o.sheen)
    d.sheenBottom:SetShown(o.sheen)

    -- Fonts: names in the text face (semibold), values in Anton or in the text face.
    local bar = entry.StatusBar
    local flags = o.outline and "OUTLINE" or ""
    local nameInk = goldEdge and C.lite or C.text
    Theme:SetRole(bar.Name, "labelBold", nameInk, o.nameSize)
    bar.Name:SetFont(Theme.bodyBold, o.nameSize, flags)
    Theme:SetRole(bar.Value, "value", C.inkHi, o.valueSize)
    bar.Value:SetFont(o.numberFont == "body" and Theme.bodyBold or Theme.display, o.valueSize, flags)
end

local function recolor(entry, color)
    -- Blizzard skips SetVertexColor when the color did not change; then ours is still in place.
    if lastColor[entry] == color then return end
    lastColor[entry] = color
    paint(entry, color)
end

-- After every Init (pooled rows change their source) the own-row state may have changed.
local function reinit(entry)
    paint(entry, entry.statusBarColor)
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
    d.sheenTop:SetHeight(1)
    d.sheenTop:SetPoint("TOPLEFT", fill, "TOPLEFT")
    d.sheenTop:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    d.sheenBottom = line(bar, "ARTWORK")
    d.sheenBottom:SetVertexColor(0, 0, 0, 0.4)
    d.sheenBottom:SetHeight(1)
    d.sheenBottom:SetPoint("BOTTOMLEFT", fill, "BOTTOMLEFT")
    d.sheenBottom:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    deco[entry] = d

    hooksecurefunc(entry, "UpdateStyle", restyle)
    hooksecurefunc(entry, "SetStatusBarColor", recolor)
    if type(entry.Init) == "function" then hooksecurefunc(entry, "Init", reinit) end

    restyle(entry)
    -- The new bar texture may come back white, and Blizzard only recolors on a change.
    local color = entry.statusBarColor
    lastColor[entry] = color
    paint(entry, color)
end

-- Re-applies the settings to every skinned row (options panel).
function DMS.ApplyRows()
    for entry in pairs(hooked) do paint(entry, entry.statusBarColor) end
end

-- Exposed for tests only.
DMS._hooked = hooked
DMS._deco = deco
