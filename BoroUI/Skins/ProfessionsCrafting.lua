local _, ns = ...

-- The crafting page of WoW Forever's profession window (ProfessionsFrame.CraftingPage,
-- Blizzard_Professions/Blizzard_ProfessionsCrafting.xml with Camelot/Blizzard_ProfessionsCrafting.lua):
-- the recipe list as a quiet well (categories in ash, rows with a shimmer under the pointer, the
-- chosen recipe gold-tinted), search and filter, the recipe on the right (reagent slots as boxes,
-- heads in ash), the rank bar, the amount box, "Create" as the one hot button.
-- A painter of Skins/Professions.lua: it runs with that window's paints and needs its skin.
-- The rows come from a ScrollBox and are filled again on every update; they are styled from the
-- ScrollBox's own callback and on every paint. Blizzard fits a recipe's name to the row with the
-- font the name has then; the face is set once per row and the name fitted once with it, from
-- then on Blizzard's own measuring runs with BoroUI's face.
-- No hook, no script, no field on Blizzard's frames and none of their Lua methods is called (see
-- Skins/Panels.lua). The reagent containers are layout frames: they get no child and no region,
-- only the slots in them are painted (regions of the slot's own item button).
-- Left as they are (not provable for Forever or carrying meaning): quality dialog, crafter
-- details, stars, recipe level bar, concentration, recraft slot, output log, guild crafters list,
-- the minimised view; the quality border of a reagent and the frame of an optional slot.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local AP = ns.AuctionParts
local PP = ns.ProfessionParts
local PF = ns.ProfessionsSkin
local usable = AP.Usable

local PC = {}
ns.ProfessionsCraftingSkin = PC
local LABEL = "ProfessionsCrafting"

local rows = setmetatable({}, { __mode = "k" })  -- row -> "recipe" | "category" | "divider"
local BAR_ART = { "BorderLeft", "BorderRight", "BorderMid", "Background" }

local function face(fs, size)
    if isWidget(fs) and type(fs.SetFont) == "function" then fs:SetFont(Theme.body, size, Theme:Flags("")) end
end

local function width(r)
    local shown = isWidget(r) and (type(r.IsShown) ~= "function" or r:IsShown())
    local w = shown and type(r.GetWidth) == "function" and r:GetWidth()
    return type(w) == "number" and w or 0
end

-- A recipe (ProfessionsRecipeListRecipeTemplate). The colours of name and count are Blizzard's
-- (difficulty, not learned); only the face changes.
local function recipe(row)
    if rows[row] then return end
    rows[row] = "recipe"
    local sel = row.SelectedOverlay
    if CS.IsTexture(sel) then
        AP.Glow(sel, C.tint, true)
        sel:ClearAllPoints()
        sel:SetAllPoints(row)
    end
    local h = row.HighlightOverlay
    if CS.IsTexture(h) then
        AP.Glow(h, C.pickWash, true)
        h:SetAlpha(1)
        h:ClearAllPoints()
        h:SetAllPoints(row)
    end
    face(row.Label, Theme.fs.sm)
    face(row.Count, Theme.fs.sm)
    if usable(row.SkillUps) then face(row.SkillUps.Text, Theme.fs.xs) end
    -- Fitted by Blizzard with its own font a moment ago: once more with BoroUI's, its own sum.
    local label = row.Label
    if isWidget(label) and type(label.SetWidth) == "function" and type(label.GetStringWidth) == "function" then
        local avail = width(row) - (width(row.LockedIcon) + width(row.Count) + 10 + width(row.SkillUps))
        local need = type(label.GetUnboundedStringWidth) == "function" and label:GetUnboundedStringWidth()
            or label:GetStringWidth()
        if avail > 0 and type(need) == "number" and need > 0 then label:SetWidth(math.min(avail, need)) end
    end
end

-- A category (ProfessionsRecipeListCategoryTemplate, ListHeaderVisualTemplate). Blizzard colours
-- the title grey and white under the pointer; the face comes from the button's own font objects.
local function category(row)
    if not rows[row] then
        rows[row] = "category"
        local normal = type(row.GetNormalTexture) == "function" and row:GetNormalTexture()
        if CS.IsTexture(normal) then normal:SetAlpha(0) end
        if type(row.GetHighlightTexture) == "function" then Parts.Wash(row:GetHighlightTexture(), 1) end
        if usable(row.CollapseButton) then Skin.Tint(row.CollapseButton.Icon, C.dim, true) end
        local bar = row.RankBar
        if usable(bar) then
            for _, key in ipairs(BAR_ART) do Skin.Hide(bar[key]) end
            if type(bar.SetStatusBarTexture) == "function" then
                bar:SetStatusBarTexture(Theme.bar)
                bar:SetStatusBarColor(C.deep[1], C.deep[2], C.deep[3], 0.6)
            end
            face(bar.Rank, Theme.fs.micro)
        end
    end
    if type(row.SetNormalFontObject) == "function" then
        row:SetNormalFontObject(Theme:FontObject("hint", "dimmer"))
        if type(row.SetHighlightFontObject) == "function" then row:SetHighlightFontObject(Theme:FontObject("hint", "text")) end
    end
end

-- "Unlearned" (ProfessionsRecipeListDividerTemplate): a head in ash over a hairline.
local function divider(row)
    if not rows[row] then
        rows[row] = "divider"
        CS.Strip(row)
    end
    PS.Head(row, row.Label)
end

local function listRow(row)
    if not usable(row) then return end
    if isWidget(row.SelectedOverlay) or isWidget(row.SkillUps) then return recipe(row) end
    if isWidget(row.CollapseButton) then return category(row) end
    if isWidget(row.Label) then return divider(row) end
end
function PC.RowKind(row) return rows[row] end  -- tests

local function recipeList(list, card)
    if not usable(list) then return end
    if AP.Once(list) then
        Skin.Hide(list.Background)
        Skin.Hide(list.BackgroundNineSlice)
    end
    AP.Well(card, list)
    local search = list.SearchBox
    if usable(search) then
        Parts.EditBox(search)
        Skin.Tint(search.searchIcon, C.dim, true)
    end
    Parts.Dropdown(list.FilterDropdown)
    Parts.ScrollBar(list.ScrollBar)
    PS.Rows(list.ScrollBox, listRow, LABEL)
    Parts.Ink(list.NoResultsText, "label", C.dim)
end

-- One reagent (ProfessionsReagentSlotBaseTemplate): the slot art goes, the symbol sits in a dark
-- box; the name keeps Blizzard's colour (missing reagents read grey or red).
local function slot(s)
    if not usable(s) or not isWidget(s.Name) or not usable(s.Button) then return end
    local b = s.Button
    if not CS.Free(b) then return end
    if AP.Once(s) then
        Skin.Hide(b.SlotBackground)
        Skin.ItemSlot(b)
        face(s.Name, Theme.fs.xs)
    end
end

local CONTAINERS = { "Reagents", "OptionalReagents", "FinishingReagents" }
local SMALL = { "OutputSubText", "RequiredTools", "RecraftingRequiredTools", "Cooldown", "Description",
    "RecraftingDescription" }

local function form(f, card)
    if not usable(f) then return end
    if AP.Once(f) then
        CS.Strip(f)  -- Background, MinimalBackground and the inner frame
        Skin.Hide(f.NineSlice)
        -- The colours stay Blizzard's (item quality on the name, red on the cooldown).
        for _, key in ipairs({ "OutputText", "RecraftingOutputText" }) do
            local fs = f[key]
            if isWidget(fs) and type(fs.SetFont) == "function" then fs:SetFont(Theme.display, Theme.fs.md, Theme:Flags("")) end
        end
        for _, key in ipairs(SMALL) do face(f[key], Theme.fs.xs) end
    end
    AP.Well(card, f)
    for _, key in ipairs(CONTAINERS) do
        local box = f[key]
        if usable(box) then
            Parts.Ink(box.Label, "hint", C.dimmer)
            for _, child in ipairs(Parts.Children(box)) do slot(child) end
        end
    end
    for _, key in ipairs({ "TrackRecipeCheckbox", "AllocateBestQualityCheckbox" }) do
        local cb = f[key]
        if usable(cb) and type(cb.GetCheckedTexture) == "function" then
            Skin.CheckButton(cb)
        end
    end
    if usable(f.RecipeSourceButton) then Parts.Ink(f.RecipeSourceButton.Text, "label", C.inkSoft) end
    if usable(f.FirstCraftBonus) then Parts.Ink(f.FirstCraftBonus.Text, "label", C.inkSoft) end
end

local function page(p, card)
    if not usable(p) then return end
    if AP.Once(p) then CS.Strip(p) end  -- "Profession-Background-Template2"
    recipeList(p.RecipeList, card)
    form(p.SchematicForm, card)
    PP.RankBar(p.RankBar)
    AP.Hot(p.CreateButton)
    CS.Button(p.CreateAllButton)
    CS.Button(p.ViewGuildCraftersButton)
    local amount = p.CreateMultipleInputBox
    if usable(amount) then
        Parts.EditBox(amount)
        CS.Glyph(amount.IncrementButton)
        CS.Glyph(amount.DecrementButton)
    end
    CS.Glyph(p.LinkButton)
    for _, b in ipairs(type(p.InventorySlots) == "table" and p.InventorySlots or {}) do
        if usable(b) and CS.Free(b) and type(b.GetNormalTexture) == "function" then Skin.ItemSlot(b) end
    end
    if usable(p.GearSlotDivider) and AP.Once(p.GearSlotDivider) then CS.Strip(p.GearSlotDivider) end
    local help = p.TutorialButton
    if usable(help) and AP.Once(help) then
        Skin.Tint(help.I, C.inkSoft, true)
        Skin.Tint(help.Ring, C.dim, true)
    end
end

function PC.Paint(win, o)
    if not PC.on or not usable(win) then return end
    page(win.CraftingPage, o and o.frame)
end

Skin:Register(LABEL, "Blizzard_Professions", function()
    if PC.on then return end
    PC.on = true
    PF.painters[#PF.painters + 1] = PC.Paint
    if PF.IsOn() then PF.Paint() end
end)
