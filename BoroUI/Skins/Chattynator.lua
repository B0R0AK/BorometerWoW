local _, ns = ...

-- Chattynator in the look of BoroUI's chat skin: same surfaces, opacity and input styles (settings `chatskin`).
-- Hookless: nothing written into its or Blizzard's tables; theme art is emptied instead of watched.
-- Repainted at login, on UPDATE_CHAT_WINDOWS and after mouse releases. No chat message is read.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local CH = {}
ns.ChattynatorSkin = CH

local HEAD = 27  -- Chattynator's tab row above the messages
local EDIT_REST = { "Left", "Right", "Mid" }
local EDIT_FOCUS = { "FocusLeft", "FocusRight", "FocusMid" }
local windows = setmetatable({}, { __mode = "k" })  -- chat window -> surface parts
local tabs = setmetatable({}, { __mode = "k" })     -- tab -> { plate, on, mark }
local seen = setmetatable({}, { __mode = "k" })
local edit                                          -- parts of the input

local function cfg() return ns.Config:Get("chatskin") end
-- Style "Plakat": no plates, tab names in capitals, a gold line under the chosen one.
local function poster() return cfg().tabStyle == "poster" end
local capsFonts = {}
local function capsFont(ink)
    local f = capsFonts[ink]
    if not f then
        f = CreateFont("BoroUIChatCaps_" .. ink)
        f:SetFont(Theme.caps, 13, "")
        f:SetTextColor(C[ink][1], C[ink][2], C[ink][3], 1)
        f:SetShadowColor(0, 0, 0, 1)
        f:SetShadowOffset(1, -1)
        capsFonts[ink] = f
    end
    return f
end
local plates = setmetatable({}, { __mode = "k" })   -- symbol button -> its plate
local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function once(obj)
    if seen[obj] then return false end
    seen[obj] = true
    return true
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

-- Tabs: quiet plates, the chosen one gold; the text keeps Chattynator's face and size.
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
    end
    local bg = tab.background
    if usable(bg) then empty(bg, bg.glow) end
    for _, key in ipairs({ "Left", "Middle", "Right" }) do empty(tab[key]) end
    local on, bare = tab.selected == true, poster()
    t.plate:SetShown(not bare)
    t.on:SetShown(on and not bare)
    t.mark:SetShown(on)
    t.chosen, t.bare = on, bare
    if type(tab.SetNormalFontObject) == "function" then
        local function font(ink) return bare and capsFont(ink) or PS.FontCopy("GameFontNormalSmall", ink) end
        tab:SetNormalFontObject(font(on and (bare and "text" or "lite") or (bare and "dim" or "inkSoft")))
        if type(tab.SetHighlightFontObject) == "function" then tab:SetHighlightFontObject(font(bare and "text" or "lite")) end
    end
end
function CH.TabState(tab) return tabs[tab] end  -- tests

local function paintTabs(bar)
    local pool = usable(bar) and bar.tabsPool
    if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
    for tab in pool:EnumerateActive() do ns.Debug.Guard("Skin:Chattynator:tab", paintTab, tab) end
end

-- A symbol button: round art goes, symbol in smoke on a quiet plate, own highlight as hover.
local function button(b)
    if plates[b] then plates[b]:SetShown(not poster()) end
    if not usable(b) or not CS.IsTexture(b.Icon) or not once(b) then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if CS.IsTexture(t) then t:SetAlpha(0) end
    end
    local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
    if CS.IsTexture(h) then Parts.Wash(h, 2) end
    plates[b] = Theme:Plate(b, { radius = R.control, fill = C.comb, alpha = 0.85, ring = C.hair, inset = 2 })
    plates[b]:SetShown(not poster())
    Skin.Tint(b.Icon, C.dim, true)
end

local function resizeGrip(b)
    if not usable(b) or not once(b) then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if CS.IsTexture(t) then
            Skin.Tint(t, C.dim, true)
            t:SetAlpha(0.55)
        end
    end
end

-- The surface under one window: BoroUI's own frame around the messages and the tab row.
local function surface(frame)
    local wrap = frame.ScrollingMessagesWrapper
    local s = {}
    s.card = CreateFrame("Frame", nil, frame)
    s.card:SetPoint("TOPLEFT", wrap, "TOPLEFT", -6, HEAD)
    s.card:SetPoint("BOTTOMRIGHT", wrap, "BOTTOMRIGHT", 4, -4)
    local level = type(frame.GetFrameLevel) == "function" and frame:GetFrameLevel()
    s.card:SetFrameLevel(math.max(0, (type(level) == "number" and level or 1) - 1))
    s.plate = Theme:Plate(s.card, { radius = R.surface, fill = C.comb, ring = C.hairStrong })
    s.band = CreateFrame("Frame", nil, s.card)
    s.band:SetPoint("TOPLEFT", s.card, "TOPLEFT", 1, -1)
    s.band:SetPoint("TOPRIGHT", s.card, "TOPRIGHT", -1, -1)
    s.band:SetHeight(HEAD - 2)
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

local function paintSurface(s)
    local o = cfg()
    local surf = o.surface or "fade"
    local alpha = o.alpha
    s.card:SetAlpha(ns.IsPlain(alpha) and type(alpha) == "number" and alpha or 0.82)
    local band = surf == "card" and o.head ~= false
    s.plate:SetShown(surf == "card")
    s.head:SetShown(band)
    s.headLine:SetShown(band)
    s.headOnly:SetShown(surf == "head")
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
    empty(frame.background)  -- may come after BoroUI (the theme loads at PLAYER_LOGIN)
    paintSurface(s)
    paintTabs(frame.TabsBar)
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

function CH.Paint()
    local holder = handler()
    if not holder then return end
    for _, frame in ipairs(Parts.ChildrenInto(holderList, holder)) do
        if usable(frame) and isWidget(frame.ScrollingMessagesWrapper) then
            ns.Debug.Guard("Skin:Chattynator", window, frame)
        end
    end
    ns.Debug.Guard("Skin:Chattynator:input", input)
end
function CH.IsOn() return CH.on == true end

local watch, pending = ns.Perf.Tag({}, "Skins"), false
local function now()
    pending = false
    CH.Paint()
end
local function later()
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
