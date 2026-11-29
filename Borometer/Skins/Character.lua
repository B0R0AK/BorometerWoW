local _, ns = ...

-- Character window. Frame names follow the Forever client (Blizzard_UIPanels_Game/Camelot:
-- CharacterFrame.xml, PaperDollFrame.xml, build 1.60.1). Every lookup is guarded so the skin
-- also runs on Retail, where parts of the layout differ.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local SLOTS = {
    "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist",
    "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand",
    "Ranged", "Ammo",
}
local MODEL_BACKGROUNDS = { "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft",
    "BackgroundBotRight" }
local CATEGORIES = { "ItemLevelCategory", "AttributesCategory", "EnhancementsCategory" }

-- Hides the art of a pane host and of its art-only child frames (the divider).
local function stripHost(host)
    if not Skin.IsWidget(host) then return end
    Skin.StripTextures(host)
    for i = 1, select("#", host:GetChildren()) do
        local child = select(i, host:GetChildren())
        if child:GetNumChildren() == 0 then Skin.StripTextures(child) end
    end
end

-- Stat rows and category headers are ScrollBox elements, created and reused by Blizzard.
local function styleStatRow(frame)
    if not Skin.Once(frame) then return end
    Skin.Hide(frame.Background)
    if Skin.IsWidget(frame.Title) then Skin.Font(frame.Title, Theme.fontSize.normal, C.gold) end
    if Skin.IsWidget(frame.Label) then
        local d = C.dim
        frame.Label:SetTextColor(d[1], d[2], d[3])
    end
end

local function styleStatsScroll(holder)
    if not Skin.IsWidget(holder) then return end
    Skin.Hide(holder.Border)
    if Skin.IsWidget(holder.ClassBackground) then holder.ClassBackground:SetAlpha(0.25) end
    if Skin.IsWidget(holder.ScrollBox) and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(holder.ScrollBox, function(_, frame) styleStatRow(frame) end, holder, true)
    end
end

local function styleStatsPane()
    local pane = CharacterStatsPane
    if not pane then return end
    for _, key in ipairs(CATEGORIES) do
        local cat = pane[key]
        if Skin.IsWidget(cat) then
            Skin.Hide(cat.Background)
            Skin.Font(cat.Title, Theme.fontSize.normal, C.gold)
        end
    end
    if Skin.IsWidget(pane.ItemLevelFrame) then Skin.Hide(pane.ItemLevelFrame.Background) end
end

local function styleModel()
    local scene = CharacterModelScene
    if not scene then return end
    -- The race backdrop stays faintly visible, it gives the model depth on warm black.
    for _, key in ipairs(MODEL_BACKGROUNDS) do
        if Skin.IsWidget(scene[key]) then scene[key]:SetAlpha(0.35) end
    end
    Skin.Hide(scene.BackgroundOverlay)
    Skin.Box(scene, scene, C.pitch, 0.9)
end

ns.Skin:Register("CharacterFrame", nil, function()
    local frame = CharacterFrame
    if not frame then return end
    Skin.Panel(frame)

    local doll = PaperDollFrame
    if doll and Skin.IsWidget(doll.TopBackgroundStripHost) then
        Skin.Hide(doll.TopBackgroundStripHost.TopBackgroundStrip)
        Skin.Hide(doll.TopBackgroundStripHost.TopBackgroundStripBottomEdge)
    end
    stripHost(frame.LeftPaneHost)
    stripHost(frame.RightPaneHost)

    for _, slot in ipairs(SLOTS) do
        local button = _G["Character" .. slot .. "Slot"]
        Skin.ItemSlot(button)
    end
    styleModel()
    styleStatsPane()
    styleStatsScroll(CharacterStatsPaneScrollBox)
    styleStatsScroll(CharacterStatsPanePetScrollBox)
    Skin.Font(CharacterLevelText, Theme.fontSize.normal, C.lite)

    if doll then
        local sets = doll.EquipmentManagerPane
        if Skin.IsWidget(sets) then
            Skin.Button(sets.EquipSet)
            Skin.Button(sets.SaveSet)
        end
    end
end)
