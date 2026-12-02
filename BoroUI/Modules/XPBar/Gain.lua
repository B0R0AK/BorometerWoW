local _, ns = ...

-- A short note on an XP gain (02.12.2026): "+1,250" rises a few pixels from the bar's end and
-- fades. One font string, one AnimationGroup made once (no OnUpdate; the engine runs it). Gains
-- while it plays add up into the same note. On by default: it is small, quiet (lite ink at the
-- bar's end, gold only on the number, Glut-Regel) and the wish was for more feedback on XP; a
-- switch under Modi → Verhalten turns it off.
local M = ns.XPBar
local W = M.w
local Theme = ns.Theme
local C = Theme.color

local fs, ag, rise
local sum = 0
M._gain = function() return fs, ag, sum end  -- tests

function M.BuildGain(parent)
    fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(Theme.display, Theme.fs.sm, "")
    fs:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
    fs:SetAlpha(0)
    ag = fs:CreateAnimationGroup()
    rise = ag:CreateAnimation("Translation")
    rise:SetOffset(0, 10)
    rise:SetDuration(1.4)
    rise:SetSmoothing("OUT")
    rise:SetOrder(1)
    local fade = ag:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.9)
    fade:SetToAlpha(0)
    fade:SetStartDelay(0.8)
    fade:SetDuration(0.6)
    fade:SetOrder(1)
    -- Finished, or stopped (the bar hidden in the middle): nothing left on the screen.
    local function done()
        fs:SetAlpha(0)
        sum = 0
    end
    ag:SetScript("OnFinished", done)
    ag:SetScript("OnStop", done)
end

function M.StyleGain(face, size, edge)
    if fs then Theme:ApplyOutline(fs, face, size, edge) end
end

-- Beside the end of the bar, on the side facing the screen centre (like the text line), moving
-- away from the bar.
local function place()
    fs:ClearAllPoints()
    local holder = W.holder
    if M.Vertical() then
        fs:SetPoint("BOTTOM", holder, "TOP", 0, 4)
    elseif M.Upper() then
        fs:SetPoint("TOPRIGHT", holder, "BOTTOMRIGHT", -8, -2)
        rise:SetOffset(0, -10)  -- below the bar it drifts away from it, downwards
        return
    else
        fs:SetPoint("BOTTOMRIGHT", holder, "TOPRIGHT", -8, 2)
    end
    rise:SetOffset(0, 10)
end

function M.Gain(delta)
    if not fs or not M.cfg().gainText or not W.holder:IsShown() then return end
    local total = ag:IsPlaying() and sum + delta or delta
    ag:Stop()
    sum = total
    place()
    -- The note appears at once (alpha set here) and only the fade is animated: an Alpha animation
    -- does not act during its start delay, so the text stays at 0.9 until it fades.
    fs:SetAlpha(0.9)
    fs:SetText("+" .. M.Fmt()(sum))
    ag:Play()
end
