local _, ns = ...

-- What a nameplate (the small frame over a unit) of BoroUI shows about its unit. In a fight the game
-- hides many values from addons ("secret values"): comparing or computing with one is an error. So
-- health, name, cast and raid marker go to the widgets unread, and whatever Lua decides here (level,
-- reaction, threat, target) is tested with ns.IsPlain first; a hidden answer leaves the plate neutral.
local M = ns.Nameplates
local Theme = ns.Theme
local plain = ns.IsPlain

local EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED",
    "UNIT_FACTION", "UNIT_FLAGS", "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_ABSORB_AMOUNT_CHANGED" }
local HEALTH = { UNIT_HEALTH = true, UNIT_MAXHEALTH = true }
local EASE = Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
local THREAT = { UNIT_THREAT_LIST_UPDATE = true, UNIT_THREAT_SITUATION_UPDATE = true }
local CAST = {}
for _, e in ipairs(M.CAST_EVENTS) do CAST[e] = true end

-- A plain "yes" of the game; a hidden answer counts as no.
local function yes(v) return plain(v) and v == true end

-- The absorb shield: its amount is hidden, a second bar with the health's scale draws it.
local function absorb(f)
    local ask = rawget(_G, "UnitGetTotalAbsorbs")
    if ask and f.clip:IsShown() then f.absorb:SetValue(ask(f.unit)) end
end

-- Health is hidden from addons: bar and text get it unread, the game formats the numbers.
-- glide: the bar moves to the new value (the game animates it) instead of jumping.
local function health(f, glide)
    local u = f.unit
    local max, now = UnitHealthMax(u), UnitHealth(u)
    f.health:SetMinMaxValues(0, max)
    if glide and EASE and M.Config().animate then f.health:SetValue(now, EASE) else f.health:SetValue(now) end
    f.absorb:SetMinMaxValues(0, max)
    local mode, short = M.Config().healthText, rawget(_G, "AbbreviateLargeNumbers")
    local to100 = CurveConstants and CurveConstants.ScaleTo100
    local pct = to100 and UnitHealthPercent and UnitHealthPercent(u, true, to100)
    if mode == "value" and short then
        f.percent:SetText(short(now))
    elseif mode == "both" and short and pct then
        f.percent:SetFormattedText("%s \194\183 %.0f", short(now), pct)
    elseif pct then
        f.percent:SetFormattedText("%.0f", pct)
    end
end

local function name(f, fresh)
    local n = UnitName(f.unit)
    if type(n) == "nil" then n = "" end  -- type() works on a secret value, a comparison would not
    M.PaintName(f, n, fresh)
end

-- The colour of a level against the player's own, as Blizzard's level frame on the plates sorts it.
local function difficulty(level)
    local D, mine = Theme.difficulty, UnitLevel("player")
    if not plain(mine) then return nil end
    local green = C_QuestLog and C_QuestLog.GetTrivialRange and C_QuestLog.GetTrivialRange()
    if not plain(green) then green = 8 end
    local diff = level - mine
    if diff < -green then return D.trivial end
    if diff <= -3 then return D.easy end
    if diff <= 2 then return D.fair end
    if diff <= 4 then return D.hard end
    return D.impossible
end

local function level(f)
    local u = f.unit
    local lv = (UnitEffectiveLevel or UnitLevel)(u)
    local kind = UnitClassification and UnitClassification(u)
    if not plain(kind) then kind = nil end
    M.PaintSize(f, kind == "worldboss" and "boss" or (kind == "minus" or kind == "trivial") and "minor" or nil)
    if type(lv) == "nil" then return M.PaintLevel(f, "", nil, kind) end
    if not plain(lv) then return M.PaintLevel(f, lv, nil, kind) end  -- hidden: shown unread, in a quiet colour
    if lv <= 0 then return M.PaintLevel(f, "??", Theme.difficulty.impossible, kind) end  -- a boss
    M.PaintLevel(f, lv, difficulty(lv), kind)
end

-- The class colour of a player; nil when the class is hidden or unknown.
local classTone = {}
local function classColor(u)
    local _, class = UnitClass(u)
    if not (plain(class) and class) then return nil end
    local c = classTone[class]
    local known = not c and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if known then
        c = { known.r, known.g, known.b }
        classTone[class] = c
    end
    return c
end

-- How the unit stands to the player: its colour, and "friendly", "neutral" or "hostile" (nil: hidden).
local function reaction(u)
    local R = Theme.reaction
    if yes(UnitIsTapDenied and UnitIsTapDenied(u)) then return R.tapped, "hostile" end
    local r = UnitReaction(u, "player")
    if not plain(r) then return Theme.color.dim, nil end
    local player = yes(UnitIsPlayer(u))
    if r >= 5 then return player and R.player or R.friendly, "friendly" end
    if r == 4 then return R.neutral, "neutral" end
    return player and M.Config().classColor and classColor(u) or R.hostile, "hostile"
end

-- Does the unit belong to a quest of the player. A hidden answer shows nothing.
local function quest(f)
    local ask = C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest
    f.questOn = ask ~= nil and yes(ask(f.unit))
    M.PaintQuest(f, f.questOn)
    if not f.questOn then M.PaintQuestText(f, nil) end
end

-- Colour and form of the plate: friendly units, and neutral ones at peace, show their name alone.
local function stand(f, target)
    local o, u = M.Config(), f.unit
    local tone, kind = reaction(u)
    local alone = kind == "friendly" and o.friendlyName
        or kind == "neutral" and o.neutralName and not target and not yes(UnitAffectingCombat and UnitAffectingCombat(u))
    alone = alone and true or false
    if alone ~= f.nameOnly then
        f.threatLast = false  -- the edge goes with the bar: the next look at the threat paints again
        M.SetMode(f, alone)
        if not alone then
            health(f)
            absorb(f)
            M.CastUpdate(f)
            M.QuestRead(f)
        end
        M.PaintTarget(f, f.isTarget, f.isFocus, f.isDim)
    end
    -- A name that stands alone: its colour and, for a player, the guild as a second line.
    local player = alone and yes(UnitIsPlayer(u))
    f.soloInk = alone and M.FriendInk(tone, player and classColor(u) or nil) or nil
    M.PaintSub(f, player and M.Guild(u) or not player and f.nameOnly and M.NpcTitle(u) or nil)
    M.PaintTone(f, tone)
    M.Combo(f, target)
end

-- Is the player a tank: the setting, else the role in the group, else the specialization.
function M.IsTank()
    local o = M.Config().threatRole
    if o ~= "auto" then return o == "tank" end
    local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
    if plain(role) and role ~= "NONE" then return role == "TANK" end
    local current = C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or rawget(_G, "GetSpecialization")
    local ask = rawget(_G, "GetSpecializationRole")
    local spec = current and ask and current()
    role = plain(spec) and spec and ask(spec)
    if plain(role) and role then return role == "TANK" end
    return ns.Spec.Role() == "tank"
end

-- Asked once and kept until the next pass over the plates: threat events come often.
local tank
function M.ForgetRole() tank = nil end

-- The game's threat state of the player on a unit: 3 holds it safely, 2 holds it but is losing it,
-- 1 does not hold it but is close, 0 is far behind. For a tank holding is good, for the others a warning.
local function threatColor(status)
    local T, o = Theme.threat, M.Config()
    if tank == nil then tank = M.IsTank() end
    if tank then
        if status == 3 then return o.threatSafe and T.safe or nil end
        return status == 0 and T.danger or T.warn
    end
    if status >= 2 then return T.danger end
    return status == 1 and T.warn or nil
end
local function threat(f)
    local c
    if M.Config().threat and not f.nameOnly then
        local status = UnitThreatSituation("player", f.unit)
        if plain(status) then c = threatColor(status) end
    end
    -- The numbers: percent and amount go to the texts unread; without an entry in the unit's threat list both are nil.
    local p = M.Design().parts
    if (p.threatValue.show or p.threatPercent.show) and not f.nameOnly and UnitDetailedThreatSituation then
        local _, _, pct, _, value = UnitDetailedThreatSituation("player", f.unit)
        local short = rawget(_G, "AbbreviateLargeNumbers")
        if short and type(value) ~= "nil" then value = short(value) end
        M.PaintThreatText(f, c, pct, value)
    end
    if c == f.threatLast then return end
    f.threatLast = c
    M.PaintThreat(f, c)
end

-- The raid marker: its number may be hidden, then the texture picks the picture's cell itself.
local function mark(f)
    local t = f.mark
    local i = M.Design().parts.mark.show and GetRaidTargetIndex and GetRaidTargetIndex(f.unit)
    if type(i) ~= "number" then return t:Hide() end
    t:Show()
    local set = rawget(_G, "SetRaidTargetIconTexture")
    if plain(i) and set then return set(t, i) end
    t:SetTexCoord(0, 1, 0, 1)
    pcall(t.SetSpriteSheetCell, t, i, 4, 4)
end

-- What can change without an event of the unit itself: target, focus, raid marker, threat, the fight.
function M.Glance(f)
    local o, u = M.Config(), f.unit
    local target = yes(UnitIsUnit(u, "target"))
    stand(f, target)
    M.PaintTarget(f, target, yes(UnitIsUnit(u, "focus")), o.dim < 1 and not target and yes(UnitExists("target")))
    mark(f)
    quest(f)
    M.Loot(f)
    threat(f)
end

-- Everything about the unit, once: the plate was just given to it.
function M.Update(f)
    f.threatLast = false  -- not a colour and not nil: the next look paints
    name(f, true)
    level(f)
    health(f)
    absorb(f)
    M.Glance(f)
    M.CastUpdate(f)
    M.QuestRead(f)
end

local function handle(f, event, a4, a5)
    if HEALTH[event] then
        if not f.nameOnly then health(f, true) end
    elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then absorb(f)
    elseif THREAT[event] then threat(f)
    elseif CAST[event] then M.CastEvent(f, event, a4, a5)
    elseif event == "UNIT_NAME_UPDATE" then name(f)
    else
        level(f)
        stand(f, f.isTarget)
        threat(f)
    end
end
-- An error in one plate must not reach the game: the plate goes back to Blizzard.
-- a4, a5: what a cast event carries after unit, cast id and spell id (who interrupted it).
local function onEvent(f, event, _, _, _, a4, a5)
    if not f.unit then return end
    if not ns.Debug.Guard("Nameplates", handle, f, event, a4, a5) then pcall(M.Drop, f.unit) end
end

-- Unit events come only for this plate's unit; nothing runs per frame.
function M.Listen(f, unit)
    f:SetScript("OnEvent", onEvent)
    for _, e in ipairs(EVENTS) do f:RegisterUnitEvent(e, unit) end
    for _, e in ipairs(M.CAST_EVENTS) do f:RegisterUnitEvent(e, unit) end
end
