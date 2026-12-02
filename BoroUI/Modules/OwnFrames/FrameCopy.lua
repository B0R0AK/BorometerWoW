local _, ns = ...
local L = ns.L

-- Size, design and copying of one unit frame's setting (wish 02.12.2026: "Layout kopieren von …"
-- for every frame, size and design also in the designer). One source for the fields: the page
-- "Unitframes" (Options/OwnFramesBlocks.lua, RaidOptions.lua) and the designer build their
-- steppers and the design choice from here.
local OF = ns.OwnFramesModule
local copy = ns.Copy

local function isTier(key) return OF.Raid ~= nil and OF.Raid.IsTier(key) end
OF.IsTierKey = isTier

-- Designs with a short sentence each (the tiles of "Allgemein"; Options/OwnFramesBlocks.lua).
OF.DESIGNS = {
    { "flat", "Flach", "Schlichte Balken, Texte im Balken" },
    { "portrait", "Mit Porträt", "Bild der Einheit neben den Balken" },
    { "metal", "Glühendes Metall", "Geschmiedete Platte, Name darüber" },
    { "glass", "Glas", "Durchscheinend, Texte über dem Balken" },
    { "compact", "Kompakt", "Schmal und ohne Rand" },
    { "round", "Rund", "Rundes Porträt im Metallring" },
    { "blizzard", "Blizzard", "Blizzards Rahmenbilder, feste Größe" },
}
-- A raid tier's own design; tiles have no place for round or Blizzard art.
OF.TIER_DESIGNS = { { "default", "Standard" }, { "flat", "Flach" }, { "metal", "Glühendes Metall" },
    { "glass", "Glas" }, { "compact", "Kompakt" } }

-- Size fields: key, label, min, max, step, kind (px | pxOff | pct). Raid tiles have their own
-- names and limits (RaidOptions.lua, in its order).
local FRAME_SIZE = {
    { "scale", "Skalierung", 0.5, 2, 0.05, "pct" },
    { "width", "Breite", 40, 600, 1, "px" },
    { "health", "Lebensbalken", 6, 120, 1, "px" },
    { "power", "Kraftbalken", 0, 40, 1, "pxOff" },
}
local TIER_SIZE = {
    { "width", "Kachelbreite", 30, 300, 1, "px" },
    { "health", "Kachelhöhe", 12, 120, 1, "px" },
    { "power", "Kraftbalken", 0, 20, 1, "pxOff" },
    { "scale", "Skalierung", 0.5, 2, 0.05, "pct" },
}
function OF.SizeFields(key) return isTier(key) and TIER_SIZE or FRAME_SIZE end

local function px(v) return ("%d\194\160px"):format(v) end
local FORMAT = {
    px = px,
    pxOff = function(v) return v == 0 and L("Aus") or px(v) end,
    pct = function(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end,
}

-- A stepper for one size field; key is a frame key or a function giving one.
function OF.SizeStepper(UI, parent, key, field, onChange)
    local function k() return type(key) == "function" and key() or key end
    local opts = { edit = true }
    if field[6] == "pct" then
        opts.toShown = function(v) return math.floor(v * 100 + 0.5) end
        opts.fromShown = function(n) return n / 100 end
    end
    return UI.Stepper(parent, function()
        local v = OF.FrameConfig(k())[field[1]]
        if v == nil and field[1] == "scale" then return 1 end
        return v
    end, function(v) OF.FrameConfig(k())[field[1]] = v end, field[3], field[4], field[5], FORMAT[field[6]], onChange, opts)
end

-- The design of a frame: a raid tier has its own (nil = the one for all), the other frames share
-- ownframes.style.
function OF.DesignChoices(key)
    if isTier(key) then return OF.TIER_DESIGNS end
    local out = {}
    for i, d in ipairs(OF.DESIGNS) do out[i] = { d[1], d[2] } end
    return out
end
function OF.DesignOf(key)
    if isTier(key) then return OF.FrameConfig(key).style or "default" end
    return ns.Config:Get("ownframes").style or "flat"
end
function OF.SetDesign(key, v)
    if isTier(key) then
        OF.FrameConfig(key).style = v ~= "default" and v or nil
    else
        ns.Config:Get("ownframes").style = v
    end
end

-- Fields of a frame that belong to its texts (the layout's own texts; elements are a table of
-- their own) and to its size.
OF.TEXT_FIELDS = { "showName", "showHealth", "showLevel", "showPower", "textSize", "layout", "text" }
OF.SIZE_KEYS = { "scale", "width", "health", "power" }

-- Takes over another frame's layout. what: "elements" (texts, symbols, bars, auras and the text
-- switches) or "all" (also the size; between raid tiers the whole tier: design and arrangement
-- too, Raid.CopyTier). The target keeps its own table (frames hold on to it). Returns true.
function OF.CopyFrame(from, to, what)
    if type(from) ~= "string" or type(to) ~= "string" or from == to then return false end
    if what == "all" and isTier(from) and isTier(to) then return OF.Raid.CopyTier(from, to) end
    local src, dst = OF.FrameConfig(from), OF.FrameConfig(to)
    dst.elements = type(src.elements) == "table" and copy(src.elements) or nil
    for _, k in ipairs(OF.TEXT_FIELDS) do dst[k] = copy(src[k]) end
    if what == "all" then
        for _, k in ipairs(OF.SIZE_KEYS) do dst[k] = src[k] end
    end
    return true
end

-- The fields of a frame the designer's undo keeps beside the elements: size, text switches and,
-- for the frames that share it, the common design.
function OF.FrameFields(key)
    local o, out = OF.FrameConfig(key), {}
    for _, k in ipairs(OF.SIZE_KEYS) do out[k] = o[k] end
    for _, k in ipairs(OF.TEXT_FIELDS) do out[k] = copy(o[k]) end
    out.__style = ns.Config:Get("ownframes").style
    return out
end
function OF.SetFrameFields(key, state)
    local o = OF.FrameConfig(key)
    for _, k in ipairs(OF.SIZE_KEYS) do o[k] = state[k] end
    for _, k in ipairs(OF.TEXT_FIELDS) do o[k] = copy(state[k]) end
    if state.__style then ns.Config:Get("ownframes").style = state.__style end
end
