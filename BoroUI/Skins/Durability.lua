local _, ns = ...
local L = ns.L

-- Equipment durability (DurabilityFrame): a figure made of small rounded fields, one or two per
-- slot; beside it the worst percent, the name of that slot and how many more are damaged. No background.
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
-- Per slot its number on the character and the global that holds its name.
local PLACE = { Head = 1, Shoulders = 3, Chest = 5, Waist = 6, Legs = 7, Feet = 8, Wrists = 9, Hands = 10,
    Weapon = 16, Shield = 17, Ranged = 18 }
local NAME = { Head = "HEADSLOT", Shoulders = "SHOULDERSLOT", Chest = "CHESTSLOT", Waist = "WAISTSLOT",
    Legs = "LEGSSLOT", Feet = "FEETSLOT", Wrists = "WRISTSLOT", Hands = "HANDSSLOT", Weapon = "MAINHANDSLOT",
    Shield = "SECONDARYHANDSLOT", Ranged = "RANGEDSLOT" }
-- The figure is drawn twice as large and scaled to half: that halves the corners too, so they fit
-- the small fields. Per slot its fields as { x, y, w, h } from the figure's top left.
local FIGURE_W, FIGURE_H, SCALE = 152, 176, 0.5
local FIELDS = {
    Head = { { 60, 0, 32, 28 } },
    Shoulders = { { 24, 32, 24, 18 }, { 104, 32, 24, 18 } },
    Chest = { { 52, 32, 48, 46 } },
    Wrists = { { 24, 54, 24, 24 }, { 104, 54, 24, 24 } },
    Hands = { { 24, 82, 24, 16 }, { 104, 82, 24, 16 } },
    Waist = { { 52, 82, 48, 14 } },
    Legs = { { 52, 100, 22, 52 }, { 78, 100, 22, 52 } },
    Feet = { { 48, 156, 26, 18 }, { 78, 156, 26, 18 } },
    Weapon = { { 0, 38, 14, 88 } },
    Shield = { { 136, 32, 16, 46 } },
    Ranged = { { 136, 82, 16, 60 } },
}
local GAP = 10  -- between figure and text
local EVENTS = { "UPDATE_INVENTORY_ALERTS", "UPDATE_INVENTORY_DURABILITY", "PLAYER_ENTERING_WORLD" }

local card, figure, fields, lead, name, more
local state = {}  -- slot -> last painted status
local textSide

-- Durability of one place as a share; nil without a number, false when the number is a secret
-- value (the game shows it but does not let addons calculate with it).
local function share(place)
    if type(GetInventoryItemDurability) ~= "function" then return nil end
    local cur, max = GetInventoryItemDurability(place)
    if ns.IsSecret(cur) or ns.IsSecret(max) then return false end
    if type(cur) == "number" and type(max) == "number" and max > 0 then return cur / max end
    return nil
end

-- 0 fine, 1 damaged, 2 broken (GetInventoryAlertStatus); anything else counts as fine.
local function status(index)
    if type(GetInventoryAlertStatus) ~= "function" then return 0 end
    local s = GetInventoryAlertStatus(index)
    if IsPlain(s) and (s == 1 or s == 2) then return s end
    return 0
end

local function paintField(plate, s)
    if s == 0 then
        plate:SetFill(C.pitch, 0.7)  -- a dark shape that reads on any ground
        plate:SetRing(C.dim, 0.6)
    else
        local c = s == 2 and C.danger or C.amber
        plate:SetFill(c)
        plate:SetRing(c)
    end
end

-- The text stands on the side with more room: left of the figure in the right half of the screen.
local function placeText()
    local x, mid = card:GetCenter(), UIParent:GetCenter()
    local left = not (IsPlain(x) and IsPlain(mid) and x and mid
        and x * card:GetEffectiveScale() < mid * UIParent:GetEffectiveScale())
    local side = left and "LEFT" or "RIGHT"
    if side == textSide then return end
    textSide = side
    local near = left and "RIGHT" or "LEFT"  -- the edge of the text that faces the figure
    figure:ClearAllPoints()
    figure:SetPoint("TOP" .. near, card, "TOP" .. near, 0, -6 / SCALE)
    lead:ClearAllPoints()
    lead:SetPoint("TOP" .. near, figure, "TOP" .. side, left and -GAP or GAP, -14)
    name:ClearAllPoints()
    name:SetPoint("TOP" .. near, lead, "BOTTOM" .. near, 0, -2)
    more:ClearAllPoints()
    more:SetPoint("TOP" .. near, name, "BOTTOM" .. near, 0, -3)
end

local function paint()
    if not card then return end
    placeText()
    local count, worst, slotOfWorst, unknown = 0, nil, nil, false
    for index, slot in ipairs(D.SLOTS) do
        local s = status(index)
        if state[slot] ~= s then
            state[slot] = s
            for _, plate in ipairs(fields[slot]) do paintField(plate, s) end
        end
        if s > 0 then
            count = count + 1
            local p = share(PLACE[slot])
            if p == nil and s == 2 then p = 0 end  -- broken, and the game names no number
            if not p then
                unknown = true
            elseif not worst or p < worst then
                worst, slotOfWorst = p, slot
            end
        end
    end
    -- With one number missing nobody knows which is the worst: then only the figure speaks.
    local known = worst ~= nil and not unknown
    lead:SetShown(known)
    name:SetShown(known)
    more:SetShown(known and count > 1)
    if not known then return end
    lead:SetText(Theme.Pct(worst))
    name:SetText(rawget(_G, NAME[slotOfWorst]) or "")
    if count == 2 then
        more:SetText(L("1 weiteres beschädigt"))
    elseif count > 2 then
        more:SetText(L("%d weitere beschädigt"):format(count - 1))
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
    figure:SetSize(FIGURE_W, FIGURE_H)
    figure:SetScale(SCALE)
    fields = {}
    for _, slot in ipairs(D.SLOTS) do
        fields[slot] = {}
        for i, b in ipairs(FIELDS[slot]) do
            local plate = Theme:Plate(figure, { radius = Theme.radius.control, keepRing = true })
            plate:Box(figure, b[1], -b[2], b[1] + b[3] - FIGURE_W, FIGURE_H - b[2] - b[4])
            paintField(plate, 0)
            fields[slot][i] = plate
        end
    end
    lead = text(card, Theme.display, Theme.fs.x2, C.gold)
    name = text(card, Theme.body, Theme.fs.sm, C.text)
    more = text(card, Theme.body, Theme.fs.xs, C.dim)
    card.searchText = L("Haltbarkeit")
    card:SetScript("OnShow", onShow)
    card:SetScript("OnHide", onHide)
end
function D.Parts() return card, fields, { lead = lead, name = name, more = more, figure = figure } end  -- tests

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
