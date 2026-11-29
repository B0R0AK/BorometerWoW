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

-- DESIGN.md, Overlay: a row's fill is its color mixed 62 % into comb (opaque), the left edge
-- carries the full color.
local MIX = 0.62
function DMS.Mix(c)
    local base = C.comb
    return {
        c[1] * MIX + base[1] * (1 - MIX),
        c[2] * MIX + base[2] * (1 - MIX),
        c[3] * MIX + base[3] * (1 - MIX),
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
-- non-secret fields (classFilename, sourceDisplayType). Class colors stay when the player turned
-- them on in Blizzard's settings (a player keeps his color, like a group member in Borometer);
-- a row without its own color is amber (DESIGN.md: "Balkenfüllung ohne eigene Farbe").
local function pick(entry, color)
    if color == DAMAGE_METER_STATUS_BAR_ENEMY_COLOR then return C.neg end
    if color == DAMAGE_METER_STATUS_BAR_CREATURE_COLOR then return Theme.seriesRest end
    if not entry.isClassColorDesired or color == DAMAGE_METER_STATUS_BAR_DEFAULT_COLOR or not color then
        return C.amber
    end
    local r, g, b = color:GetRGB()
    return { r, g, b }
end

local edges = setmetatable({}, { __mode = "k" })

local function paint(entry, color)
    local c = pick(entry, color)
    local m = DMS.Mix(c)
    entry.StatusBar:GetStatusBarTexture():SetVertexColor(m[1], m[2], m[3])
    local edge = edges[entry]
    if edge then edge:SetVertexColor(c[1], c[2], c[3], 1) end
end

local function recolor(entry, color)
    -- Blizzard skips SetVertexColor when the color did not change; then ours is still in place.
    if lastColor[entry] == color then return end
    lastColor[entry] = color
    paint(entry, color)
end

function DMS.SkinEntry(entry)
    if not entry or hooked[entry] then return end
    local bar = entry.StatusBar
    if not bar then return end
    hooked[entry] = true

    bar:SetStatusBarTexture(Theme.bar)
    -- The shadow edge is only ever shown/hidden and alpha-set by Blizzard, never re-textured.
    bar.BackgroundEdge:SetTexture(nil)
    -- Left edge in the full row color, anchored to the bar (never to its secret-sized fill).
    local edge = bar:CreateTexture(nil, "OVERLAY")
    edge:SetTexture(Theme.bar)
    edge:SetWidth(3)
    edge:SetPoint("TOPLEFT", bar, "TOPLEFT")
    edge:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT")
    edges[entry] = edge
    DMS.Font(bar.Name, "labelBold", C.text)
    DMS.Font(bar.Value, "value", C.inkHi)

    hooksecurefunc(entry, "UpdateStyle", restyle)
    hooksecurefunc(entry, "SetStatusBarColor", recolor)

    restyle(entry)
    -- The new bar texture may come back white, and Blizzard only recolors on a change.
    local color = entry.statusBarColor
    lastColor[entry] = color
    paint(entry, color)
end

-- Exposed for tests only.
DMS._hooked = hooked
