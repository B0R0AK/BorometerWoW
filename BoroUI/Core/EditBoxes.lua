local _, ns = ...

-- Blizzard's Edit Mode boxes of the parts BoroUI took over (wish 01.12.2026: "alle blauen Kästen
-- ausblenden, die BoroUI übernimmt"). Those parts are hidden or moved by BoroUI; their boxes
-- stood empty or in odd places and moving them did nothing. A box goes invisible and without mouse
-- while its condition holds (checked whenever Edit Mode shows it again, so switching a module off
-- brings it back after a reload). Action bars and the stance bar (ActionBars.lua) and held frames
-- (Core/Holder.lua) quiet their boxes themselves.
local Cfg = ns.Config

local function modOn(name) return Cfg:IsModuleEnabled(name) end
local function sect(name, key)
    local ok, o = pcall(Cfg.Get, Cfg, name)
    return ok and type(o) == "table" and o[key]
end

-- frame name -> condition (BoroUI owns that part now)
local BOXES = {
    -- Unit frames replaced by BoroUI's own.
    PlayerFrame = function() return modOn("OwnFrames") and sect("ownframes", "enabled") end,
    TargetFrame = function() return modOn("OwnFrames") and sect("ownframes", "enabled") end,
    FocusFrame = function() return modOn("OwnFrames") and sect("ownframes", "enabled") end,
    PartyFrame = function() return modOn("OwnFrames") and sect("ownframes", "enabled") and sect("ownframes", "party") end,
    BossTargetFrameContainer = function() return modOn("OwnFrames") and sect("ownframes", "enabled") and sect("ownframes", "boss") end,
    PlayerCastingBarFrame = function()
        local cast = sect("ownframes", "cast")
        return modOn("OwnFrames") and modOn("CastBar") and type(cast) == "table" and cast.player and cast.hideBlizzardPlayer
    end,
    -- Buffs and debuffs in BoroUI's own windows.
    BuffFrame = function() return modOn("PlayerAuras") and sect("playerauras", "enabled") end,
    DebuffFrame = function() return modOn("PlayerAuras") and sect("playerauras", "enabled") end,
    -- Experience: BoroUI's bar instead of Blizzard's.
    MainStatusTrackingBarContainer = function() return modOn("XPBar") and sect("xpbar", "hideBlizzard") end,
    SecondaryStatusTrackingBarContainer = function() return modOn("XPBar") and sect("xpbar", "hideBlizzard") end,
    -- Quest tracker: BoroUI's own, with Blizzard's hidden.
    ObjectiveTrackerFrame = function() return modOn("QuestTracker") and sect("questtracker", "enabled") and sect("questtracker", "hideBlizzard") end,
    -- Minimap in BoroUI's own frame.
    MinimapCluster = function() return ns.MinimapTakeover and ns.MinimapTakeover:Active() end,
}

local hooked = {}
local function quietOne(name, cond)
    local f = rawget(_G, name)
    local sel = ns.Skin.IsWidget(f) and f.Selection
    if not ns.Skin.IsWidget(sel) then return end
    local function quiet(self)
        local ok, on = pcall(cond)
        if not (ok and on) then return end
        self:SetAlpha(0)
        if self.EnableMouse and not InCombatLockdown() then self:EnableMouse(false) end
    end
    if not hooked[sel] then
        hooked[sel] = true
        for _, method in ipairs({ "Show", "ShowHighlighted", "ShowSelected" }) do
            if type(sel[method]) == "function" then hooksecurefunc(sel, method, quiet) end
        end
    end
    quiet(sel)
end

local function quietAll()
    for name, cond in pairs(BOXES) do ns.Debug.Guard("EditBoxes", quietOne, name, cond) end
end
ns.QuietEditBoxes = quietAll

local owner = {}
ns.Events:Register("PLAYER_ENTERING_WORLD", owner, function()
    quietAll()
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" and not owner.registered then
        owner.registered = true
        EventRegistry:RegisterCallback("EditMode.Enter", quietAll, owner)
    end
end)
-- Frames of load-on-demand addons (buffs, cast bar) come later.
ns.Events:Register("ADDON_LOADED", owner, function() quietAll() end)
