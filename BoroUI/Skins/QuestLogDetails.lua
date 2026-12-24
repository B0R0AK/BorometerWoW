local _, ns = ...

-- The quest page of the quest log, its quest text block, the popup window and the skin "QuestLog".
-- The dialog at the NPC (Skins/QuestDialog.lua) shows the same text block and rewards.
-- No field, no hook, no script on Blizzard's frames. Inks only with the dark quest text.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local WM = ns.WorldMapSkin
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local QL = ns.QuestLogSkin
local free = WM.Free
local dark = QL.Dark

local function ink(fs, c)
    if not isWidget(fs) or type(fs.SetTextColor) ~= "function" then return end
    -- Blizzard hides some texts by alpha until the quest text is written out: that alpha stays.
    local alpha = fs:GetAlpha()
    fs:SetTextColor(c[1], c[2], c[3], 1)
    if ns.IsPlain(alpha) and type(alpha) == "number" then fs:SetAlpha(alpha) end
end
QL.Ink = ink

-- The name in the colour of the item's quality, read from the edge Blizzard colours.
-- Blizzard uses the buttons again for the next quest: a common item gets the plain ink back.
local tinted = setmetatable({}, { __mode = "k" })
local quality = {}
local function nameInk(b)
    local edge, r, g, bl = b.IconBorder, nil, nil, nil
    if isWidget(edge) and edge:IsShown() then r, g, bl = edge:GetVertexColor() end
    if type(r) == "number" and ns.IsPlain(r) and not (r > 0.95 and g > 0.95 and bl > 0.95) then
        quality[1], quality[2], quality[3] = r, g, bl
        ink(b.Name, quality)
        tinted[b] = true
    elseif tinted[b] then
        ink(b.Name, C.text)
        tinted[b] = nil
    end
end

-- One reward: Blizzard's name plate goes, the symbol stands in an item slot on a quiet box.
-- `number`: the name is an amount and reads gold.
local HIDE = { "NameFrame", "CircleBackground", "CircleBackgroundGlow" }
local function box(b, number)
    if not free(b) then return end
    if isWidget(b.Icon) and isWidget(b.NameFrame or b.FrameRight) then
        if PS.Once(b) then
            for _, k in ipairs(HIDE) do Skin.Hide(b[k]) end
            -- Spells and titles are larger than what they show: their box ends at the name.
            local height = b:GetHeight()
            local spell = type(height) == "number" and height > 45
            if spell or b.FrameRight then CS.Strip(b, { [b.Icon] = true }) end
            local plate = Theme:Plate(b, { radius = R.control, fill = C.well, ring = C.hair })
            if b.FrameRight then
                plate:Box(b.Icon, 0, 0, 0, 0, b.FrameRight)
            elseif spell then
                plate:Box(b.Icon, 0, 1, 8, 0, b.Name)
            end
            Skin.ItemSlot(b, b.Icon)
        end
        if number then ink(b.Name, C.gold) else nameInk(b) end
        ink(b.RewardAmount, C.gold)  -- reputation
    elseif isWidget(b.GoldButton) then
        PS.GoldNumber(b)  -- the large block's money
    end
    ink(b.ValueText, C.gold)  -- the large block's experience line, and skill points
end
QL.Box = box

-- The chosen reward: Blizzard moves and shows its own glow frame; a gold frame of ours rides on it.
local choices = setmetatable({}, { __mode = "k" })
local function choice(glow)
    if not isWidget(glow) or not PS.Once(glow) then return end
    CS.Strip(glow)
    local f = CreateFrame("Frame", nil, glow)
    f:SetSize(147, 41)  -- Blizzard's large reward button; the glow starts 8 left of and 7 above it
    f:SetPoint("TOPLEFT", glow, "TOPLEFT", 8, -7)
    choices[glow] = Theme:Plate(f, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true })
end
function QL.ChoiceOf(glow) return choices[glow] end  -- tests

local AMOUNTS = { "XPFrame", "MoneyFrame" }
local OTHERS = { "HonorFrame", "SkillPointFrame", "ArtifactXPFrame", "WarModeBonusFrame", "TitleFrame" }
local function rewards(rf)
    if not isWidget(rf) then return end
    for _, b in ipairs(type(rf.RewardButtons) == "table" and rf.RewardButtons or {}) do box(b) end
    for _, k in ipairs(AMOUNTS) do box(rf[k], true) end
    for _, k in ipairs(OTHERS) do box(rf[k]) end
    if isWidget(rf.HonorFrame) then ink(rf.HonorFrame.Count, C.gold) end
    -- Forever's list of everything it shows now: also spells, reputation and the small lines between.
    for _, e in ipairs(type(rf.activeRewardElements) == "table" and rf.activeRewardElements or {}) do
        if isWidget(e.Icon) then box(e, e == rf.XPFrame or e == rf.MoneyFrame) elseif dark() then ink(e, C.inkSoft) end
    end
    choice(rf.ItemHighlight)
    if dark() then ink(rf.Header, C.dimmer) end
end

-- An objective: "(Complete)" becomes a check before the dimmed line, an open one a gold count.
local function objective(fs)
    if not isWidget(fs) or type(fs.GetText) ~= "function" then return end
    local text = fs:GetText()
    if not ns.IsPlain(text) or type(text) ~= "string" then return end
    local tail = type(COMPLETE) == "string" and (" (" .. COMPLETE .. ")")
    if tail and #text > #tail and text:sub(-#tail) == tail then
        if type(fs.GetFont) == "function" and fs:GetFont() == Theme.body then
            fs:SetText("✓ " .. text:sub(1, #text - #tail))
        end
        ink(fs, C.dimmer)
    elseif text:sub(1, #"✓ ") ~= "✓ " then
        QL.GildText(fs)
    end
end

local HEADS = { "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader" }
-- The required money line is dark in Blizzard's code whatever the ground.
local TEXTS = { "QuestInfoDescriptionText", "QuestInfoObjectivesText", "QuestInfoRewardText", "QuestInfoQuestType",
    "QuestInfoGroupSize", "QuestInfoRequiredMoneyText" }

-- The quest text block as it stands now (map page, popup window or the dialog at the NPC).
function QL.Info()
    if dark() then
        ink(rawget(_G, "QuestInfoTitleHeader"), C.text)
        for _, name in ipairs(HEADS) do ink(rawget(_G, name), C.dimmer) end
        for _, name in ipairs(TEXTS) do ink(rawget(_G, name), C.text) end
        local of = rawget(_G, "QuestInfoObjectivesFrame")
        for _, fs in ipairs(isWidget(of) and type(of.Objectives) == "table" and of.Objectives or {}) do
            objective(fs)
        end
    end
    rewards(rawget(_G, "MapQuestInfoRewardsFrame"))
    rewards(rawget(_G, "QuestInfoRewardsFrame"))
    box(rawget(_G, "QuestInfoSpellObjectiveFrame"))
end

local function panelButton(b)
    if free(b) then Parts.Button(b) end
end

function QL.Details(d)
    if not free(d) then return end
    if Skin.Once(d) then
        local bf = d.BorderFrame
        if isWidget(bf) then for _, k in ipairs({ "Border", "TopDetail", "Shadow" }) do Skin.Hide(bf[k]) end end
        if isWidget(d.BackFrame) then Skin.StripTextures(d.BackFrame) end
    end
    if isWidget(d.BackFrame) then panelButton(d.BackFrame.BackButton) end
    panelButton(d.AbandonButton)
    panelButton(d.ShareButton)
    panelButton(d.TrackButton)
    if isWidget(d.ScrollFrame) and free(d.ScrollFrame.ScrollBar) then Parts.ScrollBar(d.ScrollFrame.ScrollBar) end
    -- The reward strip (parchment art) goes only with the dark quest text.
    local rc = d.RewardsFrameContainer
    local rf = isWidget(rc) and rc.RewardsFrame
    if isWidget(rf) and dark() then
        if Skin.Once(rf) then
            for _, k in ipairs({ "Top", "Bottom", "Background" }) do Skin.Hide(rf[k]) end
            Theme:Plate(rf, { fill = C.well, ring = false })
            local line = rf:CreateTexture(nil, "BORDER")
            line:SetTexture(Theme.bar)
            line:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4])
            line:SetPoint("TOPLEFT", rf, "TOPLEFT")
            line:SetPoint("TOPRIGHT", rf, "TOPRIGHT")
            Theme:PixelLine(line, true)
            QL.Face(rf.Label, "section")
        end
        ink(rf.Label, C.dimmer)  -- a section head: ash, like "Description" above it
    end
    if type(d.IsShown) ~= "function" or d:IsShown() then QL.Info() end
end

-- The separate window (ButtonFrameTemplate with QuestFramePanelTemplate) -----------------------
local MATERIAL = { "Bg", "MaterialTopLeft", "MaterialTopRight", "MaterialBotLeft", "MaterialBotRight", "SealMaterialBG" }

function QL.PaintPopup()
    local win = rawget(_G, "QuestLogPopupDetailFrame")
    if not free(win) then return end
    CS.Window(win, "QuestLogPopupDetailFrame")
    if PS.Once(win) then
        -- The book in the corner and the loose art go; the page material stays Blizzard's.
        local keep = {}
        for _, k in ipairs(MATERIAL) do if isWidget(win[k]) then keep[win[k]] = true end end
        CS.Strip(win, keep)
        local map = win.ShowMapButton
        if free(map) then
            Skin.Hide(map.Texture)
            Parts.Wash(map.Highlight, 0)
        end
    end
    -- Without the dark quest text the window's "Bg" (parchment) stays under Blizzard's dark inks.
    if not dark() and isWidget(win.Bg) then win.Bg:SetAlpha(1) end
    if Skin.HideQuestBackgrounds then Skin.HideQuestBackgrounds(win) end
    if free(win.ShowMapButton) then Parts.Ink(win.ShowMapButton.Text, "label", C.inkSoft) end
    CS.Button(win.AbandonButton)
    CS.Button(win.TrackButton)
    CS.Button(win.ShareButton)
    if isWidget(win.ScrollFrame) and free(win.ScrollFrame.ScrollBar) then Parts.ScrollBar(win.ScrollFrame.ScrollBar) end
    QL.Info()
    Parts.PaintInks()
end

local QUEST = { "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED" }

QL.popup = PS.Watcher("QuestLogPopupDetailFrame", function() QL.PaintPopup() end, QUEST)

Skin:Register("QuestLogPopupDetailFrame", "Blizzard_UIPanels_Game", function()
    local win = rawget(_G, "QuestLogPopupDetailFrame")
    if not isWidget(win) then return end
    QL.PaintPopup()
    QL.popup.Attach(win)
end)

-- With the world map skin its pass paints the log; else the log's own signals while shown.
QL.watch = PS.Watcher("QuestLog", function()
    QL.Paint()
    Parts.PaintInks()
end, QUEST)

Skin:Register("QuestLog", "Blizzard_WorldMap", function()
    local q = rawget(_G, "QuestMapFrame")
    if not isWidget(q) then return end
    QL.on = true
    if WM.IsOn() then
        if WM.open then WM.Paint() end
        return
    end
    QL.Paint()
    Parts.PaintInks()
    QL.watch.Attach(q)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("QuestLog.SetDisplayMode", QL.watch.Later, QL)
    end
end)
