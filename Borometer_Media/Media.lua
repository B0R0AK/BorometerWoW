-- Registers the Borometer bar textures with LibSharedMedia-3.0.
-- Brings no copy of the library: Plater, SharedMedia, Details! and most UI packs embed it.
-- If none has loaded it yet, we retry on every ADDON_LOADED until one does.
local _, ns = ...

local PATH = "Interface\\AddOns\\Borometer_Media\\Textures\\"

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
    -- Overlays: white with alpha, meant to sit on top of another bar (shields, incoming heals).
    ["Borometer Absorb"] = "absorb",
    ["Borometer Heilung"] = "heilung",
}
local backgrounds = {
    ["Borometer Hintergrund"] = "hintergrund",
    ["Borometer Glatt Hintergrund"] = "glatt_hg",
    ["Borometer Glanz Hintergrund"] = "glanz_hg",
    ["Borometer Kante Hintergrund"] = "kante_hg",
    ["Borometer Glut Hintergrund"] = "glut_hg",
    ["Borometer Rillen Hintergrund"] = "rillen_hg",
    ["Borometer Welle Hintergrund"] = "welle_hg",
    -- Same gaps as the segmented bars; pick the matching one as bar background.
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
    -- Not backgrounds in the strict sense, but LibSharedMedia has no type for them.
    ["Borometer Funke"] = "funke",
    ["Borometer Ziel-Glühen"] = "ziel_glow",
    ["Borometer Bedrohung-Glühen"] = "bedrohung_glow",
}
-- Backdrop edge file: 8 tiles (left, right, top, bottom, corners), corners cut diagonally.
local borders = {
    ["Borometer Rahmen"] = "rahmen",
}

-- Global table for addons without LibSharedMedia: name -> file path.
BorometerMedia = { statusbar = {}, background = {}, border = {} }
for name, file in pairs(statusbars) do BorometerMedia.statusbar[name] = PATH .. file .. ".tga" end
for name, file in pairs(backgrounds) do BorometerMedia.background[name] = PATH .. file .. ".tga" end
for name, file in pairs(borders) do BorometerMedia.border[name] = PATH .. file .. ".tga" end
ns.media = BorometerMedia

local function register()
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not LSM then return false end
    for kind, list in pairs(BorometerMedia) do
        for name, path in pairs(list) do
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
