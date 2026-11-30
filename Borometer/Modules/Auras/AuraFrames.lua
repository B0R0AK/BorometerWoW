local _, ns = ...

-- Blizzard's buff and debuff bars in Borometer's own frames (wish 30.11.2026; own aura frames
-- were declined: in 12.x aura data is secret to addons in combat). Blizzard's BuffFrame and
-- DebuffFrame keep doing everything (durations, stacks, cancelling with a right click); Borometer
-- only gives them a holder: position (ns.Mover, Edit Mode) and scale. Icon size, rows and
-- direction stay in Blizzard's Edit Mode settings of the two bars.
-- Both are Edit Mode systems: their SetPoint/ClearAllPoints/SetScale are replaced by Edit Mode's
-- own versions. Borometer calls the original widget methods (SetPointBase, ClearAllPointsBase)
-- and never their overrides, so no Edit Mode code runs from addon code; the holder carries the
-- scale. When Blizzard places them again (Edit Mode, managed frame container), a post-hook
-- puts them back on the holder. The bars are not protected; this also works in combat.
local M = ns:NewModule("AuraFrames")
ns.AuraFramesModule = M

ns.Config:Register("auraframes", { takeover = true, buffScale = 1, debuffScale = 1 })
local function cfg() return ns.Config:Get("auraframes") end

local FRAMES = {
    { key = "buff", frame = "BuffFrame", label = "Buffs", pos = { "TOPRIGHT", "TOPRIGHT", -240, -16 } },
    { key = "debuff", frame = "DebuffFrame", label = "Debuffs", pos = { "TOPRIGHT", "TOPRIGHT", -240, -130 } },
}
local holders = {}
local placing = false

local function place(entry)
    local f, h = _G[entry.frame], holders[entry.key]
    if not ns.Skin.IsWidget(f) or not h or placing then return end
    placing = true
    local clear = f.ClearAllPointsBase or f.ClearAllPoints
    local set = f.SetPointBase or f.SetPoint
    clear(f)
    set(f, "TOPRIGHT", h, "TOPRIGHT", 0, 0)
    placing = false
end

function M:Apply()
    for _, e in ipairs(FRAMES) do
        local h = holders[e.key]
        if h then
            h:SetScale(math.max(0.5, math.min(2.5, cfg()[e.key .. "Scale"] or 1)))
            place(e)
        end
    end
end

-- The Edit Mode boxes of the two bars would stand where Blizzard keeps them; hidden like the
-- action bars' boxes (alpha, no mouse).
local function quietSelection(f)
    local sel = f.Selection
    if not ns.Skin.IsWidget(sel) then return end
    local function quiet(self)
        self:SetAlpha(0)
        if self.EnableMouse and not InCombatLockdown() then self:EnableMouse(false) end
    end
    for _, method in ipairs({ "Show", "ShowHighlighted", "ShowSelected" }) do
        if type(sel[method]) == "function" then hooksecurefunc(sel, method, quiet) end
    end
    quiet(sel)
end

local started = false
local function start()
    if started or not cfg().takeover then return end
    if not ns.Skin.IsWidget(BuffFrame) then return end
    started = true
    for _, e in ipairs(FRAMES) do
        local f = _G[e.frame]
        if ns.Skin.IsWidget(f) then
            local h = CreateFrame("Frame", "Borometer" .. e.frame .. "Holder", UIParent)
            h:SetSize(280, 44)
            h:SetFrameStrata(f:GetFrameStrata() or "LOW")
            holders[e.key] = h
            ns.Mover:Register(h, e.frame, e.pos, e.label)
            f:SetParent(h)
            -- Blizzard re-anchors through the (overridden) SetPoint; put it back afterwards.
            hooksecurefunc(f, "SetPoint", function() place(e) end)
            quietSelection(f)
        end
    end
    M:Apply()
end

function M:OnEnable()
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function()
        start()
        M:Apply()
    end)
    ns.Events:Register("ADDON_LOADED", self, function(_, _, addon)
        if addon == "Blizzard_BuffFrame" then start() end
    end)
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", function() M:Apply() end, M)
    end
    start()
end

function M:IsActive() return started end

function M:OnDisable()
    ns.Debug.Print("AuraFrames: Ausschalten wirkt nach /reload.")
end
