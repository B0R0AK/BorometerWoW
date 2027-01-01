local _, ns = ...

-- What marks a nameplate (the small frame over a unit): the player's target, the unit under the
-- pointer and the focus. Each state has its own means in the settings (`highlight`): an edge or
-- line, a soft light behind the bar, a lighter name or a gold number, arrows beside the bar.
-- Gold is the target's alone (it is the selection); pointer and focus get a light neutral tone.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local tint, around, font, ink = M.Tint, M.Around, M.Font, M.Ink

M.ARROWS = { { "triangle", "Dreieck" }, { "chevron", "Winkel" }, { "double", "Doppelt" } }
local FILE = {}
for _, e in ipairs(M.ARROWS) do FILE[e[1]] = "Interface\\AddOns\\BoroUI\\Media\\plate-arrow-" .. e[1] .. ".tga" end
local LEAN = 0.16  -- how far an arrow leans in the slanted designs, as a share of its width

-- The arrows are one part: size, gap to the bar, x (towards the bar) and y, the same on both sides.
function M.MarksLayout(f, d)
    local p = d.parts.arrows
    local size, y = p.size, (p.y or 0) + (f.at.arrowY or 0)
    local out, past = (p.gap or 4) - (p.x or 0), f.at.arrowOut
    local file = FILE[p.form] or FILE.triangle
    for i, a in ipairs(f.arrows) do
        local left = i == 1
        a:SetTexture(file)
        a:SetSize(size, size)
        a:ClearAllPoints()
        local far = out + (past and past[i] or 0)  -- past the level box or the number beside the bar
        a:SetPoint(left and "RIGHT" or "LEFT", f, left and "LEFT" or "RIGHT", left and -far or far, y)
        -- The picture points right; the right arrow is its mirror. Slanted designs shift its top sideways.
        local l, r, k = left and 0 or 1, left and 1 or 0, f.slant and (left and LEAN or -LEAN) or 0
        a:SetTexCoord(l - k, 0, l + k, 1, r - k, 0, r + k, 1)
    end
end

-- The means of the plate's state right now, and whether that state is the target. nil: not marked.
local function state(f, o)
    local h = o.highlight
    if f.isTarget and o.target then return h.target, true end
    if f.isHover and o.mouseover then return h.mouse, false end
    if f.isFocus and o.focus then return h.focus, false end
end

-- Marks the player's target and focus and the plate under the pointer, and dims plates that are
-- not the target. All three arrive as plain yes or no; a hidden answer never gets here.
function M.PaintTarget(f, target, focus, dimmed)
    local o, d = M.Config(), M.Design()
    if not d then return end
    f.isTarget, f.isFocus, f.isDim = target, focus, dimmed
    M.Zoom(f, target)
    local m, picked = state(f, o)
    local c = picked and C.gold or C.ctlEdgeHi
    local bars = not f.nameOnly and d.parts.health.show
    local edge = m ~= nil and m.edge
    local gold = picked and m.text
    local p = d.parts.percent
    if f.slant then
        -- The line of the design "Plakat" is thin: the target's is thicker.
        local h = d.height + (picked and edge and f.design == "slant" and 2 or 0)
        if h ~= f.cutH then
            f:SetHeight(h)
            M.Cut(f, h)
        end
        f.under:SetShown(bars and edge)
        f.under:SetHeight(edge and m.edgeSize + 1 or 2)
        tint(f.under, c)
        font(f.percent, Theme.display, p.size * (gold and 1.25 or 1), gold and C.gold or C.text)
    else
        -- The edge is counted in pixels of the screen, so it stays sharp at any scale.
        tint(f.rim, edge and c or C.pitch)
        around(f.rim, f, Theme.PixelSize(f) * (edge and m.edgeSize or 1))
        if f.design == "boro" then ink(f.percent, gold and C.gold or C.text) end
    end
    local lift = m ~= nil and not picked and m.text
    if lift ~= f.lift then
        f.lift = lift
        M.PaintTone(f, f.tone)
    end
    local glow = bars and m ~= nil and m.glow
    f.halo:SetShown(glow)
    if glow then tint(f.halo, c, m.glowAlpha) end
    local arrows = bars and m ~= nil and m.arrows and d.parts.arrows.show
    for _, a in ipairs(f.arrows) do
        a:SetShown(arrows)
        if arrows then tint(a, c, picked and 1 or 0.75) end
    end
    f.focus:SetShown(bars and focus and o.focus and d.parts.focus.show)
    f:SetAlpha(dimmed and o.dim or 1)
end

-- The plate under the pointer: a light wash on its bar, and the means of the state "mouse".
function M.PaintHover(f, on)
    on = on and M.Config().mouseover and true or false
    f.isHover = on
    f.hover:SetShown(on and not f.nameOnly)
    M.PaintTarget(f, f.isTarget or false, f.isFocus or false, f.isDim or false)
end
