local _, ns = ...

-- States on action buttons: a red wash when the target is out of range, and BoroUI's own look
-- for a proc. Both follow Blizzard's events; nothing is polled. Own regions only, plus the
-- alpha of Blizzard's (unprotected) alert frame, so this also runs in combat.
local Theme = ns.Theme
local C = Theme.color
local AS = ns.ActionButtonSkin

local ST = {}
ns.ActionStateSkin = ST
ST.GLOWS = { { "blizzard", "Blizzard" }, { "ember", "Glutrand" } }
ST.RANGE_ALPHA, ST.WASH_ALPHA = 0.5, 0.2

local state = setmetatable({}, { __mode = "k" })  -- button -> its state regions
local function cfg() return ns.Config:Get("actionbars") end

-- Builds the regions of one styled button. Out of combat (called from the skin's pass).
function ST.Prepare(b)
    local p = AS.Parts(b)
    if not p or state[b] then return state[b] end
    local over = p.icon or b
    local s = {}
    s.range = b:CreateTexture(nil, "ARTWORK", nil, 2)
    s.range:SetTexture(Theme.bar)
    s.range:SetVertexColor(C.neg[1], C.neg[2], C.neg[3], ST.RANGE_ALPHA)
    s.range:SetAllPoints(over)
    s.range:Hide()
    -- Proc: a gold wash on the symbol and a pulsing gold ring on the edge.
    s.glow = b:CreateTexture(nil, "ARTWORK", nil, 3)
    s.glow:SetTexture(Theme.bar)
    s.glow:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], ST.WASH_ALPHA)
    s.glow:SetBlendMode("ADD")
    s.glow:SetAllPoints(over)
    s.glow:Hide()
    s.proc = b:CreateTexture(nil, "OVERLAY", nil, 6)
    s.proc:SetTexture(AS.RING)
    if type(s.proc.SetTextureSliceMargins) == "function" then
        s.proc:SetTextureSliceMargins(10, 10, 10, 10)
        s.proc:SetTextureSliceMode(Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0)
    end
    s.proc:SetVertexColor(C.lite[1], C.lite[2], C.lite[3], 1)
    s.proc:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
    s.proc:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
    s.proc:Hide()
    s.anim = s.proc:CreateAnimationGroup()
    s.anim:SetLooping("BOUNCE")
    local a = s.anim:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.35)
    a:SetDuration(0.55)
    a:SetSmoothing("IN_OUT")
    state[b] = s
    return s
end
function ST.State(b) return state[b] end  -- tests

local function setRange(b, out)
    local s = state[b]
    if not s or s.out == out then return end
    s.out = out
    s.range:SetShown(out)
end

-- The slot of a Blizzard action button (nil for stance, pet and the like).
local function slotOf(b)
    local a = b.action
    if ns.IsPlain(a) and type(a) == "number" and a > 0 then return a end
end

-- ACTION_RANGE_CHECK_UPDATE: one slot went in or out of range.
function ST.OnRange(slot, inRange, checks)
    if cfg().rangeTint == false then return end
    if not (ns.IsPlain(slot) and ns.IsPlain(inRange) and ns.IsPlain(checks)) then return end
    local out = checks == true and inRange == false
    local list = AS.Buttons()
    for i = 1, #list do
        local b = list[i]
        if state[b] and slotOf(b) == slot then setRange(b, out) end
    end
end

-- Every button asked once (slots, page or target changed; setting switched).
function ST.SyncRange()
    local on = cfg().rangeTint ~= false
    local fn = type(C_ActionBar) == "table" and C_ActionBar.IsActionInRange or rawget(_G, "IsActionInRange")
    local list = AS.Buttons()
    for i = 1, #list do
        local b = list[i]
        if state[b] then
            local out, slot = false, on and type(fn) == "function" and slotOf(b)
            if slot then
                local ok, r = pcall(fn, slot)
                out = ok and ns.IsPlain(r) and (r == false or r == 0)
            end
            setRange(b, out)
        end
    end
end

-- Proc: where Blizzard shows its alert, BoroUI shows its ring instead (setting "ember").
function ST.SyncProc()
    local ember = cfg().procGlow == "ember"
    local list = AS.Buttons()
    for i = 1, #list do
        local b = list[i]
        local s = state[b]
        if s then
            local alert, lit = b.SpellActivationAlert, false
            if AS.Usable(alert) and type(alert.SetAlpha) == "function" then
                local shown = alert:IsShown()
                lit = ns.IsPlain(shown) and shown == true
                if ember then
                    alert:SetAlpha(0)
                    s.hid = true
                elseif s.hid then
                    alert:SetAlpha(1)
                    s.hid = nil
                end
            end
            lit = lit and ember
            if s.lit ~= lit then
                s.lit = lit
                s.proc:SetShown(lit)
                s.glow:SetShown(lit)
                if lit then s.anim:Play() else s.anim:Stop() end
            end
        end
    end
end

function ST.Sync()
    ns.Debug.Guard("Skin:ActionState", ST.SyncRange)
    ns.Debug.Guard("Skin:ActionState", ST.SyncProc)
end

-- One pass a frame later (Blizzard's own handlers run first).
local pending = false
local function pass()
    pending = false
    ST.Sync()
end
function ST.Later()
    if pending then return end
    pending = true
    C_Timer.After(0, pass)
end

local owner = ns.Perf.Tag({}, "Skins")
function ST.Start()
    if ST.on then return end
    ST.on = true
    ns.Events:Register("ACTION_RANGE_CHECK_UPDATE", owner, function(_, _, slot, inRange, checks)
        ST.OnRange(slot, inRange, checks)
    end)
    for _, e in ipairs({ "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", "PLAYER_TARGET_CHANGED" }) do
        ns.Events:Register(e, owner, ST.Later)
    end
    ST.Sync()
end

-- "Abklingzeit-Zahlen zeigen": on also switches Blizzard's own option on (the engine draws the
-- numbers only then); off only hides them on the action bars.
function ST.CooldownNumbers()
    if cfg().showCooldown == false then return false end
    return type(GetCVar) ~= "function" or GetCVar("countdownForCooldowns") ~= "0"
end
function ST.SetCooldownNumbers(on)
    cfg().showCooldown = on and true or false
    if on and type(SetCVar) == "function" then pcall(SetCVar, "countdownForCooldowns", "1") end
end
