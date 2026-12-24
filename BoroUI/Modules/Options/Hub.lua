local _, ns = ...
local L = ns.L

-- Entry points: /boro, addon compartment, BoroUI's edit mode, Blizzard's Edit Mode. Edit Mode is
-- followed through EventRegistry only; nothing is registered into Edit Mode itself ("taint":
-- the game marks what addon code touches and later blocks protected actions).
local Hub = {}
ns.Hub = Hub
local Theme = ns.Theme
local C = Theme.color

-- Blizzard decorations that can be hidden.
ns.Config:Register("hide", { endCaps = false, bagBar = false })

local function capFrames()
    local caps = MainActionBar and MainActionBar.EndCaps
    if type(caps) ~= "table" then return {} end
    local out = {}
    for _, key in ipairs({ "LeftEndCap", "RightEndCap" }) do
        local cap = caps[key]
        if type(cap) == "table" and cap.Hide then out[#out + 1] = cap end
    end
    return out
end

-- End caps hang on the protected main bar: hidden and shown only out of combat.
local capHooked = setmetatable({}, { __mode = "k" })
local function applyCaps(hidden)
    for _, cap in ipairs(capFrames()) do
        if not capHooked[cap] then
            capHooked[cap] = true
            cap:HookScript("OnShow", function(self)
                if ns.Config:Get("hide").endCaps then ns.Combat:Defer(self.Hide, self) end
            end)
        end
        if type(cap.Texture) == "table" then cap.Texture:SetAlpha(hidden and 0 or 1) end
        if hidden then
            cap:Hide()
        elseif type(cap.UpdateVisibility) == "function" then
            cap:UpdateVisibility()  -- Blizzard decides again
        else
            cap:Show()
        end
    end
end

-- The bag bar is hidden as a whole; OnShow hides it again while the switch is on.
local bagHook = false
local function applyBagBar(hidden)
    local bar = BagsBar
    if not bar then return end
    if not bagHook then
        bagHook = true
        bar:HookScript("OnShow", function(self)
            if ns.Config:Get("hide").bagBar then ns.Combat:Defer(ns.HideBase, self) end
        end)
    end
    if hidden then ns.HideBase(bar) else bar:Show() end
end

function Hub:ApplyHidden()
    ns.Combat:Defer(function()
        local hide = ns.Config:Get("hide")
        applyCaps(hide.endCaps)
        applyBagBar(hide.bagBar)
    end)
end

-- Opens BoroUI's edit mode (never toggles). The bar: EditBar.lua.
function Hub:ToggleMovers()
    Hub.returnToSettings = BorometerSettings ~= nil and BorometerSettings:IsShown()
    if BorometerSettings then BorometerSettings:Hide() end
    if ns.Mover.picking then ns.Mover:SetUnlocked(false) end
    if not ns.Mover:IsUnlocked() then ns.Mover:SetUnlocked(true) end
end

-- Opens the settings window.
function Hub:Toggle()
    ns.Settings:Toggle()
end

function Hub:Show()
    ns.Settings:Open()
end

-- Switch "places per Edit Mode layout".
local layoutChecks = {}
local function layoutCheck(parent)
    local c
    c = ns.UI.Check(parent, 150, "Plätze je Layout",
        function() return ns.MoverLayouts.Mode() == "layout" end,
        function(v) ns.MoverLayouts:SetMode(v and "layout" or "profile") end,
        function() for _, other in ipairs(layoutChecks) do other:Refresh() end end)
    c:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L("Plätze je Layout"))
        Theme:TipLine(GameTooltip, L("BoroUI merkt die Plätze für jedes Layout von Blizzards Edit Mode einzeln und wechselt sie mit dem Layout."), true)
        Theme:TipLine(GameTooltip, L("Beim Umschalten geht nichts verloren."), true)
        GameTooltip:Show()
    end)
    c:HookScript("OnLeave", function() GameTooltip:Hide() end)
    layoutChecks[#layoutChecks + 1] = c
    c:Refresh()
    return c
end
Hub.LayoutCheck = layoutCheck

-- "Im Spiel anklicken …": the handles show, a click on one opens the element's settings.
local pickBar
local reopen  -- the settings window was open before
local function buildPickBar()
    pickBar = CreateFrame("Frame", "BorometerPickBar", UIParent)
    pickBar:SetFrameStrata("FULLSCREEN")  -- above the handles
    pickBar:SetPoint("TOP", 0, -12)
    pickBar:EnableMouse(true)
    Theme:Plate(pickBar, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local text = Theme:Text(pickBar, nil, C.text, "label")
    text:SetPoint("LEFT", 14, 0)
    text:SetText(L("Klick auf ein Element öffnet seine Einstellungen · Esc bricht ab"))
    pickBar.cancel = ns.UI.Button(pickBar, "Abbrechen", 90, function() Hub:EndPick() end)
    pickBar.cancel:SetPoint("RIGHT", -10, 0)
    pickBar:SetSize(14 + (text:GetStringWidth() or 400) + 16 + 90 + 10, 40)
end

function Hub:Pick()
    if InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return
    end
    reopen = ns.Settings:IsShown()
    if reopen then BorometerSettings:Hide() end
    if ns.Mover:IsUnlocked() then ns.Mover:SetUnlocked(false) end
    ns.Mover.picking = true
    ns.Mover:SetUnlocked(true)
end

-- id: the element clicked; nil: cancelled, the settings come back as they were.
function Hub:EndPick(id)
    ns.Mover:SetUnlocked(false)
    if id then
        local key = ns.QuickSettings.PageOf(id)
        ns.Settings:Open(key or "move", key and ns.Settings.AreaOf(key, id))
    elseif reopen then
        ns.Settings:Open()
    end
end

-- Tooltip of a handle: "Einheitenfenster › Ziel".
function Hub.PickTitle(entry)
    local p = ns.Settings.PageEntry(ns.QuickSettings.PageOf(entry.id) or "move")
    return L(p[2]) .. " › " .. L(entry.label)
end

hooksecurefunc(ns.Mover, "SetUnlocked", function()
    local picking = ns.Mover.picking
    if picking and not pickBar then buildPickBar() end
    if pickBar then pickBar:SetShown(picking and true or false) end
end)

-- Blizzard's Edit Mode is its own thing: BoroUI's handles do not show in it. A running visit of
-- BoroUI's edit mode ends (its changes stay, or go when the player chose "Verwerfen" on the
-- way here); BoroUI's button shows beside Blizzard's window.
local function onEnterEditMode()
    local M = ns.Mover
    if M.picking then
        M:SetUnlocked(false)
    elseif M:IsUnlocked() then
        if ns.EditBar.pending == "discard" then ns.MoverSession.Discard() else ns.MoverSession.Save() end
    end
    ns.EditBar.ShowSide()
end

local function onExitEditMode()
    ns.EditBar.HideSide()
end

-- BoroUI's button in the game menu: our own frame, never from Blizzard's button pool (taint).
local function gameMenuButton()
    local menu = GameMenuFrame
    if not ns.Skin.IsWidget(menu) or Hub.gameMenuButton then return end
    local b = ns.UI.Button(menu, "BoroUI", 200, function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) end
        if HideUIPanel then HideUIPanel(menu) else menu:Hide() end
        ns.Settings:Open()
    end)
    Hub.gameMenuButton = b
    local ROOM = 14
    local function fit()
        -- Size like Blizzard's buttons, room below the last one.
        local first = type(menu.buttons) == "table" and menu.buttons[1]
        local w = first and first.GetWidth and first:GetWidth() or 200
        local h = first and first.GetHeight and first:GetHeight() or 28
        if w and w > 20 then b:SetWidth(w) end
        if h and h > 10 then b:SetHeight(h) end
        b:ClearAllPoints()
        b:SetPoint("BOTTOM", menu, "BOTTOM", 0, (menu.bottomPadding or 34) - 4)
        local height = menu:GetHeight() or 0
        if height > 0 then menu:SetHeight(height + (b:GetHeight() or 28) + ROOM) end
    end
    if type(menu.Layout) == "function" then hooksecurefunc(menu, "Layout", fit) end
    fit()
end

ns.Events:Register("PLAYER_LOGIN", Hub, function()
    Hub:ApplyHidden()
    gameMenuButton()
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Enter", onEnterEditMode, Hub)
        EventRegistry:RegisterCallback("EditMode.Exit", onExitEditMode, Hub)
    end
end)

-- The game menu can load after login.
ns.Events:Register("ADDON_LOADED", gameMenuButton, function(_, _, name)
    if name == "Blizzard_GameMenu" then gameMenuButton() end
    if Hub.gameMenuButton then ns.Events:Unregister("ADDON_LOADED", gameMenuButton) end
end)

-- Called by name from the addon compartment (TOC: AddonCompartmentFunc).
function Borometer_OnAddonCompartmentClick()
    Hub:Toggle()
end
