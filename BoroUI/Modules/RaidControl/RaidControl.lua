local _, ns = ...
local L = ns.L

-- Raid control as one button (wish 30.11.2026: "am besten als ein raid control button";
-- redesigned 02.12.2026). Blizzard's group manager (CompactRaidFrameManager, read from Forever's
-- UI code) is a tab that slides out of the left screen edge. BoroUI replaces the tab with a small
-- tile that can be moved ("Verschieben"): a group symbol, "Gruppe" or "Raid" and the member count
-- in gold. A click opens the manager under it and closes it again; open, the tile shows as chosen.
-- The manager's look: Modules/RaidControl/Manager.lua.
--
-- How the click works (changed 02.12.2026). Before, the tile called Blizzard's
-- CompactRaidFrameManager_Toggle from addon code: that writes CompactRaidFrameManager.collapsed as
-- an addon value into Blizzard's frame, and it did nothing in combat if the manager was protected.
-- Now the tile is a secure button (type "click") that clicks Blizzard's own toggle button
-- (CompactRaidFrameManagerToggleButtonForward; its OnClick is CompactRaidFrameManager_Toggle). The
-- toggle then runs as Blizzard's code, also in combat, and BoroUI writes nothing. The tile's own
-- PostClick reads the result (collapsed, read only) and puts the manager under the tile.
-- Hookless: no hooksecurefunc on Blizzard's Expand, Collapse and UpdateShown, no HookScript on
-- the manager (both before). Blizzard places the manager only in Expand and Collapse, which run
-- from this click; group changes do not move it.
-- The tile is protected, so it is built, shown and placed out of combat only; in a group it shows
-- through a secure state driver ("[group]"), which also works when a group forms in combat.
local M = ns:NewModule("RaidControl")
ns.RaidControlModule = M
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("raidcontrol", { enabled = true })
local function cfg() return ns.Config:Get("raidcontrol") end

local H, PAD = 24, 8
local button, plate, label, count, heads
local hovered, open, bound = false, false, false

local function manager()
    local m = rawget(_G, "CompactRaidFrameManager")
    return Skin.IsWidget(m) and m or nil
end

-- Blizzard's frame is not protected in Forever (no secure template in its XML); if a client's is,
-- it is only placed out of combat.
local function free(m)
    return not (InCombatLockdown() and type(m.IsProtected) == "function" and m:IsProtected())
end

-- The manager under the tile (open) or out of sight and without mouse (closed). Widget calls on
-- Blizzard's frame only.
local function place()
    local m = manager()
    if not m or not button then return end
    if m.collapsed then
        m:SetAlpha(0)
        m:EnableMouse(false)
        -- Blizzard shows its edge tab again in Collapse: invisible and out of the pointer's way.
        local tab = m.toggleButtonForward
        if Skin.IsWidget(tab) then
            tab:SetAlpha(0)
            if type(tab.EnableMouse) == "function" then tab:EnableMouse(false) end
        end
    else
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -4)
        m:SetClampedToScreen(true)
        m:SetAlpha(1)
        m:EnableMouse(true)
        local back = m.toggleButtonBack
        if Skin.IsWidget(back) then
            back:SetAlpha(0)
            if type(back.EnableMouse) == "function" then back:EnableMouse(false) end
        end
    end
end

-- Members and the group's size: 5 in a party; in a raid the instance's size, 40 outside.
local function counts()
    local n = type(GetNumGroupMembers) == "function" and GetNumGroupMembers() or 0
    if type(n) ~= "number" or not ns.IsPlain(n) then n = 0 end
    local raid = type(IsInRaid) == "function" and IsInRaid() and true or false
    local cap = 5
    if raid then
        cap = 40
        local size = type(GetInstanceInfo) == "function" and select(5, GetInstanceInfo())
        if ns.IsPlain(size) and type(size) == "number" and size > 0 then cap = size end
    end
    return raid, math.max(n, 1), cap
end

local function paint()
    if not button then return end
    if open then
        plate:SetFill(Theme.grad.surfOn)
        plate:SetRing(C.gold)
    else
        plate:SetFill(hovered and Theme.grad.lift3 or Theme.grad.lift2)
        plate:SetRing(hovered and C.ctlEdgeHi or C.ctlEdge)
    end
    local ink = (open or hovered) and C.inkHi or C.text
    label:SetTextColor(ink[1], ink[2], ink[3])
    for _, t in ipairs(heads) do t:SetVertexColor(ink[1], ink[2], ink[3], 1) end
end

local function text()
    if not button then return end
    local raid, n, cap = counts()
    label:SetText(raid and L("Raid") or L("Gruppe"))
    count:SetFormattedText("%d/%d", n, cap)
    local w = PAD + 16 + (label:GetStringWidth() or 40) + 6 + (count:GetStringWidth() or 20) + PAD
    w = math.floor(w + 0.5)
    if M.width ~= w then
        M.width = w
        -- The tile is protected: its size follows out of combat.
        ns.Combat:Defer(button.SetWidth, button, w)
    end
end

-- State of tile and manager after anything that may have changed it.
local function sync()
    local m = manager()
    if not button then return end
    text()
    if not m then return end
    open = m.collapsed == false
    paint()
    if free(m) then place() else ns.Combat:Defer(place) end
    if not button.driven then
        local shown = m:IsShown() and true or false
        if M.shown ~= shown then
            M.shown = shown
            ns.Combat:Defer(button.SetShown, button, shown)
        end
    end
    if ns.RaidManagerSkin then ns.RaidManagerSkin.Refresh() end
end
M.Sync = sync

-- The click goes to Blizzard's own toggle button. Attributes of the tile change out of combat only.
local function bind()
    local m = manager()
    local toggle = m and m.toggleButtonForward
    if bound or not button or not Skin.IsWidget(toggle) then return end
    bound = true
    button:SetAttribute("type", "click")
    button:SetAttribute("clickbutton", toggle)
end

-- A small group symbol: three heads, the middle one a step higher.
local function symbol(parent)
    local list = {}
    for i, y in ipairs({ -1, 2, -1 }) do
        local t = parent:CreateTexture(nil, "ARTWORK")
        t:SetTexture(Theme.bar)
        t:SetSize(3, i == 2 and 7 or 5)
        t:SetPoint("LEFT", parent, "LEFT", PAD + (i - 1) * 4, y)
        list[i] = t
    end
    return list
end

local function build()
    if button then return end
    button = CreateFrame("Button", "BorometerRaidControl", UIParent, "SecureActionButtonTemplate")
    button:SetSize(96, H)
    button:SetFrameStrata("MEDIUM")
    -- The secure handler acts on the press or the release, by the player's setting; both arrive.
    button:RegisterForClicks("AnyUp", "AnyDown")
    plate = Theme:Plate(button, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true,
        keepRing = true })
    heads = symbol(button)
    label = Theme:Text(button, nil, C.text, "labelBold")
    label:SetPoint("LEFT", button, "LEFT", PAD + 16, 0)
    count = Theme:Display(button, "headline", C.gold)   -- a number: gold (Glut rule)
    count:SetPoint("LEFT", label, "RIGHT", 6, 0)
    button:SetScript("OnEnter", function(self)
        hovered = true
        paint()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L("Gruppen-Steuerung"))
        GameTooltip:AddLine(L("Markierungen, Bereitschaftscheck, Rollen, Gruppenfenster"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        hovered = false
        paint()
        GameTooltip:Hide()
    end)
    -- After Blizzard's toggle ran (once per click, on the press or the release): follow it.
    button:SetScript("PostClick", sync)
    button:Hide()
    if type(RegisterStateDriver) == "function" then
        RegisterStateDriver(button, "visibility", "[group] show; hide")
        button.driven = true
    end
    ns.Mover:Register(button, "RaidControl", { "TOPLEFT", "TOPLEFT", 12, -140 }, L("Gruppen-Steuerung"))
    paint()
end

-- Once Blizzard's manager exists: the click, the look, the first state.
local function adopt()
    if not button or not manager() then return end
    bind()
    if ns.RaidManagerSkin then ns.RaidManagerSkin.Attach() end
    sync()
end

function M:OnEnable()
    if button or M.starting or not cfg().enabled then return end
    M.starting = true
    -- Building a protected button and setting its attributes is for out of combat (a reload in a fight).
    ns.Combat:Defer(function()
        build()
        adopt()
        ns.Events:Register("ADDON_LOADED", M, function(_, _, addon)
            if addon == "Blizzard_CompactRaidFrames" then ns.Combat:Defer(adopt) end
        end)
        -- Roster events come in bursts: one sync in the next frame.
        local syncPending = false
        local function syncNow()
            syncPending = false
            sync()
        end
        ns.Events:Register("GROUP_ROSTER_UPDATE", M, function()
            if syncPending then return end
            syncPending = true
            C_Timer.After(0, syncNow)
        end)
        ns.Events:Register("PLAYER_ENTERING_WORLD", M, sync)
        ns.Events:Register("PLAYER_REGEN_ENABLED", M, sync)
    end)
end

function M:OnDisable()
    ns.Debug.Print("RaidControl: Ausschalten wirkt nach /reload.")
end
