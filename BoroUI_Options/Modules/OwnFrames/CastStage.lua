local ns = BoroUI_NS
local L = ns.L

-- The sample on the stage of the page "Zauberleisten": a cast bar built and laid out by the functions of the real one
-- (CastLayout.lua, CastBar.lua), with a sample spell. It listens to no unit and stores nothing.
local D, CL, CB = ns.CastDesigner, ns.CastLayout, ns.CastBarModule
local S = { state = "cast" }
D.Stage = S
S.STATES = { { "cast", "Zaubert" }, { "channel", "Kanalisiert" }, { "locked", "Nicht unterbrechbar" },
    { "failed", "Unterbrochen" }, { "done", "Fertig" } }
local SPELL = 116     -- Frostbolt
local SECONDS = 3     -- length of the sample cast
local sample, loop, duration

-- The bar fills by itself: the engine draws a duration object, an animation starts it over.
local function start()
    duration:SetTimeFromStart(GetTime(), SECONDS)
    local dir, now = Enum.StatusBarTimerDirection, Enum.StatusBarInterpolation
    sample.bar:SetTimerDuration(duration, now and now.Immediate or 0,
        dir and (S.state == "channel" and dir.RemainingTime or dir.ElapsedTime) or nil)
    if sample.binding then
        pcall(sample.binding.SetDuration, sample.binding, duration)
        pcall(sample.binding.SetEnabled, sample.binding, true)
    end
end
function S.Stop() if loop then loop:Stop() end end
local function rest(value, time)
    S.Stop()
    if sample.binding then pcall(sample.binding.SetEnabled, sample.binding, false) end
    sample.bar:SetMinMaxValues(0, 1)
    sample.bar:SetValue(value)
    sample.time:SetText(time)
end

function S.Build(canvas, mid)
    sample = CreateFrame("Frame", nil, canvas)
    sample:SetPoint("CENTER", mid, "CENTER", 0, 0)
    CL.BuildParts(sample)
    CB.Binding(sample)
    if C_DurationUtil and C_DurationUtil.CreateDuration and sample.bar.SetTimerDuration then
        duration = C_DurationUtil.CreateDuration()
        -- Only a clock: the animation changes nothing on its small frame. It rests while the page is closed.
        loop = CreateFrame("Frame", nil, sample):CreateAnimationGroup()
        loop:SetLooping("REPEAT")
        loop:CreateAnimation("Alpha"):SetDuration(SECONDS + 0.4)
        loop:SetScript("OnLoop", start)
        S.loop = loop  -- tests
    end
    return sample
end

-- The same button again: back to the running cast.
function S.Set(state)
    S.state = state ~= S.state and state or "cast"
    S.Stop()
    D.Refresh()
end

-- ghost: a switched-off part that is picked or under the pointer; it shows faintly.
function S.Draw(lay, w, isPlayer, ghost, picked)
    local c, state = sample, S.state
    local barW = CL.Apply(c, lay, w, isPlayer, CL.Mirror(D.Leaf()))
    local live, channel = state ~= "failed" and state ~= "done", state == "channel"
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(SPELL)
    c.icon:SetTexture(tex or "Interface\\Icons\\Spell_Frost_FrostBolt02")
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(SPELL)
    c.name:SetText(type(name) == "string" and ns.IsPlain(name) and name or L("Zauber"))
    c.flash:Hide()
    local col = CL.Color(live and state or "cast")
    c.bar:GetStatusBarTexture():SetVertexColor(col[1], col[2], col[3], 1)
    -- A picked spark stands still, so its place can be judged.
    if not live or not loop or picked == "spark" then
        rest(state == "done" and 1 or 0.6, state == "done" and "0.0" or "1.4")
    elseif not loop:IsPlaying() then
        start()
        loop:Play()
    end
    if not live then CB.PaintEnd(c, state, _G.INTERRUPTED or L("Unterbrochen")) end
    c.shield:SetAlpha(state == "locked" and c.shield.on and 1 or 0)
    c.spark:SetShown(live and c.spark.on)
    -- Latency at the end of the cast, on the left for a channel, which runs down.
    local side = channel and "LEFT" or "RIGHT"
    c.latency:ClearAllPoints()
    c.latency:SetPoint("TOP" .. side, c.bar, "TOP" .. side, 0, 0)
    c.latency:SetPoint("BOTTOM" .. side, c.bar, "BOTTOM" .. side, 0, 0)
    c.latency:SetWidth(math.max(2, barW * 0.12))
    c.latency:SetShown(live and c.latency.on)
    -- One tick a second, like a spell without an entry in the list.
    CB.DrawTicks(c, channel and isPlayer and CL.Config().ticks ~= false and SECONDS or 0)
    for _, k in ipairs({ "icon", "name", "time", "spark", "latency" }) do
        if k == ghost then c[k]:Show() end
        if k ~= "latency" and k ~= "spark" then c[k]:SetAlpha(k == ghost and 0.4 or 1) end
    end
    -- The shield shows only in its state; picked in another one it stands there faintly.
    if ghost == "shield" or picked == "shield" and state ~= "locked" then c.shield:SetAlpha(0.4) end
end
