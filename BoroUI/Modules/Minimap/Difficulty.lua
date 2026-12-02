local _, ns = ...
local L = ns.L

-- Instance difficulty as an info field (02.12.2026). Blizzard's banner
-- (MinimapCluster.InstanceDifficulty) is gone with BoroUI's own frame, because the cluster is
-- hidden, and Forever never builds one (MinimapClusterMixin:CreateInstanceDifficultyFrame is empty
-- there). The field shows a short tag: +12 in a keystone dungeon (C_ChallengeMode
-- .GetActiveKeystoneInfo), else M / H / N / LFR from GetDifficultyInfo's flags, with the group
-- size in raids (GetInstanceInfo: instanceGroupSize, else maxPlayers), as Blizzard's banner does.
-- Default: a small badge on the map; also possible in the head band or the foot bar. Without the
-- own frame Blizzard's banner is switched off while this field is on (Extras.lua, BlizzardHeader).
-- Every value from the API is checked with ns.IsPlain before it is compared or shown.
local F = ns.MinimapFields
local C = ns.Theme.color

local function plain(v, kind) return ns.IsPlain(v) and type(v) == kind end

-- The current instance as plain values, or nil outside (and in housing, as Blizzard's banner).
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
    -- Battlegrounds and arenas have no difficulty; the zone name says where the player is.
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
    -- Gold only where the number counts: the keystone level.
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
F.ReadInstance = read  -- the zone name uses the instance's name (Minimap.lua); tests
