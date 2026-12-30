local _, ns = ...

-- Bags: one look for Blizzard's combined bag and for the single bags.
-- Blizzard keeps its item buttons and where they stand; BoroUI paints around them:
-- head (Skin.Window), a bar with menu, search and sort, the places, a foot with free places and money.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local IsPlain = ns.IsPlain  -- false for nil and for a "secret value" (data the game hides from addons in combat)

local BAG_ART = { "Background1Slot" }
local BAR_TOP, BAR_HEIGHT = -35, 22  -- where Blizzard puts the search box, with BoroUI's edge around it

-- A place: dark box, cropped icon. An empty one is a quiet well without Blizzard's slot or bag picture.
local function styleItem(button)
    -- The iterator can hand out an empty place.
    if not Skin.IsWidget(button) then return end
    local plate = Skin.ItemSlot(button)
    if plate then plate:SetFill(C.well, 0.9) end
    Skin.Hide(button.EmptyBagIcon)
    local icon = button.icon or button.Icon
    if not Skin.IsWidget(icon) or type(button.HasItem) ~= "function" then return end
    if button:HasItem() then
        icon:SetAlpha(1)
        ns.TexCoord(icon, 0.08, 0.92, 0.08, 0.92)  -- Blizzard's empty picture resets the crop
    else
        icon:SetAlpha(0)
    end
end

-- Runs after every UpdateItems of a bag: the only place where Blizzard changes the pictures.
local function styleItems(bag)
    if type(bag.EnumerateValidItems) ~= "function" then return end
    for _, button in bag:EnumerateValidItems() do styleItem(button) end
end

-- The currencies under the money (Blizzard builds this bar with its currency window): only the edge goes.
local function styleTokens()
    local bar = BackpackTokenFrame
    local b = Skin.IsWidget(bar) and bar.Border
    if not Skin.IsWidget(b) or not Skin.Once(bar) then return end
    for _, k in ipairs({ "Left", "Middle", "Right" }) do Skin.Hide(b[k]) end
end

-- Free places ---------------------------------------------------------------------------------------
local feet = {}  -- bag window -> its texts

-- Free and all places of the bags first..last; nothing when a value is missing or secret.
local function countFree(first, last)
    local free, total = 0, 0
    for id = first, last do
        local f, n = C_Container.GetContainerNumFreeSlots(id), C_Container.GetContainerNumSlots(id)
        if not (IsPlain(f) and IsPlain(n)) then return end
        free, total = free + f, total + n
    end
    return free, total
end

local function refresh(foot)
    local first, last = 0, NUM_BAG_FRAMES or 4  -- the backpack and the bags beside it
    if foot.single then
        first = foot.bag:GetBagID()
        last = first
    end
    local free, total
    if IsPlain(first) then free, total = countFree(first, last) end
    foot.free:SetText(free or "–")
    foot.total:SetText(total and ("/ " .. total) or "")
end

local function refreshShown()
    for _, foot in pairs(feet) do
        if foot.frame:IsVisible() then refresh(foot) end
    end
end

-- "FREE 23 / 96" left in Blizzard's money line `money`, under a hairline.
-- A bag without a money line shows the two numbers of its own places right in the head.
local function addFoot(bag, money, combined)
    local f = CreateFrame("Frame", nil, bag)
    local foot = { frame = f, bag = bag, single = not money }
    foot.free = Theme:Text(f, nil, C.gold, "value")
    foot.total = Theme:Text(f, nil, C.dim, "label")
    if money then
        f:SetAllPoints(money)  -- follows the money line when Blizzard moves it for the currencies
        local line = f:CreateTexture(nil, "BORDER")
        line:SetTexture(Theme.bar)
        line:SetVertexColor(C.hair[1], C.hair[2], C.hair[3], C.hair[4] or 1)
        Theme:PixelLine(line, true)
        line:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 2)
        line:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 2)
        foot.line = line
        if combined then
            -- The narrow backpack has no room for the word beside the money.
            foot.label = Theme:Text(f, nil, C.dim, "hint")
            foot.label:SetText(ns.L["Frei"]:upper())
            foot.label:SetPoint("LEFT", f, "LEFT", 2, 0)
            foot.free:SetPoint("LEFT", foot.label, "RIGHT", 8, 0)
        else
            foot.free:SetPoint("LEFT", f, "LEFT", 2, 0)
        end
        foot.total:SetPoint("LEFT", foot.free, "RIGHT", 4, 0)
    else
        f:SetSize(1, 1)
        f:SetPoint("TOPRIGHT", bag, "TOPRIGHT", -34, -12)
        foot.total:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        foot.free:SetPoint("RIGHT", foot.total, "LEFT", -4, 0)
    end
    -- BoroUI's own child frame: the game runs this when the bag opens.
    f:SetScript("OnShow", function()
        refresh(foot)
        styleTokens()
    end)
    feet[bag] = foot
    refresh(foot)
end

-- Bar and foot ----------------------------------------------------------------------------------------
local menus = setmetatable({}, { __mode = "k" })  -- bag window -> plate of its menu button

-- The bag's menu button (Blizzard: the round bag picture, now invisible) fills the gap left of the search.
-- Blizzard anchors it once; search and sort are set again on every update, so they stay where they are.
local function styleMenu(bag, width)
    local menu = bag.PortraitButton
    if not Skin.IsWidget(menu) or type(menu.SetNormalTexture) ~= "function" or not Skin.Once(menu) then return end
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", bag, "TOPLEFT", 8, BAR_TOP)
    menu:SetSize(width, BAR_HEIGHT)
    Skin.Hide(menu.Highlight)
    Skin.SignStates(menu, "down", 14)
    Skin.Veil(menu:CreateTexture(nil, "HIGHLIGHT"), 1)
    menus[bag] = Theme:Plate(menu, { radius = R.control, grad = Theme.grad.lift2, control = true,
        ring = not Theme:Poster() and C.ctlEdge, keepRing = true })
end

-- Money line: Blizzard's gold-edged box goes, the amount is gold, the free places stand left in it.
local function styleMoney(bag, combined)
    local m = bag.MoneyFrame
    if not Skin.IsWidget(m) or not Skin.Once(m) then return false end
    local b = m.Border
    if Skin.IsWidget(b) then
        for _, k in ipairs({ "Left", "Middle", "Right" }) do Skin.Hide(b[k]) end
    end
    ns.PanelSkin.GoldNumber(m)
    addFoot(bag, m, combined)
    return true
end

local function styleBag(bag)
    if not Skin.IsWidget(bag) then return end
    local title = Skin.IsWidget(bag.TitleContainer) and bag.TitleContainer.TitleText
    local hasMoney = Skin.IsWidget(bag.MoneyFrame)
    -- A single bag is narrow: a smaller title leaves room for its numbers.
    if not hasMoney and Skin.IsWidget(title) then Skin.titleCap[title] = 14 end
    Skin.Window(bag, { hide = BAG_ART, scan = false })
    if hasMoney then
        local combined = type(bag.IsCombinedBagContainer) == "function" and bag:IsCombinedBagContainer() == true
        if styleMoney(bag, combined) then styleMenu(bag, combined and 48 or 28) end
    elseif not feet[bag] and type(bag.GetBagID) == "function" then
        addFoot(bag)
        if Skin.IsWidget(title) and type(title.SetWidth) == "function" then
            title:SetWidth(88)
            title:SetWordWrap(false)
        end
    end
    if type(bag.UpdateItems) == "function" then
        hooksecurefunc(bag, "UpdateItems", styleItems)
    end
    styleItems(bag)
end

Skin:Register("Bags", "Blizzard_UIPanels_Game", function()
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do styleBag(_G["ContainerFrame" .. i]) end
    styleBag(ContainerFrameCombinedBags)
    -- Search field and the sort button (shared by all bags).
    local box = BagItemSearchBox
    if Skin.IsWidget(box) then
        Skin.EditBox(box, nil, R.popover)  -- at this height the round ends of a pill
        Skin.Tint(box.searchIcon, C.dim, true)
        Skin.Font(box.Instructions, "label", C.dim)
    end
    Skin.SignButton(BagItemAutoSortButton, "sort", 24)
    -- One refresh after a batch of bag changes.
    ns.Events:Register("BAG_UPDATE_DELAYED", feet, refreshShown)
end)

Skin.BagForTest = styleBag  -- tests
Skin.BagFoot = function(bag) return feet[bag] end
Skin.BagMenu = function(bag) return menus[bag] end
