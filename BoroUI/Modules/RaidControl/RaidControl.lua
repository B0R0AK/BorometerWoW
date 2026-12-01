local _, ns = ...
local L = ns.L

-- Raid control as one button (wish 30.11.2026: "am besten als ein raid control button").
-- Blizzard's group manager (CompactRaidFrameManager, Blizzard_CompactRaidFrames, read from
-- Forever's UI code) is a tab that slides out of the left screen edge. Borometer replaces the tab
-- with a small button that can be moved ("Verschieben"); a click opens the manager beside it and
-- closes it again. The manager itself gets the Borometer look: its painted background (an atlas
-- Blizzard re-sets on every group change; alpha survives) is off, a card lies under it, the
-- dividers become hairlines, the labels Borometer type, its buttons and dropdowns go through the
-- generic window skin. The button shows only when Blizzard shows the manager (in a group).
-- Blizzard places the manager in its own Expand/Collapse; post-hooks place it again. Positions
-- change only out of combat (ns.Combat:Defer) in case the manager is protected.
local M = ns:NewModule("RaidControl")
ns.RaidControlModule = M
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("raidcontrol", { enabled = true })
local function cfg() return ns.Config:Get("raidcontrol") end

local button, label

local function manager() return CompactRaidFrameManager end

local function placeOpen()
    local m = manager()
    if not Skin.IsWidget(m) or not button then return end
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -4)
    m:SetClampedToScreen(true)
    m:SetAlpha(1)
    m:EnableMouse(true)
    if Skin.IsWidget(m.toggleButtonBack) then m.toggleButtonBack:Hide() end
end

local function placeClosed()
    local m = manager()
    if not Skin.IsWidget(m) then return end
    m:SetAlpha(0)
    m:EnableMouse(false)
    if Skin.IsWidget(m.toggleButtonForward) then m.toggleButtonForward:Hide() end
end

local function sync()
    local m = manager()
    if not Skin.IsWidget(m) or not button then return end
    button:SetShown(m:IsShown())
    label:SetText(IsInRaid and IsInRaid() and L("Raid") or L("Gruppe"))
    if m.collapsed then ns.Combat:Defer(placeClosed) else ns.Combat:Defer(placeOpen) end
end

-- Look of the manager panel.
local function dividers()
    local m = manager()
    for _, key in ipairs({ "dividerVerticalPool", "dividerHorizontalPool" }) do
        local pool = m[key]
        if type(pool) == "table" and type(pool.EnumerateActive) == "function" then
            for t in pool:EnumerateActive() do
                if Skin.IsWidget(t) then Skin.Tint(t, C.hairStrong, true) end
            end
        end
    end
end

-- For leaders Blizzard shows a mode dropdown on top of the "Party"/"Raid" title; its painted
-- background hid the title, the skinned dropdown does not. Title off while the dropdown shows.
local function titleUnderDropdown()
    local d = manager().displayFrame
    if not Skin.IsWidget(d) or not Skin.IsWidget(d.label) then return end
    local dd = d.ModeControlDropdown
    d.label:SetAlpha(Skin.IsWidget(dd) and dd:IsShown() and 0 or 1)
end

local function skinManager()
    local m = manager()
    if not Skin.IsWidget(m) or not Skin.Once(m) then return end
    if Skin.IsWidget(m.Background) then m.Background:SetAlpha(0) end
    Theme:Plate(m, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, lit = true })
    local d = m.displayFrame
    if Skin.IsWidget(d) then
        Skin.Font(d.label, "headline", C.text)
        Skin.Font(d.memberCountLabel, "value", C.lite)
    end
    Skin.Scan(m)
    if type(CompactRaidFrameManager_UpdateOptionsFlowContainer) == "function" then
        hooksecurefunc("CompactRaidFrameManager_UpdateOptionsFlowContainer", function()
            ns.Debug.Guard("RaidControl", dividers)
            ns.Debug.Guard("RaidControl", titleUnderDropdown)
        end)
    end
    dividers()
    titleUnderDropdown()
end

local function build()
    button = CreateFrame("Button", "BorometerRaidControl", UIParent)
    button:SetSize(72, 24)
    button:SetFrameStrata("MEDIUM")
    local plate = Theme:Plate(button, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true })
    label = Theme:Text(button, nil, C.text, "labelBold")
    label:SetPoint("CENTER", 0, 0)
    label:SetText(L("Gruppe"))
    button:SetScript("OnEnter", function(self)
        plate:SetFill(Theme.grad.lift3)
        plate:SetRing(C.ctlEdgeHi)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L("Gruppen-Steuerung"))
        GameTooltip:AddLine(L("Markierungen, Bereitschaftscheck, Rollen, Gruppenfenster"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        plate:SetFill(Theme.grad.lift2)
        plate:SetRing(C.ctlEdge)
        GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function()
        if InCombatLockdown() and manager():IsProtected() then return end
        if type(CompactRaidFrameManager_Toggle) == "function" then CompactRaidFrameManager_Toggle() end
    end)
    button:Hide()
    ns.Mover:Register(button, "RaidControl", { "TOPLEFT", "TOPLEFT", 12, -140 }, L("Gruppen-Steuerung"))
end

local function hookManager()
    local m = manager()
    if not Skin.IsWidget(m) or M.hooked then return end
    M.hooked = true
    skinManager()
    for _, fn in ipairs({ "CompactRaidFrameManager_Expand", "CompactRaidFrameManager_Collapse",
        "CompactRaidFrameManager_UpdateShown" }) do
        if type(_G[fn]) == "function" then hooksecurefunc(fn, sync) end
    end
    m:HookScript("OnShow", sync)
    m:HookScript("OnHide", sync)
    sync()
end

function M:OnEnable()
    if button or not cfg().enabled then return end
    build()
    hookManager()
    ns.Events:Register("ADDON_LOADED", self, function(_, _, addon)
        if addon == "Blizzard_CompactRaidFrames" then hookManager() end
    end)
    ns.Events:Register("GROUP_ROSTER_UPDATE", self, sync)
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, sync)
end

function M:OnDisable()
    ns.Debug.Print("RaidControl: Ausschalten wirkt nach /reload.")
end
