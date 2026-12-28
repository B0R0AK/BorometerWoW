local _, ns = ...

-- The bank, Forever (side tabs, bag row) and Retail (tab system, symbol tabs): card, slots, tabs, prompts.
-- No hook, script or field on Blizzard's frames; pooled buttons are found as children; BoroUI anchors nothing.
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

-- An item place or bag slot: Blizzard's slot art goes, a dark box stays.
local function slot(b)
    if not usable(b) or not once(b) then return end
    Skin.Hide(b.Background)
    Skin.ItemSlot(b)
end

-- A symbol tab of Retail's bank: symbol in a dark box, Blizzard's selection texture as the gold tint.
local function symbolTab(b)
    if not usable(b) or tabs[b] then return end
    Skin.Hide(b.Border)
    if CS.IsTexture(b.Icon) then ns.TexCoord(b.Icon, 0.08, 0.92, 0.08, 0.92) end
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

-- A prompt over the items (buy a tab, bank locked): a well, "purchase" as the hot button.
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
    if usable(p.AutoSortButton) then Skin.SignButton(p.AutoSortButton, "sort", 24) end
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
    -- Forever: price and purchase of the next bag slot, a quiet button.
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
