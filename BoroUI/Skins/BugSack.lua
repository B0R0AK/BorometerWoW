local _, ns = ...

-- BugSack (wish 01.12.2026). Read from BugSack's public source (github.com/funkydude/BugSack,
-- sack.lua): on Retail and Forever ("isModern") the window BugSackFrame is a PortraitFrameTemplate
-- with the HeldBagLayout border and a bag portrait, buttons BugSackNext/Prev/Send/WipeButton
-- (SharedButtonTemplate, red three-slice), tabs BugSackTabAll/Session/Last/Options
-- (PanelTabButtonTemplate), the error text in BugSackScrollText inside a ScrollFrameTemplate,
-- and the options page (check buttons, dropdowns) in a frame over the text. The window is built on
-- the first open (a local show() in OpenSack and OpenConfig), so the skin follows those two.
-- Skin.Window covers frame, border, close button, tabs, buttons, scroll bar and the options; this
-- adds the well behind the text and the session label in Borometer type.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

-- Session label and filter label start 40 px in, room for the portrait Borometer hides; they
-- move to the edge (tested 01.12.2026: a gap before "Today").
local function heads(window)
    local title = window.TitleContainer
    if not isWidget(title) then return end
    local function shift(obj)
        local point, rel, relPoint, x, y = obj:GetPoint(1)
        if point == "TOPLEFT" and x == 40 then
            obj:SetPoint(point, rel, relPoint, 12, y)
        end
    end
    for i = 1, title:GetNumChildren() do
        local child = select(i, title:GetChildren())
        if isWidget(child) and child:IsObjectType("Button") then
            Skin.ButtonFonts(child, "labelBold", "text", "inkHi", "dim")
            shift(child)
        end
    end
    for i = 1, title:GetNumRegions() do
        local r = select(i, title:GetRegions())
        if isWidget(r) and r:IsObjectType("FontString") then
            shift(r)
            local p2, rel2, relPoint2, _, y2 = r:GetPoint(2)
            if p2 == "BOTTOMLEFT" then r:SetPoint(p2, rel2, relPoint2, 12, y2) end
        end
    end
end

-- BugSack's buttons are 40 px high and touch each other; Borometer buttons are slimmer and keep a
-- gap. The text area hangs off the next button, so it grows with them.
local GAP, HEIGHT = 6, 28
local function buttons(window)
    local prev, nxt = BugSackPrevButton, BugSackNextButton
    if not (isWidget(prev) and isWidget(nxt)) then return end
    nxt:ClearAllPoints()
    nxt:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -10, 10)
    prev:ClearAllPoints()
    prev:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 10, 10)
    for _, b in ipairs({ prev, nxt, BugSackSendButton, BugSackWipeButton }) do
        if isWidget(b) then b:SetHeight(HEIGHT) end
    end
    for _, b in ipairs({ BugSackSendButton, BugSackWipeButton }) do
        if isWidget(b) then
            b:ClearAllPoints()
            b:SetPoint("LEFT", prev, "RIGHT", GAP, 0)
            b:SetPoint("RIGHT", nxt, "LEFT", -GAP, 0)
        end
    end
end

local done = false
local function skin()
    local window = BugSackFrame
    if not isWidget(window) then return false end
    if done then return true end
    done = true
    Skin.Window(window, {})
    local text = BugSackScrollText
    local scroll = isWidget(text) and text:GetParent()
    buttons(window)
    if isWidget(scroll) then
        -- The text ends a gap above the buttons (BugSack: 2 px), the well 2 px around it.
        for i = 1, scroll:GetNumPoints() do
            local point, rel, relPoint, x = scroll:GetPoint(i)
            if point == "BOTTOMRIGHT" and rel == BugSackNextButton then
                scroll:SetPoint(point, rel, relPoint, x, GAP + 4)
            end
        end
        local field = CreateFrame("Frame", nil, window)
        field:SetPoint("TOPLEFT", scroll, "TOPLEFT", -4, 4)
        field:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 2, -4)
        Theme:Plate(window, { anchor = field, fill = C.well, ring = C.hair, base = 3 })
    end
    heads(window)
    return true
end

Skin:Register("BugSack", "BugSack", function()
    if skin() then return end
    local addon = BugSack
    if type(addon) ~= "table" then return end
    for _, method in ipairs({ "OpenSack", "OpenConfig" }) do
        if type(addon[method]) == "function" then
            hooksecurefunc(addon, method, function() ns.Debug.Guard("Skin:BugSack", skin) end)
        end
    end
end)
