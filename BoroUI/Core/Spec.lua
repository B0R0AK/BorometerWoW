local _, ns = ...

-- Which talent tree is the player's specialization (Forever has no chosen spec)?
-- The tree with the most points. A tie, or no points at all, means "none": show the class instead.
-- Only the player's own talents are read; other players would need an inspect request.
local Spec = {}
ns.Spec = Spec

local function plain(v, kind) return ns.IsPlain(v) and type(v) == kind end

-- Talent trees per class in the order of the talent window, with the role each one plays.
local ROLES = {
    WARRIOR = { "dps", "dps", "tank" }, PALADIN = { "healer", "tank", "dps" }, HUNTER = { "dps", "dps", "dps" },
    ROGUE = { "dps", "dps", "dps" }, PRIEST = { "healer", "healer", "dps" }, SHAMAN = { "dps", "dps", "healer" },
    MAGE = { "dps", "dps", "dps" }, WARLOCK = { "dps", "dps", "dps" }, DRUID = { "dps", "dps", "healer" },
}

-- Asks the game for the points in each tree: { { name, icon, points } }, empty when it cannot tell.
local function read()
    local S, T = C_SpecializationInfo, C_Traits
    if not (S and T and S.GetActiveSpecGroup and S.GetCombatConfigIDForSpecGroup and T.GetConfigInfo
        and T.GetGroupDisplayInfoByTreeID and T.GetGroupCurrencyInfo) then return {} end
    -- A "config" is one set of chosen talents; dual spec has two of them.
    local configID = S.GetCombatConfigIDForSpecGroup(S.GetActiveSpecGroup())
    if not plain(configID, "number") then return {} end
    local config = T.GetConfigInfo(configID)
    local treeID = type(config) == "table" and type(config.treeIDs) == "table" and config.treeIDs[1]
    if not plain(treeID, "number") then return {} end
    local shown = T.GetGroupDisplayInfoByTreeID(treeID)
    if type(shown) ~= "table" then return {} end
    local ids = {}
    for i, d in ipairs(shown) do ids[i] = d.groupID end
    local spent = {}
    for _, g in ipairs(T.GetGroupCurrencyInfo(configID, ids) or {}) do
        local c = type(g.currencyInfos) == "table" and g.currencyInfos[1]
        if c and plain(c.spent, "number") then spent[g.traitNodeGroupID] = c.spent end
    end
    local trees = {}
    for i, d in ipairs(shown) do
        trees[i] = { index = i, name = d.displayName, icon = d.icon, points = spent[d.groupID] or 0 }
    end
    return trees
end

local trees  -- nil: not read since the last talent change

function Spec.Trees()
    if not trees then
        local ok, list = pcall(read)  -- a refused call must not break the caller
        trees = ok and list or {}
    end
    return trees
end

-- Does this client have talent trees we can count? False on Retail, which has a chosen spec.
function Spec.Known() return #Spec.Trees() > 1 end

-- The tree with the most points, or nil when two share the lead (or nothing is spent).
function Spec.Get()
    local best, tie
    for _, t in ipairs(Spec.Trees()) do
        if not best or t.points > best.points then best, tie = t, false
        elseif t.points == best.points then tie = true end
    end
    if best and not tie and best.points > 0 then return best end
    return nil
end

function Spec.Icon()
    local t = Spec.Get()
    return t and t.icon or nil
end

-- "tank", "healer" or "dps" for the leading tree; nil without one.
function Spec.Role()
    local t = Spec.Get()
    local _, class = UnitClass("player")
    local roles = t and plain(class, "string") and ROLES[class]
    return roles and roles[t.index] or nil
end

-- "12/31/8", for tooltips.
function Spec.Points()
    local out = {}
    for i, t in ipairs(Spec.Trees()) do out[i] = t.points end
    return table.concat(out, "/")
end

-- Talents changed: read again on the next question.
local function forget() trees = nil end
Spec.Forget = forget
for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_TALENT_UPDATE",
    "PLAYER_ENTERING_WORLD" }) do
    ns.Events:Register(event, Spec, forget)
end

-- The number of the active specialization: the talent set on Forever (dual spec: 1 or 2),
-- the chosen specialization on Retail. nil while the game cannot tell.
function Spec.Slot()
    local S = C_SpecializationInfo
    if not S then return nil end
    local get = Spec.Known() and S.GetActiveSpecGroup or S.GetSpecialization
    local ok, n = pcall(get or error)
    return ok and plain(n, "number") and n > 0 and n or nil
end

-- How many specializations a profile can be set for.
function Spec.Slots()
    if Spec.Known() then return 2 end
    local S = C_SpecializationInfo
    local get = (S and S.GetNumSpecializations) or rawget(_G, "GetNumSpecializations")
    local ok, n = pcall(get or error)
    return ok and plain(n, "number") and n > 0 and math.min(n, 4) or 2
end
