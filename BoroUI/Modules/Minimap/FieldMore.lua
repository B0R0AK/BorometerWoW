local _, ns = ...
local L = ns.L

-- More info fields: clock, item level, experience, mail, addon memory, zone, volume.
-- The game can hide a value from addons (a secret value): F.Num and ns.IsPlain sort those out.
local F = ns.MinimapFields
local Num, Unit = F.Num, F.Unit
local C = ns.Theme.color
local NB = "\194\160"

local function text(v) return ns.IsPlain(v) and type(v) == "string" and v ~= "" and v or nil end
local function percent(part, whole) return ("%d"):format(math.floor(part / whole * 100)) end

-- Clock ---------------------------------------------------------------------------------------
-- A choice of its own, or Blizzard's (only read): the minimap's clock keeps its settings.
local function choice(key, on, blizz)
    local v = ns.Config:Get("infobar")[key]
    if v == "blizz" then return ns.MinimapExtras.GetClock(blizz) end
    return v == on
end
local function clock(isLocal)
    local h, m
    if isLocal then h, m = tonumber(date("%H")), tonumber(date("%M")) else h, m = GetGameTime() end
    h, m = Num(h), Num(m)
    if not (h and m) then return nil end
    if choice("clockFormat", "24", "military") then return ("%02d:%02d"):format(h, m) end
    return ("%d:%02d"):format((h + 11) % 12 + 1, m), h < 12 and "AM" or "PM"
end
F.Register({
    key = "clock", label = "Uhr", tick = "fast",
    parts = function() return clock(choice("clockTime", "local", "local")) end,
    ink = function() return C.text end,
    tip = function(_, add)
        add(L("Datum"), date(L("%d.%m.%Y")))
        for _, kind in ipairs({ { "Ortszeit", true }, { "Serverzeit", false } }) do
            local time, half = clock(kind[2])
            if time then add(L(kind[1]), half and time .. NB .. half or time) end
        end
    end,
    hint = "Klick: Stoppuhr und Wecker · Rechtsklick: Kalender",
    click = function(_, mouse) F.Open(mouse == "RightButton" and "ToggleCalendar" or "ToggleTimeManager") end,
})

-- Item level ------------------------------------------------------------------------------------
F.Register({
    key = "ilvl", label = "Gegenstandsstufe",
    events = { "PLAYER_AVG_ITEM_LEVEL_UPDATE", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" },
    parts = function()
        local _, _, worn = ns.CharacterExtras.AverageItemLevel()
        if worn then return ("%.1f"):format(worn), Unit("Gst.") end
    end,
    tip = function(_, add)
        local overall, worn = GetAverageItemLevel()
        overall, worn = Num(overall), Num(worn)
        if worn then add(L("Angelegt"), ("%.1f"):format(worn)) end
        if overall then add(L("Mit Taschen"), ("%.1f"):format(overall)) end
    end,
    hint = "Klick: Charakter",
    click = function() F.Open("ToggleCharacter", "PaperDollFrame") end,
})

-- Experience; at the top level the watched reputation -----------------------------------------------
local D = ns.XPData
local function experience()
    local cur, max = Num(UnitXP("player")), Num(UnitXPMax("player"))
    if cur and max and max > 0 then return cur, max end
end
F.Register({
    key = "xp", label = "Erfahrung oder Ruf",
    events = { "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "UPDATE_FACTION", "PLAYER_ENTERING_WORLD" },
    parts = function()
        if ns.XPBar.AtMax() then
            local name, cur, max = D.Watched()
            if name then return percent(math.min(cur, max), max), "%" .. NB .. Unit("Ruf") end
            return nil
        end
        local cur, max = experience()
        if cur then return percent(cur, max), "%" .. NB .. L("EP") end
    end,
    tip = function(_, add)
        local big = BreakUpLargeNumbers
        if ns.XPBar.AtMax() then
            local name, cur, max, standing = D.Watched()
            if not name then return end
            add(text(name) or L("Ruf"), _G["FACTION_STANDING_LABEL" .. tostring(standing)] or "")
            add(L("Ruf"), ("%s / %s"):format(big(cur), big(max)))
            return
        end
        local cur, max = experience()
        if not cur then return end
        add(L("Erfahrung"), ("%s / %s"):format(big(cur), big(max)))
        add(L("Bis zur nächsten Stufe"), big(math.max(0, max - cur)))
        local rest = Num(GetXPExhaustion())
        if rest and rest > 0 then add(L("Erholt"), ("%s (%s" .. NB .. "%%)"):format(big(rest), percent(rest, max))) end
    end,
})

-- Mail: only while some waits ---------------------------------------------------------------------
F.Register({
    key = "mail", label = "Post", events = { "UPDATE_PENDING_MAIL", "PLAYER_ENTERING_WORLD" },
    text = function()
        local new = HasNewMail()
        return ns.IsPlain(new) and new and L("Post") or nil
    end,
    tip = function(_, add)
        for i = 1, 3 do
            local sender = text((select(i, GetLatestThreeSenders())))
            if sender then add(sender) end
        end
    end,
})

-- Memory of all addons ------------------------------------------------------------------------------
-- Counting it makes the game stutter: the number is at most 30 s old, the tooltip 10 s, and in
-- combat the old values stay.
local total, countedAt
local function count(age)
    if InCombatLockdown() or (countedAt and GetTime() - countedAt < age) then return end
    countedAt = GetTime()
    UpdateAddOnMemoryUsage()
    total = 0
    for i = 1, C_AddOns.GetNumAddOns() do total = total + (Num(GetAddOnMemoryUsage(i)) or 0) end
end
local function megabytes(kb) return ("%.1f" .. NB .. "MB"):format(kb / 1024) end
F.Register({
    key = "memory", label = "Speicher der Addons", tick = "slow",
    parts = function()
        count(30)
        if total then return ("%d"):format(math.floor(total / 1024 + 0.5)), "MB" end
    end,
    tip = function(_, add)
        count(10)
        if not total then return end
        local list = {}
        for i = 1, C_AddOns.GetNumAddOns() do
            local name, kb = text((C_AddOns.GetAddOnInfo(i))), Num(GetAddOnMemoryUsage(i))
            if name and kb and kb > 0 then list[#list + 1] = { name, kb } end
        end
        table.sort(list, function(a, b) return a[2] > b[2] end)
        for i = 1, math.min(10, #list) do add(list[i][1], megabytes(list[i][2])) end
        add(L("Zusammen"), megabytes(total))
    end,
})

-- Zone ----------------------------------------------------------------------------------------------
F.Register({
    key = "zone", label = "Ort",
    events = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" },
    text = function() return text(GetMinimapZoneText()) or text(GetZoneText()) end,
    tip = function(_, add)
        local zone, sub = text(GetZoneText()), text(GetSubZoneText())
        if zone then add(zone) end
        if sub and sub ~= zone then add(sub) end
    end,
})

-- Volume ----------------------------------------------------------------------------------------------
-- Writes the game's sound settings, but only when the player clicks or turns the wheel.
local function muted() return GetCVar("Sound_EnableAllSound") == "0" end
F.Register({
    key = "volume", label = "Lautstärke", events = { "CVAR_UPDATE", "PLAYER_ENTERING_WORLD" },
    parts = function()
        local v = tonumber(GetCVar("Sound_MasterVolume"))
        if v then return ("%d"):format(math.floor(v * 100 + 0.5)), "%" .. NB .. Unit(muted() and "Stumm" or "Ton") end
    end,
    ink = function() return muted() and C.dimmer or nil end,
    hint = "Klick: Ton an oder aus · Mausrad: lauter oder leiser",
    click = function(def)
        SetCVar("Sound_EnableAllSound", muted() and "1" or "0")
        F.Update(def.key)
    end,
    wheel = function(def, delta)
        local v = tonumber(GetCVar("Sound_MasterVolume"))
        if not v then return end
        -- Steps of 5 %, on the round numbers.
        local step = math.max(0, math.min(20, math.floor(v * 20 + 0.5) + delta))
        SetCVar("Sound_MasterVolume", ("%.2f"):format(step / 20))
        F.Update(def.key)
    end,
})
