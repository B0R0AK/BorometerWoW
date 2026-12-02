local _, ns = ...
local L = ns.L

-- What BoroUI adds to the character tab (wish 02.12.2026: "Funktionen die Sinn ergeben"):
--   * the head: the average item level, large and quiet, and the durability of all worn gear.
--     Forever's stats list has no item level row (Camelot/PaperDollFrameConstants.lua lists
--     general, attributes, weapons, modifiers, defence), so the head is the one place for it.
--     Blizzard's own number is shown (GetAverageItemLevel), nothing is computed from the slots.
--   * the set bar: the saved equipment sets (C_EquipmentSet) as small icons under the weapons, a
--     click equips, the worn set carries the gold ring.
-- Everything here is BoroUI's own frames (children of PaperDollLevelInfo and PaperDollItemsFrame,
-- plain frames Blizzard shows for the character and hides for the pet), unprotected, so they may
-- change in combat. Equipping is not tried in combat: the client refuses armour there anyway and
-- a half-swapped set helps nobody.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain
local SL = ns.CharacterSlots

local X = {}
ns.CharacterExtras = X

local SIZE, GAP = 22, 4
local head, bar
local buttons = {}

local function message(text)
    local f = rawget(_G, "UIErrorsFrame")
    if isWidget(f) and type(f.AddMessage) == "function" then f:AddMessage(text, 1, 0.1, 0.1, 1) end
    X.lastMessage = text  -- tests
end

-- Blizzard's average, as its own item level row shows it: the worn gear, rounded down.
function X.AverageItemLevel()
    if type(GetAverageItemLevel) ~= "function" then return nil end
    local overall, equipped = GetAverageItemLevel()
    if not IsPlain(equipped) or type(equipped) ~= "number" then return nil end
    local floor = C_PaperDollInfo and C_PaperDollInfo.GetMinItemLevel and C_PaperDollInfo.GetMinItemLevel()
    if IsPlain(floor) and type(floor) == "number" and floor > equipped then equipped = floor end
    if equipped <= 0 then return nil end
    return math.floor(equipped), IsPlain(overall) and type(overall) == "number" and math.floor(overall) or nil
end

local function percent(p) return ("%d\194\160%%"):format(math.floor(p * 100 + 0.5)) end

local function buildHead(parent, strip)
    local h = CreateFrame("Frame", nil, parent)
    -- Dropped with Blizzard's level line (CharacterDoll.lua): the row read as slipped upwards.
    local drop = (ns.CharacterSkin and ns.CharacterSkin.HEAD_DROP) or -7
    h:SetPoint("TOPLEFT", strip, "TOPLEFT", 0, drop + 2)
    h:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT", 0, drop + 2)
    h.level = Theme:Text(h, Theme.fs.xl, C.gold, "section")
    h.level:SetPoint("LEFT", h, "LEFT", 24, -1)
    h.levelLabel = Theme:Text(h, nil, C.dimmer, "hint")
    h.levelLabel:SetPoint("LEFT", h.level, "RIGHT", 5, -2)
    h.levelLabel:SetText(L("GS"))
    h.dura = Theme:Text(h, nil, C.inkSoft, "headline")
    h.dura:SetPoint("RIGHT", h, "RIGHT", -42, -1)
    h.duraLabel = Theme:Text(h, nil, C.dimmer, "hint")
    h.duraLabel:SetPoint("RIGHT", h.dura, "LEFT", -5, -1)
    h.duraLabel:SetText(L("Haltbarkeit"))
    -- The item level explains itself under the pointer (worn and best in the bags).
    local hit = CreateFrame("Frame", nil, h)
    hit:SetPoint("TOPLEFT", h, "TOPLEFT", 16, 0)
    hit:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 16, 0)
    hit:SetWidth(90)
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", function(self)
        local worn, overall = X.AverageItemLevel()
        if not worn or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText(L("Durchschnittliche Gegenstandsstufe"), C.text[1], C.text[2], C.text[3])
        GameTooltip:AddLine(L("Angelegt: %d"):format(worn), C.inkSoft[1], C.inkSoft[2], C.inkSoft[3])
        if overall and overall ~= worn then
            GameTooltip:AddLine(L("Mit dem Besten aus den Taschen: %d"):format(overall), C.dim[1], C.dim[2], C.dim[3])
        end
        GameTooltip:Show()
    end)
    hit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    h.hit = hit
    return h
end

local function paintHead(doll)
    local strip = doll.TopBackgroundStripHost
    local o = SL.Config()
    if not head then
        if not isWidget(strip) then return end
        local info = rawget(_G, "PaperDollLevelInfo")
        head = buildHead(isWidget(info) and info or doll, strip)
        X.head = head
    end
    local worn = o.average and X.AverageItemLevel()
    head.level:SetText(worn and tostring(worn) or "")
    head.levelLabel:SetShown(worn and true or false)
    head.hit:SetShown(worn and true or false)
    local total, low = nil, nil
    if o.average and o.durability ~= "off" then total, low = SL.Durability() end
    head.dura:SetText(total and percent(total) or "")
    head.duraLabel:SetShown(total and true or false)
    if total then
        -- Red when a piece is about to break, however the rest stands.
        local ink = (low and low < SL.ALARM) and C.neg or C.inkSoft
        head.dura:SetTextColor(ink[1], ink[2], ink[3], 1)
    end
end

-- Equipment sets -------------------------------------------------------------------------------
function X.SetsAvailable()
    local api = rawget(_G, "C_EquipmentSet")
    if type(api) ~= "table" or type(api.GetEquipmentSetIDs) ~= "function" or type(api.UseEquipmentSet) ~= "function" then
        return false
    end
    if type(api.CanUseEquipmentSets) == "function" and api.CanUseEquipmentSets() == false then return false end
    return true
end

-- { id, name, icon, worn } per saved set, in the client's order.
function X.Sets()
    local out = {}
    if not X.SetsAvailable() then return out end
    for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
        local name, icon, setID, worn = C_EquipmentSet.GetEquipmentSetInfo(id)
        if IsPlain(name) and type(name) == "string" then
            out[#out + 1] = { id = setID or id, name = name, icon = icon, worn = worn == true }
        end
    end
    return out
end

-- Equips a set like Blizzard's own "Equip" button (EquipmentManager_EquipSet), but never in combat.
function X.UseSet(id)
    if not X.SetsAvailable() or id == nil then return false end
    if InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player")) then
        message(L("Ausrüstungssets lassen sich im Kampf nicht wechseln."))
        return false
    end
    local locked = C_EquipmentSet.EquipmentSetContainsLockedItems and C_EquipmentSet.EquipmentSetContainsLockedItems(id)
    if locked or (UnitCastingInfo and UnitCastingInfo("player")) then
        message(rawget(_G, "ERR_CLIENT_LOCKED_OUT") or L("Das geht gerade nicht."))
        return false
    end
    C_EquipmentSet.UseEquipmentSet(id)
    return true
end

local function setButton(i)
    local b = buttons[i]
    if b then return b end
    b = CreateFrame("Button", nil, bar)
    b:SetSize(SIZE, SIZE)
    b.plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(Theme.bar)
    hl:SetAllPoints(b)
    hl:SetVertexColor(C.pickWash[1], C.pickWash[2], C.pickWash[3], 0.3)
    b:SetScript("OnClick", function(self) if X.UseSet(self.setID) then ns.CharacterSkin.Later() end end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.setName or "", C.text[1], C.text[2], C.text[3])
        local hint = self.worn and L("Angelegt") or (InCombatLockdown() and L("Im Kampf nicht möglich") or L("Klicken zum Anlegen"))
        GameTooltip:AddLine(hint, C.dim[1], C.dim[2], C.dim[3])
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    buttons[i] = b
    return b
end

local function paintSets(win, doll)
    local o = SL.Config()
    local sets = o.setBar and X.Sets() or {}
    if #sets == 0 then
        if bar then bar:Hide() end
        return
    end
    if not bar then
        local items = rawget(_G, "PaperDollItemsFrame")
        bar = CreateFrame("Frame", nil, isWidget(items) and items or doll)
        bar:SetHeight(SIZE)
        local left = isWidget(win.LeftPaneHost) and win.LeftPaneHost or doll
        bar:SetPoint("BOTTOM", left, "BOTTOM", 0, 5)
        bar.name = Theme:Text(bar, nil, C.dimmer, "hint")
        bar.name:SetPoint("LEFT", bar, "RIGHT", 8, 0)
        bar.name:SetJustifyH("LEFT")
        X.bar = bar
    end
    local width = #sets * SIZE + (#sets - 1) * GAP
    bar:SetWidth(width)
    bar.name:SetWidth(math.max(40, 190 - width / 2))
    local combat = InCombatLockdown() and true or false
    local wornName
    for i, set in ipairs(sets) do
        local b = setButton(i)
        b.setID, b.setName, b.worn = set.id, set.name, set.worn
        b.icon:SetTexture(set.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        b.icon:SetDesaturated(combat)
        b:SetAlpha(combat and 0.55 or 1)
        b.plate:SetRing(set.worn and C.gold or C.hairStrong)   -- gold marks the choice
        b:ClearAllPoints()
        b:SetPoint("LEFT", bar, "LEFT", (i - 1) * (SIZE + GAP), 0)
        b:Show()
        if set.worn then wornName = set.name end
    end
    for i = #sets + 1, #buttons do buttons[i]:Hide() end
    bar.name:SetText(wornName or "")
    bar:Show()
end
function X.Buttons() return buttons end  -- tests

function X.Paint(win, doll)
    paintHead(doll)
    paintSets(win, doll)
    SL.Refresh("player")  -- durability and levels follow the gear events of the open window
end
