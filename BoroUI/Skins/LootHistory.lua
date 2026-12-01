local _, ns = ...

-- Loot rolls (GroupLootHistoryFrame, Blizzard_FrameXML/Mainline/LootHistory.xml in Forever;
-- wish 30.11.2026, screenshot). The window (DefaultPanelFlatTemplate) goes through Skin.Window;
-- the encounter dropdown, the scroll bar and the close button through its walk. Added here:
--   entries   item cards from the ScrollBox: the painted card ("looting_itemcard_bg") and its
--             frame off, a Borometer card under each, the item slot as a Borometer slot. The
--             quality colour of the name and the winner's check stay (they carry meaning).
--   timer     the roll timer bar as a dark well with an amber fill.
--   resize    the corner handle quiet.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local cards = setmetatable({}, { __mode = "k" })

local function entry(e)
    if not isWidget(e) then return end
    local art = e.BackgroundArtFrame
    if isWidget(art) then
        if isWidget(art.NameFrame) then art.NameFrame:SetAlpha(0) end
        if isWidget(art.BorderFrame) then art.BorderFrame:SetAlpha(0) end
    end
    if not cards[e] then
        cards[e] = Theme:Plate(e, { radius = Theme.radius.control, fill = C.comb, ring = C.hairStrong, inset = 1 })
        if isWidget(e.Item) then Skin.ItemSlot(e.Item) end
    end
end

local function timer(t)
    if not isWidget(t) or not Skin.Once(t) then return end
    if isWidget(t.Background) then t.Background:SetAlpha(0) end
    if isWidget(t.Border) then t.Border:SetAlpha(0) end
    Theme:Plate(t, { radius = Theme.radius.control, fill = C.well, ring = C.hairStrong })
    if isWidget(t.Fill) then
        t.Fill:SetTexture(Theme.bar)
        t.Fill:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
    end
end

Skin:Register("LootHistory", nil, function()
    local f = GroupLootHistoryFrame
    if not isWidget(f) then return end
    Skin.Window(f)
    timer(f.Timer)
    if isWidget(f.ResizeButton) then
        for _, r in ipairs({ f.ResizeButton:GetRegions() }) do Skin.Tint(r, C.dim, true) end
    end
    if isWidget(f.ScrollBox) and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        if f.ScrollBox:GetView() then f.ScrollBox:ForEachFrame(function(e) ns.Debug.Guard("Skin:LootHistory", entry, e) end) end
        ScrollUtil.AddInitializedFrameCallback(f.ScrollBox, function(_, e)
            ns.Debug.Guard("Skin:LootHistory", entry, e)
        end, f, false)
    end
    if isWidget(f.PerfectAnimFrame) then entry(f.PerfectAnimFrame) end
end)
