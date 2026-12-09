local _, ns = ...
local L = ns.L

-- Equipment durability (DurabilityFrame): a block figure; every damaged piece carries its
-- percent on a thin line beside the figure. No list, no background.
-- Taint (code that touched Blizzard's data loses the right to do protected things): nothing
-- written into Blizzard's table, no script, no hook.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain

local D = {}
ns.DurabilitySkin = D

-- INVENTORY_ALERT_STATUS_SLOTS (DurabilityFrame.lua): the index GetInventoryAlertStatus takes.
D.SLOTS = { "Head", "Shoulders", "Chest", "Waist", "Legs", "Feet", "Wrists", "Hands", "Weapon", "Shield", "Ranged" }
local PIECES = { "Head", "Shoulders", "Chest", "Waist", "Legs", "Feet", "Wrists", "Hands", "Weapon", "Shield",
    "OffWeapon", "Ranged" }
-- The block figure, 38 x 44 drawn at ZOOM: per slot its blocks as { x, y, w, h } from the figure's top left.
local FIGURE_W, FIGURE_H, ZOOM = 38, 44, 2
-- Per slot the number of its place on the character (for GetInventoryItemDurability).
local PLACE = { Head = 1, Shoulders = 3, Chest = 5, Waist = 6, Legs = 7, Feet = 8, Wrists = 9, Hands = 10,
    Weapon = 16, Shield = 17, Ranged = 18 }
-- Per slot where its percent stands: the side of the figure and the height from the figure's top.
-- Chosen by hand so that no two numbers on one side touch.
local MARK = {
    Shoulders = { "LEFT", 19 }, Chest = { "LEFT", 33 }, Weapon = { "LEFT", 47 }, Legs = { "LEFT", 66 }, Feet = { "LEFT", 82 },
    Head = { "RIGHT", 7 }, Shield = { "RIGHT", 20 }, Wrists = { "RIGHT", 31 }, Hands = { "RIGHT", 42 },
    Waist = { "RIGHT", 53 }, Ranged = { "RIGHT", 67 },
}
-- The number starts GAP beside the figure; its line ends 3 before it.
local GAP = 9
local BLOCKS = {
    Head = { { 15, 0, 8, 7 } },
    Shoulders = { { 8, 8, 22, 3 } },
    Chest = { { 13, 12, 12, 10 } },
    Wrists = { { 8, 12, 4, 7 }, { 26, 12, 4, 7 } },
    Hands = { { 8, 20, 4, 4 }, { 26, 20, 4, 4 } },
    Waist = { { 13, 23, 12, 3 } },
    Legs = { { 13, 27, 5, 11 }, { 20, 27, 5, 11 } },
    Feet = { { 11, 39, 7, 4 }, { 20, 39, 7, 4 } },
    Weapon = { { 1, 8, 3, 24 } },
    Shield = { { 33, 8, 5, 12 } },
    Ranged = { { 34, 22, 3, 16 } },
}
local EVENTS = { "UPDATE_INVENTORY_ALERTS", "UPDATE_INVENTORY_DURABILITY", "PLAYER_ENTERING_WORLD" }

local card, figure, blocks, marks
local state = {}  -- slot -> last painted status

-- Durability of one place as a share, nil when the game does not tell.
local function share(place)
    if type(GetInventoryItemDurability) ~= "function" then return nil end
    local cur, max = GetInventoryItemDurability(place)
    if IsPlain(cur) and IsPlain(max) and type(cur) == "number" and type(max) == "number" and max > 0 then
        return cur / max
    end
    return nil
end

-- 0 fine, 1 damaged, 2 broken (GetInventoryAlertStatus); anything else counts as fine.
local function status(index)
    if type(GetInventoryAlertStatus) ~= "function" then return 0 end
    local s = GetInventoryAlertStatus(index)
    if IsPlain(s) and (s == 1 or s == 2) then return s end
    return 0
end

local function ink(s)
    if s == 2 then return C.danger, 1 end
    if s == 1 then return C.amber, 1 end
    return C.pitch, 0.7  -- at rest a dark shape that reads on any ground
end

local function paint()
    if not card then return end
    for index, slot in ipairs(D.SLOTS) do
        local s = status(index)
        if state[slot] ~= s then
            state[slot] = s
            local c, a = ink(s)
            for _, t in ipairs(blocks[slot]) do t:SetVertexColor(c[1], c[2], c[3], a) end
        end
    end
    -- A damaged piece shows its percent. A broken piece without a number counts as 0.
    for _, slot in ipairs(D.SLOTS) do
        local s, mark = state[slot], marks[slot]
        local p = s > 0 and (share(PLACE[slot]) or (s == 2 and 0 or nil))
        mark.text:SetShown(p and true or false)
        mark.shade:SetShown(p and true or false)
        mark.line:SetShown(p and true or false)
        if p then mark.text:SetText(("%d\194\160%%"):format(math.floor(p * 100 + 0.5))) end
    end
end
D.Paint = paint  -- tests

local owner = ns.Perf.Tag({}, "Skins")
local pending, open = false, false
local function now()
    pending = false
    if open then ns.Debug.Guard("Skin:Durability", paint) end
end
local function later()
    if pending or not open then return end
    pending = true
    C_Timer.After(0, now)
end
local function onShow()
    ns.Debug.Guard("Skin:Durability", paint)
    if open then return end
    open = true
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, owner, later) end
    later()  -- once more after Blizzard's own SetAlerts
end
local function onHide()
    open = false
    ns.Events:UnregisterAll(owner)
end

-- A line of text without a background: outlined, so it reads on any ground.
local function text(parent, file, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    Theme:ApplyOutline(fs, file, size, "outline")
    fs:SetTextColor(color[1], color[2], color[3])
    return fs
end

local function build(f)
    card = CreateFrame("Frame", nil, f)
    card:SetAllPoints(f)
    figure = CreateFrame("Frame", nil, card)
    figure:SetSize(FIGURE_W * ZOOM, FIGURE_H * ZOOM)
    figure:SetPoint("TOP", card, "TOP", 0, -6)
    blocks = {}
    for _, slot in ipairs(D.SLOTS) do
        blocks[slot] = {}
        for i, b in ipairs(BLOCKS[slot]) do
            local t = figure:CreateTexture(nil, "ARTWORK")
            t:SetTexture(Theme.bar)
            t:SetSize(b[3] * ZOOM, b[4] * ZOOM)
            t:SetPoint("TOPLEFT", figure, "TOPLEFT", b[1] * ZOOM, -b[2] * ZOOM)
            blocks[slot][i] = t
        end
    end
    marks = {}
    for _, slot in ipairs(D.SLOTS) do
        local side, y = MARK[slot][1], MARK[slot][2]
        local left = side == "LEFT"
        -- The line runs from the outer edge of the slot's block on that side to just before the number.
        local edge = left and FIGURE_W or 0
        for _, b in ipairs(BLOCKS[slot]) do
            edge = left and math.min(edge, b[1]) or math.max(edge, b[1] + b[3])
        end
        local length = (left and edge or FIGURE_W - edge) * ZOOM + GAP - 3
        local mark = { text = text(card, Theme.display, 11, C.gold) }
        mark.text:SetPoint(left and "RIGHT" or "LEFT", figure, left and "TOPLEFT" or "TOPRIGHT", left and -GAP or GAP, -y)
        -- A dark line under the light one, so it reads on any ground.
        for key, thick in pairs({ shade = 3, line = 1 }) do
            local t = figure:CreateTexture(nil, "OVERLAY", nil, key == "line" and 2 or 1)
            t:SetTexture(Theme.bar)
            local c = key == "line" and C.dim or C.pitch
            t:SetVertexColor(c[1], c[2], c[3], key == "line" and 1 or 0.9)
            t:SetSize(length, thick)
            t:SetPoint(left and "RIGHT" or "LEFT", figure, left and "TOPLEFT" or "TOPRIGHT",
                left and edge * ZOOM or (edge - FIGURE_W) * ZOOM, -y)
            t:Hide()
            mark[key] = t
        end
        mark.text:Hide()
        marks[slot] = mark
    end
    card.searchText = L("Haltbarkeit")
    card:SetScript("OnShow", onShow)
    card:SetScript("OnHide", onHide)
end
function D.Parts() return card, blocks, marks end  -- tests

Skin:Register("Durability", "Blizzard_DurabilityFrame", function()
    local f = rawget(_G, "DurabilityFrame")
    if card or not isWidget(f) or (type(f.IsForbidden) == "function" and f:IsForbidden()) then return end
    -- Blizzard's figure: the pieces keep their size, colour and shown state, without a picture.
    for _, name in ipairs(PIECES) do
        local t = rawget(_G, "Durability" .. name)
        if isWidget(t) and type(t.SetTexture) == "function"
            and not (type(t.IsForbidden) == "function" and t:IsForbidden()) then
            t:SetTexture(nil)
        end
    end
    build(f)
    if type(f.IsVisible) == "function" and f:IsVisible() then onShow() end
end)
