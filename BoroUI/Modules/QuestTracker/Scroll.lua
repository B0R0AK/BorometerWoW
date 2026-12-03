local _, ns = ...

-- Scrolling BoroUI's quest tracker with the mouse wheel (wish 02.12.2026: "Warum kann ich den
-- Tracker nicht scrollen?"). The card keeps its highest height and its head band; below it the
-- list moves by whole items (a section head or an entry), so the pooled rows, the section heads
-- and the fixed top edge stay as they are and no row is cut. Pop-up hints and the head stay put.
-- That there is more shows only a narrow thumb at the right edge (Theme.color.thumb, as in the
-- settings window) - no "+N weitere" lines (wish: "Die Hinweiszeilen können weg"). With the
-- setting "Mit dem Mausrad scrollen" off the list is cut at the highest height without any sign.
--
-- The offset lasts for the session, is clamped when the list gets shorter and does not jump back on
-- updates. The wheel is taken only while there is something to scroll (otherwise the camera zooms)
-- and never while the layout is frozen in combat (a quest item button shows: the secure buttons
-- cannot follow, Items.lua); out of combat the buttons move with their rows and hide with them.
local Scroll = {}
ns.QuestTrackerScroll = Scroll
local Theme = ns.Theme
local C = Theme.color

Scroll.offset = 0    -- items above the visible part
Scroll.items, Scroll.below = 0, 0

local frame, thumb, onChange
local wheelOn = false

local function wheel(_, delta)
    if delta > 0 and Scroll.offset > 0 then
        Scroll.offset = Scroll.offset - 1
    elseif delta < 0 and Scroll.below > 0 then
        Scroll.offset = Scroll.offset + 1
    else
        return
    end
    if onChange then onChange() end
end
Scroll.Wheel = wheel

function Scroll.Attach(f, changed)
    frame, onChange = f, changed
    thumb = f:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(Theme.bar)
    thumb:SetVertexColor(C.thumb[1], C.thumb[2], C.thumb[3], 1)
    thumb:SetWidth(3)
    thumb:Hide()
    f:SetScript("OnMouseWheel", wheel)
    f:EnableMouseWheel(false)
    Scroll.thumb = thumb
end

local function setWheel(on)
    if on == wheelOn then return end
    wheelOn = on
    frame:EnableMouseWheel(on)
end
function Scroll.WheelOn() return wheelOn end

-- A layout starts: nothing counted yet.
function Scroll.Begin()
    Scroll.items, Scroll.below = 0, 0
end

-- The next item of the list: "skip" (above the visible part), "below" (past the highest height:
-- everything after it is below too) or "draw".
function Scroll.Next(full)
    local n = Scroll.items + 1
    Scroll.items = n
    if n <= Scroll.offset then return "skip" end
    if full or Scroll.below > 0 then
        Scroll.below = Scroll.below + 1
        return "below"
    end
    return "draw"
end

-- The frozen layout in combat: no scrolling.
function Scroll.Freeze() if frame then setWheel(false) end end

-- A layout ended. o: the settings, height: the tracker's height, open: rows are shown. Returns true
-- when the offset was clamped (the list got shorter) and the layout has to run again.
function Scroll.Finish(o, height, open)
    local items = Scroll.items
    -- Folded, nothing is counted: the offset waits for the list to open again.
    if open and Scroll.offset > 0 and (Scroll.offset >= items or o.wheelScroll == false) then
        Scroll.offset = o.wheelScroll == false and 0 or math.max(0, items - 1)
        return true
    end
    -- Nothing below but scrolled: try one item further up (the list got shorter or the last item
    -- was reached with room to spare); if that cuts the end again, back by one and hold there.
    if open and Scroll.trying then
        Scroll.trying = false
        if Scroll.below > 0 then
            Scroll.offset, Scroll.hold = Scroll.offset + 1, true
            return true
        end
    end
    -- Held at the end: the try is not repeated until the list, the height, the limit or the offset changes
    -- (it ran on every layout before, three layouts for each quest event).
    if Scroll.hold then
        if not open then
            Scroll.hold, Scroll.heldItems = false, nil
        elseif Scroll.heldItems == nil then
            Scroll.heldItems, Scroll.heldHeight, Scroll.heldOffset = items, height, Scroll.offset
            Scroll.heldMax = o.maxHeight
        elseif Scroll.heldItems ~= items or Scroll.heldHeight ~= height or Scroll.heldOffset ~= Scroll.offset
            or Scroll.heldMax ~= o.maxHeight then
            Scroll.hold, Scroll.heldItems = false, nil
        end
    end
    if open and Scroll.below == 0 and Scroll.offset > 0 and not Scroll.hold then
        Scroll.offset, Scroll.trying = Scroll.offset - 1, true
        return true
    end
    local can = open and o.wheelScroll ~= false and (Scroll.offset > 0 or Scroll.below > 0)
    setWheel(can and true or false)
    if not can then
        thumb:Hide()
        return false
    end
    -- The thumb: its length is the visible share of the items, its place the share above.
    local head = ns.QuestTrackerCard.HEAD
    local track = math.max(1, height - head - 6)
    local visible = math.max(1, items - Scroll.offset - Scroll.below)
    local len = math.max(12, math.floor(track * visible / items))
    local hidden = items - visible
    local top = hidden > 0 and math.floor((track - len) * Scroll.offset / hidden) or 0
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -(head + 3 + top))
    thumb:SetHeight(len)
    thumb:Show()
    return false
end
