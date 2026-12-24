local _, ns = ...

-- One visit of the edit mode: the places at its start, how many changed, save or discard.
-- A change is in the saved settings at once; "discard" puts the places of the start back.
local S = {}
ns.MoverSession = S
local Mover = ns.Mover
local copy = ns.Copy

local snapshot  -- the places when the visit began
local active    -- a visit is running
local after     -- runs once the visit ended through Save or Discard

local function movers() return ns.Config:Get("movers") end

function Mover:TakeSnapshot() snapshot = copy(movers()) end
function Mover.Snapshot() return snapshot end

function Mover:RevertToSnapshot()
    if not snapshot then return end
    local now = movers()
    wipe(now)
    for id, pos in pairs(copy(snapshot)) do now[id] = pos end
    self:Reapply()
end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for i = 1, 5 do
        local x, y = a[i], b[i]
        if type(x) == "number" and type(y) == "number" then
            if math.abs(x - y) > 0.01 then return false end
        elseif x ~= y then
            return false
        end
    end
    return true
end

-- How many elements stand elsewhere than at the start of the visit.
function S.Count()
    if not snapshot then return 0 end
    local now, n = movers(), 0
    for id, pos in pairs(now) do
        if not same(pos, snapshot[id]) then n = n + 1 end
    end
    for id in pairs(snapshot) do
        if now[id] == nil then n = n + 1 end
    end
    return n
end

local function finish(discard)
    if not Mover:IsUnlocked() then return end
    local fn = after
    if discard then Mover:RevertToSnapshot() end
    Mover:SetUnlocked(false)
    if fn then fn() end
end
-- Leave and keep the changes; Discard leaves with the places of the start.
function S.Save() finish(false) end
function S.Discard() finish(true) end

-- Leave the edit mode. With changed places S.ask (Modules/Options/EditBar.lua) asks first:
-- save, discard or go on. fn runs after leaving.
function S.Leave(fn)
    if not Mover:IsUnlocked() then return end
    after = fn
    if not Mover.picking and S.ask and S.Count() > 0 then
        S.ask()
    else
        finish(false)
    end
end

-- "Go on editing": nothing is left to do after leaving.
function S.Stay() after = nil end

-- The visit begins when the handles open (not while only choosing an element, Hub:Pick) and
-- ends when they close, whoever closes them.
hooksecurefunc(Mover, "SetUnlocked", function(_, state)
    if state and Mover:IsUnlocked() and not Mover.picking then
        if not active then Mover:TakeSnapshot() end
        active = true
    elseif not state then
        active, snapshot, after = nil, nil, nil
    end
end)
