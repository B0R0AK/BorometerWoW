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
local defaults = { enabled = true, text = "percent", classColor = true, frames = {},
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

local function updateHealth(f)
    local u = f.unit
    if not UnitExists(u) then return end
    f.health:SetMinMaxValues(0, UnitHealthMax(u))
    f.health:SetValue(UnitHealth(u))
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
    updateHealth(f)
    updatePower(f)
    updateAuras(f)
end

-- Auras under target and focus. Readable aura data (out of combat, most of the open world) gives
-- duration, stacks and a dispel-coloured ring; secret data (combat restrictions) only the icon,
-- which goes straight into the texture. Nothing secret is compared or computed.
local DISPEL = { Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 } }

local function auraButton(f, i)
    f.auraButtons = f.auraButtons or {}
    local b = f.auraButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.auraHolder)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, keepRing = true })
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints(b.icon)
    b.cd:SetDrawEdge(false)
    b.count = Theme:Text(b, 11, C.inkHi, "value")
    b.count:SetPoint("BOTTOMRIGHT", 1, -1)
    b.count:SetDrawLayer("OVERLAY", 7)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        if GameTooltip.SetUnitAura then GameTooltip:SetUnitAura(f.unit, self.index, self.filter) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.auraButtons[i] = b
    return b
end

updateAuras = function(f)
    if not f.auraHolder then return end
    local o = cfg().auras
    if not o[f.key] or not UnitExists(f.unit) or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then
        f.auraHolder:Hide()
        return
    end
    f.auraHolder:Show()
    local size, perRow, max = o.size, o.perRow, o.max
    local shown = 0
    local function add(filter)
        for i = 1, 40 do
            if shown >= max then return end
            local data = C_UnitAuras.GetAuraDataByIndex(f.unit, i, filter)
            if not data then return end
            shown = shown + 1
            local b = auraButton(f, shown)
            b.index, b.filter = i, filter
            b:SetSize(size, size)
            b:ClearAllPoints()
            local col, row = (shown - 1) % perRow, math.floor((shown - 1) / perRow)
            b:SetPoint("TOPLEFT", f.auraHolder, "TOPLEFT", col * (size + 3), -row * (size + 3))
            b.icon:SetTexture(data.icon)
            local dur, exp, apps = data.duration, data.expirationTime, data.applications
            if plain(dur) and plain(exp) and dur > 0 then
                b.cd:SetCooldown(exp - dur, dur)
                b.cd:Show()
            else
                b.cd:Hide()
            end
            if plain(apps) and apps > 1 then b.count:SetText(apps) else b.count:SetText("") end
            local ring = C.hairStrong
            if filter:find("HARMFUL") then
                local d = data.dispelName
                ring = (plain(d) and DISPEL[d]) or C.neg
            end
            b.plate:SetRing(ring)
            b:Show()
        end
    end
    local mine = o.onlyMine and "|PLAYER" or ""
    add("HARMFUL" .. mine)
    add("HELPFUL")
    for i = shown + 1, #(f.auraButtons or {}) do f.auraButtons[i]:Hide() end
    local rows = math.max(1, math.ceil(shown / perRow))
    f.auraHolder:SetSize(perRow * (size + 3), rows * (size + 3))
end

-- Layout of one frame from its settings (out of combat: the frame is protected).
local function layout(f)
    local o = M.FrameConfig(f.key)
    local hasPower = o.power > 0
    f:SetSize(o.width, o.health + (hasPower and (o.power + 1) or 0) + 4)
    f.health:ClearAllPoints()
    f.health:SetPoint("TOPLEFT", 2, -2)
    f.health:SetPoint("TOPRIGHT", -2, -2)
    f.health:SetHeight(o.health)
    if f.power then
        f.power:SetShown(hasPower)
        f.power:ClearAllPoints()
        f.power:SetPoint("TOPLEFT", f.health, "BOTTOMLEFT", 0, -1)
        f.power:SetPoint("TOPRIGHT", f.health, "BOTTOMRIGHT", 0, -1)
        f.power:SetHeight(math.max(1, o.power))
    end
    local size = math.max(10, math.min(15, o.health - 8))
    f.name:SetFont(Theme.bodyBold, size, "")
    f.hpText:SetFont(Theme.bodyBold, size, "")
    f.level:SetFont(Theme.display, size, "OUTLINE")
    f.hpText:SetShown(f.key ~= "tot")
    f.level:SetShown(f.key ~= "tot")
end

local function bar(parent, level)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetStatusBarTexture(Theme.bar)
    b:SetFrameLevel(parent:GetFrameLevel() + level)
    local lane = b:CreateTexture(nil, "BACKGROUND")
    lane:SetAllPoints()
    lane:SetColorTexture(C.comb[1], C.comb[2], C.comb[3], 1)
    return b
end

local function build(u)
    local f = CreateFrame("Button", "BorometerUnit_" .. u.key, UIParent, "SecureUnitButtonTemplate")
    f.key, f.unit = u.key, u.unit
    f:SetAttribute("unit", u.unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f:RegisterForClicks("AnyUp")
    Theme:Plate(f, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.9, ring = C.hairStrong })
    f.health = bar(f, 1)
    if u.key ~= "tot" then f.power = bar(f, 1) end
    local text = CreateFrame("Frame", nil, f)
    text:SetAllPoints(f.health)
    text:SetFrameLevel(f:GetFrameLevel() + 4)
    f.name = Theme:Text(text, nil, C.text, "labelBold")
    f.name:SetPoint("LEFT", f.health, "LEFT", 6, 0)
    f.name:SetPoint("RIGHT", f.health, "RIGHT", -64, 0)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.level = Theme:Text(text, nil, C.lite, "value")
    f.level:SetPoint("RIGHT", f.health, "RIGHT", -6, 0)
    f.hpText = Theme:Text(text, nil, C.inkHi, "labelBold")
    f.hpText:SetPoint("RIGHT", f.level, "LEFT", -6, 0)
    for _, fs in ipairs({ f.name, f.level, f.hpText }) do
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(1, -1)
    end
    layout(f)
    ns.Mover:Register(f, "Unit_" .. u.key, u.pos, L(u.label))
    if u.unit ~= "player" then RegisterUnitWatch(f) end
    f:RegisterUnitEvent("UNIT_HEALTH", u.unit)
    f:RegisterUnitEvent("UNIT_MAXHEALTH", u.unit)
    f:RegisterUnitEvent("UNIT_POWER_UPDATE", u.unit)
    f:RegisterUnitEvent("UNIT_MAXPOWER", u.unit)
    f:RegisterUnitEvent("UNIT_DISPLAYPOWER", u.unit)
    f:RegisterUnitEvent("UNIT_NAME_UPDATE", u.unit)
    f:RegisterUnitEvent("UNIT_LEVEL", u.unit)
    f:RegisterUnitEvent("UNIT_FACTION", u.unit)
    if u.key == "target" or u.key == "focus" then
        f.auraHolder = CreateFrame("Frame", nil, f)
        f.auraHolder:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -3)
        f.auraHolder:SetSize(10, 10)
        f:RegisterUnitEvent("UNIT_AURA", u.unit)
    end
    f:SetScript("OnEvent", function(self, event)
        if event == "UNIT_AURA" then updateAuras(self)
        elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then updateHealth(self)
        elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then updatePower(self)
        else updateAll(self) end
    end)
    f:HookScript("OnShow", updateAll)
    frames[u.key] = f
    return f
end

-- Blizzard's own frames off: hidden parent, events off (out of combat, at login).
local hidden
local function disableBlizzard()
    hidden = hidden or CreateFrame("Frame", nil, UIParent)
    hidden:Hide()
    for _, name in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame" }) do
        local f = _G[name]
        if ns.Skin.IsWidget(f) then
            f:UnregisterAllEvents()
            f:SetParent(hidden)
        end
    end
end

function M:Apply()
    ns.Combat:Defer(function()
        for _, f in pairs(frames) do
            layout(f)
            updateAll(f)
        end
    end)
end

function M:IsActive() return next(frames) ~= nil end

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
