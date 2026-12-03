local _, ns = ...

-- What BoroUI shows on an equipment slot of the character window and of the inspect window:
-- quality ring, item level, durability. Frame names follow the Forever client
-- (Blizzard_UIPanels_Game/Camelot/PaperDollFrame.xml, Blizzard_InspectUI/Camelot).
--
-- The slots are Blizzard's ItemButtons; their clicks use and swap gear (protected actions). So
-- nothing is written into their tables and none of their scripts is touched: plates, texts and
-- the durability trace are regions of BoroUI on the button, all references live in weak tables
-- here. The only hooks are post-hooks on Blizzard's global update functions
-- (PaperDollItemSlotButton_Update, InspectPaperDollItemSlotButton_Update).
-- Item APIs return plain values; they are still checked with ns.IsPlain before any arithmetic.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain

local SL = {}
ns.CharacterSlots = SL

-- qualityRing, itemLevel: 30.11.2026. Added 02.12.2026 (additive): durability = "low" (only under
-- durabilityLow) | "always" | "off"; average (item level and durability in the head); setBar;
-- inspect (ring and level in the inspect window); textEdge (outline of the numbers on the slots).
ns.Config:Register("character", { qualityRing = true, itemLevel = true, durability = "low", durabilityLow = 0.5,
    average = true, setBar = true, inspect = true, textEdge = "all" })
local function cfg() return ns.Config:Get("character") end
SL.Config = cfg

SL.LOW, SL.ALARM = 0.5, 0.2  -- default threshold; under ALARM the trace turns red and shows a number

SL.NAMES = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist",
    "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged", "Ammo" }

local units = setmetatable({}, { __mode = "k" })  -- slot button -> "player" | "inspect"
local deco = setmetatable({}, { __mode = "k" })   -- slot button -> { level, track, fill, pct }
local qualityColors = {}

-- An equipment slot of the character window. The bag bar's buttons run through the same update
-- function of Blizzard (MainMenuBarBagButtons.lua calls PaperDollItemSlotButton_Update) and are
-- named Character*Bag*Slot: they are no equipment (reported 02.12.2026: bags with ring and level).
local function isEquipment(button)
    if not isWidget(button) then return false end
    if units[button] then return true end
    local name = type(button.GetName) == "function" and button:GetName()
    return type(name) == "string" and name:find("^Character") ~= nil and name:find("Slot$") ~= nil
        and name:find("Bag") == nil
end
SL.IsEquipment = isEquipment

local function number(button, key, point, x, y)
    local d = deco[button]
    if d[key] then return d[key] end
    local fs = Theme:Text(button, Theme.fs.micro, C.lite, "value")
    fs:SetDrawLayer("OVERLAY", 7)
    fs:SetPoint(point, x, y)
    d[key] = fs
    return fs
end

local function edge(fs, color)
    local key = cfg().textEdge
    Theme:ApplyOutline(fs, Theme.display, Theme.fs.micro, key ~= "all" and key or nil, "OUTLINE", 1)
    fs:SetTextColor(color[1], color[2], color[3], 1)
end

local function ring(button, quality, on)
    local plate = Skin.slotPlates[button]
    if isWidget(button.IconBorder) then button.IconBorder:SetAlpha(on and 0 or 1) end
    if not plate then return end
    local color = C.hairStrong
    local q = on and IsPlain(quality) and type(quality) == "number" and quality >= 2
        and type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
    if q then
        color = qualityColors[quality]
        if not color then
            color = { q.r, q.g, q.b, 1 }
            qualityColors[quality] = color
        end
    end
    plate:SetRing(color)
end

-- Item level of the player's own slot (the item as it is worn) or of an inspected unit's slot
-- (from the link; nil while the client has not loaded the item yet).
-- The location of a worn slot is made once per slot and kept (BoroUI's own table; it names the
-- slot, not the item in it): the levels are read with every paint of the open window, and every
-- click paints (performance review 03.12.2026).
local slotLocations = {}
local function itemLevel(unit, id)
    if id < 1 then return nil end  -- the ammo slot (0) has no item level
    if unit == "player" then
        if not (GetInventoryItemID("player", id) and ItemLocation and C_Item and C_Item.GetCurrentItemLevel) then return nil end
        local loc = slotLocations[id]
        if not loc then
            loc = ItemLocation:CreateFromEquipmentSlot(id)
            slotLocations[id] = loc
        end
        if loc and C_Item.DoesItemExist(loc) then return C_Item.GetCurrentItemLevel(loc) end
        return nil
    end
    local link = type(GetInventoryItemLink) == "function" and GetInventoryItemLink(unit, id)
    if not IsPlain(link) or type(link) ~= "string" then return nil end
    if C_Item and C_Item.GetDetailedItemLevelInfo then return (C_Item.GetDetailedItemLevelInfo(link)) end
    return nil
end

-- Share of the durability left, 0..1; nil for a slot without durability (or an empty one).
function SL.DurabilityOf(id)
    if type(GetInventoryItemDurability) ~= "function" then return nil end
    local cur, max = GetInventoryItemDurability(id)
    if not (IsPlain(cur) and IsPlain(max)) or type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then return nil end
    return cur / max, cur, max
end

-- All worn gear together (sum of points left / sum of points) and the weakest piece.
function SL.Durability()
    local sumCur, sumMax, low = 0, 0, nil
    for id = 1, 19 do
        local p, cur, max = SL.DurabilityOf(id)
        if p then
            sumCur, sumMax = sumCur + cur, sumMax + max
            if not low or p < low then low = p end
        end
    end
    if sumMax <= 0 then return nil end
    return sumCur / sumMax, low
end

-- "show", "alarm" or nil for a share p under the settings.
function SL.DurabilityState(p)
    local o = cfg()
    if not p or o.durability == "off" then return nil end
    if p < SL.ALARM then return "alarm" end
    if o.durability == "always" or p < (tonumber(o.durabilityLow) or SL.LOW) then return "show" end
    return nil
end

-- A fine trace along the foot of the slot; under 20 % red, with the number in the top corner.
local function durability(button, id)
    local d = deco[button]
    local p = SL.DurabilityOf(id)
    local state = SL.DurabilityState(p)
    if not state then
        if d.track then d.track:Hide() d.fill:Hide() end
        if d.pct then d.pct:SetText("") end
        return
    end
    if not d.track then
        d.track = button:CreateTexture(nil, "OVERLAY", nil, 5)
        d.track:SetTexture(Theme.bar)
        d.track:SetVertexColor(0, 0, 0, 0.7)
        d.track:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 2, 2)
        d.track:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
        d.track:SetHeight(2)
        d.fill = button:CreateTexture(nil, "OVERLAY", nil, 6)
        d.fill:SetTexture(Theme.bar)
        d.fill:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 2, 2)
        d.fill:SetHeight(2)
    end
    local w = button:GetWidth()
    w = (IsPlain(w) and type(w) == "number" and w > 8) and w or 37
    local color = state == "alarm" and C.neg or C.amber
    d.fill:SetVertexColor(color[1], color[2], color[3], 1)
    d.fill:SetWidth(math.max(1, (w - 4) * p))
    d.track:Show()
    d.fill:Show()
    local pct = number(button, "pct", "TOPLEFT", 2, -2)
    edge(pct, C.neg)
    pct:SetText(state == "alarm" and ("%d\194\160%%"):format(math.floor(p * 100 + 0.5)) or "")
    d.share, d.state = p, state  -- tests
end

function SL.Update(button)
    if not isEquipment(button) then return end
    local unit = units[button] or "player"
    local o = cfg()
    local id = button:GetID()
    if not IsPlain(id) or type(id) ~= "number" then return end
    deco[button] = deco[button] or {}
    local who = unit == "inspect" and SL.InspectUnit and SL.InspectUnit() or (unit == "player" and "player" or nil)
    local on = unit == "player" or o.inspect
    local quality = who and on and GetInventoryItemQuality(who, id)
    ring(button, quality, on and o.qualityRing)
    local fs = number(button, "level", "BOTTOMRIGHT", -2, unit == "player" and 5 or 2)
    local level = who and on and o.itemLevel and itemLevel(who, id)
    edge(fs, C.lite)
    fs:SetText(IsPlain(level) and type(level) == "number" and level > 1 and tostring(math.floor(level)) or "")
    if unit == "player" then durability(button, id) end
end

-- Makes a button an equipment slot of `unit` ("player" or "inspect") and gives it BoroUI's box.
function SL.Adopt(button, unit)
    if not isWidget(button) then return end
    units[button] = unit or "player"
    deco[button] = deco[button] or {}
    Skin.ItemSlot(button)
    SL.Update(button)
end

function SL.Deco(button) return deco[button] end   -- tests

-- Every adopted slot again (settings changed, durability event, inspect data arrived).
function SL.Refresh(unit)
    for button, u in pairs(units) do
        if not unit or u == unit then ns.Debug.Guard("Skin:CharacterSlots", SL.Update, button) end
    end
end

-- Kept for the options page and older callers: slots skinned with Skin.ItemSlot that are
-- equipment by their name count too.
function Skin.ApplyCharacter()
    for button in pairs(Skin.slotPlates) do
        if isEquipment(button) then
            units[button] = units[button] or "player"
            ns.Debug.Guard("Skin:CharacterSlots", SL.Update, button)
        end
    end
    if ns.CharacterSkin and ns.CharacterSkin.Refresh then ns.CharacterSkin.Refresh() end
end

local hooked = {}
function SL.Hook(name)
    if hooked[name] or type(rawget(_G, name)) ~= "function" then return end
    hooked[name] = true
    hooksecurefunc(name, function(button) ns.Debug.Guard("Skin:CharacterSlots", SL.Update, button) end)
end
