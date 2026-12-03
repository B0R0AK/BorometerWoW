local _, ns = ...

-- Blizzard's standard chat (wish 01.12.2026; redesigned 02.12.2026: "es soll sich anfühlen, als wäre
-- es natürlich. Man soll auch Sachen einblenden oder ausblenden können"). Read from Blizzard's
-- FloatingChatFrame.xml/.lua (12.x, Retail and Forever alike):
--   window      ChatFrameN with the textures in CHAT_FRAME_TEXTURES (Background, edges, the button
--               frame's background and edges), faded in by Blizzard on mouse-over; kept at 0.
--   tabs        ChatFrameNTab: Left/Middle/Right, Active*, Highlight*; the "new message" glow stays.
--   buttons     ChatFrameNButtonFrame (cf.buttonFrame) with the minimize button; ChatFrame1's holds
--               ChatFrameMenuButton, ChatFrameChannelButton and the voice buttons. The social button
--               (QuickJoinToastButton) and text to speech (TextToSpeechButtonFrame) hang on UIParent.
--   input       ChatFrameNEditBox (a child of the window): Left/Right/Mid and Focus* pieces.
-- The idea: the chat belongs to the world and to BoroUI, quiet while nothing happens, complete while
-- it is used. Text stands on a surface of choice (ChatCard.lua) with an outline from the shared
-- list; tabs, buttons and scroll parts show always, on hover or never (ChatParts.lua). Only the
-- look is touched: no message is read, rewritten or filtered (chat can be secret in 12.x), no
-- field is written into Blizzard's chat tables.
-- With Chattynator loaded this skin stays out (Chattynator draws the chat; Chattynator.lua).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget
local Parts, Card = ns.ChatParts, ns.ChatCard
local hide = Parts.HideArt

local placeSocial, socialBusy
local socialHooked = setmetatable({}, { __mode = "k" })

local TEXTURES = { "Background", "TopLeftTexture", "BottomLeftTexture", "TopRightTexture", "BottomRightTexture",
    "LeftTexture", "RightTexture", "BottomTexture", "TopTexture", "ButtonFrameBackground",
    "ButtonFrameTopLeftTexture", "ButtonFrameBottomLeftTexture", "ButtonFrameTopRightTexture",
    "ButtonFrameBottomRightTexture", "ButtonFrameLeftTexture", "ButtonFrameRightTexture",
    "ButtonFrameBottomTexture", "ButtonFrameTopTexture" }
local TAB_ART = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
    "HighlightLeft", "HighlightMiddle", "HighlightRight" }
-- The dock's buttons and their part on the settings page.
local BUTTONS = { { "QuickJoinToastButton", "social" }, { "ChatFrameChannelButton", "channel" },
    { "ChatFrameToggleVoiceDeafenButton", "channel" }, { "ChatFrameToggleVoiceMuteButton", "channel" },
    { "TextToSpeechButton", "tts" }, { "ChatFrameMenuButton", "menu" } }

-- Tabs: BoroUI's own label on a frame of its own (MEDIUM strata, its own alpha: on the tab Blizzard
-- dimmed it in several ways, tested 01.12.2026). The selected tab bright with a short gold line
-- (selection carries gold), the others quiet in smoke, bright under the pointer.
local tabParts = setmetatable({}, { __mode = "k" })
local function paintTab(tab, selected)
    local p = tabParts[tab]
    if not p then return end
    if selected == nil then selected = isWidget(tab.ActiveMiddle) and tab.ActiveMiddle:IsShown() end
    p.selected = selected and true or false
    p.mark:SetShown(p.selected)
    local c = (p.selected or p.over) and C.lite or C.dim
    p.label:SetTextColor(c[1], c[2], c[3], 1)
end

-- The name is handed on from Blizzard's font string (also a secret name: never read, only passed).
local function syncLabel(tab)
    local p = tabParts[tab]
    if not p then return end
    local fs = tab:GetFontString()
    if isWidget(fs) then p.label:SetText(fs:GetText()) end
end

local function skinTab(tab, cf)
    if not isWidget(tab) or tabParts[tab] then return end
    for _, k in ipairs(TAB_ART) do hide(tab[k]) end
    local p = {}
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
    p.label = Theme:Text(p.top, nil, C.dim, "labelBold")
    p.label:SetWordWrap(false)
    local fs = tab:GetFontString()
    if isWidget(fs) then
        -- Blizzard's own text, hidden, in the same type: the tab width it measures fits our name.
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
    -- The name fades with the part "tabs"; the tab itself keeps Blizzard's alpha (its glow for new
    -- messages) unless the tabs are off, then it goes with its mouse area.
    Parts.Add(cf, "tabs", p.top)
    Parts.Add(cf, "tabs", tab, { free = true, pin = true, mouse = { tab } })
end

-- The chat menu button: Blizzard's yellow bubble is one picture with its frame; it goes, a small
-- menu glyph (three lines) in BoroUI's ink stands on the plate.
local glyphs = setmetatable({}, { __mode = "k" })
local function menuGlyph(b)
    if not isWidget(b) or glyphs[b] then return end
    glyphs[b] = true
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
    Skin.Hide(b.Background)  -- text to speech: a black square behind its icon
    -- Channel, voice and speech buttons carry the icon apart from the button art: the art goes,
    -- BoroUI's plate takes its place, the icon stays.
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

local function placeAndPaint(cf)
    Card.Place(cf)
    Card.Paint(cf)
end

local function skinFrame(cf)
    if not isWidget(cf) or Card.cards[cf] then return end
    local name = cf:GetName()
    if type(name) ~= "string" then return end
    Card.Build(cf)
    for _, t in ipairs(TEXTURES) do hide(_G[name .. t]) end
    local bf = cf.buttonFrame
    if isWidget(bf) then
        bf:HookScript("OnShow", function() placeAndPaint(cf) end)
        bf:HookScript("OnHide", function() placeAndPaint(cf) end)
        -- Blizzard fades the column to 0.2; its buttons show by their own parts instead.
        Parts.Add(cf, "column", bf, { pin = true })
        skinButton(bf.minimizeButton)
        Parts.Add(cf, "minimize", bf.minimizeButton, { mouse = { bf.minimizeButton } })
    end
    skinTab(_G[name .. "Tab"], cf)
    local box = _G[name .. "EditBox"]
    Card.SkinEdit(box, name .. "EditBox", cf)
    Card.HoldEdit(box, cf)
    -- Scroll bar (Blizzard fades it to 0 and back to 0.6): the bar stays, its parts show by mode.
    local sb = cf.ScrollBar
    if isWidget(sb) then
        Parts.ScrollBar(sb)
        Parts.Add(cf, "base", sb, { pin = true })
        Parts.Add(cf, "arrows", sb.Back, { mouse = { sb.Back } })
        Parts.Add(cf, "arrows", sb.Forward, { mouse = { sb.Forward } })
        local track = sb.Track
        if isWidget(track) then Parts.Add(cf, "thumb", track, { mouse = { track, track.Thumb } }) end
    end
    local bottom = cf.ScrollToBottomButton
    if isWidget(bottom) then
        for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
            local t = type(bottom[get]) == "function" and bottom[get](bottom)
            if isWidget(t) then Skin.Tint(t, C.text, true) end
        end
        Parts.Add(cf, "bottom", bottom, { pin = true, scroll = true, mouse = { bottom } })
    end
    if isWidget(cf.ResizeButton) then Parts.Add(cf, "resize", cf.ResizeButton, { mouse = { cf.ResizeButton } }) end
    -- The copy button (ChatCopy.lua): BoroUI's own frame, a part like the others.
    local copy = ns.ChatCopy and ns.ChatCopy.Button(cf)
    if copy then Parts.Add(cf, "copy", copy, { mouse = { copy } }) end
    placeAndPaint(cf)
end

local function skinAll()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do skinFrame(_G["ChatFrame" .. i]) end
    if type(CHAT_FRAMES) == "table" then
        for _, n in ipairs(CHAT_FRAMES) do skinFrame(_G[n]) end
    end
    menuGlyph(rawget(_G, "ChatFrameMenuButton"))
    for _, b in ipairs(BUTTONS) do
        local btn = rawget(_G, b[1])
        skinButton(btn)
        -- Text to speech: the frame around the button fades, the button holds the mouse.
        local region = b[2] == "tts" and rawget(_G, "TextToSpeechButtonFrame") or btn
        if isWidget(btn) then Parts.Add(nil, b[2], isWidget(region) and region or btn, { mouse = { btn } }) end
    end
    local dock = rawget(_G, "GENERAL_CHAT_DOCK")
    local over = isWidget(dock) and dock.overflowButton
    if isWidget(over) then Parts.Add(nil, "tabs", over, { free = true, pin = true, mouse = { over } }) end
    local q = rawget(_G, "QuickJoinToastButton")
    if isWidget(q) and not socialHooked[q] then
        socialHooked[q] = true
        hooksecurefunc(q, "SetPoint", function() if not socialBusy then ns.Combat:Defer(placeSocial) end end)
    end
    ns.Combat:Defer(placeSocial)
    -- Tabs measured again with BoroUI's type.
    if GENERAL_CHAT_DOCK and type(FCFDock_UpdateTabs) == "function" and not InCombatLockdown() then
        pcall(FCFDock_UpdateTabs, GENERAL_CHAT_DOCK, true)
    end
end

-- The social button (QuickJoinToastButton, parent UIParent, placed beside the chat by Blizzard)
-- goes to the top of the button column, the channel button under it (wish 01.12.2026).
placeSocial = function()
    local q, bf, ch = rawget(_G, "QuickJoinToastButton"), rawget(_G, "ChatFrame1ButtonFrame"), rawget(_G, "ChatFrameChannelButton")
    if not (isWidget(q) and isWidget(bf)) or socialBusy then return end
    socialBusy = true
    q:SetScale(0.85)
    q:ClearAllPoints()
    q:SetPoint("TOP", bf, "TOP", 0, -2)
    if isWidget(ch) then
        ch:ClearAllPoints()
        ch:SetPoint("TOP", q, "BOTTOM", 0, -4)
    end
    socialBusy = false
end
Skin.PlaceChatSocial = placeSocial

-- Settings page (Options/ChatPage.lua): everything again on every window, at once.
function Skin.ApplyChat()
    for cf, k in pairs(Card.cards) do
        placeAndPaint(cf)
        if k.placeBox then k.placeBox() end
    end
    for box in pairs(Card.edits) do Card.PaintEdit(box) end
    Parts.Refresh(nil, true)
end

Skin:Register("Chat", nil, function()
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Chattynator") then return end
    Parts.Hook()
    skinAll()
    if type(FCFTab_UpdateColors) == "function" then hooksecurefunc("FCFTab_UpdateColors", paintTab) end
    if type(FCF_OpenTemporaryWindow) == "function" then
        hooksecurefunc("FCF_OpenTemporaryWindow", function() ns.Debug.Guard("Skin:Chat", skinAll) end)
    end
    -- The size menu on the tab sets Blizzard's size: it is remembered, BoroUI's type follows.
    if type(FCF_SetChatWindowFontSize) == "function" then
        hooksecurefunc("FCF_SetChatWindowFontSize", function(_, chatFrame)
            local cf = isWidget(chatFrame) and chatFrame
                or (type(FCF_GetCurrentChatFrame) == "function" and FCF_GetCurrentChatFrame())
            if isWidget(cf) and Card.cards[cf] then Card.SetBlizzardSize(cf, select(2, cf:GetFont())) end
            ns.Debug.Guard("Skin:Chat", Skin.ApplyChat)
        end)
    end
    -- Tabs re-laid (docking, a new window): the cards follow the tab row.
    -- Blizzard calls this for every docked window in a row, and from the dock's OnUpdate while
    -- the client is resized (most calls return at once, nothing was dirty): one pass per frame
    -- instead of one per call (performance review 03.12.2026).
    if type(FCFDock_UpdateTabs) == "function" then
        local dockPending = false
        local function dockNow()
            dockPending = false
            ns.Debug.Guard("Skin:Chat", Skin.ApplyChat)
        end
        hooksecurefunc("FCFDock_UpdateTabs", function()
            if dockPending then return end
            dockPending = true
            C_Timer.After(0, dockNow)
        end)
    end
    if type(FCF_UpdateButtonSide) == "function" then
        hooksecurefunc("FCF_UpdateButtonSide", function(cf) ns.Debug.Guard("Skin:Chat", Card.Place, cf) end)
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
Skin.ChatAll = skinAll  -- tests
Skin.ChatTabLabel = function(tab) return tabParts[tab] and tabParts[tab].label end  -- tests
