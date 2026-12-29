local _, ns = ...
local L = ns.L

-- The group finder of WoW Forever (LFGParentFrame): one card with one head band, the three pages
-- "list yourself", "browse" and "who" on it. Retail's PVEFrame keeps the generic skin (Skins/Windows.lua).
-- No hook (own code after Blizzard's), no script and no field on Blizzard's frames.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain  -- false for a "secret value" (data the game hides from addons in combat)
local Parts = ns.EditModeSkin.Parts
local CS, PS = ns.CharacterSkin, ns.PanelSkin
local face = ns.FriendsSkin.Face

local GF = {}
ns.GroupFinderSkin = GF

local BAND = 24
local UNIT = "Interface\\AddOns\\BoroUI\\Media\\unit-"
-- role -> { BoroUI's sign, its colour }
local ROLE = { tank = { "tank", C.info }, heal = { "healer", C.pos }, dps = { "damager", C.neg } }
GF.ROLE_ID = { TANK = "tank", HEALER = "heal", DAMAGER = "dps" }

local signed = setmetatable({}, { __mode = "k" })  -- Blizzard's texture -> role of the sign it shows now
local plates = setmetatable({}, { __mode = "k" })  -- list row -> its plate
local pills = setmetatable({}, { __mode = "k" })   -- tab -> { pill, word }
local own = setmetatable({}, { __mode = "k" })     -- page -> BoroUI's plates on it
local painted = setmetatable({}, { __mode = "k" }) -- page -> true once it was painted

local function global(name) return rawget(_G, name) end
local function shown(f) return isWidget(f) and f:IsShown() and true or false end
GF.Shown = shown

local function ink(fs, c)
    if isWidget(fs) and type(fs.SetTextColor) == "function" then fs:SetTextColor(c[1], c[2], c[3], 1) end
end

-- BoroUI's face and one of its inks on a text that keeps Blizzard's size.
local function quiet(fs, c)
    face(fs, Theme.body)
    ink(fs, c)
end
GF.Quiet = quiet

-- BoroUI's sign in Blizzard's own texture, in the role's colour. Only for the small pictures of the list
-- rows: they have a fixed size, and Blizzard sets alpha and grey on them with every update (a delisted
-- group is dimmed), which a second picture above would not follow.
local function roleSign(tex, key, tone)
    local r = ROLE[key]
    if not CS.IsTexture(tex) or not r then return end
    tone = tone or r[2]
    tex:SetTexture(UNIT .. r[1] .. ".tga")
    ns.TexCoord(tex, 0, 1, 0, 1)
    tex:SetVertexColor(tone[1], tone[2], tone[3], 1)
    signed[tex] = key
end
function GF.SignOf(tex) return signed[tex] end  -- tests

-- Blizzard puts a role, a class or an empty place into the same texture: the atlas name tells which.
local function roles(list)
    if type(list) ~= "table" then return end
    for _, tex in ipairs(list) do
        local atlas = CS.IsTexture(tex) and type(tex.GetAtlas) == "function" and tex:GetAtlas()
        if IsPlain(atlas) and type(atlas) == "string" then
            atlas = atlas:lower()
            local key = atlas:find("role", 1, true)
                and (atlas:find("tank", 1, true) and "tank" or atlas:find("heal", 1, true) and "heal"
                    or atlas:find("dps", 1, true) and "dps")
            if key then
                roleSign(tex, key)
            elseif signed[tex] then
                signed[tex] = nil
                tex:SetVertexColor(1, 1, 1, 1)  -- a class picture now: our role colour goes
            end
        end
    end
end

-- The plate of a list row; gold ring while Blizzard's selection texture shows.
local function rowPlate(row, sel)
    local p = plates[row]
    if not p then
        p = Theme:Plate(row, { radius = R.control, fill = C.well, ring = C.hair, inset = 2, keepRing = true })
        plates[row] = p
    end
    p:SetRing(shown(sel) and C.gold or C.hair)
end
GF.RowPlate = rowPlate
function GF.PlateOf(row) return plates[row] end  -- tests

-- A group or a player looking for one (LFGBrowseSearchEntryTemplate). Runs after every fill of the row.
local function entry(row)
    local d = row.DataDisplay
    if PS.Once(row) then
        Skin.Hide(row.ResultBG)
        Skin.Hide(row.Selected)
        Parts.Wash(row.Highlight, 2)
        face(row.Name, Theme.bodyBold)
        face(row.ActivityName, Theme.body)
        face(row.Level, Theme.body)
        face(row.PlaystyleLabel, Theme.body)
        face(d.Comment, Theme.body)
        PS.IconButton(d.DelistButton)
        -- "Friendly to new players": BoroUI's sprout in Blizzard's picture, which has a fixed size.
        if CS.IsTexture(row.NewPlayerFriendlyIcon) then
            row.NewPlayerFriendlyIcon:SetTexture("Interface\\AddOns\\BoroUI\\Media\\role-newcomer.tga")
            ns.TexCoord(row.NewPlayerFriendlyIcon, 0, 1, 0, 1)
            Skin.Tint(row.NewPlayerFriendlyIcon, C.inkSoft)
        end
    end
    -- Names and notes keep Blizzard's colours (class, matching activity, delisted). Numbers are gold,
    -- but not on a delisted group: Blizzard greys those.
    local live = IsPlain(row.isDelisted) and row.isDelisted == false
    local count = d.RoleCount
    if isWidget(count) then
        if PS.Once(count) then
            roleSign(count.TankIcon, "tank")
            roleSign(count.HealerIcon, "heal")
            roleSign(count.DamagerIcon, "dps")
        end
        if live then
            ink(count.TankCount, C.gold)
            ink(count.HealerCount, C.gold)
            ink(count.DamagerCount, C.gold)
        end
    end
    if live then
        ink(row.Level, C.gold)
        if isWidget(d.PlayerCount) then ink(d.PlayerCount.Count, C.gold) end
    end
    roles(isWidget(d.Enumerate) and d.Enumerate.Icons)
    roles(isWidget(d.Solo) and d.Solo.Roles)
    rowPlate(row, row.Selected)
end

-- "Groups" and "Players": a head over a hairline.
local function heading(row)
    if not PS.Once(row) then return end
    Skin.Hide(row.ResultBG)
    Parts.Wash(row.Highlight, 2)
    PS.Head(row, row.CategoryLabel)
    Skin.Tint(row.ExpandIcon, C.dim, true)
    Skin.Tint(row.CollapseIcon, C.dim, true)
end

function GF.BrowseRow(row)
    if not isWidget(row) then return end
    if isWidget(row.CategoryLabel) then heading(row) elseif isWidget(row.DataDisplay) then entry(row) end
end

-- A player of the who list (LFGWhoListButtonTemplate).
function GF.WhoRow(row)
    if not isWidget(row) or not isWidget(row.Name) then return end
    if PS.Once(row) then
        Skin.Hide(row.Background)
        Skin.Hide(row.Selected)
        Parts.Wash(type(row.GetHighlightTexture) == "function" and row:GetHighlightTexture(), 2)
        face(row.Name, Theme.bodyBold)
        ink(row.Name, C.text)
        for _, key in ipairs({ "Level", "Race", "Class", "Variable", "GuildName" }) do face(row[key], Theme.body) end
        ink(row.Level, C.gold)
        PS.IconButton(row.InviteButton)
    end
    rowPlate(row, row.Selected)
end

-- BoroUI's own dark plate on a page, under Blizzard's controls. `label`: a quiet word at its left end.
local function plate(page, label)
    local f = CreateFrame("Frame", nil, page)
    local level = page:GetFrameLevel()
    f:SetFrameLevel(type(level) == "number" and level or 1)
    f.plate = Theme:Plate(f, { radius = R.popover, fill = C.well, ring = C.hair })
    if label then
        f.label = Theme:Text(f, Theme.fs.xs, C.dimmer, "label")
        f.label:SetPoint("LEFT", f, "LEFT", 10, 0)
        f.label:SetText(Theme.Upper(label))
    end
    return f
end
GF.Plate = plate
function GF.Own(page) return own[page] end  -- tests

-- The strip under the head band, where Blizzard keeps the filters of a page.
local function filterPlate(page, label)
    local f = plate(page, label)
    f:SetPoint("TOPLEFT", page, "TOPLEFT", 8, -30)
    f:SetPoint("TOPRIGHT", page, "TOPRIGHT", -8, -30)
    f:SetHeight(50)
    return f
end

-- What the three pages share: each is a portrait window of its own inside the group finder, with stone,
-- frame, portrait and title. The art goes, the title moves into the one band of the card.
function GF.Page(page, look)
    if PS.Once(page) then
        Skin.Hide(page.NineSlice)
        Skin.Hide(page.PortraitContainer)
        CS.Strip(page)
        CS.Strip(page.Inset)
    end
    local title = isWidget(page.TitleContainer) and page.TitleContainer.TitleText
    if not isWidget(title) or type(title.SetFont) ~= "function" then return end
    if PS.Once(title) and type(title.ClearAllPoints) == "function" then
        title:ClearAllPoints()
        title:SetPoint("LEFT", page, "TOPLEFT", 14, -BAND / 2 - 1)
        if type(title.SetJustifyH) == "function" then title:SetJustifyH("LEFT") end
    end
    Skin.TitleFont(title, look)
end

local function browse(page, look)
    GF.Page(page, look)
    if not own[page] then own[page] = { filters = filterPlate(page, L("Filter")) } end
    Parts.Dropdown(page.CategoryDropdown)
    Parts.Dropdown(page.ActivityDropdown)
    PS.IconButton(page.RefreshButton)
    if isWidget(page.OptionsButton) then Skin.Tint(page.OptionsButton.Icon, C.dim, true) end
    Parts.ScrollBar(page.ScrollBar)
    if CS.Free(page.GroupInviteButton) then Parts.Button(page.GroupInviteButton, true) end
    CS.Button(page.SendMessageButton)
    quiet(page.NoResultsFound, C.dim)
    if isWidget(page.SearchingSpinner) then quiet(page.SearchingSpinner.Label, C.inkSoft) end
    PS.Rows(page.ScrollBox, GF.BrowseRow, "LFGParentFrame")
end

local function who(page, look)
    GF.Page(page, look)
    if not own[page] then own[page] = { filters = filterPlate(page) } end
    Parts.EditBox(page.EditBox)
    PS.IconButton(page.WhoSearch)
    Parts.Dropdown(page.FilterDropdown)
    Parts.ScrollBar(page.ScrollBar)
    quiet(page.WhoFrameTotals, C.dim)
    PS.Rows(page.ScrollBox, GF.WhoRow, "LFGParentFrame")
end

-- Blizzard's three icon tabs hang at the window's right side. They are plain frames, placed once by
-- Blizzard's XML and never again, so they can move: into the head band, as pills with a word.
local TABS = { { "ListingTab", "Anbieten" }, { "BrowsingTab", "Suchen" }, { "WhoListingTab", "Wer" } }
local function tabs(win)
    local level = win:GetFrameLevel()
    local right
    for i = #TABS, 1, -1 do
        local t = win[TABS[i][1]]
        if isWidget(t) then
            local p = pills[t]
            if not p then
                for _, key in ipairs({ "Background", "SelectedTexture", "Icon" }) do Skin.Hide(t[key]) end
                Skin.Veil(t.HighlightTexture, 3)
                p = { pill = Skin.Pill(t, nil, 1), word = Theme:Text(t, nil, C.dim, "label") }
                p.word:SetPoint("CENTER", t, "CENTER", 0, 0)
                p.word:SetText(L(TABS[i][2]))
                t:ClearAllPoints()
                if right then
                    t:SetPoint("RIGHT", right, "LEFT", -4, 0)
                else
                    t:SetPoint("RIGHT", win, "TOPRIGHT", -38, -BAND / 2 - 1)
                end
                -- The pages take the mouse across the whole window: the tabs stand above them.
                t:SetFrameLevel((type(level) == "number" and level or 1) + 10)
                pills[t] = p
            end
            local w = p.word:GetStringWidth()
            t:SetSize((IsPlain(w) and type(w) == "number" and w or 48) + 20, 20)
            -- Blizzard shows the tab's own selection texture (invisible now) on the open page.
            local role, tone = Skin.PillPaint(p.pill, shown(t.SelectedTexture))
            Theme:SetRole(p.word, role, C[tone])
            p.chosen = role == "labelBold"
            right = t
        end
    end
end
function GF.PillOf(tab) return pills[tab] end  -- tests

-- { page, its painter }; the page "list yourself" comes from Skins/GroupFinderListing.lua.
GF.pages = { { "LFGBrowseFrame", browse }, { "LFGWhoListFrame", who } }

function GF.Paint()
    local win = global("LFGParentFrame")
    if not isWidget(win) then return end
    local o = CS.Window(win, "LFGParentFrame")
    Skin.Hide(global("LFGParentFramePortrait"))  -- the eye in the corner
    tabs(win)
    for _, e in ipairs(GF.pages) do
        local page = global(e[1])
        -- A page out of sight is painted once; after that only the one on screen.
        if isWidget(page) and (not painted[page] or shown(page)) then
            painted[page] = true
            e[2](page, o.entry)
            local title = shown(page) and isWidget(page.TitleContainer) and page.TitleContainer.TitleText
            if isWidget(title) then o.head:Follow(title) end
        end
    end
    Parts.PaintInks()
end
function GF.IsOn() return GF.on == true end

-- Blizzard changes rows, roles and buttons inside these events; the watcher paints once, one frame later.
GF.watch = PS.Watcher("LFGParentFrame", function() GF.Paint() end, { "LFG_LIST_SEARCH_RESULT_UPDATED",
    "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_ACTIVE_ENTRY_UPDATE", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED",
    "WHO_LIST_UPDATE" })

Skin:Register("LFGParentFrame", "Blizzard_GroupFinder_VanillaStyle", function()
    local win = global("LFGParentFrame")
    if not isWidget(win) then return end
    GF.on = true
    GF.Paint()
    GF.watch.Attach(win)
end)
