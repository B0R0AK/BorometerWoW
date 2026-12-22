local _, ns = ...

-- Mouse wheel scrolling of the tracker by whole items, with a thumb at the right edge. Never while
-- the layout is frozen in combat.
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

-- The wheel is on while the list scrolls and the tracker is visible.
local hidden = false
local function setWheel(on)
    if on == wheelOn then return end
    wheelOn = on
    frame:EnableMouseWheel(on and not hidden)
end
function Scroll.SetHidden(off)
    off = off and true or false
    if off == hidden or not frame then return end
    hidden = off
    frame:EnableMouseWheel(wheelOn and not hidden)
end
function Scroll.WheelOn() return wheelOn end

-- A layout starts.
function Scroll.Begin()
    Scroll.items, Scroll.below = 0, 0
end

-- The next item: "skip", "below" or "draw".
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

-- Frozen layout: no scrolling.
function Scroll.Freeze() if frame then setWheel(false) end end

-- A layout ended; returns true when the offset was clamped and the layout has to run again.
function Scroll.Finish(o, height, open)
    local items = Scroll.items
    -- Folded: the offset waits.
    if open and Scroll.offset > 0 and (Scroll.offset >= items or o.wheelScroll == false) then
        Scroll.offset = o.wheelScroll == false and 0 or math.max(0, items - 1)
        return true
    end
    -- Nothing below but scrolled: try one item further up, back by one if that cuts the end.
    if open and Scroll.trying then
        Scroll.trying = false
        if Scroll.below > 0 then
            Scroll.offset, Scroll.hold = Scroll.offset + 1, true
            return true
        end
    end
    -- Held at the end: no new try until list, height, limit or offset change.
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
    -- Thumb: length and place by the visible share.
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
