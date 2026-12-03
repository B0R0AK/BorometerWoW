local _, ns = ...

-- Blizzard's chat: window art off, tabs, button column, scroll parts and input in BoroUI's look.
-- Only the look: no message is read, rewritten or filtered (chat can be secret), no field in Blizzard's chat tables.
-- Stays out when Chattynator is loaded.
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

-- Tabs: BoroUI's own label on its own frame; the selected tab bright with a gold line.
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

-- The name is handed on from Blizzard's font string (may be secret: never read, only passed).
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
        -- Blizzard's own text, hidden, in the same type, so the measured tab width fits.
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
    -- The name fades with the part "tabs"; the tab keeps Blizzard's alpha unless tabs are off.
    Parts.Add(cf, "tabs", p.top)
    Parts.Add(cf, "tabs", tab, { free = true, pin = true, mouse = { tab } })
end

-- The chat menu button: Blizzard's bubble goes, a small menu glyph stands on the plate.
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
    -- The social button keeps Blizzard's picture (it has its own dark frame).
    if b == rawget(_G, "QuickJoinToastButton") then
        local t = b.FriendsButton
        if isWidget(t) then
            t:SetDesaturated(false)
            t:SetVertexColor(1, 1, 1, 1)
        end
        return
    end
    Skin.Hide(b.Background)  -- text to speech: a black square behind its icon
    -- Channel, voice and speech buttons: art goes, BoroUI's plate, the icon stays.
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
    -- Scroll bar: the bar stays, its parts show by mode.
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
    -- The copy button (ChatCopy.lua), a part like the others.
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

-- The social button goes to the top of the button column, the channel button under it.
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

-- Settings page: everything again on every window.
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
    -- The size menu on the tab sets Blizzard's size: remembered, BoroUI's type follows.
    if type(FCF_SetChatWindowFontSize) == "function" then
        hooksecurefunc("FCF_SetChatWindowFontSize", function(_, chatFrame)
            local cf = isWidget(chatFrame) and chatFrame
                or (type(FCF_GetCurrentChatFrame) == "function" and FCF_GetCurrentChatFrame())
            if isWidget(cf) and Card.cards[cf] then Card.SetBlizzardSize(cf, select(2, cf:GetFont())) end
            ns.Debug.Guard("Skin:Chat", Skin.ApplyChat)
        end)
    end
    -- Tabs re-laid: the cards follow the tab row, one pass per frame (Blizzard calls this very often).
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

-- The combat log's filter bar: its black backing goes.
Skin:Register("ChatCombatLog", "Blizzard_CombatLog", function()
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Chattynator") then return end
    hide(rawget(_G, "CombatLogQuickButtonFrame_CustomTexture"))
    Skin.ApplyChat()
end)

Skin.ChatFrame = skinFrame  -- tests
Skin.ChatAll = skinAll  -- tests
Skin.ChatTabLabel = function(tab) return tabParts[tab] and tabParts[tab].label end  -- tests
