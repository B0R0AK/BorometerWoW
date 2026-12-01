local _, ns = ...

-- Mail in detail (wish 30.11.2026, screenshots of inbox and send mail). The windows themselves go
-- through Skin.Window (Skins/Windows.lua: MailFrame, OpenMailFrame); this adds what the generic
-- skin does not reach, read from Forever's Blizzard_MailFrame/MailFrame.xml:
--   inbox      the parchment (InboxFrameBg) off, each MailItem row without its border art, a
--              hairline between rows, the item slot as a Borometer slot, the page arrows quiet;
--   send mail  the stationery (SendStationeryBackground*) off, the writing area a dark well, the
--              trainer bars off, attachment slots and the money edge as Borometer fields;
--   open mail  stationery and bars off, the body in a well.
-- Mail and invoice text is dark ink for parchment (MailTextFontNormal, InvoiceTextFont*); on the
-- dark surface it becomes Borometer text ink. Stationery is set again for every letter;
-- alpha 0 survives SetTexture.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local function hide(name)
    local t = _G[name]
    if isWidget(t) then t:SetAlpha(0) end
end

local function textures(frame, fn)
    if not isWidget(frame) then return end
    for _, r in ipairs({ frame:GetRegions() }) do
        if isWidget(r) and r:IsObjectType("Texture") then fn(r) end
    end
end

local function slot(b)
    if not isWidget(b) or not Skin.Once(b) then return end
    textures(b, function(t)
        if t ~= b.Icon and t ~= b.icon and t ~= b.IconBorder and t ~= b.IconOverlay and t ~= b.IconOverlay2 then
            t:SetAlpha(0)
        end
    end)
    local icon = b.Icon or b.icon or _G[(b:GetName() or "") .. "Icon"]
    if isWidget(icon) and type(icon.SetTexCoord) == "function" then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
end

local function arrow(b)
    if not isWidget(b) then return end
    for _, t in ipairs({ b:GetNormalTexture(), b:GetPushedTexture(), b:GetDisabledTexture() }) do
        if isWidget(t) then Skin.Tint(t, C.dim, true) end
    end
end

local function inkFonts()
    for _, name in ipairs({ "MailTextFontNormal", "InvoiceTextFontNormal", "InvoiceTextFontSmall" }) do
        local f = _G[name]
        if type(f) == "table" and type(f.SetTextColor) == "function" then f:SetTextColor(C.text[1], C.text[2], C.text[3]) end
    end
end

local function inbox()
    hide("InboxFrameBg")
    for i = 1, 7 do
        local row = _G["MailItem" .. i]
        if isWidget(row) and Skin.Once(row) then
            textures(row, function(t) t:SetAlpha(0) end)
            Theme:Hairline(row, row, "bottom", C.hair)
            slot(row.Button or _G["MailItem" .. i .. "Button"])
            Skin.Font(_G["MailItem" .. i .. "Sender"], "labelBold", C.text)
            Skin.Font(_G["MailItem" .. i .. "Subject"], "hint", C.inkSoft)
        end
    end
    local box = InboxFrame
    if isWidget(box) then
        arrow(box.PrevPageButton)
        arrow(box.NextPageButton)
    end
end

local function sendMail()
    local f = SendMailFrame
    if not isWidget(f) then return end
    textures(f, function(t) if t ~= SendMailErrorCoin then t:SetAlpha(0) end end)
    hide("SendStationeryBackgroundLeft")
    hide("SendStationeryBackgroundRight")
    -- Plates once (this runs on every show; review 30.11.2026: new plates per show grew memory).
    if isWidget(SendMailScrollFrame) and Skin.Once(SendMailScrollFrame) then
        Theme:Plate(SendMailScrollFrame, { radius = Theme.radius.control, fill = C.wellDeep, ring = C.hairStrong, inset = -2 })
    end
    for i = 1, 16 do slot(_G["SendMailAttachment" .. i]) end
    if isWidget(SendMailMoneyBg) and Skin.Once(SendMailMoneyBg) then
        Skin.StripTextures(SendMailMoneyBg)
        Skin.Field(SendMailMoneyBg)
    end
end

local function openMail()
    hide("OpenStationeryBackgroundLeft")
    hide("OpenStationeryBackgroundRight")
    hide("OpenMailHorizontalBarLeft")
    if isWidget(OpenMailFrame) then
        textures(OpenMailFrame, function(t)
            local tex = t.GetTexture and t:GetTexture()
            if type(tex) == "string" and tex:find("HorizontalBar") then t:SetAlpha(0) end
        end)
    end
    hide("OpenMailArithmeticLine")
    if isWidget(OpenMailScrollFrame) and Skin.Once(OpenMailScrollFrame) then
        Theme:Plate(OpenMailScrollFrame, { radius = Theme.radius.control, fill = C.wellDeep, ring = C.hairStrong, inset = -2 })
    end
    for i = 1, 16 do slot(_G["OpenMailAttachmentButton" .. i]) end
end

Skin:Register("MailDetails", "Blizzard_MailFrame", function()
    inkFonts()
    inbox()
    sendMail()
    openMail()
    -- Stationery and slots come again with each letter shown.
    if isWidget(OpenMailFrame) then
        OpenMailFrame:HookScript("OnShow", function() ns.Debug.Guard("Skin:MailDetails", openMail) end)
    end
    if isWidget(SendMailFrame) then
        SendMailFrame:HookScript("OnShow", function() ns.Debug.Guard("Skin:MailDetails", sendMail) end)
    end
end)
