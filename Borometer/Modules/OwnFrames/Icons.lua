local _, ns = ...

-- Symbols on the unit frames, designer step 2 (docs/vorhaben/2026-12-01-einheitenfenster-designer.md):
-- role, group leader, raid target, ready check, combat and resting. Each is an element of the
-- designer (place, size, on/off); without an entry it sits at its default place and shows by the
-- frame kind (role in the party, leader on player and party ...). The game states come from
-- plain APIs; a value that is secret (none of these are known to be) hides the symbol.
-- Updates on the game's events, no poll.
local OF = ns.OwnFramesModule
local plain = function(v) return v ~= nil and not ns.IsSecret(v) end

local ICONS = {
    { key = "role", label = "Rolle", size = 12, x = 2, y = -2,
        default = function(k) return k:find("^party") ~= nil end },
    { key = "leader", label = "Gruppenleiter", size = 12, x = 14, y = 7,
        default = function(k) return k == "player" or k:find("^party") ~= nil end },
    { key = "raidtarget", label = "Markierung", size = 16, center = true, y = 9,
        default = function() return true end },
    { key = "ready", label = "Bereitschaft", size = 18, middle = true,
        default = function(k) return k == "player" or k:find("^party") ~= nil end },
    { key = "combat", label = "Im Kampf", size = 14, right = true, y = -2,
        default = function() return false end },
    { key = "resting", label = "Ausruhen", size = 14, right = true, y = -2,
        default = function() return false end },
}
OF.ICONS = ICONS

local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }

-- Creates the symbol textures of a frame (called from OwnFrames' build).
function OF.BuildIcons(f, parent)
    f.icons = {}
    for _, ic in ipairs(ICONS) do
        local t = parent:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetSize(ic.size, ic.size)
        t:Hide()
        f.icons[ic.key] = t
    end
end

-- Default place of a symbol inside a frame of width w and height h (top left based).
function OF.IconDefault(ic, w, h)
    local x = ic.x or 0
    if ic.center then x = math.floor((w - ic.size) / 2) end
    if ic.middle then x = math.floor((w - ic.size) / 2) end
    if ic.right then x = w - ic.size - 2 end
    local y = ic.y or 0
    if ic.middle then y = -math.floor((h - ic.size) / 2) end
    return x, y
end

-- Place and size from the designer entry or the default (out of combat, from layout).
function OF.LayoutIcons(f, o)
    if not f.icons then return end
    local w, h = f:GetWidth() or o.width, f:GetHeight() or o.health
    local els = type(o.elements) == "table" and o.elements or {}
    for _, ic in ipairs(ICONS) do
        local t = f.icons[ic.key]
        local e = els[ic.key]
        local x, y = OF.IconDefault(ic, w, h)
        if type(e) == "table" and e.x then x, y = e.x, e.y end
        local size = type(e) == "table" and e.size or ic.size
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
        t:SetSize(size, size)
    end
end

-- Is a symbol switched on for this frame (designer entry, else the default by frame kind)?
local function wanted(f, ic)
    local o = OF.FrameConfig(f.key)
    local e = type(o.elements) == "table" and o.elements[ic.key]
    if type(e) == "table" and e.show ~= nil then return e.show end
    return ic.default(f.key)
end
OF.IconWanted = wanted

local function setRole(t, u)
    local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(u)
    if plain(role) and ROLE_ATLAS[role] then
        t:SetAtlas(ROLE_ATLAS[role])
        return true
    end
end

local function setLeader(t, u)
    local lead = UnitIsGroupLeader and UnitIsGroupLeader(u)
    if plain(lead) and lead then
        t:SetAtlas("UI-HUD-UnitFrame-Player-Group-LeaderIcon")
        return true
    end
end

local function setRaidTarget(t, u)
    local i = GetRaidTargetIndex and GetRaidTargetIndex(u)
    if plain(i) and i and SetRaidTargetIconTexture then
        t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
        SetRaidTargetIconTexture(t, i)
        return true
    end
end

local READY = { ready = "READY_CHECK_READY_TEXTURE", notready = "READY_CHECK_NOT_READY_TEXTURE",
    waiting = "READY_CHECK_WAITING_TEXTURE" }
local function setReady(t, u)
    local status = GetReadyCheckStatus and GetReadyCheckStatus(u)
    local path = plain(status) and READY[status] and _G[READY[status]]
    if path then
        t:SetTexture(path)
        return true
    end
end

local function setCombat(t, u)
    local c = UnitAffectingCombat and UnitAffectingCombat(u)
    if plain(c) and c then
        t:SetAtlas("UI-HUD-UnitFrame-Player-CombatIcon")
        return true
    end
end

local function setResting(t, u)
    if u ~= "player" or not IsResting then return end
    local r = IsResting()
    if plain(r) and r then
        t:SetAtlas("UI-HUD-UnitFrame-Player-Rest-Flipbook")
        t:SetTexCoord(0, 0.1666, 0, 0.1666)
        return true
    end
end

local SETTERS = { role = setRole, leader = setLeader, raidtarget = setRaidTarget, ready = setReady,
    combat = setCombat, resting = setResting }

-- Shows the symbols that are wanted and apply (called from updateAll and on the events below).
function OF.UpdateIcons(f)
    if not f.icons then return end
    local u = f.unit
    local exists = UnitExists(u)
    for _, ic in ipairs(ICONS) do
        local t = f.icons[ic.key]
        local on = false
        if exists and wanted(f, ic) then
            local ok, res = pcall(SETTERS[ic.key], t, u)
            on = ok and res and true or false
        end
        -- Designer preview: wanted symbols show as samples.
        if not on and OF.IsPreview and OF.IsPreview() and wanted(f, ic) then
            on = true
            if ic.key == "role" then t:SetAtlas(ROLE_ATLAS.HEALER)
            elseif ic.key == "raidtarget" then
                t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
                if SetRaidTargetIconTexture then SetRaidTargetIconTexture(t, 8) end
            elseif ic.key == "ready" then t:SetTexture(READY_CHECK_READY_TEXTURE)
            elseif ic.key == "leader" then t:SetAtlas("UI-HUD-UnitFrame-Player-Group-LeaderIcon")
            elseif ic.key == "combat" then t:SetAtlas("UI-HUD-UnitFrame-Player-CombatIcon")
            else t:SetAtlas("UI-HUD-UnitFrame-Player-Rest-Flipbook") t:SetTexCoord(0, 0.1666, 0, 0.1666) end
        end
        t:SetShown(on)
    end
end

-- Events: one pass over the frames, gathered into the next frame (ready checks and roster
-- changes come in bursts).
local pending = false
local function pass()
    pending = false
    for _, u in ipairs(OF.UNITS) do
        local f = OF.GetFrame(u.key)
        if f and f:IsShown() then OF.UpdateIcons(f) end
    end
end
local function queue()
    if pending then return end
    pending = true
    C_Timer.After(0, pass)
end
OF.QueueIcons = queue

local owner = {}
for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PARTY_LEADER_CHANGED", "RAID_TARGET_UPDATE",
    "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_UPDATE_RESTING", "PLAYER_ENTERING_WORLD" }) do
    ns.Events:Register(e, owner, queue)
end
-- The ready check marks stay a few seconds after it ends, like Blizzard's.
ns.Events:Register("READY_CHECK_FINISHED", owner, function() C_Timer.After(6, queue) end)
