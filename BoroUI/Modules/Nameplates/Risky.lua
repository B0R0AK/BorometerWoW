local _, ns = ...

-- Parts of BoroUI's nameplates (the small frames over units) that are still in test. Each has its
-- own switch and is off at first: a click area that fits the drawn plate, and two of Blizzard's own
-- extras made visible again. None of them may ever cost a plate: every call that could fail is caught.
local M = ns.Nameplates

local function cfg() return M.Config() end

-- A click area of BoroUI's own -------------------------------------------------------------------
-- Blizzard sets the area the mouse reacts to around its own (now invisible) bar. The game lets an
-- addon change it only at certain moments (CanChangeHitTestPoints): outside a fight, and in a fight
-- in the moment a plate gets its unit. Blizzard sets its own area again with every new unit.
local hits = setmetatable({}, { __mode = "k" })  -- plate -> { frame, saved, ours }

function M.HitTake(f, plate)
    if not (cfg().hitArea and f.at) or type(plate.CanChangeHitTestPoints) ~= "function" then return end
    local ok, can = pcall(plate.CanChangeHitTestPoints, plate)
    if not (ok and can == true) then return end
    local h = hits[plate] or { frame = CreateFrame("Frame", nil, plate) }
    hits[plate] = h
    local got, points = pcall(plate.GetHitTestPoints, plate)
    if not (got and type(points) == "table") then return end  -- nothing to give back later: hands off
    if not h.ours then h.saved = points end
    -- The area hangs on the plate itself, not on BoroUI's frame: that one goes back to the pool.
    local o, d, hit = cfg(), M.Design(), f.at.hit
    local w, high = f.fitted or d.width, d.height
    h.frame:SetScale(o.scale * (f.kindScale or 1))
    h.frame:SetSize(w + hit[1] + hit[3], high + hit[2] + hit[4])
    h.frame:ClearAllPoints()
    h.frame:SetPoint("CENTER", plate, "CENTER", f.at.shiftX + (hit[3] - hit[1]) / 2, o.offsetY + (hit[2] - hit[4]) / 2)
    h.ours = pcall(plate.SetAllHitTestPoints, plate, h.frame)
end

-- The plate goes back to Blizzard: its own area again, when the game allows the change right now.
-- If not, BoroUI's area stays where the plate was drawn until Blizzard sets its own with the next unit.
function M.HitGive(plate)
    local h = plate and hits[plate]
    if not (h and h.ours) then return end
    local ok, can = pcall(plate.CanChangeHitTestPoints, plate)
    if ok and can == true and pcall(plate.SetHitTestPoints, plate, h.saved) then h.ours, h.saved = false, nil end
end
function M.HitOf(plate) return hits[plate] end  -- tests

-- Blizzard's extras ------------------------------------------------------------------------------
-- BoroUI makes Blizzard's frame invisible by its alpha (how see-through it is). Two of its children
-- may ignore that alpha and show again, each with its own switch: the widgets (quest bars at
-- enemies) and Blizzard's own soft target icon (BoroUI draws that sign itself as the part `loot`).
local EXTRAS = { "WidgetContainer", "SoftTargetFrame" }
local SWITCH = { WidgetContainer = "widgets", SoftTargetFrame = "softIcon" }
local lit = setmetatable({}, { __mode = "k" })

function M.WidgetsShow(theirs)
    local o = cfg()
    for _, key in ipairs(EXTRAS) do
        local w = o[SWITCH[key]] and theirs[key]
        if type(w) == "table" and type(w.SetIgnoreParentAlpha) == "function" and pcall(w.SetIgnoreParentAlpha, w, true) then
            lit[w] = true
        end
    end
end
function M.WidgetsBack(theirs)
    for _, key in ipairs(EXTRAS) do
        local w = theirs[key]
        if type(w) == "table" and lit[w] then
            lit[w] = nil
            pcall(w.SetIgnoreParentAlpha, w, false)
        end
    end
end
