local _, ns = ...
local L = ns.L

-- UI scale on UIParent (Blizzard's slider stops at 0.65; pixel perfect on 1440p and 4K is lower).
-- UIParent:SetScale moves protected children, hence only out of combat (ns.Combat:Defer).
-- Also the size of Borometer's own windows (settings, Ember ring, addon tray): ns.ElementScale.
local M = ns:NewModule("UIScale")
ns.UIScale = M

local MIN, MAX = 0.4, 1  -- above 1 the UI outgrows the screen (Edit Mode's Save out of reach)

ns.Config:Register("uiscale", { mode = "off", value = 0.71 })  -- mode: off | auto | fixed

-- Sizes of Borometer's own windows (wish 30.11.2026: single elements bigger or smaller). Blizzard's
-- elements (minimap, meter, unit frames, buffs, bars, quest tracker) are sized in Edit Mode.
ns.Config:Register("elementScale", { settings = 1, ring = 1, tray = 1 })
local ELEMENTS = { settings = "BorometerSettings", ring = "BorometerRingFrame", tray = "BorometerAddonTray" }

function ns.ElementScale(key)
    local v = ns.Config.ready and ns.Config:Get("elementScale")[key] or 1
    return math.max(0.5, math.min(2, tonumber(v) or 1))
end

-- Re-applies the sizes to the windows that exist (they read ns.ElementScale when they are built).
function M:ApplyElements()
    for key, name in pairs(ELEMENTS) do
        local f = _G[name]
        if f and f.SetScale then f:SetScale(ns.ElementScale(key)) end
    end
end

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

-- Borometer's scale sits on UIParent only; Blizzard's own slider (CVar uiscale) is never written.
-- Then "Blizzard" in the settings gives back exactly the slider's value, and "Fest" / "Pixelgenau"
-- are visibly different from it (tested 30.11.2026: "Fest" used to write the slider, so both
-- looked the same). The client puts the slider's scale back on UIParent on UI_SCALE_CHANGED and
-- display changes; the events below put ours back. Writing the CVar from here also caused a
-- C stack overflow (UI_SCALE_CHANGED fired inside SetCVar), which is gone with it.
local applying = false
local function apply()
    if applying then return end
    local scale = M:Target()
    if not scale then return end
    scale = math.max(MIN, math.min(MAX, scale))  -- not rounded: pixel perfect needs every digit
    applying = true
    if math.abs(UIParent:GetScale() - scale) > 0.0001 then UIParent:SetScale(scale) end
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
    end)
end

-- Back to Blizzard's standard: Borometer's scale off and a reload, so the client sets the
-- interface scale from its own setting again (Blizzard's slider and "use UI scale" stay as the
-- player set them in Blizzard's options).
function M:ResetToBlizzard()
    ns.Config:Get("uiscale").mode = "off"
    ReloadUI()
end

function M:OnEnable()
    -- Blizzard re-applies its own scale on these; ours has to follow.
    ns.Events:Register("UI_SCALE_CHANGED", self, function()
        if applying then return end
        -- With "Fest" or "Pixelgenau" Borometer's value wins over Blizzard's slider; "Blizzard" in
        -- the settings hands the scale back.
        self:Apply()
    end)
    ns.Events:Register("DISPLAY_SIZE_CHANGED", self, function() self:Apply() end)
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function() self:Apply() end)
    self:Apply()
end

function M:OnDisable()
    ns.Events:UnregisterAll(self)
end
