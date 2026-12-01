local _, ns = ...

-- Blizzard's standard chat (wish 01.12.2026: "Skinnen von Blizzards Standard-Chat"; redesigned the
-- same day: "sieht halbfertig aus"). Read from Blizzard's FloatingChatFrame.xml/.lua (12.x):
--   window      ChatFrameN with the textures in CHAT_FRAME_TEXTURES (Background, the eight edge
--               pieces, the button frame's background and edges). Blizzard fades them in on
--               mouse-over by SetAlpha (FCF_FadeInChatFrame); a post-hook keeps them at 0.
--   tabs        ChatFrameNTab: Left/Middle/Right, ActiveLeft/Middle/Right (selected, shown by
--               FCFTab_UpdateColors), HighlightLeft/Middle/Right; the "new message" glow stays.
--   buttons     ChatFrameNButtonFrame (cf.buttonFrame, 29 wide, beside the chat on cf.buttonSide)
--               with the minimize button; ChatFrame1's holds ChatFrameMenuButton,
--               ChatFrameChannelButton, the voice buttons and QuickJoinToastButton.
--   input       ChatFrameNEditBox: named Left/Right/Mid and FocusLeft/Right/Mid pieces.
-- The look: one card that stays (its own alpha, not Blizzard's faint fade), a head band in it
-- carrying the tabs (like the minimap's head), the button column inside the card behind a
-- hairline, square control plates behind the buttons, BoroUI's text type in the messages.
-- Whisper windows that open later (FCF_OpenTemporaryWindow) are skinned when they appear.
-- With Chattynator loaded this skin stays out (Chattynator draws the chat; Chattynator.lua).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget

ns.Config:Register("chatskin", { alpha = 0.82, font = true, head = true })
local function cfg() return ns.Config:Get("chatskin") end

local HEAD = 26   -- height of the head band above the messages (the tabs sit in it)
local placeSocial, socialBusy  -- below (social button), used by skinAll
local fullAlpha  -- below

local TEXTURES = { "Background", "TopLeftTexture", "BottomLeftTexture", "TopRightTexture", "BottomRightTexture",
    "LeftTexture", "RightTexture", "BottomTexture", "TopTexture", "ButtonFrameBackground",
    "ButtonFrameTopLeftTexture", "ButtonFrameBottomLeftTexture", "ButtonFrameTopRightTexture",
    "ButtonFrameBottomRightTexture", "ButtonFrameLeftTexture", "ButtonFrameRightTexture",
    "ButtonFrameBottomTexture", "ButtonFrameTopTexture" }
local TAB_ART = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
    "HighlightLeft", "HighlightMiddle", "HighlightRight" }
local EDIT_ART = { "Left", "Right", "Mid", "FocusLeft", "FocusRight", "FocusMid" }
local BUTTONS = { "QuickJoinToastButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
    "ChatFrameToggleVoiceMuteButton", "ChatFrameMenuButton" }

-- Art kept at alpha 0 (Blizzard fades it in on mouse-over).
local busy = false
local function keepHidden(region, alpha)
    if busy or alpha == 0 then return end
    busy = true
    region:SetAlpha(0)
    busy = false
end
local hooked = setmetatable({}, { __mode = "k" })
local function hide(region)
    if not isWidget(region) then return end
    region:SetAlpha(0)
    if not hooked[region] then
        hooked[region] = true
        hooksecurefunc(region, "SetAlpha", keepHidden)
        -- Also hidden: the button column's background stood as a coloured strip beside the card
        -- (tested 01.12.2026); a Show from Blizzard is undone.
        if region.Hide and region.Show then
            region:Hide()
            hooksecurefunc(region, "Show", function(self) self:Hide() end)
        end
    end
end

-- Tabs: text in the head band, no plate; the selected one bright with a short gold line under it
-- (selection carries gold, Glut rule), the others quiet, brighter under the pointer.
local tabParts = setmetatable({}, { __mode = "k" })
local function paintTab(tab, selected)
    local p = tabParts[tab]
    if not p then return end
    if selected == nil then selected = isWidget(tab.ActiveMiddle) and tab.ActiveMiddle:IsShown() end
    p.selected = selected and true or false
    p.mark:SetShown(p.selected)
    local c = (p.selected or p.over) and C.lite or C.text
    p.label:SetTextColor(c[1], c[2], c[3], 1)
end

-- The name: BoroUI's own label on the tab, the same text as Blizzard's (also a secret name: it is
-- handed on, never read), ignoring the tab's alpha. Blizzard fades tabs, the dock and the font
-- string in several ways; its names stayed dim in the head band after two tries (tested
-- 01.12.2026), so its font string goes and ours stays fully drawn.
local function syncLabel(tab)
    local p = tabParts[tab]
    if not p then return end
    local fs = tab:GetFontString()
    if isWidget(fs) then p.label:SetText(fs:GetText()) end
end

local function skinTab(tab)
    if not isWidget(tab) or tabParts[tab] then return end
    for _, k in ipairs(TAB_ART) do hide(tab[k]) end
    local p = {}
    -- Name and gold line on a frame of their own above the chat (MEDIUM strata, high level, its
    -- own alpha): on the tab itself they stayed dim after three tries (tested 01.12.2026), under
    -- whatever Blizzard draws or fades there.
    p.top = CreateFrame("Frame", nil, tab)
    p.top:SetAllPoints(tab)
    p.top:SetFrameStrata("MEDIUM")
    p.top:SetFrameLevel(math.min(9000, (tab:GetFrameLevel() or 1) + 30))
    p.top:EnableMouse(false)
    if p.top.SetIgnoreParentAlpha then p.top:SetIgnoreParentAlpha(true) end
    p.mark = p.top:CreateTexture(nil, "OVERLAY")
    p.mark:SetTexture(Theme.bar)
    p.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    p.mark:SetHeight(2)
    p.label = Theme:Text(p.top, nil, C.text, "labelBold")
    p.label:SetWordWrap(false)
    local fs = tab:GetFontString()
    if isWidget(fs) then
        -- Blizzard's own text, hidden, in the same type: the tab width it measures fits our name
        -- (with its narrower type the name was cut to "Gene...").
        Theme:SetRole(fs, "labelBold", C.text)
        p.label:SetPoint("LEFT", fs, "LEFT", 0, 0)
        fs:SetAlpha(0)
        hooksecurefunc(fs, "SetAlpha", function(self, a) if a and a > 0 then self:SetAlpha(0) end end)
        hooksecurefunc(fs, "SetText", function() syncLabel(tab) end)
    else
        p.label:SetPoint("CENTER")
    end
    p.mark:SetPoint("TOPLEFT", p.label, "BOTTOMLEFT", 0, -2)
    p.mark:SetPoint("TOPRIGHT", p.label, "BOTTOMRIGHT", 0, -2)
    tabParts[tab] = p
    if type(tab.SetText) == "function" then hooksecurefunc(tab, "SetText", function() syncLabel(tab) end) end
    tab:HookScript("OnEnter", function(self) p.over = true paintTab(self, p.selected) end)
    tab:HookScript("OnLeave", function(self) p.over = false paintTab(self, p.selected) end)
    syncLabel(tab)
    paintTab(tab)
end

-- Parts Blizzard fades with the chat (alpha down to 0.2 without the pointer) stay fully drawn.
local alphaHooked = setmetatable({}, { __mode = "k" })
local alphaBusy = false
fullAlpha = function(f)
    if not isWidget(f) or alphaHooked[f] then return end
    alphaHooked[f] = true
    hooksecurefunc(f, "SetAlpha", function(self, a)
        if alphaBusy or not a or a >= 1 then return end
        alphaBusy = true
        self:SetAlpha(1)
        alphaBusy = false
    end)
    f:SetAlpha(1)
end

-- The chat menu button (ChatFrameMenuButton): Blizzard's yellow bubble art is one picture with
-- its frame; it goes, a small menu glyph (three lines) in BoroUI's ink stands on the plate.
local function menuGlyph(b)
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if isWidget(t) then hide(t) end
    end
    for _, r in ipairs({ b:GetRegions() }) do
        if isWidget(r) and r.GetObjectType and r:GetObjectType() == "Texture" then hide(r) end
    end
    local c = C.text
    for i = -1, 1 do
        local line = b:CreateTexture(nil, "OVERLAY")
        line:SetTexture(Theme.bar)
        line:SetVertexColor(c[1], c[2], c[3], 1)
        line:SetSize(12, 2)
        line:SetPoint("CENTER", b, "CENTER", 0, i * 4)
    end
end

-- Buttons: a square control plate behind each, the icon stays Blizzard's.
local function skinButton(b)
    if not isWidget(b) or not Skin.Once(b) then return end
    -- The social button is a picture with its own dark frame; a plate behind it only darkened the
    -- look (tested 01.12.2026). It keeps Blizzard's picture, at full brightness.
    if b == rawget(_G, "QuickJoinToastButton") then
        local t = b.FriendsButton
        if isWidget(t) then
            t:SetDesaturated(false)
            t:SetVertexColor(1, 1, 1, 1)
        end
        return
    end
    -- Channel and voice buttons carry the icon apart from the button art (chatframe-button-up,
    -- -down, -highlight): the art goes, BoroUI's plate takes its place, the icon stays.
    if isWidget(b.Icon) then
        for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
            local t = type(b[get]) == "function" and b[get](b)
            if isWidget(t) then hide(t) end
        end
        local c = C.text
        b.Icon:SetVertexColor(c[1], c[2], c[3], 1)
    end
    local w = b:GetWidth() or 0
    local inset = w > 30 and math.floor((w - 24) / 2) or 1
    local plate = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, inset = inset, layer = "BACKGROUND" })
    b:HookScript("OnEnter", function() plate:SetFill(Theme.grad.lift3) plate:SetRing(C.ctlEdgeHi) end)
    b:HookScript("OnLeave", function() plate:SetFill(Theme.grad.lift2) plate:SetRing(C.ctlEdge) end)
end

-- Input ----------------------------------------------------------------------------------------
local function skinEdit(box, name)
    if not isWidget(box) or not Skin.Once(box) then return end
    for _, k in ipairs(EDIT_ART) do hide(_G[name .. k]) end
    local plate = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = 2, keepRing = true })
    box:HookScript("OnEditFocusGained", function() plate:SetRing(C.gold) end)
    box:HookScript("OnEditFocusLost", function() plate:SetRing(C.hairStrong) end)
    if isWidget(box.header) then Theme:SetRole(box.header, "labelBold", C.lite) end
end

-- Window -----------------------------------------------------------------------------------------
local cards = setmetatable({}, { __mode = "k" })

-- Card edges: around the messages, up over the tab row, and over the button column on its side.
local function placeCard(cf)
    local k = cards[cf]
    if not k then return end
    local bf = cf.buttonFrame
    local side = (isWidget(bf) and bf:IsShown() and bf:GetWidth() or 0)
    local left, right = -6, 10  -- the scroll bar and its arrows sit inside the card on the right
    if side > 0 then
        if cf.buttonSide == "right" then right = right + side + 2 else left = left - side - 2 end
    end
    local head = cfg().head ~= false
    -- Docked windows: the card reaches up to the tab row, wherever it is. Above the combat log
    -- Blizzard puts its filter bar ("My actions" / "What happened to me?") between the tabs and the
    -- messages; with a fixed head the band covered that bar and the tabs stood above the card
    -- (tested 01.12.2026). The band then holds both.
    local top = HEAD + 4
    local dock = rawget(_G, "GENERAL_CHAT_DOCK")
    if head and cf.isDocked and isWidget(dock) then
        local dt, ct = dock:GetTop(), cf:GetTop()
        if dt and ct and dt > ct then top = math.max(top, math.floor(dt - ct + 3.5)) end
    end
    k.card:ClearAllPoints()
    k.card:SetPoint("TOPLEFT", cf, "TOPLEFT", left, head and top or 4)
    k.head:SetHeight(top - 2)
    k.card:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", right, -6)
    k.head:SetShown(head)
    k.headLine:SetShown(head)
    -- A hairline between the button column and the messages.
    k.split:ClearAllPoints()
    if side > 0 then
        local x = cf.buttonSide == "right" and 4 or -4
        k.split:SetPoint("TOP", k.card, "TOP", 0, -(head and (top - 2) or 0) - 2)
        k.split:SetPoint("BOTTOM", k.card, "BOTTOM", 0, 4)
        k.split:SetPoint("LEFT", cf, cf.buttonSide == "right" and "RIGHT" or "LEFT", x, 0)
        k.split:Show()
    else
        k.split:Hide()
    end
end

local function paintCard(cf)
    local k = cards[cf]
    if not k then return end
    k.card:SetAlpha(cfg().alpha or 0.82)
    if cfg().font ~= false and cf.GetFont then
        local _, size = cf:GetFont()
        if size and size > 0 then
            cf:SetFont(Theme.body, size, "")
            cf:SetShadowColor(0, 0, 0, 0.9)
            cf:SetShadowOffset(1, -1)
        end
    end
end

local function skinFrame(cf)
    if not isWidget(cf) or cards[cf] then return end
    local name = cf:GetName()
    if type(name) ~= "string" then return end
    local k = {}
    cards[cf] = k
    -- The card: a frame of its own under the messages, so its alpha is BoroUI's.
    k.card = CreateFrame("Frame", nil, cf)
    -- Below everything of the chat: on the window's level the band lay over the tabs (they sit on
    -- the dock, a lower level) and dimmed their names (tested 01.12.2026).
    k.card:SetFrameStrata("BACKGROUND")
    k.card:SetFrameLevel(0)  -- the dock and its tabs can sit on BACKGROUND too: below them
    Theme:Plate(k.card, { radius = R.popover, grad = Theme.grad.lift1, ring = C.hairStrong, keepRing = true, lit = true })
    -- The head band carrying the tabs, like the minimap's head.
    k.head = k.card:CreateTexture(nil, "BORDER")
    k.head:SetTexture(Theme.bar)
    local h = C.pitch
    k.head:SetVertexColor(h[1], h[2], h[3], 0.55)
    k.head:SetPoint("TOPLEFT", k.card, "TOPLEFT", 2, -2)
    k.head:SetPoint("TOPRIGHT", k.card, "TOPRIGHT", -2, -2)
    k.head:SetHeight(HEAD + 2)
    k.headLine = k.card:CreateTexture(nil, "ARTWORK")
    k.headLine:SetTexture(Theme.bar)
    local hs = C.hairStrong
    k.headLine:SetVertexColor(hs[1], hs[2], hs[3], hs[4] or 1)
    Theme:PixelLine(k.headLine, true)
    k.headLine:SetPoint("TOPLEFT", k.head, "BOTTOMLEFT", 0, 0)
    k.headLine:SetPoint("TOPRIGHT", k.head, "BOTTOMRIGHT", 0, 0)
    k.split = k.card:CreateTexture(nil, "ARTWORK")
    k.split:SetTexture(Theme.bar)
    k.split:SetVertexColor(hs[1], hs[2], hs[3], hs[4] or 1)
    Theme:PixelLine(k.split, false)
    for _, t in ipairs(TEXTURES) do hide(_G[name .. t]) end
    local bf = cf.buttonFrame
    if isWidget(bf) then
        bf:HookScript("OnShow", function() placeCard(cf) end)
        bf:HookScript("OnHide", function() placeCard(cf) end)
        -- Blizzard fades the column to 0.2 when the pointer leaves; inside the card it stays readable.
        fullAlpha(bf)
        skinButton(bf.minimizeButton)
    end
    skinTab(_G[name .. "Tab"])
    skinEdit(_G[name .. "EditBox"], name .. "EditBox")
    -- The input under the card, as wide as it (Blizzard's sat a little left and ran past the
    -- card on the right, tested 01.12.2026). Blizzard places it again (chat style, focus): a
    -- post-hook puts it back.
    local box = _G[name .. "EditBox"]
    if isWidget(box) then
        local busy = false
        local function placeBox()
            if busy or not k.card then return end
            busy = true
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", k.card, "BOTTOMLEFT", 0, -4)
            box:SetPoint("TOPRIGHT", k.card, "BOTTOMRIGHT", 0, -4)
            busy = false
        end
        hooksecurefunc(box, "SetPoint", function() if not busy then placeBox() end end)
        placeBox()
    end
    -- The scroll bar on the right and the jump-to-bottom arrow: Blizzard's minimal bar was dark
    -- on the card and faded with the chat (tested 01.12.2026). BoroUI's bar, a lighter thumb,
    -- always drawn.
    local sb = cf.ScrollBar
    if isWidget(sb) then
        Skin.ScrollBar(sb)
        local thumb = isWidget(sb.Track) and sb.Track.Thumb
        if isWidget(thumb) then
            Theme:Plate(thumb, { radius = R.control, fill = C.ctlEdgeHi, alpha = 0.85, ring = false, inset = 1, layer = "BORDER" })
        end
        fullAlpha(sb)
    end
    local bottom = cf.ScrollToBottomButton
    if isWidget(bottom) then
        for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
            local t = type(bottom[get]) == "function" and bottom[get](bottom)
            if isWidget(t) then Skin.Tint(t, C.text, true) end
        end
        fullAlpha(bottom)
    end
    placeCard(cf)
    paintCard(cf)
end

local function skinAll()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do skinFrame(_G["ChatFrame" .. i]) end
    if type(CHAT_FRAMES) == "table" then
        for _, n in ipairs(CHAT_FRAMES) do skinFrame(_G[n]) end
    end
    local menu = rawget(_G, "ChatFrameMenuButton")
    if isWidget(menu) and not alphaHooked[menu] then menuGlyph(menu) end
    for _, n in ipairs(BUTTONS) do skinButton(rawget(_G, n)) fullAlpha(rawget(_G, n)) end
    local q = rawget(_G, "QuickJoinToastButton")
    if isWidget(q) and not hooked[q] then
        hooked[q] = true
        hooksecurefunc(q, "SetPoint", function() if not socialBusy then ns.Combat:Defer(placeSocial) end end)
    end
    ns.Combat:Defer(placeSocial)
    -- Tabs measured again with BoroUI's type.
    if GENERAL_CHAT_DOCK and type(FCFDock_UpdateTabs) == "function" and not InCombatLockdown() then
        pcall(FCFDock_UpdateTabs, GENERAL_CHAT_DOCK, true)
    end
end

-- The social button (QuickJoinToastButton, parent UIParent, placed beside the chat by Blizzard)
-- goes to the top of the button column, the channel button under it (wish 01.12.2026). Blizzard
-- places it again in some cases; a post-hook on SetPoint puts it back.
placeSocial = function()
    local q, bf, ch = rawget(_G, "QuickJoinToastButton"), rawget(_G, "ChatFrame1ButtonFrame"), rawget(_G, "ChatFrameChannelButton")
    if not (isWidget(q) and isWidget(bf)) or socialBusy then return end
    socialBusy = true
    q:SetScale(0.85)
    q:SetAlpha(1)
    q:ClearAllPoints()
    q:SetPoint("TOP", bf, "TOP", 0, -2)
    if isWidget(ch) then
        ch:ClearAllPoints()
        ch:SetPoint("TOP", q, "BOTTOM", 0, -4)
    end
    socialBusy = false
end
Skin.PlaceChatSocial = placeSocial

-- Settings page (Settings.lua): alpha, font and head band again on every window.
function Skin.ApplyChat()
    for cf in pairs(cards) do placeCard(cf) paintCard(cf) end
end

Skin:Register("Chat", nil, function()
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Chattynator") then return end
    skinAll()
    if type(FCFTab_UpdateColors) == "function" then hooksecurefunc("FCFTab_UpdateColors", paintTab) end
    if type(FCF_OpenTemporaryWindow) == "function" then
        hooksecurefunc("FCF_OpenTemporaryWindow", function() ns.Debug.Guard("Skin:Chat", skinAll) end)
    end
    -- The font size menu sets Blizzard's font again; the type follows.
    if type(FCF_SetChatWindowFontSize) == "function" then
        hooksecurefunc("FCF_SetChatWindowFontSize", function() ns.Debug.Guard("Skin:Chat", Skin.ApplyChat) end)
    end
    -- Tabs re-laid (docking, a new window): the cards follow the tab row.
    if type(FCFDock_UpdateTabs) == "function" then
        hooksecurefunc("FCFDock_UpdateTabs", function() ns.Debug.Guard("Skin:Chat", Skin.ApplyChat) end)
    end
    if type(FCF_UpdateButtonSide) == "function" then
        hooksecurefunc("FCF_UpdateButtonSide", function(cf) ns.Debug.Guard("Skin:Chat", placeCard, cf) end)
    end
end)

-- The combat log's filter bar (Blizzard_CombatLog, loaded on demand): its black backing goes, it
-- sits in the head band now.
Skin:Register("ChatCombatLog", "Blizzard_CombatLog", function()
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Chattynator") then return end
    hide(rawget(_G, "CombatLogQuickButtonFrame_CustomTexture"))
    Skin.ApplyChat()
end)

Skin.ChatFrame = skinFrame  -- tests
Skin.ChatTabLabel = function(tab) return tabParts[tab] and tabParts[tab].label end  -- tests
