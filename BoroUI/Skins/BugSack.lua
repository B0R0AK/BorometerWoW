local _, ns = ...

-- BugSack: the well behind the error text and the session label, on top of Skin.Window.
-- The window is built on the first open, so the skin follows OpenSack and OpenConfig.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

-- Session and filter label move to the edge (the hidden portrait left a gap).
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

-- Slimmer buttons with a gap; the text area hangs off them and grows.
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
        -- The text ends a gap above the buttons, the well 2 px around it.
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
