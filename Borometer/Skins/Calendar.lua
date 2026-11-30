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

local function hide(name) local t = _G[name] if isWidget(t) then t:SetAlpha(0) end end

local function day(b)
    if not isWidget(b) or not Skin.Once(b) then return end
    local n = b:GetNormalTexture()
    if isWidget(n) then n:SetAlpha(0) end
    Theme:Plate(b, { fill = C.comb, alpha = 0.92, ring = C.hair, inset = 1 })
    local h = b:GetHighlightTexture()
    if isWidget(h) then
        h:SetTexture(Theme.bar)
        h:SetVertexColor(C.pickWash[1], C.pickWash[2], C.pickWash[3], 1)
        h:SetAlpha(C.pickWash[4] or 0.18)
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
    hide("CalendarTodayTexture")
    hide("CalendarTodayTextureGlow")
    if isWidget(CalendarTodayFrame) and Skin.Once(CalendarTodayFrame) then
        Theme:Plate(CalendarTodayFrame, { fill = C.comb, alpha = 0, ring = C.gold, keepRing = true, inset = 1 })
    end
    if isWidget(CalendarWeekdaySelectedTexture) then Skin.Tint(CalendarWeekdaySelectedTexture, C.gold, true) end
    arrows()
    Skin.CloseButton(CalendarCloseButton)
    if isWidget(f.FilterButton) then Skin.Dropdown(f.FilterButton) end
    for _, name in ipairs(SIDE) do
        local w = _G[name]
        if isWidget(w) then Skin.Window(w, { noTitle = true, strip = true }) end
    end
end)
