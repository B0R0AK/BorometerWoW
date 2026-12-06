local _, ns = ...
local L = ns.L

-- Equipment durability (DurabilityFrame): a block figure and, beside it, the weakest damaged
-- pieces with name, percent and a small bar. No background.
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
-- The block figure, 38 x 44 drawn at ZOOM: per slot its blocks as { x, y, w, h } from the figure's top left.
local FIGURE_W, FIGURE_H, ZOOM = 38, 44, 1.25
-- The list: at most ROWS pieces, each ROW_W wide and ROW_H high.
local ROWS, ROW_W, ROW_H = 3, 84, 19
-- Per slot: the number of its place on the character (for GetInventoryItemDurability), the game's
-- own name for it, and BoroUI's name when the game has none.
local PLACE = {
    Head = { 1, "HEADSLOT", "Kopf" }, Shoulders = { 3, "SHOULDERSLOT", "Schultern" }, Chest = { 5, "CHESTSLOT", "Brust" },
    Waist = { 6, "WAISTSLOT", "Taille" }, Legs = { 7, "LEGSSLOT", "Beine" }, Feet = { 8, "FEETSLOT", "Füße" },
    Wrists = { 9, "WRISTSLOT", "Handgelenke" }, Hands = { 10, "HANDSSLOT", "Hände" },
    Weapon = { 16, "MAINHANDSLOT", "Waffe" }, Shield = { 17, "SECONDARYHANDSLOT", "Schildhand" },
    Ranged = { 18, "RANGEDSLOT", "Distanz" },
}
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

local card, figure, blocks, rows, more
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
    -- The list: every damaged piece, the weakest first. A broken piece without a number counts as 0.
    local list = {}
    for index, slot in ipairs(D.SLOTS) do
        local s = state[slot]
        local p = share(PLACE[slot][1]) or (s == 2 and 0 or nil)
        if s > 0 and p then list[#list + 1] = { slot = slot, p = p, s = s } end
    end
    table.sort(list, function(a, b)
        if a.p ~= b.p then return a.p < b.p end
        return a.slot < b.slot
    end)
    -- The list stands on the side with more room: left of the figure on the right half of the screen.
    local x, sw = card:GetCenter(), UIParent:GetWidth()
    local scale, uiScale = card:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local right = false
    if IsPlain(x) and x and sw and IsPlain(scale) and scale and uiScale and uiScale > 0 then
        right = x * scale / uiScale < sw / 2
    end
    for i, row in ipairs(rows) do
        local e = list[i]
        row:SetShown(e ~= nil)
        if e then
            row:ClearAllPoints()
            if right then
                row:SetPoint("TOPLEFT", figure, "TOPRIGHT", 8, -(i - 1) * ROW_H)
            else
                row:SetPoint("TOPRIGHT", figure, "TOPLEFT", -8, -(i - 1) * ROW_H)
            end
            local name = PLACE[e.slot]
            row.name:SetText(type(_G[name[2]]) == "string" and _G[name[2]] or L(name[3]))
            row.pct:SetText(("%d\194\160%%"):format(math.floor(e.p * 100 + 0.5)))
            local c = ink(e.s)
            row.fill:SetVertexColor(c[1], c[2], c[3], 1)
            row.fill:SetWidth(math.max(0.01, ROW_W * e.p))
            row.fill:SetShown(e.p > 0)
        end
    end
    more:SetShown(#list > ROWS)
    if #list > ROWS then
        more:SetText("+" .. (#list - ROWS))
        more:ClearAllPoints()
        more:SetPoint("TOPRIGHT", rows[ROWS], "BOTTOMRIGHT", 0, -2)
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
    rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Frame", nil, card)
        row:SetSize(ROW_W, ROW_H)
        row.name = text(row, Theme.bodyBold, 11, C.text)
        row.name:SetPoint("TOPLEFT")
        row.pct = text(row, Theme.display, 12, C.gold)
        row.pct:SetPoint("TOPRIGHT")
        row.lane = row:CreateTexture(nil, "BACKGROUND")
        row.lane:SetTexture(Theme.bar)
        row.lane:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.85)
        row.lane:SetSize(ROW_W, 3)
        row.lane:SetPoint("BOTTOMLEFT", 0, 2)
        row.fill = row:CreateTexture(nil, "ARTWORK")
        row.fill:SetTexture(Theme.bar)
        row.fill:SetHeight(3)
        row.fill:SetPoint("BOTTOMLEFT", 0, 2)
        row:Hide()
        rows[i] = row
    end
    more = text(card, Theme.bodyBold, 10, C.dim)
    more:Hide()
    card.searchText = L("Haltbarkeit")
    card:SetScript("OnShow", onShow)
    card:SetScript("OnHide", onHide)
end
function D.Parts() return card, blocks, rows, more end  -- tests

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
