local _, ns = ...

-- Statistics (Forever's character window tab "Statistik", Blizzard_Statistics/Camelot): a ScrollBox
-- list of headers (StatisticsHeaderTemplate: collapse bar art), entries (Name, Value, a mouse-over
-- line in Content.BackgroundHighlight) and sub headers with a +/- button. Rows are made and reused
-- by Blizzard, so they are styled from the ScrollBox's initialized-frame callback.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget

local done = setmetatable({}, { __mode = "k" })

local function styleHeader(row)
    for _, r in ipairs({ row:GetRegions() }) do
        if isWidget(r) and r:IsObjectType("Texture") and r ~= row.StateIcon then r:SetAlpha(0) end
    end
    local hl = row.GetHighlightTexture and row:GetHighlightTexture()
    if isWidget(hl) then hl:SetAlpha(0) end
    local plate = Theme:Plate(row, { radius = R.nest, grad = Theme.grad.lift2, ring = C.ctlEdge, inset = 1 })
    row:HookScript("OnEnter", function() plate:SetRing(C.ctlEdgeHi) end)
    row:HookScript("OnLeave", function() plate:SetRing(C.ctlEdge) end)
    if isWidget(row.StateIcon) then Skin.Tint(row.StateIcon, C.dim, true) end
end

local function styleEntry(row)
    local content = row.Content
    local hl = isWidget(content) and content.BackgroundHighlight
    if isWidget(hl) then
        for _, t in ipairs(hl.TextureRegions or {}) do Skin.Tint(t, C.lite, true) t:SetAlpha(0.12) end
    end
    local toggle = row.ToggleCollapseButton
    if isWidget(toggle) then
        for _, t in ipairs({ toggle:GetNormalTexture(), toggle:GetPushedTexture() }) do
            if isWidget(t) then Skin.Tint(t, C.dim, true) end
        end
    end
end

local function styleRow(row)
    if not isWidget(row) then return end
    if not done[row] then
        done[row] = true
        if isWidget(row.StateIcon) then styleHeader(row) else styleEntry(row) end
    end
    -- Fonts on every fill (Blizzard sets the colours per row kind).
    if isWidget(row.Name) then Skin.Font(row.Name, isWidget(row.StateIcon) and "labelBold" or "label",
        isWidget(row.StateIcon) and C.text or C.inkSoft) end
    local content = row.Content
    if isWidget(content) then
        if isWidget(content.Name) then Skin.Font(content.Name, "label", C.inkSoft) end
        if isWidget(content.Value) then Skin.Font(content.Value, "labelBold", C.inkHi) end
    end
end

Skin:Register("Statistics", "Blizzard_Statistics", function()
    local f = StatisticsFrame
    if not isWidget(f) or not isWidget(f.ScrollBox) then return end
    local box = f.ScrollBox
    if box:GetView() then box:ForEachFrame(styleRow) end
    if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(box, function(_, row) ns.Debug.Guard("Skin:Statistics", styleRow, row) end, f, false)
    end
    if isWidget(f.ScrollBar) and Skin.ScrollBar then Skin.ScrollBar(f.ScrollBar) end
    -- The whole width (wish 01.12.2026: "den Platz ausnutzen"): Blizzard lays the list into the
    -- left pane only; the right pane (the stats column, opened and closed with the arrow) stays
    -- empty on this tab. While it is open the list reaches over it; closed, the left pane again.
    local cf = CharacterFrame
    local left, right = cf and cf.LeftPaneHost, cf and cf.RightPaneHost
    if isWidget(left) then
        local function fit()
            local wide = isWidget(right) and right:IsShown()
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -40)
            box:SetPoint("BOTTOMRIGHT", wide and right or left, "BOTTOMRIGHT", -25, 15)
        end
        fit()
        f:HookScript("OnShow", fit)
        if type(cf.RefreshRightPane) == "function" then
            hooksecurefunc(cf, "RefreshRightPane", function() ns.Debug.Guard("Skin:Statistics", fit) end)
        end
    end
end)
