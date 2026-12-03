local _, ns = ...

-- Blizzard's replaced unit frames, put to rest (performance work 02.12.2026). OwnFrames.lua and
-- Raid.lua hide Blizzard's frames under a hidden parent; hidden frames still get their events and
-- run their handlers (each party member frame listens to UNIT_FLAGS, UNIT_FACTION, UNIT_CONNECTION
-- and UNIT_PHASE for every unit; every compact raid frame to 25 unit events). Here their events
-- are taken away with Frame:UnregisterAllEvents, a plain widget call: no Blizzard function is
-- replaced or hooked, no field of Blizzard's frames is written. Out of combat only, and only
-- while BoroUI's own frame of that kind is on. Nothing is registered again: switching BoroUI's
-- frames off takes effect after /reload, when Blizzard's frames set themselves up as always.
-- What (read in Blizzard's code, wow-ui-source and the Forever client; docs/RECHERCHE.md):
--   player   the health and mana bar of PlayerFrame (UnitFrame.lua: their own unit events). Not
--            the class resources and totems: they live on under BoroUI's frame (ClassPower.lua).
--   pet      PetFrame, while BoroUI shows its own pet frame.
--   party    PartyFrame with its member frames, their bars and pet frames (PartyMemberFrame.lua).
--   boss     BossTargetFrameContainer with Boss1-5TargetFrame.
--   raid     CompactRaidFrameContainer with its groups and members, and CompactPartyFrame when
--            BoroUI's raid frames stand in for the party. Blizzard registers a member's events
--            again in CompactUnitFrame_SetUnit; DispelGlow.lua's existing post-hook on that
--            function hands such a member here (Quiet).
-- Left alone on purpose: CompactRaidFrameManager (the raid control uses it), TargetFrame and
-- FocusFrame with everything in them (their aura containers are adopted and filled by Blizzard's
-- code; which of their children that needs is not proven, see docs/RECHERCHE.md).
local OF = ns.OwnFramesModule
local B = {}
OF.BlizzardOff = B

local function cfg() return ns.Config:Get("ownframes") end
local isWidget = ns.Skin.IsWidget

local quiet = setmetatable({}, { __mode = "k" })  -- frame -> true: events taken away
B._quiet = quiet  -- tests

-- Never touched, wherever they hang.
local function keep(f)
    return f == _G.CompactRaidFrameManager or f == _G.TargetFrame or f == _G.FocusFrame
        or f == _G.PlayerBottomManagedFrameContainer
end

local function quietOne(f)
    if not isWidget(f) or keep(f) then return false end
    if type(f.IsForbidden) == "function" and f:IsForbidden() then return false end
    if type(f.UnregisterAllEvents) ~= "function" then return false end
    -- A frame that forbids it keeps its events; its children are still tried.
    if ns.QuietEvents(f) then quiet[f] = true end
    return true
end

-- A frame and everything under it. The children are asked for once per frame (performance review
-- 03.12.2026: select(i, f:GetChildren()) in the loop asked n times for all n).
local quietTree
local function quietEach(depth, ...)
    for i = 1, select("#", ...) do
        local child = (select(i, ...))
        if child then quietTree(child, depth) end
    end
end
function quietTree(f, depth)
    if not quietOne(f) then return end
    if depth >= 8 or type(f.GetChildren) ~= "function" then return end
    quietEach(depth + 1, f:GetChildren())
end

-- A field path on a Blizzard frame, read only (PlayerFrame.PlayerFrameContent....HealthBar).
local function dig(t, ...)
    for i = 1, select("#", ...) do
        if type(t) ~= "table" then return nil end
        t = t[(select(i, ...))]
    end
    return t
end

local function raidOff(f)
    local R = OF.Raid
    return R and R._hidden[f] == true
end

-- Everything BoroUI replaced, once. Out of combat (the callers defer).
local function sweep()
    if InCombatLockdown() then return end
    local frames = OF.Frames()
    if frames.player and isWidget(PlayerFrame) then
        local main = dig(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain")
        quietTree(dig(main, "HealthBarsContainer", "HealthBar"), 0)
        quietTree(dig(main, "ManaBarArea", "ManaBar"), 0)
    end
    if frames.pet then quietTree(_G.PetFrame, 0) end
    if cfg().party and next(frames) then quietTree(_G.PartyFrame, 0) end
    if cfg().boss and next(frames) then quietTree(_G.BossTargetFrameContainer, 0) end
    if raidOff(_G.CompactRaidFrameContainer) then quietTree(_G.CompactRaidFrameContainer, 0) end
    if raidOff(_G.CompactPartyFrame) then quietTree(_G.CompactPartyFrame, 0) end
end
B._sweep = sweep  -- tests

function B.Sweep() ns.Combat:Defer(sweep) end

-- Is this member frame of Blizzard's (by its name) one BoroUI replaced?
function B.Replaced(frame)
    local name = type(frame.GetName) == "function" and frame:GetName()
    if type(name) ~= "string" then return false end
    if name:find("^CompactPartyFrame") then return raidOff(_G.CompactPartyFrame) end
    if name:find("^CompactRaid") then return raidOff(_G.CompactRaidFrameContainer) end
    return false
end

-- A member Blizzard just gave a unit (and with it its events again): off again, with the group
-- frame it sits in (a CompactRaidGroup hands out units on every roster change). In combat after
-- the fight, all waiting ones in one go.
local waiting, queued = setmetatable({}, { __mode = "k" }), false
local function quietMember(frame)
    quietOne(frame)
    local parent = type(frame.GetParent) == "function" and frame:GetParent()
    if isWidget(parent) and parent ~= _G.CompactRaidFrameContainer and parent ~= _G.CompactPartyFrame
        and parent ~= UIParent and B.Replaced(parent) then
        quietOne(parent)
    end
end
local function flush()
    queued = false
    for frame in pairs(waiting) do
        waiting[frame] = nil
        quietMember(frame)
    end
end
function B.Quiet(frame)
    if not InCombatLockdown() then
        quietMember(frame)
        return
    end
    waiting[frame] = true
    if not queued then
        queued = true
        ns.Combat:Defer(flush)
    end
end

-- Edit Mode shows and sets up Blizzard's frames for its own boxes: once more when it closes.
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Exit", function()
        if OF:IsActive() then B.Sweep() end
    end, B)
end

ns.Perf:Site("Unitframes", "Blizzards Fenster stilllegen", function() return sweep end, function(fn) sweep = fn end)
