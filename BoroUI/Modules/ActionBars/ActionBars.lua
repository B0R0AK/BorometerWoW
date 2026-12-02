local _, ns = ...

-- Borometer's action bars (wish 30.11.2026: own bars, Blizzard's hidden). Approach chosen for the
-- least taint risk: Blizzard's own action buttons (ActionButton1-12, MultiBar*Button1-12) stay
-- children of Blizzard's bars. Their action page comes from the parent ("useparent-actionpage"),
-- and Blizzard's secure ActionBarController keeps paging (stances, vehicles, override bars),
-- keybindings, cooldowns, range and secret values. Borometer only anchors the buttons to its own
-- holder frames, out of combat: position (ns.Mover), columns, size (button scale), spacing,
-- opacity and a fade until the mouse is over the bar. Blizzard's bar art is hidden.
-- If Blizzard lays its bars out again (Edit Mode, settings) the layout is redone after it.
-- A bar switched off in Blizzard's Edit Mode stays off (its buttons hide with their parent).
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
        return { enabled = true, count = 10, columns = 10, size = 30, spacing = 4, alpha = 1, fade = false }
    end
    local vertical = i == 4 or i == 5
    return { enabled = true, count = 12, columns = vertical and 1 or 12, size = 38, spacing = 4, alpha = 1, fade = false }
end
local defaults = { takeover = true, bars = {}, hotkeySize = 12, countSize = 14, showHotkey = true, showMacroName = true }
for i = 1, #BARS do defaults.bars[i] = barDefaults(i) end
ns.Config:Register("actionbars", defaults)

local function cfg() return ns.Config:Get("actionbars") end
function M.BarConfig(i)
    local b = cfg().bars
    b[i] = b[i] or barDefaults(i)
    for k, v in pairs(barDefaults(i)) do if b[i][k] == nil then b[i][k] = v end end
    return b[i]
end

local holders = {}
local active = false

local function buttons(bar)
    local out = {}
    for n = 1, 12 do
        local b = _G[bar.prefix .. n]
        if ns.Skin.IsWidget(b) then out[#out + 1] = b end
    end
    return out
end

-- Fade until the mouse is over the bar: alpha on the buttons (alpha is not protected).
local function setAlpha(i, hover)
    local o = M.BarConfig(i)
    local a = o.alpha
    if o.fade and not hover then a = 0 end
    for _, b in ipairs(buttons(BARS[i])) do b:SetAlpha(a) end
end

local hooked = setmetatable({}, { __mode = "k" })
local function hookHover(i, b)
    if hooked[b] then return end
    hooked[b] = true
    b:HookScript("OnEnter", function() setAlpha(i, true) end)
    b:HookScript("OnLeave", function() setAlpha(i, false) end)
end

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
        hookHover(i, b)
    end
    setAlpha(i, false)
end

function M:Layout(i)
    if not active then return end
    ns.Combat:Defer(function()
        if i then layoutBar(i) else for n = 1, #BARS do layoutBar(n) end end
    end)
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

-- Blizzard's bars stay (they are the buttons' parents), but their Edit Mode boxes would stand
-- empty where the buttons used to be (wish 30.11.2026). The box is the bar's Selection frame:
-- invisible and without mouse while Borometer arranges that bar; Edit Mode shows it again on
-- enter, a hook hides it again.
local function hideSelection(i)
    local blizz = _G[BARS[i].frame]
    local sel = ns.Skin.IsWidget(blizz) and blizz.Selection
    if not ns.Skin.IsWidget(sel) then return end
    local function quiet(self)
        if not M.BarConfig(i).enabled then return end
        self:SetAlpha(0)
        if self.EnableMouse and not InCombatLockdown() then self:EnableMouse(false) end
    end
    for _, method in ipairs({ "Show", "ShowHighlighted", "ShowSelected" }) do
        if type(sel[method]) == "function" then hooksecurefunc(sel, method, quiet) end
    end
    quiet(sel)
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
        local blizz = _G[bar.frame]
        if ns.Skin.IsWidget(blizz) and type(blizz.UpdateGridLayout) == "function" then
            hooksecurefunc(blizz, "UpdateGridLayout", function() M:Layout(i) end)
        end
    end
    hideArt()
    for i = 1, #BARS do hideSelection(i) end
    -- The end caps of bar 1 (Forever: MainActionBar.EndCaps.LeftEndCap / RightEndCap, Edit Mode
    -- systems of their own): their art is hidden (hideArt); their boxes go too (wish 01.12.2026).
    local caps = ns.Skin.IsWidget(MainActionBar) and MainActionBar.EndCaps
    for _, key in ipairs({ "LeftEndCap", "RightEndCap" }) do
        local cap = caps and caps[key]
        local sel = ns.Skin.IsWidget(cap) and cap.Selection
        if ns.Skin.IsWidget(sel) then
            local function quiet(self)
                if not M.BarConfig(1).enabled then return end
                self:SetAlpha(0)
                if self.EnableMouse and not InCombatLockdown() then self:EnableMouse(false) end
            end
            for _, method in ipairs({ "Show", "ShowHighlighted", "ShowSelected" }) do
                if type(sel[method]) == "function" then hooksecurefunc(sel, method, quiet) end
            end
            quiet(sel)
        end
    end
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Exit", function() M:Layout() end, M)
    end
    ns.Events:Register("PLAYER_ENTERING_WORLD", self, function() M:Layout() end)
    -- New forms (learned, talent change) make Blizzard place its stance buttons again.
    ns.Events:Register("UPDATE_SHAPESHIFT_FORMS", self, function() M:Layout(9) end)
    self:Layout()
end

function M:IsActive() return active end

function M:OnDisable()
    ns.Debug.Print("ActionBars: Ausschalten wirkt nach /reload.")
end
