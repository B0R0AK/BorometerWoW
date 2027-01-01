local _, ns = ...
local L = ns.L

-- Cast bars at the unit frames. Casts of other units are secret: everything goes to engine
-- widgets (SetTimerDuration, SetText, *FromBoolean). Secrets are only truth-tested, never
-- compared or computed. End states come from the plain events. Layout: CastLayout.lua.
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
-- Another addon took over the player's cast bar: Blizzard's bar no longer listens for casts
-- (unit cleared or events unregistered). BoroUI only fades that bar, so the sign is not its own.
-- Then BoroUI's player bar steps aside too.
local replaced = false
-- Second sign, read while the player casts: Blizzard's bar stays hidden (hidden, reparented or
-- stopped by its owner). BoroUI itself only fades it, so a cast still shows it.
local hiddenInCast = false
function M.Replaced() return replaced end
local function readReplaced()
    local b, now = PlayerCastingBarFrame, false
    if cfg().yield ~= false and ns.Skin.IsWidget(b) and type(b.IsEventRegistered) == "function" then
        local ok, reg = pcall(b.IsEventRegistered, b, "UNIT_SPELLCAST_START")
        now = (ok and ns.IsPlain(reg) and not reg) or hiddenInCast
    end
    if now == replaced then return false end
    replaced = now
    return true
end
M.ReadReplaced = readReplaced

local function wanted(key) return cfg()[CL.Norm(key)] and not (replaced and key == "player") and true or false end
local function on(c) return wanted(c.key) end
M.IsOn = wanted

-- Round ends for the veil, where the health bar under it is round. A mask is a picture whose
-- alpha cuts another texture.
-- `body`: the height of health and power bar as one block (round design), whose corners the veil follows.
local function veilCaps(c, h, left, right, body)
    if not c.caps then
        if not (left or right) then return end
        local Art = ns.OwnFramesModule.RingArt
        c.caps, c.capOn = {}, {}
        for i, side in ipairs({ "LEFT", "RIGHT" }) do
            local m = c:CreateMaskTexture()
            c.caps[i] = m
        end
    end
    local Art = ns.OwnFramesModule.RingArt
    local side, top = { "LEFT", "RIGHT" }, body and "TOP" or ""
    h = body or h
    for i, want in ipairs({ left and true or false, right and true or false }) do
        local m = c.caps[i]
        m:SetTexture(Art.CapFile(c, (body and Art.Body() or Art.CAP)[i], h), "CLAMP", "CLAMP")
        m:SetSize(h, h)
        m:ClearAllPoints()
        m:SetPoint(top .. side[i], c, top .. side[i], 0, 0)
        if want ~= (c.capOn[i] or false) then
            for _, t in ipairs({ c.bar:GetStatusBarTexture(), c.flash, c.spark }) do
                if want then t:AddMaskTexture(m) else t:RemoveMaskTexture(m) end
            end
            c.capOn[i] = want
        end
    end
end

-- Colour objects for the *FromBoolean calls; alpha below 1 for the veil over the health bar.
local colorObj = {}
local function colorOf(state, alpha)
    local id = state .. alpha
    local o = colorObj[id]
    if not o and CreateColor then
        local c = CL.Color(state)
        o = CreateColor(c[1], c[2], c[3], alpha)
        colorObj[id] = o
    end
    return o
end

-- Ticks of a channelled spell on the player's bar: thin strokes where the spell takes effect.
-- A channel empties the bar from right to left, so a tick that has fallen stands on the dark track.
-- The count comes from the player's own list (spell ID -> ticks), else it is one tick a second.
local function tickCount(spellID, s, e)
    local own = cfg().tickSpells
    local n = type(own) == "table" and plain(spellID) and own[spellID]
    if not n and plain(s) and plain(e) and type(s) == "number" and type(e) == "number" then
        n = math.floor((e - s) / 1000 + 0.5)
    end
    n = tonumber(n) or 0
    return n >= 2 and math.min(n, 20) or 0
end
M.TickCount = tickCount  -- tests
-- Strokes for n ticks; none below two.
local function drawTicks(c, n)
    c.ticks = c.ticks or {}
    local ink = Theme.color.pitch
    for i = 1, math.max(n - 1, #c.ticks) do
        local t = c.ticks[i]
        if not t then
            t = c.top:CreateTexture(nil, "BORDER")
            t:SetTexture(Theme.bar)
            t:SetVertexColor(ink[1], ink[2], ink[3], 0.7)
            t:SetWidth(2)
            c.ticks[i] = t
        end
        t:SetShown(i < n)
        if i < n then
            local x = (c.barW or 100) * i / n
            t:ClearAllPoints()
            t:SetPoint("TOP", c.bar, "TOPLEFT", x, 0)
            t:SetPoint("BOTTOM", c.bar, "BOTTOMLEFT", x, 0)
        end
    end
end
M.DrawTicks = drawTicks
local function ticks(c, channel)
    local n = 0
    if channel and c.key == "player" and cfg().ticks ~= false then
        local _, _, _, s, e, _, _, spellID = UnitChannelInfo(c.unit)
        n = tickCount(spellID, s, e)
    end
    drawTicks(c, n)
end

local function hide(c)
    if c.fade then c.fade:Stop() end
    ticks(c, false)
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
    c.channel = channel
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
    local alpha = c.veil and CL.VEIL_ALPHA or 1
    local locked, normal = colorOf("locked", alpha), colorOf(base, alpha)
    if type(notInt) == "boolean" and locked and normal then
        fill:SetVertexColorFromBoolean(notInt, locked, normal)
        if c.shield.on then c.shield:SetAlphaFromBoolean(notInt, 1, 0) end
    else
        local col = CL.Color(base)
        fill:SetVertexColor(col[1], col[2], col[3], alpha)
        c.shield:SetAlpha(0)
    end
    c.spark:SetShown(c.spark.on)
    latency(c, channel)
    ticks(c, channel)
    c:Show()
end
M.Update = update

-- Look of an ended cast ("done" | "failed"): the flash in its colour, a word instead of the spell.
local function paintEnd(c, state, word)
    local col = CL.Color(state)
    c.flash:SetVertexColor(col[1], col[2], col[3], 1)
    -- Over the health bar the flash stays light.
    c.flash:SetAlpha((state == "failed" and 1 or 0.8) * (c.veil and 0.5 or 1))
    c.flash:SetShown(state == "failed" or cfg().flash ~= false)
    if state == "failed" then
        c.name:SetText(word or "")
        c.time:SetText("")
    end
end
M.PaintEnd = paintEnd

-- End of a cast: "done" flashes and fades, "failed" holds the failed colour, then fades.
-- A failed attempt with another cast ID is ignored.
local function finish(c, state, word, castID)
    if not c:IsShown() then return end
    if state == "done" and c.state ~= "live" then return end
    if state == "failed" and not (c.state == "live" or c.state == "done") then return end
    if state == "failed" and c.castID and plain(castID) and castID ~= c.castID then return end
    -- A channel has no cast ID: a failed key press of another spell must not end its bar.
    if state == "failed" and c.channel and type(castID) ~= "nil" then return end
    c.state = state
    c.spark:Hide()
    c.latency:Hide()
    ticks(c, false)
    if state == "failed" and c.binding and type(c.binding.SetEnabled) == "function" then
        pcall(c.binding.SetEnabled, c.binding, false)
    end
    paintEnd(c, state, word)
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
        -- interruptedBy may be secret: truth test only.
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

-- Holder of a free bar, registered with the move mode on first use.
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

-- Row step of the boss column in free mode.
local function rowStep(lay)
    local h = CL.Height(lay)
    local s = lay.icon.show and CL.Clamp(lay.icon.size, 0, 80, 0) or 0
    return math.max(h, s) + 6
end

local function place(c)
    local f, k = c.owner, CL.Norm(c.key)
    local p, lay = CL.Place(k), CL.Layout(k)
    local w = CL.Width(k, f)
    c:ClearAllPoints()
    -- "Lichtkante": the bar lies on the health bar, above it and below the frame's texts.
    c.veil = p.mode ~= "free" and p.side == "veil" and f.health ~= nil
    if c.veil then
        if holders[k] then
            holders[k]:Hide()
            ns.Mover:SetActive("CastBar_" .. k, false)
        end
        c:SetParent(f)
        c:SetPoint("TOPLEFT", f.health, "TOPLEFT", 0, 0)
        c:SetPoint("BOTTOMRIGHT", f.health, "BOTTOMRIGHT", 0, 0)
        -- The frame's health text would lie under the spell's name: it rests while the veil shows.
        if not c.veilHook then
            c.veilHook = true
            c:HookScript("OnShow", function(self)
                if self.veil then (f.slant and f.name or f.hpText):SetAlpha(0) end
                if self.veil and f.slant and f.slantAt.stack then f.level:SetAlpha(0) end
            end)
            c:HookScript("OnHide", function()
                f.hpText:SetAlpha(1)
                f.name:SetAlpha(1)
                f.level:SetAlpha(1)
            end)
        end
    elseif p.mode == "free" then
        local h = holderFor(k)
        local step = rowStep(lay)
        h:SetSize(w, k == "boss" and step * 5 or (CL.Height(lay)))
        h:Show()
        -- A free bar switched off shows no handle.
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
    local level = c:GetParent():GetFrameLevel() + (c.veil and 4 or 1)
    c:SetFrameLevel(level)
    c.bar:SetFrameLevel(level + 1)
    c.top:SetFrameLevel(level + 3)
    if c.veil then
        local OF = ns.OwnFramesModule
        local g = OF.Geometry(k)
        local left = g.bare or (g.round and g.mirror)
        local right = g.bare or (g.round and not g.mirror)
        -- Room at an end: for a round end, or for the part of the bar that lies under the portrait ring.
        local function pad(round, atRing) return round and math.floor(g.health * 0.3) or (atRing and g.under or 0) end
        CL.ApplyVeil(c, lay, w, math.max(g.stack and 1 or 12, (g.round or g.slant) and g.health or (g.h - (g.power or 0) - (g.extra or 0))),
            pad(left, not g.mirror), pad(right, g.mirror), CL.Mirror(k))
        veilCaps(c, g.health, left, right, g.body)
    else
        veilCaps(c, 1, false, false)
        CL.Apply(c, lay, w, c.unit == "player", CL.Mirror(k))
    end
    M.PlaceAuras(c.key)
end

-- The bar hanging under a unit frame, or nil.
function M.BelowFrame(key)
    local c = bars[key]
    if not c or not on(c) then return nil end
    local p = CL.Place(key)
    if p.mode == "free" or p.side == "above" or p.side == "veil" then return nil end
    return c
end

-- Auras of target and focus stand below a bar hanging under the frame, and below the combo points there.
function M.PlaceAuras(key)
    local OF = ns.OwnFramesModule
    local f = OF.GetFrame(key)
    if not (f and f.auraHolder) then return end
    f.auraHolder:ClearAllPoints()
    f.auraHolder:SetPoint("TOPLEFT", M.BelowFrame(key) or f, "BOTTOMLEFT", 0, -3 - (key == "target" and OF.ClassPower.TargetRoom() or 0))
end

-- Extra room a boss row needs for its bar.
function M.GroupExtra(key)
    local c = bars[key]
    if not c or not on(c) then return 0 end
    local p = CL.Place(key)
    if p.mode == "free" or p.side == "veil" then return 0 end
    return (CL.Height(CL.Layout(key))) + CL.Clamp(p.gap, -20, 60, 3)
end

local EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_INTERRUPTIBLE",
    "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_EMPOWER_UPDATE",
    "UNIT_SPELLCAST_EMPOWER_STOP" }

local function binding(c)
    -- Time left: Blizzard's duration text binding; it must be enabled to update the text.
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
M.Binding = binding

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
local quiet = false
local function quietBlizzard()
    local b = PlayerCastingBarFrame
    if not ns.Skin.IsWidget(b) or quiet then return end
    quiet = true
    local function on() return not replaced and cfg().player and cfg().hideBlizzardPlayer end
    local busy = false
    -- hooksecurefunc runs our code after Blizzard's without replacing it.
    hooksecurefunc(b, "SetAlpha", function(self)
        if busy or not on() then return end
        busy = true
        self:SetAlpha(0)
        busy = false
    end)
    -- After an interrupt this animation shows the bar for a second without calling SetAlpha.
    local hold = b.HoldFadeOutAnim
    if ns.Skin.IsWidget(hold) and hold.Play and hold.Stop then
        hooksecurefunc(hold, "Play", function(self)
            if not on() then return end
            self:Stop()
            b:Hide()  -- what the animation does when it ends
        end)
    end
    b:SetAlpha(0)
end

-- Places and layouts; out of combat (the bars hang on secure frames).
local function applyAll()
    for _, u in ipairs(UNITS) do
        local c = bars[u.key]
        if c then
            place(c)
            if on(c) then update(c) else hide(c) end
        end
    end
    for k, h in pairs(holders) do
        if not wanted(k) then h:Hide() end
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

-- In combat the work waits once.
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
    readReplaced()
    if replaced then  -- the other addon decides about Blizzard's bar
    elseif cfg().player and cfg().hideBlizzardPlayer then quietBlizzard()
    elseif quiet then PlayerCastingBarFrame:SetAlpha(1) end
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
    -- Other addons switch Blizzard's bar off while loading or shortly after.
    local function recheck() if readReplaced() then M:Apply() end end
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function()
        recheck()
        C_Timer.After(3, recheck)
    end)
    -- A frame after the player's cast began, Blizzard's bar is up unless another addon keeps it away.
    local function castCheck()
        local b = PlayerCastingBarFrame
        if not ns.Skin.IsWidget(b) or type(b.IsVisible) ~= "function" then return end
        -- type() only: the values may be secret.
        local casting = (UnitCastingInfo and type((UnitCastingInfo("player"))) ~= "nil")
            or (UnitChannelInfo and type((UnitChannelInfo("player"))) ~= "nil")
        if not casting then return end
        -- Blizzard hides its bar itself while its overlay bar stands in (crafting, talent changes)
        -- or the interface is hidden (Alt+Z): no other addon took it then.
        local overlay = rawget(_G, "OverlayPlayerCastingBarFrame")
        if (ns.Skin.IsWidget(overlay) and overlay:IsVisible()) or not UIParent:IsVisible() then return end
        local seen = b:IsVisible() and true or false
        -- Edit Mode can hang Blizzard's bar on the player frame, which BoroUI hides: no other addon took it.
        local own = rawget(_G, "PlayerFrame")
        if own and b:GetParent() == own then seen = true end
        if hiddenInCast == not seen then return end
        hiddenInCast = not seen
        -- Remembered for the next login (outside the profiles), so BoroUI's bar does not
        -- flash up at the first cast before it steps aside.
        if BorometerDB then BorometerDB.castHidden = hiddenInCast or nil end
        recheck()
    end
    M._CastCheck = castCheck  -- tests
    -- A frame of its own, asked for the player only: registered for every unit these events
    -- would fire for each cast of anyone nearby.
    local watch = CreateFrame("Frame")
    watch:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
    watch:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
    watch:SetScript("OnEvent", function() C_Timer.After(0, castCheck) end)
    M._castWatch = watch  -- tests
    hiddenInCast = BorometerDB ~= nil and BorometerDB.castHidden == true
    ns.Events:Register("INSTANCE_ENCOUNTER_ENGAGE_UNIT", self, function()
        for i = 1, 5 do refresh("boss" .. i) end
    end)
    self:Apply()
end

-- /boro perf site.
ns.Perf:Scripts("Unitframes", "OnEvent", function(visit) for _, c in pairs(bars) do visit(c) end end)
ns.Perf:Field("Unitframes", "Zauberleisten:Apply", M, "Apply")
