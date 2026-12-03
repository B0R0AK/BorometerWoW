local _, ns = ...

-- Blizzard's zone map: border pieces go, a hairline frame, the tab as a small head plate.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local BORDER = { "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Top", "Bottom", "Left", "Right" }
local TAB_ART = { "Left", "Middle", "Right" }

local function skinMap(f)
    if not isWidget(f) or not Skin.Once(f) then return end
    local b = f.BorderFrame
    if isWidget(b) then
        for _, k in ipairs(BORDER) do
            if isWidget(b[k]) then b[k]:SetAlpha(0) end
        end
        -- A hairline ring around the map (square: the map's corners are square).
        Theme:Plate(b, { fill = C.pitch, alpha = 0, ring = C.hairStrong, keepRing = true, inset = -1 })
        if isWidget(b.CloseButton) and Skin.CloseButton then Skin.CloseButton(b.CloseButton) end
    end
end

local function skinTab(tab)
    if not isWidget(tab) or not Skin.Once(tab) then return end
    for _, k in ipairs(TAB_ART) do
        if isWidget(tab[k]) then tab[k]:SetAlpha(0) end
    end
    local plate = Theme:Plate(tab, { radius = Theme.radius.control, grad = Theme.grad.lift1, ring = C.hairStrong,
        keepRing = true, lit = true, inset = 3 })
    local fs = isWidget(tab.Text) and tab.Text or (tab.GetFontString and tab:GetFontString())
    if isWidget(fs) then Theme:SetRole(fs, "labelBold", C.text) end
    tab:HookScript("OnEnter", function() plate:SetRing(C.ctlEdgeHi) end)
    tab:HookScript("OnLeave", function() plate:SetRing(C.hairStrong) end)
end

-- The lock stays the player's choice in Blizzard's menu.
-- Never write BattlefieldMapOptions: it is Blizzard's saved variable.
local function apply()
    skinMap(rawget(_G, "BattlefieldMapFrame"))
    skinTab(rawget(_G, "BattlefieldMapTab"))
end
Skin:Register("ZoneMap", "Blizzard_BattlefieldMap", apply)

Skin.ZoneMapForTest = apply
