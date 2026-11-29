local _, ns = ...

-- UI scale. Blizzard's own slider (CVar uiscale) stops at 0.65; pixel-perfect scale on
-- 1440p and 4K is lower (768 / screen height), so below that we scale UIParent directly.
-- UIParent:SetScale moves protected children, hence only out of combat (ns.Combat:Defer).
local M = ns:NewModule("UIScale")
ns.UIScale = M

local CVAR_MIN, CVAR_MAX = 0.65, 1.15
local MIN, MAX = 0.4, 1.15

ns.Config:Register("uiscale", { mode = "off", value = 0.71 })  -- mode: off | auto | fixed

local function pixelPerfect()
    local _, height = GetPhysicalScreenSize()
    if not height or height <= 0 then return nil end
    return 768 / height
end

function M:Target()
    local cfg = ns.Config:Get("uiscale")
    if cfg.mode == "auto" then return pixelPerfect() end
    if cfg.mode == "fixed" then return cfg.value end
end

local function apply()
    local scale = M:Target()
    if not scale then return end
    scale = math.max(MIN, math.min(MAX, scale))
    -- Setting a CVar fires UI_SCALE_CHANGED, which calls us again: only write on a change.
    if scale >= CVAR_MIN and scale <= CVAR_MAX then
        if GetCVar("useUiScale") ~= "1" then SetCVar("useUiScale", "1") end
        if math.abs((tonumber(GetCVar("uiscale")) or 0) - scale) > 0.001 then
            SetCVar("uiscale", tostring(scale))
        end
    end
    if math.abs(UIParent:GetScale() - scale) > 0.001 then UIParent:SetScale(scale) end
end

function M:Apply()
    ns.Combat:Defer(apply)
end

-- `arg`: number (fixed), "auto" (pixel perfect) or "off" (leave Blizzard's setting alone).
function M:Set(arg)
    local cfg = ns.Config:Get("uiscale")
    local n = tonumber(arg)
    if n then
        cfg.mode, cfg.value = "fixed", math.max(MIN, math.min(MAX, n))
    elseif arg == "auto" or arg == "off" then
        cfg.mode = arg
    else
        local target = self:Target()
        ns.Debug.Print(("UI-Skalierung: %s%s"):format(cfg.mode,
            target and (" (%.3f)"):format(target) or ""))
        return
    end
    if cfg.mode == "off" then
        ns.Debug.Print("UI-Skalierung aus, Blizzards Einstellung gilt nach /reload.")
        return
    end
    self:Apply()
end

function M:OnEnable()
    -- Blizzard re-applies its own scale on these; ours has to follow.
    ns.Events:Register("UI_SCALE_CHANGED", self, function() self:Apply() end)
    ns.Events:Register("DISPLAY_SIZE_CHANGED", self, function() self:Apply() end)
    self:Apply()
end

function M:OnDisable()
    ns.Events:UnregisterAll(self)
end
