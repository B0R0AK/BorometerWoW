local _, ns = ...
local L = ns.L

-- Beside each equipment slot of the character tab: item name, item level, enchant and low durability.
-- Also what the gear's tooltips tell (enchant, repair cost). An own frame over the slots; the slots are
-- protected (the game blocks addon changes to them in combat), so they are only read and anchored to.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain  -- false for a "secret value" (data the game hides from addons in combat)
local SL = ns.CharacterSlots

local I = {}
ns.CharacterInfo = I

local LEFT = { Head = 1, Neck = 2, Shoulder = 3, Back = 15, Chest = 5, Shirt = 4, Tabard = 19, Wrist = 9 }
local RIGHT = { Hands = 10, Waist = 6, Legs = 7, Feet = 8, Finger0 = 11, Finger1 = 12, Trinket0 = 13, Trinket1 = 14 }
I.LEFT, I.RIGHT = LEFT, RIGHT
I.SIDE = {}  -- slot id -> true for the slots that carry a label
for _, id in pairs(LEFT) do I.SIDE[id] = true end
for _, id in pairs(RIGHT) do I.SIDE[id] = true end

local NAME_WIDTH = 104
local ENCHANT = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemEnchantmentPermanent or 15

-- { name, enchant, repair } of a worn slot; read again only when the item or its durability changed.
local cache = {}
function I.SlotData(id)
    local link = type(GetInventoryItemLink) == "function" and GetInventoryItemLink("player", id)
    if not IsPlain(link) or type(link) ~= "string" then
        cache[id] = nil
        return nil
    end
    local _, cur = SL.DurabilityOf(id)
    local key = link .. tostring(cur)
    local c = cache[id]
    if c and c.key == key then return c end
    c = { key = key, name = link:match("%[(.-)%]") }
    local api = rawget(_G, "C_TooltipInfo")
    local ok, data = pcall(function() return api and api.GetInventoryItem and api.GetInventoryItem("player", id) end)
    if ok and IsPlain(data) and type(data) == "table" then
        local cost = data.repairCost
        if IsPlain(cost) and type(cost) == "number" and cost > 0 then c.repair = cost end
        for _, line in ipairs(type(data.lines) == "table" and data.lines or {}) do
            local text = line.type == ENCHANT and line.leftText
            -- "Enchanted: +8 Intellect" reads shorter without its first word.
            if IsPlain(text) and type(text) == "string" then c.enchant = text:gsub("^[^:]+:%s*", "") end
        end
    end
    cache[id] = c
    return c
end

-- Repair cost of all worn gear in copper; nil when nothing is damaged.
function I.RepairCost()
    local sum = 0
    for id = 1, 19 do
        local d = I.SlotData(id)
        if d and d.repair then sum = sum + d.repair end
    end
    return sum > 0 and sum or nil
end

local frame
local labels = {}

local function label(id, slot, right)
    local l = labels[id]
    if l then return l end
    local side, other, x = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT", right and -7 or 7
    l = {}
    l.name = Theme:Text(frame, 11, C.text, "labelBold")
    l.name:SetPoint("TOP" .. side, slot, "TOP" .. other, x, -3)
    l.name:SetWidth(NAME_WIDTH)
    l.name:SetJustifyH(side)
    l.level = Theme:Text(frame, 12, C.gold, "value")
    l.level:SetPoint("BOTTOM" .. side, slot, "BOTTOM" .. other, x, 3)
    l.extra = Theme:Text(frame, 10, C.dim, "hint")
    l.extra:SetPoint(side, l.level, other, right and -6 or 6, 0)
    l.extra:SetWidth(NAME_WIDTH - 22)
    l.extra:SetJustifyH(side)
    labels[id] = l
    return l
end
function I.Label(id) return labels[id] end  -- tests

local function percent(p) return ("%d\194\160%%"):format(math.floor(p * 100 + 0.5)) end

local function row(name, id, right, average, o)
    local slot = rawget(_G, "Character" .. name .. "Slot")
    if not isWidget(slot) then return end
    local l = label(id, slot, right)
    local d = I.SlotData(id)
    if not d then
        l.name:SetText(L("leer"))
        l.name:SetTextColor(C.dimmer[1], C.dimmer[2], C.dimmer[3], 1)
        l.level:SetText("")
        l.extra:SetText("")
        return
    end
    local quality = GetInventoryItemQuality("player", id)
    local q = IsPlain(quality) and type(quality) == "number" and quality >= 2
        and type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
    local ink = C.inkSoft
    l.name:SetText(d.name or "")
    if q then l.name:SetTextColor(q.r, q.g, q.b, 1) else l.name:SetTextColor(ink[1], ink[2], ink[3], 1) end
    local level = o.itemLevel and SL.ItemLevel("player", id)
    level = IsPlain(level) and type(level) == "number" and level > 1 and math.floor(level) or nil
    l.level:SetText(level and tostring(level) or "")
    -- Clearly under the average of the worn gear: amber instead of gold.
    local low = level and average and level < average - math.max(3, average * 0.1)
    local lc = low and C.amber or C.gold
    l.level:SetTextColor(lc[1], lc[2], lc[3], 1)
    l.low = low and true or false  -- tests
    local extra = o.enchants ~= false and d.enchant or nil
    local p = SL.DurabilityOf(id)
    if SL.DurabilityState(p) then extra = (extra and extra .. "  " or "") .. percent(p) end
    l.extra:SetText(extra or "")
end

function I.Paint(doll)
    local o = SL.Config()
    -- In the look "Bühne" and in the rebuilt layout the name comes with the tooltip.
    I.active = o.names ~= false and not o.stage and not SL.Rebuilt()
    if not I.active then
        if frame then frame:Hide() end
        return
    end
    if not frame then
        local items = rawget(_G, "PaperDollItemsFrame")
        local parent = isWidget(items) and items or doll
        frame = CreateFrame("Frame", nil, parent)
        frame:SetAllPoints(parent)
        local level = type(parent.GetFrameLevel) == "function" and parent:GetFrameLevel()
        frame:SetFrameLevel((type(level) == "number" and level or 100) + 5)
        I.frame = frame
    end
    frame:Show()
    local average = ns.CharacterExtras.AverageItemLevel()
    for name, id in pairs(LEFT) do row(name, id, false, average, o) end
    for name, id in pairs(RIGHT) do row(name, id, true, average, o) end
end
