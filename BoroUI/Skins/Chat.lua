local _, ns = ...

-- Blizzard's standard chat (wish 01.12.2026: "Skinnen von Blizzards Standard-Chat"). Read from
-- Blizzard's FloatingChatFrame.xml/.lua (12.x):
--   window      ChatFrameN with the textures in CHAT_FRAME_TEXTURES (Background, the eight edge
--               pieces, the button frame's background and edges). Blizzard fades them in on
--               mouse-over by SetAlpha (FCF_FadeInChatFrame); a post-hook keeps them at 0 and
--               hands the alpha to BoroUI's plate behind the window, so the fade stays.
--   tabs        ChatFrameNTab: Left/Middle/Right, ActiveLeft/Middle/Right (selected, shown by
--               FCFTab_UpdateColors), HighlightLeft/Middle/Right; the "new message" glow stays.
--   input       ChatFrameNEditBox: named Left/Right/Mid and FocusLeft/Right/Mid pieces.
-- Whisper windows that open later (FCF_OpenTemporaryWindow) are skinned when they appear.
-- With Chattynator loaded this skin stays out (Chattynator draws the chat; Chattynator.lua).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget

local TEXTURES = { "Background", "TopLeftTexture", "BottomLeftTexture", "TopRightTexture", "BottomRightTexture",
    "LeftTexture", "RightTexture", "BottomTexture", "TopTexture", "ButtonFrameBackground",
    "ButtonFrameTopLeftTexture", "ButtonFrameBottomLeftTexture", "ButtonFrameTopRightTexture",
    "ButtonFrameBottomRightTexture", "ButtonFrameLeftTexture", "ButtonFrameRightTexture",
    "ButtonFrameBottomTexture", "ButtonFrameTopTexture" }
local TAB_ART = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
    "HighlightLeft", "HighlightMiddle", "HighlightRight" }
local EDIT_ART = { "Left", "Right", "Mid", "FocusLeft", "FocusRight", "FocusMid" }

-- Art kept at alpha 0; with `mirror` the alpha Blizzard wanted goes to a BoroUI frame instead.
local busy = false
local mirrors = setmetatable({}, { __mode = "k" })
local function keepHidden(region, alpha)
    if busy or alpha == 0 then return end
    busy = true
    region:SetAlpha(0)
    busy = false
    local m = mirrors[region]
    -- Blizzard's chat alpha is low (DEFAULT_CHATFRAME_ALPHA, 0.25 by default); the plate shows it
    -- stronger so the card reads, up to fully on.
    if m then m:SetAlpha(math.min(1, (alpha or 0) * 3)) end
end
local hooked = setmetatable({}, { __mode = "k" })
local function hide(region, mirror)
    if not isWidget(region) then return end
    if mirror then
        mirrors[region] = mirror
        mirror:SetAlpha(math.min(1, (region:GetAlpha() or 0) * 3))
    end
    region:SetAlpha(0)
    if not hooked[region] then
        hooked[region] = true
        hooksecurefunc(region, "SetAlpha", keepHidden)
    end
end

-- Tabs -------------------------------------------------------------------------------------------
local tabPlates = setmetatable({}, { __mode = "k" })
local function paintTab(tab, selected)
    local p = tabPlates[tab]
    if not p then return end
    if selected == nil then selected = isWidget(tab.ActiveMiddle) and tab.ActiveMiddle:IsShown() end
    p.on:SetShown(selected and true or false)
    p.mark:SetShown(selected and true or false)
    local fs = tab:GetFontString()
    if isWidget(fs) then Theme:SetRole(fs, selected and "labelBold" or "label", selected and C.lite or C.dim) end
end

local function skinTab(tab)
    if not isWidget(tab) or tabPlates[tab] then return end
    for _, k in ipairs(TAB_ART) do hide(tab[k]) end
    local p = {}
    p.on = Theme:Plate(tab, { radius = R.nest, grad = Theme.grad.surfOn, ring = C.ctlEdge, inset = 3 })
    -- A short gold line under the selected tab (selection carries gold, Glut rule).
    p.mark = tab:CreateTexture(nil, "OVERLAY")
    p.mark:SetTexture(Theme.bar)
    p.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    p.mark:SetHeight(2)
    p.mark:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 8, 3)
    p.mark:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -8, 3)
    tabPlates[tab] = p
    paintTab(tab)
end

-- Input --------------------------------------------------------------------------------------------
local function skinEdit(box, name)
    if not isWidget(box) or not Skin.Once(box) then return end
    for _, k in ipairs(EDIT_ART) do hide(_G[name .. k]) end
    local plate = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = 2, keepRing = true })
    box:HookScript("OnEditFocusGained", function() plate:SetRing(C.gold) end)
    box:HookScript("OnEditFocusLost", function() plate:SetRing(C.hairStrong) end)
    if isWidget(box.header) then Theme:SetRole(box.header, "labelBold", C.lite) end
end

-- Window -------------------------------------------------------------------------------------------
local done = setmetatable({}, { __mode = "k" })
local function skinFrame(cf)
    if not isWidget(cf) or done[cf] then return end
    local name = cf:GetName()
    if type(name) ~= "string" then return end
    done[cf] = true
    -- The card behind the messages: a frame of its own, so its alpha can follow Blizzard's fade.
    local card = CreateFrame("Frame", nil, cf)
    card:SetPoint("TOPLEFT", cf, "TOPLEFT", -6, 4)
    card:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", 6, -6)
    card:SetFrameLevel(math.max(0, cf:GetFrameLevel() - 1))
    Theme:Plate(card, { radius = R.popover, fill = C.pitch, alpha = 0.85, ring = C.hair, keepRing = true })
    for i, k in ipairs(TEXTURES) do hide(_G[name .. k], i == 1 and card or nil) end
    skinTab(_G[name .. "Tab"])
    skinEdit(_G[name .. "EditBox"], name .. "EditBox")
end

local function skinAll()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do skinFrame(_G["ChatFrame" .. i]) end
    if type(CHAT_FRAMES) == "table" then
        for _, n in ipairs(CHAT_FRAMES) do skinFrame(_G[n]) end
    end
end

Skin:Register("Chat", nil, function()
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Chattynator") then return end
    skinAll()
    if type(FCFTab_UpdateColors) == "function" then hooksecurefunc("FCFTab_UpdateColors", paintTab) end
    if type(FCF_OpenTemporaryWindow) == "function" then
        hooksecurefunc("FCF_OpenTemporaryWindow", function() ns.Debug.Guard("Skin:Chat", skinAll) end)
    end
end)

Skin.ChatFrame = skinFrame  -- tests
