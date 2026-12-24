local ns = BoroUI_NS
local L = ns.L

-- The cogwheel of a settings row: it folds out the seldom used rows that belong to that row.
-- The sheet (Settings.lua, api.fine) places the rows and keeps whether they are open.
local F = {}
ns.FineRows = F

F.W = 16       -- fits the free edge left of a row, so the row keeps its width
F.INDENT = 8  -- the rows behind it stand in by the gap between label and control
local ICON = "Interface\\AddOns\\BoroUI\\Media\\nav-gear.tga"

-- group: the rows behind the button (open, names: their labels for the tooltip).
function F.Button(parent, group, onClick)
    local Theme, C = ns.Theme, ns.Theme.color
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(F.W, 24)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(12, 12)
    icon:SetPoint("CENTER", -1, 0)
    b.group, b.icon = group, icon  -- tests
    -- Quiet ink, no gold; bright while the rows are open.
    function b:Paint()
        local ink = (self.hover or group.open) and C.inkHi or C.dimmer
        icon:SetVertexColor(ink[1], ink[2], ink[3], 1)
    end
    -- Dim like its row, but it still opens: some rows behind it work without their row.
    function b:SetEnabled(on)
        self.dimmed = not on
        self:SetAlpha(on and 1 or ns.UI.DIM)
    end
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        self.hover = true
        self:Paint()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Feinheiten"))
        Theme:TipLine(GameTooltip, table.concat(group.names, ", "), true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        self:Paint()
        GameTooltip:Hide()
    end)
    b:Paint()
    return b
end
