local _, ns = ...
local L = ns.L

-- UI scale on UIParent, below Blizzard's slider. SetScale moves protected children:
-- only out of combat (ns.Combat:Defer).
local M = ns:NewModule("UIScale")
ns.UIScale = M

-- Below Blizzard's 0.64: pixel perfect on 4K is 768/2160 = 0.356.
local MIN, MAX = 0.3, 1

-- mode: off (Blizzard's slider) | auto (pixel perfect times `factor`) | fixed (`value`)
ns.Config:Register("uiscale", { mode = "off", value = 0.71, factor = 1 })

-- Sizes of Borometer's own windows.
ns.Config:Register("elementScale", { settings = 1, tray = 1 })
local ELEMENTS = { settings = "BorometerSettings", tray = "BorometerAddonTray" }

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
    ns.Theme:RefreshPixelLines()
end

local function pixelPerfect()
    local _, height = GetPhysicalScreenSize()
    if not height or height <= 0 then return nil end
    return 768 / height
end

M.PixelPerfect = pixelPerfect

-- A scale that reads well on this screen: the pixel perfect one, enlarged by the smallest of these
-- steps that brings it to 0.6 or more (1080p: 0.71, 1440p: 0.67, 2160p: 0.71). nil without a screen size.
local STEPS = { 1, 1.25, 1.5, 2, 3 }
function M.Recommended()
    local pp = pixelPerfect()
    if not pp then return nil end
    for _, step in ipairs(STEPS) do
        if pp * step >= 0.6 then return math.min(MAX, math.floor(pp * step * 100 + 0.5) / 100) end
    end
    return MAX
end

function M:Target()
    local cfg = ns.Config:Get("uiscale")
    if cfg.mode == "auto" then
        local pp = pixelPerfect()
        return pp and pp * math.max(1, math.min(3, cfg.factor or 1))
    end
    if cfg.mode == "fixed" then return cfg.value end
end

-- Borometer's scale sits on UIParent only; Blizzard's own slider (CVar uiscale) is never written.
local applying = false
local function apply()
    if applying then return end
    local scale = M:Target()
    if not scale then ns.Theme:RefreshPixelLines() return end
    scale = math.max(MIN, math.min(MAX, scale))  -- not rounded: pixel perfect needs every digit
    applying = true
    if math.abs(UIParent:GetScale() - scale) > 0.0001 then UIParent:SetScale(scale) end
    applying = false
    ns.Theme:RefreshPixelLines()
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

-- A line for the settings page: screen, pixel perfect value, scale in use, interface size.
function M:Info()
    local w, h = GetPhysicalScreenSize()
    local pp = pixelPerfect()
    local sc = UIParent:GetScale()
    local uw, uh = UIParent:GetWidth(), UIParent:GetHeight()
    return L("Bildschirm %d × %d · pixelgenau %.3f · jetzt %.3f · Oberfläche %d × %d Einheiten"):format(
        w or 0, h or 0, pp or 0, sc or 0, math.floor((uw or 0) + 0.5), math.floor((uh or 0) + 0.5))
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
        ns.Theme:RefreshPixelLines()
    end)
end

-- Back to Blizzard's standard.
function M:ResetToBlizzard()
    ns.Config:Get("uiscale").mode = "off"
    ReloadUI()
end

function M:OnEnable()
    -- Blizzard re-applies its own scale on these; ours has to follow.
    ns.Events:Register("UI_SCALE_CHANGED", self, function()
        if applying then return end
        -- With "Fest" or "Pixelgenau" Borometer's value wins over Blizzard's slider.
        self:Apply()
    end)
    -- A second pass only when apply() had to wait for the end of a fight.
    local function again()
        if InCombatLockdown() then ns.Theme:RefreshPixelLines() end
    end
    ns.Events:Register("DISPLAY_SIZE_CHANGED", self, function() self:Apply() again() end)
    -- Pixel lines once everything has its final parent and scale (holders, element sizes).
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function()
        self:Apply()
        again()
        if C_Timer and C_Timer.After then C_Timer.After(2, function() ns.Theme:RefreshPixelLines() end) end
    end)
    self:Apply()
end

function M:OnDisable()
    ns.Events:UnregisterAll(self)
end
