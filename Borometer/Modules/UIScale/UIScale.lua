local _, ns = ...
local L = ns.L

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

-- Setting the CVar fires UI_SCALE_CHANGED synchronously, which calls us again. Comparing with the
-- CVar's value was not enough: the client keeps it in its own precision, so the comparison could
-- fail every time and the loop overflowed the C stack (tested 30.11.2026, stepper in the settings
-- window). So: a guard while writing, and a value is written only once.
local applying, written = false, nil
local function apply()
    if applying then return end
    local scale = M:Target()
    if not scale then return end
    scale = math.max(MIN, math.min(MAX, scale))  -- not rounded: pixel perfect needs every digit
    applying = true
    if scale >= CVAR_MIN and scale <= CVAR_MAX then
        if GetCVar("useUiScale") ~= "1" then SetCVar("useUiScale", "1") end
        if written ~= scale and math.abs((tonumber(GetCVar("uiscale")) or 0) - scale) > 0.001 then
            written = scale
            SetCVar("uiscale", tostring(scale))
        end
    end
    if math.abs(UIParent:GetScale() - scale) > 0.001 then UIParent:SetScale(scale) end
    applying = false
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
        ns.Debug.Print(L("UI-Skalierung: %s%s"):format(cfg.mode,
            target and (" (%.3f)"):format(target) or ""))
        return
    end
    if cfg.mode == "off" then
        self:Release()
        return
    end
    self:Apply()
end

-- Back to Blizzard's setting at once: UIParent takes the scale of Blizzard's slider again.
function M:Release()
    ns.Combat:Defer(function()
        local cvar = tonumber(GetCVar("uiscale"))
        if GetCVar("useUiScale") == "1" and cvar then
            UIParent:SetScale(cvar)
        else
            UIParent:SetScale(1)
        end
        written = nil
    end)
end

function M:OnEnable()
    -- Blizzard re-applies its own scale on these; ours has to follow.
    ns.Events:Register("UI_SCALE_CHANGED", self, function()
        if applying then return end
        -- Blizzard's own slider moved (tested 30.11.2026: with "Fest" set, Blizzard's slider could
        -- not make the UI smaller, Borometer set it back). A fixed value follows Blizzard's slider;
        -- pixel perfect stays pixel perfect.
        local cfg = ns.Config:Get("uiscale")
        local cvar = tonumber(GetCVar("uiscale"))
        if cfg.mode == "fixed" and cvar and GetCVar("useUiScale") == "1" and math.abs(cvar - cfg.value) > 0.001 then
            cfg.value = cvar
            written = cvar
        end
        self:Apply()
    end)
    ns.Events:Register("DISPLAY_SIZE_CHANGED", self, function() self:Apply() end)
    self:Apply()
end

function M:OnDisable()
    ns.Events:UnregisterAll(self)
end
