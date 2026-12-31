local _, ns = ...
local L = ns.L

-- Group control: a pill with the group's size and roles; a click opens BoroUI's card under it.
-- Pill and card are "protected" (the game blocks addon changes to them in combat): they are built,
-- placed and sized out of combat only, and a secure snippet opens and closes the card, also in combat.
local M = ns:NewModule("RaidControl")
ns.RaidControlModule = M
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("raidcontrol", { enabled = true })
local function cfg() return ns.Config:Get("raidcontrol") end

local H, PAD = 24, 10
local ROLES = { "TANK", "HEALER", "DAMAGER" }
local LETTER = { TANK = "T", HEALER = "H", DAMAGER = "D" }
local button, plate, blade, under, count, heads, card
local roles, tally, units = {}, {}, { raid = {}, party = {} }
local hovered = false

-- Blizzard's own manager stays closed: it and its edge tab invisible and out of the pointer's way.
local function quiet()
    local m = rawget(_G, "CompactRaidFrameManager")
    if not Skin.IsWidget(m) or not m.collapsed then return end
    -- Not protected in Forever; if a client's is, it is only touched out of combat.
    if InCombatLockdown() and type(m.IsProtected) == "function" and m:IsProtected() then
        ns.Combat:Defer(quiet)
        return
    end
    m:SetAlpha(0)
    m:EnableMouse(false)
    local tab = m.toggleButtonForward
    if Skin.IsWidget(tab) then
        tab:SetAlpha(0)
        if type(tab.EnableMouse) == "function" then tab:EnableMouse(false) end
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

-- Unit name of member i: raid1.. in a raid; player, party1.. in a party.
local function unit(raid, i)
    if not raid then
        if i == 1 then return "player" end
        i = i - 1
    end
    local list = raid and units.raid or units.party
    list[i] = list[i] or ((raid and "raid" or "party") .. i)
    return list[i]
end

-- Members per role. nil when the game hides a role ("secret value") or nobody has one.
local function roleCounts(raid, n)
    tally.TANK, tally.HEALER, tally.DAMAGER = 0, 0, 0
    local any = false
    for i = 1, n do
        local role = UnitGroupRolesAssigned(unit(raid, i))
        if not ns.IsPlain(role) then return nil end
        if tally[role] then
            tally[role] = tally[role] + 1
            any = true
        end
    end
    return any and tally or nil
end

local function paint()
    if not button then return end
    local open = card:IsShown()
    -- Window style "Plakat": a dark slanted blade over a thin line instead of the pill; gold says "open".
    local poster = Theme:Poster()
    plate:SetShown(not poster)
    blade:SetShown(poster)
    under:SetShown(poster)
    blade:SetAlpha(open and 0.9 or hovered and 0.8 or 0.65)
    local edge = open and C.gold or hovered and C.text or C.hairStrong
    under:SetVertexColor(edge[1], edge[2], edge[3], 1)
    plate:SetFill(open and Theme.grad.surfOn or hovered and Theme.grad.lift3 or Theme.grad.lift2)
    plate:SetRing((open or hovered) and C.gold or C.hairStrong)
    local ink = (open or hovered) and C.inkHi or C.text
    for _, t in ipairs(heads) do t:SetVertexColor(ink[1], ink[2], ink[3], 1) end
end

local function text()
    local raid, n, cap = counts()
    count:SetFormattedText("%d/%d", n, cap)
    local t = roleCounts(raid, n)
    local w = PAD + 18 + (count:GetStringWidth() or 24)
    for _, key in ipairs(ROLES) do
        local r = roles[key]
        r.letter:SetShown(t ~= nil)
        r.number:SetShown(t ~= nil)
        if t then
            r.number:SetText(t[key])
            w = w + 10 + (r.letter:GetStringWidth() or 7) + 3 + (r.number:GetStringWidth() or 7)
        end
    end
    w = math.floor(w + PAD + 0.5)
    if M.width ~= w then
        M.width = w
        -- The pill is protected: its width follows out of combat.
        ns.Combat:Defer(button.SetWidth, button, w)
    end
    ns.RaidCard.Refresh(raid, n, cap)
end

-- Pill, card and Blizzard's manager after anything that may have changed them.
local function sync()
    if not button then return end
    text()
    paint()
    quiet()
end
M.Sync = sync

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
    button = CreateFrame("Button", "BorometerRaidControl", UIParent, "SecureHandlerClickTemplate")
    button:SetSize(96, H)
    button:SetFrameStrata("MEDIUM")
    -- The largest corner radius on this height makes the pill.
    plate = Theme:Plate(button, { radius = Theme.radius.surface, grad = Theme.grad.lift2, ring = C.hairStrong,
        lit = true, keepRing = true })
    blade = Theme:SlantLine(button, H, C.pitch, "BACKGROUND")
    blade:SetPoint("LEFT", button, "LEFT", 0, 0)
    blade:SetPoint("RIGHT", button, "RIGHT", 0, 0)
    under = Theme:SlantLine(button, 2, C.hairStrong, "BORDER")
    under:SetPoint("TOPLEFT", button, "BOTTOMLEFT", -3, 0)
    under:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", -3, 0)
    button.blade, button.under = blade, under   -- tests
    heads = symbol(button)
    count = Theme:Display(button, "headline", C.gold)   -- numbers: gold (Glut rule)
    count:SetPoint("LEFT", button, "LEFT", PAD + 18, 0)
    local last = count
    for _, key in ipairs(ROLES) do
        local letter = Theme:Text(button, nil, C.dim, "hint")
        letter:SetPoint("LEFT", last, "RIGHT", 10, 0)
        letter:SetText(LETTER[key])
        local number = Theme:Display(button, "headline", C.gold)
        number:SetPoint("LEFT", letter, "RIGHT", 3, 0)
        roles[key] = { letter = letter, number = number }
        last = number
    end
    button.count, button.roles = count, roles   -- tests
    button:SetScript("OnEnter", function(self)
        hovered = true
        paint()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L("Gruppen-Steuerung"))
        Theme:TipLine(GameTooltip, L("Bereitschaftscheck, Rollenabfrage, Countdown, Weltmarkierungen"), true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        hovered = false
        paint()
        GameTooltip:Hide()
    end)
    card = ns.RaidCard.Build(button, paint)
    -- The click runs this snippet as secure code, so it may show and hide the card in combat.
    button:SetFrameRef("card", card)
    button:SetAttribute("_onclick", [[
        local card = self:GetFrameRef("card")
        if card:IsShown() then card:Hide() else card:Show() end
    ]])
    -- Shown in a group, also when the group forms in combat: the game's own state driver does it.
    button:Hide()
    RegisterStateDriver(button, "visibility", "[group] show; hide")
    ns.Mover:Register(button, "RaidControl", { "TOPLEFT", "TOPLEFT", 12, -140 }, L("Gruppen-Steuerung"))
    sync()
end

function M:OnEnable()
    if button or M.starting or not cfg().enabled then return end
    M.starting = true
    -- Protected frames are built out of combat only.
    ns.Combat:Defer(function()
        build()
        ns.Events:Register("ADDON_LOADED", M, function(_, _, addon)
            if addon == "Blizzard_CompactRaidFrames" then sync() end
        end)
        -- Roster and role events come in bursts: one sync in the next frame.
        local pending = false
        local function syncNow()
            pending = false
            sync()
        end
        local function later()
            if pending then return end
            pending = true
            ns.Scheduler:After(0, syncNow)
        end
        for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PARTY_LEADER_CHANGED" }) do
            ns.Events:Register(event, M, later)
        end
        ns.Events:Register("PLAYER_ENTERING_WORLD", M, sync)
        ns.Events:Register("PLAYER_REGEN_ENABLED", M, sync)
    end)
end

function M:OnDisable()
    ns.Debug.Print("RaidControl: Ausschalten wirkt nach /reload.")
end
