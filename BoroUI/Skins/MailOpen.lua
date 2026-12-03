local _, ns = ...

-- The opened letter (OpenMailFrame in Blizzard_MailFrame/MailFrame.xml): its own card beside the
-- mailbox, the text on a well, attachments, letter and money as equal boxes, quiet buttons, the
-- auction house invoice and the crafting order note readable on the dark surface.
-- Blizzard places the attachment buttons and sizes the text area for every letter
-- (OpenMailMixin:Update); BoroUI anchors none of them. Taking an attachment or the money, the
-- C.O.D. question, reply, delete, return and the spam report stay Blizzard's scripts. What carries
-- meaning stays Blizzard's: the red symbol of a C.O.D. the player cannot pay, the grey "no
-- attachments", quality borders and counts. No hook, no script, no field (see Skins/Panels.lua).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local ML = ns.MailSkin
local global, usable = ML.Global, ML.Usable

local MO = {}
ns.MailOpenSkin = MO

local rules = setmetatable({}, { __mode = "k" })  -- Blizzard's sum line -> BoroUI's rule
local ATTACHMENTS = 16
local STATIONERY = { "OpenStationeryBackgroundLeft", "OpenStationeryBackgroundRight" }
local BUTTONS = { "OpenMailReportSpamButton", "OpenMailCancelButton", "OpenMailDeleteButton", "OpenMailReplyButton" }
-- The invoice of the auction house: labels and what stands behind them.
local INVOICE = { "OpenMailInvoiceItemLabel", "OpenMailInvoicePurchaser", "OpenMailInvoiceSalePrice",
    "OpenMailInvoiceDeposit", "OpenMailInvoiceHouseCut", "OpenMailInvoiceAmountReceived", "OpenMailInvoiceNotYetSent",
    "OpenMailInvoiceMoneyDelay" }
local INVOICE_MONEY = { "OpenMailTransactionAmountMoneyFrame", "OpenMailDepositMoneyFrame", "OpenMailHouseCutMoneyFrame",
    "OpenMailSalePriceMoneyFrame" }
local CONSORTIUM = { "OpeningText", "CrafterText", "CommissionReceived", "CrafterNote", "ConsortiumNote" }

-- A text Blizzard wrote in its dark ink for stationery: light on the well, Blizzard's on paper.
local function paper(fs, dark, ink)
    if not isWidget(fs) or type(fs.SetTextColor) ~= "function" then return end
    if dark then
        fs:SetTextColor(ink[1], ink[2], ink[3])
    else
        local r, g, b = ML.PaperInk()
        if r then fs:SetTextColor(r, g, b) end
    end
end

-- The font strings of a frame (the "+" and "-" before an invoice amount, a count).
local textScratch = {}   -- reused list for GetRegions (no table per paint)
local function texts(f, dark, ink)
    if not usable(f) or type(f.GetRegions) ~= "function" then return end
    local n = Skin.Collect(textScratch, f:GetRegions())
    for i = 1, n do
        local r = textScratch[i]
        if isWidget(r) and not CS.IsTexture(r) then paper(r, dark, ink) end
    end
end

-- The letter itself is a SimpleHTML: its paragraph colour, as Blizzard's book window sets it.
local function body(dark)
    local html = global("OpenMailBodyText")
    if not usable(html) or type(html.SetTextColor) ~= "function" then return end
    local r, g, b = C.text[1], C.text[2], C.text[3]
    if not dark then r, g, b = ML.PaperInk() end
    if r then html:SetTextColor("P", r, g, b) end
end

local function invoice(dark)
    for _, name in ipairs(INVOICE) do paper(global(name), dark, C.text) end
    for _, name in ipairs(INVOICE_MONEY) do texts(global(name), dark, C.inkSoft) end
    -- The sum line: Blizzard's drawn stroke is dark ink and cannot be tinted lighter. On the well
    -- BoroUI's own rule stands in its place (a region of the plain invoice frame, at the middle
    -- of Blizzard's texture, which Blizzard moves for buyer and seller).
    local line, host = global("OpenMailArithmeticLine"), global("OpenMailInvoiceFrame")
    if CS.IsTexture(line) and usable(host) then
        if not rules[line] then
            local t = host:CreateTexture(nil, "ARTWORK")
            t:SetTexture(Theme.bar)
            t:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 0.6)
            t:SetPoint("LEFT", line, "LEFT", 24, 0)
            t:SetPoint("RIGHT", line, "RIGHT", -14, 0)
            Theme:PixelLine(t, true)
            rules[line] = t
        end
        rules[line]:SetShown(dark)
        line:SetAlpha(dark and 0 or 1)
    end
    local note = global("ConsortiumMailFrame")
    if not usable(note) then return end
    for _, key in ipairs(CONSORTIUM) do paper(note[key], dark, C.text) end
    local paid = note.CommissionPaidDisplay
    if usable(paid) then
        paper(paid.CommissionPaidText, dark, C.text)
        texts(paid.MoneyDisplayFrame, dark, C.inkSoft)
        if CS.IsTexture(paid.Separator) and dark then
            local h = C.hairStrong
            paid.Separator:SetVertexColor(h[1], h[2], h[3], 1)
        end
    end
end

function MO.RuleOf(line) return rules[line] end  -- tests

function MO.Paint()
    local win = global("OpenMailFrame")
    if not isWidget(win) then return end
    CS.Window(win, "OpenMailFrame")
    if PS.Once(win) then CS.Strip(win) end  -- portrait, the trainer bar over the attachments
    local dark = ML.Dark()
    ML.Well(win, global("OpenMailScrollFrame"), STATIONERY, dark)
    body(dark)
    invoice(dark)
    -- Head: from and subject.
    Parts.Ink(global("OpenMailSenderLabel"), "label", C.dim)
    Parts.Ink(global("OpenMailSubjectLabel"), "label", C.dim)
    local sender = global("OpenMailSender")
    if isWidget(sender) then Parts.Ink(sender.Name, "labelBold", C.text) end
    Parts.Ink(global("OpenMailSubject"), "label", C.inkSoft)
    -- "Take attachments" is white, "no attachments" grey: Blizzard's colour, BoroUI's face.
    local hint = global("OpenMailAttachmentText")
    if isWidget(hint) and type(hint.SetFont) == "function" then hint:SetFont(Theme.body, Theme.fs.xs, Theme:Flags("")) end
    ML.ItemSlot(global("OpenMailLetterButton"))
    ML.ItemSlot(global("OpenMailMoneyButton"))
    for i = 1, ATTACHMENTS do ML.ItemSlot(global("OpenMailAttachmentButton" .. i)) end
    for _, name in ipairs(BUTTONS) do CS.Button(global(name)) end  -- no hot button: nothing here is the one action
    Parts.PaintInks()
end

local EVENTS = { "MAIL_INBOX_UPDATE", "CLOSE_INBOX_ITEM", "MAIL_SUCCESS", "MAIL_FAILED", "PLAYER_MONEY" }
MO.watch = PS.Watcher("OpenMailFrame", function() MO.Paint() end, EVENTS)
function MO.IsOn() return MO.on == true end

Skin:Register("OpenMailFrame", "Blizzard_MailFrame", function()
    local win = global("OpenMailFrame")
    if not isWidget(win) then return end
    MO.on = true
    -- Painted before the first letter: the colour of the text is set before Blizzard fills it.
    MO.Paint()
    MO.watch.Attach(win)
end)
