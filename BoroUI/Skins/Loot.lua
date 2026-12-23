local _, ns = ...

-- The loot window without a window: every item is a plate of its own over the world.
-- "LootFrame" takes Blizzard's frame and title away, "Loot" dresses the rows.
-- No hook, no script and no field on Blizzard's frames.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local LS = {}
ns.LootSkin = LS

local rows = setmetatable({}, { __mode = "k" })  -- row -> { card, plate, hover, slot }
local ROW_ART = { "NameFrame", "BorderFrame", "QualityStripe", "PushedNameFrame", "HighlightNameFrame", "QualityText" }
local WINDOW_ART = { "NineSlice", "Bg", "TitleContainer" }

local function build(f)
    local p = {}
    for _, k in ipairs(ROW_ART) do Skin.Hide(f[k]) end
    -- Blizzard puts 2 px between rows; the plate is 3 px lower than its row, so 5 px stay free.
    p.card = CreateFrame("Frame", nil, f)
    p.card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -1)
    p.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
    p.plate = Theme:Plate(p.card, { radius = R.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    p.slot = Skin.ItemSlot(f.Item) or Skin.slotPlates[f.Item]
    Skin.Hide(f.Item.IconBorder)
    -- The game itself shows the HIGHLIGHT layer while the mouse is on the button, which covers the row.
    p.hover = Theme:Plate(f.Item, { anchor = p.card, layer = "HIGHLIGHT", radius = R.popover, fill = C.pitch, alpha = 0,
        ring = C.gold, keepRing = true, grain = false })
    local count = f.Item.Count
    if isWidget(count) then
        Skin.Font(count, "headline", C.gold)
        count:ClearAllPoints()
        count:SetPoint("RIGHT", p.card, "RIGHT", -12, 0)
    end
    return p
end

-- Blizzard colours its (hidden) name plate by quality; the colour is read there.
local function quality(f, p)
    local r, g, b
    if isWidget(f.NameFrame) and type(f.NameFrame.GetVertexColor) == "function" then
        r, g, b = f.NameFrame:GetVertexColor()
    end
    -- A secret value (one addons may show but not compare) keeps Blizzard's name colour.
    local plain = ns.IsPlain(r) and ns.IsPlain(g) and ns.IsPlain(b)
    -- Common white reads as "no quality": the quiet ring then.
    p.quality = plain and not (r > 0.95 and g > 0.95 and b > 0.95)
    local color = p.quality and { r, g, b, 1 } or nil
    local stroke = Skin.QualityAsStroke()
    if p.slot then p.slot:SetRing(not stroke and color or C.hairStrong) end
    Skin.QualityStroke(f.Item, stroke and color or nil)
    -- Only money rows have no quality word; their name is an amount, so it is gold.
    local ink = color or (isWidget(f.QualityText) and C.text or C.gold)
    if plain and isWidget(f.Text) then f.Text:SetVertexColor(ink[1], ink[2], ink[3]) end
end

local function row(f)
    if not isWidget(f) or not isWidget(f.Item) then return end  -- the empty base element has no item
    local p = rows[f]
    if not p then
        p = build(f)
        rows[f] = p
    end
    -- One level under the row, so the plate never covers the symbol.
    local l = f:GetFrameLevel()
    p.card:SetFrameLevel(math.max(0, (type(l) == "number" and l or 1) - 1))
    -- The colour is Blizzard's second one (vertex colour), so the text colour stays white.
    local text, count = f.Text, f.Item.Count
    if isWidget(text) and type(text.SetFont) == "function" then
        text:SetFont(Theme.bodyBold, Theme.fs.sm, Theme:Flags(""))
        text:SetTextColor(1, 1, 1, 1)
        text:SetShadowColor(0, 0, 0, 0.9)
        text:SetShadowOffset(1, -1)
        text:SetJustifyV("MIDDLE")
        text:ClearAllPoints()
        text:SetHeight(36)
        text:SetPoint("LEFT", f.Item, "RIGHT", 10, 0)
        -- The name ends before the amount, if there is one.
        local shown = isWidget(count) and count:IsShown()
        if ns.IsPlain(shown) and shown then
            text:SetPoint("RIGHT", count, "LEFT", -8, 0)
        else
            text:SetPoint("RIGHT", p.card, "RIGHT", -12, 0)
        end
    end
    quality(f, p)
end
LS.Row = row
function LS.RowState(f) return rows[f] end  -- tests

local function window(win)
    for _, k in ipairs(WINDOW_ART) do Skin.Hide(win[k]) end
    Parts.ScrollBar(win.ScrollBar)
    local box, close = win.ScrollBox, win.ClosePanelButton
    -- Blizzard's close button as a small plate over the right end of the first row.
    if CS.Free(close) and PS.Once(close) then
        Parts.Close(close)
        Theme:Plate(close, { radius = R.control, grad = Theme.grad.lift1, ring = C.hairStrong, keepRing = true })
        close:SetSize(20, 20)
        close:ClearAllPoints()
        close:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", -6, -2)
    end
    if PS.Once(box) then
        for _, get in ipairs({ "GetUpperShadowTexture", "GetLowerShadowTexture" }) do
            if type(box[get]) == "function" then Skin.Hide(box[get](box)) end
        end
    end
end

function LS.Paint()
    local win = rawget(_G, "LootFrame")
    if not isWidget(win) then return end
    if LS.window then window(win) end
    if LS.rows then PS.Rows(win.ScrollBox, row, "Loot") end
end

local EVENTS = { "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_SLOT_CHANGED" }
LS.watch = PS.Watcher("Loot", function() LS.Paint() end, EVENTS)
function LS.IsOn() return LS.window == true or LS.rows == true end

local function start(part)
    local win = rawget(_G, "LootFrame")
    if not isWidget(win) or not isWidget(win.ScrollBox) then return end
    LS[part] = true
    LS.Paint()
    LS.watch.Attach(win)
end

Skin:Register("LootFrame", "Blizzard_UIPanels_Game", function() start("window") end)
Skin:Register("Loot", "Blizzard_UIPanels_Game", function() start("rows") end)
