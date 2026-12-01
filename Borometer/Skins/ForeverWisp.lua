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

-- The icon buttons in the guide's head (guides, settings, close: frame stacks 01.12.2026, each
-- with a bg texture and an icon): their slate square gives way to a forged Borometer button,
-- brighter edge under the pointer; the icons stay.
local function headButtons(f)
    for i = 1, f:GetNumChildren() do
        local b = select(i, f:GetChildren())
        if Skin.IsWidget(b) and Skin.IsWidget(b.bg) and Skin.IsWidget(b.icon) and type(b.bg.SetAlpha) == "function" then
            b.bg:SetAlpha(0)
            hooksecurefunc(b.bg, "SetAlpha", stayHidden)
            local plate = Theme:Plate(b, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true })
            b:HookScript("OnEnter", function() plate:SetFill(Theme.grad.lift3) plate:SetRing(C.ctlEdgeHi) end)
            b:HookScript("OnLeave", function() plate:SetFill(Theme.grad.lift2) plate:SetRing(C.ctlEdge) end)
        end
    end
end

-- The guide browser (ForeverWispBrowser, a window of its own): its own surface textures off, a
-- Borometer card under it. Its inner buttons keep ForeverWisp's look (their surface also shows
-- the selection).
local function browser(f)
    Skin.StripTextures(f)
    local plate = Theme:Plate(f, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    if Skin.RegisterWindow then Skin.RegisterWindow("ForeverWisp Browser", f, plate) end
end

local function skin(f)
    headButtons(f)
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
    Skin.Await("ForeverWispBrowser", browser)
end)
