local _, ns = ...

-- The quest's page of the quest log (QuestMapFrame.DetailsFrame), the quest text block Blizzard
-- hangs into it (QuestInfoFrame with its global texts, MapQuestInfoRewardsFrame), the separate
-- window with the same block (QuestLogPopupDetailFrame), and the skin "QuestLog" with its signals.
-- The list is Skins/WorldMapQuestLog.lua.
--
-- Rules as for the world map (Skins/WorldMap.lua): no field, no hook, no script on Blizzard's
-- frames; widget calls for the look only. The quest text block is shared with the quest dialog
-- (QuestFrame): Blizzard colours its texts again on every display (QuestInfo_Display), so the inks
-- set here hold only for the page that is painted; reward boxes keep their look in the dialog too.
-- Inks are set only with the dark quest text (page "Fenster und Skins"): on Blizzard's parchment
-- its own dark inks stay.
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
    if isWidget(fs) and type(fs.SetTextColor) == "function" then fs:SetTextColor(c[1], c[2], c[3], 1) end
end

-- One reward (Small-/LargeItemButtonTemplate: Icon, NameFrame, Name; also experience, money,
-- honour and title in the map's block): Blizzard's name plate goes, one quiet box for all of
-- them. The quality edge around the icon (IconBorder) is Blizzard's and stays. `number`: the
-- name is an amount and reads gold.
local function box(b, number)
    if not free(b) then return end
    if isWidget(b.NameFrame) and isWidget(b.Icon) then
        if PS.Once(b) then
            Skin.Hide(b.NameFrame)
            Theme:Plate(b, { radius = R.control, fill = C.well, ring = C.hair })
        end
        if number then ink(b.Name, C.gold) end
    elseif isWidget(b.ValueText) then
        ink(b.ValueText, C.gold)  -- the large block's experience line: "Experience:" and the amount
    end
end

local AMOUNTS = { "XPFrame", "MoneyFrame", "HonorFrame" }
local OTHERS = { "SkillPointFrame", "ArtifactXPFrame", "WarModeBonusFrame", "TitleFrame" }
local function rewards(rf)
    if not isWidget(rf) then return end
    for _, b in ipairs(type(rf.RewardButtons) == "table" and rf.RewardButtons or {}) do box(b) end
    for _, k in ipairs(AMOUNTS) do box(rf[k], true) end
    for _, k in ipairs(OTHERS) do box(rf[k]) end
    if dark() then ink(rf.Header, C.dimmer) end
end

-- An objective of the page: "(Complete)" becomes a check before the dimmed line (shorter, so it
-- never wraps where Blizzard measured one line), an open one gets its count in gold. The check
-- only in BoroUI's face (the quest font setting), which has the glyph.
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
    else
        QL.GildText(fs)
    end
end

local HEADS = { "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader" }

-- The quest text block as it stands now (in the map's page or in the popup window).
function QL.Info()
    if dark() then
        ink(rawget(_G, "QuestInfoTitleHeader"), C.text)
        for _, name in ipairs(HEADS) do ink(rawget(_G, name), C.dimmer) end
        local of = rawget(_G, "QuestInfoObjectivesFrame")
        for _, fs in ipairs(isWidget(of) and type(of.Objectives) == "table" and of.Objectives or {}) do
            objective(fs)
        end
    end
    rewards(rawget(_G, "MapQuestInfoRewardsFrame"))
    rewards(rawget(_G, "QuestInfoRewardsFrame"))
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
    -- The reward strip is parchment art under dark text; it goes only with the dark quest text
    -- (page "Fenster und Skins"), like the quest backgrounds themselves.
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
        -- The book in the corner and the template's loose art go; the page material stays
        -- Blizzard's (its backgrounds go with the dark quest text, below).
        local keep = {}
        for _, k in ipairs(MATERIAL) do if isWidget(win[k]) then keep[win[k]] = true end end
        CS.Strip(win, keep)
        local map = win.ShowMapButton
        if free(map) then
            Skin.Hide(map.Texture)
            Parts.Wash(map.Highlight, 0)
        end
    end
    -- The card hides the window's "Bg", which is the parchment here: without the dark quest text
    -- it has to stay under Blizzard's dark inks.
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

-- The quest log itself. With the world map skin its pass paints the log (map shown, map set,
-- display mode, quest events, mouse); without it the log's own signals, only while it is shown.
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
