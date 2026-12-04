local _, ns = ...
local L = ns.L

-- BigWigs: a bar style "BoroUI" through BigWigs' public interface (BigWigsAPI:RegisterBarStyle).
-- Only data: BigWigs itself writes the values into its settings when the player picks the style
-- (Options > Bars > Style), and every value stays adjustable there. BoroUI touches no frame of
-- BigWigs and none of its saved settings.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local BW = {}
ns.BigWigsSkin = BW
BW.KEY = "BoroUI"
BW.FONT, BW.BAR = "BoroUI Text", "Borometer Glanz"

local function rgba(c, a) return { c[1], c[2], c[3], a or c[4] or 1 } end

-- The style as BigWigs reads it (Plugins/BarStyles.lua lists the fields).
function BW.Style()
    return {
        barDecorationEnabled = true,
        barSpacing = 3,
        barHeight = 20,
        expBarHeight = 26,
        texture = BW.BAR,
        fill = false,
        fontName = BW.FONT,
        fontSizeNormal = 11,
        fontSizeEmphasized = 14,
        fontOutline = "OUTLINE",
        monochrome = false,
        borderName = "None",
        backgroundName = "None",
        icon = true,
        iconPosition = "LEFT",
        detachedIcon = true,
        iconOffset = 3,
        iconZoom = 0.08,
        iconKeepAspectRatio = true,
        alignText = "LEFT",
        textOffsetX = 4,
        alignTime = "RIGHT",
        timeOffsetX = -4,
        -- Amber is the design's fill colour; a bar about to end turns to the warning red.
        barColor = rgba(C.amber, 1),
        barEmphasized = rgba(C.neg, 1),
        barBackground = rgba(C.comb, 0.85),
        GetStyleName = function() return "BoroUI" end,
    }
end

-- Fonts and bar under the names the style uses (LibSharedMedia; BigWigs ships it).
local function media()
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not lsm then return end
    lsm:Register("font", BW.FONT, Theme.bodyBold)
    lsm:Register("font", "BoroUI Anton", Theme.display)
end

Skin:Register("BigWigs", "BigWigs", function()
    local api = rawget(_G, "BigWigsAPI")
    if type(api) ~= "table" or type(api.RegisterBarStyle) ~= "function" then
        ns.Debug.Print(L("BigWigs: Schnittstelle für Leistenstile fehlt, Stil übersprungen."))
        return
    end
    if type(api.GetBarStyle) == "function" and api:GetBarStyle(BW.KEY) then return end
    media()
    api:RegisterBarStyle(BW.KEY, BW.Style())
    BW.on = true
end)
