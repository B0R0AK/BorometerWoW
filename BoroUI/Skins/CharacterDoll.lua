local _, ns = ...

-- The character tab of Forever's character window (Camelot/PaperDollFrame.xml): equipment slots
-- as even boxes, the model on a quiet dark ground, the stats list in the quest tracker's
-- language (category heads in ash over a hairline, label quiet, value bright on the right) and
-- the side bar (stats, equipment sets, titles, pet) with clear buttons and narrow scroll bars.
-- Hard limit as in Skins/Character.lua: only widget calls for the look, references in weak tables.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local SL = ns.CharacterSlots
local once, isTexture, free = CS.Once, CS.IsTexture, CS.Free

local sideTabs = setmetatable({}, { __mode = "k" })  -- side bar tab -> { plate, mark }

-- Slot art that has no key (the ammo slot's small socket): textures in the background layer other
-- than the icon. Done before BoroUI's plate is laid (its textures live in that layer too).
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
-- The model stands on pitch; Blizzard's race backdrop stays as a very faint tone that gives depth.
function CS.Model(scene)
    if not isWidget(scene) or not once(scene) then return end
    for _, key in ipairs(BACKGROUNDS) do
        if isWidget(scene[key]) then scene[key]:SetAlpha(0.12) end
    end
    Skin.Hide(scene.BackgroundOverlay)
    Theme:Plate(scene, { fill = C.pitch, alpha = 0.9, ring = C.hair })
    local cf = scene.ControlFrame or scene.controlFrame
    if isWidget(cf) then
        for _, child in ipairs(Parts.Children(cf)) do CS.Glyph(child) end
    end
end

-- Stat rows and category heads are ScrollBox elements, made and reused by Blizzard.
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
            CS.RowLine(row, -11)
        end
        Skin.Font(row.Title, "labelBold", C.dimmer)
        return
    end
    -- Blizzard shows the stripe on every second row; its alpha stays 0.
    Skin.Hide(row.Background)
    Skin.Font(row.Label, "label", C.dim)
    Skin.Font(row.Value, "labelBold", C.inkHi)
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
    CS.Rows(holder.ScrollBox, statRow)
end

-- The older fixed pane (CharacterStatsPane; hidden in Forever, which shows the ScrollBox).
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

-- A button of the side bar (PaperDollSidebarTabTemplate, a CheckButton): Blizzard's frame around
-- the icon goes, a plate carries it; the shown pane is the gold one (read from GetChecked).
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
    -- "Level 44 Priest": quiet running text; Blizzard writes the class in its colour, nothing else.
    Skin.Font(rawget(_G, "CharacterLevelText"), "label", C.inkSoft)
    Skin.Font(rawget(_G, "PetCharacterLevelText"), "label", C.inkSoft)
    -- A little lower: under BoroUI's title band the line sat right at the band's edge and read
    -- as slipped upwards (reported 02.12.2026). Blizzard places the text again in its own level
    -- update; this runs with every paint of the skin, so it comes back down.
    local host = rawget(_G, "PaperDollFrame")
    host = isWidget(host) and host.TopBackgroundStripHost
    if isWidget(host) then
        for _, name in ipairs({ "CharacterLevelText", "PetCharacterLevelText" }) do
            local fs = rawget(_G, name)
            if isWidget(fs) and not (fs.IsProtected and fs:IsProtected()) then
                fs:ClearAllPoints()
                fs:SetPoint("CENTER", host, "CENTER", 0, CS.HEAD_DROP)
            end
        end
    end
    statsPane(rawget(_G, "CharacterStatsPane"))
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
