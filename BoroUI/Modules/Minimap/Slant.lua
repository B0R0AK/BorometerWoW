local _, ns = ...

-- Map shape "Schräg", the map of the design "Plakat": a parallelogram that leans like the bars, with a
-- thin dark rim and no box. Its head is free text along the edge of the map: the zone's name, and in a
-- second row the clock (with the info fields) on one side and the buttons on the other.
local Look = ns.MinimapLook
local Theme = ns.Theme
local Skin = ns.Skin

local function cfg() return ns.Config:Get("minimap") end
local function shown(f) return Skin.IsWidget(f) and f:IsShown() end

-- How far the map leans, as a share of its width; 0 for the other shapes.
function Look.Lean()
    local o = cfg()
    return o.square and (Theme.minimapShape[o.shape] or {}).lean or 0
end
function Look.Slant() return Look.Lean() > 0 end
-- How far its edge moves sideways for one step up.
function Look.Slope()
    local w, h = ns.MinimapTakeover.ViewSize()
    return (h or 0) > 0 and Look.Lean() * w / h or 0
end
-- The width missing at the upper left and at the lower right corner.
function Look.Cut() return Look.Lean() * (ns.MinimapTakeover.ViewSize() or 0) * (Minimap:GetScale() or 1) end
-- How far something in a corner of the map moves sideways to stay on it.
function Look.CornerCut(corner)
    if corner == "TOPLEFT" then return Look.Cut() end
    return corner == "BOTTOMRIGHT" and -Look.Cut() or 0
end
-- x of a button (offset from the map's centre, half its size), pulled out of the corners cut away.
-- A button outside the map stays where the player put it.
function Look.Inside(x, y, half)
    local lean, w, h = Look.Lean(), ns.MinimapTakeover.ViewSize()
    if lean == 0 or math.abs(x) > w / 2 or math.abs(y) > h / 2 then return x end
    local slope = Look.Slope()
    local room = w * (1 - lean) / 2 - half * (1 + slope)
    return math.max(slope * y - room, math.min(slope * y + room, x))
end

-- Height of the second row: buttons or clock, the higher one.
function Look.SlantRow() return math.max(Look.SlotSize(), (cfg().clockSize or 12) + 4) + 2 end

-- Puts the clock's text on one side of Blizzard's clock button; without a side, back where it was.
local home
function Look.ClockEdge(side)
    local t = TimeManagerClockTicker
    if not Skin.IsWidget(t) or not (side or home) then return end
    if side and not home then home = { t:GetPoint(1) } end
    t:ClearAllPoints()
    if side then
        t:SetPoint(side, TimeManagerClockButton, side, 0, 0)
    else
        if home[1] then t:SetPoint(unpack(home, 1, 5)) end
        home = nil
    end
end

-- Lays out the head. The texts end flush with the map's edge at the right, mirrored at the left.
function Look.LayoutSlant(M)
    local o, head, cluster = cfg(), M.head, MinimapCluster
    local near, far = "RIGHT", "LEFT"
    if o.headMirror then near, far = far, near end
    local rowY = -Look.ZoneRow() - Look.SlantRow() / 2
    local used = { LEFT = 0, RIGHT = 0 }  -- room taken at each end of the second row
    -- Puts f at the next free place from `side`; width: what it takes there.
    local function put(f, side, key, width, bar)
        local dx, dy = M.Offset(key)
        local k, sign = f:GetScale() or 1, side == "LEFT" and 1 or -1
        f:ClearAllPoints()
        f:SetPoint(side, bar or head, bar and side or "TOP" .. side, (sign * used[side] + dx) / k, ((bar and 0 or rowY) + dy) / k)
        used[side] = used[side] + width + Look.GAP
    end
    -- The buttons: at the far end, or from the right in the foot bar.
    local bar = Look.ButtonsInFoot() and M.foot or nil
    local function button(f, key)
        local box = shown(f) and Look.FitSlot(M, f)
        if box then put(box, bar and "RIGHT" or far, key, Look.SlotSize(), bar) end
    end
    button(cluster and cluster.Tracking, "tracking")
    for i = #M.HEAD_ORDER, 1, -1 do
        local item = M.HEAD_ITEMS[M.HEAD_ORDER[i]]
        if item.boxed then button(item.frame(), M.HEAD_ORDER[i]) end
    end
    if bar then used.LEFT, used.RIGHT = 0, 0 end
    -- Mail and crafting orders: behind the buttons, or in a corner of the map.
    local mail = cluster and cluster.IndicatorFrame
    if Skin.IsWidget(mail) then
        local inHead = o.indicatorPos == "head"
        if inHead then put(mail, far, "mail", mail:GetWidth() or 0) else M.MailCorner(mail) end
        mail:SetFrameLevel(Minimap:GetFrameLevel() + 5)
        Look.Indicator(M, mail, inHead)
    end
    -- The clock, then the info fields; those shrink to the room that is left.
    local clock, fields = TimeManagerClockButton, M.HEAD_ITEMS.fields and M.HEAD_ITEMS.fields.frame()
    if shown(clock) then
        Look.ClockEdge(near)
        clock:SetScale(Look.ItemScale())
        Look.StyleClock()  -- the font first: the text's width counts, at least that of "12:40"
        local text = TimeManagerClockTicker
        local w = math.max(Skin.IsWidget(text) and text:GetStringWidth() or 0, (o.clockSize or 12) * 2.2)
        put(clock, near, "clock", w * Look.ItemScale() + 4)
    end
    if shown(fields) then
        local w = fields:GetWidth()
        local room = (head:GetWidth() or 0) - used.LEFT - used.RIGHT
        fields:SetScale(math.max(0.6, math.min(Look.ItemScale(), room > 0 and room / w or 1)))
        put(fields, near, "fields", w * fields:GetScale())
    end
    -- The zone's name has the first row to itself.
    local zone, text = cluster and cluster.ZoneTextButton, MinimapZoneText
    if not Skin.IsWidget(zone) then return end
    zone:ClearAllPoints()
    zone:SetPoint("TOPLEFT", head, "TOPLEFT", 0, 0)
    zone:SetPoint("TOPRIGHT", head, "TOPRIGHT", 0, 0)
    zone:SetHeight(Look.ZoneRow())
    if not Skin.IsWidget(text) then return end
    local Zone, x, y = ns.MinimapZone, M.Offset("zone")
    y = y + Zone.Offset()  -- a second line moves the name up
    text:ClearAllPoints()
    text:SetPoint("LEFT", zone, "LEFT", x, y)
    text:SetPoint("RIGHT", zone, "RIGHT", x, y)
    text:SetHeight(Zone.Offset() > 0 and (o.zoneSize or 15) + 2 or Look.ZoneRow())
    text:SetWordWrap(false)
    text:SetJustifyH(near)
    Zone.Layout(near)
    M.FitZone()
end
