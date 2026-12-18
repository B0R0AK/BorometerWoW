local _, ns = ...

-- The character tab of Forever's character window: slots, model ground, stats list, side bar.
-- Limits as in Skins/Character.lua: widget calls for the look only, references in weak tables.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local SL = ns.CharacterSlots
local once, isTexture, free = CS.Once, CS.IsTexture, CS.Free

local headLines = setmetatable({}, { __mode = "k" })  -- category head -> its rule
local glows = setmetatable({}, { __mode = "k" })     -- model scene -> the light behind the figure
local sideTabs = setmetatable({}, { __mode = "k" })  -- side bar tab -> { plate, mark }
local hookedStats = false

-- Slot art without a key: background textures other than the icon. Done before BoroUI's plate is laid.
local function bareSlot(button)
    if type(button.GetRegions) ~= "function" then return end
    local icon = isWidget(button.icon) and button.icon or button.Icon
    for _, r in ipairs({ button:GetRegions() }) do
        if isTexture(r) and r ~= icon and r:GetDrawLayer() == "BACKGROUND" then r:SetAlpha(0) end
    end
end

local function slots()
    for _, name in ipairs(SL.NAMES) do
        local b = rawget(_G, "Character" .. name .. "Slot")
        if free(b) and once(b) then
            bareSlot(b)
            SL.Adopt(b, "player")
        end
    end
    SL.Hook("PaperDollItemSlotButton_Update")
end

local BACKGROUNDS = { "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight" }
-- The model stands on pitch; the race backdrop stays as a faint tone.
function CS.Model(scene)
    if not isWidget(scene) then return end
    local stage = SL.Config().stage and true or false
    if glows[scene] then glows[scene]:SetShown(stage) end
    -- Blizzard's backdrop is four pictures whose seams show as a cross; "Bühne" has its own light instead.
    for _, key in ipairs(BACKGROUNDS) do
        if isWidget(scene[key]) then scene[key]:SetAlpha(stage and 0 or 0.12) end
    end
    if not once(scene) then return end
    Skin.Hide(scene.BackgroundOverlay)
    Theme:Plate(scene, { fill = C.pitch, alpha = 0.9, ring = C.hair })
    -- The look "Bühne": a warm light behind the figure.
    local glow = scene:CreateTexture(nil, "BACKGROUND", nil, 2)
    glow:SetTexture(Theme.glow)
    glow:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
    glow:SetAlpha(0.22)
    glow:SetBlendMode("ADD")
    glow:SetPoint("TOPLEFT", scene, "TOPLEFT", 10, -40)
    glow:SetPoint("BOTTOMRIGHT", scene, "BOTTOMRIGHT", -10, -20)
    glow:SetShown(SL.Config().stage and true or false)
    glows[scene] = glow
    local cf = scene.ControlFrame or scene.controlFrame
    if isWidget(cf) then
        for _, child in ipairs(Parts.Children(cf)) do CS.Glyph(child) end
    end
end

-- The look "Bühne": each stat row is a dark tile; the five attributes carry a bar that compares them.
local ATTRIBUTES = { STRENGTH = true, AGILITY = true, STAMINA = true, INTELLECT = true, SPIRIT = true }
local tiles = setmetatable({}, { __mode = "k" })   -- row -> { plate, track, fill }
local attributeMax = 0

-- The attribute's value Blizzard wrote on the row, nil for other rows or while it is hidden from addons.
local function attribute(row)
    local data = type(row.GetElementData) == "function" and row:GetElementData()
    if type(data) ~= "table" or not ATTRIBUTES[data.name] then return nil end
    local v = row.numericValue
    return ns.IsPlain(v) and type(v) == "number" and v > 0 and v or nil
end

local function tile(row, on)
    local t = tiles[row]
    if not t then
        if not on then return end
        t = { plate = Theme:Plate(row, { radius = R.nest, fill = C.pitch, alpha = 0.55, ring = false, inset = 1 }) }
        t.track = row:CreateTexture(nil, "ARTWORK")
        t.track:SetTexture(Theme.bar)
        t.track:SetVertexColor(1, 1, 1, 0.07)
        t.track:SetHeight(2)
        t.track:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 8, 3)
        t.track:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 3)
        t.fill = row:CreateTexture(nil, "ARTWORK", nil, 1)
        t.fill:SetTexture(Theme.bar)
        t.fill:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
        t.fill:SetHeight(2)
        t.fill:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 8, 3)
        tiles[row] = t
    end
    t.plate:SetShown(on)
    local v = on and attribute(row)
    if v then
        attributeMax = math.max(attributeMax, v)
        local w = row:GetWidth()
        w = (type(w) == "number" and w > 20) and w or 187
        t.fill:SetWidth(math.max(1, (w - 16) * v / attributeMax))
    end
    t.track:SetShown(v ~= nil and v ~= false)
    t.fill:SetShown(v ~= nil and v ~= false)
    t.share = v and v / attributeMax or nil   -- tests
end
function CS.StatTile(row) return tiles[row] end   -- tests
function CS.ModelGlow(scene) return glows[scene] end

-- Stat rows and category heads are ScrollBox elements, reused by Blizzard.
local function statRow(row)
    if not isWidget(row) then return end
    if isWidget(row.Title) then
        if once(row) then
            Skin.Hide(row.Background)
            if type(row.Title.ClearAllPoints) == "function" then
                row.Title:ClearAllPoints()
                row.Title:SetPoint("LEFT", row, "LEFT", 8, 0)
                row.Title:SetJustifyH("LEFT")
            end
            headLines[row] = CS.RowLine(row, -11)
        end
        -- The look "Bühne" has no rule under a head: the tiles part the groups.
        if headLines[row] then headLines[row]:SetShown(not SL.Config().stage) end
        Skin.Font(row.Title, "labelBold", C.dimmer)
        return
    end
    local stage = SL.Config().stage
    -- Blizzard shows the stripe on every second row; here it is a faint light tone, or nothing under a tile.
    if isTexture(row.Background) then
        row.Background:SetColorTexture(C.text[1], C.text[2], C.text[3], 1)
        row.Background:SetAlpha(stage and 0 or 0.04)
    end
    tile(row, stage)
    Skin.Font(row.Label, "label", stage and C.inkSoft or C.dim)
    Skin.Font(row.Value, stage and "headline" or "labelBold", C.inkHi)
end
CS.StatRow = statRow

local function statsScroll(holder)
    if not isWidget(holder) then return end
    if once(holder) then
        local keep = {}
        if isWidget(holder.ClassBackground) then
            keep[holder.ClassBackground] = true
            holder.ClassBackground:SetAlpha(0.1)
        end
        CS.Strip(holder, keep)  -- inside frame and the rule under the list
    end
    Parts.ScrollBar(holder.ScrollBar)
    -- Hidden, the list still rolls with the mouse wheel.
    if free(holder.ScrollBar) then holder.ScrollBar:SetAlpha(SL.Config().statsBar and 1 or 0) end
    -- The largest attribute first, so every bar is measured against it.
    attributeMax = 0
    local box = holder.ScrollBox
    if isWidget(box) and type(box.ForEachFrame) == "function" and type(box.GetView) == "function" and box:GetView() then
        box:ForEachFrame(function(row) attributeMax = math.max(attributeMax, attribute(row) or 0) end)
    end
    CS.Rows(holder.ScrollBox, statRow)
end

-- Blizzard leaves these rows out while their value is 0; BoroUI puts them back in Blizzard's order.
local ZERO = { { "HITCHANCE", 1 }, { "HASTE", 3 }, { "EXPERTISE", 4 } }
local RANK = { HITCHANCE = 1, CRITCHANCE = 2, HASTE = 3, EXPERTISE = 4 }

-- Gives the list a copy of Blizzard's rows plus the missing ones. Blizzard's own tables stay untouched.
local function zeroStats()
    if not SL.Config().zeroStats then return end
    local holder = rawget(_G, "CharacterStatsPaneScrollBox")
    local box = isWidget(holder) and holder.ScrollBox
    local make, keep = rawget(_G, "CreateDataProvider"), rawget(_G, "ScrollBoxConstants")
    if not isWidget(box) or not make or type(box.GetDataProvider) ~= "function" then return end
    local provider = box:GetDataProvider()
    if not provider then return end
    local seen = {}
    for _, data in provider:Enumerate() do
        if data.name then seen[data.name] = true end
    end
    local out, inside, nextZero, index, added = {}, false, 1, 0, false
    -- Adds the missing rows that belong before a row of this rank.
    local function fill(rank)
        while ZERO[nextZero] and ZERO[nextZero][2] < rank do
            local name = ZERO[nextZero][1]
            if not seen[name] then
                index = index + 1
                out[#out + 1] = { isHeader = false, unit = "player", name = name, statIndex = index }
                added = true
            end
            nextZero = nextZero + 1
        end
    end
    for _, data in provider:Enumerate() do
        if inside and data.isHeader then
            fill(9)
            inside = false
        end
        if inside then
            fill(RANK[data.name] or 5)
            index = index + 1
            -- statIndex decides the stripe of a row, so the rows of this group are counted again.
            local copy = {}
            for k, v in pairs(data) do copy[k] = v end
            copy.statIndex = index
            data = copy
        elseif data.isHeader and data.name == rawget(_G, "STAT_CATEGORY_MODIFIERS") then
            inside = true
        end
        out[#out + 1] = data
    end
    if inside then fill(9) end
    if added then box:SetDataProvider(make(out), keep and keep.RetainScrollPosition) end
end

-- In a fight the list stays Blizzard's own; the rows come back after it.
function CS.ZeroStats() ns.Combat:Defer(zeroStats) end

-- The older fixed pane (hidden in Forever).
local CATEGORIES = { "ItemLevelCategory", "AttributesCategory", "EnhancementsCategory" }
local function statsPane(pane)
    if not isWidget(pane) or not once(pane) then return end
    for _, key in ipairs(CATEGORIES) do
        local cat = pane[key]
        if isWidget(cat) then
            Skin.Hide(cat.Background)
            Skin.Font(cat.Title, "headline", C.text)
            if isWidget(cat.Title) and type(cat.Title.ClearAllPoints) == "function" then
                cat.Title:ClearAllPoints()
                cat.Title:SetPoint("LEFT", cat, "LEFT", 6, 0)
                cat.Title:SetJustifyH("LEFT")
            end
        end
    end
    if isWidget(pane.ItemLevelFrame) then Skin.Hide(pane.ItemLevelFrame.Background) end
end
CS.StatsPane = statsPane

-- A side bar button: frame art goes, a plate carries the icon; the shown pane is gold (GetChecked).
local function sideTab(tab)
    if not isWidget(tab) then return end
    local t = sideTabs[tab]
    if not t then
        if not free(tab) then return end
        if type(tab.GetRegions) == "function" then
            for _, r in ipairs({ tab:GetRegions() }) do
                if isTexture(r) and r ~= tab.Icon then r:SetAlpha(0) end
            end
        end
        if type(tab.SetHighlightTexture) == "function" then
            tab:SetHighlightTexture(Theme.bar)
            Parts.Wash(tab:GetHighlightTexture(), 3)
        end
        t = { plate = Theme:Plate(tab, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, inset = 2, keepRing = true }) }
        t.mark = tab:CreateTexture(nil, "OVERLAY")
        t.mark:SetTexture(Theme.bar)
        t.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        t.mark:SetSize(16, 2)
        t.mark:SetPoint("BOTTOM", tab, "BOTTOM", 0, 3)
        sideTabs[tab] = t
    end
    local chosen = type(tab.GetChecked) == "function" and tab:GetChecked() and true or false
    t.plate:SetRing(chosen and C.gold or C.ctlEdge)
    t.mark:SetShown(chosen)
    t.chosen = chosen
end
function CS.SidebarState(tab) return sideTabs[tab] end  -- tests

-- A row of the set list (GearSetButtonTemplate).
local function setRow(row)
    if not isWidget(row) then return end
    if once(row) then
        local keep = {}
        for _, key in ipairs({ "HighlightBar", "SelectedBar", "Check", "icon", "SpecRing", "SpecIcon" }) do
            if isWidget(row[key]) then keep[row[key]] = true end
        end
        if type(row.GetRegions) == "function" then
            for _, r in ipairs({ row:GetRegions() }) do
                if isTexture(r) and not keep[r] and r:GetDrawLayer() == "BACKGROUND" then r:SetAlpha(0) end
            end
        end
        for key, color in pairs({ HighlightBar = C.pickWash, SelectedBar = C.tint }) do
            local t = row[key]
            if isTexture(t) then
                t:SetTexture(Theme.bar)
                t:SetVertexColor(color[1], color[2], color[3], 1)
                t:SetAlpha((color[4] or 0.18) * 1.6)
            end
        end
        Skin.Tint(row.Check, C.gold, true)
        if isTexture(row.icon) then row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    end
    CS.Face(row.text, "label")  -- red (pieces lost) stays Blizzard's
end

-- A row of the title list (PlayerTitleButtonTemplate).
local function titleRow(row)
    if not isWidget(row) then return end
    if once(row) then
        Skin.Hide(row.Stripe)
        Skin.Tint(row.Check, C.gold, true)
        if isTexture(row.SelectedBar) then
            local w = C.tint
            row.SelectedBar:SetTexture(Theme.bar)
            row.SelectedBar:SetVertexColor(w[1], w[2], w[3], 1)
        end
        if type(row.GetHighlightTexture) == "function" then Parts.Wash(row:GetHighlightTexture(), 1) end
        Skin.ButtonFonts(row, "label", "inkSoft", "text", "dim")
    end
    Skin.Font(row.text, "label", C.inkSoft)
end

local function pane(p, rowFn)
    if not isWidget(p) then return end
    if once(p) then CS.Strip(p) end
    Parts.ScrollBar(p.ScrollBar)
    CS.Rows(p.ScrollBox, rowFn)
    CS.Probe(p, CS.Later)
end

CS.painters[#CS.painters + 1] = function(win)
    local doll = rawget(_G, "PaperDollFrame")
    if not isWidget(doll) then return end
    local strip = doll.TopBackgroundStripHost
    if isWidget(strip) then
        Skin.Hide(strip.TopBackgroundStrip)
        Skin.Hide(strip.TopBackgroundStripBottomEdge)
    end
    slots()
    CS.Model(rawget(_G, "CharacterModelScene"))
    -- "Level 44 Priest": quiet running text; the class colour stays.
    Skin.Font(rawget(_G, "CharacterLevelText"), "label", C.inkSoft)
    Skin.Font(rawget(_G, "PetCharacterLevelText"), "label", C.inkSoft)
    -- Up into the title band, right above the left half; Blizzard places it again, so every paint does this.
    local left = win.LeftPaneHost
    if isWidget(left) then
        for _, name in ipairs({ "CharacterLevelText", "PetCharacterLevelText" }) do
            local fs = rawget(_G, name)
            if isWidget(fs) and not (fs.IsProtected and fs:IsProtected()) then
                fs:ClearAllPoints()
                fs:SetPoint("RIGHT", left, "TOPRIGHT", -40, 8)
            end
        end
    end
    statsPane(rawget(_G, "CharacterStatsPane"))
    -- Blizzard builds the list again on every change of a value; a hook runs BoroUI's function after it.
    local update = "PaperDollFrame_UpdateStats"
    if not hookedStats and type(rawget(_G, update)) == "function" then
        hookedStats = true
        hooksecurefunc(update, function() ns.Debug.Guard("Skin:ZeroStats", CS.ZeroStats) end)
    end
    CS.ZeroStats()
    statsScroll(rawget(_G, "CharacterStatsPaneScrollBox"))
    statsScroll(rawget(_G, "CharacterStatsPanePetScrollBox"))
    local bar = rawget(_G, "PaperDollSidebarTabs")
    if isWidget(bar) and once(bar) then CS.Strip(bar) end
    for i = 1, 4 do sideTab(rawget(_G, "PaperDollSidebarTab" .. i)) end
    local sets = doll.EquipmentManagerPane
    pane(sets, setRow)
    if isWidget(sets) then
        CS.Button(sets.EquipSet)
        CS.Button(sets.SaveSet)
        local new = sets.NewSet
        if isWidget(new) and type(new.GetRegions) == "function" then
            for _, r in ipairs({ new:GetRegions() }) do
                if isWidget(r) and type(r.SetFont) == "function" then Skin.Font(r, "label", C.inkSoft) end
            end
        end
    end
    pane(doll.TitleManagerPane, titleRow)
    if ns.CharacterExtras then ns.CharacterExtras.Paint(win, doll) end
end
