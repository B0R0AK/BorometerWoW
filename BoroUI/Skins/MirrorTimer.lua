local _, ns = ...

-- Breath, fatigue and feign death (Blizzard_MirrorTimer/Mainline, the same in WoW Forever):
-- MirrorTimerContainer holds three MirrorTimerTemplate frames (mirrorTimers, 206x32) with a
-- StatusBar at the top, the label under it in a text box (TextBorder), a background and the cast
-- bar frame (Border). Wish 02.12.2026 (screenshot "Breath": a garish bar that did not fill the
-- card, the label under it, no time): one quiet lane like the XP bar - dark track with a
-- hairline, a muted fill in the timer's tone (breath cool, fatigue amber, death and feign death
-- neutral), a soft glow at the fill's edge, the name in the bar and the time left in gold.
-- The container is an Edit Mode system and a layout frame (EditModeTimerBarsSystemTemplate,
-- VerticalLayoutFrame) and Blizzard's Setup sets the bar's atlas on every start. So nothing of
-- Blizzard's is restyled or hooked (before 02.12.2026: hooksecurefunc on Setup): its bar and
-- label turn invisible (alpha only), and BoroUI's own lane lies in each timer frame, inside its
-- 206x32, so the container's layout and Edit Mode measure what they measured before. No method of
-- the container or a timer is called, no field written; the container gets no child.
-- The lane follows Blizzard's own bar (its value and range) on BoroUI's scheduler, only while a
-- timer is visible; the kind of the timer is read from Blizzard's frame, rate and pause from
-- GetMirrorTimerInfo. Size, place and font are not settings: the look only.
-- In Edit Mode Blizzard shows all three frames without a timer (SetIsInEditMode: an empty bar, no
-- label). The lane then shows a sample instead of an empty track: one bar per kind in its tone,
-- partly filled, with the kind's name (added 02.12.2026: the placeholders read as unskinned).
local L = ns.L
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain
local floor = math.floor

local MT = {}
ns.MirrorTimerSkin = MT

local lanes = setmetatable({}, { __mode = "k" })  -- Blizzard's timer frame -> BoroUI's lane
local TONE = { BREATH = "info", EXHAUSTION = "amber", DEATH = "dim", FEIGNDEATH = "dim" }
local MUTE = 0.3     -- share of the dark surface mixed into the tone
local TICK = 0.1
local NBSP = "\194\160"
-- Edit Mode's placeholders, by the frame's place in the container: kind, name, share filled.
local SAMPLE = { { "BREATH", "Atem", 0.7 }, { "EXHAUSTION", "Erschöpfung", 0.45 }, { "FEIGNDEATH", "Totstellen", 0.85 } }

local function tone(kind)
    local c, d = C[TONE[kind] or "info"], C.comb
    return c[1] + (d[1] - c[1]) * MUTE, c[2] + (d[2] - c[2]) * MUTE, c[3] + (d[3] - c[3]) * MUTE
end

local function build(timer)
    for _, r in ipairs({ timer:GetRegions() }) do
        if isWidget(r) then r:SetAlpha(0) end  -- text box, background, frame, Blizzard's label
    end
    local theirs = timer.StatusBar
    if isWidget(theirs) then theirs:SetAlpha(0) end
    local s = {}
    s.frame = CreateFrame("Frame", nil, timer)
    s.frame:SetPoint("TOPLEFT", timer, "TOPLEFT", 4, -6)
    s.frame:SetPoint("BOTTOMRIGHT", timer, "BOTTOMRIGHT", -4, 6)
    s.plate = Theme:Plate(s.frame, { radius = R.control, grad = Theme.grad.bar, ring = C.hairStrong, keepRing = true })
    local bar = CreateFrame("StatusBar", nil, s.frame)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture(Theme.bar)
    bar:SetMinMaxValues(0, 1)
    s.bar = bar
    local fill = bar:GetStatusBarTexture()
    s.glow = bar:CreateTexture(nil, "OVERLAY")
    s.glow:SetTexture(Theme.bar)
    s.glow:SetBlendMode("ADD")
    s.glow:SetWidth(14)
    s.glow:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    s.glow:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    s.spark = bar:CreateTexture(nil, "OVERLAY")
    s.spark:SetTexture(Theme.bar)
    s.spark:SetWidth(1)
    s.spark:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    s.spark:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    s.name = Theme:Text(bar, Theme.fs.xs, C.text, "labelBold")
    s.time = Theme:Text(bar, Theme.fs.xs, C.gold, "labelBold")
    s.time:SetPoint("RIGHT", bar, "RIGHT", -6, 0)
    lanes[timer] = s
    return s
end

-- Rate (units per second, negative while it runs out) and pause of a running timer.
local function info(kind)
    if type(GetMirrorTimerInfo) ~= "function" then return end
    for i = 1, 3 do
        local name, _, _, scale, paused = GetMirrorTimerInfo(i)
        if IsPlain(name) and name == kind then
            return IsPlain(scale) and type(scale) == "number" and scale or nil,
                IsPlain(paused) and (paused == true or (type(paused) == "number" and paused > 0)) or false
        end
    end
end

local function clock(seconds)
    seconds = floor(seconds + 0.5)
    if seconds >= 60 then return ("%d:%02d"):format(floor(seconds / 60), seconds % 60) end
    return ("%d%ss"):format(seconds, NBSP)
end

-- Value and time: Blizzard moves its own (invisible) bar every frame; the lane takes its range
-- and value. A value that is not plain goes to the engine as it is and no time is shown.
local function follow(timer, s)
    if s.sample then return end
    local theirs = timer.StatusBar
    if not isWidget(theirs) or type(theirs.GetValue) ~= "function" then return end
    local lo, hi = theirs:GetMinMaxValues()
    local v = theirs:GetValue()
    -- The range is set when it changed, not on every tick.
    if IsPlain(lo) and IsPlain(hi) and (lo ~= s.lo or hi ~= s.hi) then
        s.lo, s.hi = lo, hi
        s.bar:SetMinMaxValues(lo, hi)
    end
    s.bar:SetValue(v)
    local plain = IsPlain(v) and type(v) == "number"
    local lit = not plain or v > 0
    if lit ~= s.lit then
        s.lit = lit
        s.glow:SetShown(lit)
        s.spark:SetShown(lit)
    end
    local sec = plain and s.rate and s.rate < 0 and not s.paused and floor(v / -s.rate + 0.5) or nil
    if sec == s.sec then return end
    s.sec = sec
    s.time:SetText(sec and clock(sec) or "")
    -- With a time the name stands left, without one in the middle.
    if (sec ~= nil) ~= s.split then
        s.split = sec ~= nil
        s.name:ClearAllPoints()
        if s.split then s.name:SetPoint("LEFT", s.bar, "LEFT", 6, 0) else s.name:SetPoint("CENTER", s.bar, "CENTER", 0, 0) end
    end
end

-- Kind, name and rate: on show and a frame after Blizzard's own handling of the timer events.
local function paint(timer, index)
    if not isWidget(timer) or (type(timer.IsForbidden) == "function" and timer:IsForbidden()) then return end
    local s = lanes[timer] or build(timer)
    local kind = timer.timer
    kind = IsPlain(kind) and type(kind) == "string" and kind or nil
    -- Visible without a timer: Edit Mode's placeholder.
    local sample = not kind and SAMPLE[index] or nil
    s.sample = sample
    if sample then kind = sample[1] end
    if kind ~= s.kind or not s.toned then
        s.kind, s.toned = kind, true
        local r, g, b = tone(kind)
        s.bar:SetStatusBarColor(r, g, b, 1)
        s.glow:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, 0.45))
        s.spark:SetVertexColor(r + (1 - r) * 0.5, g + (1 - g) * 0.5, b + (1 - b) * 0.5, 0.9)
    end
    if s.split == nil then
        s.split = false
        s.name:SetPoint("CENTER", s.bar, "CENTER", 0, 0)
    end
    s.rate, s.paused = nil, false
    if sample then
        s.name:SetText(L(sample[2]))
        s.bar:SetMinMaxValues(0, 1)
        s.bar:SetValue(sample[3])
        s.sec, s.lit = nil, true
        s.glow:SetShown(true)
        s.spark:SetShown(true)
        s.time:SetText("")
        if s.split then
            s.split = false
            s.name:ClearAllPoints()
            s.name:SetPoint("CENTER", s.bar, "CENTER", 0, 0)
        end
        return
    end
    local label = isWidget(timer.Text) and type(timer.Text.GetText) == "function" and timer.Text:GetText()
    s.name:SetText(label or "")
    if kind then s.rate, s.paused = info(kind) end
    follow(timer, s)
end
function MT.LaneOf(timer) return lanes[timer] end  -- tests

local function timers()
    local box = rawget(_G, "MirrorTimerContainer")
    return isWidget(box) and type(box.mirrorTimers) == "table" and box.mirrorTimers or {}
end

function MT.Paint()
    for index, timer in ipairs(timers()) do ns.Debug.Guard("Skin:MirrorTimer", paint, timer, index) end
end

local function visible(timer)
    return isWidget(timer) and type(timer.IsVisible) == "function" and timer:IsVisible()
end

-- Runs only while a timer is visible.
local owner = ns.Perf.Tag({}, "Skins")
local EVENTS = { "MIRROR_TIMER_START", "MIRROR_TIMER_STOP", "MIRROR_TIMER_PAUSE" }
local pending = false
local function tick()
    for _, timer in ipairs(timers()) do
        local s = lanes[timer]
        if s and visible(timer) then follow(timer, s) end
    end
end
MT.Tick = tick  -- tests
local function now()
    pending = false
    if MT.task then MT.Paint() end
end
local function later()
    if pending or not MT.task then return end
    pending = true
    C_Timer.After(0, now)
end
local function sync()
    local any = false
    for _, timer in ipairs(timers()) do any = any or visible(timer) end
    if any and not MT.task then
        MT.task = ns.Scheduler:Every(TICK, tick, owner)
        for _, e in ipairs(EVENTS) do ns.Events:Register(e, owner, later) end
    elseif not any and MT.task then
        ns.Scheduler:Cancel(MT.task)
        MT.task = nil
        ns.Events:UnregisterAll(owner)
    end
    if any then
        MT.Paint()
        later()  -- once more after Blizzard's own Setup
    end
end

Skin:Register("MirrorTimer", "Blizzard_MirrorTimer", function()
    if MT.on then return end
    local list = timers()
    if #list == 0 then return end
    MT.on = true
    for _, timer in ipairs(list) do
        if isWidget(timer) then
            lanes[timer] = lanes[timer] or build(timer)
            -- BoroUI's own child in the timer frame reports its show and hide (also the container's).
            ns.CharacterSkin.Probe(timer, sync, sync)
        end
    end
    sync()
end)
