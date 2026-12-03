local _, ns = ...

-- The merchant window (Blizzard_UIPanels_Game/Mainline/MerchantFrame.xml; WoW Forever uses the
-- mainline window): BoroUI's card with a title band, the twelve goods and the buyback item as
-- equal boxes, tabs, filter, repair and junk buttons, page arrows and the money line in BoroUI's
-- look. Blizzard places MerchantItem1..12 again on every tab change; the boxes are plates on the
-- item frames themselves, so they go along and nothing is anchored by BoroUI.
-- No hook, no script and no field on Blizzard's frames (see Skins/Panels.lua); buying, selling,
-- repairing and the buyback stay Blizzard's scripts.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local MS = {}
ns.MerchantSkin = MS

local boxes = setmetatable({}, { __mode = "k" })  -- item frame -> plate
local ICON_BUTTONS = { "MerchantRepairAllButton", "MerchantRepairItemButton", "MerchantGuildBankRepairButton",
    "MerchantSellAllJunkButton" }
local QUIET = { "MerchantMoneyInset", "MerchantMoneyBg", "MerchantExtraCurrencyInset", "MerchantExtraCurrencyBg" }

local regionScratch = {}   -- reused list for GetRegions (no table per paint)
local function global(name) return rawget(_G, name) end

-- One good: slot and label art off, a quiet box on the item frame, the name in BoroUI's type.
-- Blizzard colours the name by quality on every update; only its gold fallback becomes text ink.
local function item(name)
    local f = global(name)
    if not isWidget(f) then return end
    if not boxes[f] then
        Skin.Hide(f.SlotTexture)
        Skin.Hide(global(name .. "NameFrame"))
        boxes[f] = Theme:Plate(f, { radius = R.nest, fill = C.well, ring = C.hair, inset = -2 })
        if isWidget(f.ItemButton) then Skin.ItemSlot(f.ItemButton) end
        local fs = f.Name
        if isWidget(fs) and type(fs.SetFont) == "function" then
            fs:SetFont(Theme.body, Theme.fs.micro, Theme:Flags(""))
        end
    end
    Skin.InkGold(f)
end
function MS.Box(f) return boxes[f] end  -- tests

-- Previous and next page: the round background goes, the arrow in smoke, the word beside it dim.
local function pageButton(b)
    if not isWidget(b) then return end
    if PS.Once(b) then
        local keep = {}
        for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
            local t = type(b[get]) == "function" and b[get](b)
            if CS.IsTexture(t) then
                keep[t] = true
                if get ~= "GetHighlightTexture" then Skin.Tint(t, C.dim, true) end
            end
        end
        CS.Strip(b, keep)
        if type(b.GetHighlightTexture) == "function" then Parts.Wash(b:GetHighlightTexture(), 4) end
    end
    if type(b.GetRegions) == "function" then
        local n = Skin.Collect(regionScratch, b:GetRegions())
        for i = 1, n do
            local r = regionScratch[i]
            if isWidget(r) and type(r.SetFont) == "function" then Parts.Ink(r, "label", C.dim, b) end
        end
    end
end
MS.PageButton = pageButton  -- the mailbox has the same arrows (Skins/Mail.lua)

function MS.Paint()
    local win = global("MerchantFrame")
    if not isWidget(win) then return end
    CS.Window(win, "MerchantFrame")
    if PS.Once(win) then CS.Strip(win) end  -- portrait, buyback background, the bottom border
    for i = 1, 12 do item("MerchantItem" .. i) end
    item("MerchantBuyBackItem")
    PS.Tab(global("MerchantFrameTab1"))
    PS.Tab(global("MerchantFrameTab2"))
    Parts.Dropdown(win.FilterDropdown)
    for _, name in ipairs(ICON_BUTTONS) do PS.IconButton(global(name)) end
    for _, name in ipairs(QUIET) do PS.Quiet(global(name)) end
    pageButton(global("MerchantPrevPageButton"))
    pageButton(global("MerchantNextPageButton"))
    Parts.Ink(global("MerchantPageText"), "label", C.dim)
    for _, paint in ipairs(MS.painters) do paint(win) end
    Parts.PaintInks()
end
MS.painters = {}  -- further parts in the window (the junk button, Modules/Npc/Junk.lua)

local EVENTS = { "MERCHANT_UPDATE", "MERCHANT_FILTER_ITEM_UPDATE", "UPDATE_INVENTORY_DURABILITY", "BAG_UPDATE_DELAYED" }
MS.watch = PS.Watcher("MerchantFrame", function() MS.Paint() end, EVENTS)
function MS.IsOn() return MS.on == true end

Skin:Register("MerchantFrame", "Blizzard_UIPanels_Game", function()
    local win = global("MerchantFrame")
    if not isWidget(win) then return end
    MS.on = true
    MS.Paint()
    MS.watch.Attach(win)
end)
