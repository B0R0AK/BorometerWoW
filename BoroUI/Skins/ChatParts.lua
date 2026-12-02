local _, ns = ...

-- The parts around Blizzard's chat (redesign 02.12.2026, wish: "es soll sich anfühlen, als wäre es
-- natürlich. Man soll auch Sachen einblenden oder ausblenden können"): tabs, the buttons of the
-- column, scroll arrows, thumb, the jump-to-bottom button, the size grip and the surface each show
-- "always", "hover" (soft in and out with the pointer) or "never" (invisible and without a mouse
-- area; the function stays Blizzard's, the settings page says where to find it).
-- Hover is Blizzard's own detection: FCF_OnUpdate calls FCF_FadeInChatFrame when the pointer rests
-- on a chat window (its tabs, column and scroll bar count) and FCF_FadeOutChatFrame a second after
-- it left. Post-hooks on these two mark the window awake; the parts then fade by an Alpha
-- animation of their own (engine work, no OnUpdate). Typing into a window keeps it awake.
-- Nothing is written into Blizzard's chat tables: entries, states and wanted alphas are kept here,
-- in tables keyed by the frames (weak keys).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local P = {}
ns.ChatParts = P

P.FADE_IN, P.FADE_OUT = 0.15, 0.45
P.KEYS = { "tabs", "social", "channel", "tts", "menu", "minimize", "arrows", "bottom", "thumb", "resize" }

-- The settings of the chat skin (all of its files read them; Options/ChatPage.lua writes them).
ns.Config:Register("chatskin", {
    alpha = 0.82, font = true, head = true,
    surface = "fade",           -- card | head | fade | none
    surfaceShow = "always",     -- always | hover
    face = "all", size = 0, edge = "all",  -- "all" = Wie alle; size 0 = Blizzard's size per window
    parts = { tabs = "always", social = "hover", channel = "hover", tts = "hover", menu = "hover",
        minimize = "hover", arrows = "never", bottom = "hover", thumb = "hover", resize = "hover" },
    input = "plate",            -- plate | line | none
    inputPos = "below",         -- below | above
    inputHeader = true,
    fadeText = "blizz",         -- blizz | 30 | 60 | 300 | never
})
local function cfg() return ns.Config:Get("chatskin") end

-- Blizzard's art, kept at alpha 0 (Blizzard fades it in on mouse-over) and hidden: the button
-- column's background stood as a coloured strip beside the card (tested 01.12.2026).
local artBusy = false
local function keepHidden(region, alpha)
    if artBusy or alpha == 0 then return end
    artBusy = true
    region:SetAlpha(0)
    artBusy = false
end
local artHooked = setmetatable({}, { __mode = "k" })
function P.HideArt(region)
    if not isWidget(region) then return end
    region:SetAlpha(0)
    if artHooked[region] then return end
    artHooked[region] = true
    hooksecurefunc(region, "SetAlpha", keepHidden)
    if region.Hide and region.Show then
        region:Hide()
        hooksecurefunc(region, "Show", function(self) self:Hide() end)
    end
end

-- The mode of a part: "always" | "hover" | "never"; the surface knows only always and hover.
function P.Mode(key)
    local o = cfg()
    local m
    if key == "surface" then m = o.surfaceShow else m = o.parts and o.parts[key] end
    if m == "hover" or m == "never" then return m end
    return "always"
end

-- Awake windows: Blizzard faded them in (pointer on the window), or their input has the focus.
local awake = setmetatable({}, { __mode = "k" })
local typing = setmetatable({}, { __mode = "k" })
local scrollAwake = setmetatable({}, { __mode = "k" })  -- Blizzard showed the scroll bar (also: scrolled up)
local function main() return rawget(_G, "DEFAULT_CHAT_FRAME") or rawget(_G, "ChatFrame1") end
function P.Awake(cf, scroll)
    cf = cf or main()
    if not cf then return false end
    return (awake[cf] or typing[cf] or (scroll and scrollAwake[cf])) and true or false
end

-- Alpha ------------------------------------------------------------------------------------------
local wanted = setmetatable({}, { __mode = "k" })   -- region -> alpha BoroUI wants
local fades = setmetatable({}, { __mode = "k" })    -- region -> { group, anim, from, to }
local pinned = setmetatable({}, { __mode = "k" })
local busy = false
local function put(region, a)
    busy = true
    region:SetAlpha(a)
    busy = false
end

-- Regions Blizzard fades itself (UIFrameFade over two seconds: tabs, the button column, scroll bar,
-- jump-to-bottom, the dock's overflow button) keep the alpha BoroUI wants by a post-hook; the
-- others are left alone by Blizzard and need none.
local function onSetAlpha(self, a)
    if busy then return end
    local w = wanted[self]
    if w == nil or a == w then return end
    local f = fades[self]
    if f and f.group:IsPlaying() then return end
    put(self, w)
end
function P.Pin(region)
    if not isWidget(region) or pinned[region] then return end
    pinned[region] = true
    hooksecurefunc(region, "SetAlpha", onSetAlpha)
end

-- Soft change to `a`: an Alpha animation from the alpha shown now (also from the middle of a
-- running fade) to the new one; at the end the alpha is set for good.
function P.FadeTo(region, a, instant)
    if not isWidget(region) then return end
    wanted[region] = a
    local f = fades[region]
    local cur = region:GetAlpha() or 1
    if f and f.group:IsPlaying() then
        local p = f.anim:GetProgress()
        if type(p) == "number" then cur = f.from + (f.to - f.from) * p end
        f.group:Stop()
        put(region, cur)
    end
    if instant or math.abs(cur - a) < 0.02 or type(region.CreateAnimationGroup) ~= "function" then
        put(region, a)
        return
    end
    if not f then
        local g = region:CreateAnimationGroup()
        local anim = g:CreateAnimation("Alpha")
        g:SetToFinalAlpha(true)
        g:SetScript("OnFinished", function()
            local w = wanted[region]
            if w ~= nil then put(region, w) end
        end)
        f = { group = g, anim = anim }
        fades[region] = f
    end
    f.from, f.to = cur, a
    f.anim:SetFromAlpha(cur)
    f.anim:SetToAlpha(a)
    f.anim:SetDuration(a > cur and P.FADE_IN or P.FADE_OUT)
    f.group:Play()
end

-- Lets Blizzard drive the alpha again (a part back from "never" whose alpha is Blizzard's).
local function release(region)
    if wanted[region] == nil then return end
    wanted[region] = nil
    local f = fades[region]
    if f and f.group:IsPlaying() then f.group:Stop() end
    put(region, 1)
end

-- Mouse ------------------------------------------------------------------------------------------
local mouse0 = setmetatable({}, { __mode = "k" })  -- frame -> mouse state before "never"
local function setMouse(frame, on)
    if not isWidget(frame) or type(frame.EnableMouse) ~= "function" then return end
    if frame.IsProtected and frame:IsProtected() and InCombatLockdown() then
        ns.Combat:Defer(setMouse, frame, on)
        return
    end
    if on then
        if mouse0[frame] == nil then return end
        frame:EnableMouse(mouse0[frame])
        mouse0[frame] = nil
    else
        if mouse0[frame] == nil then
            mouse0[frame] = type(frame.IsMouseEnabled) ~= "function" or frame:IsMouseEnabled() ~= false
        end
        frame:EnableMouse(false)
    end
end

-- Entries ----------------------------------------------------------------------------------------
-- An entry: a part `key` of the window `cf` (nil: the dock's window), the `region` that fades, the
-- frames whose mouse goes with "never" (`mouse`), `free` (Blizzard's alpha while not "never"),
-- `pin` (Blizzard fades the region), `scroll` (awake also while Blizzard shows the scroll bar).
local entries, known = {}, setmetatable({}, { __mode = "k" })
function P.Add(cf, key, region, o)
    if not isWidget(region) or known[region] then return end
    o = o or {}
    local e = { cf = cf, key = key, region = region, mouse = o.mouse, free = o.free, scroll = o.scroll }
    known[region] = e
    entries[#entries + 1] = e
    if o.pin then P.Pin(region) end
    P.Apply(e, true)
    return e
end

-- Shown by the mode: 1 or 0 (`full` for regions shown less than fully).
function P.Apply(e, instant)
    local mode = P.Mode(e.key)
    local cf = e.cf or main()
    if e.free and mode ~= "never" then
        release(e.region)
    else
        local show = mode == "always" or (mode == "hover" and P.Awake(cf, e.scroll))
        P.FadeTo(e.region, show and 1 or 0, instant)
    end
    if e.mouse then
        for _, m in ipairs(e.mouse) do setMouse(m, mode ~= "never") end
    end
end

-- All entries again (settings), or those of one window (it woke or fell asleep).
function P.Refresh(cf, instant)
    local dock = main()
    for _, e in ipairs(entries) do
        if cf == nil or e.cf == cf or (e.cf == nil and cf == dock) then P.Apply(e, instant) end
    end
end

-- Whether a window's button column holds nothing to see: then the card leaves it out.
function P.ColumnEmpty(cf)
    if cf == rawget(_G, "ChatFrame1") then
        for _, k in ipairs({ "social", "channel", "tts", "menu" }) do
            if P.Mode(k) ~= "never" then return false end
        end
        return true
    end
    return P.Mode("minimize") == "never"
end

-- Typing keeps the window (and the dock's buttons) awake.
function P.SetTyping(cf, on)
    if not cf then return end
    typing[cf] = on or nil
    P.Refresh(cf)
end

-- Scroll bar: the thumb a narrow line like in BoroUI's settings window (3 px), the track and the
-- art of the arrows quiet. Only alpha and own regions; the thumb's hover is a script hook.
function P.ScrollBar(sb)
    if not isWidget(sb) or not Skin.Once(sb) then return end
    Skin.Hide(sb.Backplate)
    Skin.Hide(sb.Background)
    local track = sb.Track
    local thumb = isWidget(track) and track.Thumb
    if isWidget(track) then
        for _, k in ipairs({ "Begin", "Middle", "End" }) do Skin.Hide(track[k]) end
    end
    if isWidget(thumb) then
        for _, k in ipairs({ "Begin", "Middle", "End" }) do Skin.Hide(thumb[k]) end
        local line = thumb:CreateTexture(nil, "ARTWORK")
        line:SetTexture(Theme.bar)
        line:SetWidth(3)
        line:SetPoint("TOP", thumb, "TOP", 0, -1)
        line:SetPoint("BOTTOM", thumb, "BOTTOM", 0, 1)
        local c, h = C.dim, C.text
        line:SetVertexColor(c[1], c[2], c[3], 0.8)
        thumb:HookScript("OnEnter", function() line:SetVertexColor(h[1], h[2], h[3], 1) end)
        thumb:HookScript("OnLeave", function() line:SetVertexColor(c[1], c[2], c[3], 0.8) end)
        P.thumbLine = P.thumbLine or setmetatable({}, { __mode = "k" })
        P.thumbLine[sb] = line
    end
    for _, key in ipairs({ "Back", "Forward" }) do
        local arrow = sb[key]
        if isWidget(arrow) then Skin.Tint(arrow.Texture, C.dim, true) end
    end
end

-- Blizzard's fade of the chat, once: the windows wake and sleep with it.
local hooked = false
function P.Hook()
    if hooked then return end
    hooked = true
    if type(FCF_FadeInChatFrame) == "function" then
        hooksecurefunc("FCF_FadeInChatFrame", function(cf)
            if isWidget(cf) and not awake[cf] then awake[cf] = true P.Refresh(cf) end
        end)
    end
    if type(FCF_FadeOutChatFrame) == "function" then
        hooksecurefunc("FCF_FadeOutChatFrame", function(cf)
            if isWidget(cf) and awake[cf] then awake[cf] = nil P.Refresh(cf) end
        end)
    end
    -- The scroll bar also shows when the window is scrolled up (the jump-to-bottom button flashes).
    if type(FCF_FadeInScrollbar) == "function" then
        hooksecurefunc("FCF_FadeInScrollbar", function(cf)
            if isWidget(cf) and not scrollAwake[cf] then scrollAwake[cf] = true P.Refresh(cf) end
        end)
    end
    if type(FCF_FadeOutScrollbar) == "function" then
        hooksecurefunc("FCF_FadeOutScrollbar", function(cf)
            if isWidget(cf) and scrollAwake[cf] then scrollAwake[cf] = nil P.Refresh(cf) end
        end)
    end
end

P._entries = function() return entries end  -- tests
P._wanted = function(r) return wanted[r] end  -- tests
