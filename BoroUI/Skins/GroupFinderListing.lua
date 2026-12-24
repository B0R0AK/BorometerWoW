local _, ns = ...
local L = ns.L

-- The page "list yourself" of Forever's group finder (LFGListingFrame): the roles on a plate, the kinds
-- of groups as a quiet list, then the activities with the note. Shell and rows: Skins/GroupFinder.lua.
-- No hook, no script and no field on Blizzard's frames. The note's edit box is left alone.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain  -- false for a "secret value" (data the game hides from addons in combat)
local Parts = ns.EditModeSkin.Parts
local CS, PS = ns.CharacterSkin, ns.PanelSkin
local GF = ns.GroupFinderSkin
local face = ns.FriendsSkin.Face

local built = setmetatable({}, { __mode = "k" })  -- page -> { roles, list }: BoroUI's plates on it

-- A role to tick: Blizzard's round picture becomes BoroUI's sign, the box under it BoroUI's check box.
local function roleButton(b, key, tone)
    if not isWidget(b) then return end
    if PS.Once(b) then
        Skin.Hide(b.Background)
        if isWidget(b.CheckButton) then Skin.CheckButton(b.CheckButton) end
    end
    GF.RoleSign(type(b.GetNormalTexture) == "function" and b:GetNormalTexture(), key, tone)
end

-- A kind of group (dungeons, raids, ...): the picture button becomes a quiet row. Blizzard opens the
-- activities on a click, so no row ever stays chosen here.
local function category(b)
    if not isWidget(b) or not PS.Once(b) then return end
    Skin.Hide(b.Icon)
    Skin.Hide(b.Cover)
    if type(b.GetPushedTexture) == "function" then Skin.Hide(b:GetPushedTexture()) end
    Parts.Wash(b.HighlightTexture, 3)
    Skin.Pill(b, nil, 3)
    Skin.ButtonFonts(b, "labelBold", "text", "lite", "dim")
end

-- One activity or a group of them (LFGListingActivityRowTemplate). Blizzard sets the font again with
-- every fill; its colour tells whether the activity fits the player's level, so the name keeps it.
function GF.ActivityRow(row)
    if not isWidget(row) or not isWidget(row.NameButton) then return end
    if PS.Once(row) and isWidget(row.CheckButton) then Skin.CheckButton(row.CheckButton) end
    local fold = row.ExpandOrCollapseButton
    if isWidget(fold) and type(fold.GetNormalTexture) == "function" then Skin.Tint(fold:GetNormalTexture(), C.dim, true) end
    face(row.NameButton.Name, Theme.body)
    GF.Quiet(row.Level, C.gold)
end

local function activities(view)
    if not isWidget(view) then return end
    if PS.Once(view) then
        CS.Strip(view)
        local note = view.Comment
        if isWidget(note) then
            CS.Strip(note)
            Theme:Plate(note, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = -2, keepRing = true })
        end
    end
    Parts.Dropdown(view.PlayStyleDropdown)
    Parts.Dropdown(view.VoiceChatDropdown)
    GF.Quiet(view.VoiceChatLabel, C.dim)
    local levels = view.LevelRangesCheckbox
    if isWidget(levels) then
        if isWidget(levels.Checkbox) then Skin.CheckButton(levels.Checkbox) end
        GF.Quiet(levels.Text, C.dim)
    end
    Parts.ScrollBar(view.ScrollBar)
    if isWidget(view.Comment) then Parts.ScrollBar(view.Comment.ScrollBar) end
    PS.Rows(view.ScrollBox, GF.ActivityRow, "LFGParentFrame")
end

local function listing(page, look)
    GF.Page(page, look)
    local o = built[page]
    if not o then
        o = {}
        CS.Strip(page.RolesSection)
        Skin.Hide(page.DividerFrame)
        if isWidget(page.RolesSection) then
            o.roles = GF.Plate(page, L("Rolle"))
            o.roles:SetPoint("TOPLEFT", page.RolesSection, "TOPLEFT", 6, -5)
            o.roles:SetPoint("BOTTOMRIGHT", page.RolesSection, "BOTTOMRIGHT", -6, 5)
        end
        if isWidget(page.CategoryView) then
            o.list = GF.Plate(page)
            o.list:SetAllPoints(page.CategoryView)
        end
        built[page] = o
    end
    -- Alone: three roles to tick.
    local solo = page.SoloRoleButtons
    if isWidget(solo) then
        roleButton(solo.Tank, "tank")
        roleButton(solo.Healer, "heal")
        roleButton(solo.DPS, "dps")
    end
    -- In a group: the role the player has there, a role poll and a role to choose.
    local group = page.GroupRoleButtons
    if isWidget(group) then
        local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
        roleButton(group.RoleIcon, IsPlain(role) and GF.ROLE_ID[role] or nil)
        CS.Button(group.RolePollButton)
        Parts.Dropdown(group.RoleDropdown)
    end
    -- "Friendly to new players" carries Blizzard's leader picture.
    local friendly = page.NewPlayerFriendlyButton
    if isWidget(friendly) and PS.Once(friendly) then
        if isWidget(friendly.CheckButton) then Skin.CheckButton(friendly.CheckButton) end
        local tex = type(friendly.GetNormalTexture) == "function" and friendly:GetNormalTexture()
        if CS.IsTexture(tex) then
            tex:SetTexture("Interface\\AddOns\\BoroUI\\Media\\unit-leader.tga")
            tex:SetTexCoord(0, 1, 0, 1)
            Skin.Tint(tex, C.inkSoft)
        end
    end
    local kinds = isWidget(page.CategoryView) and page.CategoryView.CategoryButtons
    if type(kinds) == "table" then
        for _, b in ipairs(kinds) do category(b) end
    end
    activities(page.ActivityView)
    local locked = page.LockedView
    if isWidget(locked) then
        GF.Quiet(locked.ErrorText, C.text)
        GF.Quiet(locked.ActivityText, C.dim)
    end
    if CS.Free(page.PostButton) then Parts.Button(page.PostButton, true) end
    CS.Button(page.BackButton)
end
function GF.ListingPlates(page) return built[page] end  -- tests

table.insert(GF.pages, 1, { "LFGListingFrame", listing })
