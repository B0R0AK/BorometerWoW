local _, ns = ...

-- Blizzard's own minimap parts: icon size, hybrid map mask, expansion and event buttons, clicks,
-- coordinates, difficulty banner, clock. Nothing is written into Blizzard's tables.
local X = {}
ns.MinimapExtras = X
local Skin = ns.Skin
local Theme = ns.Theme

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end

-- Icons on the map: at 100 % Edit Mode's value stays; any other is set again after Edit Mode wrote.
local iconOurs = false
function X.IconScale()
    if type(Minimap.SetIconScale) ~= "function" then return end
    local k = math.max(0.5, math.min(2, cfg().iconScale or 1))
    if k == 1 and not iconOurs then return end
    iconOurs = k ~= 1
    Minimap:SetIconScale(k)
    X.iconScale = k
end

-- Hybrid map: Blizzard's mask region keeps its place and gets the texture of BoroUI's shape
-- (an own mask would be stored in Blizzard's table).
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local hybridOurs = false
function X.Hybrid()
    local h = rawget(_G, "HybridMinimap")
    local m = Skin.IsWidget(h) and h.CircleMask
    if not Skin.IsWidget(m) or type(m.SetTexture) ~= "function" then return end
    local o = cfg()
    if o.square then
        local shape = Theme:MapShape(o.shape, ns.MinimapTakeover.ViewSize())
        m:SetTexture(shape.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        hybridOurs = true
    elseif hybridOurs then
        m:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        hybridOurs = false
    end
end

-- Expansion and event buttons: moved into a corner of the card, put back when Blizzard re-anchors.
local held = setmetatable({}, { __mode = "k" })
local placing = false
local function buttons()
    local back = rawget(_G, "MinimapBackdrop")
    return rawget(_G, "ExpansionLandingPageMinimapButton"), Skin.IsWidget(back) and back.ExternalEventURLButton or nil
end
function X.PlaceButtons()
    local M = mod()
    if not M.border or placing then return end
    local L = ns.MinimapLook
    local c = cfg().extraPos or "BOTTOMLEFT"
    local size = L.SlotSize() + 10
    local inset = L.Corner(L.Rim() + 4, size)  -- round map: inside the circle
    local sx, sy = c:find("LEFT") and 1 or -1, c:find("TOP") and -1 or 1
    local n = 0
    placing = true
    local a, b = buttons()
    for i = 1, 2 do
        local f = i == 1 and a or b
        if Skin.IsWidget(f) and type(f.SetPoint) == "function" then
            if not held[f] then
                held[f] = true
                hooksecurefunc(f, "SetPoint", function() ns.Debug.Guard("Minimap:Buttons", X.PlaceButtons) end)
            end
            local long = math.max(f:GetWidth() or 0, f:GetHeight() or 0)
            local k = long > 0 and size / long or 1
            if f.SetScale then f:SetScale(k) end
            f:ClearAllPoints()
            f:SetPoint(c, M.border, c, (sx * (inset + n * (size + 3)) + L.CornerCut(c)) / k, sy * inset / k)
            if f:IsShown() then n = n + 1 end
        end
    end
    placing = false
end

-- The micro menu as a list at the map: Blizzard's own buttons are clicked, so each entry does
-- exactly what its button does. Labels are the buttons' tooltip titles.
X.MICRO = { "CharacterMicroButton", "ProfessionMicroButton", "PlayerSpellsMicroButton", "SpellbookMicroButton",
    "TalentMicroButton", "AchievementMicroButton", "QuestLogMicroButton", "HousingMicroButton", "GuildMicroButton",
    "LFDMicroButton", "CollectionsMicroButton", "EJMicroButton", "StoreMicroButton", "HelpMicroButton",
    "MainMenuMicroButton" }
local function microLabel(name, b)
    local t = b.tooltipText
    if ns.IsPlain(t) and type(t) == "string" and t ~= "" then
        t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        return t
    end
    return (name:gsub("MicroButton$", ""))
end
function X.MicroEntries()
    local out = {}
    for _, name in ipairs(X.MICRO) do
        local b = rawget(_G, name)
        if Skin.IsWidget(b) and type(b.Click) == "function" and b:IsShown()
            and not (type(b.IsEnabled) == "function" and not b:IsEnabled()) then
            out[#out + 1] = { label = microLabel(name, b), button = b }
        end
    end
    return out
end
function X.MicroMenu(owner)
    local MU = rawget(_G, "MenuUtil")
    if not (MU and MU.CreateContextMenu) then return end
    if InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return
    end
    MU.CreateContextMenu(owner, function(_, root)
        root:CreateButton("BoroUI", function() if ns.Hub then ns.Hub:Toggle() end end)
        if type(root.CreateDivider) == "function" then root:CreateDivider() end
        for _, e in ipairs(X.MicroEntries()) do
            root:CreateButton(e.label, function()
                if InCombatLockdown() then return ns.Debug.Print("Im Kampf nicht möglich.") end
                -- The quest log is the world map: opened the safe way, not through Blizzard's button.
                if e.button == rawget(_G, "QuestLogMicroButton") then return ns.OpenMap() end
                e.button:Click()
            end)
        end
    end)
end

-- Clicks: the map's OnMouseUp is replaced only when BoroUI needs a button (a hook still pinged).
-- Minimap is not protected.
local function middle(what)
    what = what or cfg().middleClick or "micro"
    if what == "ping" then return false end
    if what == "micro" then
        X.MicroMenu(Minimap)
    elseif what == "tracking" then
        -- Opens the tracking menu as Blizzard does.
        local t = MinimapCluster and MinimapCluster.Tracking
        local b = Skin.IsWidget(t) and t.Button
        if Skin.IsWidget(b) and type(b.OpenMenu) == "function" then b:OpenMenu() end
    elseif what == "calendar" then
        local f = rawget(_G, "ToggleCalendar")
        if type(f) == "function" then f() end
    elseif what == "map" then
        ns.OpenMap()
    end
    return true  -- "none" too: the click is taken, nothing pings
end
X.Middle = middle

local clicks = false
function X.HookClicks()
    if clicks or not Minimap then return end
    local Tray = ns.MinimapTray
    local tray = Tray and Tray.Ready and Tray:Ready()
    if not tray and (cfg().middleClick or "micro") == "ping" and (cfg().rightClick or "tray") == "tray" then return end
    clicks = true
    local blizzard = Minimap:GetScript("OnMouseUp")
    Minimap:SetScript("OnMouseUp", function(self, button, ...)
        local right = cfg().rightClick or "tray"
        if button == "RightButton" and right ~= "tray" then
            middle(right)
        elseif button == "RightButton" and Tray and Tray.Ready and Tray:Ready() then
            Tray:Toggle()
        elseif button == "MiddleButton" and middle() then
            return
        elseif blizzard then
            blizzard(self, button, ...)
        end
    end)
end

-- Coordinates: with BoroUI's on, Blizzard's own line is switched off; never switched back on.
function X.CoordsCVar()
    local o = cfg()
    local field = type(o.fieldPos) == "table" and o.fieldPos.coords
    if not (o.coords or (field and field ~= "off")) then return end
    if type(GetCVar) ~= "function" or type(SetCVar) ~= "function" then return end
    if GetCVar("minimapShowPlayerCoords") == "1" then
        ns.Combat:Defer(SetCVar, "minimapShowPlayerCoords", "0")
    end
end

-- Blizzard's header and difficulty banner (Retail), off where they would double BoroUI's.
local bannerOff = false
function X.BlizzardHeader()
    local M = mod()
    local cluster = MinimapCluster
    if not cluster or (ns.MinimapTakeover and ns.MinimapTakeover:Active()) then return end
    if M.head then Skin.Hide(cluster.BorderTop) end
    local d = cluster.InstanceDifficulty
    if not Skin.IsWidget(d) then return end
    local pos = type(cfg().fieldPos) == "table" and cfg().fieldPos.difficulty or "off"
    local own = pos ~= "off" and ns.MinimapFields ~= nil
    if own and not bannerOff then
        bannerOff = true
        d:SetAlpha(0)
        if d.EnableMouse then d:EnableMouse(false) end
    elseif not own and bannerOff then
        bannerOff = false
        d:SetAlpha(1)
        if d.EnableMouse then d:EnableMouse(true) end
    end
end

-- Clock: Blizzard's own toggles set CVar and the time manager's copy together; before the
-- time manager loads the CVar is enough.
local CLOCK = {
    military = { cvar = "timeMgrUseMilitaryTime", toggle = "TimeManager_ToggleTimeFormat" },
    ["local"] = { cvar = "timeMgrUseLocalTime", toggle = "TimeManager_ToggleLocalTime" },
}
function X.GetClock(key)
    local c = CLOCK[key]
    return c ~= nil and GetCVar(c.cvar) == "1"
end
function X.SetClock(key, value)
    local c = CLOCK[key]
    if not c then return end
    value = value and true or false
    if X.GetClock(key) ~= value then
        local toggle = rawget(_G, c.toggle)
        if type(toggle) == "function" then
            toggle()
            -- Compares with the CVar, not the copy.
            if X.GetClock(key) ~= value then SetCVar(c.cvar, value and "1" or "0") end
        else
            SetCVar(c.cvar, value and "1" or "0")
        end
    end
    local update = rawget(_G, "TimeManagerClockButton_Update")
    if type(update) == "function" then update() end
    local frame, refresh = rawget(_G, "TimeManagerFrame"), rawget(_G, "TimeManager_Update")
    if Skin.IsWidget(frame) and frame:IsShown() and type(refresh) == "function" then refresh() end
end

-- Starts: re-applies the icon size after Edit Mode.
function X.Start()
    local function again() C_Timer.After(0, function() ns.Debug.Guard("Minimap:IconScale", X.IconScale) end) end
    ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", X, again)
    ns.Events:Register("PLAYER_ENTERING_WORLD", X, again)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", again, X)
    end
end
