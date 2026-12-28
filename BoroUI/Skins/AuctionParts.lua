local _, ns = ...

-- Shared pieces of the auction house skins: rows, column heads, category buttons, lists, money inputs, wells.
-- Hookless; Blizzard's layout frames get no region and no child, their wells sit on BoroUI's card.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local AP = {}
ns.AuctionParts = AP

local seen = setmetatable({}, { __mode = "k" })
local wells = setmetatable({}, { __mode = "k" })  -- panel -> plate on the card

local function once(obj)
    if not isWidget(obj) or seen[obj] then return false end
    seen[obj] = true
    return true
end
AP.Once = once

function AP.Usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local usable = AP.Usable

-- A glow added with ADD: reads as a tint whatever alpha Blizzard sets.
local function glow(tex, color, own)
    if not CS.IsTexture(tex) then return end
    local a = color[4] or 0.18
    if own then
        tex:SetTexture(Theme.bar)
        ns.TexCoord(tex, 0, 1, 0, 1)
    else
        tex:SetDesaturated(true)  -- Blizzard sets the atlas again; desaturation and colour stay
    end
    tex:SetBlendMode("ADD")
    tex:SetVertexColor(color[1] * a * 2, color[2] * a * 2, color[3] * a * 2, 1)
end
AP.Glow = glow

-- The background art of a panel.
function AP.Quiet(f)
    if not usable(f) or not once(f) then return end
    Skin.Hide(f.Background)
    Skin.Hide(f.Bg)
    Skin.Hide(f.NineSlice)
end

-- A well under a panel: a plate on BoroUI's card, never a region of the panel.
function AP.Well(card, panel)
    if not isWidget(card) or not usable(panel) then return end
    local p = wells[panel]
    if not p then
        p = Theme:Plate(card, { anchor = panel, radius = R.nest, fill = C.well, ring = C.hair })
        wells[panel] = p
    end
    p:SetShown(type(panel.IsVisible) == "function" and panel:IsVisible() and true or false)
    return p
end
function AP.WellOf(panel) return wells[panel] end  -- tests

-- One cell of a result row: BoroUI's face, the colour stays.
local CELL_TEXTS = { "Text", "ExtraInfo", "Prefix" }
local rowCells = {}  -- reused for every row (Parts.ChildrenInto); cell() asks for no children
local function cell(c)
    if not usable(c) then return end
    for _, key in ipairs(CELL_TEXTS) do
        local fs = c[key]
        if isWidget(fs) and type(fs.SetFont) == "function" then fs:SetFont(Theme.body, Theme.fs.sm, Theme:Flags("")) end
    end
    if CS.IsTexture(c.Icon) and once(c.Icon) then ns.TexCoord(c.Icon, 0.08, 0.92, 0.08, 0.92) end
end

-- A result row: no stripes, pointer as a shimmer, chosen row as the gold tint. Called for every fill.
function AP.Row(row)
    if not usable(row) then return end
    if once(row) then
        local normal = type(row.GetNormalTexture) == "function" and row:GetNormalTexture() or row.NormalTexture
        if CS.IsTexture(normal) then normal:SetAlpha(0) end
        local h = row.HighlightTexture or (type(row.GetHighlightTexture) == "function" and row:GetHighlightTexture())
        glow(h, C.pickWash, true)
        glow(row.SelectedHighlight, C.tint, true)
        -- Rows the addon builds itself: Bg, Highlight, Selected.
        if CS.IsTexture(row.Bg) then row.Bg:SetAlpha(0) end
        glow(row.Highlight, C.pickWash, true)
        glow(row.Selected, C.tint, true)
    end
    Skin.PickMark(row, row.SelectedHighlight)
    Skin.PickMark(row, row.Selected)
    Skin.RowBand(row)
    local own = row.Text
    if isWidget(own) and type(own.SetFont) == "function" then own:SetFont(Theme.body, Theme.fs.sm, Theme:Flags("")) end
    if CS.IsTexture(row.Icon) and once(row.Icon) then ns.TexCoord(row.Icon, 0.08, 0.92, 0.08, 0.92) end
    for _, c in ipairs(Parts.ChildrenInto(rowCells, row)) do cell(c) end
end

-- Column heads: ash, button art off, a hairline below.
local HEAD_ART = { "Left", "Middle", "Right" }
local headList = {}  -- reused (Parts.ChildrenInto); nothing in the loop asks for children through it
function AP.Heads(container)
    if not usable(container) then return end
    if once(container) then Theme:Hairline(container, container, "bottom", C.hairStrong) end
    for _, h in ipairs(Parts.ChildrenInto(headList, container)) do
        if usable(h) and once(h) then
            for _, key in ipairs(HEAD_ART) do Skin.Hide(h[key]) end
            CS.Strip(h, CS.IsTexture(h.Arrow) and { [h.Arrow] = true } or nil)
            Skin.Tint(h.Arrow, C.dim, true)
            if type(h.SetNormalFontObject) == "function" then
                h:SetNormalFontObject(Theme:FontObject("hint", "dimmer"))
                if type(h.SetHighlightFontObject) == "function" then h:SetHighlightFontObject(Theme:FontObject("hint", "text")) end
            end
            if isWidget(h.Text) and type(h.SetNormalFontObject) ~= "function" then Parts.Ink(h.Text, "hint", C.dimmer) end
        end
    end
end

-- A category button; Blizzard sets atlases and font object on every fill, so every paint sets them again.
function AP.Category(b)
    if not usable(b) then return end
    if once(b) then
        local normal = b.NormalTexture
        if CS.IsTexture(normal) then normal:SetAlpha(0) end
        glow(b.HighlightTexture, C.pickWash)
        glow(b.SelectedTexture, C.tint)
        Skin.Tint(b.Lines, C.dimmer, true)
    end
    Skin.PickMark(b, b.SelectedTexture)
    if type(b.SetNormalFontObject) ~= "function" then return end
    local sel = b.SelectedTexture
    local chosen = isWidget(sel) and type(sel.IsShown) == "function" and sel:IsShown()
    b:SetNormalFontObject(Theme:FontObject(chosen and "labelBold" or "label", chosen and "lite" or "inkSoft"))
    if type(b.SetHighlightFontObject) == "function" then b:SetHighlightFontObject(Theme:FontObject("label", "lite")) end
end

-- A list with heads, rows, scroll bar and refresh line.
function AP.List(list, label, card)
    if not usable(list) then return end
    AP.Quiet(list)
    if card then AP.Well(card, list) end
    local area = usable(list.ScrollArea) and list.ScrollArea or list
    Parts.ScrollBar(area.ScrollBar)
    AP.Heads(list.HeaderContainer)
    PS.Rows(area.ScrollBox, AP.Row, label)
    Parts.Ink(list.ResultsText, "label", C.dim)
    Parts.Ink(list.NoResultsText, "label", C.dim)
    Parts.Ink(list.SearchingText, "section", C.dim)
    local refresh = list.RefreshFrame
    if usable(refresh) then
        CS.Glyph(refresh.RefreshButton)
        Parts.Ink(refresh.TotalQuantity, "hint", C.dim)
    end
end

-- Gold, silver and copper boxes of a money input.
function AP.Money(f)
    if not usable(f) then return end
    for _, key in ipairs({ "GoldBox", "SilverBox", "CopperBox", "gold", "silver", "copper" }) do
        local box = f[key]
        if usable(box) then Parts.EditBox(box) end
    end
end

-- A labelled control of the sell and buy panels.
function AP.Aligned(f)
    if not usable(f) then return end
    Parts.Ink(f.Label, "label", C.dim)
    Parts.Ink(f.LabelTitle, "label", C.dim)
    Parts.Ink(f.Subtext, "hint", C.dimmer)
    Parts.Ink(f.PerItemPostfix, "hint", C.dim)
    if usable(f.InputBox) then Parts.EditBox(f.InputBox) end
    CS.Button(f.MaxButton)
    AP.Money(f.MoneyInputFrame)
    Parts.Dropdown(f.Dropdown)
end

-- The big item of a buy or sell panel: background art off.
function AP.ItemDisplay(f)
    if not usable(f) then return end
    AP.Quiet(f)
end

-- The one hot button of a panel.
function AP.Hot(b)
    if usable(b) and CS.Free(b) then Parts.Button(b, true) end
end
