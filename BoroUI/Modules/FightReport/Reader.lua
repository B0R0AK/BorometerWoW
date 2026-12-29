local _, ns = ...
local L = ns.L

-- Reads the fight that just ended from Blizzard's damage meter into a table of BoroUI's own.
-- Every value is tested first: a secret value (hidden from addons) may not be compared or added.
-- Names of other players are never read.
local M = ns.FightReport
local R = {}
M.Reader = R

local SPELLS = 10  -- spells kept per fight

-- t[k] when it is readable and of this kind, else nil.
local function plain(t, k, kind)
    local v = t[k]
    if ns.IsPlain(v) and type(v) == kind then return v end
end

local function ask(fn, kind, ...)
    local ok, t = pcall(C_DamageMeter[fn], Enum.DamageMeterSessionType.Current, Enum.DamageMeterType[kind], ...)
    if ok and ns.IsPlain(t) and type(t) == "table" then return t end
end

-- The players of one list ("DamageDone", ...); nil while it is secret.
local function sources(kind)
    local s = ask("GetCombatSessionFromType", kind)
    return s and plain(s, "combatSources", "table"), s
end

local function mine(list)
    for _, src in ipairs(list) do
        if plain(src, "isLocalPlayer", "boolean") then return src end
    end
end

-- How many players a list has, the place of `amount` among them and their sum. Nil when one of the
-- answers is secret. Enemy players and creatures (without a class) do not count.
local function group(list, amount)
    local players, rank, sum = 0, 1, 0
    for _, src in ipairs(list) do
        local side, class = plain(src, "sourceDisplayType", "number"), plain(src, "classFilename", "string")
        local n = plain(src, "totalAmount", "number")
        if not (side and class and n) then return nil end
        if side ~= Enum.DamageMeterSourceDisplayType.Enemy and class ~= "" then
            players, sum = players + 1, sum + n
            if n > amount then rank = rank + 1 end
        end
    end
    return players, rank, sum
end

-- The player's own spells of a list, strongest first: { { spell id, amount }, ... }; nil while secret.
local function spells(kind)
    local guid = UnitGUID("player")
    local s = ns.IsPlain(guid) and ask("GetCombatSessionSourceFromType", kind, guid)
    local list = s and plain(s, "combatSpells", "table")
    if not list then return nil end
    local out, at = {}, {}
    for _, spell in ipairs(list) do
        local id, n = plain(spell, "spellID", "number"), plain(spell, "totalAmount", "number")
        if not (id and n) then return nil end
        -- A pet's spell can stand there twice, once per pet.
        if at[id] then
            at[id][2] = at[id][2] + n
        elseif n > 0 then
            at[id] = { id, n }
            out[#out + 1] = at[id]
        end
    end
    table.sort(out, function(a, b) return a[2] > b[2] end)
    for i = #out, SPELLS + 1, -1 do out[i] = nil end
    return out
end

-- The creature that took the most damage: id and name (nil when unknown). False while secret.
local function enemy()
    local list = sources("EnemyDamageTaken")
    if not list then return false end
    local id, name, most = nil, nil, 0
    for _, src in ipairs(list) do
        local creature, n = plain(src, "sourceCreatureID", "number"), plain(src, "totalAmount", "number")
        if creature and n and n > most then id, name, most = creature, plain(src, "name", "string"), n end
    end
    return id, name
end

-- Blizzard's own name of the newest fight.
local function sessionName()
    local ok, list = pcall(C_DamageMeter.GetAvailableCombatSessions)
    local s = ok and ns.IsPlain(list) and type(list) == "table" and list[#list]
    local name = s and plain(s, "name", "string")
    return name ~= "" and name or nil
end

-- Healers are measured by their healing. Forever: the role of the talent tree with the most points.
function R.IsHealer()
    local role
    if ns.Spec.Known() then
        role = ns.Spec.Role()
    elseif type(GetSpecialization) == "function" and type(GetSpecializationRole) == "function" then
        local spec = GetSpecialization()
        role = ns.IsPlain(spec) and GetSpecializationRole(spec)
    end
    return ns.IsPlain(role) and (role == "healer" or role == "HEALER") or false
end

-- boss: { id, name } of a boss fight. Returns { name, heal, key, fight }; nil: still secret, ask again
-- later; false: nothing to report. asDamage: a healer who healed nothing.
function R.Read(boss, asDamage)
    if InCombatLockdown() then return nil end
    if not C_DamageMeter.IsDamageMeterAvailable() then return false end
    local heal = not asDamage and R.IsHealer()
    local fight, players = { at = time() }, 0
    for field, kind in pairs({ done = "DamageDone", heal = "HealingDone", taken = "DamageTaken", kicks = "Interrupts" }) do
        local list, session = sources(kind)
        if not list then return nil end
        local own = mine(list)
        local amount = own and plain(own, "totalAmount", "number") or not own and 0
        if not amount then return nil end
        fight[field] = amount
        local n, rank, sum = group(list, amount)
        if kind == (heal and "HealingDone" or "DamageDone") then
            if amount <= 0 then
                if heal then return R.Read(boss, true) end
                return false
            end
            fight.ps = plain(own, "amountPerSecond", "number")
            fight.len = plain(session, "durationSeconds", "number")
            if not (fight.ps and fight.len) then return nil end
            if fight.ps <= 0 or fight.len <= 0 then return false end
            if n then fight.rank, fight.share = rank, amount / sum end
        end
        -- A healer without damage is missing in one list: the longest one counts.
        if field ~= "kicks" then players = math.max(players, n or 0) end
    end
    if players > 0 then fight.players = players end
    if players < 2 then fight.rank, fight.share = nil, nil end

    -- One entry per death.
    local deaths = sources("Deaths")
    if not deaths then return nil end
    fight.deaths = 0
    for _, src in ipairs(deaths) do
        if plain(src, "isLocalPlayer", "boolean") then fight.deaths = fight.deaths + 1 end
    end
    fight.spells = spells(heal and "HealingDone" or "DamageDone")
    if not fight.spells then return nil end
    local avoid = spells("AvoidableDamageTaken")
    fight.avoid = avoid and avoid[1]

    local key, name
    if boss then
        key, name = "e" .. boss.id, boss.name
    else
        local id, creature = enemy()
        if id == false then return nil end
        if id then key, name = "c" .. id, creature end
    end
    -- Healing and damage are never compared with each other.
    if key and heal then key = key .. "h" end
    return { key = key, name = name or sessionName() or L("Unbenannter Kampf"), known = name ~= nil, heal = heal, fight = fight }
end
