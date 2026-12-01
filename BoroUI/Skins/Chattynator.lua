local _, ns = ...

-- Chattynator (wish 01.12.2026; also built for Forever, its TOC lists 16001). Chattynator has no
-- public skin interface (its skin listeners are private), so this works on its frames, read from
-- a public mirror of its source (Display/Main.lua, Tabs.lua, Buttons.lua, Skins/Dark.lua,
-- Skins/Blizzard.lua; nothing copied, the code is "All Rights Reserved"):
--   chat windows   children of ChattynatorHyperlinkHandler with ScrollingMessagesWrapper; the
--                  active Chattynator skin puts its background in frame.background (a texture in
--                  "Dark", a bordered frame in "Blizzard")
--   tabs           pooled buttons in frame.TabsBar.tabsPool; "Dark" paints Left/Middle/Right
--                  textures, "Blizzard" a frame in tab.background; SetSelected per tab
--   buttons        frame.ButtonsBar: search, copy, settings, scroll to end, each with an Icon
--   input          ChatFrame1EditBox (named border textures, "Dark": editBox.background)
-- Chattynator's skin keeps running underneath; Borometer hides its art (with SetAlpha post-hooks,
-- Chattynator sets alpha again on hover and settings changes) and lays its own plates over.
-- Flash textures of a tab with news stay Chattynator's (they tell where new messages are).
-- Each chat window is a window for Borometer's look settings (Fenster → Aussehen): opacity and
-- border can be set there, like for every skinned window.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget

local busy = false
local function stayHidden(region, alpha)
    if busy or alpha == 0 then return end
    busy = true
    region:SetAlpha(0)
    busy = false
end

local hidden = setmetatable({}, { __mode = "k" })
local function hide(region)
    if not isWidget(region) or hidden[region] then return end
    hidden[region] = true
    region:SetAlpha(0)
    hooksecurefunc(region, "SetAlpha", stayHidden)
end

-- Tabs -------------------------------------------------------------------------------------------

local TAB_ART = { "Left", "Middle", "Right", "background" }
local tabs = setmetatable({}, { __mode = "k" })

local function paintTab(tab)
    local t = tabs[tab]
    if not t then return end
    local on = tab.selected and true or false
    t.on:SetShown(on)
    t.mark:SetShown(on)
    local fs = tab:GetFontString()
    if isWidget(fs) then
        local ink = on and C.inkHi or C.text
        fs:SetTextColor(ink[1], ink[2], ink[3], 1)
    end
end

local function skinTab(tab)
    if not isWidget(tab) or tabs[tab] then return end
    for _, k in ipairs(TAB_ART) do hide(tab[k]) end
    local t = {}
    t.plate = Theme:Plate(tab, { radius = R.control, fill = C.comb, alpha = 0.85, ring = C.hair, inset = 1, layer = "BORDER" })
    t.on = Theme:Plate(tab, { radius = R.control, fill = C.tint, ring = false, inset = 1, layer = "BORDER", base = 1 })
    t.mark = tab:CreateTexture(nil, "OVERLAY")
    t.mark:SetTexture(Theme.bar)
    t.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    t.mark:SetHeight(2)
    t.mark:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 4, 1)
    t.mark:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -4, 1)
    tabs[tab] = t
    if type(tab.SetNormalFontObject) == "function" then
        tab:SetNormalFontObject(Theme:FontObject("labelBold", "text"))
    end
    if type(tab.SetSelected) == "function" then hooksecurefunc(tab, "SetSelected", paintTab) end
    -- Chattynator sets the tab's colour (its setting per tab) on the art; the text keeps our ink.
    if type(tab.SetColor) == "function" then hooksecurefunc(tab, "SetColor", paintTab) end
    tab:HookScript("OnEnter", function(self) if tabs[self] then tabs[self].plate:SetRing(C.ctlEdgeHi) end end)
    tab:HookScript("OnLeave", function(self) if tabs[self] then tabs[self].plate:SetRing(C.hair) end end)
    paintTab(tab)
end

local function skinTabs(bar)
    local pool = isWidget(bar) and bar.tabsPool
    if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
    for tab in pool:EnumerateActive() do ns.Debug.Guard("Skin:Chattynator:tab", skinTab, tab) end
end

local pools = setmetatable({}, { __mode = "k" })
local function watchTabs(bar)
    local pool = isWidget(bar) and bar.tabsPool
    if type(pool) ~= "table" or pools[pool] then return end
    if type(pool.Acquire) ~= "function" then return end
    pools[pool] = true
    -- New tabs come from Acquire; the post-hook styles every active one (styled ones are skipped).
    hooksecurefunc(pool, "Acquire", function() skinTabs(bar) end)
end

-- Buttons ----------------------------------------------------------------------------------------

local buttons = setmetatable({}, { __mode = "k" })
local function skinButton(button)
    if not isWidget(button) or buttons[button] then return end
    if not isWidget(button.Icon) then return end  -- Blizzard's own buttons (toasts, channels) stay
    buttons[button] = true
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
        if type(button[get]) == "function" then hide(button[get](button)) end
    end
    local plate = Theme:Plate(button, { radius = R.control, fill = C.comb, alpha = 0.85, ring = C.hair, inset = 2 })
    local icon = button.Icon
    icon:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1)
    button:HookScript("OnEnter", function()
        icon:SetVertexColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 1)
        plate:SetRing(C.ctlEdgeHi)
    end)
    button:HookScript("OnLeave", function()
        icon:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1)
        plate:SetRing(C.hair)
    end)
end

local function skinButtons(bar)
    if not isWidget(bar) then return end
    for i = 1, bar:GetNumChildren() do
        local child = select(i, bar:GetChildren())
        ns.Debug.Guard("Skin:Chattynator:button", skinButton, child)
    end
end

-- Input ------------------------------------------------------------------------------------------

local EDIT_ART = { "Left", "Right", "Mid", "FocusLeft", "FocusRight", "FocusMid" }
local inputDone = false
local function skinInput()
    local box = ChatFrame1EditBox
    if inputDone or not isWidget(box) then return end
    inputDone = true
    local name = box:GetName()
    for _, k in ipairs(EDIT_ART) do hide(_G[name .. k]) end
    hide(box.background)
    local plate = Theme:Plate(box, { radius = R.control, fill = C.wellDeep, alpha = 0.9, ring = C.hairStrong,
        inset = 2, keepRing = true })
    box:HookScript("OnEditFocusGained", function() plate:SetRing(C.gold) end)
    box:HookScript("OnEditFocusLost", function() plate:SetRing(C.hairStrong) end)
end

-- Windows ----------------------------------------------------------------------------------------

local windows = setmetatable({}, { __mode = "k" })
local count = 0

local function skinWindow(frame)
    if windows[frame] then
        skinTabs(frame.TabsBar)
        return
    end
    windows[frame] = true
    count = count + 1
    hide(frame.background)
    -- Chattynator makes frame.background when its skin loads (PLAYER_LOGIN); it may come later.
    if type(frame.SetBackgroundColor) == "function" then
        hooksecurefunc(frame, "SetBackgroundColor", function(self) hide(self.background) end)
    end
    local plate = Theme:Plate(frame, { anchor = frame.ScrollingMessagesWrapper, inset = -4,
        radius = R.surface, fill = C.comb, alpha = 0.75, ring = C.hairStrong })
    Skin.RegisterWindow(count == 1 and "Chattynator" or ("Chattynator " .. count), frame, plate)
    watchTabs(frame.TabsBar)
    skinTabs(frame.TabsBar)
    skinButtons(frame.ButtonsBar)
end

local function scan()
    local holder = ChattynatorHyperlinkHandler
    if not isWidget(holder) then return end
    for i = 1, holder:GetNumChildren() do
        local frame = select(i, holder:GetChildren())
        if isWidget(frame) and isWidget(frame.ScrollingMessagesWrapper) then
            ns.Debug.Guard("Skin:Chattynator", skinWindow, frame)
        end
    end
    ns.Debug.Guard("Skin:Chattynator:input", skinInput)
end

Skin:Register("Chattynator", "Chattynator", function()
    -- Chattynator builds its windows and runs its skin at PLAYER_LOGIN; we follow just after.
    scan()
    C_Timer.After(1, scan)
    C_Timer.After(5, scan)
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("UPDATE_CHAT_WINDOWS")
    f:SetScript("OnEvent", function() C_Timer.After(0, scan) end)
end)
