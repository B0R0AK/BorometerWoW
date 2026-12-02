local _, ns = ...

-- Two lines about a player (package 3), both built once per tooltip build, never per tick:
--   "Reittier: <Name>"      the mount of a mounted player, found among the unit's helpful auras
--                           (C_MountJournal.GetMountFromSpell). Aura data is secret in combat,
--                           encounters, M+ and PvP: C_Secrets is asked first, every call runs in
--                           pcall (the aura functions raise on a secret aura since 12.1) and
--                           every field is checked. At most 40 aura queries per build, and the
--                           answer for a unit is kept for a second (Blizzard rebuilds an open
--                           unit tooltip when its data changes).
--   "Im Ziel von: <Namen>"  group members who target the same unit: one pass over the group per
--                           build (UnitIsUnit(unit, "<member>target")). The comparison with a
--                           compound token is secret on addon-restricted maps; then the line is
--                           missing. Ten names, the rest as "+N". Off by default.
local Tips = ns.Tips
local plain = ns.IsPlain
local C = ns.Theme.color
local L = ns.L

local UG = {}
ns.TipsUnitGroup = UG

local MAX_AURAS, MAX_NAMES = 40, 10

local cache = { at = 0 }
local function scan(unit)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    local journal = rawget(_G, "C_MountJournal")
    local from, about = journal and journal.GetMountFromSpell, journal and journal.GetMountInfoByID
    if not (get and from and about) then return nil end
    for i = 1, MAX_AURAS do
        local ok, aura = pcall(get, unit, i, "HELPFUL")
        if not ok or type(aura) ~= "table" then return nil end
        local spell = aura.spellId
        if plain(spell) and type(spell) == "number" then
            local mount = from(spell)
            if plain(mount) and type(mount) == "number" then
                local name = about(mount)
                if plain(name) and type(name) == "string" and name ~= "" then return name end
            end
        end
    end
end
local function mountOf(unit, guid)
    local now = GetTime()
    if cache.guid == guid and now - cache.at < 1 then return cache.name end
    cache.guid, cache.at, cache.name = guid, now, nil
    cache.name = Tips.Safe(scan, unit)
    return cache.name
end
UG._cache = cache  -- tests

-- Unit tokens of the group and of their targets, built once.
local RAID, PARTY, TARGET = {}, { [0] = "player" }, { player = "playertarget" }
for i = 1, 40 do
    RAID[i] = "raid" .. i
    TARGET[RAID[i]] = RAID[i] .. "target"
end
for i = 1, 4 do
    PARTY[i] = "party" .. i
    TARGET[PARTY[i]] = PARTY[i] .. "target"
end

local names = {}
local function targetedBy(unit)
    wipe(names)
    if type(IsInGroup) ~= "function" or not IsInGroup() then return nil end
    local raid = type(IsInRaid) == "function" and IsInRaid()
    local n = math.min(tonumber(GetNumGroupMembers and GetNumGroupMembers()) or 0, 40)
    local more = 0
    for i = 1, n do
        -- A party counts the player in: party1 .. party(n-1), then the player.
        local member = raid and RAID[i] or PARTY[i < n and i or 0]
        local target = member and TARGET[member]
        local exists = target and UnitExists(target)
        if plain(exists) and exists == true and Tips.CompareOpen(unit, target) then
            local same = UnitIsUnit(unit, target)
            if plain(same) and same == true then
                local name = UnitName(member)
                if plain(name) and type(name) == "string" and name ~= "" then
                    if #names < MAX_NAMES then names[#names + 1] = name else more = more + 1 end
                end
            end
        end
    end
    if #names == 0 then return nil end
    local text = table.concat(names, ", ")
    if more > 0 then text = text .. " +" .. more end
    return text
end

Tips.Handle("Unit", function(tooltip, data)
    local mount, by = Tips.On("mount"), Tips.On("targetedBy")
    if not (mount or by) or not Tips.Game(tooltip) then return end
    local unit, guid = Tips.Unit(data)
    if not unit then return end
    if mount and Tips.IsPlayer(unit) and Tips.AurasOpen() then
        local name = mountOf(unit, guid)
        if name then Tips.Pair(tooltip, "Reittier", name) end
    end
    if by then
        local text = targetedBy(unit)
        if text then
            local t = C.text
            tooltip:AddLine(Tips.Hex(C.dim) .. L("Im Ziel von") .. ":|r " .. text, t[1], t[2], t[3], true)
        end
    end
end)
