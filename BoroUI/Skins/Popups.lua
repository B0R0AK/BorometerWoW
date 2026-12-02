local _, ns = ...

-- Blizzard's confirmation dialogs StaticPopup1..4 (Blizzard_StaticPopup_Game/GameDialog.xml, the
-- 12.x build WoW Forever runs): an opaque BoroUI plate with the light edge instead of the metal
-- frame and the see-through black, the text in BoroUI's face, the first button hot and the others
-- quiet, edit box, money input, item place, dropdown and close in the same picture.
--
-- These dialogs confirm protected actions (delete, trade, buy, talents), so the limits are hard:
--   * Nothing is written into a dialog's table or a button's table, no script is set or hooked on
--     them, and nothing of StaticPopup_* or StaticPopupDialogs is hooked or read.
--   * The dialog is a ResizeLayoutFrame: its Layout measures every child and region of the dialog
--     and reads ignoreInLayout from each. So the dialog itself gets no region and no child. The
--     plate is made of regions of Blizzard's own child `BG` (a plain frame, all points, parent
--     level), the signal is BoroUI's child of `BG`. ButtonContainer and ItemFrame are layout
--     frames too: only their buttons (plain widgets) carry plates.
--   * The four frames are reused for every dialog. The look is painted once per frame; what
--     Blizzard sets again per show (SubText:SetFontObject in SetupText, the close button's
--     atlases, the colour of the item name) is painted again when BoroUI's child is shown, which
--     is inside Blizzard's Show and before its Resize, so the text is measured in BoroUI's face.
-- Left alone: the alert icon (Blizzard sets a texture per dialog, some are item art), the money
-- display, the progress bar, the cover and the spinner, inserted frames of other systems.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin

local PP = {}
ns.PopupSkin = PP

local plates = setmetatable({}, { __mode = "k" })  -- dialog -> plate (on its BG)
local seen = setmetatable({}, { __mode = "k" })
local COUNT = 4
local INSET = 3

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function once(obj)
    if not isWidget(obj) or seen[obj] then return false end
    seen[obj] = true
    return true
end

-- The face of BoroUI at the size the text has now (Blizzard's fonts here follow the player's
-- text size setting; `object` names the font object whose size is the current one).
local function face(fs, file, color, object)
    if not isWidget(fs) or type(fs.SetFont) ~= "function" or type(fs.GetFont) ~= "function" then return end
    local src = object and rawget(_G, object)
    local _, size = fs:GetFont()
    if isWidget(src) and type(src.GetFont) == "function" then
        local _, s = src:GetFont()
        if ns.IsPlain(s) and s > 0 then size = s end
    end
    if not ns.IsPlain(size) or size <= 0 then size = Theme.fs.sm end
    fs:SetFont(file, size, Theme:Flags(""))
    if color then fs:SetTextColor(color[1], color[2], color[3], 1) end
end

-- One button (StaticPopupButtonTemplate: red state textures cut by tex coords, no Left/Right).
local function button(b, hot)
    if not usable(b) or not CS.Free(b) then return end
    if once(b) then
        for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
            local t = type(b[get]) == "function" and b[get](b)
            if CS.IsTexture(t) then
                t:SetTexCoord(0, 1, 0, 1)
                if get ~= "GetHighlightTexture" then t:SetAlpha(0) end
            end
        end
        Parts.Button(b, hot)
        if hot then
            -- Parts.Button made the normal texture the gold plate; it shows again.
            local n = b:GetNormalTexture()
            if CS.IsTexture(n) then n:SetAlpha(1) end
        end
    end
end

local function editBox(box)
    if not usable(box) then return end
    if once(box) then Skin.Hide(box.NineSlice) end  -- TooltipBackdropTemplate
    Parts.EditBox(box)
    Parts.Ink(box.Instructions, "hint", C.dimmer)
end

local function close(b)
    if not usable(b) or not CS.Free(b) then return end
    if once(b) then Parts.Close(b) end
end

function PP.Paint(p)
    if not usable(p) or not usable(p.BG) then return end
    local bg = p.BG
    if not plates[p] then
        Skin.Hide(bg.Top)
        Skin.Hide(bg.Bottom)
        plates[p] = Theme:Plate(bg, { radius = R.popover, grad = Theme.grad.surfTip, alpha = 1, ring = C.hairStrong,
            lit = true, keepRing = true, inset = INSET })
        Skin.Tint(p.Separator, C.hairStrong)
    end
    face(p.Text, Theme.body, C.text, "UserScaledFontGameHighlight")
    face(p.ConfirmText, Theme.body, C.inkSoft, "UserScaledFontGameHighlight")
    face(p.SubText, Theme.body, C.dim)
    local box = p.ButtonContainer
    local list = usable(box) and type(box.Buttons) == "table" and box.Buttons or nil
    for i = 1, 4 do
        local b = (list and list[i]) or (usable(box) and box["Button" .. i]) or nil
        button(b, i == 1)
    end
    button(p.ExtraButton, false)
    editBox(p.EditBox)
    local money = p.MoneyInputFrame
    if usable(money) then
        for _, key in ipairs({ "gold", "silver", "copper" }) do editBox(money[key]) end
    end
    if usable(p.Dropdown) then Parts.Dropdown(p.Dropdown) end
    close(p.CloseButton)
    local item = p.ItemFrame  -- a layout frame: its regions are only made invisible or get a face
    if usable(item) then
        Skin.Hide(item.NameFrame)
        if usable(item.Item) and CS.Free(item.Item) then Skin.ItemSlot(item.Item) end
        face(item.Text, Theme.bodyBold, nil)
    end
    Parts.PaintInks()
end
function PP.Plate(p) return plates[p] end  -- tests

-- Blizzard shows a dialog: BoroUI's child of BG is shown with it. Painted now (before Blizzard
-- measures) and one frame later (after its OnShow work).
local function attach(p)
    local bg = p.BG
    if CS.ProbeOf(bg) then return end
    local pending = false
    local function paint() ns.Debug.Guard("Skin:StaticPopups", PP.Paint, p) end
    local function later()
        pending = false
        if type(bg.IsVisible) == "function" and bg:IsVisible() then paint() end
    end
    CS.Probe(bg, function()
        paint()
        if pending then return end
        pending = true
        C_Timer.After(0, later)
    end)
end

function PP.IsOn() return PP.on == true end

Skin:Register("StaticPopups", "Blizzard_StaticPopup_Game", function()
    for i = 1, COUNT do
        local p = rawget(_G, "StaticPopup" .. i)
        if usable(p) and usable(p.BG) then
            PP.on = true
            PP.Paint(p)
            attach(p)
        end
    end
end)
