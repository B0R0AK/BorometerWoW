local _, ns = ...

-- Surface ("card", "head", "fade", "none") and input of Blizzard's chat windows.
-- The card's frame is the geometry; its child `skin` fades with the part "surface".
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.ChatParts

local K = {}
ns.ChatCard = K

-- Functions of k (the surfaces) and e (the input's parts) also draw the picture on the settings page.
local HEAD = 26   -- height of the head band above the messages (the tabs sit in it)
local VEIL = 12   -- the soft edge over the top line of the messages
local EDIT_ART = { "Left", "Right", "Mid", "FocusLeft", "FocusRight", "FocusMid" }

local function cfg() return ns.Config:Get("chatskin") end

K.cards = setmetatable({}, { __mode = "k" })
K.edits = setmetatable({}, { __mode = "k" })
K.HEAD = HEAD
local cards, edits = K.cards, K.edits
local sizes = setmetatable({}, { __mode = "k" })     -- Blizzard's font size per window
local fadeSet = setmetatable({}, { __mode = "k" })   -- windows whose text fading BoroUI changed

-- Input: style "plate", "line" or "none"; Blizzard's art and focus frame go.
function K.PaintInput(e)
    local o = cfg()
    local style = o.input or "plate"
    e.plate:SetShown(style == "plate")
    e.line:SetShown(style == "line")
    local c = e.focus and C.gold or C.hairStrong
    e.plate:SetRing(c)
    e.line:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    local a = o.inputHeader == false and 0 or 1
    for _, h in ipairs(e.heads) do h:SetAlpha(a) end
end
function K.PaintEdit(box)
    if edits[box] then K.PaintInput(edits[box]) end
end
function K.Input(box)
    local e = { heads = {} }
    e.plate = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = 2, keepRing = true })
    e.line = box:CreateTexture(nil, "BORDER")
    e.line:SetTexture(Theme.bar)
    Theme:PixelLine(e.line, true)
    e.line:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 4, 4)
    e.line:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -4, 4)
    return e
end

function K.SkinEdit(box, name, cf)
    if not isWidget(box) or edits[box] then return end
    for _, k in ipairs(EDIT_ART) do Parts.HideArt(_G[name .. k]) end
    local e = K.Input(box)
    -- The channel head ("Say:"): BoroUI only sets its alpha.
    for _, k in ipairs({ "Header", "HeaderSuffix" }) do
        local h = _G[name .. k]
        if isWidget(h) then e.heads[#e.heads + 1] = h end
    end
    if isWidget(box.header) then Theme:SetRole(box.header, "labelBold", C.lite) end
    edits[box] = e
    box:HookScript("OnEditFocusGained", function()
        e.focus = true
        K.PaintEdit(box)
        Parts.SetTyping(cf, true)
    end)
    box:HookScript("OnEditFocusLost", function()
        e.focus = false
        K.PaintEdit(box)
        Parts.SetTyping(cf, false)
    end)
    K.PaintEdit(box)
end

-- The input as wide as the card; a post-hook on SetPoint puts it back when Blizzard moves it.
function K.HoldEdit(box, cf)
    local k = cards[cf]
    if not isWidget(box) or not k or k.placeBox then return end
    local placing = false
    local function placeBox()
        if placing then return end
        placing = true
        box:ClearAllPoints()
        if cfg().inputPos == "above" then
            box:SetPoint("BOTTOMLEFT", k.card, "TOPLEFT", 0, 4)
            box:SetPoint("BOTTOMRIGHT", k.card, "TOPRIGHT", 0, 4)
        else
            box:SetPoint("TOPLEFT", k.card, "BOTTOMLEFT", 0, -4)
            box:SetPoint("TOPRIGHT", k.card, "BOTTOMRIGHT", 0, -4)
        end
        placing = false
    end
    k.placeBox = placeBox
    hooksecurefunc(box, "SetPoint", function() if not placing then placeBox() end end)
    placeBox()
end

-- k.top: how far the surface stands above the messages.
function K.SetTop(k)
    k.head:SetHeight(math.max(1, k.top - 2))
    k.headOnly:SetHeight(math.max(1, k.top))
end
-- Whether the surface reaches up behind the tabs.
function K.Band()
    local o = cfg()
    return Parts.Mode("tabs") ~= "never" and not ((o.surface or "fade") == "card" and o.head == false)
end

-- Window: around the messages, over the tab row and the button column.
function K.Place(cf)
    local k = cards[cf]
    if not k then return end
    local o = cfg()
    local bf = cf.buttonFrame
    local side = (isWidget(bf) and bf:IsShown() and not Parts.ColumnEmpty(cf) and bf:GetWidth()) or 0
    local left, right = -6, 10  -- the scroll bar sits inside the card on the right
    if side > 0 then
        if cf.buttonSide == "right" then right = right + side + 2 else left = left - side - 2 end
    end
    local band = K.Band()
    -- Docked windows: the card reaches up to the tab row.
    local top = HEAD + 4
    local dock = rawget(_G, "GENERAL_CHAT_DOCK")
    if band and cf.isDocked and isWidget(dock) then
        local dt, ct = dock:GetTop(), cf:GetTop()
        if dt and ct and dt > ct then top = math.max(top, math.floor(dt - ct + 3.5)) end
    end
    if not band then top = 4 end
    k.top, k.band = top, band
    k.card:ClearAllPoints()
    k.card:SetPoint("TOPLEFT", cf, "TOPLEFT", left, top)
    k.card:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", right, -6)
    K.SetTop(k)
    k.split:ClearAllPoints()
    k.splitOn = side > 0
    if k.splitOn then
        local x = cf.buttonSide == "right" and 4 or -4
        k.split:SetPoint("TOP", k.card, "TOP", 0, -(band and (top - 2) or 0) - 2)
        k.split:SetPoint("BOTTOM", k.card, "BOTTOM", 0, 4)
        k.split:SetPoint("LEFT", cf, cf.buttonSide == "right" and "RIGHT" or "LEFT", x, 0)
    end
end

-- Type, size and outline; size 0 keeps Blizzard's size of the window.
-- size: Blizzard's.
function K.Font(fs, size)
    local o = cfg()
    size = (tonumber(o.size) or 0) > 0 and o.size or size
    local file = (o.face and o.face ~= "all") and ns.Look:FontPath(o.face) or Theme.body
    Theme:ApplyOutline(fs, file, size, (o.edge and o.edge ~= "all") and o.edge or nil, "", 1)
end
local function paintFont(cf)
    if cfg().font ~= false and type(cf.SetFont) == "function" then K.Font(cf, sizes[cf] or 14) end
end

-- Blizzard's size of a window, from the tab menu or as found.
function K.SetBlizzardSize(cf, size)
    if isWidget(cf) and type(size) == "number" and size > 0 then sizes[cf] = size end
end

-- How long messages stay before they fade.
local function paintFading(cf)
    local v = cfg().fadeText or "blizz"
    if type(cf.SetFading) ~= "function" then return end
    if v == "blizz" then
        if not fadeSet[cf] then return end
        fadeSet[cf] = nil
        cf:SetFading(true)
        cf:SetTimeVisible(120)
    elseif v == "never" then
        fadeSet[cf] = true
        cf:SetFading(false)
    else
        fadeSet[cf] = true
        cf:SetFading(true)
        cf:SetTimeVisible(tonumber(v) or 120)
    end
end

local function gradient(tex, c, bottom, top, colors)
    colors[1].r, colors[1].g, colors[1].b, colors[1].a = c[1], c[2], c[3], bottom
    colors[2].r, colors[2].g, colors[2].b, colors[2].a = c[1], c[2], c[3], top
    tex:SetGradient("VERTICAL", colors[1], colors[2])
end

function K.PaintSurface(k)
    local o = cfg()
    local surf = o.surface or "fade"
    local alpha = o.alpha or 0.82
    k.card:SetAlpha(alpha)
    k.plate:SetShown(surf == "card")
    local band = surf == "card" and k.band
    k.head:SetShown(band)
    k.headLine:SetShown(band)
    k.split:SetShown(surf == "card" and k.splitOn)
    k.fadeLow:SetShown(surf == "fade")
    k.fadeHigh:SetShown(surf == "fade")
    k.headOnly:SetShown(surf == "head" and k.band)
    -- The soft top edge: card colour over the top line of the messages (card and head only).
    local veil = surf == "card" or (surf == "head" and k.band)
    k.veilTex:SetShown(veil)
    if veil then gradient(k.veilTex, Theme.grad.lift1[1], 0, alpha, k.veilColors) end
end

function K.Paint(cf)
    if not cards[cf] then return end
    K.PaintSurface(cards[cf])
    paintFont(cf)
    paintFading(cf)
end

-- Builds the surfaces behind a window.
function K.Surface(cf)
    local k = {}
    -- BoroUI's own frames under the messages, below everything of the chat.
    k.card = CreateFrame("Frame", nil, cf)
    k.card:SetFrameStrata("BACKGROUND")
    k.card:SetFrameLevel(0)
    k.skin = CreateFrame("Frame", nil, k.card)
    k.skin:SetAllPoints(k.card)
    k.plate = Theme:Plate(k.skin, { anchor = k.card, radius = R.popover, grad = Theme.grad.lift1,
        ring = C.hairStrong, keepRing = true, lit = true })
    local h, hs, p = C.pitch, C.hairStrong, C.pitch
    k.head = k.skin:CreateTexture(nil, "BORDER")
    k.head:SetTexture(Theme.bar)
    k.head:SetVertexColor(h[1], h[2], h[3], 0.55)
    k.head:SetPoint("TOPLEFT", k.card, "TOPLEFT", 2, -2)
    k.head:SetPoint("TOPRIGHT", k.card, "TOPRIGHT", -2, -2)
    k.headLine = k.skin:CreateTexture(nil, "ARTWORK")
    k.headLine:SetTexture(Theme.bar)
    k.headLine:SetVertexColor(hs[1], hs[2], hs[3], hs[4] or 1)
    Theme:PixelLine(k.headLine, true)
    k.headLine:SetPoint("TOPLEFT", k.head, "BOTTOMLEFT", 0, 0)
    k.headLine:SetPoint("TOPRIGHT", k.head, "BOTTOMRIGHT", 0, 0)
    k.split = k.skin:CreateTexture(nil, "ARTWORK")
    k.split:SetTexture(Theme.bar)
    k.split:SetVertexColor(hs[1], hs[2], hs[3], hs[4] or 1)
    Theme:PixelLine(k.split, false)
    k.fadeLow = k.skin:CreateTexture(nil, "BACKGROUND")
    k.fadeLow:SetTexture(Theme.bar)
    k.fadeLow:SetVertexColor(p[1], p[2], p[3], 0.85)
    k.fadeLow:SetPoint("BOTTOMLEFT", k.card, "BOTTOMLEFT", 0, 0)
    k.fadeLow:SetPoint("TOPRIGHT", k.card, "RIGHT", 0, 0)
    k.fadeHigh = k.skin:CreateTexture(nil, "BACKGROUND")
    k.fadeHigh:SetTexture(Theme.bar)
    k.fadeHigh:SetPoint("BOTTOMLEFT", k.card, "LEFT", 0, 0)
    k.fadeHigh:SetPoint("TOPRIGHT", k.card, "TOPRIGHT", 0, 0)
    gradient(k.fadeHigh, p, 0.85, 0, { CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0) })
    k.headOnly = CreateFrame("Frame", nil, k.skin)
    k.headOnly:SetPoint("TOPLEFT", k.card, "TOPLEFT", 0, 0)
    k.headOnly:SetPoint("TOPRIGHT", k.card, "TOPRIGHT", 0, 0)
    Theme:Plate(k.headOnly, { radius = R.popover, grad = Theme.grad.lift1, ring = C.hair, keepRing = true, lit = true })
    -- The veil lies over the messages, without a mouse area.
    k.veil = CreateFrame("Frame", nil, cf)
    k.veil:SetFrameLevel((cf:GetFrameLevel() or 1) + 4)
    k.veil:EnableMouse(false)
    k.veil:SetPoint("TOPLEFT", cf, "TOPLEFT", -2, 0)
    k.veil:SetPoint("TOPRIGHT", cf, "TOPRIGHT", 0, 0)
    k.veil:SetHeight(VEIL)
    k.veilTex = k.veil:CreateTexture(nil, "OVERLAY")
    k.veilTex:SetTexture(Theme.bar)
    k.veilTex:SetAllPoints(k.veil)
    k.veilColors = { CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0) }
    return k
end

-- The same for a chat window, once.
function K.Build(cf)
    if cards[cf] then return cards[cf] end
    if type(cf.GetFont) == "function" then
        local _, size = cf:GetFont()
        K.SetBlizzardSize(cf, size)
    end
    local k = K.Surface(cf)
    cards[cf] = k
    Parts.Add(cf, "surface", k.skin)
    Parts.Add(cf, "surface", k.veil)
    return k
end
