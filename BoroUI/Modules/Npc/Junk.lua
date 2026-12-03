local _, ns = ...
local L = ns.L

-- "Plunder verkaufen" at a merchant (wish 02.12.2026): grey items that have a vendor price.
--   * Never an item without a price, never a higher quality. The buyback stays Blizzard's (its
--     tab keeps the last twelve items sold).
--   * Blizzard's own function is preferred (C_MerchantFrame.SellAllJunkItems, where
--     IsSellAllJunkEnabled says the client offers it). Otherwise the items are sold one by one
--     with C_Container.UseContainerItem, one every INTERVAL seconds (a burst gets the client's
--     "internal bag error" and throttling), and the run stops when the merchant closes.
--   * Blizzard's button (MerchantSellAllJunkButton) is shown by Blizzard only where the client
--     offers the function; then it is skinned (Skins/Merchant.lua) and BoroUI shows no second
--     one. Else BoroUI's button stands where Blizzard would put its own, beside the repair buttons.
--   * Optional: sell when a merchant opens (off by default); count and sum into the chat.
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local N = ns.Npc

local J = {}
ns.Junk = J
J.INTERVAL = 0.15
J.LAST_BAG = 5  -- backpack 0, bags 1..4, reagent bag 5

local function isWidget(o) return type(o) == "table" end
local function plain(v, kind) return ns.IsPlain(v) and type(v) == kind end

-- The vendor price of one item of this link, or nil.
local function priceOf(link)
    if not (C_Item and C_Item.GetItemInfo) or link == nil then return nil end
    local price = select(11, C_Item.GetItemInfo(link))
    if plain(price, "number") and price > 0 then return price end
end

-- One bag slot as a sale { bag, slot, id, count, price } when it holds junk with a price.
local function junkAt(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if type(info) ~= "table" then return nil end
    local quality = info.quality
    if not plain(quality, "number") or quality ~= 0 then return nil end
    if info.hasNoValue == true or info.isLocked == true then return nil end
    local price = priceOf(info.hyperlink or info.itemID)
    if not price then return nil end
    local count = plain(info.stackCount, "number") and info.stackCount or 1
    return { bag = bag, slot = slot, id = info.itemID, count = count, price = price * count }
end

-- Every grey item with a price in the bags: the list and its sum in copper.
function J.Scan()
    local list, total = {}, 0
    if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return list, total end
    for bag = 0, J.LAST_BAG do
        local slots = C_Container.GetContainerNumSlots(bag)
        for slot = 1, plain(slots, "number") and slots or 0 do
            local sale = junkAt(bag, slot)
            if sale then
                list[#list + 1] = sale
                total = total + sale.price
            end
        end
    end
    return list, total
end

-- Is there anything to sell? Stops at the first find and builds no list (the button asks on every
-- bag update at the merchant).
function J.Any()
    if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return false end
    for bag = 0, J.LAST_BAG do
        local slots = C_Container.GetContainerNumSlots(bag)
        for slot = 1, plain(slots, "number") and slots or 0 do
            if junkAt(bag, slot) then return true end
        end
    end
    return false
end

local function report(count, sum, aborted)
    if not N.Cfg().junkReport or count == 0 then return end
    local text = aborted and L("Plunder verkauft (abgebrochen): %d für %s") or L("Plunder verkauft: %d für %s")
    N.Say(text:format(count, N.Money(sum)))
end

local run  -- the running one-by-one sale: { list, i, count, sum, task }

local function finish(aborted)
    local r = run
    if not r then return end
    run = nil
    ns.Scheduler:Cancel(r.task)
    report(r.count, r.sum, aborted)
end

local function step()
    local r = run
    if not r then return end
    if not J.open then return finish(true) end
    r.i = r.i + 1
    local sale = r.list[r.i]
    if not sale then return finish(false) end
    -- The slot may have changed since the scan (the player moved something): look again.
    local now = junkAt(sale.bag, sale.slot)
    if now and now.id == sale.id then
        C_Container.UseContainerItem(sale.bag, sale.slot)
        r.count = r.count + 1
        r.sum = r.sum + now.price
    end
    if r.i >= #r.list then finish(false) end
end

function J.IsRunning() return run ~= nil end

local function blizzardSells()
    local M = rawget(_G, "C_MerchantFrame")
    return type(M) == "table" and type(M.SellAllJunkItems) == "function" and type(M.IsSellAllJunkEnabled) == "function"
        and M.IsSellAllJunkEnabled() == true
end
J.BlizzardSells = blizzardSells

-- auto: called by "sell on open" (says nothing when there is no junk).
function J.Run(auto)
    if not J.open or run then return false end
    local list, total = J.Scan()
    if #list == 0 then
        if not auto then N.Say(L("Kein Plunder mit Verkaufswert in den Taschen.")) end
        return false
    end
    if blizzardSells() then
        C_MerchantFrame.SellAllJunkItems()
        report(#list, total, false)
        return true
    end
    if not (C_Container and C_Container.UseContainerItem) then return false end
    run = { list = list, i = 0, count = 0, sum = 0 }
    run.task = ns.Scheduler:Every(J.INTERVAL, step, J)
    return true
end

-- The button ---------------------------------------------------------------------------------
local button

local function tooltip(self)
    if not GameTooltip then return end
    local list, total = J.Scan()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L("Plunder verkaufen"))
    if #list > 0 then
        GameTooltip:AddLine(L("%d graue Gegenstände für %s"):format(#list, N.Money(total)), C.text[1], C.text[2], C.text[3])
    else
        GameTooltip:AddLine(L("Kein Plunder mit Verkaufswert in den Taschen."), C.dim[1], C.dim[2], C.dim[3])
    end
    GameTooltip:Show()
end

local function build(win)
    local b = CreateFrame("Button", "BoroUIJunkButton", win)
    b:SetSize(36, 36)
    b.plate = Theme:Plate(b, { radius = R.control, fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b)
    b.icon:SetAtlas("SpellIcon-256x256-SellJunk")
    b.wash = Theme:Plate(b, { radius = R.control, fill = C.pickWash, ring = false, base = 1 })
    b.wash:SetShown(false)
    b:SetScript("OnEnter", function(self) self.wash:SetShown(true) tooltip(self) end)
    b:SetScript("OnLeave", function(self) self.wash:SetShown(false) if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function() J.Run(false) end)
    return b
end

-- Where Blizzard would put its own junk button (MerchantFrame_UpdateRepairButtons), only on the
-- merchant tab, never beside Blizzard's own button.
function J.Place()
    local win = rawget(_G, "MerchantFrame")
    if not isWidget(win) then return end
    local theirs = rawget(_G, "MerchantSellAllJunkButton")
    local theirsShown = isWidget(theirs) and type(theirs.IsShown) == "function" and theirs:IsShown() and true or false
    local buyback = rawget(_G, "MerchantBuyBackItem")
    local merchantTab = not isWidget(buyback) or type(buyback.IsShown) ~= "function" or buyback:IsShown()
    local show = N.Cfg().junkButton and J.open and not theirsShown and merchantTab and true or false
    if not show then
        if button then button:Hide() end
        return
    end
    button = button or build(win)
    button:ClearAllPoints()
    local repairAll = rawget(_G, "MerchantRepairAllButton")
    if type(CanMerchantRepair) == "function" and CanMerchantRepair() and isWidget(repairAll) then
        local guild = type(CanGuildBankRepair) == "function" and CanGuildBankRepair()
        button:SetPoint("RIGHT", repairAll, "LEFT", guild and 128 or 80, 0)
    else
        button:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -148, 33)
    end
    button.icon:SetDesaturated(not J.Any())
    button:Show()
end
function J.Button() return button end  -- tests

J.watch = ns.PanelSkin.Watcher("Junk", function() J.Place() end, { "MERCHANT_UPDATE", "BAG_UPDATE_DELAYED" })

local owner = {}
ns.Events:Register("MERCHANT_SHOW", owner, function()
    J.open = true
    J.watch.Open()
    if N.Cfg().junkAuto then J.Run(true) end
end)
ns.Events:Register("MERCHANT_CLOSED", owner, function()
    J.open = false
    J.watch.Close()
    if button then button:Hide() end
    finish(true)
end)
