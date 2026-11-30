local _, ns = ...

-- Borometer's own minimap button: left click opens the menu, right click the addon tray, drag
-- moves it (the place is kept relative to the map's centre). Works with or without Borometer's
-- minimap module; the tray skips it (Tray.lua, BLIZZARD list), it always stays on the map.
local Button = {}
ns.MinimapButton = Button
local Theme = ns.Theme
local C = Theme.color

local SIZE = 28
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
    GameTooltip:SetText("Borometer")
    GameTooltip:AddLine("Linksklick: Menü", 1, 1, 1)
    if ns.MinimapTray and BorometerAddonTray then GameTooltip:AddLine("Rechtsklick: Addon-Tasche", 1, 1, 1) end
    GameTooltip:AddLine("Ziehen: verschieben", 1, 1, 1)
    GameTooltip:Show()
end

local function build()
    button = CreateFrame("Button", "BorometerMinimapButton", Minimap)
    button:SetSize(SIZE, SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
    button:SetClampedToScreen(true)
    button:SetMovable(true)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    local plate = Theme:Plate(button, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge,
        lit = true })
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 4, -4)
    icon:SetPoint("BOTTOMRIGHT", -4, 4)
    icon:SetTexture("Interface\\AddOns\\Borometer\\Media\\icon")
    button:SetScript("OnEnter", function(self)
        plate:SetFill(Theme.grad.lift3)
        plate:SetRing(C.ctlEdgeHi)
        tooltip(self)
    end)
    button:SetScript("OnLeave", function()
        plate:SetFill(Theme.grad.lift2)
        plate:SetRing(C.ctlEdge)
        GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function(_, which)
        if which == "RightButton" and ns.MinimapTray and BorometerAddonTray then
            ns.MinimapTray:Toggle()
        else
            ns.Hub:Toggle()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:StartMoving()
    end)
    button:SetScript("OnDragStop", function(self)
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
end

function Button:Reset()
    cfg().buttonPos = nil
    if button then place() end
end

ns.Events:Register("PLAYER_LOGIN", Button, function() Button:Apply() end)
