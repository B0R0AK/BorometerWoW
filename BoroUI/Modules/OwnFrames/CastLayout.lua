local _, ns = ...

-- Cast bar layouts (wish 02.12.2026: "Designer für den Castbar, den einzeln haben kann oder halt am
-- Spielerframe dranhängt"). Shared by the cast bars (CastBar.lua) and the designer's sample
-- (CastDesigner.lua): both build the same parts and lay them out with the same function, so the
-- sample shows exactly what the bar will do.
-- Settings (ownframes.cast):
--   place[key]    where a bar sits: mode attached (side below | above, gap) or free (own mover
--                 "CastBar_<key>", own width). Keys: player, target, focus, pet, boss (1-5 share).
--   layouts[key]  element layout per bar; with shared = true every bar uses the player's.
--   colors[state] { r, g, b } or nil = theme default; flash = short light on success.
-- Migration: a missing layout is made once from the old switches height/icon/name/time (kept in
-- old profiles and in the role presets of Welcome.lua), so nothing set before is lost.
local CL = {}
ns.CastLayout = CL
local Theme = ns.Theme
local C = Theme.color

CL.KEYS = { "player", "target", "focus", "pet", "boss" }
CL.LABELS = { player = "Spieler", target = "Ziel", focus = "Fokus", pet = "Begleiter", boss = "Boss" }
CL.STATES = { { "cast", "Unterbrechbar" }, { "locked", "Nicht unterbrechbar" }, { "channel", "Kanalisiert" },
    { "failed", "Unterbrochen, fehlgeschlagen" }, { "done", "Abgeschlossen (Aufleuchten)" } }
local DEFAULT_COLORS = { cast = C.amber, locked = Theme.seriesRest, channel = C.info, failed = C.neg, done = C.lite }
CL.DEFAULT_COLORS = DEFAULT_COLORS

-- Element defaults. Offsets are real pixels from the anchor point on the bar (texts, shield) or
-- from the docked place (icon). size 0 = automatic (icon: bar height; texts: from the height).
local DEFAULT = {
    height = 14, texture = "flat",
    icon = { show = true, side = "left", size = 0, gap = 2, x = 0, y = 0 },
    name = { show = true, point = "LEFT", x = 4, y = 0, font = "body", size = 0 },
    time = { show = true, point = "RIGHT", x = -4, y = 0, font = "display", size = 0 },
    spark = { show = true, w = 2, h = 0 },
    shield = { show = true, on = "icon", point = "CENTER", x = 0, y = 0, size = 0 },
    latency = { show = true },
}
CL.DEFAULT = DEFAULT

local copy = ns.Copy
CL.Copy = copy

local function cfg() return ns.Config:Get("ownframes").cast end
CL.Config = cfg

-- Fills missing fields of a layout from the defaults (new elements in later versions).
local function complete(lay)
    for k, v in pairs(DEFAULT) do
        if lay[k] == nil then
            lay[k] = copy(v)
        elseif type(v) == "table" and type(lay[k]) == "table" then
            for kk, vv in pairs(v) do if lay[k][kk] == nil then lay[k][kk] = vv end end
        end
    end
    return lay
end

-- A fresh layout: the defaults, or the old switches of profiles made before 02.12.2026.
function CL.Default(legacy)
    local lay = copy(DEFAULT)
    if legacy then
        local o = cfg()
        if type(o.height) == "number" then lay.height = o.height end
        if o.icon == false then lay.icon.show = false end
        if o.name == false then lay.name.show = false end
        if o.time == false then lay.time.show = false end
    end
    return lay
end

-- The key whose layout a bar uses ("boss1" -> "boss"; all of them -> "player" while shared).
function CL.Norm(key)
    if key:find("^boss") then return "boss" end
    return key
end
function CL.LayoutKey(key)
    key = CL.Norm(key)
    if cfg().shared ~= false then return "player" end
    return key
end

-- The layout a bar shows; made on first use (player: from the old switches; others: a copy of
-- the player's, so switching "shared" off keeps the look).
function CL.Layout(key)
    local o = cfg()
    o.layouts = o.layouts or {}
    local k = CL.LayoutKey(key)
    local lay = o.layouts[k]
    if type(lay) ~= "table" then
        if k == "player" then lay = CL.Default(true) else lay = copy(CL.Layout("player")) end
        o.layouts[k] = lay
    end
    return complete(lay)
end

function CL.Place(key)
    local o = cfg()
    o.place = o.place or {}
    local k = CL.Norm(key)
    local p = o.place[k]
    if type(p) ~= "table" then
        p = { mode = "attached", side = "below", gap = 3, width = 230 }
        o.place[k] = p
    end
    return p
end

function CL.Color(state)
    local c = cfg().colors
    return (type(c) == "table" and type(c[state]) == "table" and c[state]) or DEFAULT_COLORS[state]
end

local function clamp(v, lo, hi, def)
    if type(v) ~= "number" then return def end
    return math.max(lo, math.min(hi, v))
end
CL.Clamp = clamp

local function justify(point)
    if point:find("LEFT$") then return "LEFT" end
    if point:find("RIGHT$") then return "RIGHT" end
    return "CENTER"
end

-- The parts of a cast bar on frame c (the bars and the designer's sample).
function CL.BuildParts(c)
    c.plate = Theme:Plate(c, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.9, ring = C.hairStrong, inset = -1 })
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.bar = CreateFrame("StatusBar", nil, c)
    c.bar:SetStatusBarTexture(Theme.bar)
    local lane = c.bar:CreateTexture(nil, "BACKGROUND")
    lane:SetAllPoints()
    lane:SetColorTexture(C.comb[1], C.comb[2], C.comb[3], 1)
    c.lane = lane
    local top = CreateFrame("Frame", nil, c.bar)
    top:SetAllPoints(c.bar)
    top:SetFrameLevel(c.bar:GetFrameLevel() + 2)
    c.top = top
    -- Flash over the bar: success (done colour) or interrupted (failed colour); see CastBar.lua.
    c.flash = top:CreateTexture(nil, "BACKGROUND")
    c.flash:SetTexture(Theme.bar)
    c.flash:SetAllPoints(c.bar)
    c.flash:Hide()
    -- Latency (player only): the part of the cast the server still needs, at the end of the bar.
    c.latency = top:CreateTexture(nil, "BORDER")
    c.latency:SetTexture(Theme.bar)
    c.latency:SetVertexColor(C.neg[1], C.neg[2], C.neg[3], 0.45)
    c.latency:Hide()
    -- Spark: on the right edge of the engine's fill texture, so it runs with the bar for free.
    c.spark = top:CreateTexture(nil, "ARTWORK")
    c.spark:SetTexture(Theme.bar)
    c.spark:SetVertexColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 0.85)
    c.spark:SetBlendMode("ADD")
    c.spark:SetPoint("CENTER", c.bar:GetStatusBarTexture(), "RIGHT", 0, 0)
    c.name = top:CreateFontString(nil, "OVERLAY")
    c.name:SetWordWrap(false)
    c.name:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    c.name:SetShadowColor(0, 0, 0, 1)
    c.name:SetShadowOffset(1, -1)
    c.time = top:CreateFontString(nil, "OVERLAY")
    c.time:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
    -- "Not interruptible": Blizzard's shield art, shown by the (secret) flag through the engine.
    c.shield = top:CreateTexture(nil, "OVERLAY", nil, 2)
    local atlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("ui-castingbar-shield")
    if atlas then c.shield:SetAtlas("ui-castingbar-shield") else
        c.shield:SetTexture(Theme.bar)
        c.shield:SetVertexColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 0.5)
    end
    c.shield:SetAlpha(0)
    return c
end

local function textSize(e, h) return (e.size or 0) > 0 and e.size or math.max(9, math.min(14, h - 3)) end
CL.TextSize = textSize

-- e.font nil ("Wie alle"): the text's own face, Anton for the time, the text face for the name.
-- e.outline: a key of Look.OUTLINE_LIST, nil = the look's setting over the text's own flags and
-- shadow (name: thin shadow, time: outline without shadow).
local function setFont(fs, e, h, flags, defaultFont, baseShadow)
    local key = e.font or defaultFont or "body"
    local path = ns.Look and ns.Look.FontPath and ns.Look:FontPath(key) or Theme.bodyBold
    if key == "display" then path = Theme.display end
    local ok = pcall(Theme.ApplyOutline, Theme, fs, path, textSize(e, h), e.outline, flags, baseShadow)
    if not ok then Theme:ApplyOutline(fs, Theme.bodyBold, textSize(e, h), e.outline, flags, baseShadow) end
end

-- Lays out the parts for width w (real px of the whole bar, icon included). Only plain numbers
-- from the settings: nothing is read back from the bar (its size turns secret once it runs a
-- secret duration). Returns the bar's width without the docked icon.
function CL.Apply(c, lay, w, isPlayer)
    local h = clamp(lay.height, 4, 60, 14)
    c:SetHeight(h)
    local ic = lay.icon
    local s = clamp(ic.size, 0, 80, 0)
    if s == 0 then s = h end
    local gap = clamp(ic.gap, 0, 40, 2)
    c.icon:SetShown(ic.show and true or false)
    c.icon:SetSize(s, s)
    c.icon:ClearAllPoints()
    local right = ic.side == "right"
    c.icon:SetPoint(right and "RIGHT" or "LEFT", c, right and "RIGHT" or "LEFT", ic.x or 0, ic.y or 0)
    local inset = ic.show and (s + gap) or 0
    c.bar:ClearAllPoints()
    c.bar:SetPoint("TOPLEFT", c, "TOPLEFT", right and 0 or inset, 0)
    c.bar:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", right and -inset or 0, 0)
    c.bar:SetStatusBarTexture(ns.Look and ns.Look:BarPath(lay.texture) or Theme.bar)
    c.spark:ClearAllPoints()
    c.spark:SetPoint("CENTER", c.bar:GetStatusBarTexture(), "RIGHT", 0, 0)
    local barW = math.max(10, (w or 200) - inset)
    c.barW = barW
    -- Texts on the bar.
    for _, k in ipairs({ "name", "time" }) do
        local e, fs = lay[k], c[k]
        setFont(fs, e, h, k == "time" and "OUTLINE" or "", k == "time" and "display" or "body", k == "time" and 0 or 1)
        fs:ClearAllPoints()
        local p = e.point or "LEFT"
        fs:SetPoint(p, c.bar, p, e.x or 0, e.y or 0)
        fs:SetJustifyH(justify(p))
        fs:SetShown(e.show and true or false)
    end
    c.name:SetWidth(math.max(20, barW - 8 - (lay.time.show and 34 or 0)))
    -- Spark.
    local sp = lay.spark
    c.spark:SetSize(clamp(sp.w, 1, 12, 2), (sp.h or 0) > 0 and sp.h or h + 4)
    c.spark.on = sp.show and true or false
    -- Shield: on the icon (while it shows) or on the bar.
    local sh = lay.shield
    local onIcon = sh.on == "icon" and ic.show
    local ref = onIcon and c.icon or c.bar
    local ss = clamp(sh.size, 0, 80, 0)
    if ss == 0 then ss = (onIcon and s or h) + 6 end
    c.shield:SetSize(ss, ss * 1.14)
    c.shield:ClearAllPoints()
    local p = sh.point or "CENTER"
    c.shield:SetPoint(p, ref, p, sh.x or 0, sh.y or 0)
    c.shield.on = sh.show and true or false
    if not c.shield.on then c.shield:SetAlpha(0) end
    c.latency.on = isPlayer and lay.latency.show and true or false
    if not c.latency.on then c.latency:Hide() end
    return barW
end

-- Full width of a bar: its own in free mode, else the frame's (plain: unit frames carry no secrets
-- in their own size; only the bars inside them do).
function CL.Width(key, owner)
    local p = CL.Place(key)
    if p.mode == "free" then return clamp(p.width, 40, 800, 230) end
    local w = owner and owner.GetWidth and owner:GetWidth()
    if type(w) == "number" and not ns.IsSecret(w) and w > 0 then return w end
    local OF = ns.OwnFramesModule
    local g = OF and OF.Geometry and OF.Geometry(CL.Norm(key))
    return g and g.w or 230
end
