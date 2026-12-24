local _, ns = ...

-- BoroUI's own micro menu: own buttons exactly over Blizzard's, which stay where they are, invisible.
-- A click goes through a secure button (one the game trusts) to Blizzard's button, so Blizzard's own
-- code opens the window, also in combat, and nothing gets "taint" (the mark the game puts on what
-- addon code touched). Blizzard's menu still decides order, place and size; BoroUI only reads them.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local L = ns.L

local M = {}
ns.MicroMenu = M

ns.Config:Register("micromenu", { style = "bar", fade = false })
local function cfg() return ns.Config:Get("micromenu") end

local menu, box, bar, strip, poll, queued, away  -- menu, box: Blizzard's MicroMenu and its container
local buttons = {}  -- own buttons in Blizzard's order; .source is Blizzard's button

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

-- Blizzard's sign without its state ending: "UI-HUD-MicroMenu-Guild" from "...-Guild-Up".
local function atlasBase(b)
    local tex = b:GetNormalTexture()
    local atlas = isWidget(tex) and tex:GetAtlas()
    if type(atlas) == "string" then return (atlas:gsub("%-Up$", "")) end
end

-- Every state is read from Blizzard's button: pressed (its window is open), disabled, dot, glow.
local function paint(o)
    local b, style = o.source, cfg().style
    local pushed, off = b:GetButtonState() == "PUSHED", not b:IsEnabled()
    local base = atlasBase(b)
    if base then
        o.icon:SetAtlas(base .. (off and "-Disabled" or pushed and "-Down" or o.over and "-Mouseover" or "-Up"))
        -- Gold only at the open window, and under the mouse in the bar style.
        Skin.Tint(o.icon, off and C.dimmer or (pushed or o.over and style == "bar") and C.gold
            or o.over and C.inkHi or C.inkSoft, true)
    else
        o.icon:SetDesaturated(off)
    end
    o.tile:SetShown(style == "buttons")
    o.field:SetShown(style == "bar")
    o.mark:SetShown(style == "bar" and pushed)
    local dot = b.NotificationOverlay
    o.dot:SetShown(isWidget(dot) and dot:IsShown() and true or false)
    local glow = type(b.IsPulsing) == "function" and b:IsPulsing() and true or false
    if glow ~= o.glowing then
        o.glowing = glow
        o.glow:SetShown(glow)
        if glow then o.pulse:Play() else o.pulse:Stop() end
    end
end

-- The character button shows the player's face instead of a sign.
local function portraits()
    for _, o in ipairs(buttons) do
        if o.face then SetPortraitTexture(o.icon, "player") end
    end
end

-- BoroUI's buttons take the rectangles of Blizzard's. They are protected (the game blocks moving,
-- showing and hiding them in combat), so this runs only out of combat.
local function mirror()
    bar:SetShown(not away)
    if away then return end
    local left, bottom = menu:GetLeft(), menu:GetBottom()
    local scale, screen = menu:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not (left and bottom and scale and screen and screen > 0) then return end  -- not laid out yet
    -- With the menu's scale the bar counts in the menu's units: sizes and offsets are taken as they are.
    bar:SetScale(scale / screen)
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
    bar:SetSize(menu:GetWidth(), menu:GetHeight())
    for _, o in ipairs(buttons) do
        local b = o.source
        local x, y = b:GetLeft(), b:GetBottom()
        local shown = b:IsShown() and x and y and true or false
        o:SetShown(shown)
        if shown then
            o:SetSize(b:GetWidth(), b:GetHeight())
            o:ClearAllPoints()
            o:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", x - left, y - bottom)
        end
    end
end

local function alpha()
    local want = 1
    if away then
        want = 0
    elseif cfg().fade then
        -- The frame's own IsMouseOver (the global MouseIsOver is gone in 12.x).
        want = bar:IsMouseOver(6, -6, -6, 6) and 1 or 0
    end
    if bar:GetAlpha() ~= want then bar:SetAlpha(want) end
end

local function refresh()
    queued = false
    -- In a vehicle or pet battle Blizzard moves its menu into that bar: there it is the visible one.
    away = menu:GetParent() ~= box
    menu:SetAlpha(away and 1 or 0)
    alpha()
    for _, o in ipairs(buttons) do paint(o) end
    ns.Combat:Defer(mirror)
end

-- Many signals arrive in one frame (Blizzard updates every button): one refresh a frame later.
local function queue()
    if queued then return end
    queued = true
    ns.Scheduler:After(0, refresh)
end

local function enter(o)
    o.over = true
    paint(o)
    local b = o.source
    GameTooltip:SetOwner(o, "ANCHOR_RIGHT")
    -- Blizzard keeps name and key of the button in this field.
    Theme:TipHead(GameTooltip, type(b.tooltipText) == "string" and b.tooltipText or "")
    if not b:IsEnabled() then
        local why = b.minLevel and FEATURE_BECOMES_AVAILABLE_AT_LEVEL:format(b.minLevel) or b.disabledTooltip
        if type(why) == "function" then why = why(b) end
        if type(why) == "string" then Theme:TipLine(GameTooltip, why, true) end
    end
    if b == rawget(_G, "MainMenuMicroButton") then
        local _, _, home, world = GetNetStats()
        Theme:TipLine(GameTooltip, ("%s: %d / %d\194\160ms"):format(L("Latenz (Heim / Welt)"), home, world))
        Theme:TipLine(GameTooltip, ("%s: %d"):format(L("Bilder pro Sekunde"), math.floor(GetFramerate() + 0.5)))
    end
    GameTooltip:Show()
end

local function leave(o)
    o.over = false
    paint(o)
    GameTooltip:Hide()
end

local function makeButton(b, i)
    local o = CreateFrame("Button", "BoroUIMicroButton" .. i, bar, "SecureActionButtonTemplate")
    o.source = b
    -- Both, so the click counts whatever the player's "cast on key down" setting is.
    o:RegisterForClicks("AnyUp", "AnyDown")
    o:SetAttribute("type", "click")
    o:SetAttribute("clickbutton", b)
    o.tile = Theme:Plate(o, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true, inset = 1, base = 3 })
    -- The game shows the HIGHLIGHT layer only while the mouse is on the button.
    o.field = Theme:Plate(o, { layer = "HIGHLIGHT", radius = R.control, fill = C.text, alpha = 0.1, ring = false, inset = 3 })
    o.icon = o:CreateTexture(nil, "ARTWORK")
    o.face = not atlasBase(b) and isWidget(b.Portrait)
    if o.face then
        o.icon:SetPoint("TOPLEFT", 7, -7)
        o.icon:SetPoint("BOTTOMRIGHT", -7, 7)
        o.icon:SetTexCoord(0.2, 0.8, 0.0666, 0.9)
        local mask = o:CreateMaskTexture()
        mask:SetAtlas("UI-HUD-MicroMenu-Portrait-Mask")
        mask:SetSize(35, 65)
        mask:SetPoint("CENTER")
        o.icon:AddMaskTexture(mask)
    else
        o.icon:SetAllPoints(o)
    end
    -- The gold line at the open window.
    o.mark = o:CreateTexture(nil, "OVERLAY")
    o.mark:SetTexture(Theme.bar)
    Skin.Tint(o.mark, C.gold)
    o.mark:SetPoint("BOTTOMLEFT", 8, 2)
    o.mark:SetPoint("BOTTOMRIGHT", -8, 2)
    o.mark:SetHeight(2)
    -- Blizzard's own dot (something new) and glow (a hint points at the button).
    o.dot = o:CreateTexture(nil, "OVERLAY")
    o.dot:SetAtlas("UI-HUD-MicroMenu-Communities-Icon-Notification")
    o.dot:SetSize(21, 21)
    o.dot:SetPoint("TOP", 0, 6)
    o.glow = o:CreateTexture(nil, "OVERLAY")
    o.glow:SetAtlas("UI-HUD-MicroMenu-Highlightalert")
    o.glow:SetAllPoints(o)
    o.glow:Hide()
    o.pulse = o.glow:CreateAnimationGroup()
    o.pulse:SetLooping("BOUNCE")
    local fade = o.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.2)
    fade:SetDuration(1)
    o:HookScript("OnEnter", enter)
    o:HookScript("OnLeave", leave)
    o:HookScript("PostClick", queue)
    -- Blizzard's buttons announce these changes themselves; its registry calls addon code safely.
    if type(b.RegisterCallback) == "function" then
        for _, event in ipairs({ "OnEnable", "OnDisable", "OnBeginPulse", "OnEndPulse", "OnNewNotification",
            "OnDismissedNotification" }) do
            pcall(b.RegisterCallback, b, event, queue, o)
        end
    end
    return o
end

-- The buttons Blizzard put into its menu on this client, in its order.
local function sources()
    local list = {}
    for _, child in ipairs({ menu:GetChildren() }) do
        if usable(child) and type(child.layoutIndex) == "number" and type(child.GetButtonState) == "function" then
            list[#list + 1] = child
        end
    end
    table.sort(list, function(a, b) return a.layoutIndex < b.layoutIndex end)
    return list
end

-- Style and fading from the settings; nothing here is blocked in combat.
function M.Apply()
    if not bar then return end
    strip:SetShown(cfg().style ~= "icons")
    for _, o in ipairs(buttons) do paint(o) end
    if cfg().fade and not poll then
        poll = ns.Scheduler:Every(0.2, alpha, M)
    elseif not cfg().fade and poll then
        ns.Scheduler:Cancel(poll)
        poll = nil
    end
    alpha()
end
Skin.ApplyMicroMenu = M.Apply

function M.Bar() return bar, strip end  -- tests
function M.Buttons() return buttons end

function M.Start()
    local m, c = rawget(_G, "MicroMenu"), rawget(_G, "MicroMenuContainer")
    if bar or not usable(m) or not usable(c) then return end
    menu, box = m, c
    bar = CreateFrame("Frame", "BoroUIMicroMenu", UIParent)
    bar:SetFrameStrata(box:GetFrameStrata() or "MEDIUM")
    -- Above Blizzard's buttons, so the mouse reaches BoroUI's.
    bar:SetFrameLevel(120)
    strip = Skin.Strip(bar)
    for i, b in ipairs(sources()) do buttons[i] = makeButton(b, i) end
    portraits()

    -- A "hook" (own code after Blizzard's) on the function Blizzard calls when a window opens or closes.
    if type(UpdateMicroButtons) == "function" then hooksecurefunc("UpdateMicroButtons", queue) end
    -- BoroUI's own frame in Blizzard's menu tells when the menu changes its size.
    local probe = CreateFrame("Frame", nil, bar)
    probe:SetAllPoints(menu)
    probe:SetScript("OnSizeChanged", queue)
    -- The holder (BoroUI's frame that carries Blizzard's menu) is moved and scaled by BoroUI.
    local holder = _G.BorometerHolder_micromenu
    if holder then
        hooksecurefunc(holder, "SetPoint", queue)
        hooksecurefunc(holder, "SetScale", queue)
        ns.Mover:OnDrag("Holder_micromenu", queue)
    end
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
        ns.Events:Register(event, M, queue)
    end
    bar:RegisterEvent("PORTRAITS_UPDATED")
    bar:RegisterEvent("PLAYER_ENTERING_WORLD")
    bar:RegisterUnitEvent("UNIT_PORTRAIT_UPDATE", "player")
    bar:SetScript("OnEvent", portraits)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        for _, event in ipairs({ "EditMode.Exit", "ProfessionsFrame.Show", "ProfessionsFrame.Hide" }) do
            EventRegistry:RegisterCallback(event, queue, M)
        end
    end
    M.Apply()
    queue()
end

-- The switch "Mikromenü" of the skins turns the menu on; off is Blizzard's menu after /reload.
Skin:Register("MicroMenu", "Blizzard_MicroMenu", M.Start)
