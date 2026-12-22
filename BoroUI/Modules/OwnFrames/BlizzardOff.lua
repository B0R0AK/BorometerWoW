local _, ns = ...

-- Takes the events from Blizzard's replaced unit frames (Frame:UnregisterAllEvents).
-- No hook, no field written on Blizzard's frames. Out of combat only; back after /reload.
-- Left alone: CompactRaidFrameManager, TargetFrame, FocusFrame.
local OF = ns.OwnFramesModule
local B = {}
OF.BlizzardOff = B

local function cfg() return ns.Config:Get("ownframes") end
local isWidget = ns.Skin.IsWidget

local quiet = setmetatable({}, { __mode = "k" })  -- frame -> true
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

-- A frame and everything under it.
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

-- Reads a field path on a Blizzard frame.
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

-- Everything BoroUI replaced, once. Out of combat.
local function sweep()
    if InCombatLockdown() then return end
    local frames = OF.Frames()
    if frames.player and isWidget(PlayerFrame) then
        local main = dig(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain")
        quietTree(dig(main, "HealthBarsContainer", "HealthBar"), 0)
        quietTree(dig(main, "ManaBarArea", "ManaBar"), 0)
    end
    if frames.pet then quietTree(_G.PetFrame, 0) end
    if (cfg().party or (OF.Raid and OF.Raid.TakesParty())) and next(frames) then quietTree(_G.PartyFrame, 0) end
    if cfg().boss and next(frames) then quietTree(_G.BossTargetFrameContainer, 0) end
    if raidOff(_G.CompactRaidFrameContainer) then quietTree(_G.CompactRaidFrameContainer, 0) end
    if raidOff(_G.CompactPartyFrame) then quietTree(_G.CompactPartyFrame, 0) end
end
B._sweep = sweep  -- tests

function B.Sweep() ns.Combat:Defer(sweep) end

-- Is this Blizzard member frame one BoroUI replaced?
function B.Replaced(frame)
    local name = type(frame.GetName) == "function" and frame:GetName()
    if type(name) ~= "string" then return false end
    if name:find("^CompactPartyFrame") then return raidOff(_G.CompactPartyFrame) end
    if name:find("^CompactRaid") then return raidOff(_G.CompactRaidFrameContainer) end
    return false
end

-- A member Blizzard gave a unit gets its events back: off again, in combat after the fight.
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

-- Edit Mode sets Blizzard's frames up again: once more when it closes.
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Exit", function()
        if OF:IsActive() then B.Sweep() end
    end, B)
end

ns.Perf:Site("Unitframes", "Blizzards Fenster stilllegen", function() return sweep end, function(fn) sweep = fn end)
