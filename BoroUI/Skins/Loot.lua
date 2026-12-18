local _, ns = ...

-- The loot window: "LootFrame" is the window, "Loot" its rows (symbol box with quality ring).
-- No hook, no script and no field on Blizzard's frames.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local LS = {}
ns.LootSkin = LS

local rows = setmetatable({}, { __mode = "k" })  -- row -> { slot = plate }
local ART = { "NameFrame", "BorderFrame", "QualityStripe", "PushedNameFrame" }

local function quality(row, p)
    if not p.slot then return end
    local r, g, b
    if isWidget(row.NameFrame) and type(row.NameFrame.GetVertexColor) == "function" then
        r, g, b = row.NameFrame:GetVertexColor()
    end
    -- Common white reads as "no quality": the quiet ring then.
    local stroke = Skin.QualityAsStroke()
    if ns.IsPlain(r) and ns.IsPlain(g) and ns.IsPlain(b) and not (r > 0.95 and g > 0.95 and b > 0.95) then
        p.slot:SetRing(stroke and C.hairStrong or { r, g, b, 1 })
        Skin.QualityStroke(row.Item, stroke and { r, g, b } or nil)
        p.quality = true
    else
        p.slot:SetRing(C.hairStrong)
        Skin.QualityStroke(row.Item, nil)
        p.quality = false
    end
end

local function row(f)
    if not isWidget(f) or not isWidget(f.Item) then return end  -- the empty base element has no item
    local p = rows[f]
    if not p then
        p = {}
        rows[f] = p
        for _, k in ipairs(ART) do Skin.Hide(f[k]) end
        if CS.IsTexture(f.HighlightNameFrame) then Parts.Wash(f.HighlightNameFrame, 1) end
        p.slot = Skin.ItemSlot(f.Item) or Skin.slotPlates[f.Item]
        Skin.Hide(f.Item.IconBorder)
        Skin.Font(f.QualityText, "hint", C.dim)
    end
    -- Blizzard colours the name with SetVertexColor (quality), so the text colour stays white.
    local text = f.Text
    if isWidget(text) and type(text.SetFont) == "function" then
        text:SetFont(Theme.bodyBold, Theme.fs.sm, Theme:Flags(""))
        text:SetTextColor(1, 1, 1, 1)
        text:SetShadowColor(0, 0, 0, 0.9)
        text:SetShadowOffset(1, -1)
    end
    quality(f, p)
end
LS.Row = row
function LS.RowState(f) return rows[f] end  -- tests

local function window(win)
    CS.Window(win, "LootFrame")
    local close = win.ClosePanelButton
    if CS.Free(close) and PS.Once(close) then Parts.Close(close) end
    Parts.ScrollBar(win.ScrollBar)
    local box = win.ScrollBox
    if isWidget(box) and PS.Once(box) then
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
