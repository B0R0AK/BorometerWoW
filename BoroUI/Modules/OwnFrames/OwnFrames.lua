local _, ns = ...
local L = ns.L

-- BoroUI's own unit frames (SecureUnitButtonTemplate; target, tot, focus via RegisterUnitWatch).
-- Health and power can be secret in combat: values go straight into the bars, texts are
-- only formatted; nothing is compared or computed. Class and reaction: issecretvalue first.
-- Blizzard's frames are disabled out of combat at login; switching needs a /reload.
local M = ns:NewModule("OwnFrames")
ns.OwnFramesModule = M
local Theme = ns.Theme
local C = Theme.color

local UNITS = {
    { key = "player", unit = "player", label = "Spieler", pos = { "CENTER", "CENTER", -280, -180 } },
    { key = "target", unit = "target", label = "Ziel", pos = { "CENTER", "CENTER", 280, -180 } },
    { key = "tot", unit = "targettarget", label = "Ziel des Ziels", pos = { "CENTER", "CENTER", 470, -180 } },
    { key = "focus", unit = "focus", label = "Fokus", pos = { "CENTER", "CENTER", 280, -80 } },
    -- Pet, party 1-4, boss 1-5; party and boss hang in a column under one anchor each.
    { key = "pet", unit = "pet", label = "Begleiter", pos = { "CENTER", "CENTER", -280, -240 }, group = "pet" },
}
-- The party column holds five: the player first (only while in a group), then party1-4.
UNITS[#UNITS + 1] = { key = "partyself", unit = "player", label = "Gruppe: ich", group = "party", index = 1, self = true }
for i = 1, 4 do
    UNITS[#UNITS + 1] = { key = "party" .. i, unit = "party" .. i, label = "Gruppe " .. i, group = "party", index = i + 1 }
end
for i = 1, 5 do
    UNITS[#UNITS + 1] = { key = "boss" .. i, unit = "boss" .. i, label = "Boss " .. i, group = "boss", index = i }
end
M.UNITS = UNITS
local GROUP_POS = { party = { "LEFT", "LEFT", 40, 80 }, boss = { "RIGHT", "RIGHT", -260, 120 } }

local function frameDefaults(key)
    -- Raid tiers: tiles.
    if key:find("^raid") then
        -- The health text stays on: it also says "Tot", "Geist" and "Offline".
        return { width = 84, health = 40, power = 4, showName = true, showHealth = true, showLevel = false,
            showPower = false, textSize = 0, layout = "tile", orient = "columns", perLine = 8, gap = 3, groupGap = 8,
            sort = "index" }
    end
    local small = key == "tot" or key == "pet"
    local mid = key:find("^party") or key:find("^boss")
    -- Texts per frame; textSize 0 = auto.
    return { width = small and 170 or (mid and 180 or 230), health = small and 18 or (mid and 22 or 24),
        power = (key == "tot") and 0 or (small and 4 or (mid and 5 or 6)),
        showName = true, showHealth = not small, showLevel = not small and not mid, showPower = false,
        textSize = 0, layout = "split" }
end
local defaults = { enabled = true, text = "percent", classColor = true, style = "flat", frames = {},
    -- With the style "poster": blade ("Plakat 1", a strong bar) | number ("Plakat 2", a thin line under the number).
    posterForm = "blade",
    -- Colours: health class | reaction | fixed | gradient; lane comb | pitch | loss; power type | accent.
    colorMode = nil, fixedColor = "jade", lane = "comb", powerColor = "type", barTexture = "brushed",
    -- A soft shadow under single frames and the portrait ring.
    shadow = true,
    -- Class colours on health darkened like the damage meter's rows (bright classes only).
    classMuted = false,
    -- Name colour: text | class.
    nameColor = "text",
    -- Textures and colours of shield, heal absorb, incoming heals; colours { r, g, b } or nil.
    shieldTexture = "flat", shieldStripes = true, shieldAlpha = 0.7, healAbsorbTexture = "flat",
    healTexture = "flat", laneTexture = "flat",
    pet = true, party = true, partyInRaid = false, partySelf = true, partyAlways = false, boss = true, groupGap = 8,
    -- Party style: list | tiles, direction, tiles per line.
    partyStyle = "list", partyDir = "horizontal", partyPerRow = 5,
    -- Heal prediction.
    healPrediction = true, crest = true, restGlow = true,
    -- Threat edge in Blizzard's threat colours.
    threat = true,
    -- The threat edge breathes slowly.
    threatPulse = true,
    -- Threat edge on enemy frames (the player's threat); off by default.
    threatEnemy = false,
    -- Tooltip, status text and icons, target and hover edge, class resources.
    tooltip = true, tooltipCombat = true, statusText = true, statusAway = false, statusIcons = true, targetBorder = true, hover = true,
    classPower = true, classPowerPos = "below", comboAt = "segments",  -- combo points at the target's ring: segments | dots | row (at the player) | target (a row under the target)
   
    -- Mana cost preview on the player's power bar while casting (ManaCost.lua).
    manaCost = true,
    -- Health and power glide to a new value; a light at the end of the player's power fill (PowerSpark.lua).
    smoothFill = true, powerSpark = true,
    -- Cast bars (CastBar.lua, CastLayout.lua).
    cast = { player = true, target = true, focus = true, pet = false, boss = true, hideBlizzardPlayer = true,
        shared = true, flash = true, ticks = true, tickSpells = {}, layouts = {}, colors = {},
        place = {
            player = { mode = "attached", side = "below", gap = 3, width = 230 },
            target = { mode = "attached", side = "below", gap = 3, width = 230 },
            focus = { mode = "attached", side = "below", gap = 3, width = 230 },
            pet = { mode = "attached", side = "below", gap = 3, width = 130 },
            boss = { mode = "attached", side = "below", gap = 3, width = 180 },
        } },
    -- Auras under target and focus (Blizzard's adopted container).
    auras = { target = true, focus = true, size = 22 },
    -- Symbols of BoroUI's own aura blocks: square | slant (SlantIcon.lua).
    auraShape = "square",
    -- Raid frames (Raid.lua): tiers, a place per tier or one for all.
    raid = { enabled = true, inParty = false, samePlace = false, previewCount = 0,
        groups = { true, true, true, true, true, true, true, true } } }
for _, u in ipairs(UNITS) do defaults.frames[u.key] = frameDefaults(u.key) end
ns.Config:Register("ownframes", defaults)
-- Usual height of a setting's power bar.
function M.PowerDefault(key) return frameDefaults(key).power end

local function cfg() return ns.Config:Get("ownframes") end
-- The old switch classColor decides until a colour mode is chosen.
local function colorMode()
    local o = cfg()
    return o.colorMode or (o.classColor and "class" or "reaction")
end
M.ColorMode = colorMode
-- Party 1-4 share one setting, boss 1-5 another. Key, defaults and merge once per setting
-- table; Apply merges again.
local NORM, DEFAULTS = {}, {}
local merged = setmetatable({}, { __mode = "k" })
-- Raid members read the setting of the tier in use.
local MEMBER, raidTier = {}, "raid20"
function M.SetRaidTier(id) raidTier = id end
function M.RaidTier() return raidTier end
function M.IsRaidMember(key) return MEMBER[key] == true end
-- Frames of group members.
function M.IsGroupKey(key) return key:find("^party") ~= nil or key:find("^raid") ~= nil end
function M.FrameConfig(key)
    local k = MEMBER[key] and raidTier or NORM[key]
    if not k then
        k = key:find("^party") and "party" or (key:find("^boss") and "boss" or key)
        NORM[key] = k
    end
    local f = cfg().frames
    local t = f[k]
    if t and merged[t] then return t end
    DEFAULTS[k] = DEFAULTS[k] or frameDefaults(k)
    if not t then
        t = {}
        f[k] = t
    end
    for dk, v in pairs(DEFAULTS[k]) do if t[dk] == nil then t[dk] = v end end
    -- Once: small frames on the old default width take the new one.
    if (k == "tot" or k == "pet") and not t.wide170 then
        if t.width == 130 then t.width = 170 end
        t.wide170 = true
    end
    -- Once: default boss debuffs (BossAuras.lua).
    if k == "boss" and M.SeedBossAuras then M.SeedBossAuras(t) end
    -- Once: group and raid aura elements from the old settings (GroupAuras.lua).
    if (k == "party" or k:find("^raid")) and M.SeedGroupAuras then M.SeedGroupAuras(t, k ~= "party") end
    merged[t] = true
    return t
end
local function remerge() wipe(merged) end

local frames = {}
local syncThreatEvents, markThreat  -- below, with Apply
local preview = false  -- preview mode
local plain = ns.IsPlain
-- Element register (Elements.lua).
local El = ns.OwnFrameElements
M.Elements = El

-- Fixed health colours.
local FIXED = { jade = C.pos, gold = C.gold, frost = C.info, crimson = C.neg, smoke = Theme.seriesRest, dark = C.ridge }
M.FIXED = FIXED
local CLASS_RGB = { [true] = {}, [false] = {} }  -- muted or not -> class -> colour
-- The damage meter's limit for the brightness of a row (Entries.lua, lightCap).
local CLASS_CAP = 0.55
local BONE = { r = 0.93, g = 0.89, b = 0.80 }
-- A frame's own health colour before the one for all.
local function frameMode(key)
    local o = key and M.FrameConfig(key)
    return (o and o.colorMode) or colorMode()
end
M.FrameColorMode = frameMode
-- A player's class colour; nil for everybody else.
local function classColor(unit)
    local isPlayer = UnitIsPlayer(unit)
    if not (plain(isPlayer) and isPlayer) then return nil end
    local _, class = UnitClass(unit)
    if not (plain(class) and class) then return nil end
    -- One table per class.
    local muted = cfg().classMuted and true or false
    local t = CLASS_RGB[muted][class]
    if t then return t end
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not c then return nil end
    -- Pure white (priest) reads as an empty bar: a warm bone white instead.
    if c.r > 0.95 and c.g > 0.95 and c.b > 0.95 then c = BONE end
    local lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
    local k = muted and lum > CLASS_CAP and CLASS_CAP / lum or 1
    t = { c.r * k, c.g * k, c.b * k }
    CLASS_RGB[muted][class] = t
    return t
end
local function healthColor(unit, key)
    local mode = frameMode(key)
    if mode == "fixed" then
        local o = key and M.FrameConfig(key)
        return FIXED[(o and o.fixedColor) or cfg().fixedColor] or C.pos
    end
    if mode == "class" then
        local c = classColor(unit)
        if c then return c end
    end
    local r = UnitReaction(unit, "player")
    -- The player towards themselves: friendly green.
    if not ns.IsSecret(r) and r == nil and UnitIsUnit and plain(UnitIsUnit(unit, "player")) and UnitIsUnit(unit, "player") then return C.pos end
    if plain(r) then
        if r <= 3 then return C.neg elseif r == 4 then return C.amber end
        return C.pos
    end
    return Theme.seriesRest
end

M._healthColor = healthColor  -- tests, DesignerStage.lua

local powerCache = {}  -- Blizzard's colour of the other power types, kept once per type
local function powerColor(unit)
    local _, token = UnitPowerType(unit)
    if plain(token) then
        local own = Theme.power[token] or powerCache[token]
        if own then return own end
        local c = PowerBarColor and PowerBarColor[token]
        if c and c.r then
            local t = { c.r, c.g, c.b }
            powerCache[token] = t
            return t
        end
    end
    return Theme.seriesRest
end
M.PowerColor = powerColor

-- The power bar's own look on one frame (elements.powerbar, DesignerPower.lua): color, rgb, texture,
-- width (percent), align, gap. A missing field means: as for all frames.
local NO_ENTRY = {}
function M.PowerEntry(o)
    local e = type(o.elements) == "table" and o.elements.powerbar
    return type(e) == "table" and e or NO_ENTRY
end
-- Pets and bosses have no class.
function M.HasClass(key) return key ~= "pet" and not key:find("^boss") end
function M.PowerBarColor(unit, key)
    local e = M.PowerEntry(M.FrameConfig(key))
    local mode = e.color or cfg().powerColor
    if mode == "accent" then return C.amber end
    if mode == "custom" and type(e.rgb) == "table" then return e.rgb end
    return FIXED[mode] or mode == "class" and M.HasClass(key) and classColor(unit) or powerColor(unit)
end

-- Absorbs and heal prediction: one call of Blizzard's calculator per event. Amounts may be
-- secret: they go straight into status bars chained on their fill textures (health ->
-- own heals -> others' heals -> shield). The secret "clamped" flag shows the overflow
-- through SetAlphaFromBoolean. setMax: also set the health maximum. healthOnly: only the
-- health changed, so the total shield (it has its own event) is not read again.
local function updatePrediction(f, setMax, healthOnly)
    local a = f.absorb
    if not a then return end
    local u = f.unit
    local calc = f.calc
    if setMax then
        local max = UnitHealthMax(u)
        a:SetMinMaxValues(0, max)
        if calc and UnitGetDetailedHealPrediction then
            f.myHeal:SetMinMaxValues(0, max)
            f.otherHeal:SetMinMaxValues(0, max)
            f.healAbsorb:SetMinMaxValues(0, max)
            f.overAbsorb:SetMinMaxValues(0, max)
        end
    end
    if calc and UnitGetDetailedHealPrediction then
        UnitGetDetailedHealPrediction(u, "player", calc)
        if f.predict then
            local _, mine, others = calc:GetIncomingHeals()
            f.myHeal:SetValue(mine or 0)
            f.otherHeal:SetValue(others or 0)
            local eaten = calc:GetHealAbsorbs()
            f.healAbsorb:SetValue(eaten or 0)
        end
        local amount, clamped = calc:GetDamageAbsorbs()
        a:SetValue(amount or 0)
        if not healthOnly then f.overAbsorb:SetValue(UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(u) or 0) end
        if ns.IsSecret(clamped) or clamped ~= nil then
            f.overAbsorb:SetAlphaFromBoolean(clamped, 1, 0)
            f.overEdge:SetAlphaFromBoolean(clamped, 1, 0)
        end
    elseif not healthOnly then
        a:SetValue(UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(u) or 0)
    end
end

-- The game itself moves a bar to its new value; also allowed for secret values.
local EASE = Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
-- What the health events need from the settings, kept on the frame.
local function readModes(f)
    f.textMode = M.FrameConfig(f.key).text or cfg().text
    f.gradient = frameMode(f.key) == "gradient"
    f.glide = cfg().smoothFill ~= false and EASE or nil
end

-- Design "Plakat": a word in the place of the large number is smaller, so it fits.
local function wordSize(f, word)
    local k = f.slant and word and (f.slantAt.word or 0.4) or 1
    if k ~= (f.wordScale or 1) then
        f.wordScale = k
        f.hpText:SetTextScale(k)
    end
end
M.WordSize = wordSize  -- DesignerStage.lua
-- Health text: offline, dead or ghost, else health in the frame's mode. Numbers may be
-- secret: SetFormattedText only.
local function healthText(f, u)
    local fs = f.hpText
    local status = f.offline and L("Offline") or M.StatusText and M.StatusText(f)
    wordSize(f, status)
    if status then fs:SetText(status) return end
    local mode = f.textMode
    -- "Plakat" has room for one number: the percentage, without its sign.
    if f.slant and mode ~= "value" then
        local pct = CurveConstants and CurveConstants.ScaleTo100 and UnitHealthPercent
            and UnitHealthPercent(u, true, CurveConstants.ScaleTo100)
        if pct then fs:SetFormattedText("%.0f", pct) return end
    elseif mode == "percent" then
        local pct = CurveConstants and CurveConstants.ScaleTo100 and UnitHealthPercent
            and UnitHealthPercent(u, true, CurveConstants.ScaleTo100)
        if pct then fs:SetFormattedText("%.0f\194\160%%", pct) return end
    elseif mode == "value" then
        if AbbreviateLargeNumbers then fs:SetText(AbbreviateLargeNumbers(UnitHealth(u))) return end
    elseif mode == "both" then
        local pct = CurveConstants and CurveConstants.ScaleTo100 and UnitHealthPercent
            and UnitHealthPercent(u, true, CurveConstants.ScaleTo100)
        if pct and AbbreviateLargeNumbers then
            fs:SetFormattedText("%s · %.0f\194\160%%", AbbreviateLargeNumbers(UnitHealth(u)), pct)
            return
        end
    end
    fs:SetText("")
end

-- After a new health value: gradient colour, prediction bars, texts.
local function healthRest(f, u, setMax)
    -- Gradient: a colour curve evaluated by the engine (the colour may be secret).
    if f.gradient and M.curve and UnitHealthPercent then
        local col = UnitHealthPercent(u, true, M.curve)
        if col and col.GetRGBA then f.health:GetStatusBarTexture():SetVertexColor(col:GetRGBA()) end
    end
    -- The calculator clamps heals and shields to the missing health: asked again.
    updatePrediction(f, setMax, not setMax)
    healthText(f, u)
    if f.lowInk then M.Slant.LowInk(f) end
    if M.UpdateTexts then M.UpdateTexts(f, "health") end
end

-- Maximum and value.
local function updateHealth(f)
    local u = f.unit
    if not UnitExists(u) then return end
    f.health:SetMinMaxValues(0, UnitHealthMax(u))
    f.health:SetValue(UnitHealth(u))
    healthRest(f, u, true)
end

-- UNIT_HEALTH: the value only. It glides; a full update (another unit) jumps.
local function healthValue(f)
    local u = f.unit
    if not UnitExists(u) then return end
    f.health:SetValue(UnitHealth(u), f.glide)
    healthRest(f, u, false)
end

-- UNIT_FLAGS, PLAYER_FLAGS_CHANGED (dead, ghost, AFK): the health text only.
local function flagsValue(f)
    local u = f.unit
    if UnitExists(u) then healthText(f, u) end
end

-- Prediction and absorb events: the prediction bars only.
local function predictionValue(f)
    if UnitExists(f.unit) then updatePrediction(f, false) end
end

local function updatePower(f)
    local u = f.unit
    if not UnitExists(u) then return end
    if M.UpdateTexts then M.UpdateTexts(f, "power") end
    if M.UpdateBars then M.UpdateBars(f, "power") end
    if not f.power then return end
    f.power:SetMinMaxValues(0, UnitPowerMax(u))
    f.power:SetValue(UnitPower(u))
    local c = M.PowerBarColor(u, f.key)
    f.power:SetStatusBarColor(c[1], c[2], c[3])
    if f.powerText and f.powerText:IsShown() then
        f.powerText:SetText(AbbreviateLargeNumbers and AbbreviateLargeNumbers(UnitPower(u)) or "")
    end
end

-- UNIT_POWER_UPDATE, UNIT_POWER_FREQUENT: the value only.
local function powerValue(f)
    local u = f.unit
    if not UnitExists(u) then return end
    if M.UpdateTexts then M.UpdateTexts(f, "power") end
    if M.UpdateBars then M.UpdateBars(f, "power") end
    if not f.showsPower then return end
    local v = UnitPower(u)
    f.power:SetValue(v, f.glide)
    if f.powerText:IsShown() then
        f.powerText:SetText(AbbreviateLargeNumbers and AbbreviateLargeNumbers(v) or "")
    end
end

-- Threat edge: the player's threat on hostile frames, the unit's own on player, pet and
-- party. A secret status is never compared; the edge stays off.
local function threatUnits(f)
    local u = f.unit
    -- f.threatSelf: player, pet, group (set once).
    if f.threatSelf then return u, nil end
    local hostile = UnitCanAttack("player", u)
    if plain(hostile) and hostile then return "player", u end
end

-- Lets a frame or texture breathe: its alpha swings slowly between full and half.
local function setPulse(region, on)
    local group = region.pulse
    if on and not group then
        group = region:CreateAnimationGroup()
        group:SetLooping("BOUNCE")
        local a = group:CreateAnimation("Alpha")
        a:SetFromAlpha(1)
        a:SetToAlpha(0.45)
        a:SetDuration(0.9)
        a:SetSmoothing("IN_OUT")
        region.pulse = group
    end
    if not group then return end
    if not on then group:Stop() elseif not group:IsPlaying() then group:Play() end
end
M.SetPulse = setPulse

local function updateThreat(f)
    local edge = f.threatEdge
    if not edge then return end
    local who, mob = threatUnits(f)
    local o = cfg()
    local off = o.threat == false or not UnitExists(f.unit) or (mob and not o.threatEnemy)
    if off then
        if f.threatLast and M.RoundThreat then M.RoundThreat(f, nil) end
        f.threatLast = nil
        setPulse(edge, false)
        edge:Hide()
        return
    end
    local status = who and UnitThreatSituation and UnitThreatSituation(who, mob)
    if not plain(status) or status <= 0 then
        if f.threatLast and M.RoundThreat then M.RoundThreat(f, nil) end
        f.threatLast = nil
        setPulse(edge, false)
        edge:Hide()
        return
    end
    -- Paint only on a change.
    if f.threatLast == status and edge:IsShown() then setPulse(edge, o.threatPulse ~= false) return end
    f.threatLast = status
    local r, g, b = 1, 0, 0
    if GetThreatStatusColor then r, g, b = GetThreatStatusColor(status) end
    local c = f.threatColor
    c[1], c[2], c[3], c[4] = r, g, b, 1
    for _, p in ipairs(edge.plates) do p:SetRing(c) end
    -- Round design: the colour goes onto the portrait ring and bar edges.
    if M.RoundThreat and M.RoundThreat(f, c) then setPulse(edge, false) edge:Hide() return end
    edge:Show()
    setPulse(edge, o.threatPulse ~= false)
end
M.UpdateThreat = updateThreat

-- Range and connection: out of range fades, offline is grey. A secret answer goes to the
-- engine (SetAlphaFromBoolean), never compared.
local FAR_ALPHA = 0.45
M.FAR_ALPHA = FAR_ALPHA
local function inGroup(u)
    local a, b = UnitInParty and UnitInParty(u), UnitInRaid and UnitInRaid(u)
    if ns.IsSecret(a) or ns.IsSecret(b) then return false end
    return (a and true) or (b ~= nil and true) or false
end
-- Connection state first: the health text reads the flag.
local function readOffline(f)
    local u = f.unit
    if f.key == "player" or not UnitExists(u) then f.offline = false return false end
    local online = UnitIsConnected(u)
    f.offline = (plain(online) and not online) and true or false
    return f.offline
end
-- Range of a frame whose unit is online.
local function applyRange(f, u)
    -- The own row is never out of range.
    local me = UnitIsUnit and UnitIsUnit(u, "player")
    if plain(me) and me then f:SetAlpha(1) return end
    if not (UnitInRange and (f.isGroup or inGroup(u))) then f:SetAlpha(1) return end
    local inRange, checked = UnitInRange(u)
    if ns.IsSecret(inRange) or ns.IsSecret(checked) then
        if f.SetAlphaFromBoolean then f:SetAlphaFromBoolean(inRange, 1, FAR_ALPHA) else f:SetAlpha(1) end
        return
    end
    f:SetAlpha((checked and not inRange) and FAR_ALPHA or 1)
end
local function updateState(f)
    local u = f.unit
    if f.key == "player" or not UnitExists(u) then f.offline = false f:SetAlpha(1) return end
    readOffline(f)
    if f.offline then
        f:SetAlpha(FAR_ALPHA)
        local g = Theme.seriesRest
        f.health:SetStatusBarColor(g[1], g[2], g[3])
        wordSize(f, true)
        f.hpText:SetText(L("Offline"))
        return
    end
    applyRange(f, u)
end
-- UNIT_IN_RANGE_UPDATE: only the alpha.
local function updateRange(f)
    local u = f.unit
    if f.offline or f.key == "player" or not UnitExists(u) then return end
    applyRange(f, u)
end
M.UpdateState = updateState

local updateAuras  -- below

-- The frame's own elements, in the order of the full update (Elements.lua).
El:Register({ name = "name", order = 10, events = { UNIT_NAME_UPDATE = true },
    update = function(f)
        local u = f.unit
        f.name:SetText(UnitName(u))
        -- Who stands behind the token now.
        local g = UnitGUID and UnitGUID(u)
        f.guid = plain(g) and g or nil
        f.guidHidden = g ~= nil and not plain(g)
    end })
El:Register({ name = "level", order = 20, events = { UNIT_LEVEL = true },
    update = function(f)
        if f.slant then f.level:SetText(M.Slant.LevelLine(f.unit, f.slantAt)) return end
        local level = UnitLevel(f.unit)
        if plain(level) and level <= 0 then f.level:SetText("??") else f.level:SetText(level) end
    end })
-- Health colour: class or reaction.
El:Register({ name = "color", order = 30, events = { UNIT_NAME_UPDATE = true, UNIT_FACTION = true, UNIT_CONNECTION = true },
    update = function(f)
        readModes(f)
        local c = healthColor(f.unit, f.key)
        f.health:SetStatusBarColor(c[1], c[2], c[3])
        if f.gradient then f.health:GetStatusBarTexture():SetVertexColor(1, 1, 1, 1) end
        -- "Plakat": the number is red for an enemy.
        if f.slant then M.PaintTexts(f) end
    end })
El:Register({ name = "portrait", order = 40, events = { UNIT_PORTRAIT_UPDATE = true },
    update = function(f)
        if f.portrait and f.portrait:IsShown() and SetPortraitTexture then SetPortraitTexture(f.portrait, f.unit) end
    end })
-- Connection state, then maximum, value, prediction, text.
local function healthFull(f)
    readOffline(f)
    updateHealth(f)
end
El:Register({ name = "health", order = 50, update = healthFull,
    events = { UNIT_HEALTH = healthValue, UNIT_MAXHEALTH = updateHealth, UNIT_FLAGS = flagsValue,
        PLAYER_FLAGS_CHANGED = flagsValue, UNIT_CONNECTION = healthFull, UNIT_HEAL_PREDICTION = predictionValue,
        UNIT_ABSORB_AMOUNT_CHANGED = predictionValue, UNIT_HEAL_ABSORB_AMOUNT_CHANGED = predictionValue } })
-- Power: only frames that show it listen (f.wantsPower from the layout). The player's own comes in
-- small steps (UNIT_POWER_FREQUENT), all others with the slower event.
local function wantsPower(f, event)
    if event == "UNIT_POWER_FREQUENT" then return f.wantsPower and f.key == "player" end
    return f.wantsPower and not (event == "UNIT_POWER_UPDATE" and f.key == "player")
end
El:Register({ name = "power", order = 60, update = updatePower, wanted = wantsPower,
    events = { UNIT_POWER_UPDATE = powerValue, UNIT_POWER_FREQUENT = powerValue, UNIT_MAXPOWER = updatePower, UNIT_DISPLAYPOWER = updatePower } })
El:Register({ name = "auraRow", order = 70, update = function(f) updateAuras(f) end })
-- Threat events come for the frame's own unit and only mark it; off with the edge.
local function onThreatEvent(f) markThreat(f) end
El:Register({ name = "threat", order = 80, update = updateThreat, events = { UNIT_FACTION = true } })
El:Register({ name = "threatEvents", order = 81, wanted = function() return cfg().threat ~= false end,
    events = { UNIT_THREAT_SITUATION_UPDATE = onThreatEvent, UNIT_THREAT_LIST_UPDATE = onThreatEvent } })
-- Range and connection last: offline greys the bar.
El:Register({ name = "state", order = 180, update = updateState,
    events = { UNIT_IN_RANGE_UPDATE = updateRange, UNIT_CONNECTION = true },
    visibleOnly = { UNIT_IN_RANGE_UPDATE = true } })
-- Another unit behind the token: everything.
El:Full("UNIT_TARGET")
El:Full("UNIT_PET")

local updateAll = El.UpdateAll

-- Auras under target and focus: addons may not read them in combat, so Blizzard's own
-- aura container is moved under BoroUI's frame; a post-hook on AnchorAuraContainer keeps it there.
local AURA_BASE = 21  -- size of Blizzard's target aura icons
local function adoptAuras(f, blizz)
    if not f.auraHolder or not ns.Skin.IsWidget(blizz) or type(blizz.GetAuraContainer) ~= "function" then return end
    local c = blizz:GetAuraContainer()
    if not ns.Skin.IsWidget(c) then return end
    f.auraContainer = c
    c:SetParent(f.auraHolder)
    local function place()
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", f.auraHolder, "TOPLEFT", 0, 0)
    end
    if type(blizz.AnchorAuraContainer) == "function" then hooksecurefunc(blizz, "AnchorAuraContainer", place) end
    -- After each ConfigureAuraContainer: full row width, growing down. Only the container's
    -- own layout setters; nothing of Blizzard's frame is changed.
    local function unconstrain()
        if type(c.SetNumConstrainedFlowLayoutLines) == "function" then pcall(c.SetNumConstrainedFlowLayoutLines, c, 0) end
        if type(c.IsFlowLayoutMirroredVertically) == "function" and type(c.SetFlowLayoutMirroredVertically) == "function" then
            local ok, mirrored = pcall(c.IsFlowLayoutMirroredVertically, c)
            if ok and ns.IsPlain(mirrored) and mirrored == true then pcall(c.SetFlowLayoutMirroredVertically, c, false) end
        end
    end
    if type(blizz.ConfigureAuraContainer) == "function" then hooksecurefunc(blizz, "ConfigureAuraContainer", unconstrain) end
    unconstrain()
    place()
end
M._adoptAuras = adoptAuras  -- tests

updateAuras = function(f)
    if not f.auraHolder then return end
    local o = cfg().auras
    -- Designer aura elements take over from the adopted row.
    f.auraHolder:SetShown((o[f.key] and not f.auraTakenOver) and true or false)
    f.auraHolder:SetScale(math.max(0.5, math.min(2, (o.size or AURA_BASE) / AURA_BASE)))
end

-- Designs: sets of numbers and switches read by layout.
--   pad, portrait, alpha (plate), lane (opacity)
local STYLES = {
    flat = { pad = 2, alpha = 0.9, lane = 1 },
    portrait = { pad = 2, alpha = 0.9, lane = 1, portrait = true },
    -- round is drawn by Styles.lua.
    round = { pad = 0, alpha = 0, lane = 1, ring = false, round = true },
    -- "Plakat" is drawn by Slant.lua.
    poster = { pad = 0, alpha = 0, lane = 1, ring = false, slant = true },
}
M.STYLES = STYLES
-- Designs that are gone; a profile that still names one gets its nearest relative.
local GONE = { metal = "flat", forge = "round", glass = "flat", compact = "flat", blizzard = "flat" }
M.GONE_STYLES = GONE
function M.DesignName()
    local s = cfg().style
    if s == "poster" and cfg().posterForm == "number" then return "poster2" end
    return STYLES[GONE[s] or s] and (GONE[s] or s) or "flat"
end
-- One of the two designs "Plakat".
function M.IsPoster() return cfg().style == "poster" end
local function styleOf()
    local s = cfg().style
    return STYLES[GONE[s] or s] or STYLES.flat
end
-- The design of one frame: raid and party tiles stay flat in round; the raid is "Plakat" only in a
-- tier (raid size) that chose it.
local function styleFor(key)
    local S = styleOf()
    if key and key:find("^raid") then
        -- A raid tier may have its own design.
        local s = M.FrameConfig(key).style or false
        S = STYLES[GONE[s] or s] or S
        if s == "poster" then return S end
        if S.round or S.slant then return STYLES.flat end
        return S
    end
    if S.round and key and key:find("^party") and cfg().partyStyle == "tiles" then return STYLES.flat end
    return S
end
M.StyleFor = styleFor

-- Geometry of a frame from settings and design, shared with the designer's preview.
-- Fields: w, h, barX/barY/barW, health, powerX/powerY/powerW, power, portrait,
-- portraitX/Y/Size, pad, head, size, small; extra: room above the power bar beyond the usual 1.
function M.Geometry(key, o)
    o = o or M.FrameConfig(key)
    local S = styleFor(key)
    if S.slant then return M.Slant.Geometry(key, o) end
    local small = key == "tot" or key == "pet"
    local powerH = o.power > 0 and math.min(o.power, S.powerMax or o.power) or 0
    local hasPower = powerH > 0 and key ~= "tot"
    local size = math.max(10, math.min(15, o.health - 8))
    if S.round then
        -- Round: the portrait circle is larger than the bars; target and focus carry it on the right.
        -- Health and power share one body: the power bar lies right under the health bar, as wide,
        -- one pixel apart. A frame too narrow for a portrait keeps the older tab: shorter, its top
        -- tucked under the health bar.
        local tuck = 4
        local tab = hasPower and (math.max(powerH, 8, math.floor(o.health * 0.3)) + tuck) or 0
        local strip = hasPower and math.max(powerH, 5) or 0
        local narrow = o.width < o.health + (tab - (hasPower and tuck or 0)) + (small and 6 or 12) + 36
        -- A portrait size set by the player asks for a portrait: it stays while a short bar still fits.
        local wanted = tonumber(o.portraitSize) or 0
        if narrow and wanted > 0 then
            local bars = o.health + (hasPower and (strip + 1) or 0)
            narrow = o.width < math.max(wanted, bars + 2) + 6 + 12
        end
        local barsH = narrow and (o.health + (hasPower and (tab - tuck) or 0)) or (o.health + (hasPower and (strip + 1) or 0))
        -- The name stands above the health bar and may reach over the frame's top.
        local headH = size + (small and 4 or 6)
        local ring = 3
        -- The portrait follows the bars, or keeps the size set for it (never smaller than the bars).
        local own = tonumber(o.portraitSize) or 0
        local d = own > 0 and math.max(own, barsH + 2) or (barsH + (small and 6 or 12))
        local outer = d + ring * 2
        local mirror = key == "target" or key == "focus"
        local tabW0 = math.max(1, math.floor(o.width * 0.72))
        -- Too narrow for a portrait and a bar: the bar alone, round at both ends.
        if narrow then
            local inset = math.floor(o.health / 2)
            return { w = o.width, h = headH + barsH, pad = 0, head = headH, portrait = 0, power = tab,
                health = o.health, size = size, small = small, barX = 0, barY = -headH, barW = o.width,
                powerX = mirror and (o.width - inset - tabW0) or inset, powerY = -headH - o.health + tuck,
                powerW = math.max(1, math.min(tabW0, o.width - inset * 2)), round = true, bare = true, mirror = mirror,
                portraitX = 0, portraitY = 0, portraitSize = 0 }
        end
        -- The bars begin under the ring, flat; their far end is round. `under` is how far the
        -- ring's curve covers the corners of that flat end.
        local rr = d * 0.545
        local under = math.ceil(rr - math.sqrt(math.max(0, rr * rr - barsH * barsH / 4))) + 2
        local barW = math.max(1, o.width - outer + 1 + under)
        local barX = mirror and 0 or (outer - 1 - under)
        local barY = -math.floor((outer - barsH) / 2 + 0.5)
        return { w = o.width, h = outer, pad = 0, head = headH, portrait = outer, power = strip,
            health = o.health, size = size, small = small, barX = barX, barY = barY, barW = barW,
            powerX = barX, powerY = barY - o.health - 1, powerW = barW, body = barsH, under = under, round = true, mirror = mirror,
            portraitX = mirror and (o.width - outer + ring) or ring, portraitY = -ring, portraitSize = d }
    end
    -- Only here the power bar may be narrower than the health bar and stand apart from it.
    local e = M.PowerEntry(o)
    local gap = math.max(0, math.min(6, tonumber(e.gap) or 1))
    local barsH = o.health + (hasPower and (powerH + gap) or 0)
    local pw = (S.portrait and not small) and (barsH + S.pad * 2) or 0
    local shift = pw > 0 and (pw - S.pad + 2) or 0
    -- Target and focus carry the portrait on the right, facing the player's.
    local mirror = pw > 0 and (key == "target" or key == "focus")
    local side = math.max(1, pw - S.pad * 2 - 2)
    local barW = math.max(1, o.width - S.pad * 2 - shift)
    local barX, barY = mirror and S.pad or (S.pad + shift), -S.pad
    local part = math.max(20, math.min(100, tonumber(e.width) or 100))
    local powerW = part < 100 and math.max(1, math.floor(barW * part / 100 + 0.5)) or barW
    local free = barW - powerW
    local powerX = barX + (e.align == "RIGHT" and free or e.align == "CENTER" and math.floor(free / 2) or 0)
    return { w = o.width, h = barsH + S.pad * 2, pad = S.pad, head = 0, portrait = pw,
        power = hasPower and powerH or 0, health = o.health, size = size, small = small, mirror = mirror or nil,
        barX = barX, barY = barY, barW = barW,
        powerX = powerX, powerY = barY - o.health - gap, powerW = powerW, extra = hasPower and gap - 1 or 0,
        portraitX = mirror and (o.width - S.pad - 1 - side) or (S.pad + 1), portraitY = -S.pad - 1, portraitSize = side }
end

-- Lane colour.
local LOSS = { 0.32, 0.08, 0.06 }
-- A frame's own lane before the one for all.
function M.LaneColor(key)
    local c0 = cfg()
    local o = key and M.FrameConfig(key)
    if o and o.lane then c0 = o end
    return (c0.lane == "custom" and type(c0.laneRGB) == "table" and c0.laneRGB) or (c0.lane == "pitch" and C.pitch)
        or (c0.lane == "loss" and LOSS) or C.comb
end

-- The layout's font of a text. A text with its own font, size or outline (designer entry `e`) gets
-- them here at once: a second font change right after the first one did not always show in the game.
local function baseFont(fs, e, file, size, flags)
    if type(e) == "table" then
        if e.font then file = ns.Look:FontPath(e.font) or file end
        if type(e.size) == "number" and e.size >= 1 then size = e.size end
        local spec = ns.Look.OutlineSpec(e.outline)
        if spec then flags = spec.flags end
    end
    ns.Look:SetFlags(fs, file, size, flags)
end

-- Scale of one frame: its own setting times the size of all frames.
function M.ScaleOf(o)
    local all = math.max(0.5, math.min(1.5, cfg().allScale or 0.85))
    return math.max(0.5, math.min(2, o.scale or 1)) * all
end

-- Depth on a bar: the fill lighter at the top and darker at the bottom, the empty part a groove.
-- `own`: the bar's picture brings its own light, only the groove shows.
local function shade(b, own)
    local s = b.shade
    if not s then
        s = { b:CreateTexture(nil, "ARTWORK", nil, 2), b:CreateTexture(nil, "ARTWORK", nil, 2), ns.Look.Groove(b) }
        s[1]:SetColorTexture(1, 1, 1, 1)
        s[2]:SetColorTexture(1, 1, 1, 1)
        s[1]:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.24))
        s[2]:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.32), CreateColor(0, 0, 0, 0))
        -- A thin light line along the top of the fill.
        s[4] = b:CreateTexture(nil, "ARTWORK", nil, 3)
        s[4]:SetColorTexture(1, 1, 1, 0.28)
        s[4]:SetHeight(1)
        b.shade = s
    end
    -- They follow the fill, so only the filled part shines.
    local fill = b:GetStatusBarTexture()
    s[1]:ClearAllPoints()
    s[1]:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    s[1]:SetPoint("BOTTOMRIGHT", fill, "RIGHT", 0, 0)
    s[2]:ClearAllPoints()
    s[2]:SetPoint("TOPLEFT", fill, "LEFT", 0, 0)
    s[2]:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    s[4]:ClearAllPoints()
    s[4]:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    s[4]:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
    for i, t in ipairs(s) do t:SetShown(i == 3 or not own) end
end

-- Layout of one frame (out of combat: the frame is protected).
local function layout(f)
    local o, S = M.FrameConfig(f.key), styleFor(f.key)
    local g = M.Geometry(f.key, o)
    local small = g.small
    local powerH = g.power
    local hasPower = powerH > 0 and f.power ~= nil
    local size = g.size
    local headH = g.head
    local pw = g.portrait
    -- Raid members: size and scale belong to the secure header, never to this layout.
    if not f.managed then
    f:SetSize(g.w, g.h)
    -- Scale per frame, 50-200 %; single frames keep their centre on screen.
    local scale = M.ScaleOf(o)
    -- The first layout only sets it.
    if math.abs((f:GetScale() or 1) - scale) > 0.001 then
        if not f.scaleSet or (f.def and f.def.group) then f:SetScale(scale)
        else ns.Mover:SetScaleKeepingCenter(f, "Unit_" .. f.key, scale) end
    end
    f.scaleSet = true
    end

    f.plate:SetShown(true)
    local c0 = cfg()
    -- A plate that is not painted casts no shadow.
    if f.plate.shadow then f.plate.shadow:SetShown(S.alpha > 0 and c0.shadow ~= false) end
    f.plate:SetFill(C.pitch, S.alpha)
    -- A crisp dark edge around both bars.
    f.plate:SetRing(S.ring == false and { 0, 0, 0, 0 } or C.pitch)
    -- Lane and bar texture.
    local laneC = M.LaneColor(f.key)
    local function path(key) return ns.Look and ns.Look.BarPath and ns.Look:BarPath(key) or Theme.bar end
    local laneTex = path(c0.laneTexture)
    for _, lane in ipairs(f.lanes) do
        if laneTex == Theme.bar then
            lane:SetColorTexture(laneC[1], laneC[2], laneC[3], 1)
        else
            lane:SetTexture(laneTex)
            lane:SetVertexColor(laneC[1], laneC[2], laneC[3], 1)
        end
        lane:SetAlpha(S.lane)
    end
    local own = ns.Look.HasDepth(c0.barTexture)
    f.health:SetStatusBarTexture(ns.Look:BarFile(f, c0.barTexture, g.health))
    shade(f.health, own)
    if f.power then
        local tex = M.PowerEntry(o).texture or c0.barTexture
        f.power:SetStatusBarTexture(ns.Look:BarFile(f, tex, powerH))
        shade(f.power, ns.Look.HasDepth(tex))
    end
    -- Shield, heal absorb and incoming heals: texture and colour.
    local sc = type(c0.shieldRGB) == "table" and c0.shieldRGB or C.info
    local sa = c0.shieldAlpha or 0.7
    -- File, colour and strength stay on the bar for the design "Plakat" (Slant.lua).
    local function dye(b, key, c, a)
        b.file, b.ink, b.strength = path(key), c, a
        b:SetStatusBarTexture(b.file)
        b:SetStatusBarColor(c[1], c[2], c[3], a)
    end
    dye(f.absorb, c0.shieldTexture, sc, sa)
    dye(f.overAbsorb, c0.shieldTexture, sc, sa * 0.85)
    if f.stripes then
        f.stripes:SetShown(c0.shieldStripes ~= false)
        f.overStripes:SetShown(c0.shieldStripes ~= false)
    end
    local hc = type(c0.healAbsorbRGB) == "table" and c0.healAbsorbRGB or C.danger
    dye(f.healAbsorb, c0.healAbsorbTexture, hc, 0.6)
    local ic = type(c0.healRGB) == "table" and c0.healRGB or C.pos
    dye(f.myHeal, c0.healTexture, ic, 0.62)
    dye(f.otherHeal, c0.healTexture, ic, 0.34)

    f.portrait:SetShown(pw > 0)
    f.portraitPlate:SetShown(pw > 0)
    if pw > 0 then
        f.portrait:ClearAllPoints()
        f.portrait:SetPoint("TOPLEFT", g.portraitX, g.portraitY)
        f.portrait:SetSize(g.portraitSize, g.portraitSize)
    end
    -- The square portrait sits a little deeper: shaded at its top and bottom edge.
    local sunk = pw > 0 and not g.round
    if sunk and not f.portraitShade then
        local top, bottom = f:CreateTexture(nil, "ARTWORK", nil, 1), f:CreateTexture(nil, "ARTWORK", nil, 1)
        for _, t in ipairs({ top, bottom }) do t:SetColorTexture(1, 1, 1, 1) end
        top:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.5))
        top:SetPoint("TOPLEFT", f.portrait, "TOPLEFT", 0, 0)
        top:SetPoint("BOTTOMRIGHT", f.portrait, "RIGHT", 0, 0)
        bottom:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.3), CreateColor(0, 0, 0, 0))
        bottom:SetPoint("TOPLEFT", f.portrait, "LEFT", 0, 0)
        bottom:SetPoint("BOTTOMRIGHT", f.portrait, "BOTTOMRIGHT", 0, 0)
        f.portraitShade = { top, bottom }
    end
    for _, t in ipairs(f.portraitShade or {}) do t:SetShown(sunk) end

    -- Health and power from the shared geometry.
    local healthH = g.health
    f.health:ClearAllPoints()
    f.health:SetPoint("TOPLEFT", g.barX, g.barY)
    f.health:SetSize(g.barW, healthH)
    -- Fixed numbers: the bar holds secret values, its size is not read back.
    local barW = g.barW
    f.absorb:SetWidth(barW)
    f.absorb:SetHeight(healthH)
    f.predict = cfg().healPrediction ~= false and f.calc ~= nil
    for _, b in ipairs({ f.myHeal, f.otherHeal, f.healAbsorb }) do
        b:SetSize(barW, healthH)
        b:SetShown(f.predict)
    end
    f.absorb:ClearAllPoints()
    if f.predict then
        f.absorb:SetPoint("TOPLEFT", f.otherHeal:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    else
        f.absorb:SetPoint("TOPLEFT", f.health:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    end
    if f.calc then
        local E = Enum.UnitDamageAbsorbClampMode
        if E and type(f.calc.SetDamageAbsorbClampMode) == "function" then
            -- With heals in the chain the shield only fills what the heals leave missing.
            pcall(f.calc.SetDamageAbsorbClampMode, f.calc,
                f.predict and E.MissingHealth or (E.MissingHealthWithoutIncomingHeals or E.MissingHealth))
        end
        local H = Enum.UnitIncomingHealClampMode
        if H and type(f.calc.SetIncomingHealClampMode) == "function" then
            pcall(f.calc.SetIncomingHealClampMode, f.calc, H.MissingHealth)
        end
    end
    if f.power then
        f.power:SetShown(hasPower)
        f.power:ClearAllPoints()
        f.power:SetPoint("TOPLEFT", g.powerX, g.powerY)
        f.power:SetSize(g.powerW, math.max(1, g.round and g.power or powerH))
    end

    -- Texts: in the bar, or the name above it (round).
    -- Layouts: split, reverse, center.
    f.name:ClearAllPoints()
    f.level:ClearAllPoints()
    f.hpText:ClearAllPoints()
    local lay = o.layout or "split"
    if headH > 0 and g.round then
        -- Round: name above the bar on the portrait's side, health in the bar at its round end.
        local near, far = g.mirror and "RIGHT" or "LEFT", g.mirror and "LEFT" or "RIGHT"
        local sign = g.mirror and -1 or 1
        f.name:SetPoint("BOTTOM" .. near, f.health, "TOP" .. near, (5 + (g.under or 0)) * sign, 3)
        f.name:SetPoint(far, f.health, far, -4 * sign, 0)
        f.name:SetJustifyH(near)
        f.level:SetPoint(near, f.name, far, 6 * sign, 0)
        f.hpText:SetPoint(far, f.health, far, -math.max(6, math.floor(healthH / 2)) * sign, 0)
    elseif g.slant then
        M.Slant.Texts(f, g)
    elseif lay == "tile" then
        -- Tile: name near the top, health near the bottom.
        f.name:SetPoint("TOPLEFT", f.health, "TOPLEFT", 4, -4)
        f.name:SetPoint("TOPRIGHT", f.health, "TOPRIGHT", -4, -4)
        f.name:SetJustifyH("CENTER")
        f.hpText:SetPoint("BOTTOM", f.health, "BOTTOM", 0, 4)
        f.level:SetPoint("TOPLEFT", f.health, "TOPLEFT", 2, -2)
    elseif lay == "center" then
        f.name:SetPoint("LEFT", f.health, "LEFT", 6, 0)
        f.name:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
        f.name:SetJustifyH("CENTER")
        f.level:SetPoint("LEFT", f.health, "LEFT", 6, 0)
        f.hpText:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
    elseif lay == "reverse" then
        f.hpText:SetPoint("LEFT", f.health, "LEFT", 6, 0)
        f.level:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
        f.name:SetPoint("RIGHT", f.level, "LEFT", -6, 0)
        f.name:SetPoint("LEFT", f.health, "LEFT", 64, 0)
        f.name:SetJustifyH("RIGHT")
    else
        f.name:SetPoint("LEFT", f.health, "LEFT", 6, 0)
        f.name:SetPoint("RIGHT", f.health, "RIGHT", -64, 0)
        f.name:SetJustifyH("LEFT")
        f.level:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
        -- Without the level the health text takes its place.
        if o.showLevel ~= false then
            f.hpText:SetPoint("RIGHT", f.level, "LEFT", -6, 0)
        else
            f.hpText:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
        end
    end
    if (o.textSize or 0) > 0 then size = o.textSize end
    local els = type(o.elements) == "table" and o.elements or nil
    if g.slant then
        baseFont(f.name, els and els.name, Theme.caps, size, Theme:Flags("OUTLINE"))
        baseFont(f.hpText, els and els.health, Theme.display, g.number, Theme:Flags("OUTLINE"))
        baseFont(f.level, els and els.level, g.stack and Theme.bodyBold or Theme.caps, g.levelSize or 12, Theme:Flags(g.stack and "" or "OUTLINE"))
    else
        baseFont(f.name, els and els.name, Theme.bodyBold, size, Theme:Flags(""))
        baseFont(f.hpText, els and els.health, Theme.bodyBold, size, Theme:Flags(""))
        baseFont(f.level, els and els.level, Theme.display, size, Theme:Flags("OUTLINE"))
    end
    -- The same shadow on every frame; a per-text outline (designer) sets its own afterwards.
    local shadow = Theme.outlineShadow or 1
    Theme:ApplyShadow(f.name, shadow)
    Theme:ApplyShadow(f.hpText, g.slant and 2 or shadow)
    Theme:ApplyShadow(f.level, g.stack and 2 or shadow)
    f.name:SetShown(o.showName ~= false)
    f.hpText:SetShown(o.showHealth ~= false)
    f.level:SetShown(o.showLevel ~= false)
    if f.powerText then
        local showP = o.showPower and hasPower and powerH >= 8
        f.powerText:SetShown(showP and true or false)
        -- Back to its home; a place set in the designer follows below.
        f.powerText:ClearAllPoints()
        f.powerText:SetPoint("RIGHT", f.power, "RIGHT", -4, 0)
        baseFont(f.powerText, els and els.power, Theme.bodyBold, math.max(8, math.min(12, powerH - 1)), Theme:Flags("OUTLINE"))
    end
    -- The elements' layouts, in their order.
    El.Layout(f, o, g, S)
    wordSize(f, nil)
    -- What the events need from the settings.
    readModes(f)
    f.showsPower = (hasPower and f.powerText ~= nil) and true or false
    f.wantsPower = (hasPower or (f.power2 and f.power2.wanted) or (M.WantsPowerText and M.WantsPowerText(o)))
        and true or false
    El.Resync(f)
end

-- Designer texts: an element with an entry sits at its x, y in its own size.
El:Register({ name = "designerTexts", order = 15, layoutOrder = 30, layout = function(f, o, g)
    local els = o.elements
    if type(els) ~= "table" then return end
    for key, fs in pairs(M.TextElements(f)) do
        local e = els[key]
        if type(e) == "table" then
            -- Without a place of its own the text keeps the design's.
            -- A centred name hangs by the middle of its sample (centerWidth), so names of any
            -- length stay centred on the spot it was dropped.
            local centred = key == "name" and e.justify == "CENTER"
            if e.x then
                fs:ClearAllPoints()
                if centred then
                    fs:SetPoint("TOP", f, "TOPLEFT", e.x + (e.centerWidth or 0) / 2, e.y or 0)
                else
                    fs:SetPoint("TOPLEFT", f, "TOPLEFT", e.x, e.y or 0)
                end
            end
            -- Size, font and outline of the text (Texts.lua).
            if M.StyleText then M.StyleText(fs, e) end
            if key == "name" and e.x then
                fs:SetWidth(e.w or math.max(20, g.w - 12))
                fs:SetJustifyH(centred and "CENTER" or "LEFT")
            end
            if e.show ~= nil then fs:SetShown(e.show and true or false) end
        end
    end
end })

-- The text elements of a frame (key -> font string).
function M.TextElements(f)
    return { name = f.name, health = f.hpText, level = f.level, power = f.powerText }
end

local function bar(parent, level)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetStatusBarTexture(Theme.bar)
    b:SetFrameLevel(parent:GetFrameLevel() + level)
    local lane = b:CreateTexture(nil, "BACKGROUND")
    lane:SetAllPoints()
    lane:SetColorTexture(C.comb[1], C.comb[2], C.comb[3], 1)
    parent.lanes = parent.lanes or {}
    parent.lanes[#parent.lanes + 1] = lane
    b.lane = lane
    return b
end

-- One movable anchor per group.
local anchors = {}
function M.PlaceInGroup(f, u)
    local a = anchors[u.group]
    if not a then
        a = CreateFrame("Frame", "BorometerUnitGroup_" .. u.group, UIParent)
        a:SetSize(180, 20)
        anchors[u.group] = a
        ns.Mover:Register(a, "Unit_" .. u.group, GROUP_POS[u.group], L(u.group == "party" and "Gruppe" or "Boss"))
    end
    local o = M.FrameConfig(u.key)
    a:SetSize(M.Geometry(u.key, o).w * M.ScaleOf(o), 20)
    -- Gap: partyGap for the party, groupGap for the bosses.
    local gap = u.group == "party" and (cfg().partyGap or 8) or cfg().groupGap or 8
    -- The real size from layout, not recomputed.
    local w, h = f:GetWidth(), f:GetHeight()
    if not w or w <= 0 then w = M.Geometry(u.key, o).w end
    if not h or h <= 0 then h = o.health + (o.power > 0 and (o.power + 1) or 0) + 4 end
    -- Room for a cast bar at a boss frame.
    if M.GroupExtra then h = h + (M.GroupExtra(u) or 0) end
    -- Room for aura blocks above a party frame.
    local above = (u.group == "party" and M.AuraRoomAbove) and M.AuraRoomAbove(u.key) or 0
    f:ClearAllPoints()
    -- Without "me in the party" the others start at the first place.
    local slot = u.index - 1
    if u.group == "party" and cfg().partySelf == false and slot > 0 then slot = slot - 1 end
    if u.group == "party" and cfg().partyStyle == "tiles" then
        -- Tiles in lines of partyPerRow.
        local per = math.max(1, cfg().partyPerRow or 5)
        local i = slot
        local along, across = i % per, math.floor(i / per)
        local col, row = along, across
        if cfg().partyDir == "vertical" then col, row = across, along end
        f:SetPoint("TOPLEFT", a, "TOPLEFT", col * (w + gap), -row * (h + gap + above) - above)
        return
    end
    f:SetPoint("TOPLEFT", a, "TOPLEFT", 0, -slot * (h + gap + above) - above)
end

-- Preset: tiles like Blizzard's raid frames.
function M.ApplyTilePreset()
    local c = cfg()
    c.partyStyle = "tiles"
    local p = M.FrameConfig("party")
    p.width, p.health, p.power = 92, 46, 4
    p.layout, p.showName, p.showHealth, p.showLevel, p.textSize = "tile", true, true, false, 0
    -- One row of three inside the tile.
    for kind, size in pairs({ debuffs = 16, buffs = 14 }) do
        local e = M.AuraEntry("party", kind, true)
        local rows = M.AuraRows(e, kind)
        M.SetAuraSide(e, kind, "inside")
        e.size, e.perRow, e.max = size, 3, 3 * rows
    end
    M:Apply()
end

-- Macro condition of a party row.
function M.PartyCondition(u)
    -- The raid frames stand in for the party.
    if M.Raid and M.Raid.TakesParty() then return "hide" end
    local raid = cfg().partyInRaid
    if u.self then
        -- "Immer zeigen": the own row also alone.
        if cfg().partyAlways then return raid and "show" or "[group:raid] hide; show" end
        return raid and "[group] show; hide" or "[group:raid] hide; [group:party] show; hide"
    end
    return raid and ("[@" .. u.unit .. ",exists] show; hide")
        or ("[group:raid] hide; [@" .. u.unit .. ",exists] show; hide")
end

-- Everything a unit button shows. Nothing protected: also runs on a child a header makes in combat.
local function decorate(f, u)
    f.key, f.unit, f.def = u.key, u.unit, u
    -- Kept, not searched for in the key each time.
    f.isGroup = M.IsGroupKey(u.key)
    f.threatSelf = (u.key == "player" or u.key == "pet" or f.isGroup) and true or false
    -- A soft shadow under single frames; group tiles stand too close for one.
    f.plate = Theme:Plate(f, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.9, ring = C.hairStrong,
        shadow = not (f.isGroup or f.managed) and "frame" or nil })
    f.portrait = f:CreateTexture(nil, "ARTWORK")
    f.portrait:SetTexCoord(0.12, 0.88, 0.12, 0.88)
    f.portraitPlate = Theme:Plate(f, { anchor = f.portrait, inset = -1, fill = C.comb, ring = C.hairStrong })
    f.health = bar(f, 1)
    local clip = CreateFrame("Frame", nil, f.health)
    clip:SetAllPoints(f.health)
    clip:SetClipsChildren(true)
    -- Levels: health +1, buff colour +2, dispel colour +3, shields and prediction +20,
    -- texts +24, threat edge +25, auras +26.
    clip:SetFrameLevel(f:GetFrameLevel() + 20)
    f.absorb = CreateFrame("StatusBar", nil, clip)
    f.absorb:SetStatusBarTexture(Theme.bar)
    -- Shield blue at 70 %.
    f.absorb:SetStatusBarColor(C.info[1], C.info[2], C.info[3], 0.7)
    -- Incoming heals before the shield (anchors set in layout).
    local function predictBar(color, alpha)
        local b = CreateFrame("StatusBar", nil, clip)
        b:SetStatusBarTexture(Theme.bar)
        b:SetStatusBarColor(color[1], color[2], color[3], alpha)
        return b
    end
    f.myHeal = predictBar(C.pos, 0.62)
    f.otherHeal = predictBar(C.pos, 0.34)
    f.myHeal:SetPoint("TOPLEFT", f.health:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    f.otherHeal:SetPoint("TOPLEFT", f.myHeal:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    -- Heal absorb: from the end of the health fill to the left.
    f.healAbsorb = predictBar(C.danger, 0.6)
    f.healAbsorb:SetReverseFill(true)
    f.healAbsorb:SetPoint("TOPRIGHT", f.health:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    f.healAbsorb:SetFrameLevel(clip:GetFrameLevel() + 2)
    -- A 1 px lite edge at the end of the health fill.
    f.spark = clip:CreateTexture(nil, "OVERLAY")
    f.spark:SetTexture(Theme.bar)
    f.spark:SetVertexColor(C.lite[1], C.lite[2], C.lite[3], 0.55)
    f.spark:SetWidth(1)
    f.spark:SetPoint("TOPRIGHT", f.health:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    f.spark:SetPoint("BOTTOMRIGHT", f.health:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
    f.overAbsorb = CreateFrame("StatusBar", nil, clip)
    f.overAbsorb:SetAllPoints(f.health)
    f.overAbsorb:SetReverseFill(true)
    f.overAbsorb:SetStatusBarTexture(Theme.bar)
    f.overAbsorb:SetStatusBarColor(C.info[1], C.info[2], C.info[3], 0.6)
    f.overAbsorb:SetAlpha(0)
    -- Stripes over the shield.
    local function stripes(bar)
        local t = bar:CreateTexture(nil, "ARTWORK", nil, 2)
        t:SetTexture("Interface\\RaidFrame\\Shield-Overlay", "REPEAT", "REPEAT")
        if t.SetHorizTile then t:SetHorizTile(true) t:SetVertTile(true) end
        t:SetAllPoints(bar:GetStatusBarTexture())
        t:SetAlpha(0.55)
        return t
    end
    f.stripes = stripes(f.absorb)
    f.overStripes = stripes(f.overAbsorb)
    f.overEdge = f.overAbsorb:CreateTexture(nil, "OVERLAY")
    f.overEdge:SetTexture(Theme.bar)
    f.overEdge:SetVertexColor(Theme.color.overshield[1], Theme.color.overshield[2], Theme.color.overshield[3], 1)
    f.overEdge:SetPoint("TOPRIGHT", f.health, "TOPRIGHT", 0, 0)
    f.overEdge:SetPoint("BOTTOMRIGHT", f.health, "BOTTOMRIGHT", 0, 0)
    f.overEdge:SetWidth(3)
    f.overEdge:SetAlpha(0)
    if CreateUnitHealPredictionCalculator then
        local ok, calc = pcall(CreateUnitHealPredictionCalculator)
        if ok and calc then
            local E = Enum.UnitDamageAbsorbClampMode
            if E and type(calc.SetDamageAbsorbClampMode) == "function" then
                pcall(calc.SetDamageAbsorbClampMode, calc, E.MissingHealthWithoutIncomingHeals or E.MissingHealth)
            end
            f.calc = calc
        end
    end
    if u.key ~= "tot" then
        f.power = bar(f, 1)
        f.powerText = f.power:CreateFontString(nil, "OVERLAY")
        f.powerText:SetFont(Theme.bodyBold, 9, "OUTLINE")
        f.powerText:SetPoint("RIGHT", f.power, "RIGHT", -4, 0)
        f.powerText:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
        f.powerText:Hide()
    end
    local text = CreateFrame("Frame", nil, f)
    text:SetAllPoints(f)
    text:SetFrameLevel(f:GetFrameLevel() + 24)
    f.name = Theme:Text(text, nil, C.text, "labelBold")
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.level = Theme:Text(text, nil, C.lite, "value")
    f.hpText = Theme:Text(text, nil, C.inkHi, "labelBold")
    for _, fs in ipairs({ f.name, f.level, f.hpText }) do
        Theme:ApplyShadow(fs, Theme.outlineShadow or 1)
    end
    -- The elements build their parts.
    El.Build(f, text)
    -- Threat edge: a 2 px ring in its own frame.
    local edge = CreateFrame("Frame", nil, f)
    edge:SetAllPoints(f)
    edge:SetFrameLevel(f:GetFrameLevel() + 25)
    edge.plates = {
        Theme:Plate(edge, { radius = Theme.radius.control, fill = C.comb, alpha = 0, ring = C.neg, keepRing = true, inset = -1 }),
        Theme:Plate(edge, { radius = Theme.radius.control, fill = C.comb, alpha = 0, ring = C.neg, keepRing = true, inset = -2 }),
    }
    edge:Hide()
    f.threatEdge, f.threatColor = edge, { 1, 0, 0, 1 }
end

-- The designer's stage (DesignerStage.lua): built and laid out like a real unit frame, but a plain
-- frame. It is in no list, hears no events and may change in combat.
function M.BuildStage(key, parent)
    local f = CreateFrame("Frame", nil, parent)
    f.stage = true
    decorate(f, { key = key, unit = "player" })
    f:EnableMouse(false)
    f.managed = true  -- the layout leaves size and scale to the stage
    return f
end
function M.LayoutStage(f)
    local g = M.Geometry(f.key)
    f:SetSize(g.w, g.h)
    layout(f)
end

-- Unit events of a frame, filtered to its unit (Elements.lua).
local watchUnit = El.Watch
M.WatchUnit = watchUnit
local onEvent = El.OnEvent

-- Shown: full update and the visible-only events. Hidden: those go off.
local function onShow(self)
    El.WatchVisible(self, true)
    updateAll(self)
end
local function onHide(self) El.WatchVisible(self, false) end

-- Party rows and raid members, and the boss rows.
local groupFrames, bossFrames = {}, {}

-- A raid member: the header owns size, place, visibility and the unit attribute.
function M.Adopt(f, u)
    f.managed = true
    MEMBER[u.key] = true
    if M.FRIENDLY_FRAMES then M.FRIENDLY_FRAMES[u.key] = true end
    decorate(f, u)
    layout(f)
    f:SetScript("OnEvent", onEvent)
    f:HookScript("OnShow", onShow)
    f:HookScript("OnHide", onHide)
    frames[u.key] = f
    groupFrames[#groupFrames + 1] = f
    return f
end
M.UpdateAll = function(f) updateAll(f) end
function M.Frames() return frames end

-- Click-cast addons (Clique: a spell on a mouse click at a unit frame) look frames up in this shared list.
function M.ClickCast(f)
    ClickCastFrames = ClickCastFrames or {}
    ClickCastFrames[f] = true
end

local function build(u)
    local f = CreateFrame("Button", "BorometerUnit_" .. u.key, UIParent, "SecureUnitButtonTemplate")
    f:SetAttribute("unit", u.unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    -- In a vehicle the click targets the vehicle (player frame) or the player (pet frame).
    if u.key == "player" or u.key == "pet" then f:SetAttribute("toggleForVehicle", true) end
    f:RegisterForClicks("AnyUp")
    M.ClickCast(f)
    decorate(f, u)
    layout(f)
    if u.group == "party" or u.group == "boss" then
        M.PlaceInGroup(f, u)
    else
        ns.Mover:Register(f, "Unit_" .. u.key, u.pos, L(u.label))
    end
    if u.group == "party" then
        -- Party frames: visibility by a secure state driver.
        RegisterStateDriver(f, "visibility", M.PartyCondition(u))
    elseif u.unit ~= "player" then
        RegisterUnitWatch(f)
    end
    watchUnit(f, u.unit)
    if u.key == "target" or u.key == "focus" then
        f.auraHolder = CreateFrame("Frame", nil, f)
        f.auraHolder:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -3)
        f.auraHolder:SetSize(10, 10)
    end
    if u.unit == "pet" then f:RegisterUnitEvent("UNIT_PET", "player") end
    f:SetScript("OnEvent", onEvent)
    f:HookScript("OnShow", onShow)
    f:HookScript("OnHide", onHide)
    frames[u.key] = f
    if u.group == "party" then groupFrames[#groupFrames + 1] = f
    elseif u.group == "boss" then bossFrames[#bossFrames + 1] = f end
    return f
end

-- Blizzard's own frames off: hidden parent, events off (out of combat, at login).
local hidden
local function invisible(f)
    -- Alpha 0 and no mouse; events stay on so Blizzard keeps the auras up to date.
    local busy = false
    f:SetAlpha(0)
    hooksecurefunc(f, "SetAlpha", function(self)
        if busy then return end
        busy = true
        self:SetAlpha(0)
        busy = false
    end)
    f:EnableMouse(false)
    if ns.Skin.IsWidget(f.totFrame) then
        f.totFrame:EnableMouse(false)
    end
    local sel = f.Selection
    if ns.Skin.IsWidget(sel) then
        sel:SetAlpha(0)
        sel:EnableMouse(false)
    end
end

local function disableBlizzard()
    hidden = hidden or CreateFrame("Frame", nil, UIParent)
    hidden:Hide()
    if ns.Skin.IsWidget(PlayerFrame) then
        ns.QuietEvents(PlayerFrame)
        PlayerFrame:SetParent(hidden)
        -- Class resources and totems come back under the player frame (ClassPower.lua).
        if M.ClassPower and frames.player then M.ClassPower.Adopt(frames.player, hidden) end
    end
    -- Blizzard's party and boss frames.
    -- Also when BoroUI's raid tiles stand in for the party.
    if (cfg().party or (M.Raid and M.Raid.TakesParty())) and ns.Skin.IsWidget(PartyFrame) then
        PartyFrame:SetParent(hidden)
        -- Edit Mode puts it back into its container.
        invisible(PartyFrame)
    end
    if cfg().boss and ns.Skin.IsWidget(BossTargetFrameContainer) then
        BossTargetFrameContainer:SetParent(hidden)
        -- Blizzard's layout puts it back into its container: kept invisible.
        invisible(BossTargetFrameContainer)
    end
    -- Blizzard's raid frames (Raid.lua); the manager stays.
    if M.Raid then M.Raid.HideBlizzard(hidden, invisible) end
    for key, name in pairs({ target = "TargetFrame", focus = "FocusFrame" }) do
        local f = _G[name]
        if ns.Skin.IsWidget(f) then
            invisible(f)
            if frames[key] then adoptAuras(frames[key], f) end
        end
    end
    -- The hidden frames' events off (BlizzardOff.lua).
    if M.BlizzardOff then M.BlizzardOff.Sweep() end
end

M._disableBlizzard = disableBlizzard  -- tests

-- Roster changes come in bursts: one pass per burst over the group frames on screen.
-- Only a token that means another player now (plain GUID compared) gets the full update.
local rosterPending, bossPending = false, false
local function rosterPass()
    rosterPending = false
    for i = 1, #groupFrames do
        local f = groupFrames[i]
        if f:IsVisible() then
            local g = UnitGUID and UnitGUID(f.unit)
            if not (plain(g) and g == f.guid) then updateAll(f) end
        end
    end
end
local function bossPass()
    bossPending = false
    for i = 1, #bossFrames do
        local f = bossFrames[i]
        if f:IsVisible() then updateAll(f) end
    end
end
function M._queueRoster()
    if rosterPending then return end
    rosterPending = true
    C_Timer.After(0.1, rosterPass)
end
function M._queueBoss()
    if bossPending then return end
    bossPending = true
    C_Timer.After(0.1, bossPass)
end

-- Threat changes: one pass per 0.1 s over the frames an event marked, only while the edge is on.
local threatPending, threatOn, threatAll = false, false, false
local threatDirty = {}  -- frame -> true
local function threatPass()
    threatPending = false
    -- Only frames on screen; a hidden one updates in full when it shows.
    if threatAll then
        for _, f in pairs(frames) do if f:IsVisible() then updateThreat(f) end end
    else
        for f in pairs(threatDirty) do if f:IsVisible() then updateThreat(f) end end
    end
    threatAll = false
    wipe(threatDirty)
end
local function queueThreat()
    if threatPending then return end
    threatPending = true
    C_Timer.After(0.1, threatPass)
end
-- A threat event for the frame's own unit (registered per unit, Elements.lua).
markThreat = function(f)
    threatDirty[f] = true
    queueThreat()
end
-- The player's threat changed: the enemy frames show it.
local function markEnemies()
    for _, f in pairs(frames) do
        if not f.threatSelf then threatDirty[f] = true end
    end
    queueThreat()
end
-- Combat ended: every frame, so no edge stays lit.
local function markAll()
    threatAll = true
    queueThreat()
end
local playerThreat  -- event frame for the player's threat, built on first use
syncThreatEvents = function()
    local o = cfg()
    local on = next(frames) ~= nil and o.threat ~= false
    local enemy = on and o.threatEnemy == true
    if enemy and not playerThreat then
        playerThreat = CreateFrame("Frame")
        playerThreat:SetScript("OnEvent", markEnemies)
    end
    if playerThreat then
        if enemy then
            playerThreat:RegisterUnitEvent("UNIT_THREAT_SITUATION_UPDATE", "player")
        else
            playerThreat:UnregisterEvent("UNIT_THREAT_SITUATION_UPDATE")
        end
    end
    if on == threatOn then return end
    threatOn = on
    if on then ns.Events:Register("PLAYER_REGEN_ENABLED", M, markAll) else ns.Events:Unregister("PLAYER_REGEN_ENABLED", M) end
end
M._syncThreatEvents = function() syncThreatEvents() end  -- tests

-- The setting a frame key belongs to: a single frame, "party", "boss" or a raid tier; nil = all.
local SINGLE = { player = true, target = true, tot = true, focus = true, pet = true }
local function scopeOf(key)
    if type(key) ~= "string" then return nil end
    if SINGLE[key] then return key end
    if key:find("^party") then return "party" end
    if key:find("^boss") then return "boss" end
    if key:find("^raid") and not MEMBER[key] then return key end
    return nil
end
M.ScopeOf = scopeOf
local function scopeOfFrame(f) return MEMBER[f.key] and raidTier or scopeOf(f.key) end

-- A setting table as a string, keys in order.
local sigParts = {}
local function byText(a, b) return tostring(a) < tostring(b) end
local function addSig(t, n, skip)
    local keys = {}
    for k in pairs(t) do if k ~= skip then keys[#keys + 1] = k end end
    table.sort(keys, byText)
    for _, k in ipairs(keys) do
        local v = t[k]
        n = n + 1
        sigParts[n] = tostring(k)
        if type(v) == "table" then
            sigParts[n + 1] = "{"
            n = addSig(v, n + 1)
            n = n + 1
            sigParts[n] = "}"
        else
            n = n + 1
            sigParts[n] = tostring(v)
        end
    end
    return n
end
local function signature(t, skip)
    if type(t) ~= "table" then return "" end
    local n = addSig(t, 0, skip)
    return table.concat(sigParts, "\1", 1, n)
end
-- What holds for every frame: the settings for all and the dispel colour.
local function globalSignature()
    return signature(cfg(), "frames") .. "\2" .. signature(ns.Config:Get("dispelglow"))
end
local applied = { scopes = {} }
local function remember(scope)
    local fr = cfg().frames
    if scope then
        applied.scopes[scope] = signature(fr[scope])
        return
    end
    applied.global = globalSignature()
    wipe(applied.scopes)
    for k, t in pairs(fr) do applied.scopes[k] = signature(t) end
end

local function applyNow(scope)
    local raidScope = scope and scope:find("^raid") ~= nil
    -- Raid headers first: they size their members.
    if M.Raid and (not scope or raidScope) then M.Raid.Layout() end
    for _, f in pairs(frames) do
        if not scope or scopeOfFrame(f) == scope then
            layout(f)
            updateAll(f)
        end
    end
    for _, u in ipairs(UNITS) do
        if (u.group == "party" or u.group == "boss") and (not scope or u.group == scope) and frames[u.key] then
            M.PlaceInGroup(frames[u.key], u)
        end
    end
    -- Party visibility without a reload; not in preview.
    if not preview and not scope then
        for _, u in ipairs(UNITS) do
            local f = frames[u.key]
            if f and u.group == "party" then RegisterStateDriver(f, "visibility", M.PartyCondition(u)) end
        end
    end
    -- The dispel glow follows the frame size.
    if M.DispelGlow then M.DispelGlow.Apply(scope and function(f) return scopeOfFrame(f) == scope end or nil) end
    if M.ClassPower and (not scope or scope == "player" or scope == "target") then M.ClassPower.Place() end
    -- A cast bar over a health bar follows its size and its round end.
    local CB = ns.CastBarModule
    if CB and ns.Config:IsModuleEnabled("CastBar") then CB:Apply() end
end

-- Settings changed: layout and full update, out of combat.
--   Apply() every frame; Apply(key) only the frames of one setting.
function M:Apply(key)
    local scope = scopeOf(key)
    if scope then
        -- Only this setting is merged with its defaults again.
        local t = cfg().frames[scope]
        if t then merged[t] = nil end
        if t then M.FrameConfig(scope) end
    else
        remerge()
    end
    syncThreatEvents()
    remember(scope)
    ns.Combat:Defer(applyNow, scope)
end

-- Apply for what differs from the state applied last.
function M:ApplyChanged()
    if applied.global ~= globalSignature() then return self:Apply() end
    for k, t in pairs(cfg().frames) do
        if applied.scopes[k] ~= signature(t) then self:Apply(k) end
    end
end

-- Preview: every built frame shows with the player's values. Out of combat only (lifts
-- the unit watch or state driver). Ends on combat start.
local function visibilityDriver(f, u)
    if u.group == "party" then
        RegisterStateDriver(f, "visibility", M.PartyCondition(u))
    elseif u.unit ~= "player" then
        RegisterUnitWatch(f)
    end
end

function M.IsPreview() return preview end

function M.SetPreview(on)
    on = on and true or false
    if on == preview then return true end
    if InCombatLockdown() then
        ns.Debug.Print(L("Vorschau der Einheitenfenster geht nur außerhalb des Kampfes."))
        return false
    end
    preview = on
    for _, f in pairs(frames) do
        local u = f.def
        if u and u.group ~= "raid" and (u.unit ~= "player" or u.group) then
            if on then
                if u.group == "party" then UnregisterStateDriver(f, "visibility") else UnregisterUnitWatch(f) end
                f.unit = "player"
                f:Show()
                updateAll(f)
                f.name:SetText(L(u.label))
            else
                f.unit = u.unit
                f:Hide()
                visibilityDriver(f, u)
                updateAll(f)
                -- Containers follow the token back even when the unit is absent.
                for _, fn in ipairs({ M.UpdateTint, M.UpdateAuraElements, M.UpdatePrivate,
                    M.DispelGlow and M.DispelGlow.Refresh }) do
                    if fn then ns.Debug.Guard("OwnFrames", fn, f) end
                end
                if M.UpdateBars then ns.Debug.Guard("OwnFrames", M.UpdateBars, f, "other") end
            end
        end
    end
    -- Raid members: sample tiles (Raid.lua).
    if M.Raid then M.Raid.SetPreview(on) end
    -- Back from the samples while in a vehicle: the swapped units again (Vehicle.lua).
    if not on and M.SyncVehicle then M.SyncVehicle() end
    -- Boss and party anchors hang under movers.
    if on then
        ns.Events:Register("PLAYER_REGEN_DISABLED", M, function() M.SetPreview(false) end)
    else
        ns.Events:Unregister("PLAYER_REGEN_DISABLED", M)
    end
    if M.DispelGlow and M.DispelGlow.Preview then M.DispelGlow.Preview(preview) end
    if M.onPreview then M.onPreview(preview) end
    return true
end

function M:IsActive() return next(frames) ~= nil end
function M.GetFrame(key) return frames[key] end
function M.Frames() return frames end

function M:OnEnable()
    if next(frames) or not cfg().enabled then return end
    if InCombatLockdown() then
        ns.Combat:Defer(function() M:OnEnable() end)
        return
    end
    for _, u in ipairs(UNITS) do
        if (not u.group or cfg()[u.group]) and not (u.self and cfg().partySelf == false) then build(u) end
    end
    -- Gradient curve: red at 0, amber at 50, jade at 100 %.
    if C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor then
        local ok, curve = pcall(C_CurveUtil.CreateColorCurve)
        if ok and curve then
            pcall(curve.AddPoint, curve, 0, CreateColor(C.neg[1], C.neg[2], C.neg[3], 1))
            pcall(curve.AddPoint, curve, 0.5, CreateColor(C.amber[1], C.amber[2], C.amber[3], 1))
            pcall(curve.AddPoint, curve, 1, CreateColor(C.pos[1], C.pos[2], C.pos[3], 1))
            M.curve = curve
        end
    end
    if M.DispelGlow then M.DispelGlow.Build() end
    -- Raid headers, after the aura modules.
    if M.Raid then ns.Debug.Guard("OwnFrames", M.Raid.Enable) end
    disableBlizzard()
    ns.Events:Register("PLAYER_TARGET_CHANGED", self, function()
        if frames.target then updateAll(frames.target) end
        if frames.tot then updateAll(frames.tot) end
    end)
    ns.Events:Register("PLAYER_FOCUS_CHANGED", self, function() if frames.focus then updateAll(frames.focus) end end)
    -- The target's target changed: unit event for "target" on the frame itself.
    if frames.tot then frames.tot:RegisterUnitEvent("UNIT_TARGET", "target") end
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function() for _, f in pairs(frames) do updateAll(f) end end)
    -- Roster and boss changes: one pass per burst. Raid members too.
    ns.Events:Register("GROUP_ROSTER_UPDATE", self, M._queueRoster)
    ns.Events:Register("INSTANCE_ENCOUNTER_ENGAGE_UNIT", self, M._queueBoss)
    syncThreatEvents()
    -- Target of target has no unit events: a light poll while it shows. Health and power per
    -- tick; the full update when the unit changes (a secret GUID: every fourth tick).
    local function totTick(f)
        local g = UnitGUID and UnitGUID(f.unit)
        local changed
        if plain(g) then
            changed = g ~= f.lastGUID
            f.lastGUID = g
        else
            f.tick = (f.tick or 0) + 1
            changed = f.tick % 4 == 0
            f.lastGUID = nil
        end
        if changed then updateAll(f) else updateHealth(f) updatePower(f) updateState(f) updateThreat(f) end
    end
    local tot = frames.tot
    if tot then
        tot:HookScript("OnShow", function(self)
            if not self.poll then self.poll = ns.Scheduler:Every(0.25, function() totTick(self) end, M) end
        end)
        tot:HookScript("OnHide", function(self)
            if self.poll then ns.Scheduler:Cancel(self.poll) self.poll = nil end
        end)
        -- Already shown (after a reload with a target): OnShow does not come again.
        if tot:IsShown() and UnitExists("targettarget") and not tot.poll then tot.poll = ns.Scheduler:Every(0.25, function() totTick(tot) end, M) end
    end
    for _, f in pairs(frames) do updateAll(f) end
end

function M:OnDisable()
    ns.Debug.Print("OwnFrames: Ausschalten wirkt nach /reload.")
end

-- /boro perf site.
ns.Perf:Scripts(function(f) return f.managed and "Raid" or "Unitframes" end, "OnEvent",
    function(visit) for _, f in pairs(frames) do visit(f) end end)
ns.Perf:Site("Unitframes", "Fenster ganz neu", function() return updateAll end, function(fn) updateAll = fn end)
ns.Perf:Site("Unitframes", "Gruppen-Durchlauf", function() return rosterPass end, function(fn) rosterPass = fn end)
ns.Perf:Site("Unitframes", "Aggro-Durchlauf", function() return threatPass end, function(fn) threatPass = fn end)
ns.Perf:Field("Unitframes", "Unitframes:Apply", M, "Apply")
