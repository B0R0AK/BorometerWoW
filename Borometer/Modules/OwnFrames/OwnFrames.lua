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
}
M.UNITS = UNITS

local function frameDefaults(key)
    local small = key == "tot"
    return { width = small and 130 or 230, health = small and 18 or 24, power = small and 0 or 6 }
end
local defaults = { enabled = true, text = "percent", classColor = true, style = "flat", frames = {},
    -- Cast bars (wish 30.11.2026), Modules/OwnFrames/CastBar.lua.
    cast = { player = true, target = true, focus = true, height = 14, icon = true, name = true, time = true,
        hideBlizzardPlayer = true },
    -- Auras under target and focus (added 30.11.2026).
    auras = { target = true, focus = true, size = 22, perRow = 8, max = 16, onlyMine = false } }
for _, u in ipairs(UNITS) do defaults.frames[u.key] = frameDefaults(u.key) end
ns.Config:Register("ownframes", defaults)

local function cfg() return ns.Config:Get("ownframes") end
function M.FrameConfig(key)
    local f = cfg().frames
    f[key] = f[key] or frameDefaults(key)
    for k, v in pairs(frameDefaults(key)) do if f[key][k] == nil then f[key][k] = v end end
    return f[key]
end

local frames = {}
local plain = function(v) return v ~= nil and not ns.IsSecret(v) end

local function healthColor(unit)
    if cfg().classColor then
        local isPlayer = UnitIsPlayer(unit)
        if plain(isPlayer) and isPlayer then
            local _, class = UnitClass(unit)
            local c = plain(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            if c then return { c.r, c.g, c.b } end
        end
    end
    local r = UnitReaction(unit, "player")
    if plain(r) then
        if r <= 3 then return C.neg elseif r == 4 then return C.amber end
        return C.pos
    end
    return Theme.seriesRest
end

local POWER = { MANA = { 0.27, 0.50, 0.92 }, RAGE = { 0.80, 0.27, 0.22 }, ENERGY = { 0.90, 0.78, 0.35 },
    FOCUS = { 0.85, 0.52, 0.25 }, RUNIC_POWER = { 0.30, 0.72, 0.88 } }
local function powerColor(unit)
    local _, token = UnitPowerType(unit)
    if plain(token) then
        if POWER[token] then return POWER[token] end
        local c = PowerBarColor and PowerBarColor[token]
        if c and c.r then return { c.r, c.g, c.b } end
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
local function updateAbsorb(f)
    local a = f.absorb
    if not a then return end
    local u = f.unit
    local max = UnitHealthMax(u)
    local total = UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(u)
    a:SetMinMaxValues(0, max)
    local calc = f.calc
    if calc and UnitGetDetailedHealPrediction then
        UnitGetDetailedHealPrediction(u, nil, calc)
        local amount, clamped = calc:GetDamageAbsorbs()
        a:SetValue(amount or 0)
        f.overAbsorb:SetMinMaxValues(0, max)
        f.overAbsorb:SetValue(total or 0)
        if clamped ~= nil then
            f.overAbsorb:SetAlphaFromBoolean(clamped, 1, 0)
            f.overEdge:SetAlphaFromBoolean(clamped, 1, 0)
        end
    else
        a:SetValue(total or 0)
    end
end

local function updateHealth(f)
    local u = f.unit
    if not UnitExists(u) then return end
    f.health:SetMinMaxValues(0, UnitHealthMax(u))
    f.health:SetValue(UnitHealth(u))
    updateAbsorb(f)
    local mode = cfg().text
    local text = ""
    if mode ~= "none" then
        local pct = CurveConstants and CurveConstants.ScaleTo100 and UnitHealthPercent
            and UnitHealthPercent(u, true, CurveConstants.ScaleTo100)
        local value = AbbreviateLargeNumbers and AbbreviateLargeNumbers(UnitHealth(u))
        if mode == "percent" and pct then
            text = string.format("%.0f\194\160%%", pct)
        elseif mode == "value" and value then
            text = value
        elseif mode == "both" and pct and value then
            text = string.format("%s · %.0f\194\160%%", value, pct)
        end
    end
    f.hpText:SetText(text)
end

local function updatePower(f)
    if not f.power then return end
    local u = f.unit
    if not UnitExists(u) then return end
    f.power:SetMinMaxValues(0, UnitPowerMax(u))
    f.power:SetValue(UnitPower(u))
    local c = powerColor(u)
    f.power:SetStatusBarColor(c[1], c[2], c[3])
end

local updateAuras  -- below, with the aura buttons
local function updateAll(f)
    local u = f.unit
    if not UnitExists(u) then return end
    f.name:SetText(UnitName(u))
    local level = UnitLevel(u)
    if plain(level) and level <= 0 then f.level:SetText("??") else f.level:SetText(level) end
    local c = healthColor(u)
    f.health:SetStatusBarColor(c[1], c[2], c[3])
    if f.portrait and f.portrait:IsShown() and SetPortraitTexture then SetPortraitTexture(f.portrait, u) end
    updateHealth(f)
    updatePower(f)
    updateAuras(f)
end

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
    place()
end

updateAuras = function(f)
    if not f.auraHolder then return end
    local o = cfg().auras
    f.auraHolder:SetShown(o[f.key] and true or false)
    f.auraHolder:SetScale(math.max(0.5, math.min(2, (o.size or AURA_BASE) / AURA_BASE)))
end

-- Designs (wish 30.11.2026: portrait, glowing metal, minimal/glass, compact with class colour).
-- One setting for all four frames; each design is a set of numbers and switches read by layout.
--   pad: inner margin; head: a head line above the bar (name, level; glass also health);
--   portrait: unit portrait left of the bars; metal: the forged plate with light edge and shadow;
--   alpha: plate opacity; lane: opacity of the empty bar; powerMax: cap for the power bar height.
local STYLES = {
    flat = { pad = 2, alpha = 0.9, lane = 1 },
    portrait = { pad = 3, alpha = 0.9, lane = 1, portrait = true },
    metal = { pad = 5, alpha = 1, lane = 1, head = true, metal = true, nameDisplay = true },
    glass = { pad = 2, alpha = 0.35, lane = 0.35, head = true, hpInHead = true, ring = C.hair },
    compact = { pad = 1, alpha = 0.9, lane = 1, powerMax = 2, ring = false },
}
M.STYLES = STYLES
local function styleOf() return STYLES[cfg().style] or STYLES.flat end

-- Layout of one frame from its settings (out of combat: the frame is protected).
local function layout(f)
    local o, S = M.FrameConfig(f.key), styleOf()
    local small = f.key == "tot"
    local powerH = o.power > 0 and math.min(o.power, S.powerMax or o.power) or 0
    local hasPower = powerH > 0 and f.power ~= nil
    local size = math.max(10, math.min(15, o.health - 8))
    local headH = (S.head and not small) and (size + 8) or 0
    local barsH = o.health + (hasPower and (powerH + 1) or 0)
    local pw = (S.portrait and not small) and (barsH + S.pad * 2 + headH) or 0
    f:SetSize(o.width, headH + barsH + S.pad * 2)

    f.plate:SetShown(not S.metal)
    f.metalPlate:SetShown(S.metal and true or false)
    f.plate:SetFill(C.pitch, S.alpha)
    f.plate:SetRing(S.ring == false and { 0, 0, 0, 0 } or (S.ring or C.hairStrong))
    for _, lane in ipairs(f.lanes) do lane:SetAlpha(S.lane) end

    f.portrait:SetShown(pw > 0)
    f.portraitPlate:SetShown(pw > 0)
    if pw > 0 then
        f.portrait:ClearAllPoints()
        f.portrait:SetPoint("TOPLEFT", S.pad + 1, -S.pad - 1)
        f.portrait:SetSize(pw - S.pad * 2 - 2, pw - S.pad * 2 - 2)
    end

    f.health:ClearAllPoints()
    f.health:SetPoint("TOPLEFT", S.pad + (pw > 0 and (pw - S.pad + 2) or 0), -S.pad - headH)
    f.health:SetPoint("TOPRIGHT", -S.pad, -S.pad - headH)
    f.health:SetHeight(o.health)
    -- The absorb bar spans the health bar's width (fixed numbers: the bar holds secret values,
    -- its size is not read back).
    local barW = math.max(1, o.width - S.pad * 2 - (pw > 0 and (pw - S.pad + 2) or 0))
    f.absorb:SetWidth(barW)
    f.absorb:SetHeight(o.health)
    if f.power then
        f.power:SetShown(hasPower)
        f.power:ClearAllPoints()
        f.power:SetPoint("TOPLEFT", f.health, "BOTTOMLEFT", 0, -1)
        f.power:SetPoint("TOPRIGHT", f.health, "BOTTOMRIGHT", 0, -1)
        f.power:SetHeight(math.max(1, powerH))
    end

    -- Texts: in the bar (flat, portrait, compact), the name above it (metal), all above it (glass).
    f.name:ClearAllPoints()
    f.level:ClearAllPoints()
    f.hpText:ClearAllPoints()
    if headH > 0 then
        f.name:SetPoint("BOTTOMLEFT", f.health, "TOPLEFT", 1, 3)
        f.level:SetPoint("LEFT", f.name, "RIGHT", 6, 0)
        if S.hpInHead then
            f.hpText:SetPoint("BOTTOMRIGHT", f.health, "TOPRIGHT", -1, 3)
        else
            f.hpText:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
        end
        f.name:SetPoint("RIGHT", f.health, "RIGHT", -70, 0)
    else
        f.name:SetPoint("LEFT", f.health, "LEFT", 6, 0)
        f.name:SetPoint("RIGHT", f.health, "RIGHT", -64, 0)
        f.level:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
        f.hpText:SetPoint("RIGHT", f.level, "LEFT", -6, 0)
    end
    if S.nameDisplay and not small then
        f.name:SetFont(Theme.display, size + 2, Theme:Flags("OUTLINE"))
    else
        f.name:SetFont(Theme.bodyBold, size, Theme:Flags(""))
    end
    f.hpText:SetFont(Theme.bodyBold, size, Theme:Flags(""))
    f.level:SetFont(Theme.display, size, Theme:Flags("OUTLINE"))
    f.hpText:SetShown(not small)
    f.level:SetShown(not small)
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
    return b
end

local function build(u)
    local f = CreateFrame("Button", "BorometerUnit_" .. u.key, UIParent, "SecureUnitButtonTemplate")
    f.key, f.unit = u.key, u.unit
    f:SetAttribute("unit", u.unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f:RegisterForClicks("AnyUp")
    f.plate = Theme:Plate(f, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.9, ring = C.hairStrong })
    -- Glowing metal (DESIGN.md card): lift-1 gradient, gold light edge, cast shadow.
    f.metalPlate = Theme:Plate(f, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong,
        lit = true, shadow = true })
    f.portrait = f:CreateTexture(nil, "ARTWORK")
    f.portrait:SetTexCoord(0.12, 0.88, 0.12, 0.88)
    f.portraitPlate = Theme:Plate(f, { anchor = f.portrait, inset = -1, fill = C.comb, ring = C.hairStrong })
    f.health = bar(f, 1)
    local clip = CreateFrame("Frame", nil, f.health)
    clip:SetAllPoints(f.health)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(f.health:GetFrameLevel() + 1)
    f.absorb = CreateFrame("StatusBar", nil, clip)
    f.absorb:SetStatusBarTexture(Theme.bar)
    -- Shield blue (C.info) at 70 %: white vanished on the priest's white class colour (tested
    -- 30.11.2026), the earlier blue strip at the bottom edge read as the mana bar.
    f.absorb:SetStatusBarColor(C.info[1], C.info[2], C.info[3], 0.7)
    f.absorb:SetPoint("TOPLEFT", f.health:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    f.overAbsorb = CreateFrame("StatusBar", nil, clip)
    f.overAbsorb:SetAllPoints(f.health)
    f.overAbsorb:SetReverseFill(true)
    f.overAbsorb:SetStatusBarTexture(Theme.bar)
    f.overAbsorb:SetStatusBarColor(C.info[1], C.info[2], C.info[3], 0.6)
    f.overAbsorb:SetAlpha(0)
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
    if u.key ~= "tot" then f.power = bar(f, 1) end
    local text = CreateFrame("Frame", nil, f)
    text:SetAllPoints(f)
    text:SetFrameLevel(f:GetFrameLevel() + 4)
    f.name = Theme:Text(text, nil, C.text, "labelBold")
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.level = Theme:Text(text, nil, C.lite, "value")
    f.hpText = Theme:Text(text, nil, C.inkHi, "labelBold")
    for _, fs in ipairs({ f.name, f.level, f.hpText }) do
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(1, -1)
    end
    layout(f)
    ns.Mover:Register(f, "Unit_" .. u.key, u.pos, L(u.label))
    if u.unit ~= "player" then RegisterUnitWatch(f) end
    f:RegisterUnitEvent("UNIT_HEALTH", u.unit)
    f:RegisterUnitEvent("UNIT_MAXHEALTH", u.unit)
    f:RegisterUnitEvent("UNIT_ABSORB_AMOUNT_CHANGED", u.unit)
    f:RegisterUnitEvent("UNIT_POWER_UPDATE", u.unit)
    f:RegisterUnitEvent("UNIT_MAXPOWER", u.unit)
    f:RegisterUnitEvent("UNIT_DISPLAYPOWER", u.unit)
    f:RegisterUnitEvent("UNIT_NAME_UPDATE", u.unit)
    f:RegisterUnitEvent("UNIT_LEVEL", u.unit)
    f:RegisterUnitEvent("UNIT_FACTION", u.unit)
    f:RegisterUnitEvent("UNIT_PORTRAIT_UPDATE", u.unit)
    if u.key == "target" or u.key == "focus" then
        f.auraHolder = CreateFrame("Frame", nil, f)
        f.auraHolder:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -3)
        f.auraHolder:SetSize(10, 10)
    end
    f:SetScript("OnEvent", function(self, event)
        if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_ABSORB_AMOUNT_CHANGED" then updateHealth(self)
        elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then updatePower(self)
        else updateAll(self) end
    end)
    f:HookScript("OnShow", updateAll)
    frames[u.key] = f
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
        PlayerFrame:UnregisterAllEvents()
        PlayerFrame:SetParent(hidden)
    end
    for key, name in pairs({ target = "TargetFrame", focus = "FocusFrame" }) do
        local f = _G[name]
        if ns.Skin.IsWidget(f) then
            invisible(f)
            if frames[key] then adoptAuras(frames[key], f) end
        end
    end
end

M._disableBlizzard = disableBlizzard  -- for tests

function M:Apply()
    ns.Combat:Defer(function()
        for _, f in pairs(frames) do
            layout(f)
            updateAll(f)
        end
    end)
end

function M:IsActive() return next(frames) ~= nil end
function M.GetFrame(key) return frames[key] end

function M:OnEnable()
    if next(frames) or not cfg().enabled then return end
    if InCombatLockdown() then
        ns.Combat:Defer(function() M:OnEnable() end)
        return
    end
    for _, u in ipairs(UNITS) do build(u) end
    disableBlizzard()
    ns.Events:Register("PLAYER_TARGET_CHANGED", self, function()
        if frames.target then updateAll(frames.target) end
        if frames.tot then updateAll(frames.tot) end
    end)
    ns.Events:Register("PLAYER_FOCUS_CHANGED", self, function() if frames.focus then updateAll(frames.focus) end end)
    ns.Events:Register("UNIT_TARGET", self, function(_, _, unit)
        if unit == "target" and frames.tot then updateAll(frames.tot) end
    end)
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function() for _, f in pairs(frames) do updateAll(f) end end)
    -- The target of target has no unit events of its own: a light poll, only while it shows.
    local tot = frames.tot
    if tot then
        tot:HookScript("OnShow", function(self)
            if not self.poll then self.poll = ns.Scheduler:Every(0.25, function() updateAll(self) end, M) end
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
