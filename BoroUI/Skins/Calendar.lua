local _, ns = ...

-- Calendar in detail (wish 30.11.2026: "Kalender hat keinen Skin"). CalendarFrame goes through
-- Skin.Window (Skins/Windows.lua); this reaches the parts read from Forever's
-- Blizzard_Calendar/Mainline: the 42 day buttons (CalendarDayButton1..42, a parchment
-- NormalTexture with random texture coords), weekday and month heads, the today frame, the month
-- arrows, the close button, the filter dropdown and the side windows (holiday, raid, event,
-- create event, pickers). Holiday art on the days stays (it tells which event); the parchment
-- goes, each day is a dark field with a hairline, today has the gold ring.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local SELECTED = (C.pickWash[4] or 0.18) * 1.6
local HOVER = (C.pickWash[4] or 0.18) * 0.7

local function hide(name) local t = _G[name] if isWidget(t) then t:SetAlpha(0) end end

local function day(b)
    if not isWidget(b) or not Skin.Once(b) then return end
    local n = b:GetNormalTexture()
    if isWidget(n) then n:SetAlpha(0) end
    Theme:Plate(b, { fill = C.comb, alpha = 0.92, ring = C.hair, inset = 1 })
    -- Hover and the chosen day share the highlight texture (ADD art); Blizzard sets its alpha
    -- to 1 for the chosen day (CALENDAR_DAYBUTTON_SELECTION_ALPHA), which painted the whole day
    -- gold (tested 01.12.2026). Blend instead of add, and Blizzard's alpha maps onto the washes.
    local h = b:GetHighlightTexture()
    if isWidget(h) then
        h:SetTexture(Theme.bar)
        h:SetBlendMode("BLEND")
        h:SetVertexColor(C.pickWash[1], C.pickWash[2], C.pickWash[3], 1)
        local busy = false
        hooksecurefunc(h, "SetAlpha", function(self, a)
            if busy then return end
            busy = true
            self:SetAlpha((a or 0) >= 0.99 and SELECTED or HOVER)
            busy = false
        end)
        h:SetAlpha(HOVER)
    end
    local name = b:GetName()
    Skin.Font(_G[name .. "DateFrameDate"], "labelBold", C.text)
    hide(name .. "DateFrameBackground")
end

local function arrows()
    for _, name in ipairs({ "CalendarPrevMonthButton", "CalendarNextMonthButton" }) do
        local b = _G[name]
        if isWidget(b) then
            for _, t in ipairs({ b:GetNormalTexture(), b:GetPushedTexture(), b:GetDisabledTexture() }) do
                if isWidget(t) then Skin.Tint(t, C.dim, true) end
            end
            Skin.Hide(b:GetHighlightTexture())
            b:HookScript("OnEnter", function(self) Skin.Tint(self:GetNormalTexture(), C.inkHi, true) end)
            b:HookScript("OnLeave", function(self) Skin.Tint(self:GetNormalTexture(), C.dim, true) end)
        end
    end
end

local SIDE = { "CalendarViewHolidayFrame", "CalendarViewRaidFrame", "CalendarViewEventFrame", "CalendarCreateEventFrame",
    "CalendarTexturePickerFrame", "CalendarMassInviteFrame", "CalendarEventPickerFrame" }

Skin:Register("CalendarDetails", "Blizzard_Calendar", function()
    local f = CalendarFrame
    if not isWidget(f) then return end
    for i = 1, 42 do day(_G["CalendarDayButton" .. i]) end
    for i = 1, 7 do
        hide("CalendarWeekday" .. i .. "Background")
        Skin.Font(_G["CalendarWeekday" .. i .. "Name"], "label", C.dim)
    end
    hide("CalendarMonthBackground")
    hide("CalendarYearBackground")
    Skin.Font(CalendarMonthName, "section", C.text)
    Skin.Font(CalendarYearName, "hint", C.dim)
    -- Today: a gold ring instead of the glowing frame (gold marks the one current day).
    -- The glow's alpha is driven every frame by Blizzard's OnUpdate, so both textures are hidden,
    -- not faded. The frame is 145 x 140 for the glow art; the ring needs the day's 91 x 91 (the
    -- ring sat around a day and a half, tested 01.12.2026). Blizzard only re-anchors it (CENTER).
    for _, t in ipairs({ CalendarTodayTexture, CalendarTodayTextureGlow }) do
        if isWidget(t) then t:Hide() end
    end
    if isWidget(CalendarTodayFrame) and Skin.Once(CalendarTodayFrame) then
        local d = CalendarDayButton1
        local w, hgt = 91, 91
        if isWidget(d) then w, hgt = d:GetSize() end
        CalendarTodayFrame:SetSize(w, hgt)
        Theme:Plate(CalendarTodayFrame, { fill = C.comb, alpha = 0, ring = C.gold, keepRing = true, inset = 1,
            layer = "OVERLAY" })
    end
    -- The weekday of the chosen day: a gold wash instead of the button art.
    if isWidget(CalendarWeekdaySelectedTexture) then
        local t = CalendarWeekdaySelectedTexture
        t:SetTexture(Theme.bar)
        t:SetTexCoord(0, 1, 0, 1)
        t:SetBlendMode("BLEND")
        t:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        t:SetAlpha(C.tint[4] or 0.12)
    end
    arrows()
    Skin.CloseButton(CalendarCloseButton)
    if isWidget(f.FilterButton) then Skin.Dropdown(f.FilterButton) end
    for _, name in ipairs(SIDE) do
        local w = _G[name]
        if isWidget(w) then Skin.Window(w, { noTitle = true, strip = true }) end
    end
end)
