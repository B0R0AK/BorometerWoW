local _, ns = ...
local L = ns.L

-- Size, design and copying of one unit frame's setting.
local OF = ns.OwnFramesModule
local copy = ns.Copy

local function isTier(key) return OF.Raid ~= nil and OF.Raid.IsTier(key) end
OF.IsTierKey = isTier

-- Designs with a short sentence each.
OF.DESIGNS = {
    { "flat", "Flach", "Schlichte Balken, Texte im Balken" },
    { "portrait", "Mit Porträt", "Bild der Einheit neben den Balken, am Ziel rechts" },
    { "round", "Rund", "Rundes Porträt im Metallring" },
    { "poster", "Plakat 1", "Kräftiger schräger Balken, große Zahl daneben" },
    { "poster2", "Plakat 2", "Sehr große Zahl, darunter Name und ein feiner schräger Strich" },
}
-- Designs of a raid tier.
OF.TIER_DESIGNS = { { "default", "Standard" }, { "flat", "Flach" }, { "poster", "Plakat" } }

-- Texts moved in the designer sit at fixed spots of one design; another design has other bars.
local TEXT_KEYS = { "name", "health", "level", "power", "text1", "text2", "text3" }  -- the last three: free texts
local function eachFrame(fn)
    for key, o in pairs(ns.Config:Get("ownframes").frames) do
        if type(o) == "table" then fn(o, key) end
    end
end
-- Those of the keys that have a stored setting; reading one with FrameConfig would make it.
function OF.StoredFrames(keys)
    local frames, out = ns.Config:Get("ownframes").frames, {}
    for _, k in ipairs(keys) do if type(frames[k]) == "table" then out[#out + 1] = k end end
    return out
end
-- "Plakat 2" shows more texts from the start: the number of small frames, the role of party members.
function OF.NumberTexts(key)
    if key == "tot" or key == "pet" then return { health = { show = true } } end
    if key == "party" then return { level = { show = true } } end
    return {}
end
-- Picks a design: each frame's moved texts stay with the old design and come back with it.
function OF.PickDesign(name)
    local c = ns.Config:Get("ownframes")
    local old = OF.DesignName()
    if name ~= old then
        eachFrame(function(o, key)
            local els = type(o.elements) == "table" and o.elements or {}
            local kept, back = {}, type(o.textPlaces) == "table" and o.textPlaces[name] or name == "poster2" and OF.NumberTexts(key) or {}
            for _, k in ipairs(TEXT_KEYS) do
                kept[k] = els[k]
                els[k] = back[k]
            end
            if next(kept) or next(back) then
                o.textPlaces = type(o.textPlaces) == "table" and o.textPlaces or {}
                o.textPlaces[old] = next(kept) and kept or nil
                o.textPlaces[name] = nil
                o.elements = els
            end
        end)
    end
    -- The two "Plakat" designs share a style and differ in the form.
    if name == "poster2" then c.style, c.posterForm = "poster", "number"
    elseif name == "poster" then c.style, c.posterForm = name, "blade"
    else c.style = name end
end
-- Puts every moved text back on the design's own spot.
function OF.ResetTextPlaces()
    ns.Config:Backup("vor: Textplätze zurücksetzen")
    eachFrame(function(o)
        if type(o.elements) == "table" then
            for i, k in ipairs(TEXT_KEYS) do
                local e = o.elements[k]
                -- A free text keeps what it says and loses only its place.
                if i > 4 and type(e) == "table" then e.x, e.y = nil, nil else o.elements[k] = nil end
            end
        end
    end)
end

-- Size fields of the designer: key, label, min, max, step, kind (px | pxOff | pxAuto | pct).
-- short: the label in its narrow column.
local FRAME_SIZE = {
    { "scale", "Größe dieses Fensters", 0.5, 2, 0.05, "pct", short = "Größe" },
    { "width", "Breite", 40, 600, 1, "px" },
    { "health", "Lebensbalken", 6, 120, 1, "px" },
    { "power", "Kraftbalken", 0, 40, 1, "pxOff" },
    -- Design "Rund": 0 lets the portrait follow the height of the bars.
    { "portraitSize", "Porträt (Design „Rund“)", 0, 160, 1, "pxAuto", short = "Porträt" },
}
local TIER_SIZE = {
    { "width", "Kachelbreite", 30, 300, 1, "px" },
    { "health", "Kachelhöhe", 12, 120, 1, "px" },
    { "power", "Kraftbalken", 0, 20, 1, "pxOff" },
    { "scale", "Größe dieser Stufe", 0.5, 2, 0.05, "pct", short = "Größe" },
}
function OF.SizeFields(key) return isTier(key) and TIER_SIZE or FRAME_SIZE end

local px = ns.Theme.Px
local FORMAT = {
    px = px,
    pxOff = function(v) return v == 0 and L("Aus") or px(v) end,
    pxAuto = function(v) return v == 0 and L("Automatisch") or px(v) end,
    pct = function(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end,
}

-- "120 % × all frames 85 % = 102 %": the size of a frame and the size of all frames multiply.
function OF.SizeResult(key)
    if isTier(key) then return nil end
    local o = OF.FrameConfig(key)
    return L("Ergebnis: %s × alle Einheitenfenster %s = %s"):format(FORMAT.pct(math.max(0.5, math.min(2, o.scale or 1))),
        FORMAT.pct(OF.ScaleOf({ scale = 1 })), FORMAT.pct(OF.ScaleOf(o)))
end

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
        if v == nil and field[1] == "portraitSize" then return 0 end
        return v
    end, function(v) OF.FrameConfig(k())[field[1]] = v end, field[3], field[4], field[5], FORMAT[field[6]], onChange, opts)
end

-- Design choices of a frame: a raid tier has its own, the others share ownframes.style.
function OF.DesignChoices(key)
    if isTier(key) then return OF.TIER_DESIGNS end
    local out = {}
    for i, d in ipairs(OF.DESIGNS) do out[i] = { d[1], d[2] } end
    return out
end
function OF.DesignOf(key)
    if isTier(key) then return OF.FrameConfig(key).style or "default" end
    return OF.DesignName()
end
function OF.SetDesign(key, v)
    if isTier(key) then
        OF.FrameConfig(key).style = v ~= "default" and v or nil
    else
        OF.PickDesign(v)
    end
end

-- Fields of a frame that belong to its texts and to its size.
OF.TEXT_FIELDS = { "showName", "showHealth", "showLevel", "showPower", "textSize", "layout", "text" }
OF.SIZE_KEYS = { "scale", "width", "health", "power", "portraitSize", "numberSize" }

-- Takes over another frame's layout. what: "elements" | "all". The target keeps its table.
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

-- Fields the designer's undo keeps beside the elements.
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
