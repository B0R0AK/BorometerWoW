local _, ns = ...
local L = ns.L

-- "Details-Look" for Blizzard's damage meter (wish 02.12.2026: "Solltest du für den Blizzard DMG
-- Meter so einen Skin hinbekommen, dann mach es"): the meter settings that come closest to the
-- BoroUI standard for Details, the owner's own Details window in the profile template
-- (Skins/DetailsProfileData.lua). Read from that template, never written twice: row height and
-- spacing, symbols off, clear ground, no border, fonts, sizes, fill share and lane of the rows, the
-- title's size and the head's opacity. What Details has and the meter has not (an outline, a sheen,
-- a colour edge, the own-row mark) is switched off.
-- These values are the meter's defaults for new profiles (Entries.lua registers them) and a
-- template the player takes on a click (Apply). Stored settings are never changed without it.
-- Row height and spacing are Blizzard's (Edit Mode); Apply writes them only where BoroUI may write
-- Blizzard's layout (the switch on the page "Allgemein", BlizzLayout.lua), else it says so.
local Look = {}
ns.MeterDetailsLook = Look

local function round2(v) return math.floor(v * 100 + 0.5) / 100 end

-- The face key of the meter's font pickers (Look:FontPath) for a font file of the template.
local function faceKey(file)
    local T = ns.Theme
    if file == T.display then return "display" end
    return "body"
end

-- The meter settings of the Details look, a fresh table: `meter` (keys of the section "meter"),
-- `blizz` (Blizzard's Edit Mode values: barHeight, padding).
function Look.Values()
    local data = ns.DetailsProfileData
    local w = type(data) == "table" and type(data.instances) == "table" and data.instances[1]
    if type(w) ~= "table" or type(w.row_info) ~= "table" then return nil end
    local ri = w.row_info
    local texts = ri.texts or {}
    local name, value, last = texts[1] or {}, texts[2] or {}, texts[#texts] or {}
    local nf, vf = name.font or {}, value.font or {}
    local function x(t) return type(t.anchor) == "table" and type(t.anchor.x) == "number" and t.anchor.x or 0 end
    local overlay = type(ri.overlay_color) == "table" and ri.overlay_color[4] or 0.42
    local lane = type(ri.fixed_texture_background_color) == "table" and ri.fixed_texture_background_color[4] or 1
    local head = type(w.titlebar_texture_color) == "table" and w.titlebar_texture_color[4] or 1
    local shadow = (nf.outline or "") == "" and type(name.shadow) == "table"
    return {
        meter = {
            colorMode = ri.texture_class_colors and "class" or "amber",
            fill = round2(1 - overlay),
            barTexture = "flat", barRound = false, sheen = false, edge = false,
            laneColor = "comb", laneAlpha = lane,
            lightCap = 1,
            self = "off",
            nameFont = faceKey(nf.face), nameSize = nf.size or 13, nameColor = "text",
            valueFont = faceKey(vf.face), valueSize = vf.size or 13, valueColor = "white",
            textEdge = shadow and "shadow" or "none",
            row = { on = true, icon = { show = not ri.no_icon, side = "left", size = 0 },
                bar = { mode = "full", h = 4, gap = 2 },
                name = { point = "LEFT", x = x(name), y = 0 }, value = { point = "RIGHT", x = x(last), y = 0 },
                iconSet = "spec", nameMode = "full" },
            header = "dark", headerAlpha = round2(head), headLine = "none", sessionPill = false,
            -- "BoroUI Anton": the name Skins/Details.lua gives Anton in LibSharedMedia.
            titleFont = (type(w.attribute_text) == "table" and w.attribute_text.text_face == "BoroUI Anton") and "display" or "body",
            titleSize = type(w.attribute_text) == "table" and w.attribute_text.text_size or 13,
            chrome = "flat", cardAlpha = w.bg_alpha or 0, windowBg = "comb", border = w.fullborder_shown == true,
        },
        blizz = {
            barHeight = ri.height or 30,
            padding = math.floor(((type(ri.space) == "table" and ri.space.between) or 2) + 0.5),
        },
    }
end

-- Defaults of the section "meter" with the Details look laid over (Entries.lua). The text edge goes
-- in through the old switch `outline` (a string there names an outline): every stored profile
-- already holds `outline = true`, while `textEdge` is unset in most of them, and a new default
-- there would change their look without a click.
function Look.Defaults(base)
    local v = Look.Values()
    if not v then return base end
    for k, val in pairs(v.meter) do
        if k == "textEdge" then base.outline = val
        else base[k] = type(val) == "table" and ns.Copy(val) or val end
    end
    return base
end

-- The click (options page, row designer): the player's meter takes the Details look. Blizzard's
-- row height and spacing follow where BoroUI may write Blizzard's layout. Returns true when those
-- were written too, else false and the reason (BlizzLayout's lock).
function Look.Apply()
    local v = Look.Values()
    if not v then return false, "none" end
    local o = ns.Config:Get("meter")
    for k, val in pairs(v.meter) do o[k] = type(val) == "table" and ns.Copy(val) or val end
    local DMS = ns.DamageMeterSkin
    if DMS and DMS.ApplyAll then DMS.ApplyAll() end
    local BL = ns.MeterLayout
    local why = "none"
    if BL then why = BL.Locked() end  -- nil: BoroUI may write Blizzard's layout now
    local p = ns.Debug.Print
    if not why then
        BL.Set("barHeight", v.blizz.barHeight)
        BL.Set("padding", v.blizz.padding)
        p(L("Meter: Details-Look übernommen, Balkenhöhe %d und Abstand %d in Blizzards Layout."):format(
            v.blizz.barHeight, v.blizz.padding))
    else
        p(L("Meter: Details-Look übernommen. Balkenhöhe %d und Abstand %d stellst du im Edit Mode ein (oder erlaube BoroUI unter „Allgemein“, Blizzards Werte zu schreiben)."):format(
            v.blizz.barHeight, v.blizz.padding))
    end
    if ns.MeterOptions then ns.MeterOptions:Refresh() end
    return not why, why
end
