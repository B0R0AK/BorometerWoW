local ADDON, ns = ...

-- Buffs and debuffs on BoroUI's nameplates (the small frames over units), in groups that each have
-- their own place: the player's debuffs, the enemy's buffs, crowd control and big defensives.
-- In a fight aura data is hidden from addons ("secret values"): Blizzard's AuraContainer reads it
-- and fills the icons, BoroUI only says which auras (filter words of the game) and gives the look.
-- Each switched-on group is one container per plate. A failed bind switches that one group off for
-- the session; it never costs a plate. The look of the icons is in AuraLook.lua.
local M = ns.Nameplates
local L = ns.L
local OF = ns.OwnFramesModule

M.AURA_GROUPS = { "auras", "buffs", "cc", "defensive" }
M.AURA_FILTERS = {
    auras = { { "mine", "Nur meine" }, { "minecc", "Meine und Kontrollverlust" }, { "plate", "Wie Blizzards Plaketten" },
        { "all", "Alle" } },
    buffs = { { "important", "Wichtige" }, { "purge", "Bannbare oder stehlbare" }, { "all", "Alle" } },
}
M.AURA_GROW = { { "right", "Nach rechts" }, { "left", "Nach links" }, { "center", "Aus der Mitte" } }
M.AURA_LABEL = { auras = "Debuffs", buffs = "Buffs", cc = "Kontrollverlust", defensive = "Schutzzauber" }
local HELPFUL = { buffs = true, defensive = true }  -- groups of buffs; the others hold debuffs
function M.AuraHelpful(key) return HELPFUL[key] == true end
M.AURA_FORMS = { { "design", "Wie das Design" }, { "square", "Gerade" }, { "slant", "Schräg" } }
M.AURA_SORTS = { { "time", "Nach Restzeit" }, { "name", "Nach Name" }, { "blizzard", "Wie Blizzard" } }
local NAMES = { "mine", "more" }  -- the groups inside one container
local LINE = 2                    -- px between two rows

local function cfg() return M.Config() end
local broken = {}  -- group -> true after a failed bind: no more tries until the next reload
local binding      -- the group whose bind is running; a "blocked action" of the game right now is its failure

-- Is the group switched on. The player's debuffs also have the switch `auras` on the page.
local function on(key, d)
    d = d or M.Design()
    return d ~= nil and d.parts[key].show and (key ~= "auras" or cfg().auras) and true or false
end
M.AuraOn = on

-- A filter string the client takes: as it is, else without its "not" words, else nil.
local function known(s)
    local ok = AuraUtil and AuraUtil.IsValidFilterString
    if not ok or ok(s) then return s end
    s = s:gsub("|![%u_]+", "")
    return ok(s) and s or nil
end

-- Does the group have a spell list of the player's own.
local function hasLists(p) return type(p.only) == "table" and #p.only > 0 or type(p.without) == "table" and #p.without > 0 end
-- The player's spell lists of a group ("only these", "never these") added to the candidate marks.
-- The game tests single spells only for debuffs on enemies and buffs on friends; on the other side
-- an "only" list would hide everything, so the lists are left out there.
local function listed(key, p, marks, friendly)
    if not hasLists(p) or (HELPFUL[key] or false) ~= friendly then return marks end
    local c = {}
    for k, v in pairs(marks or {}) do c[k] = v end
    c.includeSpellIDs, c.excludeSpellIDs = OF.AuraSpellSet(p.only), OF.AuraSpellSet(p.without)
    return c
end

-- "12, 34, Name" as a spell list { { spell = id }, ... }; also the first part that is no spell, or nil.
function M.AuraListRead(text)
    local list, seen, bad = {}, {}, nil
    for part in (type(text) == "string" and text or ""):gmatch("[^,]+") do
        local id = OF.ResolveSpell(part)
        if id and id > 0 then
            if not seen[id] then list[#list + 1] = { spell = id } end
            seen[id] = true
        elseif part:find("%S") then
            bad = bad or (part:gsub("^%s+", ""):gsub("%s+$", ""))
        end
    end
    return list, bad
end
function M.AuraListText(list)
    local out = {}
    for _, it in ipairs(type(list) == "table" and list or {}) do out[#out + 1] = tostring(it.spell) end
    return table.concat(out, ", ")
end

-- Which auras a group shows: up to two { filter string, candidate marks } (one OR the other). A kind
-- that has a group of its own (crowd control, big defensives) is left out of the general group.
-- friendly (true | false): the side of the unit; given, the player's spell lists are added.
function M.AuraPlans(key, d, friendly)
    local p = d.parts[key]
    local list
    if key == "auras" then
        local own = on("cc", d)
        local no = own and "|!CROWD_CONTROL" or ""
        if p.filter == "all" then
            list = { { "HARMFUL|INCLUDE_NAME_PLATE_ONLY" .. no } }
        elseif p.filter == "plate" then
            list = { { "HARMFUL|INCLUDE_NAME_PLATE_ONLY" .. no, { nameplateShowAll = true } },
                { "HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY" .. no, { nameplateShowAll = false, nameplateShowPersonal = true } } }
        elseif p.filter == "minecc" and not own then
            list = { { "HARMFUL|PLAYER" }, { "HARMFUL|CROWD_CONTROL|!PLAYER" } }
        else
            list = { { "HARMFUL|PLAYER" .. no } }
        end
    elseif key == "buffs" then
        local no = on("defensive", d) and "|!BIG_DEFENSIVE" or ""
        if p.filter == "all" then
            list = { { "HELPFUL|INCLUDE_NAME_PLATE_ONLY" .. no } }
        elseif p.filter == "purge" then
            list = { { "HELPFUL|RAID_PLAYER_DISPELLABLE" .. no }, { "HELPFUL|!RAID_PLAYER_DISPELLABLE" .. no, { isStealable = true } } }
        else
            list = { { "HELPFUL|IMPORTANT" .. no } }
        end
    elseif key == "cc" then
        list = { { "HARMFUL|CROWD_CONTROL" } }
    else
        list = { { "HELPFUL|BIG_DEFENSIVE" } }
    end
    local out = {}
    for _, plan in ipairs(list) do
        local s = known(plan[1])
        -- Without its "not" word the second plan would repeat the first: it is dropped then.
        if s and (s == plan[1] or #out == 0) then
            out[#out + 1] = { s, friendly ~= nil and listed(key, p, plan[2], friendly) or plan[2] }
        end
    end
    return out
end

-- Slanted or square: the group's own choice, else the design's.
local function slanted(f, p)
    if p.form == "slant" then return true end
    return p.form ~= "square" and f.slant and true or false
end
-- A square icon is wider than high, so a row stays low over the plate; the slanted picture is a square.
local function high(size, slant) return slant and size or math.floor(size * 0.72 + 0.5) end
local function perRow(p) return math.ceil(p.max / math.max(1, p.rows or 1)) end
M.AuraSlanted, M.AuraHigh, M.AuraPerRow = slanted, high, perRow

-- Where a group stands when the designer gave it no place: point, point on the bar, x, y.
function M.AuraPlace(f, key, d)
    local at, p = f.at.auras, d.parts
    local grow = p[key].grow
    local left = grow == "left"
    local side = left and "RIGHT" or "LEFT"
    local y = at[4]
    if key == "cc" or key == "defensive" then  -- one row higher than debuffs and buffs
        y = y + math.max(on("auras", d) and high(p.auras.size, slanted(f, p.auras)) or 0,
            on("buffs", d) and high(p.buffs.size, slanted(f, p.buffs)) or 0) + M.PAD
    end
    if key == "cc" or grow == "center" then return "BOTTOM", "TOP", 0, y end
    return "BOTTOM" .. side, "TOP" .. side, left and 0 or at[3], y
end

local function sortOf(p)
    local S = AuraContainerSortMethod
    if not S then return 0 end
    return p.sort == "name" and S.Name or p.sort == "blizzard" and S.Default or S.Expiration or 0
end

-- The game only leaves room of this size per icon; the button itself gets its size in AuraLook.lua.
local function layoutOf(h, index)
    local p = h.p
    return { elementSpacing = p.gap or 3, lineSpacing = LINE, groupSpacing = p.gap or 3, layoutIndex = index,
        elementWidth = p.size, elementHeight = high(p.size, h.slant) }
end

-- One group of the container; added once, then only changed.
local function group(h, i, plan)
    local c, name, p = h.container, NAMES[i], h.p
    if not plan then
        if h.has[name] then c:SetAuraGroupEnabled(name, false) end
        return
    end
    if not h.has[name] then
        h.has[name] = true
        c:AddAuraGroup(name, plan[1], {
            initializeFrame = function(b) M.AuraInit(h, b) end,
            sortMethod = sortOf(p), candidateFilters = plan[2], maxFrameCount = p.max, layout = layoutOf(h, i),
        })
        return
    end
    c:SetAuraGroupEnabled(name, true)
    c:SetAuraGroupFilterString(name, plan[1])
    c:SetAuraGroupCandidateFilters(name, plan[2])
    c:SetAuraGroupMaxFrameCount(name, p.max)
    -- The game wants the direction too, or it refuses the call.
    c:SetAuraGroupSortMethod(name, sortOf(p), AuraContainerSortDirection and AuraContainerSortDirection.Normal or 0)
    c:SetAuraGroupLayout(name, layoutOf(h, i))
end

local function bind(f, unit, key)
    local d = M.Design()
    local p = d.parts[key]
    local h = f[key]
    if not h then
        h = M.AuraChild("Frame", f)
        h.buttons, h.has, h.key, h.helpful = {}, {}, key, HELPFUL[key]
        h.container = CreateFrame("AuraContainer", nil, h, "CustomAuraContainerTemplate")
        f[key] = h
    end
    local c = h.container
    -- The spell lists depend on the unit's side; without a list nothing is asked.
    local side = hasLists(p) and OF.AuraFriendlyNow(nil, unit) or false
    if h.stamp ~= f.stamp or h.side ~= side then
        -- New settings: the icons get their look again. A new holder's icons get it as they are built.
        h.dirty = h.dirty or h.stamp ~= nil and h.stamp ~= f.stamp
        h.stamp, h.side, h.p, h.slant = f.stamp, side, p, slanted(f, p)
        local per, left = perRow(p), p.grow == "left"
        local wide, tall = p.size + (p.gap or 3), high(p.size, h.slant)
        h:SetSize(per * wide, math.max(1, p.rows or 1) * (tall + LINE) - LINE)
        M.Place(f, h, p, M.AuraPlace(f, key, d))
        local plans = M.AuraPlans(key, d, side)
        group(h, 1, plans[1] or { key == "buffs" and "HELPFUL" or "HARMFUL" })
        group(h, 2, plans[2])
        -- The icons fill the holder from its lower corner, to the right or to the left, rows upwards.
        local pt, F = left and "BOTTOMRIGHT" or "BOTTOMLEFT", AnchorUtil and AnchorUtil.FlowDirection
        if c.SetFlowLayoutAnchorPoint then c:SetFlowLayoutAnchorPoint(pt) end
        if F and c.SetFlowLayoutGrowthDirection then c:SetFlowLayoutGrowthDirection(left and F.Left or F.Right, F.Up) end
        if c.SetFlowLayoutMaximumLineSize then c:SetFlowLayoutMaximumLineSize(per * wide + 0.5) end
        -- From the middle: the game makes the container as wide as its icons, so a container that
        -- hangs by its middle keeps the row centred without BoroUI counting icons.
        if p.grow == "center" then pt = "BOTTOM" end
        c:ClearAllPoints()
        c:SetPoint(pt, h, pt, 0, 0)
    end
    M.AuraRestyle(h)
    c:SetUnit(unit)
    if broken[key] then return end  -- the game blocked the bind without an error (see `blocked`)
    if c.SetEnabled then c:SetEnabled(true) end
    h.bound = true
    h:SetShown(not f.nameOnly)
end

local function rest(h)
    if not h then return end
    h:Hide()
    if h.bound then
        h.bound = false
        local c = h.container
        if c.SetEnabled then pcall(c.SetEnabled, c, false) end
    end
end

-- A group could not be bound: it rests on every plate, and the chat says so once.
local function fail(key, why)
    if broken[key] then return end
    broken[key] = true
    for _, f in pairs(M.byUnit) do pcall(rest, f[key]) end
    ns.Debug.Print(L("Namensplaketten: Die Gruppe „%s“ ließ sich nicht an die Plakette binden und ist bis zum nächsten Neuladen aus.")
        :format(L(M.AURA_LABEL[key])) .. (why and (" (" .. tostring(why) .. ")") or ""))
end

-- A plate got its unit: every switched-on group is bound to it, the others rest.
function M.AurasBind(f, unit)
    local d = M.Design()
    for _, key in ipairs(M.AURA_GROUPS) do
        if broken[key] or not on(key, d) then
            rest(f[key])
        else
            binding = key
            local ok, err = pcall(bind, f, unit, key)
            binding = nil
            if not ok then fail(key, err) end
        end
    end
end

-- A frame goes back to the pool: its containers rest.
function M.AurasDrop(f)
    for _, key in ipairs(M.AURA_GROUPS) do rest(f[key]) end
end

-- The auras go with the bars: a plate that shows only a name has none.
function M.AurasMode(f)
    for _, key in ipairs(M.AURA_GROUPS) do
        local h = f[key]
        if h and h.bound then h:SetShown(not f.nameOnly and not broken[key]) end
    end
end

-- The game blocks a call without an error and only sends this event: seen while binding, it counts.
local function blocked(_, _, addon)
    if binding and addon == ADDON then fail(binding, "blocked") end
end
function M.AurasWatch()
    local d = M.Design()
    local any = d ~= nil and cfg().auras  -- the debuffs' switch counts even while their part is hidden
    for _, key in ipairs(M.AURA_GROUPS) do any = any or on(key, d) end
    if not any then return end
    ns.Events:Register("ADDON_ACTION_BLOCKED", M, blocked)
    ns.Events:Register("ADDON_ACTION_FORBIDDEN", M, blocked)
end
-- Is this group off after a failed bind; without a key: is any group.
function M.AurasBroken(key)
    if key then return broken[key] == true end
    return next(broken) ~= nil
end
function M._AurasReset()  -- tests
    wipe(broken)
    M._AuraLateReset()
end
