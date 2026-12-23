local _, ns = ...

-- Micro menu: one common bar behind Blizzard's signs; the tints sit on Blizzard's own state textures.
-- Protected buttons (addon code may not steer them): no field, hook (own code after Blizzard's) or
-- script on them, and no button is anchored, sized, shown or hidden. Only pictures on them change.
-- Alerts stay Blizzard's.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local MM = {}
ns.MicroMenuSkin = MM

ns.Config:Register("micromenu", { style = "bar", fade = false })
local function cfg() return ns.Config:Get("micromenu") end

local tiles = setmetatable({}, { __mode = "k" })  -- button -> plate
local hovers = setmetatable({}, { __mode = "k" }) -- button -> soft field, drawn by the game under the mouse
local strip, stripPlate, poll

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

local function state(b, get, color)
    local t = type(b[get]) == "function" and b[get](b)
    if isWidget(t) then Skin.Tint(t, color, true) end
end

-- Blizzard shows PushedBackground exactly while the button is pressed or its window is open.
-- Turned into a gold line, it marks the open window without any code of ours running.
local function makeMark(tex, b)
    tex:SetTexture(Theme.bar)
    tex:SetTexCoord(0, 1, 0, 1)
    Skin.Tint(tex, C.gold)
    tex:ClearAllPoints()
    tex:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 8, 2)
    tex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -8, 2)
    tex:SetHeight(2)
end

local function styleButton(b)
    if tiles[b] then return end
    Skin.Hide(b.Background)
    makeMark(b.PushedBackground, b)
    state(b, "GetNormalTexture", C.inkSoft)
    state(b, "GetPushedTexture", C.gold)
    state(b, "GetDisabledTexture", C.dimmer)
    tiles[b] = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true, inset = 1, base = 3 })
end

-- The parts only the bar style has: gold sign and soft field under the mouse, line at the open window.
local function barParts(b, on)
    b.PushedBackground:SetAlpha(on and 1 or 0)
    local lit = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
    if on and not hovers[b] then
        hovers[b] = Theme:Plate(b, { layer = "HIGHLIGHT", radius = R.control, fill = C.text, alpha = 0.1, ring = false, inset = 3 })
    elseif not hovers[b] then
        return  -- never was a bar: Blizzard's highlight is untouched
    end
    hovers[b]:SetShown(on)
    if not isWidget(lit) then return end
    lit:SetDesaturated(on)
    if on then Skin.Tint(lit, C.gold) else lit:SetVertexColor(1, 1, 1, 1) end
end

-- The common bar: BoroUI's own frame in the menu, not laid out by the grid.
local function makeStrip(menu)
    if strip then return end
    strip = CreateFrame("Frame", nil, menu)
    strip:SetAllPoints(menu)
    local level = type(menu.GetFrameLevel) == "function" and menu:GetFrameLevel()
    strip:SetFrameLevel(type(level) == "number" and level or 1)
    stripPlate = Skin.Strip(strip)
end

-- Fading until the pointer is over the menu: alpha on the container's holder (ours) or the menu.
local function fadeStep()
    local box = ns.Holder:IsHeld("micromenu") and _G.BorometerHolder_micromenu or MicroMenuContainer
    if not isWidget(box) then return end
    -- The frame's own IsMouseOver (the global MouseIsOver is gone in 12.x); written only on a change.
    local want = box:IsMouseOver(6, -6, -6, 6) and 1 or 0
    if type(box.GetAlpha) ~= "function" or box:GetAlpha() ~= want then box:SetAlpha(want) end
end

function Skin.ApplyMicroMenu()
    local style = cfg().style
    for b, plate in pairs(tiles) do
        plate:SetShown(style == "buttons")
        barParts(b, style == "bar")
    end
    if strip then strip:SetShown(style ~= "icons") end
    if cfg().fade and not poll then
        poll = ns.Scheduler:Every(0.2, fadeStep, Skin)
    elseif not cfg().fade and poll then
        ns.Scheduler:Cancel(poll)
        poll = nil
        local box = ns.Holder:IsHeld("micromenu") and _G.BorometerHolder_micromenu or MicroMenuContainer
        if isWidget(box) then box:SetAlpha(1) end
    end
end

function MM.Tile(b) return tiles[b] end   -- tests
function MM.Hover(b) return hovers[b] end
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
