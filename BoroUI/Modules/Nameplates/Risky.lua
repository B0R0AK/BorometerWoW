local ADDON, ns = ...

-- Three parts of BoroUI's nameplates (the small frames over units) that are still in test. Each has
-- its own switch and is off at first: the player's debuffs on the plate, a click area that fits the
-- drawn plate, and Blizzard's own extras (widgets) made visible again. None of them may ever cost a
-- plate: every call that could fail is caught, and the debuffs switch themselves off after a failure.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local L = ns.L

local function cfg() return M.Config() end

-- The player's debuffs --------------------------------------------------------------------------
-- In a fight aura data is hidden from addons: Blizzard's AuraContainer reads it and fills the icons,
-- BoroUI only gives them their look. Whether it may be bound to a plate in a fight is not known.
local broken = false   -- a failure in this session: no more tries until the next reload
local binding = false  -- a bind is running; a "blocked action" of the game right now is its failure

local function wanted()
    local d = M.Design()
    return not broken and cfg().auras and d ~= nil and d.parts.auras.show
end

-- A debuff icon is wider than high, so a row of them stays low over the plate. The slanted one of
-- the BoroStyle designs is a square: its picture is made for squares.
local function high(size, slant) return slant and size or math.floor(size * 0.72 + 0.5) end

local function style(b, size, slant)
    -- The game can hand out a forbidden button (one an addon may not touch): it keeps the game's look.
    if type(b.IsForbidden) == "function" and b:IsForbidden() then return end
    b:SetSize(size, high(size, slant))
    local p = b.boro
    if not p then
        p = { plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 }) }
        p.icon = b:CreateTexture(nil, "ARTWORK")
        p.icon:SetPoint("TOPLEFT", 1, -1)
        p.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        b:SetIcon(p.icon)
        p.time = b:CreateFontString(nil, "OVERLAY")
        p.time:SetPoint("BOTTOM", b, "BOTTOM", 0, -3)  -- on the lower edge of the icon
        p.time:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
        p.time:SetFont(Theme.display, 8, Theme:Flags("OUTLINE"))  -- a font first: the game writes into it at once
        b:SetDurationText(p.time)
        p.count = b:CreateFontString(nil, "OVERLAY")
        p.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
        p.count:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
        p.count:SetFont(Theme.display, 8, Theme:Flags("OUTLINE"))
        b:SetApplicationCount(p.count)
        b:EnableMouse(false)  -- clicks and the pointer go through to the plate
        b.boro = p
    end
    p.time:SetFont(Theme.display, math.max(8, math.floor(size * 0.5)), Theme:Flags("OUTLINE"))
    p.count:SetFont(Theme.display, math.max(7, math.floor(size * 0.5)), Theme:Flags("OUTLINE"))
    ns.SlantIcon.Apply(b, p, size, slant, C.hairStrong, true)
    if not slant then ns.TexCoord(p.icon, 0.08, 0.92, 0.2, 0.8) end
end

-- The holder and its container, once per frame of the pool.
local function build(f, p)
    local h = CreateFrame("Frame", nil, f)
    h.buttons, h.size, h.slant = {}, p.size, f.slant
    local c = CreateFrame("AuraContainer", nil, h, "CustomAuraContainerTemplate")
    h.container = c
    local sort = AuraContainerSortMethod
    c:AddAuraGroup("mine", "HARMFUL|PLAYER", {
        initializeFrame = function(b)
            h.buttons[#h.buttons + 1] = b
            ns.Debug.Guard("Nameplates", style, b, h.size, h.slant)
        end,
        sortMethod = sort and sort.Expiration or 0, maxFrameCount = p.max,
        layout = { elementSpacing = 3, lineSpacing = 2, elementWidth = p.size, elementHeight = high(p.size, f.slant) },
    })
    c:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
    return h
end

local function bind(f, unit)
    local d = M.Design()
    local p, at = d.parts.auras, f.at.auras
    local h = f.auras
    if not h then
        h = build(f, p)
        f.auras = h
    end
    local c = h.container
    if h.stamp ~= f.stamp then
        local slant = f.slant and true or false
        h.stamp, h.size, h.slant = f.stamp, p.size, slant
        h:SetSize(p.max * (p.size + 3), high(p.size, slant))
        M.Place(f, h, p, at[1], at[2], at[3], at[4])
        c:SetAuraGroupMaxFrameCount("mine", p.max)
        c:SetAuraGroupLayout("mine", { elementSpacing = 3, lineSpacing = 2, elementWidth = p.size, elementHeight = high(p.size, slant) })
        for _, b in ipairs(h.buttons) do style(b, p.size, slant) end
    end
    c:SetUnit(unit)
    if c.SetEnabled then c:SetEnabled(true) end
    h.bound = true
    h:SetShown(not f.nameOnly)
end

local function fail(why)
    if broken then return end
    broken = true
    for _, f in pairs(M.byUnit) do
        if f.auras then pcall(f.auras.Hide, f.auras) end
    end
    ns.Debug.Print(L("Namensplaketten: Deine Debuffs ließen sich nicht an die Plakette binden und sind bis zum nächsten Neuladen aus.")
        .. (why and (" (" .. tostring(why) .. ")") or ""))
end

-- A plate got its unit.
function M.AurasBind(f, unit)
    if not wanted() then
        if f.auras then f.auras:Hide() end
        return
    end
    binding = true
    local ok, err = pcall(bind, f, unit)
    binding = false
    if not ok then fail(err) elseif broken and f.auras then f.auras:Hide() end
end

-- A frame goes back to the pool: its container rests.
function M.AurasDrop(f)
    local h = f.auras
    if not (h and h.bound) then return end
    h.bound = false
    h:Hide()
    local c = h.container
    if c.SetEnabled then pcall(c.SetEnabled, c, false) end
end

-- The debuffs go with the bars: a plate that shows only a name has none.
function M.AurasMode(f)
    local h = f.auras
    if h and h.bound then h:SetShown(not f.nameOnly and not broken) end
end

-- The game blocks a call without an error and only sends this event: seen while binding, it counts.
local function blocked(_, _, addon)
    if binding and addon == ADDON then fail("blocked") end
end
function M.AurasWatch()
    if not cfg().auras or broken then return end
    ns.Events:Register("ADDON_ACTION_BLOCKED", M, blocked)
    ns.Events:Register("ADDON_ACTION_FORBIDDEN", M, blocked)
end
function M.AurasBroken() return broken end
function M._AurasReset() broken = false end  -- tests

-- A click area of BoroUI's own -------------------------------------------------------------------
-- Blizzard sets the area the mouse reacts to around its own (now invisible) bar. The game lets an
-- addon change it only at certain moments (CanChangeHitTestPoints): outside a fight, and in a fight
-- in the moment a plate gets its unit. Blizzard sets its own area again with every new unit.
local hits = setmetatable({}, { __mode = "k" })  -- plate -> { frame, saved, ours }

function M.HitTake(f, plate)
    if not (cfg().hitArea and f.at) or type(plate.CanChangeHitTestPoints) ~= "function" then return end
    local ok, can = pcall(plate.CanChangeHitTestPoints, plate)
    if not (ok and can == true) then return end
    local h = hits[plate] or { frame = CreateFrame("Frame", nil, plate) }
    hits[plate] = h
    local got, points = pcall(plate.GetHitTestPoints, plate)
    if not (got and type(points) == "table") then return end  -- nothing to give back later: hands off
    if not h.ours then h.saved = points end
    -- The area hangs on the plate itself, not on BoroUI's frame: that one goes back to the pool.
    local o, d, hit = cfg(), M.Design(), f.at.hit
    local w, high = f.fitted or d.width, d.height
    h.frame:SetScale(o.scale * (f.kindScale or 1))
    h.frame:SetSize(w + hit[1] + hit[3], high + hit[2] + hit[4])
    h.frame:ClearAllPoints()
    h.frame:SetPoint("CENTER", plate, "CENTER", f.at.shiftX + (hit[3] - hit[1]) / 2, o.offsetY + (hit[2] - hit[4]) / 2)
    h.ours = pcall(plate.SetAllHitTestPoints, plate, h.frame)
end

-- The plate goes back to Blizzard: its own area again, when the game allows the change right now.
-- If not, BoroUI's area stays where the plate was drawn until Blizzard sets its own with the next unit.
function M.HitGive(plate)
    local h = plate and hits[plate]
    if not (h and h.ours) then return end
    local ok, can = pcall(plate.CanChangeHitTestPoints, plate)
    if ok and can == true and pcall(plate.SetHitTestPoints, plate, h.saved) then h.ours, h.saved = false, nil end
end
function M.HitOf(plate) return hits[plate] end  -- tests

-- Blizzard's extras ------------------------------------------------------------------------------
-- BoroUI makes Blizzard's frame invisible by its alpha (how see-through it is). Two of its children
-- may ignore that alpha and show again: the widgets (quest bars at enemies) and the soft target icon.
local EXTRAS = { "WidgetContainer", "SoftTargetFrame" }
local lit = setmetatable({}, { __mode = "k" })

function M.WidgetsShow(theirs)
    if not cfg().widgets then return end
    for _, key in ipairs(EXTRAS) do
        local w = theirs[key]
        if type(w) == "table" and type(w.SetIgnoreParentAlpha) == "function" and pcall(w.SetIgnoreParentAlpha, w, true) then
            lit[w] = true
        end
    end
end
function M.WidgetsBack(theirs)
    for _, key in ipairs(EXTRAS) do
        local w = theirs[key]
        if type(w) == "table" and lit[w] then
            lit[w] = nil
            pcall(w.SetIgnoreParentAlpha, w, false)
        end
    end
end
