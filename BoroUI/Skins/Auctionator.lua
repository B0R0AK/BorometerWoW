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
-- The panels are walked by structure (what a frame is made of), not by a list of names: buttons
-- with Left/Middle/Right, edit boxes, check buttons, dropdowns, scroll bars, lists with heads and
-- ScrollBox rows, insets, the item squares of the bag view. So a version with other names still
-- gets its controls painted. Without hooks: nothing is written into Auctionator's or Blizzard's
-- tables, no hooksecurefunc, no HookScript, no SetScript; the walk runs when the window shows and
-- one frame after every mouse press and release while it is open (PanelSkin.Watcher), rows come
-- through the ScrollBoxes' own callback registry.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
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
local HOT_KEYS = { "PostButton", "BuyButton", "Buy", "AcceptButton" }
local MAX_DEPTH = 8
local inked = setmetatable({}, { __mode = "k" })  -- frame -> true (gold labels turned once)

local function is(f, kind) return type(f.IsObjectType) == "function" and f:IsObjectType(kind) end

-- An item square of the bag view (Auctionator's own button, not a protected one): one dark box,
-- the icon cropped; the quality border and the count keep Auctionator's colours.
local function itemSquare(b)
    if not AP.Once(b) then return end
    Skin.Hide(b.EmptySlot)
    if CS.IsTexture(b.Icon) then b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
end

local function isHot(b, parent)
    if not isWidget(parent) then return false end
    for _, key in ipairs(HOT_KEYS) do
        if parent[key] == b then return true end
    end
    return false
end

-- Returns true when the frame was a control (no descent).
local function control(f, parent, card)
    if is(f, "EditBox") then Parts.EditBox(f) return true end
    if is(f, "CheckButton") then
        if AP.Once(f) and type(f.GetCheckedTexture) == "function" then Skin.CheckButton(f) end
        return true
    end
    if isWidget(f.LeftActive) then PS.Tab(f) return true end
    if isWidget(f.SelectedTexture) and isWidget(f.NormalTexture) and isWidget(f.Lines) then AP.Category(f) return true end
    if isWidget(f.Left) and isWidget(f.Right) and type(f.GetHighlightTexture) == "function" then
        if isHot(f, parent) then AP.Hot(f) else CS.Button(f) end
        return true
    end
    if isWidget(f.EmptySlot) and isWidget(f.IconBorder) then itemSquare(f) return true end
    if isWidget(f.Arrow) and isWidget(f.Text) and isWidget(f.Background) then Parts.Dropdown(f) return true end
    if isWidget(f.Track) and isWidget(f.Back) and isWidget(f.Forward) then Parts.ScrollBar(f) return true end
    if isWidget(f.HeaderContainer) and (isWidget(f.ScrollArea) or isWidget(f.ScrollBox)) then
        AP.List(f, LABEL, card)
        return true
    end
    if isWidget(f.ScrollTarget) and type(f.ForEachFrame) == "function" then  -- WowScrollBoxList
        PS.Rows(f, AP.Row, LABEL)
        return true
    end
    return false
end

local function walk(f, parent, card, depth)
    if not usable(f) or depth > MAX_DEPTH then return end
    if control(f, parent, card) then return end
    -- A dialog built from ButtonFrameTemplate (edit a search term, import, export, history).
    if isWidget(f.NineSlice) and isWidget(f.TitleContainer) and isWidget(f.CloseButton) then
        CS.Window(f)
    elseif isWidget(f.NineSlice) and (isWidget(f.Bg) or isWidget(f.Background)) then
        AP.Quiet(f)  -- insets and confirmation dialogs
    end
    if not inked[f] and depth > 0 then
        inked[f] = true
        Skin.InkGold(f)  -- Blizzard's gold label ink becomes text ink; gold stays for numbers and the choice
    end
    for _, child in ipairs(Parts.Children(f)) do walk(child, f, card, depth + 1) end
end
AT.Walk = walk  -- tests

function AT.Paint()
    for _, name in ipairs(TABS) do PS.Tab(rawget(_G, name)) end
    local win = rawget(_G, "AuctionHouseFrame")
    local o = isWidget(win) and CS.Card(win)
    local card = o and o.frame or nil
    for _, name in ipairs(PANELS) do
        local panel = rawget(_G, name)
        if usable(panel) and type(panel.IsShown) == "function" and panel:IsShown() then walk(panel, nil, card, 0) end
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
