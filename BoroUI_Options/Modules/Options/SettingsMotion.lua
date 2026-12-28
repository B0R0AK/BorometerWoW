local ns = BoroUI_NS

-- The settings window's short movements: soft scrolling, a page that fades in, a row that blinks.
-- Each ends by itself; at rest nothing runs.
local M = {}
ns.SettingsMotion = M
local Theme = ns.Theme
local C = Theme.color

M.GLIDE = 0.16  -- seconds one scroll takes

local task, goal

-- Where a running scroll ends, nil at rest.
function M.Goal() return goal end
function M.Stop()
    ns.Scheduler:Cancel(task)
    task, goal = nil, nil
end

-- Scrolls softly to `to`; moved() runs after every step.
function M.Scroll(scroll, to, moved)
    M.Stop()
    local from, start = scroll:GetVerticalScroll() or 0, GetTime()
    goal = to
    task = ns.Scheduler:Every(0, function()
        local p = math.min(1, (GetTime() - start) / M.GLIDE)
        -- Fast first, slow at the end.
        scroll:SetVerticalScroll(from + (to - from) * (1 - (1 - p) ^ 2))
        if p == 1 then M.Stop() end
        moved()
    end, M)
end

local function fade(group, order, from, to, seconds, delay)
    local a = group:CreateAnimation("Alpha")
    a:SetOrder(order)
    a:SetFromAlpha(from)
    a:SetToAlpha(to)
    a:SetDuration(seconds)
    if delay then a:SetStartDelay(delay) end
end

function M.FadeIn(frame)
    if not frame.fadeIn then
        frame.fadeIn = frame:CreateAnimationGroup()
        fade(frame.fadeIn, 1, 0, 1, 0.18)
    end
    frame.fadeIn:Stop()
    frame.fadeIn:Play()
end

-- Lights up what a jump leads to: blinks once, stays a moment, fades.
local flash
function M.Flash(body, obj)
    if not flash then
        flash = CreateFrame("Frame", nil, body)
        flash.plate = Theme:Plate(flash, { radius = Theme.radius.nest, fill = C.pickWash, ring = C.gold })
        flash.anim = flash:CreateAnimationGroup()
        fade(flash.anim, 1, 1, 0.2, 0.15)
        fade(flash.anim, 2, 0.2, 1, 0.15)
        fade(flash.anim, 3, 1, 0, 0.9, 0.7)
        flash.anim:SetScript("OnFinished", function() flash:Hide() end)
        M.flash = flash  -- tests
    end
    flash:ClearAllPoints()
    if obj.isTile then  -- not the whole line: other tiles stand beside it
        flash:SetPoint("TOPLEFT", obj, "TOPLEFT", -4, 4)
        flash:SetPoint("BOTTOMRIGHT", obj, "BOTTOMRIGHT", 4, -4)
    else
        flash:SetPoint("TOPLEFT", body, "TOPLEFT", -6, 0)
        flash:SetPoint("RIGHT", body, "RIGHT", 4, 0)
        flash:SetPoint("TOP", obj, "TOP", 0, 5)
        flash:SetPoint("BOTTOM", obj, "BOTTOM", 0, -5)
    end
    flash:SetFrameLevel(body:GetFrameLevel() + 1)
    flash:Show()
    flash.anim:Stop()
    flash.anim:Play()
end
