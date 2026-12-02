local _, ns = ...

-- The send mail page of the mailbox (SendMailFrame in Blizzard_MailFrame/MailFrame.xml): recipient
-- and subject as BoroUI fields, the letter on a well instead of stationery, the attachment places
-- as equal boxes, "send money" and "C.O.D." as quiet radio buttons, the money fields, the postage
-- with its number in gold, "Send" as the one hot button.
-- Blizzard places the attachments and sizes the text area on every update (SendMailFrame_Update);
-- BoroUI anchors none of them: boxes are plates on the buttons, the well follows the scroll frame.
-- What carries meaning stays Blizzard's: the red postage a player cannot pay, the grey "C.O.D."
-- without an attachment, the red error line, the dark filter while an item waits for a
-- confirmation. No hook, no script, no field (see Skins/Panels.lua).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local ML = ns.MailSkin
local global, usable = ML.Global, ML.Usable

local ATTACHMENTS = 16
local STATIONERY = { "SendStationeryBackgroundLeft", "SendStationeryBackgroundRight" }
local COINS = { "gold", "silver", "copper" }
local DENOMINATIONS = { "GoldButton", "SilverButton", "CopperButton" }
local OWN_FONT = "^BoroUIFontCopy_"

local function isSecret(v) return issecretvalue and issecretvalue(v) end

-- A label Blizzard colours itself (gold while it can be chosen, grey while not): only its gold
-- becomes text ink, the grey stays.
local function quietGold(fs)
    if not isWidget(fs) or type(fs.GetTextColor) ~= "function" then return end
    if type(fs.SetFont) == "function" then fs:SetFont(Theme.body, Theme.fs.sm, Theme:Flags("")) end
    local r, g, b = fs:GetTextColor()
    if isSecret(r) or not r then return end
    if r > 0.95 and g > 0.74 and g < 0.9 and b < 0.15 then fs:SetTextColor(C.text[1], C.text[2], C.text[3]) end
end

-- UIRadioButtonTemplate: the ring in smoke, the dot in gold (the choice), the pointer as a light.
local function radio(b)
    if not usable(b) then return end
    if PS.Once(b) then
        Skin.Tint(type(b.GetNormalTexture) == "function" and b:GetNormalTexture(), C.dim, true)
        Skin.Tint(type(b.GetCheckedTexture) == "function" and b:GetCheckedTexture(), C.gold, true)
        local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
        if CS.IsTexture(h) then
            Skin.Tint(h, C.lite, true)
            h:SetAlpha(0.25)
        end
    end
    local name = type(b.GetName) == "function" and b:GetName()
    quietGold(isWidget(b.text) and b.text or (type(name) == "string" and global(name .. "Text")))
end

-- The amount of a money frame in gold (a number). Blizzard switches the font object of the three
-- coin buttons between white and red (SetMoneyFrameColor: red = more than the player has); only
-- the white one is replaced, by a copy with the same face and size, so widths stay.
local function goldNumber(frame)
    if not usable(frame) then return end
    for _, key in ipairs(DENOMINATIONS) do
        local b = frame[key]
        local font = usable(b) and type(b.GetNormalFontObject) == "function" and b:GetNormalFontObject()
        local name = isWidget(font) and type(font.GetName) == "function" and font:GetName()
        if type(name) == "string" and not name:find(OWN_FONT) and type(font.GetTextColor) == "function" then
            local r, g, bl = font:GetTextColor()
            if r and not isSecret(r) and r > 0.95 and g > 0.95 and bl > 0.95 then
                b:SetNormalFontObject(PS.FontCopy(name, "gold"))
            end
        end
    end
end
ML.GoldNumber = goldNumber

-- The label of a frame (its first font string): "Postage:".
local function label(frame, role, ink)
    if not usable(frame) or type(frame.GetRegions) ~= "function" then return end
    for _, r in ipairs({ frame:GetRegions() }) do
        if isWidget(r) and not CS.IsTexture(r) and type(r.SetFont) == "function" then Parts.Ink(r, role, ink) end
    end
end

-- The letter: light ink on the well, or Blizzard's ink on its stationery.
local function body(dark)
    local box = global("SendMailBodyEditBox")
    if not usable(box) or type(box.SetTextColor) ~= "function" then return end
    if dark then
        box:SetTextColor(C.text[1], C.text[2], C.text[3])
    else
        local r, g, b = ML.PaperInk()
        if r then box:SetTextColor(r, g, b) end
    end
end

function ML.PaintSend(win)
    local f = global("SendMailFrame")
    if not usable(f) then return end
    if PS.Once(f) then
        local coin = global("SendMailErrorCoin")
        CS.Strip(f, CS.IsTexture(coin) and { [coin] = true } or nil)  -- the four trainer bars
    end
    local dark = ML.Dark()
    ML.Well(win, global("SendMailScrollFrame"), STATIONERY, dark)
    body(dark)
    ML.Field(global("SendMailNameEditBox"))
    ML.Field(global("SendMailSubjectEditBox"))
    for i = 1, ATTACHMENTS do ML.Slot(global("SendMailAttachment" .. i)) end
    -- Money to send or to ask for.
    Parts.Ink(global("SendMailMoneyText"), "hint", C.dim)
    local money = global("SendMailMoney")
    if usable(money) then
        for _, key in ipairs(COINS) do
            local box = money[key]
            ML.Field(box, isWidget(box) and CS.IsTexture(box.texture) and { [box.texture] = true } or nil)
        end
    end
    radio(global("SendMailSendMoneyButton"))
    radio(global("SendMailCODButton"))
    -- Postage and the player's own money. The money line itself is Blizzard's; its frame art goes.
    local cost = global("SendMailCostMoneyFrame")
    label(cost, "label", C.dim)
    goldNumber(cost)
    PS.Quiet(global("SendMailMoneyInset"))
    PS.Quiet(global("SendMailMoneyBg"))
    CS.Button(global("SendMailCancelButton"))
    local send = global("SendMailMailButton")
    if usable(send) then Parts.Button(send, true) end
end

ML.painters[#ML.painters + 1] = function(win) ML.PaintSend(win) end
