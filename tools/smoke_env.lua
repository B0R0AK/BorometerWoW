-- The fake client UI both smoke tests boot in (smoke_test.lua, smoke_core.lua). Run after wowstub.lua.
local S = STUB

-- fake Forever UI (1.60.1): only the keys the skins and UI modules touch --------
local function region() return S.newWidget() end
local function fireHooks(frame, script, ...)
    for _, h in ipairs(frame.hooks) do if h[1] == script then h[2](frame, ...) end end
end
S.fireHooks = fireHooks
local function portraitFrame(name)
    local f = CreateFrame("Frame", name)
    f.NineSlice, f.PortraitContainer, f.Bg, f.TopTileStreaks = region(), region(), region(), region()
    f.TitleContainer = region()
    f.TitleContainer.TitleText = region()
    f.CloseButton = region()
    return f
end
portraitFrame("CharacterFrame")
CharacterFrame.LeftPaneHost, CharacterFrame.RightPaneHost = region(), region()
CharacterFrame.shown = false  -- closed at login
CreateFrame("Frame", "PaperDollFrame")
PaperDollFrame.TopBackgroundStripHost = region()
PaperDollFrame.EquipmentManagerPane = region()
PaperDollFrame.EquipmentManagerPane.EquipSet, PaperDollFrame.EquipmentManagerPane.SaveSet = region(), region()
for _, slot in ipairs({ "Head", "Ranged", "Ammo" }) do
    local b = CreateFrame("ItemButton", "Character" .. slot .. "Slot")
    b.icon, b.BorderFrame = region(), region()
    function b:GetName() return self.name end
    function b:SetTexCoord() end
end
CreateFrame("ModelScene", "CharacterModelScene")
CharacterModelScene.BackgroundTopLeft, CharacterModelScene.BackgroundOverlay = region(), region()
CreateFrame("Frame", "CharacterStatsPane")
CharacterStatsPane.AttributesCategory = region()
CharacterStatsPane.AttributesCategory.Title = region()
CreateFrame("Frame", "MinimapCluster")
CreateFrame("Minimap", "Minimap")
MinimapCluster.ZoneTextButton = region()
function MinimapCluster:UpdateMinimapConfig() Minimap:SetMaskTexture("ui-hud-minimap-frame-generic-mask") end
function MinimapCluster:SetHeaderUnderneath() MinimapCluster.ZoneTextButton:ClearAllPoints() end
pinged, pingedRight = 0, 0
Minimap:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then pingedRight = pingedRight + 1 else pinged = pinged + 1 end
end)
MinimapCompassTexture = region()
CreateFrame("Frame", "MainStatusTrackingBarContainer")
CreateFrame("Frame", "StatusTrackingBarManager")
StatusTrackingBarManager:RegisterEvent("UPDATE_FACTION")
function ShowUIPanel(f) f.shown = true end
function PanelTemplates_SelectTab() end
-- Several callbacks per event, as in the game (EditBoxes.lua and the movers both listen).
EventRegistry = { cb = {}, all = {} }
function EventRegistry:RegisterCallback(ev, fn)
    self.cb[ev] = self.cb[ev] or fn
    self.all[ev] = self.all[ev] or {}
    table.insert(self.all[ev], fn)
end
function EventRegistry:Trigger(ev) for _, fn in ipairs(self.all[ev] or {}) do fn() end end
CreateFrame("Frame", "MainActionBar")
MainActionBar.EndCaps = { LeftEndCap = CreateFrame("Frame"), RightEndCap = CreateFrame("Frame") }
MainActionBar.EndCaps.LeftEndCap.Texture = S.newWidget()
MainActionBar.EndCaps.RightEndCap.Texture = S.newWidget()
for _, cap in pairs(MainActionBar.EndCaps) do function cap:UpdateVisibility() self:Show() end end
function NavBar_AddButton() end
function PanelTemplates_DeselectTab() end
function SharedTooltip_SetBackdropStyle() end
function SharedTooltip_ClearInsertedFrames() end
function HideUIPanel(f) f.shown = false end
function UpdateUIPanelPositions() end

return region, fireHooks, portraitFrame
