local _, ns = ...

-- BugSack: title band, error text in a well and a quiet footer, on top of Skin.Window.
-- The window is built on the first open, so the skin follows OpenSack and OpenConfig.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

-- Layout: title "BugSack" left in the band, beside it the session line (BugSack's own text), the
-- count as a gold number at the right (newer BugSack: then the search box and the send button). Below: the error text in a well, then a quiet footer with
-- short buttons (back left, forward right, the action in the middle).
local GAP, HEIGHT, NAV_W, MID_W, EDGE = 8, 26, 120, 170, 12

-- The name in the band; returns where the session line may start.
local function title(window)
    local box = window.TitleContainer
    local fs = isWidget(box) and box.TitleText or window.TitleText
    if not (isWidget(fs) and type(fs.SetText) == "function") then return EDGE end
    local now = type(fs.GetText) == "function" and fs:GetText()
    if now == nil or now == "" then fs:SetText("BugSack") end
    local w = type(fs.GetStringWidth) == "function" and fs:GetStringWidth() or 0
    return 14 + ((type(w) == "number" and w > 0) and w or 64) + 14
end

-- Session button, filter label and filter box start after the name (BugSack puts them at 40,
-- beside the portrait that is gone); the count becomes a number.
local function heads(window, left)
    local box = window.TitleContainer
    if not isWidget(box) then return end
    local function shift(obj)
        for i = 1, obj:GetNumPoints() do
            local point, rel, relPoint, x, y = obj:GetPoint(i)
            if rel == box and x == 40 and (point == "TOPLEFT" or point == "BOTTOMLEFT" or point == "LEFT") then
                obj:SetPoint(point, rel, relPoint, left, y)
            end
        end
    end
    for i = 1, box:GetNumChildren() do
        local child = select(i, box:GetChildren())
        if isWidget(child) and child:IsObjectType("Button") then
            Skin.ButtonFonts(child, "label", "dim", "inkHi", "dim")
            shift(child)
        elseif isWidget(child) and child:IsObjectType("EditBox") then
            -- The search box brings its own three-part picture.
            for _, key in ipairs({ "Left", "Middle", "Right" }) do Skin.Hide(child[key]) end
            Theme:Plate(child, { fill = C.well, ring = C.hair, inset = 1, control = true })
        end
    end
    local name = box.TitleText
    for i = 1, box:GetNumRegions() do
        local r = select(i, box:GetRegions())
        if isWidget(r) and r ~= name and r:IsObjectType("FontString") then
            local point = r:GetPoint(1)
            if point == "RIGHT" then
                -- The count ("3/10"): a number, so gold (ember rule).
                Skin.Font(r, "section", C.gold)
            else
                Skin.Font(r, "label", C.dim)
                shift(r)
            end
        end
    end
end

-- Footer: short buttons instead of three that fill the whole width.
local function buttons(window)
    local prev, nxt = BugSackPrevButton, BugSackNextButton
    if not (isWidget(prev) and isWidget(nxt)) then return end
    nxt:ClearAllPoints()
    nxt:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -EDGE, EDGE)
    prev:ClearAllPoints()
    prev:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", EDGE, EDGE)
    for _, b in ipairs({ prev, nxt }) do b:SetSize(NAV_W, HEIGHT) end
    -- Newer BugSack: the middle button highlights the text, and "send" is a small button beside
    -- the close button that stays where BugSack puts it.
    local highlight = rawget(_G, "BugSackHighlightButton")
    for _, b in ipairs({ highlight or BugSackSendButton, BugSackWipeButton }) do
        if isWidget(b) then
            b:ClearAllPoints()
            b:SetSize(MID_W, HEIGHT)
            b:SetPoint("BOTTOM", window, "BOTTOM", 0, EDGE)
        end
    end
end

-- The error text in BoroUI's text font, at the size chosen in BugSack's options.
local styling = false
local function textFont(text)
    if styling or not isWidget(text) or type(text.GetFont) ~= "function" then return end
    local _, size = text:GetFont()
    if type(size) ~= "number" or size < 1 then size = 12 end
    styling = true
    text:SetFont(Theme.body, size, "")
    text:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
    styling = false
end

local done = false
local function skin()
    local window = BugSackFrame
    if not isWidget(window) then return false end
    if done then return true end
    done = true
    Skin.Window(window, {})
    local text = BugSackScrollText
    local scroll = isWidget(text) and text:GetParent()
    buttons(window)
    if isWidget(scroll) then
        -- The well spans the window; the text keeps a margin inside it.
        local nxt = BugSackNextButton
        local field = CreateFrame("Frame", nil, window)
        field:SetPoint("TOPLEFT", window, "TOPLEFT", EDGE, -34)
        if isWidget(nxt) then
            field:SetPoint("BOTTOMRIGHT", nxt, "TOPRIGHT", 0, GAP)
        else
            field:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -EDGE, EDGE + HEIGHT + GAP)
        end
        Theme:Plate(window, { anchor = field, radius = Theme.radius.nest, fill = C.well, ring = C.hair, base = 3 })
        if type(scroll.ClearAllPoints) == "function" then
            scroll:ClearAllPoints()
            -- 750 wide like BugSack's text (the window is 800), the scroll bar right of it.
            scroll:SetPoint("TOPLEFT", field, "TOPLEFT", 6, -8)
            scroll:SetPoint("BOTTOMRIGHT", field, "BOTTOMRIGHT", -20, 8)
        end
        textFont(text)
        -- BugSack sets the font object again when its size option changes.
        if type(text.SetFontObject) == "function" then
            hooksecurefunc(text, "SetFontObject", function(self) ns.Debug.Guard("Skin:BugSack", textFont, self) end)
        end
    end
    heads(window, title(window))
    return true
end

Skin:Register("BugSack", "BugSack", function()
    if skin() then return end
    local addon = BugSack
    if type(addon) ~= "table" then return end
    for _, method in ipairs({ "OpenSack", "OpenConfig" }) do
        if type(addon[method]) == "function" then
            hooksecurefunc(addon, method, function() ns.Debug.Guard("Skin:BugSack", skin) end)
        end
    end
end)
