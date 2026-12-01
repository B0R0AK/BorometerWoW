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

-- Added 30.11.2026 (wish: a nicer character window): quality ring and item level on the slots.
ns.Config:Register("character", { qualityRing = true, itemLevel = true })
local function cfg() return ns.Config:Get("character") end

-- After Blizzard's own slot update (PaperDollItemSlotButton_Update): the ring takes the item's
-- quality colour (from green up; Blizzard's own quality border goes), the item level sits in the
-- lower corner in the accent (Glut-Regel: gold on numbers). Nothing here is secret.
local levels = setmetatable({}, { __mode = "k" })
local qualityColors = {}  -- quality -> colour table, built once (review 30.11.2026)
local function updateSlot(button)
    local plate = Skin.slotPlates[button]
    if not plate then return end
    local o = cfg()
    local id = button:GetID()
    local quality = id and GetInventoryItemQuality("player", id)
    if Skin.IsWidget(button.IconBorder) then button.IconBorder:SetAlpha(o.qualityRing and 0 or 1) end
    local color = C.hairStrong
    if o.qualityRing and quality and quality >= 2 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
        local q = ITEM_QUALITY_COLORS[quality]
        color = qualityColors[quality]
        if not color then
            color = { q.r, q.g, q.b, 1 }
            qualityColors[quality] = color
        end
    end
    plate:SetRing(color)
    local fs = levels[button]
    if not fs then
        fs = Theme:Text(button, Theme.fs.micro, C.lite, "value")
        fs:SetDrawLayer("OVERLAY", 7)
        fs:SetPoint("BOTTOMRIGHT", -2, 2)
        levels[button] = fs
    end
    local level
    if o.itemLevel and id and GetInventoryItemID("player", id) and ItemLocation and C_Item and C_Item.GetCurrentItemLevel then
        local loc = ItemLocation:CreateFromEquipmentSlot(id)
        if loc and C_Item.DoesItemExist(loc) then level = C_Item.GetCurrentItemLevel(loc) end
    end
    fs:SetText(level and level > 1 and tostring(level) or "")
end

-- Only the equipment slots (the bag bar's CharacterBag*Slot buttons are slots too; review
-- 30.11.2026: they got a quality ring and an item level).
function Skin.ApplyCharacter()
    for button in pairs(Skin.slotPlates) do
        local name = type(button.GetName) == "function" and button:GetName()
        if levels[button] ~= nil or (type(name) == "string" and name:find("^Character") and not name:find("Bag")) then
            updateSlot(button)
        end
    end
end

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
    if Skin.IsWidget(frame.Title) then
        -- Field head: left, like Borometer's field heads (was centred).
        Skin.Font(frame.Title, "headline", C.text)
        frame.Title:ClearAllPoints()
        frame.Title:SetPoint("LEFT", frame, "LEFT", 6, 0)
        frame.Title:SetJustifyH("LEFT")
    end
    if Skin.IsWidget(frame.Label) then
        Skin.Font(frame.Label, "label", C.dim)
    end
    -- Values in the bright ink, like the numbers of Borometer's tables; gold stays for the one
    -- number that counts (Glut-Regel), not every stat.
    if Skin.IsWidget(frame.Value) then Skin.Font(frame.Value, "labelBold", C.inkHi) end
end

-- Reputation list rows (ScrollBox elements): names in Borometer type, the bar a dark well with
-- Blizzard's coloured fill (the colour tells the standing), headers in Anton.
local function styleRepRow(row)
    if not Skin.Once(row) then return end
    if Skin.IsWidget(row.Name) then Skin.Font(row.Name, "headline", C.text) end
    local content = row.Content
    if not Skin.IsWidget(content) then return end
    if Skin.IsWidget(content.Name) then Skin.Font(content.Name, "label", C.text) end
    local bar = content.ReputationBar
    local area = Skin.IsWidget(bar) and bar.FillArea
    if Skin.IsWidget(area) then
        for _, r in ipairs({ area:GetRegions() }) do
            if Skin.IsWidget(r) and r ~= area.Fill and r.IsObjectType and r:IsObjectType("Texture")
                and not r:IsObjectType("MaskTexture") then
                r:SetAlpha(0)
            end
        end
        Theme:Plate(area, { radius = Theme.radius.control, fill = C.well, ring = C.hairStrong })
        if Skin.IsWidget(area.Text) then Skin.Font(area.Text, "hint", C.inkSoft) end
    end
    if Skin.IsWidget(content.BackgroundHighlight) then content.BackgroundHighlight:SetAlpha(0) end
end

local function styleStatsScroll(holder)
    if not Skin.IsWidget(holder) then return end
    Skin.Hide(holder.Border)
    if Skin.IsWidget(holder.ClassBackground) then holder.ClassBackground:SetAlpha(0.25) end
    if Skin.IsWidget(holder.ScrollBox) and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        -- Existing rows only when the list has its view (ForEachFrame hands the frame first);
        -- the callback hands the owner first.
        if holder.ScrollBox:GetView() then holder.ScrollBox:ForEachFrame(function(frame) styleStatRow(frame) end) end
        ScrollUtil.AddInitializedFrameCallback(holder.ScrollBox, function(_, frame) styleStatRow(frame) end, holder, false)
    end
end

local function styleStatsPane()
    local pane = CharacterStatsPane
    if not pane then return end
    for _, key in ipairs(CATEGORIES) do
        local cat = pane[key]
        if Skin.IsWidget(cat) then
            Skin.Hide(cat.Background)
            Skin.Font(cat.Title, "headline", C.text)
            if Skin.IsWidget(cat.Title) then
                cat.Title:ClearAllPoints()
                cat.Title:SetPoint("LEFT", cat, "LEFT", 6, 0)
                cat.Title:SetJustifyH("LEFT")
            end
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
    Theme:Plate(scene, { fill = C.pitch, alpha = 0.9, ring = C.hair })
    -- Zoom, rotate and reset: quiet glyphs, bright under the pointer (no gold on controls).
    local cf = scene.ControlFrame
    if Skin.IsWidget(cf) then
        Skin.Steppers(cf.zoomInButton, cf.zoomOutButton, cf.rotateLeftButton, cf.rotateRightButton, cf.resetButton)
    end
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
    -- The arrow beside "Level 44 Priest" that folds the stats pane (Forever's Camelot
    -- CharacterFrame.xml; frame stack 01.12.2026): Blizzard gold, now a quiet glyph like the zoom
    -- buttons, bright under the pointer.
    if Skin.IsWidget(CharacterFrameRightPaneToggleButton) then Skin.Steppers(CharacterFrameRightPaneToggleButton) end

    for _, slot in ipairs(SLOTS) do
        local button = _G["Character" .. slot .. "Slot"]
        Skin.ItemSlot(button)
        if Skin.IsWidget(button) then updateSlot(button) end
    end
    if type(PaperDollItemSlotButton_Update) == "function" then
        hooksecurefunc("PaperDollItemSlotButton_Update", updateSlot)
    end
    local rep = ReputationFrame
    if Skin.IsWidget(rep) and Skin.IsWidget(rep.ScrollBox) and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        if rep.ScrollBox:GetView() then rep.ScrollBox:ForEachFrame(function(row) styleRepRow(row) end) end
        ScrollUtil.AddInitializedFrameCallback(rep.ScrollBox, function(_, row) styleRepRow(row) end, rep, false)
    end
    styleModel()
    styleStatsPane()
    styleStatsScroll(CharacterStatsPaneScrollBox)
    styleStatsScroll(CharacterStatsPanePetScrollBox)
    Skin.Font(CharacterLevelText, "label", C.inkSoft)

    if doll then
        local sets = doll.EquipmentManagerPane
        if Skin.IsWidget(sets) then
            Skin.Button(sets.EquipSet)
            Skin.Button(sets.SaveSet)
        end
    end
end)
