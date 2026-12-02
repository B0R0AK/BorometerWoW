local _, ns = ...

-- The trade window (Blizzard_UIPanels_Game/Mainline/TradeFrame.xml; WoW Forever uses the mainline
-- window): BoroUI's card with one title band, the two names as heads of the two columns, the
-- partner's portrait and the gold frame art gone, the seven places of each side as equal quiet
-- boxes (Blizzard's quality border and quality colour of the name stay), "Will not be traded" as
-- a head in ash with a hairline, a hairline between the columns, "Trade" as the one hot button.
-- The accept state stays Blizzard's: it shows and hides TradeHighlightPlayer/Recipient (and the
-- two for the enchant place). Their green art becomes a quiet green veil with a green edge, on
-- BoroUI's own child of each highlight frame, so it follows Blizzard's Show and Hide by itself.
-- No hook, no script and no field on Blizzard's frames (see Skins/Panels.lua). The places trigger
-- protected actions: only regions are touched, and nothing while a protected frame is locked.
-- TradePlayerInputMoneyFrame is forbidden (Blizzard: SetForbidden in TradeFrame_OnLoad): it is
-- never read; its three boxes get BoroUI's field only where the client hands them out as usable.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local TS = {}
ns.TradeSkin = TS

local boxes = setmetatable({}, { __mode = "k" })   -- item frame -> plate
local veils = setmetatable({}, { __mode = "k" })   -- highlight frame -> { frame, plate }
local extras = setmetatable({}, { __mode = "k" })  -- window -> { divider, lines }
local SIDES = { "TradePlayerItem", "TradeRecipientItem" }
local HIGHLIGHTS = { "TradeHighlightPlayer", "TradeHighlightRecipient", "TradeHighlightPlayerEnchant",
    "TradeHighlightRecipientEnchant" }
local QUIET = { "TradePlayerItemsInset", "TradeRecipientItemsInset", "TradePlayerEnchantInset",
    "TradeRecipientEnchantInset", "TradePlayerInputMoneyInset", "TradeRecipientMoneyInset", "TradeRecipientMoneyBg" }
local MONEY_BOXES = { "TradePlayerInputMoneyFrameGold", "TradePlayerInputMoneyFrameSilver",
    "TradePlayerInputMoneyFrameCopper" }
local COLUMN = { 14, 182 }  -- x of the two columns of places (TradeFrame.xml)
local ACCEPT_FILL, ACCEPT_EDGE = 0.13, 0.85

local function global(name) return rawget(_G, name) end
local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

-- One place: slot art, name frame and (place 7) the enchant art off, a quiet box on the item
-- frame, the button as a dark square, the pointer as a soft wash, the name in BoroUI's face.
local function place(name)
    local f = global(name)
    if not usable(f) or boxes[f] then return end
    CS.Strip(f)  -- before the plate: the plate's textures are regions of the same frame
    boxes[f] = Theme:Plate(f, { radius = R.nest, fill = C.well, ring = C.hair, inset = -2 })
    local b = global(name .. "ItemButton")
    if usable(b) and CS.Free(b) then
        Skin.ItemSlot(b)
        if type(b.GetHighlightTexture) == "function" then Parts.Wash(b:GetHighlightTexture(), 0) end
        -- "This place changed": Blizzard's flipbook glow, played by its own animation. The glow
        -- stays (it warns of a swapped item), in amber and at half strength.
        local alert = b.Alert
        local glow = usable(alert) and alert.LoopFlipbook
        if CS.IsTexture(glow) then Skin.Tint(glow, { C.amber[1], C.amber[2], C.amber[3], 0.55 }, true) end
    end
    local fs = global(name .. "Name")
    if isWidget(fs) and type(fs.SetFont) == "function" then
        fs:SetFont(Theme.body, Theme.fs.sm, Theme:Flags(""))
    end
end
function TS.Box(f) return boxes[f] end  -- tests

-- The accept state of one side: Blizzard's green art off, a green veil with a green edge on
-- BoroUI's child of the highlight frame (the art is 161 wide in a frame 150 wide).
local function veil(name)
    local hl = global(name)
    if not usable(hl) or veils[hl] then return end
    CS.Strip(hl)
    local f = CreateFrame("Frame", nil, hl)
    f:SetPoint("TOPLEFT", hl, "TOPLEFT", 4, 2)
    f:SetPoint("BOTTOMRIGHT", hl, "BOTTOMRIGHT", 15, -2)
    local g = C.pos
    local plate = Theme:Plate(f, { radius = R.nest, fill = { g[1], g[2], g[3], ACCEPT_FILL },
        ring = { g[1], g[2], g[3], ACCEPT_EDGE }, keepRing = true })
    veils[hl] = { frame = f, plate = plate }
end
function TS.Veil(hl) return veils[hl] end  -- tests

-- A name as the head of its column, in the title band.
local function head(fs, win, x)
    if not isWidget(fs) or type(fs.SetFont) ~= "function" then return end
    if PS.Once(fs) and type(fs.ClearAllPoints) == "function" then
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", win, "TOPLEFT", x, -13)
        if type(fs.SetWidth) == "function" then fs:SetWidth(148) end
        if type(fs.SetJustifyH) == "function" then fs:SetJustifyH("LEFT") end
    end
    Skin.Font(fs, "labelBold", C.text)
end

local function line(owner)
    local t = owner:CreateTexture(nil, "BORDER")
    t:SetTexture(Theme.bar)
    local c = C.hairStrong
    t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    return t
end

-- Hairlines on BoroUI's card: between the columns, and under "Will not be traded".
local function lines(win, card)
    if extras[win] then return end
    local e = { heads = {} }
    extras[win] = e
    e.divider = line(card)
    Theme:PixelLine(e.divider, false)
    e.divider:SetPoint("TOP", win, "TOPLEFT", 171, -58)
    e.divider:SetPoint("BOTTOM", win, "TOPLEFT", 171, -418)
    for i, name in ipairs({ "TradeFramePlayerEnchantText", "TradeFrameRecipientEnchantText" }) do
        local fs = global(name)
        if isWidget(fs) then
            local t = line(card)
            Theme:PixelLine(t, true)
            t:SetPoint("TOPLEFT", win, "TOPLEFT", COLUMN[i] - 2, -372)
            t:SetPoint("TOPRIGHT", win, "TOPLEFT", COLUMN[i] + 155, -372)
            e.heads[i] = t
        end
    end
end
function TS.Lines(win) return extras[win] end  -- tests

function TS.Paint()
    local win = global("TradeFrame")
    if not usable(win) then return end
    local o = CS.Window(win, "TradeFrame")
    if PS.Once(win) then CS.Strip(win) end  -- the recipient's lighter half and its gold border
    local overlay = win.RecipientOverlay    -- a layout frame: its two regions are only made invisible
    if usable(overlay) then
        Skin.Hide(overlay.portrait)
        Skin.Hide(overlay.portraitFrame)
    end
    for _, name in ipairs(QUIET) do PS.Quiet(global(name)) end
    head(global("TradeFramePlayerNameText"), win, COLUMN[1])
    head(global("TradeFrameRecipientNameText"), win, COLUMN[2])
    for _, side in ipairs(SIDES) do
        for i = 1, 7 do place(side .. i) end
    end
    for _, name in ipairs(HIGHLIGHTS) do veil(name) end
    Skin.Font(global("TradeFramePlayerEnchantText"), "hint", C.dimmer)
    Skin.Font(global("TradeFrameRecipientEnchantText"), "hint", C.dimmer)
    lines(win, o.frame)
    for _, name in ipairs(MONEY_BOXES) do
        local box = global(name)
        if usable(box) then Parts.EditBox(box) end
    end
    local trade = global("TradeFrameTradeButton")
    if usable(trade) and CS.Free(trade) then Parts.Button(trade, true) end
    CS.Button(global("TradeFrameCancelButton"))
    Parts.PaintInks()
end

local EVENTS = { "TRADE_SHOW", "TRADE_UPDATE", "TRADE_ACCEPT_UPDATE" }
TS.watch = PS.Watcher("TradeFrame", function() TS.Paint() end, EVENTS)
function TS.IsOn() return TS.on == true end

Skin:Register("TradeFrame", "Blizzard_UIPanels_Game", function()
    local win = global("TradeFrame")
    if not usable(win) then return end
    TS.on = true
    TS.Paint()
    TS.watch.Attach(win)
end)
