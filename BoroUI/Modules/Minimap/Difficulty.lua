local _, ns = ...
local L = ns.L

-- Info field: instance difficulty as a short tag (+12, M, H, N, LFR, raid size).
-- API values are checked with ns.IsPlain before use.
local F = ns.MinimapFields
local C = ns.Theme.color

local function plain(v, kind) return ns.IsPlain(v) and type(v) == kind end

-- The current instance as plain values, or nil outside.
local function read()
    if type(GetInstanceInfo) ~= "function" then return nil end
    local name, kind, diffID, diffName, maxPlayers, _, _, _, groupSize = GetInstanceInfo()
    if not plain(kind, "string") or kind == "none" or kind == "interior" or kind == "neighborhood" then return nil end
    local i = { kind = kind }
    i.name = plain(name, "string") and name or nil
    i.diffName = plain(diffName, "string") and diffName ~= "" and diffName or nil
    local size = plain(groupSize, "number") and groupSize > 0 and groupSize or nil
    i.size = size or (plain(maxPlayers, "number") and maxPlayers > 0 and maxPlayers or nil)
    if plain(diffID, "number") and type(GetDifficultyInfo) == "function" then
        local _, _, heroic, challenge, showHeroic, showMythic, _, lfr = GetDifficultyInfo(diffID)
        i.challenge = plain(challenge, "boolean") and challenge
        i.mythic = plain(showMythic, "boolean") and showMythic
        i.heroic = (plain(heroic, "boolean") and heroic) or (plain(showHeroic, "boolean") and showHeroic)
        i.lfr = plain(lfr, "boolean") and lfr
    end
    if C_ChallengeMode and type(C_ChallengeMode.GetActiveKeystoneInfo) == "function" then
        local level = C_ChallengeMode.GetActiveKeystoneInfo()
        if plain(level, "number") and level > 0 then i.level = level end
    end
    return i
end

local function tag(i)
    if i.level then return ("+%d"):format(i.level) end
    -- No difficulty in battlegrounds and arenas.
    if i.kind == "pvp" or i.kind == "arena" then return nil end
    local t = (i.lfr and "LFR") or (i.mythic and "M") or (i.heroic and "H") or "N"
    if i.kind == "raid" and i.size then t = ("%s %d"):format(t, i.size) end
    return t
end

F.Register({
    key = "difficulty", label = "Schwierigkeit", default = "badge", display = true,
    places = { "off", "head", "foot", "badge" },
    events = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_DIFFICULTY_CHANGED", "UPDATE_INSTANCE_INFO",
        "INSTANCE_GROUP_SIZE_CHANGED", "CHALLENGE_MODE_START" },
    text = function()
        local i = read()
        return i and tag(i) or nil
    end,
    -- Gold only for the keystone level.
    ink = function()
        local i = read()
        return i and i.level and C.gold or nil
    end,
    tip = function(_, add)
        local i = read()
        if not i then return end
        if i.name then add(i.name) end
        if i.diffName then add(L("Schwierigkeit"), i.diffName) end
        if i.level then add(L("Schlüsselstein"), ("+%d"):format(i.level)) end
        if i.size then add(L("Gruppengröße"), ("%d"):format(i.size)) end
    end,
    hint = "Klick: Gruppensuche",
    click = function() F.Open("PVEFrame_ToggleFrame") end,
})
F.ReadInstance = read  -- also used by the zone name and tests
