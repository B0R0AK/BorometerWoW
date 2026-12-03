local _, ns = ...

-- Borometer's action bars (wish 30.11.2026: own bars, Blizzard's hidden). Approach chosen for the
-- least taint risk: Blizzard's own action buttons (ActionButton1-12, MultiBar*Button1-12) stay
-- children of Blizzard's bars. Their action page comes from the parent ("useparent-actionpage"),
-- and Blizzard's secure ActionBarController keeps paging (stances, vehicles, override bars),
-- keybindings, cooldowns, range and secret values. Borometer only anchors the buttons to its own
-- holder frames, out of combat: position (ns.Mover), columns, size (button scale), spacing.
-- Opacity, fading and the plate behind a bar: Modules/ActionBars/Visibility.lua. The look of the
-- buttons: Skins/ActionButton.lua. Blizzard's bar art is hidden.
-- A bar switched off in Blizzard's Edit Mode stays off (its buttons hide with their parent).
-- Hookless since 02.12.2026 (the bars are Edit Mode systems, the buttons protected; see "Taint"
-- in docs/ARCHITEKTUR.md): no hooksecurefunc on a bar or a selection box, no HookScript on a
-- button, no field in their tables, none of Blizzard's Lua methods called. Blizzard's grid lays
-- out the button containers, not the buttons (ActionBarMixin:UpdateGridLayout works on
-- shownButtonContainers; a button is anchored once, CENTER in its container), so BoroUI's anchors
-- stay. What can change under them is the bar's scale: the layout is redone after the events
-- that bring one (login, Edit Mode layouts, leaving Edit Mode, UI scale, new stance forms).
local M = ns:NewModule("ActionBars")
ns.ActionBarsModule = M
local Theme = ns.Theme

local BARS = {
    { key = 1, frame = "MainActionBar", prefix = "ActionButton", label = "Leiste 1" },
    { key = 2, frame = "MultiBarBottomLeft", prefix = "MultiBarBottomLeftButton", label = "Leiste 2" },
    { key = 3, frame = "MultiBarBottomRight", prefix = "MultiBarBottomRightButton", label = "Leiste 3" },
    { key = 4, frame = "MultiBarRight", prefix = "MultiBarRightButton", label = "Leiste 4" },
    { key = 5, frame = "MultiBarLeft", prefix = "MultiBarLeftButton", label = "Leiste 5" },
    { key = 6, frame = "MultiBar5", prefix = "MultiBar5Button", label = "Leiste 6" },
    { key = 7, frame = "MultiBar6", prefix = "MultiBar6Button", label = "Leiste 7" },
    { key = 8, frame = "MultiBar7", prefix = "MultiBar7Button", label = "Leiste 8" },
    -- The stance bar (wish 01.12.2026): Blizzard's stance buttons, laid out like the others.
    -- Blizzard shows only as many as the class has forms and hides the bar without forms; the
    -- buttons stay its children, so that keeps working.
    { key = 9, frame = "StanceBar", prefix = "StanceButton", label = "Haltungsleiste", stance = true },
}
M.BARS = BARS

local DEFAULT_POS = {
    { "BOTTOM", "BOTTOM", 0, 40 }, { "BOTTOM", "BOTTOM", 0, 84 }, { "BOTTOM", "BOTTOM", 0, 128 },
    { "RIGHT", "RIGHT", -8, 0 }, { "RIGHT", "RIGHT", -52, 0 }, { "BOTTOM", "BOTTOM", 0, 172 },
    { "BOTTOM", "BOTTOM", 0, 216 }, { "BOTTOM", "BOTTOM", 0, 260 },
    -- Stance bar: on top of bar 3, left edge with the bars (left free in the picture, 01.12.2026).
    { "BOTTOMLEFT", "BOTTOM", -250, 172 },
}

local function barDefaults(i)
    if BARS[i] and BARS[i].stance then
        return { enabled = true, count = 10, columns = 10, size = 30, spacing = 4, alpha = 1, fade = false, plate = false }
    end
    local vertical = i == 4 or i == 5
    return { enabled = true, count = 12, columns = vertical and 1 or 12, size = 38, spacing = 4, alpha = 1, fade = false,
        plate = false }
end
-- Additive (02.12.2026): the look of the buttons and their texts. Fonts and outlines "all" = the
-- text's own face and the look's outline (as on the aura page). Per bar also alphaOOC (opacity out
-- of combat; nil = the same as in combat).
local defaults = { takeover = true, bars = {}, hotkeySize = 12, countSize = 14, showHotkey = true, showMacroName = true,
    frame = "metal", empty = "well", crop = true, hover = true, extraArt = true,
    shortKeys = true, hotkeyFont = "all", hotkeyEdge = "all", hotkeyPos = "TOPRIGHT",
    showCount = true, countFont = "all", countEdge = "all", countPos = "BOTTOMRIGHT",
    nameSize = 10, nameFont = "all", nameEdge = "all", namePos = "BOTTOM",
    showCooldown = true, cdSize = 16, cdFont = "all", cdEdge = "all", cdPos = "CENTER" }
for i = 1, #BARS do defaults.bars[i] = barDefaults(i) end
ns.Config:Register("actionbars", defaults)

local function cfg() return ns.Config:Get("actionbars") end
-- The defaults are mixed into a bar's table once per table (performance review 03.12.2026: the
-- visibility poll asks ten times a second for nine bars, each call built a table of defaults).
-- A profile change brings new tables, which are not in the weak set yet.
local mixed = setmetatable({}, { __mode = "k" })
function M.BarConfig(i)
    local b = cfg().bars
    local o = b[i]
    if o and mixed[o] then return o end
    local d = barDefaults(i)
    if not o then
        o = d
        b[i] = o
    else
        for k, v in pairs(d) do if o[k] == nil then o[k] = v end end
    end
    mixed[o] = true
    return o
end

local holders = {}
local active = false
M.holders = holders

local function buttons(bar)
    local out = {}
    for n = 1, 12 do
        local b = _G[bar.prefix .. n]
        if ns.Skin.IsWidget(b) then out[#out + 1] = b end
    end
    return out
end
M.Buttons = buttons

-- Buttons past the bar's count (wish 30.11.2026: 1 to 12 buttons per bar) are parked in a
-- hidden frame: Blizzard shows and hides action buttons itself (grid, empty slots), a hidden
-- parent keeps them out of sight whatever it does. Out of combat only, like all layout here;
-- raising the count gives them back to their own bar.
local parking
local parked = setmetatable({}, { __mode = "k" })  -- button -> its own parent
local function park(b)
    parking = parking or CreateFrame("Frame", nil, UIParent)
    parking:Hide()
    if not parked[b] then
        parked[b] = b:GetParent()
        b:SetParent(parking)
    end
end
local function unpark(b)
    local home = parked[b]
    if home then
        parked[b] = nil
        b:SetParent(home)
    end
end

-- Places one bar's buttons on its holder. Out of combat only (the buttons are protected).
local function layoutBar(i)
    local bar, holder = BARS[i], holders[i]
    if not holder then return end
    local o = M.BarConfig(i)
    local all = buttons(bar)
    local count = math.max(1, math.min(12, o.count or 12))
    local list = {}
    for n, b in ipairs(all) do
        if n <= count or not o.enabled then
            unpark(b)
            if n <= count then list[#list + 1] = b end
        else
            park(b)
        end
    end
    if not o.enabled or #list == 0 then
        -- Not arranged: the buttons are left where they are; Blizzard's own layout returns after
        -- /reload (calling Blizzard's layout from here would taint the protected bar).
        holder:Hide()
        ns.Mover:SetActive("ActionBar" .. i, false)  -- not arranged by BoroUI: no handle
        return
    end
    holder:Show()
    ns.Mover:SetActive("ActionBar" .. i, true)
    local cols = math.max(1, math.min(#list, o.columns))
    local rows = math.ceil(#list / cols)
    local size, gap = o.size, o.spacing
    holder:SetSize(cols * size + (cols - 1) * gap, rows * size + (rows - 1) * gap)
    -- Sizes are in UIParent units; the buttons sit in Blizzard's bar, which Edit Mode may scale.
    local ue = UIParent:GetEffectiveScale()
    for n, b in ipairs(list) do
        local w = b:GetWidth()
        local parent = b:GetParent()
        local pe = parent and parent:GetEffectiveScale() or ue
        if w and w > 0 and pe > 0 then b:SetScale(size * ue / (w * pe)) end
        -- Offsets are given in the button's own (effective) units.
        local k = ue / b:GetEffectiveScale()
        local col, row = (n - 1) % cols, math.floor((n - 1) / cols)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", holder, "TOPLEFT", col * (size + gap) * k, -row * (size + gap) * k)
    end
end

local function layout(i)
    if i then layoutBar(i) else for n = 1, #BARS do layoutBar(n) end end
    local V = ns.ActionBarVisibility
    if V then V.Apply(i) end
    -- The edge of a button is measured in screen pixels: the look follows the new scale.
    if ns.ActionBarSkin then ns.ActionBarSkin.Apply() end
    if ns.Theme.RefreshPixelLines then ns.Theme:RefreshPixelLines() end
end

function M:Layout(i)
    if not active then return end
    ns.Combat:Defer(layout, i)
end

-- One layout per frame however many of Blizzard's events arrive.
local pending = false
local function now()
    pending = false
    M:Layout()
end
local function later()
    if pending then return end
    pending = true
    C_Timer.After(0, now)
end

-- Blizzard's bar art: the main bar's border, end caps and page number go.
local function hideArt()
    local main = MainActionBar
    if not ns.Skin.IsWidget(main) then return end
    for _, key in ipairs({ "BorderArt", "ActionBarPageNumber", "Background" }) do
        local r = main[key]
        if ns.Skin.IsWidget(r) and r.SetAlpha then r:SetAlpha(0) end
    end
    if ns.Skin.IsWidget(main.EndCaps) and main.EndCaps.SetAlpha then main.EndCaps:SetAlpha(0) end
end

function M:OnEnable()
    if active or not cfg().takeover then return end
    if InCombatLockdown() then
        ns.Combat:Defer(function() M:OnEnable() end)
        return
    end
    active = true
    for i, bar in ipairs(BARS) do
        local h = CreateFrame("Frame", "BorometerActionBar" .. i, UIParent)
        h:SetSize(10, 10)
        holders[i] = h
        ns.Mover:Register(h, "ActionBar" .. i, DEFAULT_POS[i], bar.label)
    end
    hideArt()
    local V = ns.ActionBarVisibility
    if V then V.Start() end
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", function() M:Layout() end, M)
    end
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function() M:Layout() end)
    -- New forms (learned, talent change) make Blizzard place its stance buttons again.
    -- One layout per frame however often the event comes.
    local stancePending = false
    local function stanceNow()
        stancePending = false
        M:Layout(9)
    end
    ns.Events:Register("UPDATE_SHAPESHIFT_FORMS", self, function()
        if stancePending then return end
        stancePending = true
        C_Timer.After(0, stanceNow)
    end)
    -- A layout of Edit Mode (login, switched) or a new UI scale changes the scale of the bars
    -- under the buttons; Blizzard's own work on the same event runs first.
    for _, e in ipairs({ "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
        ns.Events:Register(e, self, later)
    end
    self:Layout()
end

function M:IsActive() return active end

function M:OnDisable()
    ns.Debug.Print("ActionBars: Ausschalten wirkt nach /reload.")
end
