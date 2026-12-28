local _, ns = ...
local L = ns.L

-- The guild bank (Blizzard_GuildBankUI, LoadOnDemand).
-- No hook, no script and no field on Blizzard's frames.
-- Item buttons only get a plate and region calls, never an anchor or a size.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local ML = ns.MailSkin

local GB = {}
ns.GuildBankSkin = GB

local seen = setmetatable({}, { __mode = "k" })    -- anything styled once
local slotted = setmetatable({}, { __mode = "k" }) -- window -> true: all its item places have a box
local wells = setmetatable({}, { __mode = "k" })   -- window -> plate under the content
local popups = setmetatable({}, { __mode = "k" })  -- popup -> plate
local TABS, BANK_TABS = 4, 8
-- The content area inside Blizzard's inner frame art (corners at 12/-53 and -9/53, 4 px in).
local WELL = { 14, -55, -10, 54 }

local function global(name) return rawget(_G, name) end

local function forbidden(f) return type(f.IsForbidden) == "function" and f:IsForbidden() end
local function usable(f) return isWidget(f) and not forbidden(f) and CS.Free(f) end

local function once(obj)
    if seen[obj] then return false end
    seen[obj] = true
    return true
end

-- One item place: slot art goes, a dark box stays. False while it has to wait (combat).
local function slot(b)
    if not isWidget(b) or forbidden(b) then return true end
    if not CS.Free(b) then return false end
    if once(b) then
        Skin.ItemSlot(b)
        if type(b.GetHighlightTexture) == "function" then Parts.Wash(b:GetHighlightTexture(), 0) end
    end
    return true
end

-- Each place is styled once; later paints do not walk them again.
local function slots(win)
    if slotted[win] or type(win.Columns) ~= "table" then return end
    local all = true
    for _, col in ipairs(win.Columns) do
        if usable(col) then
            if once(col) then Skin.Hide(col.Background) end
            for _, b in ipairs(type(col.Buttons) == "table" and col.Buttons or {}) do
                if not slot(b) then all = false end
            end
        else
            all = false
        end
    end
    slotted[win] = all
end
function GB.Slotted(win) return slotted[win] == true end  -- tests

-- One bank tab: the tab art goes, the symbol sits in a dark box; checked is a gold tint.
local function bankTab(tab)
    if not usable(tab) then return end
    local b = tab.Button
    if not usable(b) or type(b.GetChecked) ~= "function" then return end
    if once(tab) then
        CS.Strip(tab)
        Skin.Hide(b:GetNormalTexture())
        local pushed = b:GetPushedTexture()
        if CS.IsTexture(pushed) then pushed:SetAlpha(0) end
        Parts.Wash(b:GetHighlightTexture(), 0)
        local checked = b:GetCheckedTexture()
        if CS.IsTexture(checked) then
            checked:SetTexture(Theme.bar)
            checked:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
            checked:SetAlpha(0.26)
            checked:SetBlendMode("BLEND")
        end
        if CS.IsTexture(b.IconTexture) then ns.TexCoord(b.IconTexture, 0.08, 0.92, 0.08, 0.92) end
        Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
    end
    CS.SideTab(tab, b:GetChecked() and true or false)
end

-- The well under items, logs, the info text and the purchase page: a plate on BoroUI's card.
local function well(win, o)
    if wells[win] or not o then return end
    local anchor = CreateFrame("Frame", nil, o.frame)
    anchor:SetPoint("TOPLEFT", win, "TOPLEFT", WELL[1], WELL[2])
    anchor:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", WELL[3], WELL[4])
    wells[win] = Theme:Plate(o.frame, { anchor = anchor, radius = R.nest, fill = C.well, ring = C.hair, layer = "BORDER" })
end
function GB.WellOf(win) return wells[win] end  -- tests

local function searchBox(box)
    if not usable(box) then return end
    Parts.EditBox(box)
    if once(box) then Skin.Tint(box.searchIcon, C.dim, true) end
    Parts.Ink(box.Instructions, "label", C.dim)
end

-- The money row: gold edge off, labels dim, the amount left to withdraw in gold.
local function money(win)
    local bg = win.MoneyFrameBG
    if usable(bg) then
        PS.Quiet(bg)
        Parts.Ink(bg.LimitLabel, "label", C.dim)
        Parts.Ink(bg.UnlimitedLabel, "label", C.text)
    end
    PS.GoldNumber(win.WithdrawMoneyFrame)
    CS.Button(win.DepositButton)
    CS.Button(win.WithdrawButton)
end

-- The page to buy a tab: price in gold, "purchase" as the hot button while enabled.
local function buy(f)
    if not usable(f) then return end
    Parts.Ink(f.TabText, "body", C.text)
    Parts.Ink(f.PurchasedText, "label", C.dim)
    Parts.Ink(global("GuildBankFrameTabCost"), "label", C.dim)
    PS.GoldNumber(global("GuildBankFrameTabCostMoneyFrame"))
    if usable(f.PurchaseButton) then Parts.Button(f.PurchaseButton, true) end
end

-- Both logs in BoroUI's running text; the lines' own colour codes stay.
local function log(f)
    if not usable(f) then return end
    Parts.ScrollBar(f.ScrollBar)
    local m = f.MessageFrame
    if usable(m) and once(m) and type(m.SetFontObject) == "function" then
        m:SetFontObject(Theme:FontObject("body", "text"))
    end
end

-- The info text of a tab. "Save" is in view whenever the player may edit, so a quiet button.
local function info(f)
    if not usable(f) then return end
    CS.Button(f.SaveButton)
    local scroll = f.ScrollFrame
    if not usable(scroll) then return end
    Parts.ScrollBar(scroll.ScrollBar)
    if usable(scroll.EditBox) then Parts.Ink(scroll.EditBox, "body", C.text) end
end

-- Name and symbol of a tab (icon selector popup), only while it shows.
local function popup(p)
    if not usable(p) or not (type(p.IsShown) == "function" and p:IsShown()) then return end
    local box = p.BorderBox
    if not popups[p] then
        Skin.Hide(p.BG)
        if usable(box) then CS.Strip(box) end
        local card = CreateFrame("Frame", nil, p)
        card:SetAllPoints(p)
        local level = type(p.GetFrameLevel) == "function" and p:GetFrameLevel()
        card:SetFrameLevel(math.max(0, (type(level) == "number" and level or 1) - 1))
        popups[p] = Theme:Plate(card, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    end
    if not usable(box) then return end
    Parts.Ink(box.EditBoxHeaderText, "label", C.dim)
    Parts.Ink(box.IconSelectionText, "label", C.dim)
    ML.Field(box.IconSelectorEditBox)
    CS.Button(box.OkayButton)
    CS.Button(box.CancelButton)
    if usable(box.IconTypeDropdown) then Parts.Dropdown(box.IconTypeDropdown) end
    local area = box.SelectedIconArea
    if usable(area) then
        PS.IconButton(area.SelectedIconButton)
        local head = isWidget(area.SelectedIconText) and area.SelectedIconText.SelectedIconHeader
        if isWidget(head) and type(head.SetTextColor) == "function" then
            head:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
        end
    end
    if usable(p.IconSelector) then Parts.ScrollBar(p.IconSelector.ScrollBar) end
end
function GB.PopupOf(p) return popups[p] end  -- tests

function GB.Paint()
    local win = global("GuildBankFrame")
    if not isWidget(win) or forbidden(win) then return end
    local o = CS.Window(win, "GuildBankFrame")
    if PS.Once(win) then
        CS.Strip(win)           -- frame art, marble, the gold bands of title and limit
        Skin.Hide(win.Emblem)   -- the tabard above the window
        -- Blizzard leaves the title empty (the tabard was the head); the band gets the name.
        local title = win.TitleText
        if isWidget(title) and type(title.GetText) == "function" and type(title.SetText) == "function" then
            local text = title:GetText()
            if text == nil or text == "" then title:SetText(global("GUILD_BANK") or L["Gildenbank"]) end
        end
    end
    well(win, o)
    slots(win)
    for i = 1, BANK_TABS do bankTab(type(win.BankTabs) == "table" and win.BankTabs[i] or global("GuildBankTab" .. i)) end
    for i = 1, TABS do PS.Tab(global("GuildBankFrameTab" .. i)) end
    searchBox(global("GuildItemSearchBox"))
    Parts.Ink(win.TabTitle, "headline", C.text)
    Parts.Ink(win.LimitLabel, "label", C.dim)
    Parts.Ink(win.ErrorMessage, "body", C.inkSoft)
    money(win)
    buy(win.BuyInfo)
    log(win.Log)
    info(win.Info)
    popup(global("GuildBankPopupFrame"))
    Parts.PaintInks()
end

-- GUILDBANK_ITEM_LOCK_CHANGED is left out: it changes nothing BoroUI paints.
local EVENTS = { "GUILDBANKBAGSLOTS_CHANGED", "GUILDBANK_UPDATE_TABS", "GUILDBANKLOG_UPDATE", "GUILDBANK_UPDATE_MONEY",
    "GUILDBANK_UPDATE_WITHDRAWMONEY", "GUILDBANK_UPDATE_TEXT", "GUILD_ROSTER_UPDATE" }
GB.watch = PS.Watcher("GuildBankFrame", function() GB.Paint() end, EVENTS)
function GB.IsOn() return GB.on == true end

Skin:Register("GuildBankFrame", "Blizzard_GuildBankUI", function()
    local win = global("GuildBankFrame")
    if not isWidget(win) then return end
    GB.on = true
    GB.Paint()
    GB.watch.Attach(win)
end)
