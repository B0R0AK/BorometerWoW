local _, ns = ...

-- The bank (Blizzard_UIPanels_Game: Mainline/BankFrameTemplates.xml and .lua for every client of
-- the family; WoW Forever adds Camelot/BankFrame.xml and .lua, Retail Mainline/BankFrame.xml).
-- BankFrame is a PortraitFrameTemplate with BankPanel in it. What the two clients differ in:
--   Forever  no tab system at the bottom; character and account bank and their pages are side
--            tabs right of the window (LargeSideTabButtonTemplate, pooled, children of BankFrame),
--            the bank's bags stand in a row under the items (pooled item buttons, children of
--            BankFrame) with "bag slots", the price of the next one and a purchase button.
--   Retail   a tab system at the bottom, the bank's tabs as symbol buttons right of BankPanel
--            (BankPanelTabTemplate, pooled), a head with the tab's name, the deposit row.
-- Shared: item buttons (pooled, children of BankPanel; Blizzard anchors them for every page),
-- search box, sort button, the money row of the account bank, the prompts to buy a tab and for a
-- locked bank, the tab settings menu.
-- No hook, no script and no field on Blizzard's frames (see Skins/Panels.lua), and no call of a
-- method of Blizzard's pools: pooled buttons are found as children of their parent. Moving and
-- using items, buying, sorting, depositing stay Blizzard's scripts; BoroUI anchors nothing.
-- Kept as they are: icons, counts, Blizzard's quality border, cooldown, the search dimming, quest
-- marks, the bag glow, the lock on a bag slot not bought yet, the tab settings menu.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local BK = {}
ns.BankSkin = BK

local seen = setmetatable({}, { __mode = "k" })     -- anything styled once
local tabs = setmetatable({}, { __mode = "k" })     -- symbol tab -> plate
local prompts = setmetatable({}, { __mode = "k" })  -- prompt -> plate
local panelKids, windowKids = {}, {}                -- reused: children of BankPanel and BankFrame

local function global(name) return rawget(_G, name) end

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden()) and CS.Free(f)
end

local function once(obj)
    if seen[obj] then return false end
    seen[obj] = true
    return true
end

-- An item place of the bank or one of its bag slots: Blizzard's slot art (the background atlas
-- and the frame atlas, both set again on every refresh; alpha stays) goes, a dark box stays.
local function slot(b)
    if not usable(b) or not once(b) then return end
    Skin.Hide(b.Background)
    Skin.ItemSlot(b)
end

-- A symbol tab of Retail's bank (BankPanelTabTemplate): the book tab art goes, the symbol in a
-- dark box, Blizzard's own selection texture (it shows and hides it) as the gold tint.
local function symbolTab(b)
    if not usable(b) or tabs[b] then return end
    Skin.Hide(b.Border)
    if CS.IsTexture(b.Icon) then b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    local sel = b.SelectedTexture
    if CS.IsTexture(sel) then
        sel:SetTexture(Theme.bar)
        sel:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        sel:SetAlpha(0.26)
        sel:SetBlendMode("BLEND")
    end
    if type(b.GetHighlightTexture) == "function" then Parts.Wash(b:GetHighlightTexture(), 0) end
    tabs[b] = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
end

local function isItemButton(f)
    return CS.IsTexture(f.icon) and CS.IsTexture(f.IconQuestTexture)
end
local function isBagSlot(f)
    return CS.IsTexture(f.icon) and CS.IsTexture(f.DisabledOverlay)
end
local function isSideTab(f)
    return CS.IsTexture(f.SelectedTexture) and CS.IsTexture(f.Icon) and CS.IsTexture(f.Background)
end
local function isSymbolTab(f)
    return CS.IsTexture(f.SelectedTexture) and CS.IsTexture(f.Icon) and CS.IsTexture(f.Border)
end

-- A prompt over the items (buy a tab, the bank is locked): the guild bank art goes, a well stays;
-- title in Anton, the sentence in soft ink, the price in gold, "purchase" as the one hot button.
local function prompt(p, hot)
    if not usable(p) then return end
    if not prompts[p] then
        CS.Strip(p)
        prompts[p] = Theme:Plate(p, { radius = R.nest, fill = C.well, ring = C.hair })
    end
    Parts.Ink(p.Title, "section", C.text)
    Parts.Ink(p.PromptText, "body", C.inkSoft)
    local cost = p.TabCostFrame
    if not isWidget(cost) then return end
    Parts.Ink(cost.TabCost, "label", C.dim)
    PS.GoldNumber(cost.MoneyDisplay)
    if hot and usable(cost.PurchaseButton) then Parts.Button(cost.PurchaseButton, true) end
end
function BK.PromptOf(p) return prompts[p] end  -- tests

local function searchBox(box)
    if not usable(box) then return end
    Parts.EditBox(box)
    if once(box) then Skin.Tint(box.searchIcon, C.dim, true) end
    Parts.Ink(box.Instructions, "label", C.dim)
end

local function check(cb)
    if not usable(cb) or type(cb.GetCheckedTexture) ~= "function" then return end
    Skin.CheckButton(cb)
    Parts.Ink(cb.Text, "label", C.text, cb)
end

local function panel(p)
    if once(p) then
        Skin.Hide(p.NineSlice)
        Skin.Hide(p.EdgeShadows)
    end
    local n = Skin.Collect(panelKids, p:GetChildren())
    for i = 1, n do
        local f = panelKids[i]
        if isWidget(f) and f ~= p.PurchaseTab then
            if isItemButton(f) then slot(f) elseif isSymbolTab(f) then symbolTab(f) end
        end
    end
    symbolTab(p.PurchaseTab)
    if isWidget(p.Header) then Parts.Ink(p.Header.Text, "headline", C.text) end
    CS.Glyph(p.AutoSortButton)
    -- The money row of the account bank; the money line itself is Blizzard's.
    local money = p.MoneyFrame
    if usable(money) then
        PS.Quiet(money.Border)
        CS.Button(money.WithdrawButton)
        CS.Button(money.DepositButton)
    end
    local deposit = p.AutoDepositFrame
    if usable(deposit) then
        CS.Button(deposit.DepositButton)
        check(deposit.IncludeReagentsCheckbox)
    end
    -- Forever: price and purchase of the next bag slot, always in view, so a quiet button.
    PS.GoldNumber(p.MoneyDisplay)
    CS.Button(p.PurchaseButton)
    prompt(p.PurchasePrompt, true)
    prompt(p.LockPrompt, false)
end

function BK.Paint()
    local win = global("BankFrame")
    if not isWidget(win) then return end
    CS.Window(win, "BankFrame")
    if PS.Once(win) then CS.Strip(win) end  -- the stone background, the divider over the bag row
    searchBox(win.BankItemSearchBox)
    Parts.Ink(win.BagText, "label", C.dim)
    Parts.Ink(win.BagCost, "label", C.dim)
    if isWidget(win.TabSystem) then PS.Tabs(win.TabSystem.tabs) end
    -- Pooled children of the window: Forever's side tabs and bag slots.
    local n = Skin.Collect(windowKids, win:GetChildren())
    for i = 1, n do
        local f = windowKids[i]
        if isWidget(f) and f ~= win.BankPanel and usable(f) then
            if isBagSlot(f) then slot(f) elseif isSideTab(f) then CS.SideTab(f) end
        end
    end
    if usable(win.BankPanel) then panel(win.BankPanel) end
    Parts.PaintInks()
end

local EVENTS = { "BANK_TABS_CHANGED", "BANK_TAB_SETTINGS_UPDATED", "PLAYERBANKSLOTS_CHANGED",
    "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "ACCOUNT_MONEY" }
BK.watch = PS.Watcher("BankFrame", function() BK.Paint() end, EVENTS)
function BK.IsOn() return BK.on == true end

Skin:Register("BankFrame", "Blizzard_UIPanels_Game", function()
    local win = global("BankFrame")
    if not isWidget(win) then return end
    BK.on = true
    BK.Paint()
    BK.watch.Attach(win)
end)
