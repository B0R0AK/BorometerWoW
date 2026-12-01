local _, ns = ...

-- ForeverWisp (wish 01.12.2026). Its source is not public; names from the user's frame stacks:
-- the guide window ForeverWispFrame carries its slate surface in the texture
-- ForeverWispFrame.background (Viewer.lua); ForeverWispNavigation (the arrow with the distance)
-- has no surface of its own and stays as it is. The background gives way to a Borometer card
-- (lift gradient, hairline, light edge); ForeverWisp's own type, accent line, icons and buttons
-- stay. ForeverWisp may set its background again (colour, alpha), so a post-hook keeps it hidden.
-- The window joins Borometer's window look settings (opacity, border).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local busy = false
local function stayHidden(region, alpha)
    if busy or alpha == 0 then return end
    busy = true
    region:SetAlpha(0)
    busy = false
end

local function skin(f)
    local bg = f.background
    if Skin.IsWidget(bg) and type(bg.SetAlpha) == "function" then
        bg:SetAlpha(0)
        hooksecurefunc(bg, "SetAlpha", stayHidden)
    end
    local plate = Theme:Plate(f, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    if Skin.RegisterWindow then Skin.RegisterWindow("ForeverWisp", f, plate) end
end

Skin:Register("ForeverWisp", "ForeverWisp", function()
    Skin.Await("ForeverWispFrame", skin)
end)
