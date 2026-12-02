local _, ns = ...

-- A short glow on an objective that made progress (setting "Aufleuchten bei Fortschritt", on).
-- After each paint of a quest, world quest or bonus objective its objectives' counts
-- (numFulfilled, plain numbers only) are compared with those of the last paint; a count that went
-- up lets its line glow once. The first paint of a quest only remembers. QUEST_LOG_UPDATE (which
-- also follows QUEST_WATCH_UPDATE) brings the layout, so nothing polls.
--
-- The glow: a gold wash behind the line (gold is allowed here: it marks a number that changed),
-- faded in and out by an AnimationGroup. Texture and animation are made once per objective line
-- and stay with it: the lines are pooled with their rows (Rows.lua), so the glows are pooled too.
-- No OnUpdate; the engine runs the animation.
local G = {}
ns.QuestTrackerGlow = G
local Theme = ns.Theme
local C = Theme.color
local R = ns.QuestTrackerRows

local last = {}   -- [questID] = { [objective index] = count }

local function num(v) return type(v) == "number" and ns.IsPlain(v) and v or nil end

local function done(ag) ag.tex:Hide() end

local function glowOf(r, l)
    local g = l.glow
    if g then return g end
    local tex = r:CreateTexture(nil, "BACKGROUND", nil, 2)
    tex:SetTexture(Theme.bar)
    tex:SetBlendMode("ADD")
    tex:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    tex:SetAlpha(0)
    tex:Hide()
    local ag = tex:CreateAnimationGroup()
    ag.tex = tex
    local up = ag:CreateAnimation("Alpha")
    up:SetFromAlpha(0)
    up:SetToAlpha(0.35)
    up:SetDuration(0.2)
    up:SetOrder(1)
    local down = ag:CreateAnimation("Alpha")
    down:SetFromAlpha(0.35)
    down:SetToAlpha(0)
    down:SetDuration(0.9)
    down:SetOrder(2)
    ag:SetScript("OnFinished", done)
    g = { tex = tex, ag = ag }
    l.glow = g
    return g
end

-- Lets line l of row r glow once.
function G.Play(r, l)
    local g = glowOf(r, l)
    local tex = g.tex
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", l.text, "TOPLEFT", -4, 2)
    tex:SetPoint("BOTTOM", l.text, "BOTTOM", 0, -2)
    tex:SetPoint("RIGHT", r, "RIGHT", -(R.PAD - 4), 0)
    tex:Show()
    g.ag:Stop()
    g.ag:Play()
end

-- After a paint: compare the counts of quest `id` with the last ones; `on`: the setting.
function G.Check(r, id, objectives, on)
    local prev = last[id]
    local first = prev == nil
    if first then
        prev = {}
        last[id] = prev
    end
    for i, obj in ipairs(objectives) do
        local have = num(obj.numFulfilled)
        if have then
            if on and not first and prev[i] and have > prev[i] then
                for _, l in ipairs(r.objs) do
                    if l.oi == i and l.text:IsShown() then G.Play(r, l) end
                end
            end
            prev[i] = have
        end
    end
end

function G.Forget(id) if id ~= nil and ns.IsPlain(id) then last[id] = nil end end

ns.Events:Register("QUEST_REMOVED", G, function(_, _, id) G.Forget(id) end)
ns.Events:Register("QUEST_TURNED_IN", G, function(_, _, id) G.Forget(id) end)
