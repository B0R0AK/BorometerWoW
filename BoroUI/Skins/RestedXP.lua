local _, ns = ...

-- A BoroUI theme for RestedXP's guides, through its global RXPGuides_Themes.
-- Colours, a font and texture paths only; none of RestedXP's frames is touched.
local Theme = ns.Theme
local C = Theme.color

local function rgba(c, a) return { c[1], c[2], c[3], a or 1 } end

-- Art from RestedXP's own dark set (the default set left a blue banner).
local RXP_TEXTURES = "Interface/AddOns/RXPGuides/Textures/DarkMode/"

_G.RXPGuides_Themes = _G.RXPGuides_Themes or {}
table.insert(_G.RXPGuides_Themes, {
    name = "BoroUI",
    displayName = "BoroUI",
    author = "BoroUI",
    applicable = true,
    -- Window ground: comb2 (the warm content surface of BoroUI's cards); the bars below: comb.
    background = rgba(C.comb2, 0.95),
    bottomFrameBG = rgba(C.comb, 1),
    -- Lines between parts and around the window: BoroUI's warm ridge, not a bright edge.
    bottomFrameHighlight = rgba(C.ridge, 1),
    borderColor = rgba(C.ridge, 1),
    -- The active step's tick and the map pins: amber (selection carries gold, Glut rule).
    mapPins = rgba(C.amber, 1),
    tooltip = Theme:Code(C.gold),
    textColor = { C.text[1], C.text[2], C.text[3] },
    font = Theme.bodyBold,
    texturePath = RXP_TEXTURES,
    headerTexture = "rxp-banner",
    bgTextures = { edge = "Interface/BUTTONS/WHITE8X8", bottom = "Interface/BUTTONS/WHITE8X8" },
    edges = { edge = RXP_TEXTURES .. "rxp-borders", guideName = RXP_TEXTURES .. "rxp-borders" },
})
