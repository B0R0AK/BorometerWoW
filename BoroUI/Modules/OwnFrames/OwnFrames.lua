local _, ns = ...
local L = ns.L

-- Borometer's own unit frames (wish 30.11.2026: player, target, target of target, focus; style
-- "plain and flat"): a flat health bar in class colour (reaction for NPCs) on a dark lane, a thin
-- power bar under it, name left and health right inside the bar, level beside it.
-- Clicks: SecureUnitButtonTemplate (left = target, right = Blizzard's unit menu). Target, target
-- of target and focus show and hide with their unit through RegisterUnitWatch (secure).
-- 12.x secrets: health and power can be secret in combat. Values go straight into the bars
-- (StatusBar takes secret numbers); texts come from UnitHealthPercent with Blizzard's ScaleTo100
-- curve and AbbreviateLargeNumbers (both allowed for addons), formatted with string.format; nothing
-- is compared or computed. Class and reaction are checked with issecretvalue first.
-- Blizzard's player, target and focus frames are disabled while these are on (reparented to a
-- hidden frame, events off), out of combat at login. Switching needs a /reload.
local M = ns:NewModule("OwnFrames")
ns.OwnFramesModule = M
local Theme = ns.Theme
local C = Theme.color

local UNITS = {
    { key = "player", unit = "player", label = "Spieler", pos = { "CENTER", "CENTER", -280, -180 } },
    { key = "target", unit = "target", label = "Ziel", pos = { "CENTER", "CENTER", 280, -180 } },
    { key = "tot", unit = "targettarget", label = "Ziel des Ziels", pos = { "CENTER", "CENTER", 470, -180 } },
    { key = "focus", unit = "focus", label = "Fokus", pos = { "CENTER", "CENTER", 280, -80 } },
    -- More frames (wish 30.11.2026): pet, party 1-4, boss 1-5. Party and boss hang in a column
    -- under one movable anchor each.
    { key = "pet", unit = "pet", label = "Begleiter", pos = { "CENTER", "CENTER", -280, -240 }, group = "pet" },
}
-- The party column holds five (wish 01.12.2026: "ich und 4 weitere"): the player first, then
-- party1-4. The player's row shows only while in a group.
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
    -- Raid tiers (Raid.lua, 02.12.2026): tiles, with the arrangement of the groups per tier.
    if key:find("^raid") then
        -- The health text stays on: it also says "Tot", "Geist" and "Offline".
        return { width = 84, health = 40, power = 4, showName = true, showHealth = true, showLevel = false,
            showPower = false, textSize = 0, layout = "tile", orient = "columns", perLine = 8, gap = 3, groupGap = 8,
            sort = "index" }
    end
    local small = key == "tot" or key == "pet"
    local mid = key:find("^party") or key:find("^boss")
    -- showName/showHealth/showLevel/showPower: texts per frame (wish 30.11.2026); textSize 0 = auto.
    -- Small frames 170 wide (02.12.2026: at 130 the round design cut names to "Na...").
    return { width = small and 170 or (mid and 180 or 230), health = small and 18 or (mid and 22 or 24),
        power = (key == "tot") and 0 or (small and 4 or (mid and 5 or 6)),
        showName = true, showHealth = not small, showLevel = not small and not mid, showPower = false,
        textSize = 0, layout = "split" }
end
local defaults = { enabled = true, text = "percent", classColor = true, style = "flat", frames = {},
    -- Colours (wish 30.11.2026): health class | reaction | fixed | gradient; fixed colour; lane
    -- (the empty part) comb | pitch | loss (dark red); power type | accent; bar texture.
    colorMode = nil, fixedColor = "jade", lane = "comb", powerColor = "type", barTexture = "flat",
    -- Name colour (wish 02.12.2026, healer template): text | class (players in their class colour).
    nameColor = "text",
    -- Textures and colours of the layers (wish 01.12.2026): shield, heal absorb, incoming heals,
    -- background (lane). Texture keys as in Look:BarChoices; colours { r, g, b } or nil = default.
    shieldTexture = "flat", shieldStripes = true, shieldAlpha = 0.7, healAbsorbTexture = "flat",
    healTexture = "flat", laneTexture = "flat",
    pet = true, party = true, partyInRaid = false, partySelf = true, partyAlways = false, boss = true, groupGap = 8,
    -- Party as tiles like Blizzard's raid-style party frames (wish 01.12.2026): list | tiles,
    -- tiles side by side (horizontal) or stacked (vertical), how many per line.
    partyStyle = "list", partyDir = "horizontal", partyPerRow = 5,
    -- Heal prediction (wish 01.12.2026): incoming heals (own and others') and heal absorbs.
    healPrediction = true,
    -- Threat (wish 01.12.2026, "Aggro auf Einheitenfenster sehen"): a coloured edge in Blizzard's
    -- threat colours (yellow, orange, red).
    threat = true,
    -- Threat edge on target, focus, target of target and boss (the player's threat on the enemy).
    -- Off by default (wish 02.12.2026: "Beim Zielfenster muss keine Aggro-Umrandung sein").
    threatEnemy = false,
    -- Phase A (wishes 02.12.2026, Status.lua and ClassPower.lua): tooltip on mouse over (also in
    -- combat), "Tot"/"Geist" instead of health, symbols for resurrection, summon and phase, a light
    -- edge on the current target and a hover edge (party, boss), Blizzard's class resources and
    -- totems under (or above) the player frame.
    tooltip = true, tooltipCombat = true, statusText = true, statusIcons = true, targetBorder = true, hover = true,
    classPower = true, classPowerPos = "below",
    -- Cast bars (wish 30.11.2026), Modules/OwnFrames/CastBar.lua. Since 02.12.2026 (cast bar
    -- designer): pet and boss bars, a place per bar (at the frame or on its own), element layouts
    -- (CastLayout.lua; the old height/icon/name/time switches are read once into the player's
    -- layout), state colours and the flash on success.
    cast = { player = true, target = true, focus = true, pet = false, boss = true, hideBlizzardPlayer = true,
        shared = true, flash = true, layouts = {}, colors = {},
        place = {
            player = { mode = "attached", side = "below", gap = 3, width = 230 },
            target = { mode = "attached", side = "below", gap = 3, width = 230 },
            focus = { mode = "attached", side = "below", gap = 3, width = 230 },
            pet = { mode = "attached", side = "below", gap = 3, width = 130 },
            boss = { mode = "attached", side = "below", gap = 3, width = 180 },
        } },
    -- Auras under target and focus (added 30.11.2026). Count, rows and filter are Blizzard's
    -- (its adopted container); perRow, max and onlyMine had no effect and were removed 02.12.2026.
    auras = { target = true, focus = true, size = 22 },
    -- BoroUI's raid frames (wish 02.12.2026, Raid.lua): a secure header per raid group, layouts
    -- per raid size (tiers, made on first use: raid.tiers = { { id =, max = } ... }, each with its
    -- own frames[<id>] setting), a place per tier or one for all.
    raid = { enabled = true, inParty = false, samePlace = false, previewCount = 0,
        groups = { true, true, true, true, true, true, true, true } } }
for _, u in ipairs(UNITS) do defaults.frames[u.key] = frameDefaults(u.key) end
ns.Config:Register("ownframes", defaults)

local function cfg() return ns.Config:Get("ownframes") end
-- The old switch classColor decides until a colour mode is chosen.
local function colorMode()
    local o = cfg()
    return o.colorMode or (o.classColor and "class" or "reaction")
end
M.ColorMode = colorMode
-- Party 1-4 share one setting, boss 1-5 another. The key, the defaults and the merge are done once
-- per setting table (performance review 01.12.2026: this ran on every health and power event and
-- built a defaults table each time); Apply merges again (a setting cleared to nil gets its default).
local NORM, DEFAULTS = {}, {}
local merged = setmetatable({}, { __mode = "k" })
-- Raid members (children of the raid headers) all read the setting of the raid tier in use.
local MEMBER, raidTier = {}, "raid20"
function M.SetRaidTier(id) raidTier = id end
function M.RaidTier() return raidTier end
function M.IsRaidMember(key) return MEMBER[key] == true end
-- Party rows, raid members and raid tiers: frames of group members.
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
    -- Once: small frames still on the old default width (130) take the new one.
    if (k == "tot" or k == "pet") and not t.wide170 then
        if t.width == 130 then t.width = 170 end
        t.wide170 = true
    end
    -- Once: the bosses get their debuffs beside the frame (BossAuras.lua, wish 02.12.2026).
    if k == "boss" and M.SeedBossAuras then M.SeedBossAuras(t) end
    -- Once: the group and every raid tier get their debuffs and buffs as elements, from the old
    -- group aura settings (GroupAuras.lua, 02.12.2026).
    if (k == "party" or k:find("^raid")) and M.SeedGroupAuras then M.SeedGroupAuras(t, k ~= "party") end
    merged[t] = true
    return t
end
local function remerge() wipe(merged) end

local frames = {}
local syncThreatEvents  -- below, with Apply
local preview = false  -- preview mode (M.SetPreview, below)
local plain = ns.IsPlain
-- The element register (Elements.lua): what a frame is made of, and which unit event reaches what.
local El = ns.OwnFrameElements
M.Elements = El

-- "dark": dark tiles with the missing health in the lane's colour (healer template, 02.12.2026).
local FIXED = { jade = C.pos, gold = C.gold, frost = C.info, crimson = C.neg, smoke = Theme.seriesRest, dark = C.ridge }
M.FIXED = FIXED
local CLASS_RGB = {}
-- A frame's own health colour (frames[<key>].colorMode / .fixedColor, wish 02.12.2026: "eigene
-- Lebensfarbe je Fenster") before the one for all.
local function frameMode(key)
    local o = key and M.FrameConfig(key)
    return (o and o.colorMode) or colorMode()
end
M.FrameColorMode = frameMode
local function healthColor(unit, key)
    local mode = frameMode(key)
    if mode == "fixed" then
        local o = key and M.FrameConfig(key)
        return FIXED[(o and o.fixedColor) or cfg().fixedColor] or C.pos
    end
    if mode == "class" then
        local isPlayer = UnitIsPlayer(unit)
        if plain(isPlayer) and isPlayer then
            local _, class = UnitClass(unit)
            if plain(class) and class then
                -- One table per class (code review 02.12.2026: a new one on every full update).
                local t = CLASS_RGB[class]
                if t then return t end
                local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
                if c then
                    t = { c.r, c.g, c.b }
                    CLASS_RGB[class] = t
                    return t
                end
            end
        end
    end
    local r = UnitReaction(unit, "player")
    -- The player towards themselves: no reaction from the game, friendly green instead of grey.
    if not ns.IsSecret(r) and r == nil and UnitIsUnit and plain(UnitIsUnit(unit, "player")) and UnitIsUnit(unit, "player") then return C.pos end
    if plain(r) then
        if r <= 3 then return C.neg elseif r == 4 then return C.amber end
        return C.pos
    end
    return Theme.seriesRest
end

M._healthColor = healthColor  -- tests

local POWER = { MANA = { 0.27, 0.50, 0.92 }, RAGE = { 0.80, 0.27, 0.22 }, ENERGY = { 0.90, 0.78, 0.35 },
    FOCUS = { 0.85, 0.52, 0.25 }, RUNIC_POWER = { 0.30, 0.72, 0.88 } }
local function powerColor(unit)
    local _, token = UnitPowerType(unit)
    if plain(token) then
        if POWER[token] then return POWER[token] end
        -- Other power types: Blizzard's colour, kept once per type (02.12.2026: a new table on
        -- every power event).
        local c = PowerBarColor and PowerBarColor[token]
        if c and c.r then
            local t = { c.r, c.g, c.b }
            POWER[token] = t
            return t
        end
    end
    return Theme.seriesRest
end

-- Absorb shield (wish 30.11.2026). Values may be secret, so the engine does the maths:
--   absorb      a bar with the health maximum whose left edge sits on the end of the health fill.
--               With Blizzard's heal prediction calculator (12.x) it gets the shield clamped to the
--               missing health, so it never runs past the bar.
--   overAbsorb  overflow inside the bar: when the shield is larger than the missing health (the
--               calculator's secret "clamped" flag), the whole shield is drawn from the right edge
--               of the bar over the health, and a bright edge marks it. Shown with
--               SetAlphaFromBoolean, the only way to use a secret flag.
-- Without the calculator (older client): the shield behind the fill, cut at the bar's edge.
-- Heal prediction and absorbs (wish 01.12.2026, "Heal Prediction"), one call of Blizzard's
-- calculator per event. All amounts may be secret: they go straight into status bars, which
-- chain on their fill textures - health fill -> own incoming heals -> others' incoming heals ->
-- shield. The calculator clamps heals to the missing health and, with prediction on, the shield
-- to what is still missing after the heals, so the chain ends at the bar's edge. A heal absorb
-- (healing that will be eaten) is drawn from the end of the health fill backwards.
-- setMax: the health maximum has to be set too (full update, UNIT_MAXHEALTH). The prediction and
-- health events in between only bring new values; the maximum has its own event (performance
-- work 02.12.2026: five SetMinMaxValues per health event on every raid tile).
local function updatePrediction(f, setMax)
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
        f.overAbsorb:SetValue(UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(u) or 0)
        if ns.IsSecret(clamped) or clamped ~= nil then
            f.overAbsorb:SetAlphaFromBoolean(clamped, 1, 0)
            f.overEdge:SetAlphaFromBoolean(clamped, 1, 0)
        end
    else
        a:SetValue(UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(u) or 0)
    end
end

-- What the health events need from the settings, kept on the frame (performance work
-- 02.12.2026: the setting tables were looked up on every health event): the health text's mode
-- (a frame's own, frames[<key>].text, before the one for all) and "colour by health". Read again
-- by the layout and by every full update.
local function readModes(f)
    f.textMode = M.FrameConfig(f.key).text or cfg().text
    f.gradient = frameMode(f.key) == "gradient"
end

-- The health text. Offline above everything, then dead or ghost (Status.lua), then the health in
-- the frame's mode. Numbers may be secret: they go to the font string with their pattern
-- (SetFormattedText, the engine formats), nothing is compared or built in Lua.
local function healthText(f, u)
    local fs = f.hpText
    if f.offline then fs:SetText(L("Offline")) return end
    local status = M.StatusText and M.StatusText(f)
    if status then fs:SetText(status) return end
    local mode = f.textMode
    if mode == "percent" then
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

-- Everything that follows a new health value: gradient colour, prediction bars, texts.
local function healthRest(f, u, setMax)
    -- Gradient by health: a colour curve evaluated by the engine (the colour may be secret; it
    -- goes straight into the bar texture).
    if f.gradient and M.curve and UnitHealthPercent then
        local col = UnitHealthPercent(u, true, M.curve)
        if col and col.GetRGBA then f.health:GetStatusBarTexture():SetVertexColor(col:GetRGBA()) end
    end
    updatePrediction(f, setMax)
    healthText(f, u)
    if M.UpdateTexts then M.UpdateTexts(f, "health") end
end

-- Maximum and value (full update, UNIT_MAXHEALTH, the target of target's poll).
local function updateHealth(f)
    local u = f.unit
    if not UnitExists(u) then return end
    f.health:SetMinMaxValues(0, UnitHealthMax(u))
    f.health:SetValue(UnitHealth(u))
    healthRest(f, u, true)
end

-- UNIT_HEALTH (and UNIT_FLAGS: released as a ghost, the text says so): the value only.
local function healthValue(f)
    local u = f.unit
    if not UnitExists(u) then return end
    f.health:SetValue(UnitHealth(u))
    healthRest(f, u, false)
end

-- UNIT_HEAL_PREDICTION and the absorb events only touch the prediction bars.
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
    -- Blizzard's design: Blizzard's bar atlas per power type, untinted (Styles.lua).
    if not (M.PowerLook and M.PowerLook(f, u)) then
        local c = cfg().powerColor == "accent" and C.amber or powerColor(u)
        f.power:SetStatusBarColor(c[1], c[2], c[3])
    end
    if f.powerText and f.powerText:IsShown() then
        f.powerText:SetText(AbbreviateLargeNumbers and AbbreviateLargeNumbers(UnitPower(u)) or "")
    end
end

-- UNIT_POWER_UPDATE, the most frequent unit event in a raid: the value only. The maximum and the
-- power type (colour) have their own events (UNIT_MAXPOWER, UNIT_DISPLAYPOWER -> updatePower).
local function powerValue(f)
    local u = f.unit
    if not UnitExists(u) then return end
    if M.UpdateTexts then M.UpdateTexts(f, "power") end
    if M.UpdateBars then M.UpdateBars(f, "power") end
    if not f.showsPower then return end
    local v = UnitPower(u)
    f.power:SetValue(v)
    if f.powerText:IsShown() then
        f.powerText:SetText(AbbreviateLargeNumbers and AbbreviateLargeNumbers(v) or "")
    end
end

-- Threat edge. Whose threat: the player's on hostile target, focus, boss and target of target;
-- the unit's own on the player, pet and party rows. Blizzard: queries with one unit token, or
-- the player against a target, are generally not secret (SecretPredicates); a secret status is
-- never compared, the edge then stays off.
local function threatUnits(f)
    local u = f.unit
    -- f.threatSelf: player, pet, group (set once when the frame is made; the pass over all frames
    -- did two pattern searches per frame, ten times a second in combat).
    if f.threatSelf then return u, nil end
    local hostile = UnitCanAttack("player", u)
    if plain(hostile) and hostile then return "player", u end
end

local function updateThreat(f)
    local edge = f.threatEdge
    if not edge then return end
    local who, mob = threatUnits(f)
    local o = cfg()
    local off = o.threat == false or not UnitExists(f.unit) or (mob and not o.threatEnemy)
    if off then
        if f.threatLast and M.RoundThreat then M.RoundThreat(f, nil) end
        f.threatLast = nil
        edge:Hide()
        return
    end
    local status = who and UnitThreatSituation and UnitThreatSituation(who, mob)
    if not plain(status) or status <= 0 then
        if f.threatLast and M.RoundThreat then M.RoundThreat(f, nil) end
        f.threatLast = nil
        edge:Hide()
        return
    end
    -- Paint only on a change (the pass runs up to ten times a second in combat).
    if f.threatLast == status and edge:IsShown() then return end
    f.threatLast = status
    local r, g, b = 1, 0, 0
    if GetThreatStatusColor then r, g, b = GetThreatStatusColor(status) end
    local c = f.threatColor
    c[1], c[2], c[3], c[4] = r, g, b, 1
    for _, p in ipairs(edge.plates) do p:SetRing(c) end
    -- Blizzard's design shows Blizzard's glow atlas instead of the rings (Styles.lua).
    if edge.flash then edge.flash:SetVertexColor(r, g, b, 1) end
    -- Round design: the colour goes onto the portrait ring and the bar edges, not a square box
    -- around the whole frame (tested 02.12.2026: the box did not fit the round frame).
    if M.RoundThreat and M.RoundThreat(f, c) then edge:Hide() return end
    edge:Show()
end
M.UpdateThreat = updateThreat

-- Range and connection (wish 01.12.2026: a far away or offline group member looked like one
-- standing beside you). Out of range the frame fades to half, offline it is grey with "Offline"
-- instead of the health. Range is known for group members only (UnitInRange); the target or
-- focus is checked when it is one. A secret answer goes to the engine (SetAlphaFromBoolean),
-- never compared.
local FAR_ALPHA = 0.45
local function inGroup(u)
    local a, b = UnitInParty and UnitInParty(u), UnitInRaid and UnitInRaid(u)
    if ns.IsSecret(a) or ns.IsSecret(b) then return false end
    return (a and true) or (b ~= nil and true) or false
end
-- Connection state first (02.12.2026: "Offline" stayed after reconnecting, the health text was
-- written with the old flag before updateState ran).
local function readOffline(f)
    local u = f.unit
    if f.key == "player" or not UnitExists(u) then f.offline = false return false end
    local online = UnitIsConnected(u)
    f.offline = (plain(online) and not online) and true or false
    return f.offline
end
-- Range of a frame whose unit is online (the part UNIT_IN_RANGE_UPDATE needs).
local function applyRange(f, u)
    -- The own row in the group is never out of range (reported 02.12.2026: the own party tile
    -- stood half transparent; UnitInRange gives no usable answer for the player).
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
        f.hpText:SetText(L("Offline"))
        return
    end
    applyRange(f, u)
end
-- UNIT_IN_RANGE_UPDATE: only the alpha. Offline frames keep their look (UNIT_CONNECTION brings
-- the state back), the connection is not asked again per range event.
local function updateRange(f)
    local u = f.unit
    if f.offline or f.key == "player" or not UnitExists(u) then return end
    applyRange(f, u)
end
M.UpdateState = updateState

-- Name in class colour (setting nameColor "class"): players only, never in Blizzard's design (its
-- own name colour, StyleBlizzard.lua); otherwise the text colour (also after switching back).
-- Class is checked with issecretvalue first.
local function paintName(f, u)
    if M.StyleFor and M.StyleFor(f.key).blizzard then return end
    local isPlayer = cfg().nameColor == "class" and UnitIsPlayer(u)
    if plain(isPlayer) and isPlayer then
        local _, class = UnitClass(u)
        local cc = plain(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if cc then
            f.name:SetTextColor(cc.r, cc.g, cc.b)
            return
        end
    end
    f.name:SetTextColor(C.text[1], C.text[2], C.text[3])
end

local updateAuras  -- below, with the aura buttons

-- The frame's own elements, in the order of the full update (Elements.lua). The other files of
-- this folder sign in theirs: Icons 90, Texts 100, Bars 110, BuffTint 120, AuraElements 130,
-- PrivateAuras 140, DispelGlow 150, Status 160, StyleBlizzard 170.
El:Register({ name = "name", order = 10, events = { UNIT_NAME_UPDATE = true },
    update = function(f)
        local u = f.unit
        f.name:SetText(UnitName(u))
        paintName(f, u)
        -- Who stands behind the token now (the roster pass skips frames whose player stayed).
        local g = UnitGUID and UnitGUID(u)
        f.guid = plain(g) and g or nil
    end })
El:Register({ name = "level", order = 20, events = { UNIT_LEVEL = true },
    update = function(f)
        local level = UnitLevel(f.unit)
        if plain(level) and level <= 0 then f.level:SetText("??") else f.level:SetText(level) end
    end })
-- Health colour: class or reaction. A late name brings the class, a new faction the reaction, a
-- reconnect takes the offline grey away.
El:Register({ name = "color", order = 30, events = { UNIT_NAME_UPDATE = true, UNIT_FACTION = true, UNIT_CONNECTION = true },
    update = function(f)
        readModes(f)
        local c = healthColor(f.unit, f.key)
        -- Blizzard's design: its green fill stays untinted in the fixed colour mode (Styles.lua).
        if M.HealthTint then c = M.HealthTint(f, c) end
        f.health:SetStatusBarColor(c[1], c[2], c[3])
        if f.gradient then f.health:GetStatusBarTexture():SetVertexColor(1, 1, 1, 1) end
    end })
El:Register({ name = "portrait", order = 40, events = { UNIT_PORTRAIT_UPDATE = true },
    update = function(f)
        if f.portrait and f.portrait:IsShown() and SetPortraitTexture then SetPortraitTexture(f.portrait, f.unit) end
    end })
-- Connection state first (the health text says "Offline"), then maximum, value, prediction, text.
local function healthFull(f)
    readOffline(f)
    updateHealth(f)
end
El:Register({ name = "health", order = 50, update = healthFull,
    events = { UNIT_HEALTH = healthValue, UNIT_MAXHEALTH = updateHealth, UNIT_FLAGS = healthValue,
        UNIT_CONNECTION = healthFull, UNIT_HEAL_PREDICTION = predictionValue,
        UNIT_ABSORB_AMOUNT_CHANGED = predictionValue, UNIT_HEAL_ABSORB_AMOUNT_CHANGED = predictionValue } })
-- Power: only frames that show it (bar, power text, a power text slot, the second power bar)
-- listen at all; f.wantsPower is set by the layout.
El:Register({ name = "power", order = 60, update = updatePower, wanted = function(f) return f.wantsPower end,
    events = { UNIT_POWER_UPDATE = powerValue, UNIT_MAXPOWER = updatePower, UNIT_DISPLAYPOWER = updatePower } })
El:Register({ name = "auraRow", order = 70, update = function(f) updateAuras(f) end })
El:Register({ name = "threat", order = 80, update = updateThreat, events = { UNIT_FACTION = true } })
-- Range and connection last: offline greys the bar the colour element painted.
El:Register({ name = "state", order = 180, update = updateState,
    events = { UNIT_IN_RANGE_UPDATE = updateRange, UNIT_CONNECTION = true },
    visibleOnly = { UNIT_IN_RANGE_UPDATE = true } })
-- Another unit behind the token: everything.
El:Full("UNIT_TARGET")
El:Full("UNIT_PET")

local updateAll = El.UpdateAll

-- Auras under target and focus. In 12.x an addon may not read the target's auras in combat at
-- all (tested 30.11.2026: "Auras cannot be accessed when secret while tainted"). Blizzard's target
-- and focus frames therefore stay alive (events on, invisible, no mouse) and their own aura
-- container (an AuraContainer widget, filled by Blizzard's code, durations and stacks included)
-- is moved under Borometer's frame. Blizzard re-anchors it in AnchorAuraContainer; a post-hook
-- puts it back. Size: the holder's scale.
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
    -- Blizzard's own configuration (02.12.2026): its invisible target of target frame still
    -- counts as shown and narrows the first rows to 101 px (TargetFrame.lua, TOT_AURA_ROW_WIDTH),
    -- and "buffs on top" mirrors the container upwards. Both make no sense under BoroUI's frame:
    -- after each ConfigureAuraContainer the rows get the full width and grow down. Only the
    -- container's own layout setters, with plain numbers; nothing of Blizzard's frame is changed.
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
    -- Designer aura elements (AuraElements.lua) take over from Blizzard's adopted row.
    f.auraHolder:SetShown((o[f.key] and not f.auraTakenOver) and true or false)
    f.auraHolder:SetScale(math.max(0.5, math.min(2, (o.size or AURA_BASE) / AURA_BASE)))
end

-- Designs (wish 30.11.2026: portrait, glowing metal, minimal/glass, compact with class colour).
-- One setting for all four frames; each design is a set of numbers and switches read by layout.
--   pad: inner margin; head: a head line above the bar (name, level; glass also health);
--   portrait: unit portrait left of the bars; metal: the forged plate with light edge and shadow;
--   alpha: plate opacity; lane: opacity of the empty bar; powerMax: cap for the power bar height
--   (compact had 2 px; removed 01.12.2026: the power bar setting must take effect in every design).
local STYLES = {
    flat = { pad = 2, alpha = 0.9, lane = 1 },
    portrait = { pad = 3, alpha = 0.9, lane = 1, portrait = true },
    metal = { pad = 5, alpha = 1, lane = 1, head = true, metal = true, nameDisplay = true },
    glass = { pad = 2, alpha = 0.35, lane = 0.35, head = true, hpInHead = true, ring = C.hair },
    compact = { pad = 1, alpha = 0.9, lane = 1, ring = false },
    -- Phase B (wish 02.12.2026: "Runde Frames? Blizzard Skin?"), drawn by Styles.lua:
    --   round: a round portrait in a metal ring beside bars with round ends, no plate;
    --   blizzard: Blizzard's frame art, bar atlases and masks in Blizzard's fixed geometry.
    round = { pad = 0, alpha = 0, lane = 1, ring = false, round = true },
    blizzard = { pad = 0, alpha = 0, lane = 1, ring = false, blizzard = true },
}
M.STYLES = STYLES
local function styleOf() return STYLES[cfg().style] or STYLES.flat end
-- The design of one frame: party tiles keep the flat look in round and Blizzard (a tile has no
-- portrait place, and Blizzard has no tile art).
local function styleFor(key)
    local S = styleOf()
    if key and key:find("^raid") then
        -- A raid tier may have its own design; tiles have no place for round or Blizzard art.
        S = STYLES[M.FrameConfig(key).style or false] or S
        if S.round or S.blizzard then return STYLES.flat end
        return S
    end
    if (S.round or S.blizzard) and key and key:find("^party") and cfg().partyStyle == "tiles" then return STYLES.flat end
    return S
end
M.StyleFor = styleFor

-- Geometry of a frame from its settings and the design: one place for the real frames and the
-- designer's preview (02.12.2026: the preview had no inner margin, head line or portrait).
-- key: a frame key, also "party" and "boss" of the designer.
-- Fields: w, h (frame), barX/barY/barW and health (health bar), powerX/powerY/powerW and power
-- (power bar, 0 = none), portrait (its column width, 0 = none) with portraitX/Y/Size, pad, head,
-- size (text), small; fixed = true when the design ignores width and heights (Blizzard).
function M.Geometry(key, o)
    o = o or M.FrameConfig(key)
    local S = styleFor(key)
    if S.blizzard and M.BlizzardGeometry then
        local g = M.BlizzardGeometry(key, o)
        if g then return g end
    end
    local small = key == "tot" or key == "pet"
    local powerH = o.power > 0 and math.min(o.power, S.powerMax or o.power) or 0
    local hasPower = powerH > 0 and key ~= "tot"
    local size = math.max(10, math.min(15, o.health - 8))
    if S.round then
        -- Round: the portrait is a circle somewhat larger than the bars (they sit centred beside
        -- it), in a 3 px metal ring; target and focus carry it on the right, like Blizzard's.
        local sep = 2
        local barsH = o.health + (hasPower and (powerH + sep) or 0)
        local ring = 3
        local d = barsH + (small and 6 or 12)
        local outer = d + ring * 2
        local mirror = key == "target" or key == "focus"
        local gap = 5
        local barW = math.max(1, o.width - outer - gap)
        local barX = mirror and 0 or (outer + gap)
        local barY = -math.floor((outer - barsH) / 2 + 0.5)
        return { w = o.width, h = outer, pad = 0, head = 0, portrait = outer, power = hasPower and powerH or 0,
            health = o.health, size = size, small = small, barX = barX, barY = barY, barW = barW,
            powerX = barX, powerY = barY - o.health - sep, powerW = barW, round = true, mirror = mirror,
            portraitX = mirror and (o.width - outer + ring) or ring, portraitY = -ring, portraitSize = d }
    end
    local headH = (S.head and not small) and (size + 8) or 0
    local barsH = o.health + (hasPower and (powerH + 1) or 0)
    local pw = (S.portrait and not small) and (barsH + S.pad * 2 + headH) or 0
    local shift = pw > 0 and (pw - S.pad + 2) or 0
    local barX, barY, barW = S.pad + shift, -S.pad - headH, math.max(1, o.width - S.pad * 2 - shift)
    return { w = o.width, h = headH + barsH + S.pad * 2, pad = S.pad, head = headH, portrait = pw,
        power = hasPower and powerH or 0, health = o.health, size = size, small = small,
        barX = barX, barY = barY, barW = barW, powerX = barX, powerY = barY - o.health - 1, powerW = barW,
        portraitX = S.pad + 1, portraitY = -S.pad - 1, portraitSize = math.max(1, pw - S.pad * 2 - 2) }
end

-- Colour of the lane (the empty part of the bars), also for the round design's lanes.
local LOSS = { 0.32, 0.08, 0.06 }
-- A frame's own lane (frames[<key>].lane / .laneRGB, wish 02.12.2026: "Hintergrund auch je
-- Fenster") before the one for all.
function M.LaneColor(key)
    local c0 = cfg()
    local o = key and M.FrameConfig(key)
    if o and o.lane then c0 = o end
    return (c0.lane == "custom" and type(c0.laneRGB) == "table" and c0.laneRGB) or (c0.lane == "pitch" and C.pitch)
        or (c0.lane == "loss" and LOSS) or C.comb
end

-- Layout of one frame from its settings (out of combat: the frame is protected).
local function layout(f)
    local o, S = M.FrameConfig(f.key), styleFor(f.key)
    local g = M.Geometry(f.key, o)
    local small = g.small
    local powerH = g.power
    local hasPower = powerH > 0 and f.power ~= nil
    local size = g.size
    local headH = g.head
    local pw = g.portrait
    -- Raid members (f.managed): size and scale belong to the secure header (Raid.lua sets them out
    -- of combat and in the header's initialConfigFunction), never to this layout.
    if not f.managed then
    f:SetSize(g.w, g.h)
    -- Scale per frame, 50-200 % (wish 01.12.2026). Party and boss rows hang at their group's
    -- anchor (offsets scale with them); single frames keep their centre on screen.
    local scale = math.max(0.5, math.min(2, o.scale or 1))
    -- The first layout (build, saved places already in the scaled units) only sets it.
    if math.abs((f:GetScale() or 1) - scale) > 0.001 then
        if not f.scaleSet or (f.def and f.def.group) then f:SetScale(scale)
        else ns.Mover:SetScaleKeepingCenter(f, "Unit_" .. f.key, scale) end
    end
    f.scaleSet = true
    end

    f.plate:SetShown(not S.metal)
    f.metalPlate:SetShown(S.metal and true or false)
    f.plate:SetFill(C.pitch, S.alpha)
    f.plate:SetRing(S.ring == false and { 0, 0, 0, 0 } or (S.ring or C.hairStrong))
    -- Lane (the empty part of the bars) and bar texture from the colour settings.
    local c0 = cfg()
    local laneC = M.LaneColor(f.key)
    local function path(key) return ns.Look and ns.Look.BarPath and ns.Look:BarPath(key) or Theme.bar end
    local tex = path(c0.barTexture)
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
    f.health:SetStatusBarTexture(tex)
    if f.power then f.power:SetStatusBarTexture(tex) end
    -- Shield, heal absorb and incoming heals: texture and colour (stripes: Blizzard's shield
    -- overlay, tiled, over the fill).
    local sc = type(c0.shieldRGB) == "table" and c0.shieldRGB or C.info
    local sa = c0.shieldAlpha or 0.7
    for _, b in ipairs({ f.absorb, f.overAbsorb }) do
        b:SetStatusBarTexture(path(c0.shieldTexture))
        b:SetStatusBarColor(sc[1], sc[2], sc[3], b == f.absorb and sa or sa * 0.85)
    end
    if f.stripes then
        f.stripes:SetShown(c0.shieldStripes ~= false)
        f.overStripes:SetShown(c0.shieldStripes ~= false)
    end
    local hc = type(c0.healAbsorbRGB) == "table" and c0.healAbsorbRGB or C.danger
    f.healAbsorb:SetStatusBarTexture(path(c0.healAbsorbTexture))
    f.healAbsorb:SetStatusBarColor(hc[1], hc[2], hc[3], 0.6)
    local ic = type(c0.healRGB) == "table" and c0.healRGB or C.pos
    f.myHeal:SetStatusBarTexture(path(c0.healTexture))
    f.myHeal:SetStatusBarColor(ic[1], ic[2], ic[3], 0.62)
    f.otherHeal:SetStatusBarTexture(path(c0.healTexture))
    f.otherHeal:SetStatusBarColor(ic[1], ic[2], ic[3], 0.34)

    f.portrait:SetShown(pw > 0)
    f.portraitPlate:SetShown(pw > 0)
    if pw > 0 then
        f.portrait:ClearAllPoints()
        f.portrait:SetPoint("TOPLEFT", g.portraitX, g.portraitY)
        f.portrait:SetSize(g.portraitSize, g.portraitSize)
    end

    -- Health and power from the shared geometry (all designs; Blizzard's has fixed numbers).
    local healthH = g.health
    f.health:ClearAllPoints()
    f.health:SetPoint("TOPLEFT", g.barX, g.barY)
    f.health:SetSize(g.barW, healthH)
    -- The absorb bar spans the health bar's width (fixed numbers: the bar holds secret values,
    -- its size is not read back).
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
            -- With heals in the chain the shield may only fill what the heals leave missing.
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
        f.power:SetSize(g.powerW, math.max(1, powerH))
    end

    -- Texts: in the bar (flat, portrait, compact), the name above it (metal), all above it (glass).
    -- Per frame (wish 30.11.2026): name, health, level and power text on/off, own size, and the
    -- layout: split (name left, health right), reverse (health left, name right), center (name
    -- centred, health under it in the power bar's place is not used: health beside the level).
    f.name:ClearAllPoints()
    f.level:ClearAllPoints()
    f.hpText:ClearAllPoints()
    local lay = o.layout or "split"
    if headH > 0 then
        f.name:SetPoint("BOTTOMLEFT", f.health, "TOPLEFT", 1, 3)
        f.level:SetPoint("LEFT", f.name, "RIGHT", 6, 0)
        if S.hpInHead then
            f.hpText:SetPoint("BOTTOMRIGHT", f.health, "TOPRIGHT", -1, 3)
        else
            f.hpText:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
        end
        f.name:SetPoint("RIGHT", f.health, "RIGHT", -70, 0)
        f.name:SetJustifyH("LEFT")
    elseif lay == "tile" then
        -- Tile (raid style): name centred near the top, health centred near the bottom.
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
        -- Without the level the health text takes its place at the edge (02.12.2026: the hidden
        -- level still held its width, a big health text stood off the edge).
        if o.showLevel ~= false then
            f.hpText:SetPoint("RIGHT", f.level, "LEFT", -6, 0)
        else
            f.hpText:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
        end
    end
    if (o.textSize or 0) > 0 then size = o.textSize end
    if S.nameDisplay and not small then
        f.name:SetFont(Theme.display, size + 2, Theme:Flags("OUTLINE"))
    else
        f.name:SetFont(Theme.bodyBold, size, Theme:Flags(""))
    end
    f.hpText:SetFont(Theme.bodyBold, size, Theme:Flags(""))
    f.level:SetFont(Theme.display, size, Theme:Flags("OUTLINE"))
    f.name:SetShown(o.showName ~= false)
    f.hpText:SetShown(o.showHealth ~= false)
    f.level:SetShown(o.showLevel ~= false)
    if f.powerText then
        local showP = o.showPower and hasPower and powerH >= 8
        f.powerText:SetShown(showP and true or false)
        f.powerText:SetFont(Theme.bodyBold, math.max(8, math.min(12, powerH - 1)), Theme:Flags("OUTLINE"))
    end
    -- The elements' layouts, in their order (Elements.lua): the round and Blizzard designs
    -- (Styles.lua, 20), the designer's text entries (below, 30), texts 40, bars 50, buff colour 60,
    -- aura elements 70, private auras 80, symbols 90, status 100.
    El.Layout(f, o, g, S)
    -- What the events need from the settings: text mode and gradient, which frames listen to
    -- power events at all (the registrations follow).
    readModes(f)
    f.showsPower = (hasPower and f.powerText ~= nil) and true or false
    f.wantsPower = (hasPower or (f.power2 and f.power2.wanted) or (M.WantsPowerText and M.WantsPowerText(o)))
        and true or false
    El.Resync(f)
end

-- Designer (docs/vorhaben/2026-12-01-einheitenfenster-designer.md): an element with its own
-- entry sits at x, y from the frame's top left, in its own size, shown or not; the frame layout
-- stays for elements without an entry. After the designs' layout (their fonts), before the rest.
El:Register({ name = "designerTexts", order = 15, layoutOrder = 30, layout = function(f, o, g)
    local els = o.elements
    if type(els) ~= "table" then return end
    for key, fs in pairs(M.TextElements(f)) do
        local e = els[key]
        if type(e) == "table" then
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", f, "TOPLEFT", e.x or 0, e.y or 0)
            -- Size, font and outline of the text (Texts.lua, OF.StyleText; "Wie alle" keeps the
            -- layout's font, also Blizzard's in that design).
            if M.StyleText then M.StyleText(fs, e) end
            if key == "name" then
                fs:SetWidth(e.w or math.max(20, g.w - 12))
                fs:SetJustifyH(e.justify or "LEFT")
            end
            if e.show ~= nil then fs:SetShown(e.show and true or false) end
        end
    end
end })

-- (Symbols are placed by Icons.lua after the texts.)
-- The text elements of a frame the designer knows (key -> font string).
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

-- Party and boss frames hang in a column under one movable anchor per group.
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
    a:SetSize(M.Geometry(u.key, o).w * math.max(0.5, math.min(2, o.scale or 1)), 20)
    -- Gap: the party has its own (wish 01.12.2026), the bosses keep groupGap.
    local gap = (u.group == "party" and cfg().partyGap) or cfg().groupGap or 8
    -- The real size from layout (design paddings, head line, capped bars), not recomputed: a
    -- recomputed height left gaps when the bars differed (tested 01.12.2026).
    local w, h = f:GetWidth(), f:GetHeight()
    if not w or w <= 0 then w = M.Geometry(u.key, o).w end
    if not h or h <= 0 then h = o.health + (o.power > 0 and (o.power + 1) or 0) + 4 end
    -- Room for a cast bar at a boss frame (CastBar.lua, 02.12.2026).
    if M.GroupExtra then h = h + (M.GroupExtra(u) or 0) end
    -- Room for the aura blocks above each party frame (AuraModel.lua, side "above").
    local above = (u.group == "party" and M.AuraRoomAbove) and M.AuraRoomAbove(u.key) or 0
    f:ClearAllPoints()
    if u.group == "party" and cfg().partyStyle == "tiles" then
        -- Tiles in lines of partyPerRow, side by side or stacked.
        local per = math.max(1, cfg().partyPerRow or 5)
        local i = u.index - 1
        local along, across = i % per, math.floor(i / per)
        local col, row = along, across
        if cfg().partyDir == "vertical" then col, row = across, along end
        f:SetPoint("TOPLEFT", a, "TOPLEFT", col * (w + gap), -row * (h + gap + above) - above)
        return
    end
    f:SetPoint("TOPLEFT", a, "TOPLEFT", 0, -(u.index - 1) * (h + gap + above) - above)
end

-- Preset "Kacheln wie Blizzards Raidfenster": square-ish tiles, name centred on top, health
-- under it, debuffs inside at the bottom left, own buffs inside at the top right.
function M.ApplyTilePreset()
    local c = cfg()
    c.partyStyle = "tiles"
    local p = M.FrameConfig("party")
    p.width, p.health, p.power = 92, 46, 4
    p.layout, p.showName, p.showHealth, p.showLevel, p.textSize = "tile", true, true, false, 0
    -- One row of three inside the tile, as many rows as before.
    for kind, size in pairs({ debuffs = 16, buffs = 14 }) do
        local e = M.AuraEntry("party", kind, true)
        local rows = M.AuraRows(e, kind)
        M.SetAuraSide(e, kind, "inside")
        e.size, e.perRow, e.max = size, 3, 3 * rows
    end
    M:Apply()
end

-- Macro condition of a party row: a member shows while it exists, the player's own row while in
-- a group; in a raid only when "party in a raid too" is on.
function M.PartyCondition(u)
    -- BoroUI's raid frames instead of the party frames (Raid.lua, "in der Gruppe").
    if M.Raid and M.Raid.TakesParty() then return "hide" end
    local raid = cfg().partyInRaid
    if u.self then
        -- "Immer zeigen" (wish 01.12.2026): the own row also alone, out of any group.
        if cfg().partyAlways then return raid and "show" or "[group:raid] hide; show" end
        return raid and "[group] show; hide" or "[group:raid] hide; [group:party] show; hide"
    end
    return raid and ("[@" .. u.unit .. ",exists] show; hide")
        or ("[group:raid] hide; [@" .. u.unit .. ",exists] show; hide")
end

-- Everything a unit button shows (bars, texts, symbols, edges). Shared by the frames built here
-- and the raid members the secure headers create (Raid.lua, M.Adopt): nothing in here is
-- protected, so it also runs on a child the header makes in combat.
local function decorate(f, u)
    f.key, f.unit, f.def = u.key, u.unit, u
    -- Asked on every range event and threat pass: kept, not searched for in the key each time.
    f.isGroup = M.IsGroupKey(u.key)
    f.threatSelf = (u.key == "player" or u.key == "pet" or f.isGroup) and true or false
    f.plate = Theme:Plate(f, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.9, ring = C.hairStrong })
    -- Glowing metal (DESIGN.md card): lift-1 gradient, gold light edge, cast shadow.
    f.metalPlate = Theme:Plate(f, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong,
        lit = true, shadow = "soft" })
    f.portrait = f:CreateTexture(nil, "ARTWORK")
    f.portrait:SetTexCoord(0.12, 0.88, 0.12, 0.88)
    f.portraitPlate = Theme:Plate(f, { anchor = f.portrait, inset = -1, fill = C.comb, ring = C.hairStrong })
    f.health = bar(f, 1)
    local clip = CreateFrame("Frame", nil, f.health)
    clip:SetAllPoints(f.health)
    clip:SetClipsChildren(true)
    -- Levels (wish 01.12.2026: health, shields and heal absorbs always visible, also under a buff
    -- or debuff colour): health +1, buff colour +2 (its buttons +4), dispel colour +3 (+5),
    -- shields and heal prediction from +20 (well above the colour layers, whose aura buttons the
    -- container may raise; tested 01.12.2026: a magic colour hid a shield), texts +24, threat edge
    -- +25, auras +26.
    clip:SetFrameLevel(f:GetFrameLevel() + 20)
    f.absorb = CreateFrame("StatusBar", nil, clip)
    f.absorb:SetStatusBarTexture(Theme.bar)
    -- Shield blue (C.info) at 70 %: white vanished on the priest's white class colour (tested
    -- 30.11.2026), the earlier blue strip at the bottom edge read as the mana bar.
    f.absorb:SetStatusBarColor(C.info[1], C.info[2], C.info[3], 0.7)
    -- Incoming heals before the shield (anchors set in layout: the chain depends on the setting).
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
    -- Heal absorb: from the end of the health fill to the left, over the health.
    f.healAbsorb = predictBar(C.danger, 0.6)
    f.healAbsorb:SetReverseFill(true)
    f.healAbsorb:SetPoint("TOPRIGHT", f.health:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    f.healAbsorb:SetFrameLevel(clip:GetFrameLevel() + 2)
    -- The end of the health fill catches the light (DESIGN.md: "der Schein am Balkenende"):
    -- a 1 px lite edge on the fill's right side.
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
    -- Stripes over the shield (Blizzard's raid frame overlay, tiled both ways).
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
    f.overEdge:SetVertexColor(0.55, 0.85, 1, 1)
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
    -- The elements build their parts (Elements.lua): symbols (Icons.lua, 10), status symbol, target
    -- and hover edges, tooltip (Status.lua, 20), more texts (Texts.lua, 30), more bars (Bars.lua, 40).
    El.Build(f, text)
    -- Threat edge: a 2 px ring just outside the frame, its own frame so it sits over the plates.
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

-- Unit events of a frame, filtered to its unit; a raid member's unit changes (WatchUnit again).
-- Which events: the ones the elements asked for (Elements.lua).
local watchUnit = El.Watch
M.WatchUnit = watchUnit
local onEvent = El.OnEvent

-- Shown: the full update, and the events only visible frames get (range). Hidden: those go off.
local function onShow(self)
    El.WatchVisible(self, true)
    updateAll(self)
end
local function onHide(self) El.WatchVisible(self, false) end

-- Party rows and raid members, and the boss rows: the passes below walk these arrays.
local groupFrames, bossFrames = {}, {}

-- A raid member: a child of a secure group header (Raid.lua) gets the same building blocks. The
-- header owns its size, place, visibility and the unit attribute; u.unit is the unit now.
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

local function build(u)
    local f = CreateFrame("Button", "BorometerUnit_" .. u.key, UIParent, "SecureUnitButtonTemplate")
    f:SetAttribute("unit", u.unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f:RegisterForClicks("AnyUp")
    decorate(f, u)
    layout(f)
    if u.group == "party" or u.group == "boss" then
        M.PlaceInGroup(f, u)
    else
        ns.Mover:Register(f, "Unit_" .. u.key, u.pos, L(u.label))
    end
    if u.group == "party" then
        -- Party frames: hidden in a raid unless wanted (state driver, secure).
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
    -- Alpha 0 (kept, Blizzard sets alpha itself in places) and no mouse, so Borometer's frame
    -- gets the clicks; events stay on, Blizzard keeps the frame's auras up to date.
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
        -- Blizzard's class resources and totems come back under BoroUI's player frame (ClassPower.lua).
        if M.ClassPower and frames.player then M.ClassPower.Adopt(frames.player, hidden) end
    end
    -- Blizzard's party and boss frames, when Borometer shows its own (raid-style party frames
    -- are Blizzard's raid frames and stay).
    if cfg().party and ns.Skin.IsWidget(PartyFrame) then
        PartyFrame:SetParent(hidden)
        -- Like the boss frames: Edit Mode puts it back into its container (02.12.2026).
        invisible(PartyFrame)
    end
    if cfg().boss and ns.Skin.IsWidget(BossTargetFrameContainer) then
        BossTargetFrameContainer:SetParent(hidden)
        -- It is a right-managed frame: Blizzard's layout puts it back into its container, and
        -- Edit Mode then showed Blizzard's boss frames again (tested 01.12.2026). Kept invisible,
        -- also its Edit Mode box; BoroUI's boss frames move with /boro unlock.
        invisible(BossTargetFrameContainer)
    end
    -- Blizzard's raid frames, when BoroUI shows its own (Raid.lua); the manager stays (RaidControl).
    if M.Raid then M.Raid.HideBlizzard(hidden, invisible) end
    for key, name in pairs({ target = "TargetFrame", focus = "FocusFrame" }) do
        local f = _G[name]
        if ns.Skin.IsWidget(f) then
            invisible(f)
            if frames[key] then adoptAuras(frames[key], f) end
        end
    end
    -- The hidden frames' events off (BlizzardOff.lua): they would keep working unseen.
    if M.BlizzardOff then M.BlizzardOff.Sweep() end
end

M._disableBlizzard = disableBlizzard  -- for tests

-- Roster changes come in bursts (GROUP_ROSTER_UPDATE fires for every flag of every member): one
-- pass per burst over the group frames on screen. A frame whose player stayed the same (plain
-- GUID, compared with the one of the last full update) is left alone - its values, state and
-- symbols have their own events; only a token that now means another player (or a GUID that
-- cannot be read) gets the full update. Before 02.12.2026 every burst rebuilt all 45 group frames,
-- aura containers included.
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

-- Threat changes come often in combat (every mob, every update): gathered into one pass per
-- 0.1 s over the shown frames. Registered only while the threat edge is on (code review
-- 02.12.2026); switching it off clears the edges through Apply's updateAll.
local threatPending, threatOn = false, false
local function threatPass()
    threatPending = false
    -- Only frames on screen (a shown child of a hidden raid header is not).
    for _, f in pairs(frames) do if f:IsVisible() then updateThreat(f) end end
end
local function queueThreat()
    if threatPending then return end
    threatPending = true
    C_Timer.After(0.1, threatPass)
end
local THREAT_EVENTS = { "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE", "PLAYER_REGEN_ENABLED" }
syncThreatEvents = function()
    local on = next(frames) ~= nil and cfg().threat ~= false
    if on == threatOn then return end
    threatOn = on
    for _, e in ipairs(THREAT_EVENTS) do
        if on then ns.Events:Register(e, M, queueThreat) else ns.Events:Unregister(e, M) end
    end
end
M._syncThreatEvents = function() syncThreatEvents() end  -- tests

-- Which setting a frame key belongs to: one of the single frames, "party", "boss" or a raid
-- tier; nil = not a frame setting (everything).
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

-- A setting table as a string, keys in order (for "did it change"; only on a settings click).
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
-- What holds for every frame: all of the unit frame settings but the per-frame ones, and the
-- dispel colour (its settings are applied with the frames).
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
    -- Raid headers first: they size their members, the layouts below read those sizes. The
    -- headers are only arranged again when their arrangement changed (RaidLayout.lua).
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
    -- Party visibility (own row always, in a raid too) without a reload; not in preview. It
    -- hangs on settings for all frames, so a change of one frame's setting leaves it alone.
    if not preview and not scope then
        for _, u in ipairs(UNITS) do
            local f = frames[u.key]
            if f and u.group == "party" then RegisterStateDriver(f, "visibility", M.PartyCondition(u)) end
        end
    end
    -- Sizes may have changed: the dispel glow follows the frame size (only the frames in scope).
    if M.DispelGlow then M.DispelGlow.Apply(scope and function(f) return scopeOfFrame(f) == scope end or nil) end
    if M.ClassPower and (not scope or scope == "player") then M.ClassPower.Place() end
end

-- Settings changed (page, designer, tier switch): layout and full update, out of combat.
--   Apply()      every frame (a setting for all, a profile, anything not in the settings)
--   Apply(key)   only the frames of one setting: "player", "target", "tot", "focus", "pet",
--                "party", "boss" or a raid tier (a tier not in use has no frames; its place in
--                the move mode still follows). Before 02.12.2026 every change rebuilt all of up
--                to 55 frames.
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

-- Something on a settings page changed, the page does not say what: Apply for what differs from
-- the state applied last - everything when a setting for all frames changed, else only the
-- frames whose own setting changed.
function M:ApplyChanged()
    if applied.global ~= globalSignature() then return self:Apply() end
    for k, t in pairs(cfg().frames) do
        if applied.scopes[k] ~= signature(t) then self:Apply(k) end
    end
end

-- Preview (wish 01.12.2026: "einen Preview ermöglichen, damit man schon basteln kann"): every
-- built frame shows, with the player's values and its own label as name, so size, layout and
-- texts can be set without a target, focus, group or boss. Only out of combat: the frames are
-- secure, showing them means lifting the unit watch (target, focus, pet, boss) or the state driver
-- (party). The click attribute keeps the real unit. Ends on combat start (PLAYER_REGEN_DISABLED
-- still allows it), when the settings close, or with the button.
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
                -- Containers follow the token back even when the unit is absent now (updateAll
                -- stops early then): buff bars, colour, aura elements, private auras, dispel.
                for _, fn in ipairs({ M.UpdateTint, M.UpdateAuraElements, M.UpdatePrivate,
                    M.DispelGlow and M.DispelGlow.Refresh }) do
                    if fn then ns.Debug.Guard("OwnFrames", fn, f) end
                end
                if M.UpdateBars then ns.Debug.Guard("OwnFrames", M.UpdateBars, f, "other") end
            end
        end
    end
    -- Raid members belong to their headers: sample tiles for the tier in use (Raid.lua).
    if M.Raid then M.Raid.SetPreview(on) end
    -- Boss and party anchors hang under movers; their frames follow by themselves.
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
    -- Gradient colour curve for "health by health": red at 0, amber at 50, jade at 100 %.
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
    -- Raid headers and their members (Raid.lua), after the aura modules they attach to.
    if M.Raid then ns.Debug.Guard("OwnFrames", M.Raid.Enable) end
    disableBlizzard()
    ns.Events:Register("PLAYER_TARGET_CHANGED", self, function()
        if frames.target then updateAll(frames.target) end
        if frames.tot then updateAll(frames.tot) end
    end)
    ns.Events:Register("PLAYER_FOCUS_CHANGED", self, function() if frames.focus then updateAll(frames.focus) end end)
    -- The target's target changed: only for the unit "target", filtered by the client on the
    -- frame itself (code review 02.12.2026: a global UNIT_TARGET came for every unit in a raid).
    -- onEvent sends it to updateAll.
    if frames.tot then frames.tot:RegisterUnitEvent("UNIT_TARGET", "target") end
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function() for _, f in pairs(frames) do updateAll(f) end end)
    -- Roster and boss changes come in bursts: one pass per burst (performance review 01.12.2026;
    -- rosterPass and bossPass below, no closure per burst).
    -- Raid members too: a token can stay while the player behind it changes.
    ns.Events:Register("GROUP_ROSTER_UPDATE", self, M._queueRoster)
    ns.Events:Register("INSTANCE_ENCOUNTER_ENGAGE_UNIT", self, M._queueBoss)
    syncThreatEvents()
    -- The target of target has no unit events of its own: a light poll, only while it shows. Each
    -- tick only health and power; the full update (name, portrait, auras) when the unit changes:
    -- a plain GUID compared, a secret one every fourth tick (performance review 01.12.2026).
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
        if changed then updateAll(f) else updateHealth(f) updatePower(f) updateState(f) end
    end
    local tot = frames.tot
    if tot then
        tot:HookScript("OnShow", function(self)
            if not self.poll then self.poll = ns.Scheduler:Every(0.25, function() totTick(self) end, M) end
        end)
        tot:HookScript("OnHide", function(self)
            if self.poll then ns.Scheduler:Cancel(self.poll) self.poll = nil end
        end)
    end
    for _, f in pairs(frames) do updateAll(f) end
end

function M:OnDisable()
    ns.Debug.Print("OwnFrames: Ausschalten wirkt nach /reload.")
end

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf:Scripts(function(f) return f.managed and "Raid" or "Unitframes" end, "OnEvent",
    function(visit) for _, f in pairs(frames) do visit(f) end end)
ns.Perf:Site("Unitframes", "Fenster ganz neu", function() return updateAll end, function(fn) updateAll = fn end)
ns.Perf:Site("Unitframes", "Gruppen-Durchlauf", function() return rosterPass end, function(fn) rosterPass = fn end)
ns.Perf:Site("Unitframes", "Aggro-Durchlauf", function() return threatPass end, function(fn) threatPass = fn end)
ns.Perf:Field("Unitframes", "Unitframes:Apply", M, "Apply")
