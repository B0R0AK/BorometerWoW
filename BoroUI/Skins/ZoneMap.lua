local _, ns = ...

-- Blizzard's zone map (Blizzard_BattlefieldMap, wish 01.12.2026: "Zonemap skinnen"). Read from
-- Forever's Blizzard_BattlefieldMap.xml:
--   BattlefieldMapFrame.BorderFrame   eight border pieces (battlefieldminimap-border-*) and the
--                                     CloseButton, on HIGH strata over the map
--   BattlefieldMapTab                 the drag tab above it, chat tab art Left/Middle/Right, Text
-- The map stays Blizzard's (its opacity too, from the tab's options). The border pieces go, a
-- hairline frame lies around the map, the tab becomes a small BoroUI head plate. Drag the tab to
-- move the map (Blizzard shows the tab when the pointer is over the map).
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

-- Movable (wish 01.12.2026): Blizzard moves the map by its tab only when "Lock" in the tab's
-- right-click menu is off, and it is on by default. BoroUI unlocks it once per profile; locking it
-- again in that menu stays the player's choice.
ns.Config:Register("zonemap", { unlocked = false })
local function unlockOnce()
    local o = ns.Config:Get("zonemap")
    local opts = rawget(_G, "BattlefieldMapOptions")
    if o.unlocked or type(opts) ~= "table" then return end
    opts.locked = false
    o.unlocked = true
end

Skin:Register("ZoneMap", "Blizzard_BattlefieldMap", function()
    skinMap(rawget(_G, "BattlefieldMapFrame"))
    skinTab(rawget(_G, "BattlefieldMapTab"))
    unlockOnce()
end)
Skin.ZoneMapUnlock = unlockOnce

Skin.ZoneMapForTest = function() skinMap(rawget(_G, "BattlefieldMapFrame")) skinTab(rawget(_G, "BattlefieldMapTab")) end
