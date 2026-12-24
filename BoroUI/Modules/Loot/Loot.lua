local _, ns = ...

-- BoroUI's own loot window: every item is a plate of its own over the world, no window around them.
-- Blizzard's LootFrame stays untouched but no longer hears the loot events, so it never opens.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

local M = {}
ns.Loot = M

local WIDTH, ROW, GAP, ICON = 220, 43, 5, 37
local QUIET = { "LOOT_OPENED", "LOOT_CLOSED" }
local frame, pool
local rows = {}  -- loot slot -> row

local function slotType(slot)
    local kind = GetLootSlotType(slot)
    -- A secret value (one addons may show but not compare) counts as an item.
    return ns.IsPlain(kind) and kind or 1
end

local function tip(row)
    local kind = slotType(row.slot)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if kind == 3 then GameTooltip:SetLootCurrency(row.slot) elseif kind == 1 then GameTooltip:SetLootItem(row.slot) end
    GameTooltip:Show()
end

-- Shift-click puts the link into the chat, as in Blizzard's window; a plain click loots.
local function click(row)
    if IsModifiedClick() then
        HandleModifiedItemClick(GetLootSlotLink(row.slot))
    else
        LootSlot(row.slot)
    end
end

local function makeRow()
    local row = CreateFrame("Button", nil, frame)
    row:SetSize(WIDTH, ROW)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.plate = Theme:Plate(row, { radius = R.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    -- The game shows the HIGHLIGHT layer only while the mouse is on the button.
    row.hover = Theme:Plate(row, { layer = "HIGHLIGHT", radius = R.popover, fill = C.pitch, alpha = 0, ring = C.gold,
        keepRing = true, grain = false })
    row.box = CreateFrame("Frame", nil, row)
    row.box:SetSize(ICON, ICON)
    row.box:SetPoint("LEFT", 5, 0)
    row.slotPlate = Theme:Plate(row.box, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
    row.icon = row.box:CreateTexture(nil, "ARTWORK")
    row.icon:SetAllPoints(row.box)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.quest = row.box:CreateTexture(nil, "OVERLAY")
    row.quest:SetAllPoints(row.box)
    row.count = Theme:Display(row, "headline", C.gold)
    row.count:SetPoint("RIGHT", -12, 0)
    row.name = row:CreateFontString(nil, "OVERLAY")
    Theme:SetRole(row.name, "labelBold")
    row.name:SetJustifyH("LEFT")
    row.name:SetJustifyV("MIDDLE")
    row.name:SetHeight(36)
    row:SetScript("OnClick", click)
    row:SetScript("OnEnter", tip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

local function fill(row)
    local slot = row.slot
    local texture, name, count, currency, quality, locked, questItem, questID, active = GetLootSlotInfo(slot)
    -- A currency arrives as a container; Blizzard's helper turns it into name, picture and amount.
    local util = rawget(_G, "CurrencyContainerUtil")
    if ns.IsPlain(currency) and util and util.GetCurrencyContainerInfo then
        name, texture, count, quality = util.GetCurrencyContainerInfo(currency, count, name, texture, quality)
    end
    local money = slotType(slot) == 2
    -- Money comes as one line per coin.
    if money and type(name) == "string" and ns.IsPlain(name) then name = name:gsub("\n", ", ") end
    row.icon:SetTexture(texture)
    row.name:SetText(name)

    local many = ns.IsPlain(count) and count > 1
    row.count:SetShown(many)
    if many then row.count:SetText(count) end
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", row.box, "RIGHT", 10, 0)
    if many then
        row.name:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
    else
        row.name:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    end

    -- Common white reads as "no quality": the quiet ring and BoroUI's ink then.
    local q = ns.IsPlain(quality) and quality > 1 and type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
    local color = q and { q.r, q.g, q.b, 1 } or nil
    local stroke = Skin.QualityAsStroke()
    row.slotPlate:SetRing(not stroke and color or C.hairStrong)
    Skin.QualityStroke(row.box, stroke and color or nil)
    local ink = color or (money and C.gold or C.text)
    row.name:SetTextColor(ink[1], ink[2], ink[3], 1)

    -- An item somebody else is looting: Blizzard shows its picture in red.
    local tint = ns.IsPlain(locked) and locked and C.danger or C.inkHi
    row.icon:SetVertexColor(tint[1], tint[2], tint[3], 1)

    -- Quest marks as in Blizzard's window: "!" starts a quest, the border belongs to one.
    local starts = ns.IsPlain(questID) and not (ns.IsPlain(active) and active)
    local quest = starts or ns.IsPlain(questID) or (ns.IsPlain(questItem) and questItem)
    row.quest:SetShown(quest and true or false)
    if quest then row.quest:SetTexture(starts and TEXTURE_ITEM_QUEST_BANG or TEXTURE_ITEM_QUEST_BORDER) end
end

-- The player's place: at the mouse (Blizzard's own setting), on BoroUI's holder, or where Edit Mode
-- (Blizzard's layout editor) keeps Blizzard's window.
local function place()
    frame:ClearAllPoints()
    if ns.LootMouse.Get() then
        local x, y = GetCursorPosition()
        local s = frame:GetEffectiveScale()
        -- The first row under the pointer; never below the screen's lower edge.
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 24, math.max(y / s + ROW / 2, frame:GetHeight() + 8))
    elseif ns.Holder:IsHeld("loot") then
        frame:SetPoint("TOPLEFT", _G.BorometerHolder_loot, "TOPLEFT", 0, 0)
    else
        frame:SetPoint("TOPLEFT", LootFrame, "TOPLEFT", 0, 0)
    end
end

local function size(n)
    frame:SetSize(WIDTH, n * ROW + (n - 1) * GAP)
end

local function open(_, _, _, fromItem)
    pool:ReleaseAll()
    wipe(rows)
    local n = 0
    for slot = 1, GetNumLootItems() do
        if slotType(slot) ~= 0 then
            n = n + 1
            local row = pool:Acquire()
            row.slot = slot
            rows[slot] = row
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(n - 1) * (ROW + GAP))
            fill(row)
            row:Show()
        end
    end
    if n == 0 then
        frame:Hide()
        CloseLoot()
        return
    end
    size(n)
    place()
    frame:Show()
    if fromItem then
        PlaySound(SOUNDKIT.UI_CONTAINER_ITEM_OPEN)
    elseif IsFishingLoot() then
        PlaySound(SOUNDKIT.FISHING_REEL_IN)
    end
end

-- A looted row leaves a gap: the rows below must not jump under the pointer.
local function cleared(_, _, slot)
    local row = rows[slot]
    if not row then return end
    rows[slot] = nil
    pool:Release(row)
end

local function changed(_, _, slot)
    if rows[slot] then fill(rows[slot]) end
end

local function build()
    frame = CreateFrame("Frame", "BoroUILoot", UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:Hide()
    -- As tall as four rows until the first loot: the size of the handle in the move mode.
    size(4)
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
    -- Hidden by the close button, Escape or the end of the loot: the loot is given back to the game.
    frame:SetScript("OnHide", function() CloseLoot() end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BoroUILoot") end

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(20, 20)
    close:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -6, GAP)
    Theme:Plate(close, { radius = R.control, grad = Theme.grad.lift1, ring = C.hairStrong, keepRing = true })
    local sign = Theme:Text(close, Theme.fs.lg, C.dim, "label")
    sign:SetPoint("CENTER", 0, 1)
    sign:SetText("×")
    close:SetScript("OnEnter", function() sign:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 1) end)
    close:SetScript("OnLeave", function() sign:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1) end)
    close:SetScript("OnClick", function() frame:Hide() end)
    M.close = close

    pool = ns.Pool:New(makeRow, function(row)
        row:Hide()
        row.slot = nil
    end)
end

function M.Frame() return frame end
function M.Row(slot) return rows[slot] end  -- tests

-- Blizzard's window opens from these two events only. Taking them away writes no field and sets no
-- script, so nothing of Blizzard's gets "taint" (the mark the game puts on what addon code touched).
function M.Start()
    local win = rawget(_G, "LootFrame")
    if frame or not Skin.IsWidget(win) or (type(win.IsForbidden) == "function" and win:IsForbidden()) then return end
    for _, event in ipairs(QUIET) do win:UnregisterEvent(event) end
    build()
    ns.Events:Register("LOOT_OPENED", M, open)
    ns.Events:Register("LOOT_SLOT_CLEARED", M, cleared)
    ns.Events:Register("LOOT_SLOT_CHANGED", M, changed)
    ns.Events:Register("LOOT_CLOSED", M, function() frame:Hide() end)
end

-- The switch "Beute" of the skins turns the window on; off is Blizzard's window after /reload.
Skin:Register("LootFrame", "Blizzard_UIPanels_Game", M.Start)
