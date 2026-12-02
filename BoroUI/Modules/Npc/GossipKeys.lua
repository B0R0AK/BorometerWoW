local _, ns = ...
local L = ns.L

-- Numbers before the gossip options and the digit keys 1..9 to choose them (wish 02.12.2026).
--   * The numbers are BoroUI's own font strings in a narrow gutter left of Blizzard's list (an
--     own frame over the list, clipped like it); Blizzard's rows and their text are not changed.
--     For the gutter the list moves 10 px to the right, once.
--   * What a number chooses is read from the list Blizzard shows (the ScrollBox's data: quests
--     to accept, quests in progress, then the options), so number and row can never disagree.
--     The choice goes through the same functions as a click on the row (C_GossipInfo.
--     SelectAvailableQuest / SelectActiveQuest / SelectOption with the option's ID and nothing
--     else): an option with a cost or a question still gets Blizzard's dialog.
--   * The keys are override bindings on own invisible buttons (SetOverrideBindingClick). Bindings
--     change only outside of combat (ns.Combat:Defer); they are taken back when the window closes
--     and, because that is not allowed in combat, already when combat starts (PLAYER_REGEN_DISABLED
--     comes before the lockdown). In combat there are no digits; a line in the chat says so.
local Theme = ns.Theme
local C = Theme.color
local N = ns.Npc

local G = {}
ns.GossipKeys = G
G.MAX = 9
G.SHIFT = 10

local function isWidget(o) return type(o) == "table" end
local OPTION, ACTIVE, AVAILABLE = 3, 4, 5  -- GOSSIP_BUTTON_TYPE_* (GossipFrameShared.lua)
local function kinds()
    return rawget(_G, "GOSSIP_BUTTON_TYPE_OPTION") or OPTION, rawget(_G, "GOSSIP_BUTTON_TYPE_ACTIVE_QUEST") or ACTIVE,
        rawget(_G, "GOSSIP_BUTTON_TYPE_AVAILABLE_QUEST") or AVAILABLE
end

local function box()
    local win = rawget(_G, "GossipFrame")
    local panel = isWidget(win) and win.GreetingPanel
    return isWidget(panel) and panel.ScrollBox or nil, panel
end

-- The choices in Blizzard's order: index -> { kind = "option" | "active" | "available", id, order }.
function G.List()
    local list = {}
    local sb = box()
    local provider = isWidget(sb) and type(sb.GetDataProvider) == "function" and sb:GetDataProvider()
    if not isWidget(provider) or type(provider.ForEach) ~= "function" then return list end
    local option, active, available = kinds()
    provider:ForEach(function(d)
        if type(d) ~= "table" or type(d.info) ~= "table" then return end
        local i = d.index
        if not (ns.IsPlain(i) and type(i) == "number") or i < 1 or i > G.MAX then return end
        if d.buttonType == available then
            list[i] = { kind = "available", id = d.info.questID }
        elseif d.buttonType == active then
            list[i] = { kind = "active", id = d.info.questID }
        elseif d.buttonType == option then
            list[i] = { kind = "option", id = d.info.gossipOptionID, order = d.info.orderIndex }
        end
    end)
    return list
end

function G.Select(i)
    if not G.open or not N.Cfg().gossipKeys then return false end
    local e = G.List()[i]
    local A = rawget(_G, "C_GossipInfo")
    if not e or type(A) ~= "table" then return false end
    if e.kind == "available" and e.id then A.SelectAvailableQuest(e.id)
    elseif e.kind == "active" and e.id then A.SelectActiveQuest(e.id)
    elseif e.kind == "option" and e.id then A.SelectOption(e.id)
    elseif e.kind == "option" then A.SelectOptionByIndex(e.order or 0)
    else return false end
    return true
end

-- Bindings -------------------------------------------------------------------------------------
local owner = CreateFrame("Frame", "BoroUIGossipKeys", UIParent)
local bound = 0
for i = 1, G.MAX do
    local b = CreateFrame("Button", "BoroUIGossipKey" .. i, owner)
    b:SetScript("OnClick", function() ns.Debug.Guard("Npc:GossipKeys", G.Select, i) end)
end

local function unbind()
    if bound == 0 then return end
    bound = 0
    ClearOverrideBindings(owner)
end

local function bind(count)
    if not G.open or count == bound then return end
    ClearOverrideBindings(owner)
    for i = 1, count do SetOverrideBindingClick(owner, true, tostring(i), "BoroUIGossipKey" .. i) end
    bound = count
end
function G.Bound() return bound end  -- tests

-- Numbers --------------------------------------------------------------------------------------
local gutter, labels, shifted, hooked = nil, {}, setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })

local function hideLabels()
    for _, fs in ipairs(labels) do fs:Hide() end
end

local function prepare(sb, panel)
    if not shifted[sb] and type(sb.GetPoint) == "function" then
        shifted[sb] = true
        local point, rel, relPoint, x, y = sb:GetPoint(1)
        if point == "TOPLEFT" and type(x) == "number" and type(y) == "number" then
            sb:ClearAllPoints()
            sb:SetPoint(point, rel, relPoint, x + G.SHIFT, y)
        end
    end
    if not gutter then
        gutter = CreateFrame("Frame", nil, panel)
        gutter:SetClipsChildren(true)
        for i = 1, G.MAX do
            local fs = Theme:Text(gutter, nil, C.dim, "hint")
            fs:SetText(i .. ".")
            fs:SetJustifyH("RIGHT")
            labels[i] = fs
        end
    end
    gutter:ClearAllPoints()
    gutter:SetPoint("TOPLEFT", sb, "TOPLEFT", -G.SHIFT - 4, 0)
    gutter:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", 0, 0)
    gutter:SetFrameLevel((sb:GetFrameLevel() or 1) + 5)
    -- Rows that come while scrolling: the ScrollBox's own callback registry.
    if not hooked[sb] and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        hooked[sb] = true
        ScrollUtil.AddInitializedFrameCallback(sb, function() G.watch.Later() end, G, false)
    end
end

local function label(row)
    if not isWidget(row) or type(row.GetElementData) ~= "function" then return end
    local d = row:GetElementData()
    local i = type(d) == "table" and d.index
    local fs = ns.IsPlain(i) and labels[i]
    if not fs or not G.current[i] then return end
    fs:ClearAllPoints()
    fs:SetPoint("TOPRIGHT", row, "TOPLEFT", 2, -1)
    fs:Show()
end
function G.Label(i) return labels[i] end  -- tests

local hinted = false
local function work()
    hideLabels()
    if not G.open or not N.Cfg().gossipKeys then return unbind() end
    local sb, panel = box()
    if not isWidget(sb) then return unbind() end
    G.current = G.List()
    local count = 0
    for i = 1, G.MAX do if G.current[i] then count = i end end
    bind(count)
    if count == 0 then return end
    prepare(sb, panel)
    if type(sb.ForEachFrame) == "function" and type(sb.GetView) == "function" and sb:GetView() then
        sb:ForEachFrame(label)
    end
end

function G.Refresh()
    -- No digits in combat: bindings may not change then, and numbers without keys would lie.
    if InCombatLockdown() then
        hideLabels()
        if G.open and N.Cfg().gossipKeys and not hinted then
            hinted = true
            N.Say(L("Im Kampf gibt es keine Zifferntasten im Gesprächsfenster."))
        end
        return
    end
    ns.Combat:Defer(work)
end

G.watch = ns.PanelSkin.Watcher("GossipKeys", function() G.Refresh() end, { "GOSSIP_SHOW", "QUEST_LOG_UPDATE", "PLAYER_REGEN_ENABLED" })

ns.Events:Register("GOSSIP_SHOW", G, function()
    G.open = true
    G.watch.Open()
end)
ns.Events:Register("GOSSIP_CLOSED", G, function()
    G.open, hinted = false, false
    G.watch.Close()
    hideLabels()
    ns.Combat:Defer(unbind)
end)
-- Before the lockdown: the digit keys go back to the action bars for the fight.
ns.Events:Register("PLAYER_REGEN_DISABLED", G, function()
    hideLabels()
    unbind()
end)
