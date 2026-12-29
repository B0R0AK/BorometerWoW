local _, ns = ...

-- Cooldown feedback on action buttons: the symbol turns grey while its ability is on cooldown,
-- and a short gold flash marks the moment it is ready again. Both are off until switched on.
-- Whether a cooldown runs, and whether it is only the global cooldown, is never a secret value
-- (a value the game hides from addons in combat), so this works in combat. How long it runs is
-- secret; the length is measured with BoroUI's own clock instead.
-- Protected buttons: no field, hook or script on them; only own textures and widget calls.
local Theme = ns.Theme
local C = Theme.color
local AS = ns.ActionButtonSkin

local CD = {}
ns.ActionCooldownSkin = CD
CD.TICK = 0.2  -- seconds between two looks at the buttons that are on cooldown

local parts = setmetatable({}, { __mode = "k" })  -- button -> { flash =, anim =, since =, slot =, grey = }
local running, count = {}, 0                      -- buttons on cooldown now
local owner = ns.Perf.Tag({}, "Skins")
local task

local function cfg() return ns.Config:Get("actionbars") end
local function wanted()
    local o = cfg()
    return o.cdDesaturate == true or o.cdFlash == true
end

local function slotOf(b)
    local a = b.action
    if ns.IsPlain(a) and type(a) == "number" and a > 0 then return a end
end

-- True while the slot's ability is on a cooldown of its own (not the global cooldown).
local function onCooldown(slot)
    if not (C_ActionBar and C_ActionBar.GetActionCooldown) then return false end
    local ok, info = pcall(C_ActionBar.GetActionCooldown, slot)
    if not ok or type(info) ~= "table" then return false end
    local active, global = info.isActive, info.isOnGCD
    -- isOnGCD may be missing (nil): that reads as "not the global cooldown", like Blizzard does.
    if not ns.IsPlain(active) or not (type(global) == "nil" or ns.IsPlain(global)) then return false end
    return active == true and global ~= true
end

-- Builds the flash of one styled button. Out of combat (called from the skin's pass).
function CD.Prepare(b)
    local skin = AS.Parts(b)
    if not skin then return end
    if parts[b] then
        parts[b].flash:SetTexture(AS.Fill(b))  -- the shape may have changed
        return parts[b]
    end
    local p = { icon = skin.icon }
    p.flash = b:CreateTexture(nil, "OVERLAY", nil, 5)
    p.flash:SetTexture(AS.Fill(b))
    p.flash:SetVertexColor(C.lite[1], C.lite[2], C.lite[3], 1)
    p.flash:SetBlendMode("ADD")
    p.flash:SetAllPoints(skin.icon or b)
    p.flash:Hide()
    p.anim = p.flash:CreateAnimationGroup()
    local a = p.anim:CreateAnimation("Alpha")
    a:SetFromAlpha(0.8)
    a:SetToAlpha(0)
    a:SetDuration(0.5)
    a:SetSmoothing("OUT")
    p.anim:SetScript("OnFinished", function() p.flash:Hide() end)
    parts[b] = p
    return p
end
function CD.State(b) return parts[b] end  -- tests

local function grey(p, on)
    if p.grey == on and not on then return end
    p.grey = on
    -- Set again on each look: Blizzard's own updates give the symbol its colour back.
    if p.icon then p.icon:SetDesaturated(on) end
end

-- One button: `on` says whether its ability is on cooldown now.
local function set(b, p, on, slot, quiet)
    local o = cfg()
    if on then
        if not p.since then
            p.since, p.slot = GetTime(), slot
            running[b] = true
            count = count + 1
        end
        if o.cdDesaturate == true then grey(p, true) elseif p.grey then grey(p, false) end
        return
    end
    if not p.since then return end
    local long = GetTime() - p.since
    local same = p.slot == slot
    p.since, p.slot = nil, nil
    running[b] = nil
    count = count - 1
    if p.grey then grey(p, false) end
    -- No flash when the bar only turned its page, or after a short cooldown.
    if quiet or not same or o.cdFlash ~= true or long < (tonumber(o.cdFlashMin) or 0) then return end
    if not b:IsVisible() then return end
    p.flash:Show()
    p.anim:Stop()
    p.anim:Play()
end

local function tick()
    for b in pairs(running) do
        local slot = slotOf(b)
        set(b, parts[b], slot ~= nil and onCooldown(slot), slot, false)
    end
    if count <= 0 and task then
        ns.Scheduler:Cancel(task)
        task = nil
    end
end
CD.Tick = tick

-- Every button once. quiet: slots or pages changed, an ended cooldown gets no flash.
function CD.Scan(quiet)
    local list = AS.Buttons()
    local want = wanted()
    for i = 1, #list do
        local b = list[i]
        local p = parts[b]
        if p then
            local slot = slotOf(b)
            set(b, p, want and slot ~= nil and onCooldown(slot), slot, quiet or not want)
        end
    end
    if count > 0 and not task then task = ns.Scheduler:Every(CD.TICK, tick, owner) end
end
function CD.Ticking() return task ~= nil end  -- tests

-- One scan a frame later (Blizzard's own handlers run first); a quiet request wins.
local pending, pendingQuiet = false, false
local function pass()
    local quiet = pendingQuiet
    pending, pendingQuiet = false, false
    ns.Debug.Guard("Skin:ActionCooldown", CD.Scan, quiet)
end
local function later(quiet)
    pendingQuiet = pendingQuiet or quiet
    if pending then return end
    pending = true
    C_Timer.After(0, pass)
end
-- Settings changed.
function CD.Sync() later(true) end

function CD.Start()
    if CD.on then return end
    CD.on = true
    for _, e in ipairs({ "SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES" }) do
        ns.Events:Register(e, owner, function() if wanted() then later(false) end end)
    end
    for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
        "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD" }) do
        ns.Events:Register(e, owner, function() if wanted() then later(true) end end)
    end
    later(true)
end
