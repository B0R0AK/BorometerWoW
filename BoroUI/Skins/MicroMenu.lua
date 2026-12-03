local _, ns = ...

-- Micro menu (Blizzard_MicroMenu; WoW Forever: MicroMenu, a GridLayoutFrame, inside
-- MicroMenuContainer, an Edit Mode system). Its place and scale are the BoroUI frame around the
-- container (Modules/Holders: key "micromenu").
-- Redesigned 02.12.2026. The buttons are protected and belong to an Edit Mode system, so, like the
-- hookless window skins (Skins/Panels.lua): no field in any of Blizzard's tables, no
-- hooksecurefunc, no HookScript, no SetScript; the buttons only get regions (plates) and region
-- calls on Blizzard's own state textures. Nothing is anchored, sized, shown or hidden on a
-- protected frame. The states come from the client itself:
--   rest      Blizzard's "-Up" atlas, desaturated in soft ink (quiet, readable on the plate)
--   pointer   Blizzard hides the normal texture and shows its "-Mouseover" atlas as the highlight:
--             the symbol lights up in full colour, untouched
--   pressed and open window   Blizzard locks the button in PUSHED: its "-Down" atlas, tinted gold
--             (Glut rule: gold marks the active choice)
--   disabled  the "-Disabled" atlas in ash
-- Atlases are set again on every state change; desaturation and vertex colour stay.
-- Alerts stay Blizzard's and visible: FlashBorder and FlashContent (talents, collections),
-- NotificationOverlay, the performance bar of the main menu button, the portrait and the guild
-- emblem are not touched.
-- Styles (Leisten > Mikromenü): "buttons" tiles in a common bar, "bar" the bar alone, "icons"
-- neither. Optionally the menu shows only while the pointer is over it.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local MM = {}
ns.MicroMenuSkin = MM

ns.Config:Register("micromenu", { style = "buttons", fade = false })
local function cfg() return ns.Config:Get("micromenu") end

local tiles = setmetatable({}, { __mode = "k" })  -- button -> plate
local strip, stripPlate, poll

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

local function state(b, get, color)
    local t = type(b[get]) == "function" and b[get](b)
    if isWidget(t) then Skin.Tint(t, color, true) end
end

local function styleButton(b)
    if tiles[b] then return end
    Skin.Hide(b.Background)
    Skin.Hide(b.PushedBackground)
    state(b, "GetNormalTexture", C.inkSoft)
    state(b, "GetPushedTexture", C.gold)
    state(b, "GetDisabledTexture", C.dimmer)
    tiles[b] = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true, inset = 1, base = 3 })
end

-- The common bar: BoroUI's own frame in the menu (a child without layoutIndex is not laid out by
-- the grid), so it follows the menu's place, scale, alpha and visibility by itself.
local function makeStrip(menu)
    if strip then return end
    strip = CreateFrame("Frame", nil, menu)
    strip:SetPoint("TOPLEFT", menu, "TOPLEFT", -5, 4)
    strip:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", 5, -4)
    local level = type(menu.GetFrameLevel) == "function" and menu:GetFrameLevel()
    strip:SetFrameLevel(type(level) == "number" and level or 1)
    stripPlate = Theme:Plate(strip, { radius = R.popover, grad = Theme.grad.bar, ring = C.hairStrong, lit = true })
end

-- Fading until the pointer is over the menu: alpha on the container's holder (ours) or the menu.
local function fadeStep()
    local box = _G.BorometerHolder_micromenu or MicroMenuContainer
    if not isWidget(box) then return end
    -- The frame's own IsMouseOver: the global MouseIsOver is gone in 12.x (tested 01.12.2026).
    -- Written only when it changes; the box's own alpha is read, so a value set from elsewhere
    -- is corrected as before.
    local want = box:IsMouseOver(6, -6, -6, 6) and 1 or 0
    if type(box.GetAlpha) ~= "function" or box:GetAlpha() ~= want then box:SetAlpha(want) end
end

function Skin.ApplyMicroMenu()
    local style = cfg().style
    for _, plate in pairs(tiles) do plate:SetShown(style == "buttons") end
    if strip then strip:SetShown(style ~= "icons") end
    if cfg().fade and not poll then
        poll = ns.Scheduler:Every(0.2, fadeStep, Skin)
    elseif not cfg().fade and poll then
        ns.Scheduler:Cancel(poll)
        poll = nil
        local box = _G.BorometerHolder_micromenu or MicroMenuContainer
        if isWidget(box) then box:SetAlpha(1) end
    end
end

function MM.Tile(b) return tiles[b] end   -- tests
function MM.Strip() return strip, stripPlate end

Skin:Register("MicroMenu", "Blizzard_MicroMenu", function()
    local menu = rawget(_G, "MicroMenu")
    if not usable(menu) then return end
    -- The action-bar frame art around the buttons goes; the common bar takes its place.
    Skin.Hide(menu.BorderArt)
    Skin.Hide(menu.BackgroundArt)
    makeStrip(menu)
    for _, child in ipairs({ menu:GetChildren() }) do
        if usable(child) and isWidget(child.Background) and isWidget(child.PushedBackground) then styleButton(child) end
    end
    Skin.ApplyMicroMenu()
end)
