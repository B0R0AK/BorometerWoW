local _, ns = ...
local L = ns.L

-- "Details look" for Blizzard's meter: meter settings read from the Details profile template;
-- defaults of new profiles and a template applied on click.
local Look = {}
ns.MeterDetailsLook = Look

local function round2(v) return math.floor(v * 100 + 0.5) / 100 end

-- Font picker key for a font file of the template.
local function faceKey(file)
    local T = ns.Theme
    if file == T.display then return "display" end
    return "body"
end

-- The look's settings, a fresh table: `meter` (section "meter") and `blizz` (barHeight, padding).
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
            self = "off", hover = true,
            nameFont = faceKey(nf.face), nameSize = nf.size or 13, nameColor = "text",
            valueFont = faceKey(vf.face), valueSize = vf.size or 13, valueColor = "white",
            textEdge = shadow and "shadow" or "none",
            row = { on = true, icon = { show = not ri.no_icon, side = "left", size = 0 },
                bar = { mode = "full", h = 4, gap = 2 },
                name = { point = "LEFT", x = x(name), y = 0 }, value = { point = "RIGHT", x = x(last), y = 0 },
                iconSet = "spec", nameMode = "full" },
            header = "theme", headerAlpha = round2(head), headLine = "none", sessionPill = false,
            -- "BoroUI Anton" is Anton's name in LibSharedMedia.
            titleFont = (type(w.attribute_text) == "table" and w.attribute_text.text_face == "BoroUI Anton") and "display" or "body",
            titleSize = type(w.attribute_text) == "table" and w.attribute_text.text_size or 13,
            chrome = "flat", cardAlpha = w.bg_alpha or 0, windowBg = "comb", border = w.fullborder_shown == true,
            -- Details draws its head buttons a little faint and shows the fight's time.
            headButtons = w.menu_icons_alpha or 1,
            timer = not (type(w.attribute_text) == "table" and w.attribute_text.show_timer == false),
        },
        -- Blizzard's own settings (Edit Mode) that belong to the look.
        blizz = {
            barHeight = ri.height or 30,
            padding = math.floor(((type(ri.space) == "table" and ri.space.between) or 2) + 0.5),
            numbers = 2,          -- "complete": total, per second and share, like Details' three numbers
            classColor = true,    -- without it Blizzard hands out no class colour
            specIcon = not ri.no_icon,
        },
    }
end

-- Meter defaults with the look laid over. The text edge goes in through the old switch `outline`,
-- so stored profiles keep their look.
function Look.Defaults(base)
    local v = Look.Values()
    if not v then return base end
    for k, val in pairs(v.meter) do
        if k == "textEdge" then base.outline = val
        else base[k] = type(val) == "table" and ns.Copy(val) or val end
    end
    return base
end

-- Applies the look on click; returns true when Blizzard's row height and spacing were written too,
-- else false and the reason.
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
        for key, value in pairs(v.blizz) do BL.Set(key, value) end
        p(L("Meter: Details-Look übernommen, auch in Blizzards Layout: Balkenhöhe %d, Abstand %d, Zahlen vollständig, Klassenfarbe an, Spec-Symbol aus."):format(
            v.blizz.barHeight, v.blizz.padding))
    else
        p(L("Meter: Details-Look übernommen. Im Edit Mode stellst du noch ein: Balkenhöhe %d, Abstand %d, Zahlen vollständig, Klassenfarbe an, Spec-Symbol aus (oder erlaube BoroUI unter „Allgemein“, Blizzards Werte zu schreiben)."):format(
            v.blizz.barHeight, v.blizz.padding))
    end
    if ns.MeterOptions then ns.MeterOptions:Refresh() end
    return not why, why
end
