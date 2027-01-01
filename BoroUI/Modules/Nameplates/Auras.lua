local ADDON, ns = ...

-- Buffs and debuffs on BoroUI's nameplates (the small frames over units), in groups that each have
-- their own place: the player's debuffs, the enemy's buffs, crowd control and big defensives.
-- In a fight aura data is hidden from addons ("secret values"): Blizzard's AuraContainer reads it
-- and fills the icons, BoroUI only says which auras (filter words of the game) and gives the look.
-- Each switched-on group is one container per plate. A failed bind switches the groups off for the
-- session; it never costs a plate.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local L = ns.L

M.AURA_GROUPS = { "auras", "buffs", "cc", "defensive" }
M.AURA_FILTERS = {
    auras = { { "mine", "Nur meine" }, { "minecc", "Meine und Kontrollverlust" }, { "plate", "Wie Blizzards Plaketten" },
        { "all", "Alle" } },
    buffs = { { "important", "Wichtige" }, { "purge", "Bannbare oder stehlbare" }, { "all", "Alle" } },
}
M.AURA_GROW = ns.OwnFramesModule.AURA_GROW  -- to the right | to the left
M.AURA_FORMS = { { "design", "Wie das Design" }, { "square", "Gerade" }, { "slant", "Schräg" } }
M.AURA_SORTS = { { "time", "Nach Restzeit" }, { "name", "Nach Name" }, { "blizzard", "Wie Blizzard" } }
local NAMES = { "mine", "more" }  -- the groups inside one container
local LINE = 2                    -- px between two rows

local function cfg() return M.Config() end
local broken = false   -- a failure in this session: no more tries until the next reload
local binding = false  -- a bind is running; a "blocked action" of the game right now is its failure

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

-- Which auras a group shows: up to two { filter string, candidate marks } (one OR the other). A kind
-- that has a group of its own (crowd control, big defensives) is left out of the general group.
function M.AuraPlans(key, d)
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
        if s and (s == plan[1] or #out == 0) then out[#out + 1] = { s, plan[2] } end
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
    local left = p[key].grow == "left"
    local side = left and "RIGHT" or "LEFT"
    local y = at[4]
    if key == "cc" or key == "defensive" then  -- one row higher than debuffs and buffs
        y = y + math.max(on("auras", d) and high(p.auras.size, slanted(f, p.auras)) or 0,
            on("buffs", d) and high(p.buffs.size, slanted(f, p.buffs)) or 0) + M.PAD
    end
    if key == "cc" then return "BOTTOM", "TOP", 0, y end
    return "BOTTOM" .. side, "TOP" .. side, left and 0 or at[3], y
end

local function sortOf(p)
    local S = AuraContainerSortMethod
    if not S then return 0 end
    return p.sort == "name" and S.Name or p.sort == "blizzard" and S.Default or S.Expiration or 0
end

local function layoutOf(h, index)
    local p = h.p
    return { elementSpacing = p.gap or 3, lineSpacing = LINE, groupSpacing = p.gap or 3, layoutIndex = index,
        elementWidth = p.size, elementHeight = high(p.size, h.slant) }
end

-- The look of one icon, after the settings of its group (h.p).
local function style(b, h)
    -- The game can hand out a forbidden button (one an addon may not touch): it keeps the game's look.
    if type(b.IsForbidden) == "function" and b:IsForbidden() then return end
    local s, size, slant = h.p, h.p.size, h.slant
    b:SetSize(size, high(size, slant))
    local p = b.boro
    if not p then
        p = { plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 }) }
        p.icon = b:CreateTexture(nil, "ARTWORK")
        p.icon:SetPoint("TOPLEFT", 1, -1)
        p.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        b:SetIcon(p.icon)
        p.top = CreateFrame("Frame", nil, b)  -- the texts lie over the sweep
        p.top:SetAllPoints(b)
        p.time = p.top:CreateFontString(nil, "OVERLAY")
        p.time:SetPoint("BOTTOM", b, "BOTTOM", 0, -3)  -- on the lower edge of the icon
        p.time:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
        p.time:SetFont(Theme.display, 8, Theme:Flags("OUTLINE"))  -- a font first: the game writes into it at once
        p.count = p.top:CreateFontString(nil, "OVERLAY")
        p.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
        p.count:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
        p.count:SetFont(Theme.display, 8, Theme:Flags("OUTLINE"))
        b:EnableMouse(false)  -- clicks and the pointer go through to the plate
        b.boro = p
    end
    local auto = math.max(8, math.floor(size * 0.5))
    p.time:SetFont(Theme.display, (s.timeSize or 0) > 0 and s.timeSize or auto, Theme:Flags("OUTLINE"))
    p.count:SetFont(Theme.display, math.max(7, auto), Theme:Flags("OUTLINE"))
    -- Time left and stacks: the game writes them into the texts BoroUI hands over, or into none.
    if s.time ~= false then b:SetDurationText(p.time) else b:ClearDurationText() end
    p.time:SetShown(s.time ~= false)
    if s.count ~= false then b:SetApplicationCount(p.count) else b:ClearApplicationCount() end
    p.count:SetShown(s.count ~= false)
    -- The sweep: a dark wedge over the icon that the game turns with the time left.
    if s.swipe and not p.cooldown then
        p.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        p.cooldown:SetAllPoints(p.icon)
        p.cooldown:SetDrawEdge(false)
        p.cooldown:SetHideCountdownNumbers(true)
        p.cooldown:SetReverse(true)
        p.cooldown:SetSwipeColor(0, 0, 0, 0.6)
        p.top:SetFrameLevel(p.cooldown:GetFrameLevel() + 2)
    end
    if p.cooldown then
        if s.swipe then b:SetDurationCooldown(p.cooldown) else b:ClearDurationCooldown() end
        p.cooldown:SetShown(s.swipe and true or false)
    end
    ns.SlantIcon.Apply(b, p, size, slant, C.hairStrong, true)
    if not slant then ns.TexCoord(p.icon, 0.08, 0.92, 0.2, 0.8) end
end
M._AuraStyle = style  -- tests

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
            initializeFrame = function(b)
                h.buttons[#h.buttons + 1] = b
                ns.Debug.Guard("Nameplates", style, b, h)
            end,
            sortMethod = sortOf(p), candidateFilters = plan[2], maxFrameCount = p.max, layout = layoutOf(h, i),
        })
        return
    end
    c:SetAuraGroupEnabled(name, true)
    c:SetAuraGroupFilterString(name, plan[1])
    c:SetAuraGroupCandidateFilters(name, plan[2])
    c:SetAuraGroupMaxFrameCount(name, p.max)
    c:SetAuraGroupSortMethod(name, sortOf(p))
    c:SetAuraGroupLayout(name, layoutOf(h, i))
end

local function bind(f, unit, key)
    local d = M.Design()
    local p = d.parts[key]
    local h = f[key]
    if not h then
        h = CreateFrame("Frame", nil, f)
        h.buttons, h.has, h.key = {}, {}, key
        h.container = CreateFrame("AuraContainer", nil, h, "CustomAuraContainerTemplate")
        f[key] = h
    end
    local c = h.container
    if h.stamp ~= f.stamp then
        h.stamp, h.p, h.slant = f.stamp, p, slanted(f, p)
        local per, left = perRow(p), p.grow == "left"
        local wide, tall = p.size + (p.gap or 3), high(p.size, h.slant)
        h:SetSize(per * wide, math.max(1, p.rows or 1) * (tall + LINE) - LINE)
        M.Place(f, h, p, M.AuraPlace(f, key, d))
        local plans = M.AuraPlans(key, d)
        group(h, 1, plans[1] or { key == "buffs" and "HELPFUL" or "HARMFUL" })
        group(h, 2, plans[2])
        -- The icons fill the holder from its lower corner, to the right or to the left, rows upwards.
        local pt, F = left and "BOTTOMRIGHT" or "BOTTOMLEFT", AnchorUtil and AnchorUtil.FlowDirection
        if c.SetFlowLayoutAnchorPoint then c:SetFlowLayoutAnchorPoint(pt) end
        if F and c.SetFlowLayoutGrowthDirection then c:SetFlowLayoutGrowthDirection(left and F.Left or F.Right, F.Up) end
        if c.SetFlowLayoutMaximumLineSize then c:SetFlowLayoutMaximumLineSize(per * wide + 0.5) end
        c:ClearAllPoints()
        c:SetPoint(pt, h, pt, 0, 0)
        for _, b in ipairs(h.buttons) do style(b, h) end
    end
    c:SetUnit(unit)
    if broken then return end  -- the game blocked the bind without an error (see `blocked`)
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

local function fail(why)
    if broken then return end
    broken = true
    for _, f in pairs(M.byUnit) do
        for _, key in ipairs(M.AURA_GROUPS) do pcall(rest, f[key]) end
    end
    ns.Debug.Print(L("Namensplaketten: Die Auren ließen sich nicht an die Plakette binden und sind bis zum nächsten Neuladen aus.")
        .. (why and (" (" .. tostring(why) .. ")") or ""))
end

-- A plate got its unit: every switched-on group is bound to it, the others rest.
function M.AurasBind(f, unit)
    local d = M.Design()
    for _, key in ipairs(M.AURA_GROUPS) do
        if broken or not on(key, d) then
            rest(f[key])
        else
            binding = true
            local ok, err = pcall(bind, f, unit, key)
            binding = false
            if not ok then fail(err) end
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
        if h and h.bound then h:SetShown(not f.nameOnly and not broken) end
    end
end

-- The game blocks a call without an error and only sends this event: seen while binding, it counts.
local function blocked(_, _, addon)
    if binding and addon == ADDON then fail("blocked") end
end
function M.AurasWatch()
    if broken then return end
    local d = M.Design()
    local any = d ~= nil and cfg().auras  -- the debuffs' switch counts even while their part is hidden
    for _, key in ipairs(M.AURA_GROUPS) do any = any or on(key, d) end
    if not any then return end
    ns.Events:Register("ADDON_ACTION_BLOCKED", M, blocked)
    ns.Events:Register("ADDON_ACTION_FORBIDDEN", M, blocked)
end
function M.AurasBroken() return broken end
function M._AurasReset() broken = false end  -- tests
