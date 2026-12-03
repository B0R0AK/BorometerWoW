local _, ns = ...

-- Auctionator's tabs and panels in the auction house, in the look of Skins/AuctionHouse.lua.
-- Walked by structure (Skins/Walk.lua), hookless; repainted on show and after mouse presses while open.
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

-- BoroUI's own child in Blizzard's window reports its show and hide.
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
