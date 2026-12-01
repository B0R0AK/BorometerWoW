local _, ns = ...

-- Loot window rows (wish 01.12.2026: "LootFrame redesignen, mehr Richtung BoroUI"). The window
-- itself is a BoroUI card (Skins/Windows.lua, quiet title). Its rows (LootFrameItemElement /
-- LootFrameMoneyElement, ScrollBox elements made and reused by Blizzard) lose Blizzard's item
-- card art (NameFrame, BorderFrame, QualityStripe, the click strokes) and become a quiet well row:
-- the icon in a slot whose ring takes the item quality colour (Blizzard colours the NameFrame per
-- quality; that colour moves to the ring), the name in semibold text in its quality colour, a
-- soft wash under the pointer.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget

local rows = setmetatable({}, { __mode = "k" })
local ART = { "NameFrame", "BorderFrame", "QualityStripe", "HighlightNameFrame", "PushedNameFrame" }

local function quality(row, r, g, b)
    local p = rows[row]
    if not (p and p.slot) then return end
    -- Common white reads as "no quality": the quiet ring then.
    if r and g and b and not (r > 0.95 and g > 0.95 and b > 0.95) then
        p.slot:SetRing({ r, g, b, 1 })
    else
        p.slot:SetRing(C.hairStrong)
    end
end

local function styleRow(row)
    if not isWidget(row) then return end
    local p = rows[row]
    if not p then
        p = {}
        rows[row] = p
        for _, k in ipairs(ART) do
            local t = row[k]
            if isWidget(t) then t:SetAlpha(0) end
        end
        p.card = Theme:Plate(row, { radius = R.nest, fill = C.well, alpha = 0.55, ring = C.hair, inset = 1 })
        p.wash = Theme:Plate(row, { radius = R.nest, fill = C.pickWash, ring = false, inset = 1, base = 1 })
        p.wash:SetShown(false)
        if isWidget(row.HighlightNameFrame) then
            hooksecurefunc(row.HighlightNameFrame, "Show", function() p.wash:SetShown(true) end)
            hooksecurefunc(row.HighlightNameFrame, "Hide", function() p.wash:SetShown(false) end)
        end
        if isWidget(row.Item) then
            p.slot = Skin.ItemSlot(row.Item)
            if isWidget(row.Item.IconBorder) then row.Item.IconBorder:SetAlpha(0) end
        end
        if isWidget(row.NameFrame) then
            hooksecurefunc(row.NameFrame, "SetVertexColor", function(_, r, g, b) quality(row, r, g, b) end)
        end
    end
    -- Fonts each fill: Blizzard colours the name with SetVertexColor (quality), so the text
    -- colour stays white underneath.
    if isWidget(row.Text) then
        row.Text:SetFont(Theme.bodyBold, Theme.fs.sm, Theme:Flags(""))
        row.Text:SetTextColor(1, 1, 1, 1)
        row.Text:SetShadowColor(0, 0, 0, 0.9)
        row.Text:SetShadowOffset(1, -1)
    end
    if isWidget(row.QualityText) then Theme:SetRole(row.QualityText, "hint", C.dim) end
    if isWidget(row.NameFrame) then quality(row, row.NameFrame:GetVertexColor()) end
end

Skin:Register("Loot", "Blizzard_UIPanels_Game", function()
    local f = LootFrame
    if not isWidget(f) or not isWidget(f.ScrollBox) then return end
    local box = f.ScrollBox
    if box:GetView() then box:ForEachFrame(styleRow) end
    if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(box, function(_, row) ns.Debug.Guard("Skin:Loot", styleRow, row) end, f, false)
    end
end)

Skin.LootRowForTest = styleRow  -- tests
