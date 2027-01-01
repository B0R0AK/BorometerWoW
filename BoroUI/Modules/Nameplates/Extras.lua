local _, ns = ...

-- Which nameplate (the small frame over a unit) is under the pointer; Highlight.lua marks it. The game says when the
-- pointer reaches a unit (UPDATE_MOUSEOVER_UNIT) but not when it leaves: while one plate is lit, a
-- slow tick asks whether it still is the one. No plate lit, no tick.
local M = ns.Nameplates
local plain = ns.IsPlain

local hot, task  -- the lit frame, and the tick while there is one

-- A plain "yes" of the game; a hidden answer (a "secret value") counts as no.
local function yes(v) return plain(v) and v == true end

local function stop()
    if task then ns.Scheduler:Cancel(task) end
    task = nil
end

local function look()
    if hot and hot.unit and yes(UnitIsUnit(hot.unit, "mouseover")) then return end
    if hot then M.PaintHover(hot, false) end
    hot = nil
    if yes(UnitExists("mouseover")) then
        for unit, f in pairs(M.byUnit) do
            if yes(UnitIsUnit(unit, "mouseover")) then
                hot = f
                M.PaintHover(f, true)
                break
            end
        end
    end
    if not hot then stop() end
end
local function tick() ns.Debug.Guard("Nameplates", look) end

-- The pointer reached a unit.
function M.Mouseover()
    tick()
    if hot and not task then task = ns.Scheduler:Every(0.1, tick, M) end
end

-- A frame goes back to the pool.
function M.HoverDrop(f)
    f.hover:Hide()
    f.isHover = false
    if hot == f then hot = nil end
end

function M.MouseoverStop()
    hot = nil
    stop()
end
function M.Hot() return hot, task ~= nil end  -- tests
