local _, ns = ...

-- The mailbox (Blizzard_MailFrame/MailFrame.xml, MailFrame.lua; WoW Forever loads the mainline
-- window): MailFrame with the tabs inbox and send mail, here the window, the inbox and the pieces
-- the three mail files share. Send mail is Skins/MailSend.lua, the opened letter (OpenMailFrame)
-- Skins/MailOpen.lua.
-- No hook, no script and no field on Blizzard's frames (see Skins/Panels.lua). Opening, taking,
-- returning, deleting and sending mail stay Blizzard's scripts; BoroUI adds no function.
--   inbox   MailItem1..7 are plain frames; only the 37 px button in each opens the letter. Rows
--           without the border art, the symbol in a dark box (Blizzard's quality border, the
--           C.O.D. mark and the count stay), read and unread told apart as Blizzard does (it
--           desaturates the symbol of a read letter; that state is read, never written), the
--           open letter with the gold tint. The time left keeps Blizzard's colour codes.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local ML = {}
ns.MailSkin = ML

local slots = setmetatable({}, { __mode = "k" })   -- button -> plate
local fields = setmetatable({}, { __mode = "k" })  -- edit box -> plate
local wells = setmetatable({}, { __mode = "k" })   -- scroll frame -> plate on BoroUI's card
local rows = setmetatable({}, { __mode = "k" })    -- MailItem frame -> { pick = plate }
local CROP = { 0.08, 0.92, 0.08, 0.92 }
local STATE = { "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetCheckedTexture" }
local SLOT_KEEP = { "Icon", "icon", "IconBorder", "IconOverlay", "IconOverlay2" }
local ROWS = 7

local regionScratch = {}   -- reused list for GetRegions (no table per paint)
local function global(name) return rawget(_G, name) end
ML.Global = global

-- Not forbidden, and not a protected frame in combat.
local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden()) and CS.Free(f)
end
ML.Usable = usable

-- Dark surface with light text, or Blizzard's stationery under its dark ink: the setting "Dunkel
-- mit heller Schrift" of the page "Fenster" (skinLook.questDark), as for quest and gossip texts.
function ML.Dark()
    local look = ns.Config:Get("skinLook")
    return not look or look.questDark ~= false
end

-- Blizzard's ink for letters on stationery (the colour of its own font object).
function ML.PaperInk()
    local f = global("MailTextFontNormal")
    if isWidget(f) and type(f.GetTextColor) == "function" then return f:GetTextColor() end
end

local function wash(tex, color, alpha)
    if not CS.IsTexture(tex) then return end
    tex:SetTexture(Theme.bar)
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetVertexColor(color[1], color[2], color[3], 1)
    tex:SetAlpha(alpha)
    tex:SetBlendMode("BLEND")
end

-- A button that carries a symbol (the letter of an inbox row, an attachment to send): the slot
-- art goes, a dark box stays. The symbol itself, Blizzard's quality border and overlays, count
-- and texts are kept. `keep`: further textures by name. The normal texture of an attachment to
-- send is its symbol and comes with the first item, so it is cropped on every paint.
function ML.Slot(b, keep)
    if not usable(b) then return end
    if not slots[b] then
        local stay = {}
        for _, key in ipairs(SLOT_KEEP) do
            if CS.IsTexture(b[key]) then stay[b[key]] = true end
        end
        for _, get in ipairs(STATE) do
            local t = type(b[get]) == "function" and b[get](b)
            if CS.IsTexture(t) then stay[t] = true end
        end
        for _, name in ipairs(keep or {}) do
            local t = global(name)
            if CS.IsTexture(t) then stay[t] = true end
        end
        CS.Strip(b, stay)
        local icon = CS.IsTexture(b.Icon) and b.Icon or b.icon
        if CS.IsTexture(icon) then icon:SetTexCoord(unpack(CROP)) end
        if type(b.GetHighlightTexture) == "function" then Parts.Wash(b:GetHighlightTexture(), 0) end
        if type(b.GetCheckedTexture) == "function" then wash(b:GetCheckedTexture(), C.gold, 0.22) end
        slots[b] = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
    end
    local normal = type(b.GetNormalTexture) == "function" and b:GetNormalTexture()
    if CS.IsTexture(normal) then normal:SetTexCoord(unpack(CROP)) end
end
function ML.SlotOf(b) return slots[b] end  -- tests

-- An item button of the opened letter (ItemButtonTemplate: its normal texture is slot art).
function ML.ItemSlot(b)
    if not usable(b) then return end
    Skin.ItemSlot(b)
    if PS.Once(b) and type(b.GetHighlightTexture) == "function" then Parts.Wash(b:GetHighlightTexture(), 0) end
end

-- An edit box as a BoroUI field: Blizzard's border pieces go (they are named textures of the box,
-- not keyed), the label beside it reads dim. The plate sits where Blizzard's border sat: a little
-- wider than the box, so the text does not touch the edge. `keep`: textures that stay (the coin).
function ML.Field(box, keep)
    if not usable(box) then return end
    if not fields[box] then
        CS.Strip(box, keep)
        local anchor = CreateFrame("Frame", nil, box)
        anchor:SetPoint("TOPLEFT", box, "TOPLEFT", -6, -1)
        anchor:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 2, 1)
        fields[box] = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, keepRing = true,
            anchor = anchor })
    end
    Parts.Ink(box, "label", C.text)
    if type(box.GetRegions) ~= "function" then return end
    local n = Skin.Collect(regionScratch, box:GetRegions())
    for i = 1, n do
        local r = regionScratch[i]
        if isWidget(r) and not CS.IsTexture(r) and type(r.SetFont) == "function" then Parts.Ink(r, "label", C.dim) end
    end
end
function ML.FieldOf(box) return fields[box] end  -- tests

-- The well under a text area: a plate on BoroUI's card (never a region of Blizzard's scroll
-- frame), which follows the scroll frame's size. Blizzard sets the stationery again for every
-- letter; alpha survives SetTexture. `on` false: Blizzard's stationery shows, no well.
function ML.Well(win, scroll, stationery, on)
    local o = CS.Card(win)
    if not o or not usable(scroll) then return end
    local p = wells[scroll]
    if not p then
        p = Theme:Plate(o.frame, { anchor = scroll, radius = R.nest, fill = C.wellDeep, ring = C.hair, inset = -3,
            layer = "BORDER" })
        wells[scroll] = p
    end
    p:SetShown(on and type(scroll.IsVisible) == "function" and scroll:IsVisible() and true or false)
    for _, name in ipairs(stationery) do
        local t = global(name)
        if CS.IsTexture(t) then t:SetAlpha(on and 0 or 1) end
    end
    Parts.ScrollBar(scroll.ScrollBar)
    return p
end
function ML.WellOf(scroll) return wells[scroll] end  -- tests

-- One row of the inbox. Blizzard colours sender and subject on every update (gold and white for
-- an unread letter, grey for a read one); BoroUI's inks keep that difference without gold.
local function row(i)
    local name = "MailItem" .. i
    local f = global(name)
    if not usable(f) then return end
    local b = isWidget(f.Button) and f.Button or global(name .. "Button")
    local st = rows[f]
    if not st then
        CS.Strip(f)
        st = { pick = Theme:Plate(f, { radius = R.nest, fill = C.tint, ring = false, inset = 1 }) }
        rows[f] = st
    end
    ML.Slot(b, { name .. "ButtonCODBackground" })
    local icon = isWidget(b) and b.Icon
    local read = CS.IsTexture(icon) and type(icon.IsDesaturated) == "function" and icon:IsDesaturated() and true or false
    local open = isWidget(b) and type(b.GetChecked) == "function" and b:GetChecked() and b:IsShown() and true or false
    st.pick:SetShown(open)
    st.read, st.open = read, open
    Skin.Font(global(name .. "Sender"), read and "label" or "labelBold", open and C.lite or read and C.dim or C.text)
    Skin.Font(global(name .. "Subject"), "hint", read and C.dimmer or C.inkSoft)
    -- The time left: Blizzard's own colour codes (days in green, the last day in red) stay.
    local expire = global(name .. "ExpireTime")
    local fs = isWidget(expire) and type(expire.GetFontString) == "function" and expire:GetFontString()
    if isWidget(fs) and type(fs.SetFont) == "function" then fs:SetFont(Theme.body, Theme.fs.micro, Theme:Flags("")) end
end
function ML.RowState(f) return rows[f] end  -- tests

local function inbox()
    local box = global("InboxFrame")
    if not usable(box) then return end
    Skin.Hide(global("InboxFrameBg"))
    for i = 1, ROWS do row(i) end
    local page = ns.MerchantSkin.PageButton
    page(box.PrevPageButton)
    page(box.NextPageButton)
    Parts.Ink(global("InboxCurrentPage"), "label", C.dim)
    Parts.Ink(global("InboxTooMuchMailText"), "label", C.text)
    CS.Button(box.OpenAllMail)  -- quiet: the inbox has no hot button
end

function ML.Paint()
    local win = global("MailFrame")
    if not isWidget(win) then return end
    CS.Window(win, "MailFrame")
    if PS.Once(win) then CS.Strip(win) end  -- portrait and the button bar of ButtonFrameTemplate
    PS.Tab(global("MailFrameTab1"))
    PS.Tab(global("MailFrameTab2"))
    inbox()
    for _, paint in ipairs(ML.painters) do paint(win) end
    Parts.PaintInks()
end
ML.painters = {}  -- further parts in the window (send mail, Skins/MailSend.lua)

local EVENTS = { "MAIL_INBOX_UPDATE", "MAIL_SEND_INFO_UPDATE", "MAIL_SEND_SUCCESS", "MAIL_SUCCESS", "MAIL_FAILED",
    "MAIL_LOCK_SEND_ITEMS", "MAIL_UNLOCK_SEND_ITEMS", "PLAYER_MONEY" }
ML.watch = PS.Watcher("MailFrame", function() ML.Paint() end, EVENTS)
function ML.IsOn() return ML.on == true end

Skin:Register("MailFrame", "Blizzard_MailFrame", function()
    local win = global("MailFrame")
    if not isWidget(win) then return end
    ML.on = true
    ML.Paint()
    ML.watch.Attach(win)
end)
