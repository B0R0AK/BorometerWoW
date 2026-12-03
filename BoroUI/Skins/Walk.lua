local _, ns = ...

-- A walk over another addon's panel by structure: what a frame is made of decides its paint.
-- Hookless: no field, hook or script on the frames walked; forbidden frames are passed over.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local AP = ns.AuctionParts
local usable = AP.Usable

local W = {}
ns.SkinWalk = W
local MAX_DEPTH = 8
local inked = setmetatable({}, { __mode = "k" })  -- frame -> true (gold labels turned once)

local function is(f, kind) return type(f.IsObjectType) == "function" and f:IsObjectType(kind) end

-- An item square: one dark box, the icon cropped; quality border and count stay.
local function itemSquare(b)
    if not AP.Once(b) then return end
    Skin.Hide(b.EmptySlot)
    if CS.IsTexture(b.Icon) then b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
end

local function isHot(b, parent, hot)
    if not hot or not isWidget(parent) then return false end
    for _, key in ipairs(hot) do
        if parent[key] == b then return true end
    end
    return false
end

-- Returns true when the frame was a control (no descent). `ctx`: label, card, hot.
local function control(f, parent, ctx)
    if is(f, "EditBox") then Parts.EditBox(f) return true end
    if is(f, "CheckButton") then
        if AP.Once(f) and type(f.GetCheckedTexture) == "function" then Skin.CheckButton(f) end
        return true
    end
    if isWidget(f.LeftActive) then PS.Tab(f) return true end
    if isWidget(f.SelectedTexture) and isWidget(f.NormalTexture) and isWidget(f.Lines) then AP.Category(f) return true end
    if isWidget(f.Left) and isWidget(f.Right) and type(f.GetHighlightTexture) == "function" then
        if isHot(f, parent, ctx.hot) then AP.Hot(f) else CS.Button(f) end
        return true
    end
    if isWidget(f.EmptySlot) and isWidget(f.IconBorder) then itemSquare(f) return true end
    if isWidget(f.Arrow) and isWidget(f.Background) then Parts.Dropdown(f) return true end
    if isWidget(f.Slider) and isWidget(f.Back) and isWidget(f.Forward) then
        Skin.Slider(f.Slider)
        CS.Glyph(f.Back)
        CS.Glyph(f.Forward)
        return true
    end
    if isWidget(f.MaximizeButton) and isWidget(f.MinimizeButton) then
        CS.Glyph(f.MaximizeButton)
        CS.Glyph(f.MinimizeButton)
        return true
    end
    if isWidget(f.Track) and isWidget(f.Back) and isWidget(f.Forward) then Parts.ScrollBar(f) return true end
    if isWidget(f.HeaderContainer) and (isWidget(f.ScrollArea) or isWidget(f.ScrollBox)) then
        AP.List(f, ctx.label, ctx.card)
        return true
    end
    if isWidget(f.ScrollTarget) and type(f.ForEachFrame) == "function" then  -- WowScrollBoxList
        PS.Rows(f, AP.Row, ctx.label)
        return true
    end
    return false
end

local function walk(f, parent, ctx, depth)
    if not usable(f) or depth > MAX_DEPTH then return end
    if control(f, parent, ctx) then return end
    -- A dialog built from ButtonFrameTemplate inside the panel (edit, import, export, history).
    if depth > 0 and isWidget(f.NineSlice) and isWidget(f.TitleContainer) and isWidget(f.CloseButton) then
        CS.Window(f)
    elseif isWidget(f.NineSlice) and (isWidget(f.Bg) or isWidget(f.Background)) then
        AP.Quiet(f)  -- insets and confirmation dialogs
    end
    if not inked[f] and depth > 0 then
        inked[f] = true
        Skin.InkGold(f)  -- Blizzard's gold label ink becomes text ink; gold stays for numbers and the choice
    end
    for _, child in ipairs(Parts.Children(f)) do walk(child, f, ctx, depth + 1) end
end

-- ctx = { label = name for error reports, card = BoroUI's card or nil, hot = { keys } or nil }
function W.Walk(root, ctx)
    walk(root, nil, ctx, 0)
end
