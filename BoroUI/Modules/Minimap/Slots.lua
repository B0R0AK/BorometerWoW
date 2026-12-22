local _, ns = ...

-- The minimap's buttons: boxes of the head band, zoom pair, mail badge, the clock's hover ink.
local Look = ns.MinimapLook
local Theme = ns.Theme
local C = Theme.color
local Skin = ns.Skin

local function cfg() return ns.Config:Get("minimap") end

-- Our own anchor frame per button; Blizzard's button is centred and scaled into it.
-- Nothing is written into Blizzard's frames.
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

-- BoroUI's own symbol for the tracking menu and the calendar; Blizzard's picture goes to alpha 0
-- and stays there (a hook runs after each of Blizzard's own SetAlpha calls).
local GLYPH = "Interface\\AddOns\\BoroUI\\Media\\nav-%s.tga"
local cleared = setmetatable({}, { __mode = "k" })
local function keepClear(self, alpha)
    if alpha ~= 0 then self:SetAlpha(0) end
end
local function clearArt(b)
    if not Skin.IsWidget(b) then return end
    for _, key in ipairs({ "StateTexture", "AddTexture", "Background" }) do
        local t = b[key]
        if Skin.IsWidget(t) and not cleared[t] then
            cleared[t] = true
            t:SetAlpha(0)
            hooksecurefunc(t, "SetAlpha", keepClear)
        end
    end
end

-- The day of the month on the calendar sheet.
local calendar
local function setDay()
    if not (calendar and calendar.day) then return end
    local now = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
    local day = now and now.monthDay
    calendar.day:SetText(ns.IsPlain(day) and day and tostring(day) or "")
end

local function addGlyph(M, s, kind)
    -- On the head band like the plate, one layer above it.
    s.glyph = M.head:CreateTexture(nil, "OVERLAY")
    s.glyph:SetTexture(GLYPH:format(kind))
    s.glyph:SetPoint("TOPLEFT", s.box, "TOPLEFT", 3, -3)
    s.glyph:SetPoint("BOTTOMRIGHT", s.box, "BOTTOMRIGHT", -3, 3)
    if kind == "calendar" then
        s.day = M.head:CreateFontString(nil, "OVERLAY")
        s.day:SetPoint("CENTER", s.box, "CENTER", 0, -2.5)
        s.day:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
        calendar = s
        if type(s.button.SetDate) == "function" then hooksecurefunc(s.button, "SetDate", setDay) end
    end
end

-- Buttons set to "under the pointer" hide while the pointer is away from the card (Visibility.lua).
-- dimmed: the bars are faded out ("only under the pointer"), their buttons with them.
function Look.HideSlots(away, dimmed)
    away = away and true or false
    Look.slotsHidden = away and cfg().buttonHover == true
    for b, s in pairs(slots) do
        local hide = away and Look.ButtonMode(s.key) == "hover"
        if Skin.IsWidget(b) then b:SetAlpha((hide or dimmed) and 0 or 1) end
    end
    for b, s in pairs(slots) do
        local hide = away and Look.ButtonMode(s.key) == "hover"
        if s.button == b and (s.hidden or false) ~= hide then
            s.hidden = hide
            Look.PaintSlot(s)
        end
    end
    local boro = ns.MinimapButton and ns.MinimapButton.Frame and ns.MinimapButton:Frame()
    -- In the addon tray the button is never faded.
    if boro then boro:SetAlpha(boro:GetParent() == Minimap and away and Look.ButtonMode("boro") == "hover" and 0 or 1) end
end

function Look.PaintSlot(s)
    local plates = cfg().headButtons ~= "plain"
    local hidden = s.hidden == true
    -- Ring look: a round stud instead of the box.
    local round = Look.Ring()
    if round and not s.disc then
        local shape = Theme.minimapShape.round
        s.disc, s.discRing = s.plate.owner:CreateTexture(nil, "ARTWORK", nil, 1), s.plate.owner:CreateTexture(nil, "ARTWORK", nil, 2)
        s.disc:SetTexture(shape.fill)
        s.discRing:SetTexture(shape.ring)
        for _, t in ipairs({ s.disc, s.discRing }) do
            t:SetPoint("TOPLEFT", s.box, "TOPLEFT", -1, 1)
            t:SetPoint("BOTTOMRIGHT", s.box, "BOTTOMRIGHT", 1, -1)
        end
    end
    if s.disc then
        local on = round and not hidden and s.box:IsShown() and (plates or s.hover) and true or false
        local g = s.hover and Theme.grad.lift3 or Theme.grad.lift2
        local e = s.hover and C.ctlEdgeHi or C.ctlEdge
        s.disc:SetShown(on)
        s.discRing:SetShown(on)
        s.disc:SetGradient("VERTICAL", CreateColor(g[2][1], g[2][2], g[2][3], 1), CreateColor(g[1][1], g[1][2], g[1][3], 1))
        s.discRing:SetVertexColor(e[1], e[2], e[3], e[4] or 1)
    end
    if s.glyph then
        local on = s.box:IsShown() and not hidden and true or false
        local c = s.hover and C.text or C.inkSoft
        s.glyph:SetShown(on)
        s.glyph:SetVertexColor(c[1], c[2], c[3], 1)
        if s.day then s.day:SetShown(on) end
    end
    local p = s.plate
    if round or hidden then
        p:SetShown(false)
    elseif s.hover then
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
    -- On the head band, below every item.
    s.plate = Theme:Plate(M.head, { anchor = box, radius = Theme.radius.control, grad = Theme.grad.lift2,
        ring = C.ctlEdge, base = 5 })
    s.plate.owner = M.head
    slots[b] = s
    local cluster = MinimapCluster
    s.key = "compartment"
    if b == GameTimeFrame then
        s.key = "calendar"
        addGlyph(M, s, "calendar")
    elseif cluster and b == cluster.Tracking then
        s.key = "tracking"
        addGlyph(M, s, "search")
    end
    -- Retail's tracking frame holds its dropdown button.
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
    if s.glyph then
        clearArt(b)
        clearArt(b.Button)
    end
    if s.day then
        Theme:ApplyOutline(s.day, Theme.display, math.max(7, size * 0.42), nil, "", 1)
        setDay()
    end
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

-- The clock has no box; its ink lights up under the pointer.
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
    -- Gold is for numbers: the clock may take it.
    local function ink(over)
        local c = cfg().clockColor == "gold" and (over and C.lite or C.gold) or (over and C.text or C.inkSoft)
        t:SetTextColor(c[1], c[2], c[3])
    end
    ink(false)
    if not clockHooked and clock.HookScript then
        -- Under Blizzard's own lines: the resets. Right click opens the calendar.
        clock:HookScript("OnEnter", function()
            if not (GameTooltip and GameTooltip.AddDoubleLine and C_DateAndTime) then return end
            local F = ns.MinimapFields
            for _, r in ipairs({ { "Tages-Reset in", C_DateAndTime.GetSecondsUntilDailyReset },
                { "Wochen-Reset in", C_DateAndTime.GetSecondsUntilWeeklyReset } }) do
                local sec = type(r[2]) == "function" and r[2]() or nil
                if ns.IsPlain(sec) and type(sec) == "number" and sec >= 0 and F and F.Span then
                    GameTooltip:AddDoubleLine(ns.L(r[1]), F.Span(sec), C.inkSoft[1], C.inkSoft[2], C.inkSoft[3],
                        C.gold[1], C.gold[2], C.gold[3])
                end
            end
            Theme:TipLine(GameTooltip, ns.L("Rechtsklick: Kalender"))
            GameTooltip:Show()
        end)
        clock:HookScript("OnMouseUp", function(_, button)
            local f = rawget(_G, "ToggleCalendar")
            if button == "RightButton" and type(f) == "function" then f() end
        end)
        clockHooked = true
        clock:HookScript("OnEnter", function() ink(true) end)
        clock:HookScript("OnLeave", function() ink(false) end)
    end
end

-- Zoom pair on one plate.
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
    -- Ring look: a round stud behind each button instead of the shared plate.
    local ring = Look.RingPlate()
    if ring and not pill.discs then
        local shape = Theme.minimapShape.round
        local g, e = Theme.grad.lift2, C.ctlEdge
        pill.discs = {}
        for _, b in ipairs({ zin, zout }) do
            local fill, edge = pill:CreateTexture(nil, "ARTWORK", nil, 1), pill:CreateTexture(nil, "ARTWORK", nil, 2)
            fill:SetTexture(shape.fill)
            fill:SetGradient("VERTICAL", CreateColor(g[2][1], g[2][2], g[2][3], 1), CreateColor(g[1][1], g[1][2], g[1][3], 1))
            edge:SetTexture(shape.ring)
            edge:SetVertexColor(e[1], e[2], e[3], e[4] or 1)
            for _, t in ipairs({ fill, edge }) do
                t:SetPoint("TOPLEFT", b, "TOPLEFT", -3, 3)
                t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 3, -3)
                pill.discs[#pill.discs + 1] = t
            end
        end
    end
    for _, t in ipairs(pill.discs or {}) do t:SetShown(ring) end
    M.zoomPlate:SetShown(not ring)
    pill:ClearAllPoints()
    if ring then
        pill:SetAllPoints(Minimap)
    else
        pill:SetPoint("TOPLEFT", zin, "TOPLEFT", -2, 2)
        pill:SetPoint("BOTTOMRIGHT", zout, "BOTTOMRIGHT", 2, -2)
    end
    pill:SetShown(zin:IsShown() ~= false or zout:IsShown() ~= false)
end

-- Mail and crafting orders: a dark badge behind Blizzard's symbol and, for mail, an ember halo
-- around it. `plain`: no badge (the symbol stands in the head band).
local badge, noBadge
function Look.Indicator(M, ind, plain)
    if not Skin.IsWidget(ind) then return end
    noBadge = plain == true
    if not badge then
        badge = CreateFrame("Frame", nil, Minimap)
        badge:SetFrameLevel(Minimap:GetFrameLevel() + 4)
        M.badgePlate = Theme:Plate(badge, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.75, ring = C.hair })
        M.badge = badge
        local kids = { ind.MailFrame, ind.CraftingOrderFrame }
        local function sync()
            local any = false
            for _, k in ipairs(kids) do if Skin.IsWidget(k) and k:IsShown() then any = true end end
            badge:SetShown(any and not noBadge)
            local mail = Skin.IsWidget(ind.MailFrame) and ind.MailFrame:IsShown() and true or false
            M.mailGlow:SetShown(mail and cfg().mailGlow ~= false)
        end
        -- The halo has a frame of its own: it stays when the badge is off.
        local glow = CreateFrame("Frame", nil, Minimap)
        glow:SetFrameLevel(Minimap:GetFrameLevel() + 4)
        if ns.MinimapPins then ns.MinimapPins.own[glow] = true end  -- no addon pin
        glow.tex = glow:CreateTexture(nil, "ARTWORK")
        glow.tex:SetAllPoints()
        glow.tex:SetTexture(Theme.glow)
        glow.tex:SetBlendMode("ADD")
        glow.tex:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 0.9)
        M.mailGlow = glow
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
    -- The texture's bright ring lies at three quarters of its radius: it surrounds the symbol.
    local side = math.max(ind:GetWidth() or 0, ind:GetHeight() or 0, 14) * 1.9
    M.mailGlow:ClearAllPoints()
    M.mailGlow:SetPoint("CENTER", ind, "CENTER", 0, 0)
    M.mailGlow:SetSize(side, side)
    Look.SyncBadge()
end
