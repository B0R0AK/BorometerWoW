local _, ns = ...

-- Cast bar layouts, shared by the bars (CastBar.lua) and the designer's sample.
-- Settings ownframes.cast: place[key], layouts[key], colors[state].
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

-- Element defaults. Offsets in real px; size 0 = automatic.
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

-- Fills missing fields from the defaults.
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

-- A fresh layout: the defaults, or the old switches of older profiles.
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

-- The key whose layout a bar uses ("boss1" -> "boss"; "player" while shared).
function CL.Norm(key)
    if key:find("^boss") then return "boss" end
    return key
end
function CL.LayoutKey(key)
    key = CL.Norm(key)
    if cfg().shared ~= false then return "player" end
    return key
end

-- The layout a bar shows; made on first use.
function CL.Layout(key)
    local o = cfg()
    o.layouts = o.layouts or {}
    local k = CL.LayoutKey(key)
    local lay = o.layouts[k]
    if type(lay) ~= "table" then
        if k == "player" then
            lay = CL.Default(true)
        else
            -- start: what was copied. Only what the player changes from there on counts as changed (PartLists.lua).
            lay = copy(CL.Layout("player"))
            lay.start = copy(lay)
        end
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

-- Builds the parts of a cast bar on frame c.
function CL.BuildParts(c)
    c.plate = Theme:Plate(c, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.9, ring = C.pitch, inset = -1 })
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.bar = CreateFrame("StatusBar", nil, c)
    c.bar:SetStatusBarTexture(Theme.bar)
    local lane = c.bar:CreateTexture(nil, "BACKGROUND")
    lane:SetAllPoints()
    lane:SetColorTexture(C.comb[1], C.comb[2], C.comb[3], 1)
    c.lane = lane
    c.groove = ns.Look.Groove(c.bar)
    local top = CreateFrame("Frame", nil, c.bar)
    top:SetAllPoints(c.bar)
    top:SetFrameLevel(c.bar:GetFrameLevel() + 2)
    c.top = top
    -- Flash over the bar on success or interrupt.
    c.flash = top:CreateTexture(nil, "BACKGROUND")
    c.flash:SetTexture(Theme.bar)
    c.flash:SetAllPoints(c.bar)
    c.flash:Hide()
    -- Latency (player only) at the end of the bar.
    c.latency = top:CreateTexture(nil, "BORDER")
    c.latency:SetTexture(Theme.bar)
    c.latency:SetVertexColor(C.neg[1], C.neg[2], C.neg[3], 0.45)
    c.latency:Hide()
    -- Spark on the edge of the fill texture.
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
    -- "Not interruptible": shield shown by the secret flag through the engine.
    c.shield = top:CreateTexture(nil, "OVERLAY", nil, 2)
    local atlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("ui-castingbar-shield")
    if atlas then c.shield:SetAtlas("ui-castingbar-shield") else
        c.shield:SetTexture(Theme.bar)
        c.shield:SetVertexColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 0.5)
    end
    c.shield:SetAlpha(0)
    return c
end

-- The design "Plakat" of the unit frames holds for the cast bars too: slanted, the spell large above
-- the bar, the time beside it. It takes sizes, fonts, colours and switches from the layout, the
-- places of spell and time are its own.
function CL.Poster()
    local OF = ns.OwnFramesModule
    return OF ~= nil and OF.IsPoster()
end
-- Target and focus lean and fill the other way, like their frames.
function CL.Mirror(key)
    key = CL.Norm(key)
    return key == "target" or key == "focus"
end

local function textSize(e, h)
    if (e.size or 0) > 0 then return e.size end
    if CL.Poster() then return math.max(14, math.min(24, h + 4)) end
    return math.max(9, math.min(14, h - 3))
end
CL.TextSize = textSize

-- Height of the whole bar; h: without the spell above it.
function CL.Height(lay)
    local h = clamp(lay.height, 4, 60, 14)
    -- A capital is 0.86 of its size high.
    local head = CL.Poster() and lay.name.show and math.ceil(textSize(lay.name, h) * 0.86) + 6 or 0
    return h + head, h
end

-- Font of a text: e.font nil = the text's own face; e.outline nil = the look's setting.
local function setFont(fs, e, h, flags, defaultFont, baseShadow)
    local key = e.font or defaultFont or "body"
    local path = ns.Look and ns.Look.FontPath and ns.Look:FontPath(key) or Theme.bodyBold
    if key == "display" then path = Theme.display end
    if key == "body" and CL.Poster() then path = Theme.caps end
    local ok = pcall(Theme.ApplyOutline, Theme, fs, path, textSize(e, h), e.outline, flags, baseShadow)
    if not ok then Theme:ApplyOutline(fs, Theme.bodyBold, textSize(e, h), e.outline, flags, baseShadow) end
end

-- Cuts the bar for the design "Plakat" (Slant.lua), or gives its textures back. h: height of the bar.
local function slant(c, h, w, mirror, veil)
    local on, Slant = CL.Poster(), ns.OwnFramesModule and ns.OwnFramesModule.Slant
    mirror = on and mirror or false
    c.bar:SetReverseFill(mirror)
    c.spark:ClearAllPoints()
    c.spark:SetPoint("CENTER", c.bar:GetStatusBarTexture(), mirror and "LEFT" or "RIGHT", 0, 0)
    if c.kit then Slant.Undo(c.kit) end
    if not on then return end
    c.kit = c.kit or Slant.Kit(c)
    local near, far = Slant.Ends(c.kit, "bar", c.bar, h, mirror)
    local ends, plan = { near, far }, {}
    for _, t in ipairs({ c.lane, c.groove, c.flash, c.latency, c.spark }) do plan[t] = ends end
    plan[c.bar:GetStatusBarTexture()] = veil and ends or { near, Slant.Tip(c.kit, "tip", c.bar, h, mirror) }
    if not veil then
        local rim, masks = Slant.Rim(c.kit, "bar", c.bar, w, h, 2, mirror)
        plan[rim] = masks
    end
    Slant.Cut(c.kit, plan)
end

-- Lays out the parts for width w. Only plain numbers from the settings: never read sizes
-- back from the bar (secret once it runs a secret duration). Returns the bar's width.
function CL.Apply(c, lay, w, isPlayer, mirror)
    local total, h = CL.Height(lay)
    local poster = CL.Poster()
    c.plate:SetShown(not poster)
    c.lane:SetAlpha(1)
    c.groove:SetShown(true)
    c:SetHeight(total)
    local ic = lay.icon
    local s = clamp(ic.size, 0, 80, 0)
    if s == 0 then s = total end
    local gap = clamp(ic.gap, 0, 40, 2)
    c.icon:SetShown(ic.show and true or false)
    c.icon:SetSize(s, s)
    c.icon:ClearAllPoints()
    local right = ic.side == "right"
    c.icon:SetPoint(right and "RIGHT" or "LEFT", c, right and "RIGHT" or "LEFT", ic.x or 0, ic.y or 0)
    local inset = ic.show and (s + gap + (poster and 3 or 0)) or 0  -- the slanted edge is 3 wide
    c.bar:ClearAllPoints()
    -- "Plakat": room beside the bar for the time ("12.3" is 1.7 of its size wide).
    local room = poster and lay.time.show and math.ceil(textSize(lay.time, h) * 1.75) + 4 or 0
    c.bar:SetPoint("TOPLEFT", c, "TOPLEFT", right and 0 or inset, h - total)
    c.bar:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", (right and -inset or 0) - room, 0)
    c.bar:SetStatusBarTexture(ns.Look:BarFile(c, lay.texture, h))
    local barW = math.max(10, (w or 200) - inset - room)
    c.barW = barW
    slant(c, h, barW, mirror)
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
    local gold = poster and C.gold or C.lite
    c.time:SetTextColor(gold[1], gold[2], gold[3])
    if poster then
        local side, lean = mirror and "RIGHT" or "LEFT", ns.OwnFramesModule.Slant.Lean(h)
        c.name:ClearAllPoints()
        c.name:SetPoint(side, c.bar, "TOP" .. side, mirror and -lean or lean, (total - h) / 2)
        c.name:SetJustifyH(side)
        c.name:SetWidth(math.max(20, barW - lean))
        c.time:ClearAllPoints()
        c.time:SetPoint("LEFT", c.bar, "RIGHT", 5, 0)
        c.time:SetJustifyH("LEFT")
    end
    -- Spark.
    local sp = lay.spark
    c.spark:SetSize(clamp(sp.w, 1, 12, 2), (sp.h or 0) > 0 and sp.h or h + 4)
    c.spark.on = sp.show and not poster and true or false
    -- Shield: on the icon or on the bar.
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

-- Place "Lichtkante": the unit frame's health bar is the cast bar. A light veil with a bright
-- edge runs over it; symbol, spell and time stand at its lower left. h: height of the health bar.
CL.VEIL_ALPHA = 0.4
function CL.ApplyVeil(c, lay, w, h, pad, padR, mirror)
    pad, padR = pad or 0, padR or 0
    local poster = CL.Poster()
    if poster then
        local lean = ns.OwnFramesModule.Slant.Lean(h)
        pad, padR = lean, lean
    end
    c.plate:SetShown(false)
    c.lane:SetAlpha(0)
    c.groove:SetShown(false)
    c.bar:ClearAllPoints()
    c.bar:SetAllPoints(c)
    c.bar:SetStatusBarTexture(Theme.bar)
    c.barW = w
    slant(c, h, w, mirror, true)
    c.spark:SetSize(2, h)
    c.spark.on = true
    local ic = lay.icon
    local s = math.max(12, math.min(20, math.floor(h * 0.4)))
    c.icon:SetShown(ic.show and true or false)
    c.icon:SetSize(s, s)
    c.icon:ClearAllPoints()
    -- In "Plakat" the spell takes the place of the unit's name, in the middle.
    local y = poster and h / 2 or 4 + s / 2
    if poster and ns.OwnFramesModule.Slant.IsNumberForm() then y = h + 5 + s / 2 end  -- above the thin line
    c.icon:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 5 + pad, y - s / 2)
    -- Spell after the symbol, the time at the far end; a long spell name is cut off before it.
    setFont(c.time, lay.time, s, "OUTLINE", "display", 0)
    c.time:ClearAllPoints()
    c.time:SetPoint("RIGHT", c, "BOTTOMRIGHT", -6 - padR, y)
    c.time:SetJustifyH("RIGHT")
    c.time:SetShown(lay.time.show and true or false)
    setFont(c.name, lay.name, s, "", "body", 1)
    c.name:ClearAllPoints()
    c.name:SetPoint("LEFT", c, "BOTTOMLEFT", pad + (ic.show and (s + 10) or 6), y)
    if lay.time.show then
        c.name:SetPoint("RIGHT", c.time, "LEFT", -6, 0)
    else
        c.name:SetPoint("RIGHT", c, "BOTTOMRIGHT", -6 - padR, y)
    end
    c.name:SetJustifyH("LEFT")
    c.name:SetWidth(0)  -- the two points set the width
    c.name:SetWordWrap(false)
    c.name:SetShown(lay.name.show and true or false)
    -- The shield on the symbol; without a symbol the grey veil alone says "not interruptible".
    c.shield:SetSize(s + 6, (s + 6) * 1.14)
    c.shield:ClearAllPoints()
    c.shield:SetPoint("CENTER", c.icon, "CENTER", 0, 0)
    c.shield.on = lay.shield.show and ic.show and true or false
    if not c.shield.on then c.shield:SetAlpha(0) end
    c.latency.on = false
    c.latency:Hide()
end

-- Full width of a bar: its own in free mode, else the frame's.
function CL.Width(key, owner)
    local p = CL.Place(key)
    if p.mode == "free" then return clamp(p.width, 40, 800, 230) end
    local w = owner and owner.GetWidth and owner:GetWidth()
    if type(w) == "number" and not ns.IsSecret(w) and w > 0 then return w end
    local OF = ns.OwnFramesModule
    local g = OF and OF.Geometry and OF.Geometry(CL.Norm(key))
    return g and g.w or 230
end
