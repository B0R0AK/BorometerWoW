local _, ns = ...

-- Chattynator in the look of BoroUI's chat skin: same surfaces, opacity and input styles (settings `chatskin`).
-- Hookless (no code of ours runs inside its functions): nothing written into its or Blizzard's tables, theme
-- art is emptied or parked instead of watched. Chattynator 251 has no public way in for skins.
-- Repainted at login, on UPDATE_CHAT_WINDOWS, after mouse releases and when its tabs are laid out again.
-- No chat message is read.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local CH = {}
ns.ChattynatorSkin = CH

local TAB = 22   -- height of a tab in every theme of Chattynator
-- Buttons whose picture changes with their state (voice, friends): the theme's own picture stays.
local LIVE = { "QuickJoinToastButton", "FriendsMicroButton", "ChatFrameChannelButton",
    "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton" }
-- Tab art per theme (Blizzard's stand on tab.background), and the pieces that flash for a new message.
local TAB_ART, TAB_FLASH = { "Left", "Middle", "Right", "Background" }, { "LeftFlash", "MiddleFlash", "RightFlash" }
local EDIT_REST = { "Left", "Right", "Mid" }
local EDIT_FOCUS = { "FocusLeft", "FocusRight", "FocusMid" }
local windows = setmetatable({}, { __mode = "k" })  -- chat window -> surface parts
local tabs = setmetatable({}, { __mode = "k" })     -- tab -> { plate, on, mark, flag }
local seen = setmetatable({}, { __mode = "k" })
local edit                                          -- parts of the input

local function cfg() return ns.Config:Get("chatskin") end
-- Style "Plakat": no plates, tab names in capitals, the chosen one on a small flag with a gold edge.
local function poster() return cfg().tabStyle == "poster" end
-- 11 is narrower than Blizzard's small font, so it fits wherever the name fitted before.
local CAPS, CAPS_SMALL = 13, 11
local capsFonts = {}
local function capsFont(ink, size)
    local key = ink .. size
    local f = capsFonts[key]
    if not f then
        f = CreateFont("BoroUIChatCaps_" .. key)
        f:SetFont(Theme.caps, size, "")
        f:SetTextColor(C[ink][1], C[ink][2], C[ink][3], 1)
        f:SetShadowColor(0, 0, 0, 1)
        f:SetShadowOffset(1, -1)
        capsFonts[key] = f
    end
    return f
end
local buttons = setmetatable({}, { __mode = "k" })  -- symbol button -> { plate, veil, shade, rest, light }
local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

-- Art of Chattynator's theme: emptied. `keep`: a region that stays (the flash of a tab).
local function empty(art, keep)
    if not usable(art) then return end
    if CS.IsTexture(art) then
        art:SetTexture(nil)
        art:SetAlpha(0)
    elseif type(art.GetRegions) == "function" then
        for _, r in ipairs({ art:GetRegions() }) do
            if CS.IsTexture(r) and r ~= keep then
                r:SetTexture(nil)
                r:SetAlpha(0)
            end
        end
    end
end

-- Art the theme sets again and again: put into a hidden frame of ours, so it can never show.
local parked = setmetatable({}, { __mode = "k" })
local function park(owner, art)
    if not usable(art) or parked[art] then return end
    parked[art] = true
    local cellar = CreateFrame("Frame", nil, owner)
    cellar:SetAllPoints(owner)  -- the art keeps its place: BoroUI's copies hang on it
    cellar:Hide()
    art:SetParent(cellar)
end

-- The flag under the chosen tab in style "Plakat": dark, cut at a slant on the right, gold at foot and slant.
local function flag(tab)
    local B = Theme.banner
    local lean = TAB * B.lean
    -- A mask is a picture whose clear parts cut another texture; the solid edge of this one runs on (CLAMP).
    local function cut(corner, on)
        local m = tab:CreateMaskTexture()
        m:SetTexture(B.cut:format(corner), "CLAMP", "CLAMP")
        m:SetSize(TAB, TAB)
        local point = corner == "tl" and "TOPLEFT" or "TOPRIGHT"
        m:SetPoint(point, on, point, 0, 0)
        return m
    end
    local function piece(ink, alpha, level)
        local t = tab:CreateTexture(nil, "BORDER", nil, level)
        t:SetTexture(Theme.bar)
        t:SetVertexColor(C[ink][1], C[ink][2], C[ink][3], alpha)
        return t
    end
    local body, foot, edge = piece("pitch", 0.82, 1), piece("gold", 1, 2), piece("gold", 1, 2)
    body:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0)
    body:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
    body:SetHeight(TAB)
    local slant = cut("br", body)
    body:AddMaskTexture(slant)
    foot:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 0, 0)
    foot:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
    foot:SetHeight(2)
    foot:AddMaskTexture(slant)
    -- The slant: a block a little wider than the cut, cut on both sides.
    edge:SetSize(lean + B.edge, TAB)
    edge:SetPoint("TOPRIGHT", body, "TOPRIGHT", B.edge, 0)
    edge:AddMaskTexture(cut("tl", edge))
    edge:AddMaskTexture(cut("br", edge))
    return { body, foot, edge }
end

local function setFonts(tab, get, rest, over, size)
    tab:SetNormalFontObject(get(rest, size))
    if type(tab.SetHighlightFontObject) == "function" then tab:SetHighlightFontObject(get(over, size)) end
end
local function plainFont(ink) return PS.FontCopy("GameFontNormalSmall", ink) end

-- Whether the name is wider than the room Chattynator gave it (measured with the font it had then).
local function tooWide(tab)
    local fs = type(tab.GetFontString) == "function" and tab:GetFontString()
    if not usable(fs) or type(fs.GetUnboundedStringWidth) ~= "function" then return false end
    local need, room = fs:GetUnboundedStringWidth(), fs:GetWidth()
    if not (ns.IsPlain(need) and ns.IsPlain(room)) then return false end
    return type(need) == "number" and type(room) == "number" and room > 0 and need > room
end

local later
-- Tabs: quiet plates, the chosen one gold; "+" and "more" stand without a plate.
local function paintTab(tab)
    if not usable(tab) then return end
    local t = tabs[tab]
    if not t then
        t = {}
        t.plate = Theme:Plate(tab, { radius = R.control, fill = C.comb, alpha = 0.85, ring = C.hair, inset = 1, layer = "BORDER" })
        t.on = Theme:Plate(tab, { radius = R.control, fill = C.tint, ring = false, inset = 1, layer = "BORDER", base = 1 })
        t.mark = tab:CreateTexture(nil, "OVERLAY")
        t.mark:SetTexture(Theme.bar)
        t.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        t.mark:SetHeight(2)
        t.mark:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 4, 1)
        t.mark:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -4, 1)
        tabs[tab] = t
        -- Chattynator hides and shows all tabs when it lays them out again (new whisper, search).
        CS.Probe(tab, later)
    end
    local bg = tab.background
    if usable(bg) then empty(bg, bg.glow) end
    for _, key in ipairs(TAB_ART) do empty(tab[key]) end
    -- A new message pulses as a thin line at the foot, in Chattynator's colour.
    for _, key in ipairs(TAB_FLASH) do
        if usable(tab[key]) then
            tab[key]:SetHeight(2)
            tab[key]:SetDrawLayer("ARTWORK")
        end
    end
    if usable(tab.Base) then  -- theme "Boxed": always there, so it stays under BoroUI's pieces
        tab.Base:SetHeight(3)
        tab.Base:SetDrawLayer("BACKGROUND")
    end
    local on, bare = tab.selected == true, poster()
    if bare and on and not t.flag then t.flag = flag(tab) end
    t.plate:SetShown(not bare and tab.isDraggable ~= false)
    t.on:SetShown(on and not bare)
    t.mark:SetShown(on and not bare)
    if t.flag then
        for _, piece in ipairs(t.flag) do piece:SetShown(on and bare) end
    end
    t.chosen, t.bare = on, bare
    if type(tab.SetNormalFontObject) ~= "function" then return end
    -- Its themes "Dark" and "Blizzard" dim the other tabs themselves: a bright ink there, or it gets too faint.
    local rest = (isWidget(tab.LeftFlash) or isWidget(bg)) and "text" or bare and "dim" or "inkSoft"
    if bare then
        if on then rest = "text" end
        setFonts(tab, capsFont, rest, "text", CAPS)
        if tooWide(tab) then setFonts(tab, capsFont, rest, "text", CAPS_SMALL) end
    else
        setFonts(tab, plainFont, on and "lite" or rest, on and "lite" or "text")
    end
end
function CH.TabState(tab) return tabs[tab] end  -- tests

local function paintTabs(bar)
    local pool = usable(bar) and bar.tabsPool
    if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
    for tab in pool:EnumerateActive() do ns.Debug.Guard("Skin:Chattynator:tab", paintTab, tab) end
end

-- A copy of a symbol, right on top of it. In the layer HIGHLIGHT the game shows it only under the pointer.
local function copy(b, icon, layer, level, ink, shift)
    local t = b:CreateTexture(nil, layer, nil, level)
    t:SetTexture(icon:GetTexture())
    ns.TexCoord(t, icon:GetTexCoord())
    t:SetPoint("TOPLEFT", icon, "TOPLEFT", shift, -shift)
    t:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", shift, -shift)
    Skin.Tint(t, ink, true)
    return t
end
-- The theme's symbol turns grey and blue by itself: BoroUI shows smoke, and light under the pointer.
local function symbol(b, icon)
    park(b, icon)
    return copy(b, icon, "OVERLAY", 1, C.dim, 0), copy(b, icon, "HIGHLIGHT", 1, C.text, 0)
end
local function isLive(b)
    for _, name in ipairs(LIVE) do
        if b == rawget(_G, name) then return true end
    end
    return false
end

-- A symbol button: round art goes, symbol in smoke on a quiet plate; "Plakat": the symbol alone with a shadow.
local function button(b)
    local s = buttons[b]
    if not s then
        if not usable(b) or not CS.IsTexture(b.Icon) then return end
        s = {}
        buttons[b] = s
        for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
            local t = type(b[get]) == "function" and b[get](b)
            if CS.IsTexture(t) then t:SetAlpha(0) end
        end
        local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
        if CS.IsTexture(h) then
            Skin.Veil(h, 2)
            s.veil = h
        end
        s.plate = Theme:Plate(b, { radius = R.control, fill = C.comb, alpha = 0.85, ring = C.hair, inset = 2 })
        if isLive(b) then
            Skin.Tint(b.Icon, C.dim, true)
            s.light = copy(b, b.Icon, "HIGHLIGHT", 1, C.text, 0)
        else
            s.shade = copy(b, b.Icon, "ARTWORK", 0, C.pitch, 1)
            s.rest, s.light = symbol(b, b.Icon)
        end
    end
    if not s.rest then s.light:SetTexture(b.Icon:GetTexture()) end  -- the picture of the moment
    local bare = poster()
    s.plate:SetShown(not bare)
    if s.shade then s.shade:SetShown(bare) end
    if s.veil then s.veil:SetAlpha(bare and 0 or 0.14) end
end
function CH.ButtonState(b) return buttons[b] end  -- tests

-- The grip: button art in the theme "Blizzard", one picture on it in the others.
local function resizeGrip(b)
    if not usable(b) or seen[b] then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if CS.IsTexture(t) then
            seen[b] = true
            Skin.Tint(t, C.dim, true)
            t:SetAlpha(0.55)
        end
    end
    if seen[b] or type(b.GetRegions) ~= "function" then return end
    for _, r in ipairs({ b:GetRegions() }) do
        if CS.IsTexture(r) then
            seen[b] = true
            symbol(b, r)
        end
    end
end

-- The surface under one window: BoroUI's own frame around the messages and the tab row.
local function surface(frame)
    local wrap = frame.ScrollingMessagesWrapper
    local s = {}
    s.card = CreateFrame("Frame", nil, frame)
    -- Up to the window's own top edge: that is right with and without the tab row.
    s.card:SetPoint("TOP", frame, "TOP", 0, 0)
    s.card:SetPoint("LEFT", wrap, "LEFT", -6, 0)
    s.card:SetPoint("BOTTOMRIGHT", wrap, "BOTTOMRIGHT", 4, -4)
    local level = type(frame.GetFrameLevel) == "function" and frame:GetFrameLevel()
    s.card:SetFrameLevel(math.max(0, (type(level) == "number" and level or 1) - 1))
    s.plate = Theme:Plate(s.card, { radius = R.surface, fill = C.comb, ring = C.hairStrong })
    s.band = CreateFrame("Frame", nil, s.card)
    s.band:SetPoint("TOPLEFT", s.card, "TOPLEFT", 1, -1)
    s.band:SetPoint("TOPRIGHT", s.card, "TOPRIGHT", -1, -1)
    s.band:SetHeight(TAB + 3)
    s.head = Theme:Plate(s.band, { radius = R.nest, fill = C.pitch, alpha = 0.62, ring = false })
    s.headLine = Theme:Hairline(s.card, s.band, "bottom", C.hairStrong)
    s.headOnly = Theme:Plate(s.band, { radius = R.nest, fill = C.comb, ring = C.hair, base = 1 })
    -- "fade": pitch under the lower half, running out towards the top.
    s.fade = s.card:CreateTexture(nil, "BACKGROUND")
    s.fade:SetTexture(Theme.bar)
    s.fade:SetPoint("TOPLEFT", s.card, "LEFT", 0, 0)
    s.fade:SetPoint("BOTTOMRIGHT", s.card, "BOTTOMRIGHT", 0, 0)
    local p = C.pitch
    s.fade:SetGradient("VERTICAL", CreateColor(p[1], p[2], p[3], 0.7), CreateColor(p[1], p[2], p[3], 0))
    return s
end

local function paintSurface(s, tabRow)
    local o = cfg()
    local surf = o.surface or "fade"
    local alpha = o.alpha
    s.card:SetAlpha(ns.IsPlain(alpha) and type(alpha) == "number" and alpha or 0.82)
    local band = surf == "card" and tabRow and o.head ~= false
    s.plate:SetShown(surf == "card")
    s.head:SetShown(band)
    s.headLine:SetShown(band)
    s.headOnly:SetShown(surf == "head" and tabRow)
    s.fade:SetShown(surf == "fade")
    s.surface = surf
end

-- Reused lists, one per depth (the paint runs after every click).
local holderList, barList = {}, {}
local function window(frame)
    local s = windows[frame]
    if not s then
        s = surface(frame)
        windows[frame] = s
    end
    park(frame, frame.background)  -- may come after BoroUI (the theme loads at PLAYER_LOGIN)
    local row = frame.TabsBar
    paintSurface(s, usable(row) and row:IsShown() and true or false)
    paintTabs(row)
    local bar = frame.ButtonsBar
    if usable(bar) then
        for _, child in ipairs(Parts.ChildrenInto(barList, bar)) do ns.Debug.Guard("Skin:Chattynator:button", button, child) end
    end
    resizeGrip(frame.resizeWidget)
end
function CH.Surface(frame) return windows[frame] end  -- tests

-- The input is Blizzard's ChatFrame1EditBox: resting border goes, the focus border turns gold.
local function input()
    local box = rawget(_G, "ChatFrame1EditBox")
    if not usable(box) then return end
    if not edit then
        edit = {}
        for _, k in ipairs(EDIT_REST) do Skin.Hide(rawget(_G, "ChatFrame1EditBox" .. k)) end
        for _, k in ipairs(EDIT_FOCUS) do Skin.Tint(rawget(_G, "ChatFrame1EditBox" .. k), C.gold, true) end
        edit.plate = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, ring = C.hairStrong, inset = 2, keepRing = true })
        edit.line = box:CreateTexture(nil, "BORDER")
        edit.line:SetTexture(Theme.bar)
        local h = C.hairStrong
        edit.line:SetVertexColor(h[1], h[2], h[3], h[4] or 1)
        Theme:PixelLine(edit.line, true)
        edit.line:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 4, 4)
        edit.line:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -4, 4)
    end
    Skin.Hide(box.background)  -- the "Dark" theme's own fill
    local style = cfg().input or "plate"
    edit.plate:SetShown(style == "plate")
    edit.line:SetShown(style == "line")
    -- The gold focus border is a box: only with the plate.
    for _, k in ipairs(EDIT_FOCUS) do
        local t = rawget(_G, "ChatFrame1EditBox" .. k)
        if isWidget(t) then t:SetAlpha(style == "plate" and 1 or 0) end
    end
    edit.style = style
end
function CH.Input() return edit end  -- tests

local function handler()
    local addon = rawget(_G, "Chattynator")
    local api = type(addon) == "table" and addon.API
    local get = type(api) == "table" and api.GetHyperlinkHandler
    local h = type(get) == "function" and get() or rawget(_G, "ChattynatorHyperlinkHandler")
    return usable(h) and h or nil
end

-- Blizzard's combat log, which Chattynator shows in a tab of its own.
local function combatLog()
    Skin.Hide(rawget(_G, "CombatLogQuickButtonFrame_CustomTexture"))
    local log = rawget(_G, "ChatFrame2")
    if usable(log) then Parts.ScrollBar(log.ScrollBar) end
end

function CH.Paint()
    local holder = handler()
    if not holder then return end
    for _, frame in ipairs(Parts.ChildrenInto(holderList, holder)) do
        if usable(frame) and isWidget(frame.ScrollingMessagesWrapper) then
            ns.Debug.Guard("Skin:Chattynator", window, frame)
        end
    end
    for _, name in ipairs(LIVE) do ns.Debug.Guard("Skin:Chattynator:button", button, rawget(_G, name)) end
    ns.Debug.Guard("Skin:Chattynator:input", input)
    ns.Debug.Guard("Skin:Chattynator:log", combatLog)
end
function CH.IsOn() return CH.on == true end

local watch, pending = ns.Perf.Tag({}, "Skins"), false
local function now()
    pending = false
    CH.Paint()
end
later = function()
    if pending then return end
    pending = true
    C_Timer.After(0, now)
end
-- The chat page changed a setting.
function CH.Refresh()
    if CH.on then CH.Paint() end
end

Skin:Register("Chattynator", "Chattynator", function()
    CH.on = true
    -- Chattynator builds its windows at PLAYER_LOGIN; BoroUI follows just after.
    CH.Paint()
    C_Timer.After(1, now)
    C_Timer.After(5, now)
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_CHAT_WINDOWS", "GLOBAL_MOUSE_UP" }) do
        ns.Events:Register(e, watch, later)
    end
end)
