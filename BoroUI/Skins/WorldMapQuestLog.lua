local _, ns = ...

-- The quest log beside the world map (QuestMapFrame), in the language of BoroUI's quest tracker:
-- section heads in ash with a hairline, titles in the semibold text face, quiet objectives.
-- Painted from the world map skin's pass (Skins/WorldMap.lua) under the same hard limit: nothing
-- is written into Blizzard's tables, no hook, no script. The rows come from frame pools whose
-- parent (Contents) is a layout frame: it gets no child and no region; every paint walks its
-- children and gives each row BoroUI's type through widget calls only.
--
-- What stays Blizzard's on purpose: the colour of a quest title (difficulty; the client's own
-- OnEnter/OnLeave set it again on every hover, which no paint could follow without a script), the
-- text of the heads (no capitals: that would change the text of Blizzard's button), the track
-- box, quest icons and the POI buttons.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local WM = ns.WorldMapSkin
local free = WM.Free

local typed = setmetatable({}, { __mode = "k" })  -- font string -> role it carries

-- BoroUI's face and size on a text whose colour stays Blizzard's.
local function face(fs, role)
    if not isWidget(fs) or type(fs.SetFont) ~= "function" or typed[fs] == role then return end
    typed[fs] = role
    local r = Theme.roles[role] or Theme.roles.label
    fs:SetFont(r[1], r[2], Theme:Flags(r[4]))
    Theme:ApplyShadow(fs, Theme.outlineShadow or 1, 0.9)
end

local function dark()
    local o = ns.Config:Get("skinLook")
    return o and o.questDark and true or false
end

-- A section head (QuestLogHeaderTemplate: ListHeaderVisualTemplate). Its bar goes, the name
-- reads in ash (bright under the pointer: the button's own font objects) over a hairline.
local function head(b)
    if type(b.SetNormalFontObject) ~= "function" then return end
    if Skin.Once(b) then
        Skin.Hide(b:GetNormalTexture())
        Parts.Wash(b:GetHighlightTexture(), 1)
        Theme:Hairline(b, b, "bottom", C.hair)
        local cb = b.CollapseButton
        if isWidget(cb) then
            Skin.Tint(cb.Icon, C.dim, true)
            if type(cb.GetHighlightTexture) == "function" then Skin.Tint(cb:GetHighlightTexture(), C.lite, true) end
        end
    end
    Skin.ButtonFonts(b, "labelBold", "dimmer", "text", "dim")
end

-- One child of the quest list. Rows are told apart by the keys of their templates.
local function row(f)
    if not free(f) then return end
    if isWidget(f.Checkbox) and isWidget(f.Text) then            -- QuestLogTitleTemplate
        face(f.Text, "labelBold")
        face(f.TagText, "label")
    elseif isWidget(f.Dash) and isWidget(f.Text) then            -- QuestLogObjectiveTemplate
        face(f.Dash, "label")
        face(f.Text, "label")
    elseif isWidget(f.CollapseButton) then                       -- section head
        head(f)
    elseif isWidget(f.Progress) and isWidget(f.Text) then        -- campaign and story heads
        face(f.Text, "labelBold")
        face(f.Progress, "hint")
    end
end

local function panelButton(b)
    if free(b) then Parts.Button(b) end
end

-- Side tabs (Retail: quests, events, legend; hidden in Forever). The chosen one is read from
-- Blizzard's own selected texture on every paint: gold tint and a gold mark, like the rail.
local tabs = setmetatable({}, { __mode = "k" })
local function tab(t)
    if not free(t) then return end
    local o = tabs[t]
    if not o then
        Skin.Hide(t.Background)
        Skin.Hide(t.SelectedTexture)
        Theme:Plate(t, { radius = R.popover, fill = C.comb, ring = C.hair })
        o = { on = Theme:Plate(t, { radius = R.popover, fill = C.tint, ring = false, base = 1 }) }
        o.mark = t:CreateTexture(nil, "OVERLAY")
        o.mark:SetTexture(Theme.bar)
        o.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        o.mark:SetSize(3, 16)
        o.mark:SetPoint("LEFT", t, "LEFT", -1, 0)
        tabs[t] = o
    end
    local chosen = isWidget(t.SelectedTexture) and t.SelectedTexture:IsShown() and true or false
    o.on:SetShown(chosen)
    o.mark:SetShown(chosen)
end

local function list(sf)
    if not free(sf) then return end
    if Skin.Once(sf) then
        Skin.Hide(sf.Background)
        Skin.Hide(sf.Edge)
        local bf = sf.BorderFrame
        if isWidget(bf) then for _, k in ipairs({ "Border", "TopDetail", "Shadow" }) do Skin.Hide(bf[k]) end end
        if free(sf.SearchBox) then
            Skin.Tint(sf.SearchBox.searchIcon, C.dim, true)
        end
        local gear = sf.SettingsDropdown
        if isWidget(gear) then Skin.Tint(gear.Icon, C.dim, true) end
        local contents = sf.Contents
        if isWidget(contents) then
            local sep, story = contents.Separator, contents.StoryHeader
            if isWidget(sep) and isWidget(sep.Divider) then
                Skin.Tint(sep.Divider, C.dim, true)
                sep.Divider:SetAlpha(0.4)
            end
            if isWidget(story) then
                Skin.Hide(story.Background)
                Skin.Hide(story.Divider)
            end
        end
    end
    if free(sf.SearchBox) then Parts.EditBox(sf.SearchBox) end
    if free(sf.ScrollBar) then Parts.ScrollBar(sf.ScrollBar) end
    Parts.Ink(sf.EmptyText, "body", C.dim)
    Parts.Ink(sf.NoSearchResultsText, "body", C.dim)
    local contents = sf.Contents
    if isWidget(contents) then
        if isWidget(contents.StoryHeader) then row(contents.StoryHeader) end
        for _, child in ipairs(Parts.Children(contents)) do row(child) end
    end
end

-- The quest count of Forever ("12/25" under the list): a well like the search box.
local function count()
    local box, fs = rawget(_G, "QuestLogCount"), rawget(_G, "QuestLogQuestCount")
    if free(box) and Skin.Once(box) then
        for _, k in ipairs({ "Left", "Middle", "Right" }) do Skin.Hide(box[k]) end
        Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, keepRing = true })
    end
    if isWidget(fs) then face(fs, "label") end
end

local function details(d)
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
    if isWidget(rf) and dark() and Skin.Once(rf) then
        for _, k in ipairs({ "Top", "Bottom", "Background" }) do Skin.Hide(rf[k]) end
        Theme:Plate(rf, { fill = C.well, ring = false })
        local line = rf:CreateTexture(nil, "BORDER")
        line:SetTexture(Theme.bar)
        line:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4])
        line:SetPoint("TOPLEFT", rf, "TOPLEFT")
        line:SetPoint("TOPRIGHT", rf, "TOPRIGHT")
        Theme:PixelLine(line, true)
        face(rf.Label, "section")
    end
end

function WM.QuestLog(map)
    local q = rawget(_G, "QuestMapFrame") or map.QuestLog
    if not free(q) then return end
    if Skin.Once(q) then Skin.Hide(q.VerticalSeparator) end
    tab(q.QuestsTab)
    tab(q.EventsTab)
    tab(q.MapLegendTab)
    local qf = q.QuestsFrame
    list(isWidget(qf) and qf.ScrollFrame or rawget(_G, "QuestScrollFrame"))
    count()
    details(q.DetailsFrame or (isWidget(qf) and qf.DetailsFrame))
    -- Quest backgrounds (QuestBG-*, QuestDetailsBackgrounds-*) go with the dark quest text;
    -- Blizzard sets them on show, the walk hides new ones (alpha only, Skins/Look.lua).
    if Skin.HideQuestBackgrounds then
        Skin.HideQuestBackgrounds(q)
        Skin.HideQuestBackgrounds(q.DetailsFrame or (isWidget(qf) and qf.DetailsFrame))
    end
end
