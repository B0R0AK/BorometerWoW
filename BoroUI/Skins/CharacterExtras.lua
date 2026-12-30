local _, ns = ...
local L = ns.L

-- BoroUI's additions to the character tab: item level, durability and repair cost in the head, the equipment set bar.
-- Own unprotected frames, may change in combat; equipping is never tried in combat.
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

-- Blizzard's average item level of the worn gear, rounded down.
function X.AverageItemLevel()
    if type(GetAverageItemLevel) ~= "function" then return nil end
    local overall, equipped = GetAverageItemLevel()
    if not IsPlain(equipped) or type(equipped) ~= "number" then return nil end
    local floor = C_PaperDollInfo and C_PaperDollInfo.GetMinItemLevel and C_PaperDollInfo.GetMinItemLevel()
    if IsPlain(floor) and type(floor) == "number" and floor > equipped then equipped = floor end
    if equipped <= 0 then return nil end
    return math.floor(equipped), IsPlain(overall) and type(overall) == "number" and math.floor(overall) or nil, equipped
end

local function percent(p) return ("%d\194\160%%"):format(math.floor(p * 100 + 0.5)) end

-- Copper as "1g 20s": the two biggest parts.
local function money(copper)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. (rawget(_G, "GOLD_AMOUNT_SYMBOL") or "g") end
    if s > 0 then parts[#parts + 1] = s .. (rawget(_G, "SILVER_AMOUNT_SYMBOL") or "s") end
    if c > 0 and #parts < 2 then parts[#parts + 1] = c .. (rawget(_G, "COPPER_AMOUNT_SYMBOL") or "c") end
    return (parts[1] or "0") .. (parts[2] and " " .. parts[2] or "")
end
X.Money = money
X.Percent = percent

-- A small field in the head: quiet label, value in Anton.
local function chip(h, text, ink)
    local c = CreateFrame("Frame", nil, h)
    c:SetHeight(24)
    Theme:Plate(c, { radius = Theme.radius.control, fill = C.well, ring = C.hair })
    c.label = Theme:Text(c, nil, C.dimmer, "hint")
    c.label:SetPoint("LEFT", c, "LEFT", 8, 0)
    c.label:SetText(text)
    c.value = Theme:Text(c, nil, ink, "headline")
    c.value:SetPoint("LEFT", c.label, "RIGHT", 6, -1)
    return c
end

-- Tooltip of the average item level: worn, and with the best from the bags.
function X.LevelTip(self)
    local worn, overall = X.AverageItemLevel()
    if not worn or not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetText(L("Durchschnittliche Gegenstandsstufe"), C.text[1], C.text[2], C.text[3])
    GameTooltip:AddLine(L("Angelegt: %d"):format(worn), C.inkSoft[1], C.inkSoft[2], C.inkSoft[3])
    if overall and overall ~= worn then
        GameTooltip:AddLine(L("Mit dem Besten aus den Taschen: %d"):format(overall), C.dim[1], C.dim[2], C.dim[3])
    end
    GameTooltip:Show()
end

-- "Plakat": the average item level large in the window's head. Its tooltip hangs on a frame of BoroUI's over
-- the number, above Blizzard's title strip (that one takes the mouse for dragging).
local hit
function X.HeadLevel(win, h)
    if not h or not h.Number then return end
    local _, _, exact = X.AverageItemLevel()
    if not SL.Config().average then exact = nil end
    -- One decimal, cut off like Blizzard's whole number.
    h:Number(exact and ("%.1f"):format(math.floor(exact * 10) / 10), L("Gegenstandsstufe"))
    if not h.number then return end
    if not hit then
        hit = CreateFrame("Frame", nil, win)
        hit:EnableMouse(true)
        hit:SetScript("OnEnter", X.LevelTip)
        hit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        X.headHit = hit  -- tests
    end
    hit:SetAllPoints(h.number)
    local strip = win.TitleContainer
    local level = (isWidget(strip) and type(strip.GetFrameLevel) == "function" and strip or win):GetFrameLevel()
    hit:SetFrameLevel((IsPlain(level) and type(level) == "number" and level or 1) + 10)
    hit:SetShown(exact ~= nil)
end

local function buildHead(parent, strip)
    local h = CreateFrame("Frame", nil, parent)
    local drop = (ns.CharacterSkin and ns.CharacterSkin.HEAD_DROP) or -7
    h:SetPoint("TOPLEFT", strip, "TOPLEFT", 0, drop + 2)
    h:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT", 0, drop + 2)
    h.chips = { chip(h, L("GS"), C.gold), chip(h, L("Haltbarkeit"), C.inkSoft), chip(h, L("Reparatur"), C.inkSoft) }
    h.level, h.levelLabel = h.chips[1].value, h.chips[1].label
    h.dura, h.duraLabel = h.chips[2].value, h.chips[2].label
    h.repair = h.chips[3].value
    -- Tooltip of the item level (worn and best in the bags).
    local hit = h.chips[1]
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", X.LevelTip)
    hit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    h.hit = hit
    return h
end

-- Shown fields in a row from the left, each as wide as its texts.
local function layoutHead(h)
    local prev
    for _, c in ipairs(h.chips) do
        local on = (c.value:GetText() or "") ~= ""
        c:SetShown(on)
        if on then
            local lw, vw = c.label:GetStringWidth(), c.value:GetStringWidth()
            c:SetWidth((type(lw) == "number" and lw or 40) + (type(vw) == "number" and vw or 30) + 22)
            c:ClearAllPoints()
            if prev then c:SetPoint("LEFT", prev, "RIGHT", 6, 0) else c:SetPoint("LEFT", h, "LEFT", 14, 0) end
            prev = c
        end
    end
end

local function paintHead(doll)
    local strip = doll.TopBackgroundStripHost
    local o = SL.Config()
    -- The rebuilt layout shows these values on the stage and in the stats column.
    if SL.Rebuilt() then
        if head then head:Hide() end
        return
    end
    if head then head:Show() end
    if not head then
        if not isWidget(strip) then return end
        local info = rawget(_G, "PaperDollLevelInfo")
        head = buildHead(isWidget(info) and info or doll, strip)
        X.head = head
    end
    local worn = o.average and not Theme:Poster() and X.AverageItemLevel()  -- "Plakat": it stands in the window's head
    head.level:SetText(worn and tostring(worn) or "")
    local total, low = nil, nil
    if o.average and o.durability ~= "off" then total, low = SL.Durability() end
    head.dura:SetText(total and percent(total) or "")
    if total then
        -- Red when a piece is about to break, however the rest stands.
        local ink = (low and low < SL.ALARM) and C.neg or C.inkSoft
        head.dura:SetTextColor(ink[1], ink[2], ink[3], 1)
    end
    local cost = o.average and ns.CharacterInfo and ns.CharacterInfo.RepairCost()
    head.repair:SetText(cost and money(cost) or "")
    layoutHead(head)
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

-- Equips a set like Blizzard's "Equip" button, but never in combat.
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

-- A new set from the worn gear, named "Set 3"; Blizzard's set list renames it.
function X.NewSet()
    if not X.SetsAvailable() or type(C_EquipmentSet.CreateEquipmentSet) ~= "function" then return false end
    if InCombatLockdown() then
        message(L("Ausrüstungssets lassen sich im Kampf nicht wechseln."))
        return false
    end
    local icon = type(GetInventoryItemTexture) == "function"
        and (GetInventoryItemTexture("player", 16) or GetInventoryItemTexture("player", 5))
    C_EquipmentSet.CreateEquipmentSet(L("Set %d"):format(#X.Sets() + 1), IsPlain(icon) and icon or 134400)
    return true
end

-- Writes the worn gear into an existing set.
function X.SaveSet(id)
    if not X.SetsAvailable() or id == nil or type(C_EquipmentSet.SaveEquipmentSet) ~= "function" then return false end
    if InCombatLockdown() then return false end
    C_EquipmentSet.SaveEquipmentSet(id)
    return true
end

local function setButton(i)
    local b = buttons[i]
    if b then return b end
    b = CreateFrame("Button", nil, bar)
    b:SetSize(SIZE, SIZE)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(SIZE, SIZE)
    b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
    ns.TexCoord(b.icon, 0.08, 0.92, 0.08, 0.92)
    b.label = Theme:Text(b, nil, C.dim, "label")
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(Theme.bar)
    hl:SetAllPoints(b)
    hl:SetVertexColor(C.pickWash[1], C.pickWash[2], C.pickWash[3], 0.3)
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if IsShiftKeyDown() and X.SaveSet(self.setID) then ns.CharacterSkin.Later() end
            return
        end
        if X.UseSet(self.setID) then ns.CharacterSkin.Later() end
    end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.setName or "", C.text[1], C.text[2], C.text[3])
        local hint = self.worn and L("Angelegt") or (InCombatLockdown() and L("Im Kampf nicht möglich") or L("Klicken zum Anlegen"))
        GameTooltip:AddLine(hint, C.dim[1], C.dim[2], C.dim[3])
        GameTooltip:AddLine(L("Umschalt-Rechtsklick: die angelegte Ausrüstung in diesem Set speichern"), C.dimmer[1], C.dimmer[2], C.dimmer[3])
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    buttons[i] = b
    return b
end

local MAX_BAR = 360  -- wider than this, the names go and only the icons stay

local function paintSets(win, doll)
    local o = SL.Config()
    local sets = (o.setBar and X.SetsAvailable()) and X.Sets() or nil
    if not sets then
        if bar then bar:Hide() end
        return
    end
    if not bar then
        local items = rawget(_G, "PaperDollItemsFrame")
        bar = CreateFrame("Frame", nil, isWidget(items) and items or doll)
        bar:SetHeight(SIZE)
        local left = isWidget(win.LeftPaneHost) and win.LeftPaneHost or doll
        bar:SetPoint("BOTTOM", left, "BOTTOM", 0, 5)
        -- "+": the worn gear as a new set.
        local add = CreateFrame("Button", nil, bar)
        add:SetSize(SIZE, SIZE)
        Theme:Plate(add, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
        add.text = Theme:Text(add, nil, C.dim, "labelBold")
        add.text:SetPoint("CENTER", add, "CENTER", 0, 0)
        add.text:SetText("+")
        add:SetScript("OnClick", function() if X.NewSet() then ns.CharacterSkin.Later() end end)
        add:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L("Angelegte Ausrüstung als neues Set speichern"), C.text[1], C.text[2], C.text[3])
            GameTooltip:Show()
        end)
        add:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        bar.add = add
        X.bar = bar
    end
    local combat = InCombatLockdown() and true or false
    -- First the widths with names; too wide, the names go.
    local widths, total = {}, SIZE
    for i, set in ipairs(sets) do
        local b = setButton(i)
        b.label:SetText(set.name)
        local w = b.label:GetStringWidth()
        widths[i] = SIZE + 6 + (type(w) == "number" and w or 40) + 8
        total = total + widths[i] + GAP
    end
    local named = total <= MAX_BAR
    local x = 0
    for i, set in ipairs(sets) do
        local b = buttons[i]
        b.setID, b.setName, b.worn = set.id, set.name, set.worn
        b.icon:SetTexture(set.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        b.icon:SetDesaturated(combat)
        b:SetAlpha(combat and 0.55 or 1)
        b.plate:SetRing(set.worn and C.gold or C.hairStrong)   -- gold marks the choice
        local ink = set.worn and C.text or C.dim
        b.label:SetTextColor(ink[1], ink[2], ink[3], 1)
        b.label:SetShown(named)
        b:SetWidth(named and widths[i] or SIZE)
        b:ClearAllPoints()
        b:SetPoint("LEFT", bar, "LEFT", x, 0)
        b:Show()
        x = x + (named and widths[i] or SIZE) + GAP
    end
    for i = #sets + 1, #buttons do buttons[i]:Hide() end
    bar.add:ClearAllPoints()
    bar.add:SetPoint("LEFT", bar, "LEFT", x, 0)
    bar.add:SetAlpha(combat and 0.55 or 1)
    bar:SetWidth(x + SIZE)
    bar:Show()
end
function X.Buttons() return buttons end  -- tests

function X.Paint(win, doll)
    paintHead(doll)
    paintSets(win, doll)
    if ns.CharacterInfo then ns.CharacterInfo.Paint(doll) end
    SL.Refresh("player")  -- durability and levels follow the gear events of the open window
end
