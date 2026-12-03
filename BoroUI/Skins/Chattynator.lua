local _, ns = ...

-- Chattynator (third-party chat; also built for Forever, its TOC lists 16001) in the picture of
-- BoroUI's own chat skin (Skins/ChatCard.lua): the same surfaces (card with a head band over the
-- tab row, head only, fade, none), the same opacity and the same input styles, read from the
-- chat page's settings (`chatskin.surface`, `.alpha`, `.head`, `.input`).
-- Chattynator has a skin system inside (region types ChatFrame, ChatTab, ChatButton, ChatEditBox,
-- ResizeWidget …), but its listeners and its list of themes are private: the public table
-- Chattynator.API (read from Chattynator 235, API/Main.lua) offers messages, filters, tabs and
-- GetHyperlinkHandler, nothing for skins. So no entry "BoroUI" can be added to its themes, and
-- BoroUI works on its frames:
--   chat windows   children of the hyperlink handler with ScrollingMessagesWrapper; the theme puts
--                  its background in frame.background (a bordered frame in "Blizzard", a texture
--                  in "Dark")
--   tabs           pooled buttons in frame.TabsBar.tabsPool; "Blizzard" puts a frame with tab art
--                  in tab.background; tab.selected is the choice
--   buttons        children of frame.ButtonsBar with an Icon (search, copy, settings, scroll to
--                  end, chat menu); Blizzard's own buttons there (channels, voice, social) stay
--   input          ChatFrame1EditBox with Blizzard's named border textures
-- Redesigned 02.12.2026 without hooks: nothing is written into Chattynator's or Blizzard's
-- tables, no hooksecurefunc, no HookScript, no SetScript. Art the theme shows again by alpha is
-- emptied (SetTexture(nil)) instead of watched. New tabs, a changed choice and changed settings
-- are picked up on BoroUI's own signals: at login, on UPDATE_CHAT_WINDOWS and one frame after
-- every mouse release. No chat message is read, no message event is used.
-- The flash of a tab with news stays Chattynator's (it tells where new messages are).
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
local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function once(obj)
    if seen[obj] then return false end
    seen[obj] = true
    return true
end

-- Art of Chattynator's theme: emptied, so an alpha the theme sets again shows nothing. `keep`: a
-- region that stays (the flash of a tab).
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

-- Tabs: quiet plates, the chosen one with the gold tint and a gold line. The text keeps the face
-- and size Chattynator measured the tab with (GameFontNormalSmall), in BoroUI's inks.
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
    local on = tab.selected == true
    t.on:SetShown(on)
    t.mark:SetShown(on)
    t.chosen = on
    if type(tab.SetNormalFontObject) == "function" then
        tab:SetNormalFontObject(PS.FontCopy("GameFontNormalSmall", on and "lite" or "inkSoft"))
        if type(tab.SetHighlightFontObject) == "function" then
            tab:SetHighlightFontObject(PS.FontCopy("GameFontNormalSmall", "lite"))
        end
    end
end
function CH.TabState(tab) return tabs[tab] end  -- tests

local function paintTabs(bar)
    local pool = usable(bar) and bar.tabsPool
    if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
    for tab in pool:EnumerateActive() do ns.Debug.Guard("Skin:Chattynator:tab", paintTab, tab) end
end

-- A symbol button of Chattynator: the round chat-button art goes, the symbol in smoke on a quiet
-- plate; the pointer shows as the button's own highlight (a wash).
local function button(b)
    if not usable(b) or not CS.IsTexture(b.Icon) or not once(b) then return end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if CS.IsTexture(t) then t:SetAlpha(0) end
    end
    local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
    if CS.IsTexture(h) then Parts.Wash(h, 2) end
    Theme:Plate(b, { radius = R.control, fill = C.comb, alpha = 0.85, ring = C.hair, inset = 2 })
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

-- The surface under one window: BoroUI's own frame around the messages, up over the tab row.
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
    -- "fade": pitch under the lower half, running out to nothing towards the top.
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

-- Reused lists (Parts.ChildrenInto): the paint runs after every click. One per depth, the
-- buttons of a window are listed inside the loop over the windows.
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

-- The input is Blizzard's ChatFrame1EditBox. Its resting border goes; the border Blizzard shows
-- with the focus stays and turns gold, so the focus shows without a script on the box.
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
    -- Chattynator builds its windows and runs its theme at PLAYER_LOGIN; BoroUI follows just after.
    CH.Paint()
    C_Timer.After(1, now)
    C_Timer.After(5, now)
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_CHAT_WINDOWS", "GLOBAL_MOUSE_UP" }) do
        ns.Events:Register(e, watch, later)
    end
end)
