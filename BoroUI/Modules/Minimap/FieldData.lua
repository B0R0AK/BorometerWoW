local _, ns = ...
local L = ns.L

-- The minimap's info fields (data for Fields.lua, 02.12.2026): coordinates, frame rate, latency,
-- gold, free bag slots, durability, time to the daily or weekly reset, calendar invitations,
-- friends and guild members online. The specialization with its menu is in FieldSpec.lua, the
-- instance difficulty in Difficulty.lua. Every function is looked up when the field registers:
-- a client without it does not get the field. Values are checked with ns.IsPlain (F.Num) before
-- anything is computed; a value that is not plain hides the field.
-- Short texts with a word where a bare number would say nothing; the tooltip has the rest.
local F = ns.MinimapFields
local C = ns.Theme.color
local NB = "\194\160"

local function cfg() return ns.Config:Get("minimap") end
local function has(name) return type(rawget(_G, name)) == "function" end

-- A panel of Blizzard's opened from a field: not in combat (a blocked action would be the
-- addon's), and only when the client has the function.
function F.Open(name, ...)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then return false end
    if InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return false
    end
    fn(...)
    return true
end
-- A plain number from an API call, or nil.
function F.Num(v)
    if ns.IsPlain(v) and type(v) == "number" then return v end
    return nil
end
local Num = F.Num
local function big(n)
    return type(BreakUpLargeNumbers) == "function" and BreakUpLargeNumbers(n) or tostring(n)
end

-- Coordinates: the same text as the line on the map (Minimap.lua), four times a second.
F.Register({
    key = "coords", label = "Koordinaten", tick = "quick",
    available = function() return C_Map ~= nil and C_Map.GetBestMapForUnit ~= nil and C_Map.GetPlayerMapPosition ~= nil end,
    text = function() return ns:GetModule("Minimap").CoordText() end,
    hint = "Klick: Weltkarte",
    click = function() F.Open("ToggleWorldMap") end,
})

F.Register({
    key = "fps", label = "Bilder pro Sekunde", tick = "fast",
    available = function() return has("GetFramerate") end,
    text = function()
        local v = Num(GetFramerate())
        return v and ("%d" .. NB .. "fps"):format(math.floor(v + 0.5)) or nil
    end,
    hint = "Klick: BoroUIs Leistungsbericht im Chat",
    click = function() if ns.Perf and ns.Perf.Command then ns.Perf.Command(nil) end end,
})

-- GetNetStats: bandwidth in, out, latency home, latency world.
local function latency()
    local _, _, home, world = GetNetStats()
    return Num(home), Num(world)
end
local KINDS = { "world", "home", "both" }
F.Register({
    key = "latency", label = "Latenz", tick = "fast",
    available = function() return has("GetNetStats") end,
    text = function()
        local home, world = latency()
        local kind = cfg().latencyKind
        if kind == "both" and home and world then return ("%d/%d" .. NB .. "ms"):format(home, world) end
        local v = (kind == "home") and home or world or home
        return v and ("%d" .. NB .. "ms"):format(v) or nil
    end,
    tip = function(_, add)
        local home, world = latency()
        if home then add(L("Heim"), ("%d" .. NB .. "ms"):format(home)) end
        if world then add(L("Welt"), ("%d" .. NB .. "ms"):format(world)) end
    end,
    hint = "Klick: Heim, Welt oder beide zeigen",
    click = function(def)
        local o = cfg()
        for i, k in ipairs(KINDS) do
            if k == o.latencyKind then o.latencyKind = KINDS[i % #KINDS + 1] F.Update(def.key) return end
        end
        o.latencyKind = "world"
        F.Update(def.key)
    end,
})

local function money()
    local c = Num(GetMoney())
    if not c then return nil end
    return math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
end
F.Register({
    key = "gold", label = "Gold", events = { "PLAYER_MONEY", "PLAYER_ENTERING_WORLD" },
    available = function() return has("GetMoney") end,
    text = function()
        local g, s = money()
        if not g then return nil end
        if g > 0 then return big(g) .. NB .. "g" end
        return ("%d" .. NB .. "s"):format(s)
    end,
    tip = function(_, add)
        local g, s, c = money()
        if g then add(("%s" .. NB .. "g %d" .. NB .. "s %d" .. NB .. "c"):format(big(g), s, c)) end
    end,
    hint = "Klick: Taschen",
    click = function() F.Open("ToggleAllBags") end,
})

-- Free slots of the ordinary bags, as Blizzard's backpack button counts them (bag family 0; the
-- reagent bag has its own family and is left out).
local function bags()
    local free, total = 0, 0
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        local n, family = C_Container.GetContainerNumFreeSlots(bag)
        n, family = Num(n), Num(family)
        if n and (family == nil or family == 0) then
            free = free + n
            local all = C_Container.GetContainerNumSlots and Num(C_Container.GetContainerNumSlots(bag))
            total = total + (all or 0)
        end
    end
    return free, total
end
F.Register({
    key = "bags", label = "Freie Taschenplätze", events = { "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD" },
    available = function() return C_Container ~= nil and C_Container.GetContainerNumFreeSlots ~= nil end,
    text = function() return L("Taschen %d"):format((bags())) end,
    ink = function() return bags() == 0 and C.neg or nil end,
    tip = function(_, add)
        local free, total = bags()
        add(L("Frei"), total > 0 and ("%d / %d"):format(free, total) or ("%d"):format(free))
    end,
    hint = "Klick: Taschen",
    click = function() F.Open("ToggleAllBags") end,
})

-- The lowest durability of the equipped items, in percent (nil: nothing with durability).
local function durability()
    local low
    for slot = (INVSLOT_FIRST_EQUIPPED or 1), (INVSLOT_LAST_EQUIPPED or 19) do
        local cur, max = GetInventoryItemDurability(slot)
        cur, max = Num(cur), Num(max)
        if cur and max and max > 0 then
            local p = cur / max
            if not low or p < low then low = p end
        end
    end
    return low and math.floor(low * 100 + 0.5) or nil
end
F.Register({
    key = "durability", label = "Haltbarkeit", events = { "UPDATE_INVENTORY_DURABILITY", "PLAYER_ENTERING_WORLD" },
    available = function() return has("GetInventoryItemDurability") end,
    text = function()
        local p = durability()
        return p and L("Rüst. %d" .. NB .. "%%"):format(p) or nil
    end,
    ink = function()
        local p = durability()
        return p and p < 25 and C.neg or nil
    end,
    tip = function(_, add) add(L("Niedrigster Wert der angelegten Ausrüstung")) end,
    hint = "Klick: Charakter",
    click = function() F.Open("ToggleCharacter", "PaperDollFrame") end,
})

-- "2 T 4 h", "5 h 12 m", "7 m".
local function span(sec)
    local d, h, m = math.floor(sec / 86400), math.floor(sec / 3600) % 24, math.floor(sec / 60) % 60
    if d > 0 then return L("%d T %d h"):format(d, h) end
    if h > 0 then return L("%d h %d m"):format(h, m) end
    return L("%d m"):format(m)
end
local function reset(kind)
    local D = C_DateAndTime
    local fn = kind == "weekly" and D.GetSecondsUntilWeeklyReset or D.GetSecondsUntilDailyReset
    local s = type(fn) == "function" and Num(fn()) or nil
    return s and s >= 0 and s or nil
end
F.Register({
    key = "reset", label = "Zeit bis zum Reset", tick = "slow", events = { "PLAYER_ENTERING_WORLD" },
    available = function() return C_DateAndTime ~= nil and C_DateAndTime.GetSecondsUntilDailyReset ~= nil end,
    text = function()
        local weekly = cfg().resetKind == "weekly"
        local s = reset(weekly and "weekly" or "daily")
        return s and (L(weekly and "Woche %s" or "Tag %s")):format(span(s)) or nil
    end,
    tip = function(_, add)
        local d, w = reset("daily"), reset("weekly")
        if d then add(L("Tages-Reset in"), span(d)) end
        if w then add(L("Wochen-Reset in"), span(w)) end
    end,
    hint = "Klick: Tag oder Woche zeigen",
    click = function(def)
        local o = cfg()
        o.resetKind = o.resetKind == "weekly" and "daily" or "weekly"
        F.Update(def.key)
    end,
})

-- Calendar invitations: only while there are some (Blizzard's calendar button flashes for them).
F.Register({
    key = "calendar", label = "Kalender-Einladungen",
    events = { "CALENDAR_UPDATE_PENDING_INVITES", "PLAYER_ENTERING_WORLD" },
    available = function() return C_Calendar ~= nil and C_Calendar.GetNumPendingInvites ~= nil end,
    text = function()
        local n = Num(C_Calendar.GetNumPendingInvites())
        return n and n > 0 and L("Einladungen %d"):format(n) or nil
    end,
    ink = function() return C.lite end,
    tip = function(_, add) add(L("Offene Einladungen im Kalender")) end,
    hint = "Klick: Kalender",
    click = function() F.Open("ToggleCalendar") end,
})

-- Friends online: the character's friends and Battle.net friends (BNGetNumFriends: total, online).
local function friends()
    local a = C_FriendList and C_FriendList.GetNumOnlineFriends and Num(C_FriendList.GetNumOnlineFriends()) or 0
    local b = 0
    if has("BNGetNumFriends") then
        local _, online = BNGetNumFriends()
        b = Num(online) or 0
    end
    return a, b
end
F.Register({
    key = "friends", label = "Freunde online",
    events = { "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE",
        "PLAYER_ENTERING_WORLD" },
    available = function() return (C_FriendList ~= nil and C_FriendList.GetNumOnlineFriends ~= nil) or has("BNGetNumFriends") end,
    text = function()
        local a, b = friends()
        return L("Freunde %d"):format(a + b)
    end,
    tip = function(_, add)
        local a, b = friends()
        add(L("Charakter"), ("%d"):format(a))
        add("Battle.net", ("%d"):format(b))
    end,
    hint = "Klick: Kontakte",
    click = function() F.Open("ToggleFriendsFrame") end,
})

-- Guild members online (GetNumGuildMembers: total, online); nothing without a guild.
local function guild()
    local inGuild = IsInGuild()
    if not (ns.IsPlain(inGuild) and inGuild) then return nil end
    local total, online = GetNumGuildMembers()
    return Num(online), Num(total)
end
F.Register({
    key = "guild", label = "Gilde online", events = { "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "PLAYER_ENTERING_WORLD" },
    -- The roster's numbers come with GUILD_ROSTER_UPDATE; asked for once when the field is placed.
    start = function() if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end end,
    available = function() return has("IsInGuild") and has("GetNumGuildMembers") end,
    text = function()
        local online = guild()
        return online and L("Gilde %d"):format(online) or nil
    end,
    tip = function(_, add)
        local online, total = guild()
        if online and total then add(L("Online"), ("%d / %d"):format(online, total)) end
    end,
    hint = "Klick: Gilde",
    click = function() F.Open("ToggleGuildFrame") end,
})
