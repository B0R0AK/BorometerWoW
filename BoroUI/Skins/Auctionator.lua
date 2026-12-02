local _, ns = ...

-- Auctionator (third-party) in Blizzard's auction house: its four tabs at the foot and their
-- panels (Shopping, Selling, Cancelling, Auctionator), in the picture of Skins/AuctionHouse.lua.
-- Auctionator has no skin interface (read from Auctionator 320: only a price API under
-- Auctionator.API.v1). Its frames are built when the auction house opens for the first time:
--   AuctionatorTabs_Shopping/_Selling/_Cancelling/_Auctionator   tab buttons from Blizzard's own
--       template (AuctionHouseFrameDisplayModeTabTemplate, through LibAHTab), so they are painted
--       exactly like Blizzard's three tabs
--   AuctionatorShoppingFrame, AuctionatorSellingFrame, AuctionatorCancellingFrame,
--   AuctionatorConfigFrame                                        the panels, children of the window
-- The panels are walked by structure (Skins/Walk.lua: what a frame is made of, not a list of
-- names): buttons, edit boxes, check buttons, dropdowns, scroll bars, lists with heads and
-- ScrollBox rows, insets, the item squares of the bag view. Without hooks: nothing is written into Auctionator's or Blizzard's
-- tables, no hooksecurefunc, no HookScript, no SetScript; the walk runs when the window shows and
-- one frame after every mouse press and release while it is open (PanelSkin.Watcher), rows come
-- through the ScrollBoxes' own callback registry.
local Skin = ns.Skin
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local AP = ns.AuctionParts
local usable = AP.Usable

local AT = {}
ns.AuctionatorSkin = AT
local LABEL = "Auctionator"
local TABS = { "AuctionatorTabs_Shopping", "AuctionatorTabs_Selling", "AuctionatorTabs_Cancelling", "AuctionatorTabs_Auctionator" }
local PANELS = { "AuctionatorShoppingFrame", "AuctionatorSellingFrame", "AuctionatorCancellingFrame", "AuctionatorConfigFrame" }
local CTX = { label = LABEL, hot = { "PostButton", "BuyButton", "Buy", "AcceptButton" } }

function AT.Paint()
    for _, name in ipairs(TABS) do PS.Tab(rawget(_G, name)) end
    local win = rawget(_G, "AuctionHouseFrame")
    local o = isWidget(win) and CS.Card(win)
    CTX.card = o and o.frame or nil
    for _, name in ipairs(PANELS) do
        local panel = rawget(_G, name)
        if usable(panel) and type(panel.IsShown) == "function" and panel:IsShown() then
            ns.SkinWalk.Walk(panel, CTX)
        end
    end
    Parts.PaintInks()
end

AT.watch = PS.Watcher(LABEL, function() AT.Paint() end, { "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "OWNED_AUCTIONS_UPDATED" })
function AT.IsOn() return AT.on == true end

-- BoroUI's own child in Blizzard's window reports its show and hide. (The auction house skin has
-- its own; each skin works without the other.)
local probe
local function attach()
    local win = rawget(_G, "AuctionHouseFrame")
    if probe or not usable(win) then return probe ~= nil end
    probe = CreateFrame("Frame", nil, win)
    probe:SetScript("OnShow", AT.watch.Open)
    probe:SetScript("OnHide", AT.watch.Close)
    if type(win.IsShown) == "function" and win:IsShown() then AT.watch.Open() end
    return true
end
function AT.Probe() return probe end  -- tests

local waiter = {}
Skin:Register("Auctionator", "Auctionator", function()
    AT.on = true
    if attach() then return end
    -- Blizzard's auction house loads on demand, after Auctionator.
    ns.Events:Register("ADDON_LOADED", waiter, function(_, _, addon)
        if addon ~= "Blizzard_AuctionHouseUI" then return end
        ns.Events:Unregister("ADDON_LOADED", waiter)
        ns.Combat:Defer(attach)
    end)
end)
