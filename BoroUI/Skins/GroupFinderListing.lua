local _, ns = ...
local L = ns.L

-- The page "list yourself" of Forever's group finder (LFGListingFrame): one dark plate with the roles
-- above a hairline and under it the kinds of groups as rows, or the activities with the note.
-- Shell and rows of the other pages: Skins/GroupFinder.lua.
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

local built = setmetatable({}, { __mode = "k" })  -- page -> { card, roles }: BoroUI's frames on it
local signs = setmetatable({}, { __mode = "k" })  -- Blizzard's role button -> BoroUI's sign on it
local rows = setmetatable({}, { __mode = "k" })   -- Blizzard's kind button -> { ruler, plate, hover, word }

local ROLE_FILE = "Interface\\AddOns\\BoroUI\\Media\\role-"
local SIGN = 30
-- role -> { BoroUI's large sign, its colour }
local ROLE = { tank = { "tank", C.info }, heal = { "healer", C.pos }, dps = { "damager", C.neg } }

-- A role to tick. Blizzard's picture keeps Blizzard's size and cut, so it turns invisible and BoroUI's
-- sign is a texture of its own in a fixed size, above the check box. `file`: nil for a role not known.
local function roleButton(b, file, tone)
    if not isWidget(b) then return end
    local cb = isWidget(b.CheckButton) and b.CheckButton
    local sign = signs[b]
    if not sign then
        CS.Strip(b)  -- round background, the grey disc "not made for this class", the newcomer badge
        if cb then Skin.CheckButton(cb) end
        sign = b:CreateTexture(nil, "ARTWORK")
        sign:SetSize(SIGN, SIGN)
        if cb then sign:SetPoint("BOTTOM", cb, "TOP", 0, -1) else sign:SetPoint("CENTER", b, "CENTER", 0, 0) end
        signs[b] = sign
    end
    local normal = type(b.GetNormalTexture) == "function" and b:GetNormalTexture()
    if CS.IsTexture(normal) then normal:SetAlpha(file and 0 or 1) end
    sign:SetShown(file ~= nil)
    if not file then return end
    sign:SetTexture(ROLE_FILE .. file .. ".tga")
    local on = true
    if cb then
        local ticked = cb:GetChecked()
        on = IsPlain(ticked) and ticked and true or false
    end
    local c = on and tone or C.dimmer
    sign:SetVertexColor(c[1], c[2], c[3], 1)
    -- Blizzard shows its grey disc on a role the class is not made for; a locked box cannot be ticked.
    local weak = GF.Shown(b.cover) or (cb and cb:IsEnabled() == false)
    sign:SetAlpha(weak and 0.4 or on and 1 or 0.7)
end
function GF.RoleSignOf(b) return signs[b] end  -- tests

-- A kind of group (dungeons, raids, ...) as a row across the list. Blizzard's button sizes itself by
-- what it holds, above all its hover picture: that one keeps size and place and only turns invisible.
-- The row hangs on a "ruler", BoroUI's own frame of the row's width in the button.
local function category(b, width)
    if not isWidget(b) then return end
    local r = rows[b]
    if not r then
        for _, key in ipairs({ "Icon", "Cover", "HighlightTexture", "Label" }) do Skin.Hide(b[key]) end
        if type(b.GetPushedTexture) == "function" then Skin.Hide(b:GetPushedTexture()) end
        r = { ruler = CreateFrame("Frame", nil, b) }
        r.ruler:SetPoint("TOP", b, "TOP", 0, 0)
        r.ruler:SetPoint("BOTTOM", b, "BOTTOM", 0, 0)
        r.ruler:SetWidth(width)
        r.plate = Theme:Plate(b, { anchor = r.ruler, radius = R.control, fill = C.comb, alpha = 0.9, ring = C.hair,
            inset = 1, keepRing = true, quiet = true })
        -- The game shows this layer only under the pointer: a hover without a script.
        r.hover = b:CreateTexture(nil, "HIGHLIGHT")
        Skin.Veil(r.hover, 0)
        r.hover:ClearAllPoints()
        r.hover:SetPoint("TOPLEFT", r.ruler, "TOPLEFT", 2, -2)
        r.hover:SetPoint("BOTTOMRIGHT", r.ruler, "BOTTOMRIGHT", -2, 2)
        r.word = Theme:Text(b, nil, C.text, "labelBold")
        r.word:SetPoint("LEFT", r.ruler, "LEFT", 16, 0)
        rows[b] = r
    end
    local name = type(b.GetText) == "function" and b:GetText()
    if IsPlain(name) and type(name) == "string" then r.word:SetText(name) end
end
function GF.KindRow(b) return rows[b] end  -- tests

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
            Theme:Plate(note, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = -2, keepRing = true,
                control = true })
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
        -- One dark plate for roles and list, a hairline between them. It ends above the two buttons.
        o.card = GF.Plate(page)
        o.card:SetPoint("TOPLEFT", page, "TOPLEFT", 8, -30)
        o.card:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -8, 48)
        o.roles = CreateFrame("Frame", nil, o.card)
        o.roles:SetPoint("TOPLEFT", o.card, "TOPLEFT", 1, 0)
        o.roles:SetPoint("TOPRIGHT", o.card, "TOPRIGHT", -1, 0)
        o.roles:SetHeight(94)
        o.roles.label = Theme:Text(o.roles, Theme.fs.xs, C.dimmer, "label")
        o.roles.label:SetPoint("LEFT", o.roles, "LEFT", 10, 0)
        o.roles.label:SetText(Theme.Upper(L("Rolle")))
        o.roles.line = Theme:Hairline(o.roles, o.roles, "bottom", C.hair)
        built[page] = o
    end
    -- Alone: three roles to tick.
    local solo = page.SoloRoleButtons
    if isWidget(solo) then
        for key, name in pairs({ Tank = "tank", Healer = "heal", DPS = "dps" }) do
            roleButton(solo[key], ROLE[name][1], ROLE[name][2])
        end
    end
    -- In a group: the role the player has there, a role poll and a role to choose.
    local group = page.GroupRoleButtons
    if isWidget(group) then
        local id = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
        local role = IsPlain(id) and ROLE[GF.ROLE_ID[id]] or nil
        roleButton(group.RoleIcon, role and role[1], role and role[2])
        CS.Button(group.RolePollButton)
        Parts.Dropdown(group.RoleDropdown)
    end
    -- "Friendly to new players": Blizzard's crown and its small newcomer badge become one sign, a sprout.
    roleButton(page.NewPlayerFriendlyButton, "newcomer", C.inkSoft)
    local kinds = isWidget(page.CategoryView) and page.CategoryView.CategoryButtons
    if type(kinds) == "table" then
        local wide = type(page.GetWidth) == "function" and page:GetWidth()
        wide = (IsPlain(wide) and type(wide) == "number" and wide > 100 and wide or 458) - 28
        for _, b in ipairs(kinds) do category(b, wide) end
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
