local _, ns = ...

-- Quality ring, item level and durability on equipment slots (character and inspect window).
-- Slots are protected ItemButtons: own regions only, no field or script; post-hooks on Blizzard's global update functions.
-- Item values are checked with ns.IsPlain before any arithmetic.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain

local SL = {}
ns.CharacterSlots = SL

-- stage: the look "Bühne" (no ring, a quality bar under the symbol, the level on it, no names beside it).
-- durability = "low" | "always" | "off"; names: item name and level beside the slot; tabs = "bottom" | "side".
-- rebuilt: Forever's character tab in BoroUI's own layout (Skins/CharacterBuild.lua).
ns.Config:Register("character", { qualityRing = true, itemLevel = true, durability = "low", durabilityLow = 0.5,
    average = true, setBar = true, inspect = true, textEdge = "all", names = true, enchants = true,
    tabs = "bottom", statsBar = false, stage = true, rebuilt = true })
local function cfg() return ns.Config:Get("character") end
SL.Config = cfg

-- The rebuilt layout is on: only with the skin of Forever's window.
function SL.Rebuilt()
    return cfg().rebuilt ~= false and ns.CharacterSkin ~= nil and ns.CharacterSkin.on == true
end

SL.LOW, SL.ALARM = 0.5, 0.2  -- default threshold; under ALARM the trace turns red and shows a number

SL.NAMES = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist",
    "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged", "Ammo" }

local units = setmetatable({}, { __mode = "k" })  -- slot button -> "player" | "inspect"
local deco = setmetatable({}, { __mode = "k" })   -- slot button -> { level, track, fill, pct }
local qualityColors = {}

-- An equipment slot? The bag bar's buttons run through the same update function and are not.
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

-- The look "Bühne": no coloured ring, a short bar in the quality colour under the symbol.
local function qualityBar(button, quality, on)
    local d = deco[button]
    local q = on and IsPlain(quality) and type(quality) == "number" and quality >= 1
        and type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
    if not q then
        if d.bar then d.bar:Hide() end
        return
    end
    if not d.bar then
        d.bar = button:CreateTexture(nil, "OVERLAY")
        d.bar:SetTexture(Theme.bar)
        d.bar:SetHeight(2)
        d.bar:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 5, -3)
        d.bar:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", -5, -3)
    end
    d.bar:SetVertexColor(q.r, q.g, q.b, 1)
    d.bar:Show()
end

-- A dark field under the level, so the number reads on any symbol.
local function levelField(button, fs, on)
    local d = deco[button]
    if not on then
        if d.field then d.field:Hide() end
        return
    end
    if not d.field then
        d.field = button:CreateTexture(nil, "OVERLAY", nil, 4)
        d.field:SetTexture(Theme.bar)
        d.field:SetVertexColor(0, 0, 0, 0.78)
        d.field:SetPoint("TOPLEFT", fs, "TOPLEFT", -3, 2)
        d.field:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 2, -2)
    end
    d.field:Show()
end

-- Item level of the player's slot or of an inspected unit's slot (nil while not loaded).
-- The location of a worn slot is made once and kept.
local slotLocations = {}
local function itemLevel(unit, id)
    if id < 1 then return nil end  -- the ammo slot (0) has no item level
    if unit == "player" then
        if not (GetInventoryItemID and GetInventoryItemID("player", id) and ItemLocation and C_Item and C_Item.GetCurrentItemLevel) then return nil end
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

SL.ItemLevel = itemLevel

-- Share of durability left, 0..1; nil without durability.
function SL.DurabilityOf(id)
    if type(GetInventoryItemDurability) ~= "function" then return nil end
    local cur, max = GetInventoryItemDurability(id)
    if not (IsPlain(cur) and IsPlain(max)) or type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then return nil end
    return cur / max, cur, max
end

-- All worn gear together and the weakest piece.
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

-- A fine trace along the foot of the slot; under 20 % red with the number.
local function durability(button, id, off)
    local d = deco[button]
    local p = SL.DurabilityOf(id)
    local state = not off and SL.DurabilityState(p)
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
    -- The rebuilt layout keeps the ring in the quality colour; level and durability of the side slots stand beside them.
    local rebuilt = unit == "player" and SL.Rebuilt()
    local stage = o.stage and unit == "player" and not rebuilt
    ring(button, quality, on and o.qualityRing and not stage)
    if stage and isWidget(button.IconBorder) then button.IconBorder:SetAlpha(0) end
    qualityBar(button, quality, stage)
    local fs = number(button, "level", "BOTTOMRIGHT", -2, unit == "player" and 5 or 2)
    local level = who and on and o.itemLevel and itemLevel(who, id)
    -- With the labels beside the slots the number moves there.
    local info = ns.CharacterInfo
    local beside = unit == "player" and info and info.SIDE[id] and (rebuilt or info.active)
    if beside then level = nil end
    local dark = stage or rebuilt
    edge(fs, dark and C.gold or C.lite)
    local shown = IsPlain(level) and type(level) == "number" and level > 1
    fs:SetText(shown and tostring(math.floor(level)) or "")
    levelField(button, fs, dark and shown)
    if unit == "player" then durability(button, id, rebuilt and beside) end
end

-- Makes a button an equipment slot of `unit` ("player" or "inspect").
function SL.Adopt(button, unit)
    if not isWidget(button) then return end
    units[button] = unit or "player"
    deco[button] = deco[button] or {}
    Skin.ItemSlot(button)
    SL.Update(button)
end

function SL.Deco(button) return deco[button] end   -- tests

-- Every adopted slot again.
function SL.Refresh(unit)
    for button, u in pairs(units) do
        if not unit or u == unit then ns.Debug.Guard("Skin:CharacterSlots", SL.Update, button) end
    end
end

-- For the options page and older callers: slots skinned with Skin.ItemSlot count too.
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
