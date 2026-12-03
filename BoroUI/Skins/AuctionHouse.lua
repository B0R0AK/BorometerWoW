local _, ns = ...

-- The auction house (Blizzard_AuctionHouseUI; WoW Forever loads the modern window of the mainline
-- family with its own item data, the TOC lists Shared, [Family] and [Game] files): BoroUI's card
-- with a title band, the three tabs, the category list, the search bar, the result tables (heads
-- in ash, rows without lines, the pointer as a shimmer, the choice as the gold tint), the buy
-- views, the sell views with "Create Auction" as the one hot button, the auction and bid lists,
-- the buy dialog and the money line.
-- No hook, no script and no field on Blizzard's frames (see Skins/Panels.lua); searching, buying,
-- bidding and posting stay Blizzard's scripts. Rows come through the ScrollBoxes' own callback
-- registry. Prices keep Blizzard's money displays (coins carry the meaning).
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local AP = ns.AuctionParts
local usable = AP.Usable

local AH = {}
ns.AuctionHouseSkin = AH
local LABEL = "AuctionHouseFrame"

-- Key lists of the paint, made once (they were new tables on every paint; performance review 03.12.2026).
local TAB_ART = { "CreateAuctionTabLeft", "CreateAuctionTabMiddle", "CreateAuctionTabRight" }
local SELL_FIELDS = { "QuantityInput", "PriceInput", "SecondaryPriceInput", "Duration", "Deposit", "TotalPrice" }
local AUCTION_LISTS = { "AllAuctionsList", "BidsList", "ItemList", "CommoditiesList" }
local BUY_LABELS = { "BuyoutLabel", "BuyoutPriceLabel", "EstimatedTime" }

local function bidFrame(f)
    if not usable(f) then return end
    AP.Money(f.BidAmount)
    CS.Button(f.BidButton)
end

local function searchBar(bar)
    if not usable(bar) then return end
    local box = bar.SearchBox
    if usable(box) then
        Parts.EditBox(box)
        if AP.Once(box.searchIcon) then Skin.Tint(box.searchIcon, C.dim, true) end
    end
    CS.Button(bar.SearchButton)
    PS.IconButton(bar.FavoritesSearchButton)
    Parts.Dropdown(bar.FilterButton)
end

local function categories(list, card)
    if not usable(list) then return end
    AP.Quiet(list)
    AP.Well(card, list)
    Parts.ScrollBar(list.ScrollBar)
    PS.Rows(list.ScrollBox, AP.Category, LABEL)
end

-- Item and commodity buy views.
local function itemBuy(f, card)
    if not usable(f) then return end
    CS.Button(f.BackButton)
    AP.ItemDisplay(f.ItemDisplay)
    if usable(f.BuyoutFrame) then AP.Hot(f.BuyoutFrame.BuyoutButton) end
    bidFrame(f.BidFrame)
    AP.List(f.ItemList, LABEL, card)
end

local function commoditiesBuy(f, card)
    if not usable(f) then return end
    CS.Button(f.BackButton)
    local d = f.BuyDisplay  -- a layout frame: no region, no child
    if usable(d) then
        AP.Quiet(d)
        AP.Well(card, d)
        AP.ItemDisplay(d.ItemDisplay)
        AP.Aligned(d.QuantityInput)
        AP.Aligned(d.UnitPrice)
        AP.Aligned(d.TotalPrice)
        AP.Hot(d.BuyButton)
    end
    AP.List(f.ItemList, LABEL, card)
end

-- Item and commodity sell views (layout frames): the "Create Auction" tab art goes, its label is
-- the head of the panel, the controls are BoroUI's, "Create Auction" is the hot button.
local function sell(f, card)
    if not usable(f) then return end
    AP.Quiet(f)
    AP.Well(card, f)
    for _, key in ipairs(TAB_ART) do Skin.Hide(f[key]) end
    Parts.Ink(f.CreateAuctionLabel, "hint", C.dimmer)
    AP.ItemDisplay(f.ItemDisplay)
    for _, key in ipairs(SELL_FIELDS) do
        AP.Aligned(f[key])
    end
    local check = f.BuyoutModeCheckButton
    if usable(check) and AP.Once(check) and type(check.GetCheckedTexture) == "function" then
        Skin.CheckButton(check)
    end
    AP.Hot(f.PostButton)
end

local function auctions(f, card)
    if not usable(f) then return end
    PS.Tab(f.AuctionsTab)
    PS.Tab(f.BidsTab)
    CS.Button(f.CancelAuctionButton)
    if usable(f.BuyoutFrame) then CS.Button(f.BuyoutFrame.BuyoutButton) end
    bidFrame(f.BidFrame)
    local summary = f.SummaryList
    if usable(summary) then
        AP.Quiet(summary)
        AP.Well(card, summary)
        Parts.ScrollBar(summary.ScrollBar)
        PS.Rows(summary.ScrollBox, AP.Row, LABEL)
    end
    AP.ItemDisplay(f.ItemDisplay)
    for _, key in ipairs(AUCTION_LISTS) do AP.List(f[key], LABEL, card) end
end

-- The WoW Token panels, where the client has them: frame art off, buttons as BoroUI's.
local function token(f, card)
    if not usable(f) then return end
    AP.Quiet(f)
    AP.Well(card, f)
    AP.ItemDisplay(f.TokenDisplay)
    AP.ItemDisplay(f.ItemDisplay)
    CS.Button(f.Buyout)
    AP.Hot(f.PostButton)
    for _, key in ipairs(BUY_LABELS) do Parts.Ink(f[key], "label", C.dim) end
    for _, key in ipairs(TAB_ART) do Skin.Hide(f[key]) end
    Parts.Ink(f.CreateAuctionLabel, "hint", C.dimmer)
    AP.Quiet(f.DummyItemList)
    Parts.ScrollBar(f.DummyScrollBar)
    if usable(f.DummyItemList) then Parts.ScrollBar(f.DummyItemList.DummyScrollBar) end
end

local function buyDialog(d)
    if not usable(d) then return end
    if AP.Once(d) then
        local border = d.Border
        if usable(border) then
            CS.Strip(border)
            Skin.Hide(border.Bg)
        end
        Theme:Plate(d, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    end
    AP.Hot(d.BuyNowButton)
    CS.Button(d.CancelButton)
    CS.Button(d.OkayButton)
end

function AH.Paint()
    local win = rawget(_G, "AuctionHouseFrame")
    if not usable(win) then return end
    local o = CS.Window(win, "AuctionHouseFrame")
    local card = o.frame
    PS.Tabs(win.Tabs)
    PS.Quiet(win.MoneyFrameInset)
    PS.Quiet(win.MoneyFrameBorder)
    searchBar(win.SearchBar)
    categories(win.CategoriesList, card)
    if usable(win.BrowseResultsFrame) then AP.List(win.BrowseResultsFrame.ItemList, LABEL, card) end
    itemBuy(win.ItemBuyFrame, card)
    commoditiesBuy(win.CommoditiesBuyFrame, card)
    sell(win.ItemSellFrame, card)
    sell(win.CommoditiesSellFrame, card)
    AP.List(win.ItemSellList, LABEL, card)
    AP.List(win.CommoditiesSellList, LABEL, card)
    auctions(win.AuctionsFrame, card)
    token(win.WoWTokenResults, card)
    token(win.WoWTokenSellFrame, card)
    buyDialog(win.BuyDialog)
    for _, paint in ipairs(AH.painters) do paint(win, o) end
    Parts.PaintInks()
end
AH.painters = {}  -- further parts in the window

local EVENTS = { "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED",
    "OWNED_AUCTIONS_UPDATED", "BIDS_UPDATED", "AUCTION_HOUSE_NEW_RESULTS_RECEIVED" }
AH.watch = PS.Watcher(LABEL, function() AH.Paint() end, EVENTS)
function AH.IsOn() return AH.on == true end

Skin:Register("AuctionHouseFrame", "Blizzard_AuctionHouseUI", function()
    local win = rawget(_G, "AuctionHouseFrame")
    if not usable(win) then return end
    AH.on = true
    AH.Paint()
    AH.watch.Attach(win)
end)
