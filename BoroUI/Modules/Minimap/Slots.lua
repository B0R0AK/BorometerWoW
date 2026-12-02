local _, ns = ...

-- The minimap's buttons (redesign 02.12.2026, part of ns.MinimapLook; the surfaces are in
-- Look.lua): the boxes of the head band, the zoom pair on one plate, the badge behind mail and
-- crafting orders, the clock's hover ink.
local Look = ns.MinimapLook
local Theme = ns.Theme
local C = Theme.color
local Skin = ns.Skin

local function cfg() return ns.Config:Get("minimap") end

-- Buttons in boxes: our own anchor frame per button (fixed size, the layout chains these), the
-- plate drawn on the head band under all items. Blizzard's button is centred on its box and
-- scaled so its longer side fills the box less a small margin. Nothing is written into
-- Blizzard's frames; the box map is ours (weak keys).
local slots = setmetatable({}, { __mode = "k" })
Look.slots = slots

local function hoverOn(self)
    local s = slots[self]
    if not s then return end
    s.hover = true
    Look.PaintSlot(s)
end
local function hoverOff(self)
    local s = slots[self]
    if not s then return end
    s.hover = false
    Look.PaintSlot(s)
end

function Look.PaintSlot(s)
    local plates = cfg().headButtons ~= "plain"
    local p = s.plate
    if s.hover then
        p:SetShown(true)
        p:SetFill(Theme.grad.lift3)
        p:SetRing(C.ctlEdgeHi)
    else
        p:SetShown(plates)
        p:SetFill(Theme.grad.lift2, 0.75)
        p:SetRing(C.ctlEdge)
    end
end

-- The box of a button (built once), or nil without a head band.
function Look.Slot(M, b)
    if not M.head or not Skin.IsWidget(b) then return nil end
    local s = slots[b]
    if s then return s end
    local box = CreateFrame("Frame", nil, M.head)
    box:SetFrameLevel(M.head:GetFrameLevel())
    s = { box = box, button = b }
    -- On the head band (base 5: above the step, below every item).
    s.plate = Theme:Plate(M.head, { anchor = box, radius = Theme.radius.control, grad = Theme.grad.lift2,
        ring = C.ctlEdge, base = 5 })
    slots[b] = s
    -- The tracking frame of Retail holds its dropdown button; the pointer enters that one.
    for _, f in ipairs({ b, b.Button }) do
        if Skin.IsWidget(f) and f.HookScript then
            slots[f] = slots[f] or s
            f:HookScript("OnEnter", hoverOn)
            f:HookScript("OnLeave", hoverOff)
        end
    end
    return s
end

-- Size and place of a button in its box; returns the box.
function Look.FitSlot(M, b)
    local s = Look.Slot(M, b)
    if not s then return nil end
    local size = Look.SlotSize()
    s.box:SetSize(size, size)
    local w, h = b:GetWidth() or 0, b:GetHeight() or 0
    local long = math.max(w, h)
    if long > 0 and b.SetScale then b:SetScale((size - 4) / long) end
    b:ClearAllPoints()
    b:SetPoint("CENTER", s.box, "CENTER", 0, 0)
    s.box:SetShown(b:IsShown() ~= false)
    Look.PaintSlot(s)
    return s.box
end

function Look.PaintSlots(M)
    for b, s in pairs(slots) do
        if s.button == b then
            s.box:SetShown(b:IsShown() ~= false)
            Look.PaintSlot(s)
        end
    end
end

-- The clock is text: no box, its ink lights up under the pointer.
local clockHooked = false
function Look.StyleClock()
    local clock = TimeManagerClockButton
    if not clock then return end
    if Skin.Once(clock) then Skin.StripTextures(clock) end
    local t = TimeManagerClockTicker
    if not Skin.IsWidget(t) then return end
    local o = cfg()
    local face = ns.Look and ns.Look:FontPath(o.clockFont or "body") or Theme.body
    Look.TextEdge(t, face, o.clockSize or Theme.fs.sm, o.clockFont == "display")
    t:SetTextColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3])
    if not clockHooked and clock.HookScript then
        clockHooked = true
        clock:HookScript("OnEnter", function() t:SetTextColor(C.text[1], C.text[2], C.text[3]) end)
        clock:HookScript("OnLeave", function() t:SetTextColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3]) end)
    end
end

-- Zoom pair on one quiet plate (a pill behind both), shown with the buttons (Blizzard shows them
-- under the pointer on Retail).
local pill
function Look.Zoom(M)
    local zin, zout = Minimap.ZoomIn, Minimap.ZoomOut
    if not (Skin.IsWidget(zin) and Skin.IsWidget(zout)) then return end
    if not pill then
        pill = CreateFrame("Frame", nil, Minimap)
        pill:SetFrameLevel(Minimap:GetFrameLevel() + 1)
        M.zoomPlate = Theme:Plate(pill, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.7, ring = C.hair })
        local function sync() pill:SetShown(zin:IsShown() ~= false or zout:IsShown() ~= false) end
        for _, b in ipairs({ zin, zout }) do
            b:HookScript("OnShow", sync)
            b:HookScript("OnHide", sync)
            b:SetFrameLevel(Minimap:GetFrameLevel() + 2)
        end
        M.zoomPill = pill
    end
    pill:ClearAllPoints()
    pill:SetPoint("TOPLEFT", zin, "TOPLEFT", -2, 2)
    pill:SetPoint("BOTTOMRIGHT", zout, "BOTTOMRIGHT", 2, -2)
    pill:SetShown(zin:IsShown() ~= false or zout:IsShown() ~= false)
end

-- Mail and crafting orders: a quiet dark badge behind Blizzard's symbol while one shows.
local badge
function Look.Indicator(M, ind)
    if not Skin.IsWidget(ind) then return end
    if not badge then
        badge = CreateFrame("Frame", nil, Minimap)
        badge:SetFrameLevel(Minimap:GetFrameLevel() + 4)
        M.badgePlate = Theme:Plate(badge, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.75, ring = C.hair })
        M.badge = badge
        local kids = { ind.MailFrame, ind.CraftingOrderFrame }
        local function sync()
            local any = false
            for _, k in ipairs(kids) do if Skin.IsWidget(k) and k:IsShown() then any = true end end
            badge:SetShown(any)
        end
        for _, k in ipairs(kids) do
            if Skin.IsWidget(k) and k.HookScript then
                k:HookScript("OnShow", sync)
                k:HookScript("OnHide", sync)
            end
        end
        Look.SyncBadge = sync
    end
    badge:ClearAllPoints()
    badge:SetPoint("TOPLEFT", ind, "TOPLEFT", -3, 3)
    badge:SetPoint("BOTTOMRIGHT", ind, "BOTTOMRIGHT", 3, -3)
    Look.SyncBadge()
end
