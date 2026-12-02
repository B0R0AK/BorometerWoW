local _, ns = ...

-- The minimap's dealings with Blizzard's own parts (ns.MinimapExtras, 02.12.2026): the size of the
-- map's icons, the mask of the hybrid map, the expansion and event buttons, clicks on the map,
-- Blizzard's coordinates and difficulty banner, the clock's settings. Checked against
-- Blizzard_Minimap, Blizzard_HybridMinimap and Blizzard_TimeManager of Retail 12.1.5 and Forever
-- 1.60.1; what a client lacks is left out without a word. Nothing is written into Blizzard's
-- tables; MinimapCluster's (Edit Mode) methods are not hooked here.
local X = {}
ns.MinimapExtras = X
local Skin = ns.Skin
local Theme = ns.Theme

local function cfg() return ns.Config:Get("minimap") end
local function mod() return ns:GetModule("Minimap") end

-- Icons on the map --------------------------------------------------------------------------
-- Minimap:SetIconScale (MinimapFrameAPIDocumentation, both clients) replaces the old trick of a
-- scaled map with a divided size. Edit Mode has the same setting ("Symbolgröße", 50 to 200 %,
-- EditModeMinimapSystemMixin:UpdateSystemSettingIconScale -> MinimapCluster:SetIconScale) and
-- writes it whenever it applies a layout. So: at 100 % BoroUI does not touch the value and Edit
-- Mode's rules; any other value is BoroUI's and is set again after Edit Mode wrote its own (login,
-- layout change, leaving Edit Mode). Back at 100 % BoroUI sets 1 once and then keeps out again.
local iconOurs = false
function X.IconScale()
    if type(Minimap.SetIconScale) ~= "function" then return end
    local k = math.max(0.5, math.min(2, cfg().iconScale or 1))
    if k == 1 and not iconOurs then return end
    iconOurs = k ~= 1
    Minimap:SetIconScale(k)
    X.iconScale = k
end

-- Hybrid map --------------------------------------------------------------------------------
-- Blizzard_HybridMinimap (load on demand, some indoor maps) draws its own canvas over the map and
-- cuts it with HybridMinimap.CircleMask: on BoroUI's square map a round map stood in the card. A
-- mask object of our own would have to go through MapCanvas:SetMaskTexture, which stores it in
-- Blizzard's table (self.maskTexture); so Blizzard's mask region keeps its place and gets the
-- texture of BoroUI's shape instead.
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local hybridOurs = false
function X.Hybrid()
    local h = rawget(_G, "HybridMinimap")
    local m = Skin.IsWidget(h) and h.CircleMask
    if not Skin.IsWidget(m) or type(m.SetTexture) ~= "function" then return end
    local o = cfg()
    if o.square then
        local shape = Theme.minimapShape[o.shape] or Theme.minimapShape.square
        m:SetTexture(shape.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        hybridOurs = true
    elseif hybridOurs then
        m:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        hybridOurs = false
    end
end

-- Expansion and event buttons ---------------------------------------------------------------
-- ExpansionLandingPageMinimapButton (both clients) and MinimapBackdrop.ExternalEventURLButton
-- (Forever) hang at fixed offsets of the round map (TOPLEFT -3/-150 and 9/-110): on wide shapes
-- that is the cropped stripe. They go into a corner of the card like the mail symbol, side by
-- side, and are put back when Blizzard anchors them again (overlay change, garrison type).
-- Shown or not: the switches "landing" and "event" (Minimap.lua, applyVisibility).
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
            f:SetPoint(c, M.border, c, sx * (inset + n * (size + 3)) / k, sy * inset / k)
            if f:IsShown() then n = n + 1 end
        end
    end
    placing = false
end

-- Clicks on the map -------------------------------------------------------------------------
-- Blizzard's OnMouseUp (MinimapMixin:OnClick) pings on every button. The script is replaced only
-- when BoroUI needs a button for itself: right click opens the addon tray (Tray.lua; a mere hook
-- still pinged, tested 30.11.2026), middle click does what the setting says. Every other click
-- goes to Blizzard's handler. Minimap is not protected.
local function middle()
    local what = cfg().middleClick or "ping"
    if what == "ping" then return false end
    if what == "tracking" then
        -- Blizzard opens it the same way (Forever: GamepadRadial.lua).
        local t = MinimapCluster and MinimapCluster.Tracking
        local b = Skin.IsWidget(t) and t.Button
        if Skin.IsWidget(b) and type(b.OpenMenu) == "function" then b:OpenMenu() end
    elseif what == "calendar" then
        local f = rawget(_G, "ToggleCalendar")
        if type(f) == "function" then f() end
    elseif what == "map" then
        local f = rawget(_G, "ToggleWorldMap")
        if type(f) == "function" then f() end
    end
    return true  -- "none" too: the click is taken, nothing pings
end
X.Middle = middle

local clicks = false
function X.HookClicks()
    if clicks or not Minimap then return end
    local Tray = ns.MinimapTray
    local tray = Tray and Tray.Ready and Tray:Ready()
    if not tray and (cfg().middleClick or "ping") == "ping" then return end
    clicks = true
    local blizzard = Minimap:GetScript("OnMouseUp")
    Minimap:SetScript("OnMouseUp", function(self, button, ...)
        if button == "RightButton" and Tray and Tray.Ready and Tray:Ready() then
            Tray:Toggle()
        elseif button == "MiddleButton" and middle() then
            return
        elseif blizzard then
            blizzard(self, button, ...)
        end
    end)
end

-- Coordinates -------------------------------------------------------------------------------
-- Blizzard has its own line under the map (MinimapCluster.MinimapContainer.PlayerCoords, CVar
-- minimapShowPlayerCoords, a plain checkbox of the interface settings). With BoroUI's coordinates
-- on, Blizzard's are switched off so only one line shows. Switching BoroUI's off changes nothing:
-- the player's own choice in Blizzard's settings is not undone without a reason.
function X.CoordsCVar()
    local o = cfg()
    local field = type(o.fieldPos) == "table" and o.fieldPos.coords
    if not (o.coords or (field and field ~= "off")) then return end
    if type(GetCVar) ~= "function" or type(SetCVar) ~= "function" then return end
    if GetCVar("minimapShowPlayerCoords") == "1" then
        ns.Combat:Defer(SetCVar, "minimapShowPlayerCoords", "0")
    end
end

-- Blizzard's header and difficulty banner (Retail; Forever has neither, CreateInstanceDifficultyFrame
-- is empty there). Without BoroUI's own frame the cluster shows: its header plate (BorderTop)
-- would stand beside BoroUI's band, and the banner would double BoroUI's difficulty field.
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

-- Clock -------------------------------------------------------------------------------------
-- The time manager keeps its own copy of both settings (a local table, read from the CVars when
-- its frame loads); its check boxes and alarm follow that copy. A bare SetCVar changed the clock
-- (GameTime_GetTime reads the CVars) but left the boxes wrong until /reload. Its own toggles
-- (TimeManager_ToggleTimeFormat, TimeManager_ToggleLocalTime: plain global functions, what the
-- check boxes call) set CVar and copy together; they exist once Blizzard_TimeManager is loaded.
-- Before that the CVar is enough, the frame reads it when it loads. The time manager is not
-- protected, so the tainted copy harms nothing.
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
            -- A copy that did not match the CVar (set by another addon) toggled the wrong way.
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

-- After Edit Mode wrote its icon size (see IconScale).
function X.Start()
    local function again() C_Timer.After(0, function() ns.Debug.Guard("Minimap:IconScale", X.IconScale) end) end
    ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", X, again)
    ns.Events:Register("PLAYER_ENTERING_WORLD", X, again)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", again, X)
    end
end
