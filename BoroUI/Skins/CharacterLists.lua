local _, ns = ...

-- The five list tabs of Forever's character window: reputation, skills, PvP, currencies and
-- statistics (Camelot/ReputationFrame.xml, SkillsFrame.xml, PVPRankFrame.xml,
-- Blizzard_TokenUI/Camelot, Blizzard_Statistics/Camelot). They share one build: a ScrollBox of
-- headers (StateIcon, Name), entries (Content: Name, a bar or a value, BackgroundHighlight) and
-- sub headers (ToggleCollapseButton), and a side pane (CharacterFrameSidePaneTemplate) with the
-- details of the chosen row. One language for all of them, the quest tracker's: heads in ash
-- with a hairline, rows without a line under each, a gold shimmer under the pointer, numbers
-- bright on the right. Folding stays Blizzard's (its buttons and scripts are not touched).
-- Hard limit as in Skins/Character.lua. Rows come from Blizzard's pools: they are painted with
-- every paint pass and from the ScrollBox's own callback when one is filled while scrolling.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local once, isTexture, free = CS.Once, CS.IsTexture, CS.Free

local boxes = setmetatable({}, { __mode = "k" })   -- ScrollBox -> its row function (guarded)
local bars = setmetatable({}, { __mode = "k" })    -- progress bar -> BoroUI's track
local fits = setmetatable({}, { __mode = "k" })    -- ScrollBox -> "wide" | "left" (statistics)
local TRACE, FOOT = 2, 3                           -- height of a bar's trace and its way up from the foot

-- Rows of a ScrollBox: those that exist now, and every one Blizzard fills later.
function CS.Rows(box, fn)
    if not isWidget(box) or type(box.ForEachFrame) ~= "function" then return end
    local each = boxes[box]
    if not each then
        each = function(row) ns.Debug.Guard("Skin:CharacterRows", fn, row) end
        boxes[box] = each
        if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
            ScrollUtil.AddInitializedFrameCallback(box, function(_, row) each(row) end, CS, false)
        end
    end
    -- A ScrollBox without a view fails in ForEachFrame (tested 30.11.2026).
    if type(box.GetView) == "function" and box:GetView() then box:ForEachFrame(each) end
end

-- BoroUI's type on a text whose colour Blizzard chose (standing, quality, "lost" red): the colour
-- stays; only Blizzard's two label inks (gold and plain white) become text ink.
local function face(fs, role)
    if not isWidget(fs) or type(fs.SetFont) ~= "function" then return end
    local r, g, b = fs:GetTextColor()
    Theme:SetRole(fs, role, C.text)
    if not (ns.IsPlain(r) and ns.IsPlain(g) and ns.IsPlain(b)) then return end
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return end
    local gold = r > 0.95 and g > 0.74 and g < 0.9 and b < 0.15
    local white = r > 0.98 and g > 0.98 and b > 0.98
    if not gold and not white then fs:SetTextColor(r, g, b) end
end
CS.Face = face

local function hairline(row, y)
    local t = row:CreateTexture(nil, "BORDER")
    t:SetTexture(Theme.bar)
    local c = C.hairStrong
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    t:SetPoint("LEFT", row, "LEFT", 8, y)
    t:SetPoint("RIGHT", row, "RIGHT", -8, y)
    Theme:PixelLine(t, true)
    return t
end
CS.RowLine = hairline

-- A progress bar (ColoredProgressBarTemplate: FillArea, Fill, Mask, Text) as a fine trace: the
-- frame art goes, a hairline track and Blizzard's fill 2 px high stay, the standing or the
-- count reads right above it. Blizzard keeps setting width, colour and text.
function CS.Bar(bar)
    if not isWidget(bar) or not isWidget(bar.FillArea) or not isTexture(bar.Fill) then return end
    local fill, area = bar.Fill, bar.FillArea
    if not bars[bar] then
        for _, r in ipairs({ bar:GetRegions() }) do
            if isTexture(r) and r ~= fill and not r:IsObjectType("MaskTexture") then r:SetAlpha(0) end
        end
        local track = bar:CreateTexture(nil, "BACKGROUND")
        track:SetTexture(Theme.bar)
        local c = C.hairStrong
        track:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
        track:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 0, FOOT)
        track:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", 0, FOOT)
        track:SetHeight(TRACE)
        -- The mask is cut for the 15 px bar; the trace lies outside of it.
        if isWidget(bar.Mask) and type(fill.RemoveMaskTexture) == "function" then fill:RemoveMaskTexture(bar.Mask) end
        fill:ClearAllPoints()
        fill:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 0, FOOT)
        if isWidget(bar.Text) and type(bar.Text.SetJustifyH) == "function" then bar.Text:SetJustifyH("RIGHT") end
        bars[bar] = track
    end
    fill:SetHeight(TRACE)  -- SetAtlas with the atlas size (a colour change) makes it 15 px again
    Skin.Font(bar.Text, "label", C.inkSoft)
end
function CS.BarTrack(bar) return bars[bar] end  -- tests

-- A head (ReputationHeaderTemplate and its four siblings): the bar art goes, the name stands in
-- ash over a hairline, the fold mark in smoke; the pointer shows as a wash.
local function header(row)
    if once(row) then
        for _, r in ipairs({ row:GetRegions() }) do
            if isTexture(r) and r ~= row.StateIcon then
                if r:GetDrawLayer() == "HIGHLIGHT" then Parts.Wash(r, 2) else r:SetAlpha(0) end
            end
        end
        Skin.Tint(row.StateIcon, C.dim, true)
        hairline(row, -11)
    end
    Skin.Font(row.Name, "labelBold", C.dimmer)
end

local function entry(row)
    local content = row.Content
    if once(row) then
        local hl = isWidget(content) and content.BackgroundHighlight
        if isWidget(hl) and type(hl.TextureRegions) == "table" then
            -- Blizzard fades this frame in under the pointer; its three pieces become one wash.
            local w = C.pickWash
            for _, t in ipairs(hl.TextureRegions) do
                if isTexture(t) then
                    t:SetTexture(Theme.bar)
                    t:SetVertexColor(w[1], w[2], w[3], 1)
                    t:SetAlpha(w[4] or 0.18)
                end
            end
        end
        local toggle = row.ToggleCollapseButton
        if isWidget(toggle) then
            for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
                local t = type(toggle[get]) == "function" and toggle[get](toggle)
                if isTexture(t) then Skin.Tint(t, C.dim, true) end
            end
        end
        if isWidget(content) then
            if isTexture(content.CurrencyIcon) then content.CurrencyIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
            Skin.Tint(content.WatchedCurrencyCheck, C.gold, true)
        end
    end
    face(row.Text, "labelBold")  -- currency sub header
    if not isWidget(content) then return end
    face(content.Name, "label")
    Skin.Font(content.Value, "labelBold", C.inkHi)
    Skin.Font(content.Count, "labelBold", C.inkHi)
    CS.Bar(content.ReputationBar)
    CS.Bar(content.SkillsBar)
end

local function listRow(row)
    if not isWidget(row) then return end
    if isWidget(row.StateIcon) then header(row) else entry(row) end
end
CS.ListRow = listRow

local function check(cb)
    if not free(cb) or type(cb.GetCheckedTexture) ~= "function" then return end
    Skin.CheckButton(cb)  -- alpha, tints and a box of BoroUI under the button; no hook
    Skin.Font(cb.Label, "label", C.text)
end

-- The pane beside a list (CharacterFrameSidePaneTemplate). Its Content is a layout frame: the
-- rows in it are only painted, nothing is added.
local CHECKS = { "AtWarCheckbox", "MakeInactiveCheckbox", "WatchFactionCheckbox", "InactiveCheckbox", "BackpackCheckbox" }
local paneRows = {}  -- reused (Parts.ChildrenInto); nothing in the loop asks for children of a pane
local function sidePane(p)
    if not isWidget(p) then return end
    Skin.Font(p.Title, "section", C.text)
    Skin.Font(p.Subtitle, "label", C.inkSoft)
    Skin.Font(p.EmptyText, "label", C.dim)
    if isTexture(p.Divider) and once(p.Divider) then
        Skin.Tint(p.Divider, C.dim, true)
        p.Divider:SetAlpha(0.35)
    end
    Parts.ScrollBar(p.DescriptionScrollBar)
    for _, row in ipairs(Parts.ChildrenInto(paneRows, p.Content)) do
        if isWidget(row.Background) then
            Skin.Hide(row.Background)
            Skin.Font(row.Label, "labelBold", C.dimmer)   -- a category inside the pane
        else
            face(row.Label, "label")
            face(row.Value, "labelBold")
        end
        Skin.Hide(row.IconSlot)
        if isTexture(row.Icon) and once(row.Icon) then row.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    end
    for _, key in ipairs(CHECKS) do check(p[key]) end
    CS.Button(p.ViewRenownButton)
    CS.Bar(p.StandingBar)
    CS.Bar(p.RankBar)
end
CS.SidePane = sidePane

-- The PvP tab (PVPRankFrame) and the inspect window's twin: fields in BoroUI's type, the rank in
-- Anton, the band behind it gone. The ring of the rank progress is content and stays.
local PVP_FIELDS = { "HonorableKillsField", "LifetimeHKsField", "TodayHKsField" }
function CS.PvP(f)
    if not isWidget(f) then return end
    Skin.Font(f.SeasonTimerField, "hint", C.dim)
    local m = f.MainInfoFrame
    if isWidget(m) then
        Skin.Font(m.CurrentSeasonField, "labelBold", C.dimmer)
        Skin.Font(m.CurrentRankField, "section", C.text)
        Skin.Font(m.CurrentRankProgressField, "labelBold", C.inkHi)
        for _, key in ipairs(PVP_FIELDS) do
            Skin.Font(m[key], "label", C.inkSoft)
        end
        Skin.Hide(m.Line)
    end
    sidePane(f.DetailFrame)
end

-- { global name, key of the side pane }
local LISTS = {
    { "ReputationFrame", "ReputationDetailFrame" },
    { "SkillsFrame", "SkillDetailFrame" },
    { "TokenFrame", "DetailFrame" },
    { "StatisticsFrame", nil },
}
local KNOWN = { "ScrollBox", "ScrollBar", "filterDropdown", "LoadingSpinner", "ReputationDetailFrame",
    "SkillDetailFrame", "DetailFrame" }

-- Statistics has no side pane: while the right half is open the list reaches over it (wish
-- 01.12.2026: "den Platz ausnutzen"). Anchors only; set again when the half opens or closes.
local function fitStatistics(win, box)
    local left, right = win.LeftPaneHost, win.RightPaneHost
    if not isWidget(left) or type(box.ClearAllPoints) ~= "function" then return end
    local wide = isWidget(right) and right:IsShown() and "wide" or "left"
    if fits[box] == wide then return end
    fits[box] = wide
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -40)
    box:SetPoint("BOTTOMRIGHT", wide == "wide" and right or left, "BOTTOMRIGHT", -25, 15)
end

local function list(win, name, paneKey)
    local f = rawget(_G, name)
    if not isWidget(f) then return false end
    -- The statistics tab has a skin switch of its own (Skins/Statistics.lua).
    if name == "StatisticsFrame" and not CS.statistics then return false end
    if once(f) then
        -- The two rules above and below the list: childless art frames without a key.
        local known = {}
        for _, key in ipairs(KNOWN) do if isWidget(f[key]) then known[f[key]] = true end end
        for _, child in ipairs(Parts.Children(f)) do
            if not known[child] and type(child.GetNumChildren) == "function" and child:GetNumChildren() == 0 then
                CS.Strip(child)
            end
        end
    end
    Parts.ScrollBar(f.ScrollBar)
    if isWidget(f.filterDropdown) and free(f.filterDropdown) then Parts.Dropdown(f.filterDropdown) end
    CS.Rows(f.ScrollBox, listRow)
    if paneKey then
        sidePane(f[paneKey])
        CS.Probe(f[paneKey], CS.Later)
    elseif isWidget(f.ScrollBox) then
        fitStatistics(win, f.ScrollBox)
    end
    return true
end

-- Which of the tabs exist on this client (Retail has none of them in this shape): tests and the
-- report of what was painted.
CS.listsPainted = {}
CS.painters[#CS.painters + 1] = function(win)
    for _, e in ipairs(LISTS) do CS.listsPainted[e[1]] = list(win, e[1], e[2]) end
    local pvp = rawget(_G, "PVPRankFrame")
    CS.listsPainted.PVPRankFrame = isWidget(pvp)
    CS.PvP(pvp)
end
