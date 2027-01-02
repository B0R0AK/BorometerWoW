local ns = BoroUI_NS

-- What the stage of the unit frames is operated with: the state buttons, the tool bar at the picked
-- part, the mouse wheel. Parts: DesignBench.lua.
local OF = ns.OwnFramesModule
local D, K = OF.Designer, ns.DesignKit
local G, S = D.Get, D.Stage
local T = {}
D.Tools = T

-- One step larger (1) or smaller (-1) -------------------------------------------------------------
-- A bar changes its height, everything else its size. merge: steps with the same key are one undo step.
function T.Step(dir, merge)
    local key = D.Picked()
    if not key then return end
    local e, field, min, max, now = G.entry(key), "size", 8, 40, nil
    if G.isBar[key] then
        field, min, max, now = "h", 1, 60, select(2, G.barSize(key))
    else
        now = G.size(key)
    end
    local v = math.max(min, math.min(max, now + dir))
    if v == now then return end
    D.Change(function()
        e = G.entry(key, true)
        -- A block on a side of the frame stays anchored there.
        if not e.x and not e.side then e.x, e.y = G.place(key) end
        if e.show == nil then e.show = G.shown(key) end
        if G.isBar[key] then e.w, e.h = G.barSize(key) end
        e[field] = v
        D.Apply()
    end, merge)
    D.redraw()
end

-- The wheel over the picked part.
function T.Wheel(dir)
    T.Step(dir > 0 and 1 or -1, "wheel")
end

-- Grips and tool bar ----------------------------------------------------------------------------------
-- Places both at the box of the picked part; without one they hide.
function T.Refresh(box, x, y)
    if not T.bar then return end
    local key = D.Picked()
    if not (key and box) then return T.bar.Place(nil) end
    -- "A" stands for a text; symbols, bars and aura blocks show the plain signs.
    local text = G.isText[key] == true
    T.bar.Place(box, { x = x, y = y, w = box:GetWidth() or 0, h = box:GetHeight() or 0, top = D.StageTop(), text = text,
        aligned = text and D.IsAligned or nil })
end
-- While a part is dragged the bar is out of the way.
function T.HideBar() if T.bar then T.bar:Hide() end end

-- Only the states this frame knows, the shown one lit.
function T.RefreshStates() if T.states then T.states.Refresh(S.state, S.Knows) end end

function T.Build(canvas, preview)
    T.states = K.StateButtons(canvas, S.STATES, 100, S.Set, 24)
    T.bar, T.grips = K.ToolBar(canvas, preview, { step = T.Step, align = function(where) D.Align(where) end,
        hide = function() D.Remove(D.Picked()) end })
end
