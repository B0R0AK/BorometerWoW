local _, ns = ...

-- Guild & Communities in detail (wish 30.11.2026, screenshots: green list, spellbook side tabs,
-- the member detail with gold dialog border and red close button). CommunitiesFrame itself goes
-- through Skin.Window (Skins/Windows.lua); this reaches the parts read from Forever's
-- Blizzard_Communities: the community list (bluemenu art, filigree, entries), the round portrait
-- over the corner, the side tabs (RightSideTabTemplate), size button, dropdowns, chat edit box,
-- the inset frames of chat, member list and finder, and the member detail card
-- (CommunitiesGuildMemberDetailFrameTemplate: DialogBorderDarkTemplate, TooltipBackdrop notes).
-- Guild emblems and the gold ring of community icons stay: they tell which community.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget

local function isTexture(r)
    return isWidget(r) and type(r.IsObjectType) == "function" and r:IsObjectType("Texture")
end

local function wash(tex, color)
    if not isWidget(tex) or type(tex.SetTexture) ~= "function" then return end
    tex:SetTexture(Theme.bar)
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetVertexColor(color[1], color[2], color[3], 1)
    tex:SetAlpha(color[4] or 0.18)
    tex:SetBlendMode("BLEND")
end

-- RightSideTabTemplate: an unnamed spellbook tab frame (BORDER layer), the icon, hover and
-- checked art as ADD textures. Same rail as Skin.SideTab: plate, gold tint and mark when chosen.
local function rightTab(tab)
    if not isWidget(tab) or not Skin.Once(tab) then return end
    for i = 1, tab:GetNumRegions() do
        local r = select(i, tab:GetRegions())
        if isTexture(r) and r ~= tab.Icon and r ~= tab.IconOverlay and r:GetDrawLayer() == "BORDER" then
            r:SetAlpha(0)
        end
    end
    Theme:Plate(tab, { radius = R.popover, fill = C.comb, ring = C.hair, inset = -2 })
    wash(tab:GetHighlightTexture(), C.pickWash)
    wash(tab:GetCheckedTexture(), C.tint)
    local mark = tab:CreateTexture(nil, "OVERLAY")
    mark:SetTexture(Theme.bar)
    mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    mark:SetSize(3, 16)
    mark:SetPoint("RIGHT", tab, "RIGHT", 3, 0)
    local function paint() mark:SetShown(tab:GetChecked() and true or false) end
    hooksecurefunc(tab, "SetChecked", paint)
    paint()
    if isTexture(tab.Icon) then tab.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
end

local filled = setmetatable({}, { __mode = "k" })

local TABS = { "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab" }
local FINDER_TABS = { "ClubFinderSearchTab", "ClubFinderPendingTab" }

local function list(l)
    if not isWidget(l) or not Skin.Once(l) then return end
    for _, k in ipairs({ "Bg", "TopFiligree", "BottomFiligree" }) do Skin.Hide(l[k]) end
    if isWidget(l.FilligreeOverlay) then l.FilligreeOverlay:SetAlpha(0) end
    if isWidget(l.InsetFrame) then Skin.Inset(l.InsetFrame) end
    Theme:Plate(l, { fill = C.well, ring = C.hair })
    if isWidget(l.ScrollBar) then Skin.ScrollBar(l.ScrollBar) end
    -- Entries: the painted bluemenu background off; selection and hover as the Borometer washes
    -- (Skins/Lists.lua knows "Selection" as the selected row).
    if Skin.ScrollBoxRows then Skin.ScrollBoxRows(l.ScrollBox) end
end

local function note(bg)
    if not isWidget(bg) or not Skin.Once(bg) then return end
    if isWidget(bg.NineSlice) then bg.NineSlice:SetAlpha(0) end
    if type(bg.SetBackdropColor) == "function" then bg:SetBackdropColor(0, 0, 0, 0) end
    if type(bg.SetBackdropBorderColor) == "function" then bg:SetBackdropBorderColor(0, 0, 0, 0) end
    Skin.Field(bg)
end

local function detail(d)
    if not isWidget(d) or not Skin.Once(d) then return end
    if isWidget(d.Border) then d.Border:SetAlpha(0) end
    Theme:Plate(d, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    Skin.CloseButton(d.CloseButton)
    Skin.Button(d.RemoveButton)
    Skin.Button(d.GroupInviteButton)
    if isWidget(d.RankDropdown) then Skin.Dropdown(d.RankDropdown) end
    note(d.NoteBackground)
    note(d.OfficerNoteBackground)
    Skin.Font(d.Name, "section", C.text)
    for _, k in ipairs({ "ZoneLabel", "RankLabel", "OnlineLabel", "NoteLabel", "OfficerNoteLabel" }) do
        Skin.Font(d[k], "label", C.dim)
    end
end

Skin:Register("CommunitiesDetails", "Blizzard_Communities", function()
    local f = CommunitiesFrame
    if not isWidget(f) then return end
    -- The round portrait sits over the plate's corner (Borometer windows carry no portrait).
    if isWidget(f.PortraitOverlay) then f.PortraitOverlay:SetAlpha(0) end
    list(f.CommunitiesList)
    for _, k in ipairs(TABS) do rightTab(f[k]) end
    for _, key in ipairs({ "GuildFinderFrame", "CommunityFinderFrame" }) do
        local finder = f[key]
        if isWidget(finder) then
            for _, k in ipairs(FINDER_TABS) do rightTab(finder[k]) end
            if isWidget(finder.InsetFrame) then Skin.Inset(finder.InsetFrame) end
        end
    end
    local maxmin = f.MaximizeMinimizeFrame
    if isWidget(maxmin) then
        Skin.SizeButton(maxmin.MaximizeButton, "max")
        Skin.SizeButton(maxmin.MinimizeButton, "min")
    end
    if isWidget(f.StreamDropdown) then Skin.Dropdown(f.StreamDropdown) end
    if isWidget(f.CommunitiesListDropdown) then Skin.Dropdown(f.CommunitiesListDropdown) end
    if isWidget(f.ChatEditBox) then Skin.EditBox(f.ChatEditBox) end
    Skin.Button(f.InviteButton)
    Skin.Button(f.GuildLogButton)
    -- The insets of chat and member list are frames over their content (MemberList.InsetFrame:
    -- useParentLevel false): a fill on the inset covered the members (tested 01.12.2026, the
    -- column stayed empty). The fill goes onto the part itself, under all its children; the
    -- inset keeps only the hairline.
    for _, key in ipairs({ "Chat", "MemberList" }) do
        local part = f[key]
        if isWidget(part) then
            local inset = part.InsetFrame
            if isWidget(inset) then
                Skin.Inset(inset)
                local p = Skin.insetPlates[inset]
                if p then p:SetFill(C.comb, 0) end
                if not filled[part] then
                    filled[part] = true
                    Theme:Plate(part, { anchor = inset, fill = C.comb, ring = false })
                end
            end
            if isWidget(part.ScrollBar) then Skin.ScrollBar(part.ScrollBar) end
            Skin.Hide(part.Background)
            if isWidget(part.ColumnDisplay) then
                for _, k in ipairs({ "InsetBorderTopLeft", "InsetBorderTopRight", "InsetBorderBottomLeft",
                    "InsetBorderTop", "InsetBorderLeft" }) do Skin.Hide(part.ColumnDisplay[k]) end
            end
        end
    end
    detail(f.GuildMemberDetailFrame)
end)
