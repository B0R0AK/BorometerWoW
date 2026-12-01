local _, ns = ...

-- Quest tracker (Blizzard_ObjectiveTracker, Forever 1.60.1). Reworked 30.11.2026 (wish: a nicer
-- tracker): heads without Blizzard's bar art (Anton, a fine rule under the module heads), quiet
-- "–" / "+" glyphs instead of the collapse buttons, Borometer's type on titles and lines, and an
-- optional dark glass under each module so the text reads over bright ground. Blizzard's
-- colours stay: yellow, grey and green tell difficulty and completion.
-- Only setters and post-hooks; the tracker's quest item buttons are secure, nothing here touches
-- them or Blizzard's tables (writing OBJECTIVE_TRACKER_COLOR would taint the tracker).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("tracker", {
    glass = true, glassAlpha = 0.45,   -- dark glass under the tracker
    headSize = 15,                     -- module heads ("Quests"), Anton
    titleSize = 0, lineSize = 0,       -- 0 = Blizzard's size (Edit Mode text size) plus our step
})

local function cfg() return ns.Config:Get("tracker") end

local heads = {}   -- header -> { glyph }

-- Blizzard's head art: a bar atlas under the text, and glow/shine textures its animation fades in.
-- The bar texture is emptied (an alpha would come back with the animation), the effects hidden.
local function clearArt(tex)
    if not Skin.IsWidget(tex) then return end
    tex:SetTexture(nil)
    tex:SetAlpha(0)
    if type(tex.SetAtlas) == "function" then
        local busy = false
        hooksecurefunc(tex, "SetAtlas", function(self)
            if busy then return end
            busy = true
            self:SetTexture(nil)
            busy = false
        end)
    end
end

local function styleMinimize(header)
    local button = header.MinimizeButton
    if not Skin.IsWidget(button) then return end
    for _, tex in ipairs({ button:GetNormalTexture(), button:GetPushedTexture(), button:GetHighlightTexture() }) do
        if Skin.IsWidget(tex) then tex:SetAlpha(0) end
    end
    local glyph = Theme:Text(button, Theme.fs.lg, C.dim, "label")
    glyph:SetPoint("CENTER", 0, 1)
    glyph:SetText("–")
    button:HookScript("OnEnter", function() glyph:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3]) end)
    button:HookScript("OnLeave", function() glyph:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
    if type(header.SetCollapsed) == "function" then
        hooksecurefunc(header, "SetCollapsed", function(_, collapsed) glyph:SetText(collapsed and "+" or "–") end)
    end
    return glyph
end

local function styleHeader(header, main)
    if not Skin.Once(header) then return end
    clearArt(header.Background)
    Skin.Hide(header.Glow)
    Skin.Hide(header.Shine)
    local h = { main = main }
    if Skin.IsWidget(header.Text) then
        h.text = header.Text
        if not main then
            h.rule = Theme:Hairline(header, header, "bottom", C.hairStrong)
        end
    end
    h.glyph = styleMinimize(header)
    heads[header] = h
end

local function applyHeader(header, h)
    if not h.text then return end
    local size = h.main and (cfg().headSize + 2) or cfg().headSize
    Theme:SetRole(h.text, h.main and "section" or "headline", C.text)
    h.text:SetFont(Theme.display, size, Theme:Flags("OUTLINE"))
end

local moduleGlass, applyGlass
local function styleModule(module)
    if Skin.IsWidget(module) and Skin.IsWidget(module.Header) then
        styleHeader(module.Header, false)
        applyHeader(module.Header, heads[module.Header])
        moduleGlass(module)
        applyGlass()
    end
end

-- Quest titles use ObjectiveTrackerHeaderFont, objective lines ObjectiveTrackerLineFont. Blizzard
-- points both at a new ObjectiveTrackerFontNN family when the Edit Mode text size changes, so the
-- face is re-applied after every SetTextSize.
local function styleFonts()
    local o = cfg()
    local line, head = ObjectiveTrackerLineFont, ObjectiveTrackerHeaderFont
    if line and line.GetFont then
        local _, size = line:GetFont()
        line:SetFont(Theme.body, o.lineSize > 0 and o.lineSize or (size or 12) + 0.5, Theme:Flags(""))
        line:SetShadowColor(0, 0, 0, 0.95)
        line:SetShadowOffset(1, -1)
    end
    if head and head.GetFont then
        local _, size = head:GetFont()
        head:SetFont(Theme.bodyBold, o.titleSize > 0 and o.titleSize or (size or 14), Theme:Flags(""))
        head:SetShadowColor(0, 0, 0, 0.95)
        head:SetShadowOffset(1, -1)
    end
end

-- The glass: a dark rounded plate under each module (Quests, Achievements …); a module's frame
-- has the height of its content, the tracker frame itself has Edit Mode's fixed height.
local glasses = {}  -- module -> plate
moduleGlass = function(module)
    if not Skin.IsWidget(module) or glasses[module] then return end
    local holder = CreateFrame("Frame", nil, module)
    holder:SetPoint("TOPLEFT", module, "TOPLEFT", -10, 4)
    holder:SetPoint("BOTTOMRIGHT", module, "BOTTOMRIGHT", 6, -6)
    holder:SetFrameLevel(math.max(0, module:GetFrameLevel() - 1))
    glasses[module] = { holder = holder,
        plate = Theme:Plate(holder, { radius = Theme.radius.popover, fill = C.pitch, alpha = cfg().glassAlpha, ring = C.hair }) }
end

applyGlass = function()
    local o = cfg()
    for _, g in pairs(glasses) do
        g.holder:SetShown(o.glass)
        g.plate:SetFill(C.pitch, o.glassAlpha)
    end
end

function Skin.ApplyTracker()
    for header, h in pairs(heads) do applyHeader(header, h) end
    styleFonts()
    applyGlass()
    -- No call into Blizzard's layout from here: the tracker holds secure quest item buttons, a
    -- refresh run by addon code could block them in combat. Font objects update their strings.
end

Skin:Register("ObjectiveTracker", "Blizzard_ObjectiveTracker", function()
    local tracker = ObjectiveTrackerFrame
    if not Skin.IsWidget(tracker) then return end
    if Skin.IsWidget(tracker.Header) then
        styleHeader(tracker.Header, true)
        applyHeader(tracker.Header, heads[tracker.Header])
    end
    for _, module in ipairs(type(tracker.modules) == "table" and tracker.modules or {}) do styleModule(module) end
    if type(tracker.AddModule) == "function" then
        hooksecurefunc(tracker, "AddModule", function(_, module) styleModule(module) end)
    end
    if Skin.IsWidget(tracker.NineSlice) then tracker.NineSlice:SetAlpha(0) end
    styleFonts()
    applyGlass()
    if ObjectiveTrackerManager and type(ObjectiveTrackerManager.SetTextSize) == "function" then
        hooksecurefunc(ObjectiveTrackerManager, "SetTextSize", styleFonts)
    end
end)
