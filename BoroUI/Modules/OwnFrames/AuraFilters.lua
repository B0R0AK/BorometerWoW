local _, ns = ...

-- Which auras a block shows: filter strings and marks for Blizzard's AuraContainer.
-- Reads no aura data (in combat it is a "secret value": addon code may not look at it).
local OF = ns.OwnFramesModule

local ALL_TYPES = { Magic = true, Curse = true, Poison = true, Disease = true, Bleed = true }
local value = OF.AuraValue

-- Filter words the game itself checks (AuraUtil.AuraFilters), joined to the base word.
local WORDS = {
    debuffs = { mine = "RAID", groupdispel = "RAID_PLAYER_DISPELLABLE", cc = "CROWD_CONTROL" },
    buffs = { hots = "PLAYER|RAID_IN_COMBAT", defensive = "BIG_DEFENSIVE", external = "EXTERNAL_DEFENSIVE",
        important = "IMPORTANT", canapply = "RAID" },
}
-- name: one filter of the entry; without it the entry's main filter.
local function filterString(key, e, name)
    local base = key == "buffs" and "HELPFUL" or "HARMFUL"
    local word = WORDS[key][name or value(e, key, "filter")]
    if not word then return base end
    local s = base .. "|" .. word
    -- A client that does not know a word shows all rather than nothing.
    if AuraUtil and AuraUtil.IsValidFilterString and not AuraUtil.IsValidFilterString(s) then return base end
    return s
end
OF.AuraFilterString = filterString  -- tests
-- Does this client know the filter's word? (Without the check: yes, like above.)
function OF.AuraFilterKnown(key, name)
    return WORDS[key][name] == nil or filterString(key, nil, name):find("|", 1, true) ~= nil
end

-- Spell lists of an entry (only / without) as ID sets.
local function spellSet(list)
    if type(list) ~= "table" or #list == 0 then return nil end
    local set = {}
    for _, it in ipairs(list) do
        if type(it) == "table" and type(it.spell) == "number" then
            for sid in pairs(OF.SpellSet(it)) do set[sid] = true end
        end
    end
    return next(set) and set or nil
end
OF.AuraSpellSet = spellSet  -- the nameplates' aura groups use the same lists

-- Is the unit friendly now? A secret or missing answer falls back to the frame's usual side.
local function friendlyNow(frameKey, unit)
    if unit and UnitIsFriend and UnitExists and UnitExists(unit) then
        local fr = UnitIsFriend("player", unit)
        if ns.IsPlain(fr) then return fr and true or false end
    end
    return (OF.FRIENDLY_FRAMES and frameKey and OF.FRIENDLY_FRAMES[frameKey]) and true or false
end

local function candidates(key, e, frameKey, unit, name)
    local m = name or value(e, key, "filter")
    local c
    if key == "debuffs" then
        if m == "dispellable" then c = { includeDispelTypes = ALL_TYPES }
        elseif m == "own" then c = { isFromPlayerOrPlayerPet = true }
        elseif m == "boss" then c = { isBossAura = true } end
    else
        if m == "own" then c = { isFromPlayerOrPlayerPet = true, maxDuration = 86400 }
        elseif m == "timed" then c = { maxDuration = 86400 }
        elseif m == "stealable" then c = { isStealable = true } end
        -- Longest duration shown, 0 = off.
        local md = type(e) == "table" and tonumber(e.maxDur) or 0
        if md and md > 0 then
            c = c or {}
            c.maxDuration = md
        end
    end
    local only = spellSet(type(e) == "table" and e.only)
    local without = spellSet(type(e) == "table" and e.without)
    -- Blizzard matches spell IDs only for buffs on friendly and debuffs on hostile units.
    local friendly = friendlyNow(frameKey, unit)
    if only and ((key == "buffs" and friendly) or (key == "debuffs" and not friendly)) then
        c = c or {}
        c.includeSpellIDs = only
    end
    if without then
        c = c or {}
        c.excludeSpellIDs = without
    end
    return c
end
OF.AuraCandidates = candidates  -- tests
OF.AuraFriendlyNow = friendlyNow

-- The opposite of a filter as marks for Blizzard's container, where it has them.
local NOT = {
    debuffs = { dispellable = { excludeDispelTypes = ALL_TYPES }, own = { isFromPlayerOrPlayerPet = false },
        boss = { isBossAura = false } },
    buffs = { own = { isFromPlayerOrPlayerPet = false }, stealable = { isStealable = false } },
}
-- The opposite of a filter word: the game's own prefix ("!") before it. nil on a client without
-- the prefix and for a filter of two words (the game has no "not both").
local function notWord(key, name)
    local word, U = WORDS[key][name], AuraUtil
    local bang = U and U.AuraFilterNegationPrefix
    if not word or not bang or not U.IsValidFilterString or word:find("|", 1, true) then return nil end
    local s = bang .. word
    return U.IsValidFilterString(s) and s or nil
end
-- Can the block leave this filter's auras out?
function OF.AuraCanHide(key, name)
    return (NOT[key][name] ~= nil or notWord(key, name) ~= nil) and true or false
end
-- Adds the opposite of a filter to marks and words; false when the game cannot say it.
local function leaveOut(key, name, marks, words)
    if NOT[key][name] then
        for k, v in pairs(NOT[key][name]) do marks[k] = v end
        return true
    end
    local w = notWord(key, name)
    if w then words[#words + 1] = w end
    return w ~= nil
end
-- What the entry hides (e.hide), as marks and words that go into every group.
local function hidden(key, e)
    local marks, words = {}, {}
    for _, name in ipairs(OF.AuraHiddenList(key, e)) do leaveOut(key, name, marks, words) end
    return marks, words
end
-- A filter string with opposite words behind it (all words must match). A string the game
-- does not take stays as it was: an icon twice is better than a missing one.
local function without(s, words)
    if #words == 0 then return s end
    local out = s .. "|" .. table.concat(words, "|")
    return AuraUtil.IsValidFilterString(out) and out or s
end
-- One group per filter, as { filter = string, cand = table or nil }. A later group leaves out
-- what an earlier one shows, so no icon stands twice. Order: filters with opposite marks, then
-- with an opposite word, then the rest.
local function plans(key, e, frameKey, unit)
    local names, order = OF.AuraFilterList(key, e), {}
    for _, n in ipairs(names) do if NOT[key][n] then order[#order + 1] = n end end
    for _, n in ipairs(names) do if not NOT[key][n] and notWord(key, n) then order[#order + 1] = n end end
    for _, n in ipairs(names) do if not NOT[key][n] and not notWord(key, n) then order[#order + 1] = n end end
    local list = {}
    local before, words = hidden(key, e)
    for i, n in ipairs(order) do
        local c = candidates(key, e, frameKey, unit, n)
        if next(before) then
            c = c or {}
            for k, v in pairs(before) do c[k] = v end
        end
        list[i] = { filter = without(filterString(key, e, n), words), cand = c }
        leaveOut(key, n, before, words)
    end
    return list
end
OF.AuraPlans = plans  -- tests

-- Filters of the usual group and, with larger own debuffs, of the own group and its icon size.
local function groupFilters(key, e, frameKey, unit)
    local c = candidates(key, e, frameKey, unit)
    local marks = hidden(key, e)
    if next(marks) then
        c = c or {}
        for k, v in pairs(marks) do c[k] = v end
    end
    local big = key == "debuffs" and type(e) == "table" and tonumber(e.ownSize) or 0
    if big <= value(e, key, "size") or (c and c.isFromPlayerOrPlayerPet ~= nil) then return c end
    local rest, mine = {}, {}
    for k, v in pairs(c or {}) do rest[k], mine[k] = v, v end
    rest.isFromPlayerOrPlayerPet, mine.isFromPlayerOrPlayerPet = false, true
    return rest, mine, big
end
OF.AuraGroupFilters = groupFilters  -- tests
