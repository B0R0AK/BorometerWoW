local _, ns = ...

-- The quest log (QuestMapFrame beside the world map; WoW Forever has no other quest log), in the
-- language of BoroUI's quest tracker: section heads in ash with a hairline, titles in the semibold
-- text face with a wash under the pointer, quiet objectives with their count in gold.
-- This file: the list. Skins/QuestLogDetails.lua: the quest's page, the popup window, the skin
-- "QuestLog" and its signals. With the world map skin the log is painted from that skin's pass
-- (Skins/WorldMap.lua), without it from its own watcher - under the same hard limit either way:
-- nothing is written into Blizzard's tables, no hook, no script. The rows come from frame pools
-- whose parent (Contents) is a layout frame: it gets no child and no region; every paint walks
-- its children and gives each row BoroUI's look through widget calls only.
--
-- What stays Blizzard's on purpose: the colour of a quest title (difficulty; the client's own
-- OnEnter/OnLeave set it again on every hover, which no paint could follow without a script), the
-- colour of an objective (it lights up with its quest), the text of the heads (no capitals: that
-- would change the text of Blizzard's button), quest icons and the POI buttons.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local WM = ns.WorldMapSkin
local free = WM.Free

local QL = {}
ns.QuestLogSkin = QL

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
QL.Face, QL.Dark = face, dark

local function code(c) return ("|cff%02x%02x%02x"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5) end
local GOLD = code(C.gold)

-- "4/12 Wolves slain" or "Wolves slain: 4/12": the count reads gold (a number, Glut rule), the rest
-- keeps the colour Blizzard gives the line. Colour codes add no width, so the height Blizzard
-- measured stays right. A text that carries codes already (money, a link, ours) is left alone.
function QL.Gild(text)
    if not ns.IsPlain(text) or type(text) ~= "string" or text:find("|", 1, true) then return end
    local s, e = text:find("^%d+%s*/%s*%d+")
    if not s then s, e = text:find("%d+%s*/%s*%d+$") end
    if not s then return end
    return text:sub(1, s - 1) .. GOLD .. text:sub(s, e) .. "|r" .. text:sub(e + 1)
end

function QL.GildText(fs)
    if not isWidget(fs) or type(fs.GetText) ~= "function" then return end
    local new = QL.Gild(fs:GetText())
    if new then fs:SetText(new) end
end

-- A quest row (QuestLogTitleTemplate). Its glow (Blizzard's own OnEnter shows it under the
-- pointer, and for a quest called out from the map) becomes BoroUI's wash; no region is added.
-- Track box: the square in smoke, the tick in gold (the choice).
local function title(f)
    if Skin.Once(f) then
        Parts.Wash(f.HighlightTexture, 2)
        local box = f.Checkbox
        if type(box.GetRegions) == "function" then
            for _, r in ipairs({ box:GetRegions() }) do
                if isWidget(r) and r ~= box.CheckMark then Skin.Tint(r, C.dim, true) end
            end
        end
        Skin.Tint(box.CheckMark, C.gold, true)
    end
    face(f.Text, "labelBold")
    face(f.TagText, "label")
end

local function objective(f)
    if Skin.Once(f) and type(f.Dash.SetTextColor) == "function" then
        f.Dash:SetTextColor(C.dimmer[1], C.dimmer[2], C.dimmer[3], 1)
    end
    face(f.Dash, "label")
    face(f.Text, "label")
    QL.GildText(f.Text)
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
        title(f)
    elseif isWidget(f.Dash) and isWidget(f.Text) then            -- QuestLogObjectiveTemplate
        objective(f)
    elseif isWidget(f.CollapseButton) then                       -- section head
        head(f)
    elseif isWidget(f.Progress) and isWidget(f.Text) then        -- campaign and story heads
        face(f.Text, "labelBold")
        face(f.Progress, "hint")
    end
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

-- Without the world map skin nothing lies under the list once its art is gone: BoroUI's own
-- plate under the quest log, at its level.
local plates = setmetatable({}, { __mode = "k" })
local function ground(q)
    if WM.IsOn() then return end
    local f = plates[q]
    if not f then
        f = CreateFrame("Frame", nil, q)
        f:SetAllPoints(q)
        Theme:Plate(f, { radius = R.nest, grad = Theme.grad.lift1, ring = C.hairStrong })
        plates[q] = f
    end
    local l = type(q.GetFrameLevel) == "function" and q:GetFrameLevel()
    f:SetFrameLevel(type(l) == "number" and l or 1)
end
function QL.Ground(q) return plates[q] end  -- tests

function QL.Paint()
    local map = rawget(_G, "WorldMapFrame")
    local q = rawget(_G, "QuestMapFrame") or (isWidget(map) and map.QuestLog)
    if not free(q) then return end
    if Skin.Once(q) then Skin.Hide(q.VerticalSeparator) end
    ground(q)
    tab(q.QuestsTab)
    tab(q.EventsTab)
    tab(q.MapLegendTab)
    local qf = q.QuestsFrame
    list(isWidget(qf) and qf.ScrollFrame or rawget(_G, "QuestScrollFrame"))
    count()
    local d = q.DetailsFrame or (isWidget(qf) and qf.DetailsFrame)
    if QL.Details then QL.Details(d) end
    -- Quest backgrounds (QuestBG-*, QuestDetailsBackgrounds-*) go with the dark quest text;
    -- Blizzard sets them on show, the walk hides new ones (alpha only, Skins/Look.lua).
    if Skin.HideQuestBackgrounds then
        Skin.HideQuestBackgrounds(q)
        Skin.HideQuestBackgrounds(d)
    end
end
function QL.IsOn() return QL.on == true end

-- The world map skin's pass (its signals: map shown, map set, display mode, quest events, mouse).
function WM.QuestLog()
    if QL.on then QL.Paint() end
end
