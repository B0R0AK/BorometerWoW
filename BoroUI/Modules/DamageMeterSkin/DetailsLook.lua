local _, ns = ...
local L = ns.L

-- "Details look" for Blizzard's meter: defaults of new profiles and a template applied on click.
local Look = {}
ns.MeterDetailsLook = Look

-- The look's settings, a fresh table: `meter` (section "meter") and `blizz` (barHeight, padding).
-- Fixed values: BoroUI's skin for Details went its own way since (a table with class symbols),
-- Blizzard's meter keeps this look.
function Look.Values()
    return {
        meter = {
            colorMode = "class",
            fill = 0.58,
            barTexture = "flat", barRound = false, sheen = false, edge = false,
            laneColor = "comb", laneAlpha = 1,
            lightCap = 1,
            self = "off", hover = true,
            nameFont = "body", nameSize = 13, nameColor = "text",
            valueFont = "display", valueSize = 13, valueColor = "white",
            textEdge = "shadow",
            row = { on = true, icon = { show = false, side = "left", size = 0 },
                bar = { mode = "full", h = 4, gap = 2 },
                name = { point = "LEFT", x = 3, y = 0 }, value = { point = "RIGHT", x = 0, y = 0 },
                iconSet = "spec", nameMode = "full" },
            header = "theme", headerAlpha = 0.97, headLine = "none", sessionPill = false,
            titleFont = "display", titleSize = 13,
            chrome = "flat", cardAlpha = 0, windowBg = "comb", border = false,
            -- The head buttons a little faint; the fight's time is shown.
            headButtons = 0.85,
            timer = true,
        },
        -- Blizzard's own settings (Edit Mode) that belong to the look.
        blizz = {
            barHeight = 30,
            padding = 4,
            numbers = 2,          -- "complete": total, per second and share
            classColor = true,    -- without it Blizzard hands out no class colour
            specIcon = false,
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
    local DMS = ns.DamageMeterSkin
    -- What only the look "Schmal" sets goes back to its default first, else the two looks would mix.
    local defaults = ns.Config:Defaults("meter")
    local lean = ns.Copy(DMS and DMS.LEAN or {})
    lean.iconStyle = true  -- set by the start profiles and the look "Streifen"
    for k in pairs(lean) do
        if v.meter[k] == nil then o[k] = type(defaults[k]) == "table" and ns.Copy(defaults[k]) or defaults[k] end
    end
    for k, val in pairs(v.meter) do o[k] = type(val) == "table" and ns.Copy(val) or val end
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
