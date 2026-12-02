local _, ns = ...
local L = ns.L

-- Cast bars at Borometer's unit frames (wish 30.11.2026; designer, places, pet and boss bars and
-- state colours since 02.12.2026). In 12.x the casts of other units are secret for addons.
-- Everything therefore goes to engine widgets:
--   bar   StatusBar:SetTimerDuration with the duration object from UnitCastingDuration /
--         UnitChannelDuration (the engine runs the bar; channels drain); the spark hangs on the
--         fill texture's edge and runs with it;
--   icon, spell name   SetTexture / SetText with the (secret) values;
--   time  a duration text binding (C_DurationUtil.CreateDurationTextBinding) on the duration;
--   uninterruptible   the secret flag through SetVertexColorFromBoolean (locked colour instead of
--         the cast or channel colour) and SetAlphaFromBoolean (the shield); only when type() says
--         it is a boolean.
-- Whether a unit casts is tested with a plain truth test on the name (allowed for non-boolean
-- secrets); interrupted channels by a truth test on interruptedBy (a GUID). Nothing is compared
-- or computed with secrets. The end states come from the events themselves (plain): STOP flashes
-- in the success colour, INTERRUPTED / FAILED hold the bar in the failed colour, then it fades
-- (an animation group, no OnUpdate). Latency (player only) needs the cast's start and end: drawn
-- only when both are plain numbers (the player's own casts).
-- Layout and places: CastLayout.lua; settings ownframes.cast.
local M = ns:NewModule("CastBar")
ns.CastBarModule = M
local CL = ns.CastLayout
local Theme = ns.Theme
local plain = ns.IsPlain

local UNITS = {
    { key = "player", unit = "player" }, { key = "target", unit = "target" }, { key = "focus", unit = "focus" },
    { key = "pet", unit = "pet" },
}
for i = 1, 5 do UNITS[#UNITS + 1] = { key = "boss" .. i, unit = "boss" .. i, index = i } end
M.UNITS = UNITS
local bars, holders = {}, {}
M.bars = bars

local function cfg() return ns.Config:Get("ownframes").cast end
local function on(c) return cfg()[CL.Norm(c.key)] and true or false end
M.IsOn = function(key) return cfg()[CL.Norm(key)] and true or false end

-- Colour objects for the *FromBoolean calls, rebuilt when the settings change.
local colorObj = {}
local function colorOf(state)
    local o = colorObj[state]
    if not o and CreateColor then
        local c = CL.Color(state)
        o = CreateColor(c[1], c[2], c[3], 1)
        colorObj[state] = o
    end
    return o
end

local function hide(c)
    if c.fade then c.fade:Stop() end
    c.state = nil
    c:SetAlpha(1)
    c.flash:Hide()
    c.spark:Hide()
    c.latency:Hide()
    c.bar:SetMinMaxValues(0, 1)
    c.bar:SetValue(0)
    c:Hide()
end

local function latency(c, channel)
    local l = c.latency
    if not l.on then return end
    local s, e
    if channel then _, _, _, s, e = UnitChannelInfo(c.unit) else _, _, _, s, e = UnitCastingInfo(c.unit) end
    local world = GetNetStats and select(4, GetNetStats())
    if not (plain(s) and plain(e) and plain(world) and type(s) == "number" and e > s and world > 0) then
        l:Hide()
        return
    end
    local w = math.max(1, math.min(0.9, world / (e - s)) * (c.barW or 100))
    l:ClearAllPoints()
    local side = channel and "LEFT" or "RIGHT"
    l:SetPoint("TOP" .. side, c.bar, "TOP" .. side, 0, 0)
    l:SetPoint("BOTTOM" .. side, c.bar, "BOTTOM" .. side, 0, 0)
    l:SetWidth(w)
    l:Show()
end

local function update(c)
    local u = c.unit
    if not UnitExists(u) then return hide(c) end
    local name, text, tex, _, _, _, castID, notInt = UnitCastingInfo(u)
    local channel = false
    if not name then
        name, text, tex, _, _, _, notInt = UnitChannelInfo(u)
        channel = name and true or false
        castID = nil
    end
    if not name then return hide(c) end
    c.castID = plain(castID) and castID or nil
    if c.fade then c.fade:Stop() end
    c.state = "live"
    c:SetAlpha(1)
    c.flash:Hide()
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
        if type(c.binding.SetEnabled) == "function" then pcall(c.binding.SetEnabled, c.binding, true) end
        if type(c.binding.Enable) == "function" then pcall(c.binding.Enable, c.binding) end
    end
    local fill = c.bar:GetStatusBarTexture()
    local base = channel and "channel" or "cast"
    local locked, normal = colorOf("locked"), colorOf(base)
    if type(notInt) == "boolean" and locked and normal then
        fill:SetVertexColorFromBoolean(notInt, locked, normal)
        if c.shield.on then c.shield:SetAlphaFromBoolean(notInt, 1, 0) end
    else
        local col = CL.Color(base)
        fill:SetVertexColor(col[1], col[2], col[3], 1)
        c.shield:SetAlpha(0)
    end
    c.spark:SetShown(c.spark.on)
    latency(c, channel)
    c:Show()
end
M.Update = update

-- End of a cast: "done" flashes and fades, "failed" holds the bar in its colour with Blizzard's
-- word (INTERRUPTED / FAILED) and fades a little later. Only from a running bar; a failed attempt
-- of another spell while the player casts carries another (plain) cast ID and is ignored.
local function finish(c, state, word, castID)
    if not c:IsShown() then return end
    if state == "done" and c.state ~= "live" then return end
    if state == "failed" and not (c.state == "live" or c.state == "done") then return end
    if state == "failed" and c.castID and plain(castID) and castID ~= c.castID then return end
    c.state = state
    c.spark:Hide()
    c.latency:Hide()
    local col = CL.Color(state)
    local show = state == "failed" or cfg().flash ~= false
    c.flash:SetVertexColor(col[1], col[2], col[3], 1)
    c.flash:SetAlpha(state == "failed" and 1 or 0.8)
    c.flash:SetShown(show)
    if state == "failed" then
        c.name:SetText(word or "")
        if c.binding and type(c.binding.SetEnabled) == "function" then pcall(c.binding.SetEnabled, c.binding, false) end
        c.time:SetText("")
    end
    if c.fade then
        c.fade.alpha:SetStartDelay(state == "failed" and 0.5 or 0.1)
        c.fade.alpha:SetDuration(state == "failed" and 0.3 or 0.25)
        c.fade:Stop()
        c.fade:Play()
    else
        hide(c)
    end
end
M.Finish = finish

local function onEvent(c, event, castID, _, a4)
    if event == "UNIT_SPELLCAST_STOP" then
        finish(c, "done")
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        -- interruptedBy: a GUID (maybe secret): truth test only.
        if a4 then finish(c, "failed", _G.INTERRUPTED or L("Unterbrochen")) else finish(c, "done") end
    elseif event == "UNIT_SPELLCAST_EMPOWER_STOP" then
        if not ns.IsSecret(a4) and a4 == false then finish(c, "failed", _G.INTERRUPTED or L("Unterbrochen"))
        else finish(c, "done") end
    elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
        finish(c, "failed", _G.INTERRUPTED or L("Unterbrochen"), castID)
    elseif event == "UNIT_SPELLCAST_FAILED" then
        finish(c, "failed", _G.FAILED or L("Fehlgeschlagen"), castID)
    else
        update(c)
    end
end
M.OnEvent = onEvent

-- Holder of a free bar (boss: one for the column of five), registered with the move mode the
-- first time it is used.
local DEFAULT_POS = { player = { "CENTER", "CENTER", 0, -230 }, target = { "CENTER", "CENTER", 280, -240 },
    focus = { "CENTER", "CENTER", 280, -30 }, pet = { "CENTER", "CENTER", -280, -280 }, boss = { "RIGHT", "RIGHT", -260, 300 } }
local function holderFor(k)
    local h = holders[k]
    if not h then
        h = CreateFrame("Frame", "BorometerCastHolder_" .. k, UIParent)
        h:SetSize(200, 14)
        holders[k] = h
        ns.Mover:Register(h, "CastBar_" .. k, DEFAULT_POS[k], "Zauberleiste " .. CL.LABELS[k])
    end
    return h
end
M.Holder = function(k) return holders[k] end

-- Rows of the boss column in free mode (bar plus room for a large icon).
local function rowStep(lay)
    local h = CL.Clamp(lay.height, 4, 60, 14)
    local s = lay.icon.show and CL.Clamp(lay.icon.size, 0, 80, 0) or 0
    return math.max(h, s) + 6
end

local function place(c)
    local f, k = c.owner, CL.Norm(c.key)
    local p, lay = CL.Place(k), CL.Layout(k)
    local w = CL.Width(k, f)
    c:ClearAllPoints()
    if p.mode == "free" then
        local h = holderFor(k)
        local step = rowStep(lay)
        h:SetSize(w, k == "boss" and step * 5 or CL.Clamp(lay.height, 4, 60, 14))
        h:Show()
        -- A free bar that is switched off keeps its place but shows no handle.
        ns.Mover:SetActive("CastBar_" .. k, on(c))
        c:SetParent(h)
        c:SetWidth(w)
        c:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -((c.index or 1) - 1) * step)
    else
        if holders[k] then
            holders[k]:Hide()
            ns.Mover:SetActive("CastBar_" .. k, false)
        end
        c:SetParent(f)
        local gap = CL.Clamp(p.gap, -20, 60, 3)
        if p.side == "above" then
            c:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, gap)
            c:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, gap)
        else
            c:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -gap)
            c:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -gap)
        end
    end
    CL.Apply(c, lay, w, c.unit == "player")
    -- Auras of target and focus move under the cast bar's space when it hangs below.
    if f.auraHolder then
        f.auraHolder:ClearAllPoints()
        f.auraHolder:SetPoint("TOPLEFT", M.BelowFrame(c.key) or f, "BOTTOMLEFT", 0, -3)
    end
end

-- The bar hanging under a unit frame (class resources and auras go below it), or nil.
function M.BelowFrame(key)
    local c = bars[key]
    if not c or not on(c) then return nil end
    local p = CL.Place(key)
    if p.mode == "free" or p.side == "above" then return nil end
    return c
end

-- Extra room a boss row needs for a bar at it (OwnFrames.PlaceInGroup).
function M.GroupExtra(key)
    local c = bars[key]
    if not c or not on(c) then return 0 end
    local p = CL.Place(key)
    if p.mode == "free" then return 0 end
    return CL.Clamp(CL.Layout(key).height, 4, 60, 14) + CL.Clamp(p.gap, -20, 60, 3)
end

local EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_INTERRUPTIBLE",
    "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_UPDATE",
    "UNIT_SPELLCAST_EMPOWER_STOP" }

local function binding(c)
    -- Time left: Blizzard's duration text binding samples the (secret) duration itself. It must be
    -- enabled to update the font string (tested 30.11.2026: without Enable the time stayed
    -- empty). Format "1.4": a numeric rule formatter with one decimal; else the seconds formatter.
    if not (C_DurationUtil and C_DurationUtil.CreateDurationTextBinding) then return end
    local ok, b = pcall(C_DurationUtil.CreateDurationTextBinding)
    if not (ok and b) then return end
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

local function build(u, f)
    local c = CreateFrame("Frame", "BorometerCast_" .. u.key, f)
    c.key, c.unit, c.owner, c.index = u.key, u.unit, f, u.index
    CL.BuildParts(c)
    binding(c)
    local fade = c:CreateAnimationGroup()
    fade.alpha = fade:CreateAnimation("Alpha")
    fade.alpha:SetFromAlpha(1)
    fade.alpha:SetToAlpha(0)
    fade:SetScript("OnFinished", function() hide(c) end)
    c.fade = fade
    for _, e in ipairs(EVENTS) do pcall(c.RegisterUnitEvent, c, e, c.unit) end
    c:SetScript("OnEvent", function(self, event, _, castID, spellID, a4)
        if on(self) then ns.Debug.Guard("CastBar", onEvent, self, event, castID, spellID, a4) end
    end)
    c:Hide()
    bars[u.key] = c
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

-- Places and layouts; out of combat (the bars hang on secure unit frames).
local function applyAll()
    for _, u in ipairs(UNITS) do
        local c = bars[u.key]
        if c then
            place(c)
            if on(c) then update(c) else hide(c) end
        end
    end
    for k, h in pairs(holders) do
        if not cfg()[k] then h:Hide() end
    end
    local OF = ns.OwnFramesModule
    if OF and OF.PlaceInGroup and OF.UNITS then
        for _, u in ipairs(OF.UNITS) do
            local f = u.group == "boss" and OF.GetFrame(u.key)
            if f then OF.PlaceInGroup(f, u) end
        end
    end
    if OF and OF.ClassPower then OF.ClassPower.Place() end
end

-- In combat the work waits once, however often the settings change meanwhile.
local queued = false
local function applyQueued()
    queued = false
    applyAll()
end

function M:Apply()
    wipe(colorObj)
    if not queued then
        queued = true
        ns.Combat:Defer(applyQueued)
    end
    if cfg().player and cfg().hideBlizzardPlayer then quietBlizzard()
    elseif ns.Skin.IsWidget(PlayerCastingBarFrame) and PlayerCastingBarFrame.bmQuiet then PlayerCastingBarFrame:SetAlpha(1) end
    if M.Designer and M.Designer.Refresh then M.Designer.Refresh() end
end

function M:OnEnable()
    local OF = ns.OwnFramesModule
    if not OF or not OF:IsActive() then
        ns.Combat:Defer(function() if OF and OF:IsActive() then M:OnEnable() end end)
        return
    end
    if next(bars) then return end
    for _, u in ipairs(UNITS) do
        local f = OF.GetFrame(u.key)
        if f then build(u, f) end
    end
    OF.GroupExtra = function(u) return u.group == "boss" and M.GroupExtra(u.key) or 0 end
    local function refresh(key) local c = bars[key] if c and on(c) then update(c) end end
    ns.Events:Register("PLAYER_TARGET_CHANGED", self, function() refresh("target") end)
    ns.Events:Register("PLAYER_FOCUS_CHANGED", self, function() refresh("focus") end)
    ns.Events:Register("UNIT_PET", self, function(_, _, unit) if unit == "player" then refresh("pet") end end)
    ns.Events:Register("INSTANCE_ENCOUNTER_ENGAGE_UNIT", self, function()
        for i = 1, 5 do refresh("boss" .. i) end
    end)
    self:Apply()
end

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf:Scripts("Unitframes", "OnEvent", function(visit) for _, c in pairs(bars) do visit(c) end end)
ns.Perf:Field("Unitframes", "Zauberleisten:Apply", M, "Apply")
