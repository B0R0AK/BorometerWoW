local _, ns = ...

-- Zygor Guides Viewer in BoroUI's look (wish 01.12.2026). Zygor's code is not public; the frames
-- below come from the player's /fstack in Forever (ZygorGuidesViewerForever 01.12.2026), the
-- Retail addon is named ZygorGuidesViewer and uses the same frame names:
--   ZygorGuidesViewerFrame.Border        the guide window: corner, edge and centre pieces
--                                         (TopLeftCorner, TopEdge … Center), TitleBar with the
--                                         logo, menu and close buttons above it
--   ZygorGuidesViewer_GuideMenu          the guide menu: the same pieces, and a Header (Center)
--   DropDownForkList<n>MenuBackdrop      Zygor's drop-down lists (its own copy of the menus)
-- The pieces are kept at alpha 0 (Zygor sets alpha again when it changes its skin or fades the
-- window; a post-hook holds them down) and BoroUI's card lies in their place. Logo, buttons,
-- texts and Zygor's own logic stay as they are.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius
local isWidget = Skin.IsWidget

local PIECES = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge",
    "BottomEdge", "LeftEdge", "RightEdge", "Center" }

local holding = false
local function hold(t, a)
    if holding or a == 0 then return end
    holding = true
    t:SetAlpha(0)
    holding = false
end
local held = setmetatable({}, { __mode = "k" })
local function hide(t)
    if not isWidget(t) or type(t.SetAlpha) ~= "function" then return end
    if not held[t] then
        held[t] = true
        hooksecurefunc(t, "SetAlpha", hold)
    end
    holding = true
    t:SetAlpha(0)
    holding = false
end

local plated = setmetatable({}, { __mode = "k" })
-- A frame drawn from the nine pieces: pieces hidden, BoroUI's plate on the frame itself (its
-- regions lie under the frame's children: logo, buttons and texts stay on top).
local function card(f, opts)
    if not isWidget(f) then return end
    for _, k in ipairs(PIECES) do hide(f[k]) end
    if f.NineSlice then for _, k in ipairs(PIECES) do hide(f.NineSlice[k]) end end
    if not plated[f] then
        plated[f] = Theme:Plate(f, opts)
    end
    return plated[f]
end

local function skinViewer()
    local v = _G.ZygorGuidesViewerFrame
    if not isWidget(v) then return false end
    card(v.Border, { radius = R.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true, keepRing = true })
    local tb = v.Border and v.Border.TitleBar
    if isWidget(tb) and not plated[tb] then
        -- A hairline under the title bar, as under BoroUI's window heads.
        plated[tb] = Theme:Hairline(v.Border, tb, "bottom", C.hairStrong)
    end
    return true
end

local function skinMenu()
    local m = _G.ZygorGuidesViewer_GuideMenu
    if not isWidget(m) then return end
    card(m, { radius = R.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true, keepRing = true })
    if isWidget(m.Header) then
        card(m.Header, { radius = 0, grad = Theme.grad.bar, ring = false })
    end
end

local function skinDropDowns()
    for i = 1, 4 do
        local bd = _G["DropDownForkList" .. i .. "MenuBackdrop"]
        if isWidget(bd) then
            card(bd, { radius = R.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, keepRing = true })
        end
    end
end

local function skinAll()
    skinViewer()
    skinMenu()
    skinDropDowns()
end

local function attach()
    local v = _G.ZygorGuidesViewerFrame
    if not skinViewer() then return end
    -- The guide menu and the drop-downs are made when first opened: skinned on the next clicks
    -- in Zygor's window and whenever they show.
    v:HookScript("OnShow", function() ns.Debug.Guard("Skin:Zygor", skinAll) end)
    local function afterClick()
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() ns.Debug.Guard("Skin:Zygor", skinAll) end)
        end
    end
    local border = v.Border
    for _, b in ipairs({ border and border.MenuSettingsButton, border and border.TitleBar and border.TitleBar.MenuButton }) do
        if isWidget(b) and b.HookScript then b:HookScript("OnClick", afterClick) end
    end
    v:HookScript("OnMouseUp", afterClick)
    for i = 1, 4 do
        local list = _G["DropDownForkList" .. i]
        if isWidget(list) then list:HookScript("OnShow", function() ns.Debug.Guard("Skin:Zygor", skinDropDowns) end) end
    end
    skinAll()
end

-- Forever's addon is ZygorGuidesViewerForever, Retail's ZygorGuidesViewer.
Skin:Register("Zygor", nil, function()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    if not (loaded and (loaded("ZygorGuidesViewerForever") or loaded("ZygorGuidesViewer"))) then return end
    attach()
    -- The guide menu may be built later: one more pass after the world is in.
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function() ns.Debug.Guard("Skin:Zygor", skinAll) end)
    end
end)
