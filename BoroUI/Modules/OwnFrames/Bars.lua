local _, ns = ...

-- Extra bars on the unit frames: second power bar (values may be secret: straight into the bar)
-- and up to three buff timer bars (Blizzard AuraContainer with one spell). Reads no aura data.
-- Built and changed out of combat (ns.Combat:Defer).
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

OF.BAR_ELEMENTS = {
    { key = "power2", label = "Zweite Kraft" },
    { key = "buffbar", label = "Buff-Zeitleiste 1" },
    { key = "buffbar2", label = "Buff-Zeitleiste 2" },
    { key = "buffbar3", label = "Buff-Zeitleiste 3" },
}
-- Up to three buff timer bars per frame.
OF.BUFFBARS = { buffbar = 1, buffbar2 = 2, buffbar3 = 3 }
local BUFF_KEYS = { "buffbar", "buffbar2", "buffbar3" }
OF.POWER2_TYPES = { { "mana", "Mana" }, { "class", "Klassenressource" } }
-- Colour of a bar or tint: a named one or the free colour.
function OF.EntryColor(e, default)
    if type(e) == "table" and e.color == "custom" and type(e.rgb) == "table" then return e.rgb end
    return (OF.FIXED and OF.FIXED[(type(e) == "table" and e.color) or default]) or C.info
end
OF.BUFFBAR_KINDS = { { "buff", "Buff" }, { "debuff", "Debuff" } }
OF.BUFFBAR_COLORS = { { "frost", "Frost" }, { "jade", "Jade" }, { "crimson", "Rot" }, { "smoke", "Rauch" },
    { "gold", "Gold" } }

local PT = Enum and Enum.PowerType or {}
local TOKEN = { [PT.Mana or 0] = "MANA", [PT.ComboPoints or 4] = "COMBO_POINTS", [PT.Runes or 5] = "RUNES",
    [PT.SoulShards or 7] = "SOUL_SHARDS", [PT.HolyPower or 9] = "HOLY_POWER", [PT.Chi or 12] = "CHI",
    [PT.ArcaneCharges or 16] = "ARCANE_CHARGES", [PT.Essence or 19] = "ESSENCE" }
local CLASS_POWER = { ROGUE = PT.ComboPoints, DRUID = PT.ComboPoints, PALADIN = PT.HolyPower,
    WARLOCK = PT.SoulShards, MONK = PT.Chi, MAGE = PT.ArcaneCharges, EVOKER = PT.Essence,
    DEATHKNIGHT = PT.Runes }

-- Default place and size: under the frame, as wide as it.
function OF.BarDefault(key, w, h)
    if key == "power2" then return 0, -(h + 1), w, 4 end
    if key == "altpower" then return 0, -(h + 6), w, 6 end
    local i = OF.BUFFBARS[key] or 1
    return 0, -(h + 6 + (i - 1) * 14), w, 12
end

local function entryOf(o, key)
    local els = type(o.elements) == "table" and o.elements or nil
    return els and els[key]
end

local function placeBar(f, region, e, key, o)
    local w, h = f:GetWidth() or o.width, f:GetHeight() or o.health
    local x, y, bw, bh = OF.BarDefault(key, w, h)
    if e.x then x, y = e.x, e.y end
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
    region:SetSize(e.w or bw, e.h or bh)
    return e.w or bw, e.h or bh
end

-- Power type of the second bar for a unit, or nil.
local function power2Type(u, e)
    if e.ptype == "class" then
        local _, file = UnitClass(u)
        return plain(file) and CLASS_POWER[file] or nil
    end
    return PT.Mana or 0
end

local function lane(parent)
    local t = parent:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints(parent)
    t:SetColorTexture(C.comb[1], C.comb[2], C.comb[3], 1)
    return t
end

function OF.BuildBars(f)
    local b = CreateFrame("StatusBar", nil, f)
    b:SetFrameLevel(f:GetFrameLevel() + 3)
    b:SetStatusBarTexture(Theme.bar)
    b.lane = lane(b)
    b.plate = Theme:Plate(b, { radius = 0, fill = C.pitch, alpha = 0, ring = C.hairStrong, inset = -1 })
    b:Hide()
    f.power2 = b
end

-- Buff timer bar: holder, container and the button look.
local function styleButton(holder, btn)
    if btn.bmBar then return end
    local e = holder.entry
    btn.bmLane = lane(btn)
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT")
    icon:SetPoint("BOTTOMLEFT")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn:SetIcon(icon)
    local bar = CreateFrame("StatusBar", nil, btn)
    bar:SetPoint("TOPRIGHT")
    bar:SetPoint("BOTTOMRIGHT")
    bar:SetStatusBarTexture(Theme.bar)
    local direction = Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime
    btn:SetDurationBar(bar, direction and { direction = direction } or nil)
    -- Fonts first: Blizzard writes into the strings at once.
    local name = bar:CreateFontString(nil, "OVERLAY")
    name:SetFont(Theme.bodyBold, 10, Theme:Flags("OUTLINE"))
    name:SetPoint("LEFT", bar, "LEFT", 4, 0)
    name:SetPoint("RIGHT", bar, "RIGHT", -30, 0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    name:SetTextColor(C.text[1], C.text[2], C.text[3])
    if type(btn.SetSpellName) == "function" then btn:SetSpellName(name) end
    if ns.SpellIDs then ns.SpellIDs.WatchAuraButton(btn, name) end  -- aura ID on hover
    local time = bar:CreateFontString(nil, "OVERLAY")
    time:SetFont(Theme.display, 10, Theme:Flags("OUTLINE"))
    time:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    time:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    btn:SetDurationText(time)
    btn.bmBar, btn.bmIcon, btn.bmName, btn.bmTime = bar, icon, name, time
    holder.buttons[#holder.buttons + 1] = btn
    if e then holder.restyle(btn) end
end

-- All ranks of a spell: every rank has its own ID. Found by name in a background scan
-- out of combat, kept in the entry as e.spells.
local SCAN_STEP = 20000
OF.SCAN_MAX = 1400000  -- highest spell ID scanned (tests lower it)
-- One shared scan for all waiting spells, about 3 ms per step; results cached per client build.
local waiting = {}  -- name -> { id, found, entries }
local scanning, scanPos = false, 1
local function nameOf(id)
    local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
    if n == nil and GetSpellInfo then n = GetSpellInfo(id) end
    return (type(n) == "string" and not ns.IsSecret(n)) and n or nil
end

local function rankCache()
    local db = BorometerDB
    if type(db) ~= "table" then return nil end
    local build = GetBuildInfo and select(4, GetBuildInfo()) or 0
    if type(db.rankCache) ~= "table" or db.rankCache.build ~= build then db.rankCache = { build = build, ids = {} } end
    return db.rankCache.ids
end

local function finishScan()
    local cache = rankCache()
    for _, w in pairs(waiting) do
        if cache then cache[w.id] = w.found end
        for _, e in ipairs(w.entries) do e.spells, e.spellsOf = w.found, e.spell end
    end
    wipe(waiting)
    scanning = false
    if OF.Apply then OF:Apply() end
end

local function scanStep()
    if InCombatLockdown() then ns.Scheduler:After(1, scanStep) return end
    local clock = debugprofilestop
    local t0 = clock and clock()
    local last = math.min(OF.SCAN_MAX, scanPos + SCAN_STEP - 1)
    local sid = scanPos
    while sid <= last do
        local n = nameOf(sid)
        local w = n and waiting[n]
        if w and sid ~= w.id then w.found[#w.found + 1] = sid end
        sid = sid + 1
        if clock and sid % 500 == 0 and clock() - t0 > 3 then break end
    end
    scanPos = sid
    if scanPos <= OF.SCAN_MAX then ns.Scheduler:After(0, scanStep) return end
    finishScan()
end

function OF.ScanRanks(e)
    local id = e.spell
    if type(id) ~= "number" then return end
    if type(e.spells) == "table" and e.spellsOf == id then return end
    local cache = rankCache()
    if cache and cache[id] then
        e.spells, e.spellsOf = cache[id], id
        return
    end
    local name = nameOf(id)
    if not name then return end
    local w = waiting[name]
    if w then
        for _, x in ipairs(w.entries) do if x == e then return end end
        w.entries[#w.entries + 1] = e
    else
        waiting[name] = { id = id, found = { id }, entries = { e } }
    end
    -- A name added during a scan: start over.
    scanPos = 1
    if not scanning then
        scanning = true
        ns.Scheduler:After(0, scanStep)
    end
end

-- Spell IDs a filter takes: known ranks, else the typed ID. Without a spell: empty set.
function OF.SpellSet(e)
    if type(e) ~= "table" or e.spell == nil then return {} end
    local set = { [e.spell] = true }
    if type(e.spells) == "table" and e.spellsOf == e.spell then
        for _, sid in ipairs(e.spells) do set[sid] = true end
    else
        OF.ScanRanks(e)
    end
    return set
end

-- Test mode (/boro bars test): which part of the filter is dropped.
OF.buffTestMode = nil
-- Friendly frames (AuraElements.lua reads the list).
local FRIENDLY = { player = true, pet = true, partyself = true, party1 = true, party2 = true, party3 = true, party4 = true }
OF.FRIENDLY_FRAMES = FRIENDLY
-- A debuff on a friendly unit: Blizzard tests the spell only for auras it marks as never secret
-- and rejects every other aura while a spell list is set (Blizzard_AuraContainerUtil.lua). In the
-- game (04.12.2026) a list for Weakened Soul left the party bar empty, so there the bar falls
-- back to "the player's debuffs", narrowed by the longest duration.
-- loose (the frame tint, BuffTint.lua): on a friendly frame any debuff of the player counts.
-- May the bar filter by its spell on this frame? Debuffs on friendly units only for spells
-- Blizzard lists as never secret; with a list set every other debuff would be rejected there.
local function spellAllowed(e, frameKey)
    if e.kind ~= "debuff" or not (frameKey and FRIENDLY[frameKey]) then return true end
    local fn = type(C_Secrets) == "table" and C_Secrets.GetSpellAuraSecrecy
    local never = Enum and Enum.SecrecyLevel and Enum.SecrecyLevel.NeverSecret
    if type(fn) ~= "function" or never == nil then return false end
    local ok, level = pcall(fn, e.spell)
    return ok and plain(level) and level == never
end
OF.BuffSpellAllowed = spellAllowed

-- e.maxDur: only auras that run at most this long (an allowed filter on every unit; it tells
-- two debuffs of the player apart where the spell may not be asked).
local function withDuration(c, e)
    local d = tonumber(e.maxDur)
    if d and d > 0 then c.maxDuration = d end
    return c
end

local function candidates(e, frameKey, loose)
    local m = OF.buffTestMode
    if m == "all" then return nil end
    if type(e.spell) ~= "number" or (loose and e.kind == "debuff" and frameKey and FRIENDLY[frameKey]) then
        return { isFromPlayerOrPlayerPet = true }
    end
    if not spellAllowed(e, frameKey) then
        local c = {}
        if e.mine ~= false then c.isFromPlayerOrPlayerPet = true end
        return withDuration(c, e)
    end
    local c = { includeSpellIDs = OF.SpellSet(e) }
    if e.mine ~= false then c.isFromPlayerOrPlayerPet = true end
    if m == "spell" then c.isFromPlayerOrPlayerPet = nil end
    if m == "mine" then c = { isFromPlayerOrPlayerPet = true } end
    return withDuration(c, e)
end
OF.BuffCandidates = candidates

local function buffHolder(f, e, key)
    f.buffbars = f.buffbars or {}
    local h = f.buffbars[key]
    if h then return h end
    h = CreateFrame("Frame", nil, f)
    h:SetFrameLevel(f:GetFrameLevel() + 3)
    h.buttons = {}
    h.entry = e
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, h, "CustomAuraContainerTemplate")
    if not ok or not c then return nil end
    h.container = c
    h.restyle = function(btn)
        local en = h.entry
        local bh = h:GetHeight() or 12
        -- Blizzard does not size the buttons (0x0 otherwise).
        btn:SetSize(h:GetWidth() or 100, bh)
        local showIcon = en.icon ~= false
        btn.bmIcon:SetWidth(bh)
        btn.bmIcon:SetShown(showIcon)
        btn.bmBar:SetPoint("TOPLEFT", btn, "TOPLEFT", showIcon and (bh + 1) or 0, 0)
        btn.bmBar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", showIcon and (bh + 1) or 0, 0)
        local col = OF.EntryColor(en, "frost")
        btn.bmBar:SetStatusBarColor(col[1], col[2], col[3])
        local fs = math.max(8, math.min(14, bh - 2))
        btn.bmName:SetFont(Theme.bodyBold, fs, Theme:Flags("OUTLINE"))
        btn.bmTime:SetFont(Theme.display, fs, Theme:Flags("OUTLINE"))
        -- Name and time hidden by alpha: Blizzard owns their shown state.
        local showName, showTime = en.name ~= false, en.time ~= false
        btn.bmName:SetAlpha(showName and 1 or 0)
        btn.bmTime:SetAlpha(showTime and 1 or 0)
        btn.bmTime:ClearAllPoints()
        if showName then
            btn.bmTime:SetPoint("RIGHT", btn.bmBar, "RIGHT", -4, 0)
        else
            btn.bmTime:SetPoint("CENTER", btn.bmBar, "CENTER", 0, 0)
        end
    end
    c:SetUnit(f.unit)
    h.unit = f.unit
    local S = AuraContainerSortMethod
    c:AddAuraGroup("buffbar", e.kind == "debuff" and "HARMFUL" or "HELPFUL", {
        initializeFrame = function(btn) ns.Debug.Guard("Bars", styleButton, h, btn) end,
        sortMethod = S and (S.Expiration or S.UnitFrameDebuff) or 0,
        candidateFilters = candidates(e, f.key),
        maxFrameCount = 1,
        layout = { elementSpacing = 0, lineSpacing = 0, elementWidth = 100, elementHeight = 12 },
    })
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
    if c.SetFlowLayoutAnchorPoint then c:SetFlowLayoutAnchorPoint("TOPLEFT") end
    f.buffbars[key] = h
    h.key = key
    if key == "buffbar" then f.buffbar = h end
    return h
end

function OF.LayoutBars(f, o)
    -- Second power bar.
    local b, e = f.power2, entryOf(o, "power2")
    if b then
        if type(e) == "table" and e.show then
            placeBar(f, b, e, "power2", o)
            local tex = ns.Look and ns.Look.BarPath and ns.Look:BarPath(ns.Config:Get("ownframes").barTexture) or Theme.bar
            b:SetStatusBarTexture(tex)
            b.wanted = true
        else
            b.wanted = false
            b:Hide()
        end
    end
    -- Buff timer bars (each needs a spell).
    for _, key in ipairs(BUFF_KEYS) do
        local eb = entryOf(o, key)
        local want = type(eb) == "table" and eb.show and (type(eb.spell) == "number" or eb.kind == "debuff")
        local h = f.buffbars and f.buffbars[key]
        if want then
            h = buffHolder(f, eb, key)
            if h then
                h.entry = eb
                local bw, bh = placeBar(f, h, eb, key, o)
                local c = h.container
                pcall(c.SetAuraGroupFilterString, c, "buffbar", eb.kind == "debuff" and "HARMFUL" or "HELPFUL")
                pcall(c.SetAuraGroupCandidateFilters, c, "buffbar", candidates(eb, f.key))
                pcall(c.SetAuraGroupLayout, c, "buffbar", { elementSpacing = 0, lineSpacing = 0, elementWidth = bw, elementHeight = bh })
                for _, btn in ipairs(h.buttons) do ns.Debug.Guard("Bars", h.restyle, btn) end
                h:Show()
            end
        elseif h then
            h:Hide()
        end
    end
end

-- Values of the second power bar; buff bars follow a new unit by a container refresh.
function OF.UpdateBars(f, kind)
    local b = f.power2
    if b and b.wanted then
        local o = OF.FrameConfig(f.key)
        local e = entryOf(o, "power2")
        local u = f.unit
        local pt = e and power2Type(u, e)
        local main = UnitPowerType(u)
        local max = pt and UnitPowerMax(u, pt)
        -- Hidden when it repeats the main bar or the unit has none (plain values only).
        local show = pt ~= nil and not (plain(main) and main == pt) and not (plain(max) and max <= 0)
        if show then
            b:SetMinMaxValues(0, max)
            b:SetValue(UnitPower(u, pt))
            local tok = TOKEN[pt]
            local c = (tok and PowerBarColor and PowerBarColor[tok]) or nil
            if c and c.r then b:SetStatusBarColor(c.r, c.g, c.b) else b:SetStatusBarColor(C.info[1], C.info[2], C.info[3]) end
        end
        b:SetShown(show)
    end
    if kind == "power" or not f.buffbars then return end
    for _, h in pairs(f.buffbars) do
        if h:IsShown() then
            local c = h.container
            if h.unit ~= f.unit and not InCombatLockdown() then
                c:SetUnit(f.unit)
                h.unit = f.unit
            end
            pcall(c.UpdateAllAuras, c)
        end
    end
end

-- Spell from typed text: an ID or a known name.
OF.NAME_UNITS = { "player", "target", "focus", "pet", "party1", "party2", "party3", "party4" }
function OF.ResolveSpell(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    local id = tonumber(text)
    if id then return math.floor(id) end
    if text == "" then return nil end
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(text)
    if type(info) == "table" and plain(info.spellID) then return info.spellID end
    -- The game knows names only of the player's own spells; an effect like Weakened Soul is
    -- found while it is on one of these units.
    local byName = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if type(byName) ~= "function" then return nil end
    for i = 1, #OF.NAME_UNITS do
        for j = 1, 2 do
            local ok, aura = pcall(byName, OF.NAME_UNITS[i], text, j == 1 and "HARMFUL" or "HELPFUL")
            if ok and plain(aura) and type(aura) == "table" and plain(aura.spellId) and type(aura.spellId) == "number" then
                return aura.spellId
            end
        end
    end
    return nil
end

function OF.SpellLabel(id)
    if type(id) ~= "number" then return "" end
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
    if type(info) == "table" and plain(info.name) then return ("%s (%d)"):format(info.name, id) end
    return tostring(id)
end

-- Element register: second power bar and buff timer bars.
OF.Elements:Register({ name = "bars", live = true, order = 110, buildOrder = 40, layoutOrder = 50, build = OF.BuildBars,
    layout = OF.LayoutBars, update = function(f) OF.UpdateBars(f, "other") end })

-- /boro perf site.
ns.Perf:Site("Auren", "Zeitleisten-Knopf", function() return styleButton end, function(fn) styleButton = fn end)
