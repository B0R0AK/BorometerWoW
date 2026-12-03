local _, ns = ...
local L = ns.L

-- Equipment durability (DurabilityFrame): a card with a block figure and the lowest durability.
-- Taint: nothing written into Blizzard's table, no script, no hook.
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
-- The block figure, 38 x 44: per slot its blocks as { x, y, w, h } from the figure's top left.
local FIGURE_W, FIGURE_H = 38, 44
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

local card, pct, blocks, plate
local state = {}  -- slot -> last painted status

local function lowest()
    if type(GetInventoryItemDurability) ~= "function" then return nil end
    local low
    for slot = 1, 19 do
        local cur, max = GetInventoryItemDurability(slot)
        if IsPlain(cur) and IsPlain(max) and type(cur) == "number" and type(max) == "number" and max > 0 then
            local p = cur / max
            if not low or p < low then low = p end
        end
    end
    return low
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
    return C.dim, 0.3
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
    local low = lowest()
    local text = low and ("%d\194\160%%"):format(math.floor(low * 100 + 0.5)) or ""
    if text ~= state.text then
        state.text = text
        pct:SetText(text)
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

local function build(f)
    card = CreateFrame("Frame", nil, f)
    card:SetAllPoints(f)
    card:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
    plate = Theme:Plate(card, { radius = Theme.radius.nest, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true,
        keepRing = true, alpha = 0.92 })
    local figure = CreateFrame("Frame", nil, card)
    figure:SetSize(FIGURE_W, FIGURE_H)
    figure:SetPoint("TOP", card, "TOP", 0, -6)
    blocks = {}
    for _, slot in ipairs(D.SLOTS) do
        blocks[slot] = {}
        for i, b in ipairs(BLOCKS[slot]) do
            local t = figure:CreateTexture(nil, "ARTWORK")
            t:SetTexture(Theme.bar)
            t:SetSize(b[3], b[4])
            t:SetPoint("TOPLEFT", figure, "TOPLEFT", b[1], -b[2])
            blocks[slot][i] = t
        end
    end
    pct = card:CreateFontString(nil, "OVERLAY")
    pct:SetFont(Theme.display, 13, Theme:Flags(""))
    pct:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
    pct:SetPoint("BOTTOM", card, "BOTTOM", 0, 5)
    card.searchText = L("Haltbarkeit")
    card:SetScript("OnShow", onShow)
    card:SetScript("OnHide", onHide)
end
function D.Parts() return card, blocks, pct, plate end  -- tests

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
