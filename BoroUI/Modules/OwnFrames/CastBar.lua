local _, ns = ...

-- Cast bars under Borometer's player, target and focus frames (wish 30.11.2026). In 12.x the
-- casts of other units are secret for addons. Everything therefore goes to engine widgets:
--   bar   StatusBar:SetTimerDuration with the duration object from UnitCastingDuration /
--         UnitChannelDuration (the engine runs the bar; channels drain);
--   icon, spell name   SetTexture / SetText with the (secret) values;
--   time  a duration text binding (C_DurationUtil.CreateDurationTextBinding) on the duration;
--   uninterruptible   the secret flag through SetVertexColorFromBoolean / SetAlphaFromBoolean
--         (smoke grey and a lock instead of amber); only when type() says it is a boolean.
-- Whether a unit casts is tested with a plain truth test on the name (allowed for non-boolean
-- secrets). Nothing is compared or computed. Settings: ownframes.cast.
local M = ns:NewModule("CastBar")
ns.CastBarModule = M
local Theme = ns.Theme
local C = Theme.color

local KEYS = { "player", "target", "focus" }
local bars = {}

local function cfg() return ns.Config:Get("ownframes").cast end

local AMBER, LOCKED
local function colors()
    if not AMBER and CreateColor then
        AMBER = CreateColor(C.amber[1], C.amber[2], C.amber[3], 1)
        LOCKED = CreateColor(Theme.seriesRest[1], Theme.seriesRest[2], Theme.seriesRest[3], 1)
    end
end

local function hide(c)
    c.bar:SetMinMaxValues(0, 1)
    c.bar:SetValue(0)
    c:Hide()
end

local function update(c)
    local u = c.unit
    if not UnitExists(u) then return hide(c) end
    local name, text, tex, _, _, _, _, notInt = UnitCastingInfo(u)
    local channel = false
    if not name then
        name, text, tex, _, _, _, notInt = UnitChannelInfo(u)
        channel = name and true or false
    end
    if not name then return hide(c) end
    local d = channel and UnitChannelDuration and UnitChannelDuration(u) or (UnitCastingDuration and UnitCastingDuration(u))
    if d and c.bar.SetTimerDuration then
        local D = Enum.StatusBarTimerDirection
        c.bar:SetTimerDuration(d, Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate or 0,
            D and (channel and D.RemainingTime or D.ElapsedTime) or nil)
    end
    c.icon:SetTexture(tex)
    c.name:SetText(text)
    if c.binding and d then
        pcall(c.binding.SetDuration, c.binding, d)
        if type(c.binding.Enable) == "function" then pcall(c.binding.Enable, c.binding) end
    end
    colors()
    if type(notInt) == "boolean" and AMBER then
        c.bar:GetStatusBarTexture():SetVertexColorFromBoolean(notInt, LOCKED, AMBER)
        c.lock:SetAlphaFromBoolean(notInt, 1, 0)
    else
        c.bar:GetStatusBarTexture():SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
        c.lock:SetAlpha(0)
    end
    c:Show()
end
M.Update = update

local function layout(c)
    local o, f = cfg(), c.owner
    local h = math.max(8, math.min(30, o.height))
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -3)
    c:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -3)
    c:SetHeight(h)
    c.icon:SetShown(o.icon)
    c.icon:SetSize(h, h)
    c.bar:ClearAllPoints()
    c.bar:SetPoint("TOPLEFT", o.icon and (h + 2) or 0, 0)
    c.bar:SetPoint("BOTTOMRIGHT", 0, 0)
    local size = math.max(9, math.min(14, h - 3))
    c.name:SetFont(Theme.bodyBold, size, Theme:Flags(""))
    c.time:SetFont(Theme.display, size, Theme:Flags("OUTLINE"))
    c.name:SetShown(o.name)
    c.time:SetShown(o.time)
    -- Auras of target and focus move under the cast bar's space.
    if f.auraHolder then
        f.auraHolder:ClearAllPoints()
        f.auraHolder:SetPoint("TOPLEFT", o[c.key] and c or f, "BOTTOMLEFT", 0, -3)
    end
end

local function build(key, f)
    local c = CreateFrame("Frame", "BorometerCast_" .. key, f)
    c.key, c.unit, c.owner = key, f.unit, f
    Theme:Plate(c, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.9, ring = C.hairStrong, inset = -1 })
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetPoint("TOPLEFT")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.bar = CreateFrame("StatusBar", nil, c)
    c.bar:SetStatusBarTexture(Theme.bar)
    local lane = c.bar:CreateTexture(nil, "BACKGROUND")
    lane:SetAllPoints()
    lane:SetColorTexture(C.comb[1], C.comb[2], C.comb[3], 1)
    local top = CreateFrame("Frame", nil, c.bar)
    top:SetAllPoints()
    top:SetFrameLevel(c.bar:GetFrameLevel() + 2)
    c.name = top:CreateFontString(nil, "OVERLAY")
    c.name:SetFont(Theme.bodyBold, 11, "")
    c.name:SetPoint("LEFT", 4, 0)
    c.name:SetPoint("RIGHT", -40, 0)
    c.name:SetJustifyH("LEFT")
    c.name:SetWordWrap(false)
    c.name:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    c.name:SetShadowColor(0, 0, 0, 1)
    c.name:SetShadowOffset(1, -1)
    c.time = top:CreateFontString(nil, "OVERLAY")
    c.time:SetFont(Theme.display, 11, "OUTLINE")
    c.time:SetPoint("RIGHT", -4, 0)
    c.time:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
    c.lock = top:CreateTexture(nil, "OVERLAY")
    c.lock:SetTexture(Theme.bar)
    c.lock:SetVertexColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 1)
    c.lock:SetPoint("TOPLEFT", c.bar, "TOPLEFT", 0, 0)
    c.lock:SetPoint("BOTTOMLEFT", c.bar, "BOTTOMLEFT", 0, 0)
    c.lock:SetWidth(2)
    c.lock:SetAlpha(0)
    -- Time left: Blizzard's duration text binding samples the (secret) duration itself. It must be
    -- enabled to update the font string (tested 30.11.2026: without Enable the time stayed
    -- empty). Format "1.4": a numeric rule formatter with one decimal; else the seconds formatter.
    if C_DurationUtil and C_DurationUtil.CreateDurationTextBinding then
        local ok, b = pcall(C_DurationUtil.CreateDurationTextBinding)
        if ok and b then
            pcall(b.SetToDefaults, b)
            local fmt
            if C_StringUtil and C_StringUtil.CreateNumericRuleFormatter then
                local okr, rf = pcall(C_StringUtil.CreateNumericRuleFormatter)
                if okr and rf then
                    pcall(rf.SetBreakpoints, rf, { { threshold = 0, step = 0.1, format = "%.1f" } })
                    fmt = rf
                end
            end
            if not fmt and C_StringUtil and C_StringUtil.CreateSecondsFormatter then
                local okf, sf = pcall(C_StringUtil.CreateSecondsFormatter)
                if okf then fmt = sf end
            end
            if fmt then pcall(b.SetFormatter, b, fmt) end
            pcall(b.SetFontString, b, c.time)
            if type(b.SetUpdateInterval) == "function" then pcall(b.SetUpdateInterval, b, 0.05) end
            if type(b.SetEnabled) == "function" then pcall(b.SetEnabled, b, true) end
            if type(b.Enable) == "function" then pcall(b.Enable, b) end
            c.binding = b
        end
    end
    for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_INTERRUPTIBLE",
        "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_STOP" }) do
        pcall(c.RegisterUnitEvent, c, e, c.unit)
    end
    c:SetScript("OnEvent", function(self)
        if cfg()[self.key] then ns.Debug.Guard("CastBar", update, self) end
    end)
    c:Hide()
    bars[key] = c
    layout(c)
    return c
end

-- Blizzard's own player cast bar would show twice.
local function quietBlizzard()
    local b = PlayerCastingBarFrame
    if not ns.Skin.IsWidget(b) or b.bmQuiet then return end
    b.bmQuiet = true
    local busy = false
    hooksecurefunc(b, "SetAlpha", function(self)
        if busy or not (cfg().player and cfg().hideBlizzardPlayer) then return end
        busy = true
        self:SetAlpha(0)
        busy = false
    end)
    b:SetAlpha(0)
end

function M:Apply()
    for _, key in ipairs(KEYS) do
        local c = bars[key]
        if c then
            layout(c)
            if cfg()[key] then update(c) else hide(c) end
        end
    end
    if cfg().player and cfg().hideBlizzardPlayer then quietBlizzard()
    elseif ns.Skin.IsWidget(PlayerCastingBarFrame) and PlayerCastingBarFrame.bmQuiet then PlayerCastingBarFrame:SetAlpha(1) end
end

function M:OnEnable()
    local OF = ns.OwnFramesModule
    if not OF or not OF:IsActive() then
        ns.Combat:Defer(function() if OF and OF:IsActive() then M:OnEnable() end end)
        return
    end
    if next(bars) then return end
    for _, key in ipairs(KEYS) do
        local f = OF.GetFrame(key)
        if f then build(key, f) end
    end
    ns.Events:Register("PLAYER_TARGET_CHANGED", self, function() if bars.target and cfg().target then update(bars.target) end end)
    ns.Events:Register("PLAYER_FOCUS_CHANGED", self, function() if bars.focus and cfg().focus then update(bars.focus) end end)
    self:Apply()
end
