-- BoroMedia: BoroUI's bar textures, frames and glows, registered with LibSharedMedia-3.0
-- for Plater, Platynator, Details and every addon that reads it.
-- Brings no copy of the library: Plater, SharedMedia, Details! and most UI packs embed it.
-- If none has loaded it yet, we retry on every ADDON_LOADED until one does.
-- The files come from tools/gen-boromedia.py. The names below are what other addons store
-- in their settings: never rename them.
local _, ns = ...

local PATH = "Interface\\AddOns\\BoroUI\\BoroMedia\\Textures\\"

-- Bars exist once per tier (folder DPI96: 267 x 33, DPI144: 400 x 50), same file names.
local BAR_EXT = ".png"
local TIERS = { 96, 144 }

local statusbars = {
    ["Borometer Glatt"] = "glatt",
    ["Borometer Glanz"] = "glanz",
    ["Borometer Kante"] = "kante",
    ["Borometer Glut"] = "glut",
    ["Borometer Rillen"] = "rillen",
    ["Borometer Welle"] = "welle",
    ["Borometer Segmente 20"] = "segmente20",
    ["Borometer Segmente 10"] = "segmente10",
    ["Borometer Segmente 5"] = "segmente5",
    ["Borometer Klinge"] = "klinge",
    ["Borometer Klinge Segmente"] = "klinge_segmente",
    ["Borometer Klinge Raster"] = "klinge_raster",
    ["Borometer Chevron"] = "chevron",
    ["Borometer Waben"] = "waben",
    ["Borometer LED"] = "led",
    ["Borometer Gebürstet"] = "gebuerstet",
    ["Borometer Glutadern"] = "glutadern",
    ["Borometer Doppelstrich"] = "doppelstrich",
    ["Borometer Stahl"] = "stahl",
    ["Borometer Schmiede"] = "schmiede",
    ["Borometer Niete"] = "niete",
    ["Borometer Kerbe"] = "kerbe",
    ["Borometer Pfeil"] = "pfeil",
    -- Overlays: white with alpha, meant to sit on top of another bar (shields, incoming heals).
    ["Borometer Absorb"] = "absorb",
    ["Borometer Heilung"] = "heilung",
}
-- Same shape as the bar of the same name; pick the matching one as bar background.
local backgrounds = {
    ["Borometer Hintergrund"] = "hintergrund",
    ["Borometer Glatt Hintergrund"] = "glatt_hg",
    ["Borometer Glanz Hintergrund"] = "glanz_hg",
    ["Borometer Kante Hintergrund"] = "kante_hg",
    ["Borometer Glut Hintergrund"] = "glut_hg",
    ["Borometer Rillen Hintergrund"] = "rillen_hg",
    ["Borometer Welle Hintergrund"] = "welle_hg",
    ["Borometer Segmente 20 Hintergrund"] = "segmente20_hg",
    ["Borometer Segmente 10 Hintergrund"] = "segmente10_hg",
    ["Borometer Segmente 5 Hintergrund"] = "segmente5_hg",
    ["Borometer Klinge Hintergrund"] = "klinge_hg",
    ["Borometer Klinge Segmente Hintergrund"] = "klinge_segmente_hg",
    ["Borometer Klinge Raster Hintergrund"] = "klinge_raster_hg",
    ["Borometer Chevron Hintergrund"] = "chevron_hg",
    ["Borometer Waben Hintergrund"] = "waben_hg",
    ["Borometer LED Hintergrund"] = "led_hg",
    ["Borometer Gebürstet Hintergrund"] = "gebuerstet_hg",
    ["Borometer Glutadern Hintergrund"] = "glutadern_hg",
    ["Borometer Doppelstrich Hintergrund"] = "doppelstrich_hg",
    ["Borometer Stahl Hintergrund"] = "stahl_hg",
    ["Borometer Schmiede Hintergrund"] = "schmiede_hg",
    ["Borometer Niete Hintergrund"] = "niete_hg",
    ["Borometer Kerbe Hintergrund"] = "kerbe_hg",
    ["Borometer Pfeil Hintergrund"] = "pfeil_hg",
}
-- Per tier like the bars (spark 16 x 32 / 24 x 48, glows 256 x 64 / 384 x 96).
-- Not backgrounds in the strict sense, but LibSharedMedia has no type for them.
local extras = {
    ["Borometer Funke"] = "funke",
    ["Borometer Ziel-Glühen"] = "ziel_glow",
    ["Borometer Bedrohung-Glühen"] = "bedrohung_glow",
    ["Borometer Schatten"] = "schatten_glow",
}
-- Backdrop edge files, 8 tiles, per tier (tile 16 / 24 and 32 / 48). "Rahmen": solid, corners cut diagonally.
-- "Rahmen Rund": a line with round corners; inset the backdrop by about a quarter of the edge size.
local borders = {
    ["Borometer Rahmen"] = "rahmen",
    ["Borometer Rahmen Rund"] = "rahmen_rund",
}

local function build(dpi)
    local dir = PATH .. "DPI" .. dpi .. "\\"
    local set = { statusbar = {}, background = {}, border = {} }
    for name, file in pairs(statusbars) do set.statusbar[name] = dir .. file .. BAR_EXT end
    for name, file in pairs(backgrounds) do set.background[name] = dir .. file .. BAR_EXT end
    for name, file in pairs(extras) do set.background[name] = dir .. file .. BAR_EXT end
    for name, file in pairs(borders) do set.border[name] = dir .. file .. BAR_EXT end
    return set
end

-- The larger bars from 1440 physical pixels of screen height on.
local function pickTier()
    if type(GetPhysicalScreenSize) == "function" then
        local ok, _, height = pcall(GetPhysicalScreenSize)
        if ok and type(height) == "number" and height >= 1440 then return 144 end
    end
    return 96
end

-- Global table for addons without LibSharedMedia: kind -> name -> file path of the chosen tier.
-- paths[96] and paths[144] hold both tiers for addons that want to choose themselves.
local paths = {}
for _, dpi in ipairs(TIERS) do paths[dpi] = build(dpi) end
local dpi = pickTier()
BorometerMedia = {
    statusbar = paths[dpi].statusbar,
    background = paths[dpi].background,
    border = paths[dpi].border,
    dpi = dpi,
    paths = paths,
}
BoroMedia = BorometerMedia
ns.media = BorometerMedia

local KINDS = { "statusbar", "background", "border" }

local function register()
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not LSM then return false end
    for _, kind in ipairs(KINDS) do
        for name, path in pairs(BorometerMedia[kind]) do
            LSM:Register(kind, name, path)
        end
    end
    return true
end

if not register() then
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(self)
        if register() then
            self:UnregisterEvent("ADDON_LOADED")
        end
    end)
end
