local _, ns = ...
local L = ns.L

-- Borometer's own minimap button: left click opens the menu, right click the addon tray, drag
-- moves it (the place is kept relative to the map's centre). Works with or without Borometer's
-- minimap module. With the addon tray on it lives in the tray like every other addon button
-- (wish 30.11.2026); then it is not dragged. The icon carries its own dark plate (Media/icon.tga).
local Button = {}
ns.MinimapButton = Button
-- On the map as big as the boxes of the head band (MinimapLook.SlotSize), a little more because
-- the mark is round; in the tray the grid sets its size.
local function size()
    local L = ns.MinimapLook
    return L and (L.SlotSize() + 4) or 28
end
local ICON = "Interface\\AddOns\\BoroUI\\Media\\icon"
local button

local function cfg() return ns.Config:Get("minimap") end

local function place()
    local pos = cfg().buttonPos
    button:ClearAllPoints()
    if type(pos) == "table" and pos.x and pos.y then
        button:SetPoint("CENTER", Minimap, "CENTER", pos.x, pos.y)
    else
        -- Middle of the left edge: never cut by the 4:3 or 16:9 shape.
        button:SetPoint("LEFT", Minimap, "LEFT", 6, 0)
    end
end

local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("BoroUI")
    GameTooltip:AddLine(L("Linksklick: Menü"), 1, 1, 1)
    if ns.MinimapTray and BorometerAddonTray then GameTooltip:AddLine(L("Rechtsklick: Addon-Tasche"), 1, 1, 1) end
    if self:GetParent() == Minimap then GameTooltip:AddLine(L("Ziehen: verschieben"), 1, 1, 1) end
    GameTooltip:Show()
end

local function build()
    button = CreateFrame("Button", "BorometerMinimapButton", Minimap)
    button:SetSize(size(), size())
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
    button:SetClampedToScreen(true)
    button:SetMovable(true)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(ICON)
    button.icon = icon  -- the tray crops and frames `icon` like a LibDBIcon button
    -- Under the pointer the mark lights up: the icon once more, added.
    local lit = button:CreateTexture(nil, "HIGHLIGHT")
    lit:SetAllPoints(icon)
    lit:SetTexture(ICON)
    lit:SetBlendMode("ADD")
    lit:SetAlpha(0.35)
    button:SetScript("OnEnter", tooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function(_, which)
        if which == "RightButton" and ns.MinimapTray and BorometerAddonTray then
            ns.MinimapTray:Toggle()
        else
            ns.Hub:Toggle()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        if self:GetParent() ~= Minimap then return end  -- in the tray the grid places it
        GameTooltip:Hide()
        self:StartMoving()
    end)
    button:SetScript("OnDragStop", function(self)
        if self:GetParent() ~= Minimap then return end
        self:StopMovingOrSizing()
        local mx, my = Minimap:GetCenter()
        local bx, by = self:GetCenter()
        local ms, bs = Minimap:GetEffectiveScale(), self:GetEffectiveScale()
        if mx and bx then
            cfg().buttonPos = { x = (bx * bs - mx * ms) / bs, y = (by * bs - my * ms) / bs }
        end
        place()
    end)
    place()
end

function Button:Apply()
    if not Minimap then return end
    if cfg().button == false then
        if button then button:Hide() end
        return
    end
    if not button then build() end
    button:Show()
    if ns.MinimapTray and BorometerAddonTray then ns.MinimapTray:Add(button) end
    if button:GetParent() == Minimap then button:SetSize(size(), size()) end
end

-- After a change of the box size (headItemScale).
function Button:Resize()
    if button and button:GetParent() == Minimap then button:SetSize(size(), size()) end
end

function Button:Reset()
    cfg().buttonPos = nil
    if button and button:GetParent() == Minimap then place() end
end

ns.Events:Register("PLAYER_LOGIN", Button, function() Button:Apply() end)
