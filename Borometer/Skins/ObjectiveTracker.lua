local _, ns = ...

-- Quest tracker (Blizzard_ObjectiveTracker, Forever 1.60.1). It lies over the game world, so it
-- follows DESIGN.md's overlay rule: no plates, legibility comes from the type itself (contour on
-- Anton, dark shadow on running text). Heads lose the metal bar art and get Anton plus a hairline.
-- Blizzard's colors stay: yellow, grey and green tell difficulty and completion.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local function styleHeader(header)
    if not Skin.Once(header) then return end
    Skin.Hide(header.Background)
    if Skin.IsWidget(header.Text) then
        -- Set on the string itself, so Blizzard's font-object swaps (text size) do not undo it.
        Skin.Font(header.Text, "headline", C.text)
        Theme:Hairline(header, header, "bottom", C.hairStrong)
    end
    local button = header.MinimizeButton
    if Skin.IsWidget(button) then
        Skin.Tint(button:GetNormalTexture(), C.dim, true)
        Skin.Tint(button:GetPushedTexture(), C.amber, true)
    end
end

local function styleModule(module)
    if Skin.IsWidget(module) and Skin.IsWidget(module.Header) then styleHeader(module.Header) end
end

-- Quest titles use ObjectiveTrackerHeaderFont, objective lines ObjectiveTrackerLineFont. Blizzard
-- points both at a new ObjectiveTrackerFontNN family when the Edit Mode text size changes, so the
-- face is re-applied after every SetTextSize, keeping Blizzard's size.
local function styleFonts()
    local line, head = ObjectiveTrackerLineFont, ObjectiveTrackerHeaderFont
    if line and line.GetFont then
        local _, size = line:GetFont()
        line:SetFont(Theme.body, (size or 12) + 0.5, "")
        line:SetShadowColor(0, 0, 0, 0.95)
        line:SetShadowOffset(1, -1)
    end
    if head and head.GetFont then
        local _, size = head:GetFont()
        head:SetFont(Theme.bodyBold, (size or 14), "")
        head:SetShadowColor(0, 0, 0, 0.95)
        head:SetShadowOffset(1, -1)
    end
end

Skin:Register("ObjectiveTracker", "Blizzard_ObjectiveTracker", function()
    local tracker = ObjectiveTrackerFrame
    if not Skin.IsWidget(tracker) then return end
    if Skin.IsWidget(tracker.Header) then styleHeader(tracker.Header) end
    for _, module in ipairs(type(tracker.modules) == "table" and tracker.modules or {}) do styleModule(module) end
    if type(tracker.AddModule) == "function" then
        hooksecurefunc(tracker, "AddModule", function(_, module) styleModule(module) end)
    end
    styleFonts()
    if ObjectiveTrackerManager and type(ObjectiveTrackerManager.SetTextSize) == "function" then
        hooksecurefunc(ObjectiveTrackerManager, "SetTextSize", styleFonts)
    end
end)
