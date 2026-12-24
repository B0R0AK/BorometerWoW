local _, ns = ...

-- Entry points: /boro, addon compartment, BoroUI's edit mode, Blizzard's Edit Mode. Edit Mode is
-- followed through EventRegistry only; nothing is registered into Edit Mode itself ("taint":
-- the game marks what addon code touches and later blocks protected actions).
-- The windows themselves are in the addon BoroUI_Options; ns.WithOptions loads it first
-- (Core/OptionsLoader.lua). Choosing an element in the game: its file HubPick.lua.
local Hub = {}
ns.Hub = Hub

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
    ns.LoadOptions()  -- the edit bar and the quick settings come with the options
    Hub.returnToSettings = BorometerSettings ~= nil and BorometerSettings:IsShown()
    if BorometerSettings then BorometerSettings:Hide() end
    if ns.Mover.picking then ns.Mover:SetUnlocked(false) end
    if not ns.Mover:IsUnlocked() then ns.Mover:SetUnlocked(true) end
end

-- Opens the settings window.
function Hub:Toggle()
    ns.WithOptions(function() ns.Settings:Toggle() end)
end

function Hub:Show()
    ns.WithOptions(function() ns.Settings:Open() end)
end

-- Blizzard's Edit Mode is its own thing: BoroUI's handles do not show in it. A running visit of
-- BoroUI's edit mode ends (its changes stay, or go when the player chose "Verwerfen" on the
-- way here); BoroUI's button shows beside Blizzard's window.
local function onEnterEditMode()
    local M = ns.Mover
    local bar = ns.EditBar  -- nil until BoroUI_Options is loaded
    if M.picking then
        M:SetUnlocked(false)
    elseif M:IsUnlocked() then
        if bar and bar.pending == "discard" then ns.MoverSession.Discard() else ns.MoverSession.Save() end
    end
    ns.WithOptions(function() ns.EditBar.ShowSide() end)
end

local function onExitEditMode()
    if ns.EditBar then ns.EditBar.HideSide() end
end

-- BoroUI's button in the game menu: our own frame, never from Blizzard's button pool (taint).
local function gameMenuButton()
    local menu = GameMenuFrame
    if not ns.Skin.IsWidget(menu) or Hub.gameMenuButton then return end
    local b = ns.UI.Button(menu, "BoroUI", 200, function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) end
        if HideUIPanel then HideUIPanel(menu) else menu:Hide() end
        Hub:Show()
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

-- First start of BoroUI on this character: the welcome assistant, a moment after the world is in.
-- Only this test runs at every login; the assistant's files load when it is due.
local first = {}
ns.Events:Register("PLAYER_ENTERING_WORLD", first, function()
    ns.Events:Unregister("PLAYER_ENTERING_WORLD", first)
    if not BorometerDB or (BorometerDB.welcomed and BorometerDB.welcomed[ns.charKey]) then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(3, function()
            if InCombatLockdown() then return end
            ns.WithOptions(function() ns.Debug.Guard("Welcome", ns.Welcome.Open) end)
        end)
    end
end)
