local ns = BoroUI_NS
local L = ns.L
local UI = ns.UI

-- Undo and redo of the settings window. Every control runs its change through UI.Edit: the settings
-- are copied before and compared after, and the values that differ are one step.
local U = {}
ns.MenuUndo = U

U.LIMIT = 20   -- steps kept
U.MERGE = 1    -- seconds: changes of one control that follow each other faster are one step

local undo, redo = {}, {}
local version = 0     -- counts up whenever the steps are cleared or walked
local editingAt       -- the time of the frame a change runs in

-- What the window remembers about itself is no setting.
local VIEW = { settingsopen = true, skinspanel = true }

local function sections()
    local out = { modules = true, movers = true }
    for name in pairs(ns.Config._defaults()) do out[name] = not VIEW[name] or nil end
    return out
end

function U.Snapshot()
    -- Frames and bars fill missing defaults once per table, when first read. Before the copy: undo
    -- must not take them away again.
    for key in pairs(ns.Config:Get("ownframes").frames) do ns.OwnFramesModule.FrameConfig(key) end
    for i in pairs(ns.Config:Get("actionbars").bars) do ns.ActionBarsModule.BarConfig(i) end
    local out = {}
    for name in pairs(sections()) do out[name] = ns.Copy(ns.Config:Get(name)) end
    return out
end

-- A list of plain values (a colour, a place, an order) counts as one value.
local function isList(t) return t[1] ~= nil and type(t[1]) ~= "table" end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- Adds { path = { section, key, ... }, old, new } for every value that differs.
local function compare(old, new, path, out)
    if type(old) == "table" and type(new) == "table" and not isList(old) and not isList(new) then
        local keys = {}
        for k in pairs(old) do keys[k] = true end
        for k in pairs(new) do keys[k] = true end
        for k in pairs(keys) do
            path[#path + 1] = k
            compare(old[k], new[k], path, out)
            path[#path] = nil
        end
    elseif not same(old, new) then
        out[#out + 1] = { path = ns.Copy(path), old = ns.Copy(old), new = ns.Copy(new) }
    end
end

function U.ChangesSince(before)
    local out = {}
    for name in pairs(sections()) do
        compare(before[name], ns.Config:Get(name), { name }, out)
    end
    for i = #out, 1, -1 do
        local p = out[i].path
        -- The switch "places per layout" keeps both sets of places itself: taking half of it back would lose one.
        if p[1] == "moverLayouts" then return {} end
        -- The entry of a held frame is made when it is first read: nothing the player changed.
        if p[1] == "holders" and #p == 2 and out[i].old == nil then table.remove(out, i) end
    end
    return out
end

-- Which control: its name and its place in the window. undoName and undoSec come from the sheet (FlatSheet.lua).
local function label(control)
    local full, name, sec
    local at = control
    while at do
        full = full or at.undoLabel  -- a whole name, its own or of the row it stands in
        name = name or at.undoName
        sec = sec or at.undoSec
        at = at:GetParent()
    end
    if type(full) == "function" then full = full() end
    if full then return full end
    local page = ns.Settings.Current()
    local out, seen = {}, {}
    for _, part in ipairs({ page and L(page[2]) or "", sec and sec.areaLabel or "", sec and sec.title or "",
        name or control.undoText or control.searchText or "" }) do
        if part ~= "" and not seen[part] then
            seen[part] = true
            out[#out + 1] = part
        end
    end
    return table.concat(out, " › ")
end

-- The settings window, or the card beside an element in the edit mode (QuickSettings.lua).
local function inWindow(control)
    local window, card = rawget(_G, "BorometerSettings"), rawget(_G, "BorometerQuickSettings")
    while control do
        if control == window or control == card then return true end
        control = control:GetParent()
    end
    return false
end

-- Runs fn, the change of a control. Only controls of the settings window and of the card make a step.
-- session: changes with the same session are one step however long they take (colour picker, typing).
function UI.Edit(control, fn, session)
    control = control.undoOf or control
    local now = GetTime()
    -- A change inside a change belongs to the outer one. The time instead of a flag: an error in fn
    -- cannot leave it set for longer than this frame.
    if editingAt == now or not inWindow(control) then return fn() end
    UI.EndPreview()  -- a change belongs to the real settings, not to those only shown
    local key, top = session or control, undo[#undo]
    -- top.before is there only while the top step can still grow.
    local grow = top and top.before and top.key == key and (session or now - top.time < U.MERGE)
    local before = grow and top.before or U.Snapshot()
    local started = version
    editingAt = now
    fn()
    editingAt = nil
    if version ~= started then return end
    local changes = U.ChangesSince(before)
    if grow then
        top.changes, top.time = changes, now
        if #changes == 0 then undo[#undo] = nil end
    elseif #changes > 0 then
        if top then top.before = nil end
        undo[#undo + 1] = { key = key, label = label(control), time = now, before = before, changes = changes }
        if #undo > U.LIMIT then table.remove(undo, 1) end
        redo = {}
    end
    U.Paint()
end

-- Bringing the parts up to date, per section. A section without an entry works after /reload or when
-- its part opens next. The same calls as on the settings pages.
local function call(t, name, ...)
    if t and t[name] then t[name](...) end
end
local function auras()
    call(ns.Skin, "ApplyAuras")
    call(ns.PlayerAurasModule, "Apply", ns.PlayerAurasModule)
end
local function character()
    call(ns.Skin, "ApplyCharacter")
    call(ns.CharacterSlots, "Refresh")
    if ns.InspectSkin and ns.InspectSkin.open then ns.InspectSkin.Paint() end
end
U.REDRAW = {
    uiscale = function() ns.UIScale[ns.Config:Get("uiscale").mode == "off" and "Release" or "Apply"](ns.UIScale) end,
    elementScale = function() ns.UIScale:ApplyElements() end,
    infobar = function() ns.InfoBar:Apply() end,
    restmode = function() ns.RestMode:Apply() end,
    chatskin = function()
        call(ns.Skin, "ApplyChat")
        call(ns.ChattynatorSkin, "Refresh")
        call(ns.ChatSpotlightSkin, "Refresh")
    end,
    holders = function() ns.Holder:Apply() end,
    hide = function() ns.Hub:ApplyHidden() end,
    playerauras = auras,
    auralook = auras,
    dispellook = function() ns.DispelLook.RefreshAll() end,
    cooldowns = function() ns.CooldownSkin.Apply() end,
    swing = function() ns.SwingSkin.Apply() end,
    actionbars = function()
        ns.ActionBarsModule:Layout()
        ns.ActionBarVisibility.Apply()
        ns.ActionBarSkin.Apply()
        call(ns.Skin, "ApplyActionText")
        ns.ActionStateSkin.Sync()
        ns.ActionStateSkin.SyncUsable()
        ns.ActionCooldownSkin.Sync()
    end,
    micromenu = function() call(ns.Skin, "ApplyMicroMenu") end,
    character = character,
    talents = function() call(ns.TalentsSkin and ns.TalentsSkin.watch, "Refresh") end,
    skinLook = function()
        ns.Skin.ApplyAllLooks()
        ns.Skin.ApplyQuestDark()
        ns.Skin.ApplyQuestFonts()
    end,
    npc = function()
        ns.Junk.Place()
        ns.GossipKeys.Refresh()
        ns.TrainAll.Paint()
    end,
    ownframes = function()
        local OF = ns.OwnFramesModule
        -- A raid tier that came or went: names, order and the tier in use first (all done by SetMax).
        local tier = OF.Raid.Tiers()[1]
        OF.Raid.SetMax(tier.id, tier.max)
        OF:ApplyChanged()
        call(OF.ClassPower, "Apply")
        ns.CastBarModule:Apply()
        OF.AuraChanged(U)
    end,
    dispelglow = function() call(ns.OwnFramesModule.DispelGlow, "Apply") end,
    questtracker = function()
        local QT, Mode = ns.QuestTrackerModule, ns.QuestTrackerMode
        if QT:IsActive() then
            Mode.UpdateAuto()
            Mode.Sync()
        end
        QT:Apply()
    end,
    tracker = function() call(ns.Skin, "ApplyTracker") end,
    tooltips = function() ns.TooltipSkin.Apply() end,
    tipinfo = function() ns.Tips.Apply() end,
    worldmap = function()
        local m = ns:GetModule("MapExtras")
        m:Apply()
        m.Window.Apply()
    end,
    moverOptions = function() ns.Mover.UpdateGrid() end,
    meter = function()
        ns.DamageMeterSkin.ApplyAll()
        ns.MeterLink:Apply()
        ns.MeterVisibility:Apply()
        ns.Mover:Reapply()
    end,
    detailsskin = function()
        local o = ns.Config:Get("detailsskin")
        if o.bgAlpha then ns.DetailsSkin.SetGround(o.bgAlpha, "plain") end
        if o.posterAlpha then ns.DetailsSkin.SetGround(o.posterAlpha, "poster") end
        ns.DetailsSlant.Apply()
    end,
    unitframes = function() ns.UnitFrames:Apply() end,
    minimap = function()
        ns.MinimapOptions.Apply()
        ns.MinimapZoneDock.Apply()
        ns.MinimapNorth.Apply()
        ns:GetModule("Minimap").SituationAlpha()
        ns.MinimapButton:Apply()
        if ns.MinimapTray:Ready() then
            ns.MinimapTray:ApplyModes()
            ns.MinimapTray:Scan()
        end
        if Minimap and Minimap.SetZoom then Minimap:SetZoom(ns.Config:Get("minimap").mapZoom or 0) end
    end,
    xpbar = function() ns.XPBar:Apply() end,
}
-- These wait for /reload, or their part reads them when it is used next.
U.QUIET = { general = true, look = true, skins = true, customSkins = true, windows = true, spellids = true,
    baganator = true, foreverwisp = true, raidcontrol = true, groupbuffs = true, groupdebuffs = true }

-- A module's switch, live as far as the overview switches it live (ModulesPage.SetFeature).
local function module(name)
    if ns.Config:IsModuleEnabled(name) then ns:EnableModule(name)
    elseif not ns.ModulesPage.FEATURES[name] then ns:DisableModule(name) end
end

-- Puts one value in place. The tables of the settings stay the same tables: modules may hold them.
local function write(path, value)
    local t = ns.Config:Get(path[1])
    for i = 2, #path - 1 do
        t = type(t) == "table" and t[path[i]]
    end
    if type(t) ~= "table" then return end
    local key = path[#path]
    if type(t[key]) == "table" and type(value) == "table" then
        wipe(t[key])
        for k, v in pairs(value) do t[key][k] = ns.Copy(v) end
    else
        t[key] = ns.Copy(value)
    end
end
local function read(path)
    local t = ns.Config:Get(path[1])
    for i = 2, #path do t = type(t) == "table" and t[path[i]] or nil end
    return t
end

-- Brings the game up to date with changed settings.
local function redraw(changes)
    local sections = {}
    for _, c in ipairs(changes) do
        if c.path[1] == "modules" then ns.Debug.Guard("Undo", module, c.path[2]) end
        if c.path[1] ~= "movers" then sections[c.path[1]] = true end
    end
    for section in pairs(sections) do
        if U.REDRAW[section] then ns.Debug.Guard("Undo", U.REDRAW[section]) end
    end
end

-- The same for settings that are only shown for a moment (ColorPalette.lua). Drawing a part may
-- store something, such as its place: afterwards the settings are again exactly the copy `want`.
function U.Settle(changes, want)
    redraw(changes)
    local places = false
    for _, c in ipairs(changes) do places = places or c.path[1] == "movers" end
    for _, c in ipairs(want and U.ChangesSince(want) or {}) do
        write(c.path, c.old)
        places = places or c.path[1] == "movers"
    end
    if places then ns.Mover:Reapply() end
end

local function put(changes, from, to)
    local places = {}
    for _, c in ipairs(changes) do
        local section = c.path[1]
        if section ~= "movers" then
            write(c.path, c[to])
        elseif same(read(c.path), c[from]) then  -- an element dragged since then stays where it is
            write(c.path, c[to])
            places[#places + 1] = c
        end
    end
    redraw(changes)
    -- A window that changes its size shifts its own place while it is drawn: the places once more.
    for _, c in ipairs(places) do write(c.path, c[to]) end
    if #places > 0 then ns.Mover:Reapply() end
end

local function walk(from, to, a, b)
    -- In combat many parts cannot be redrawn: the steps wait.
    if InCombatLockdown() or #from == 0 then return false end
    UI.EndPreview()
    local step = table.remove(from)
    step.before = nil
    to[#to + 1] = step
    version = version + 1
    put(step.changes, a, b)
    ns.Settings.Follow()
    U.Paint()
    return true
end
function U.Undo() return walk(undo, redo, "new", "old") end
function U.Redo() return walk(redo, undo, "old", "new") end
function U.Count() return #undo, #redo end

function U.Clear()
    undo, redo = {}, {}
    version = version + 1
    U.Paint()
end
-- Another profile, or another profile's values in this one: the steps no longer fit.
for _, name in ipairs({ "UseProfile", "CopyProfile", "MergeIntoCurrent", "ProfileWith", "ImportProfile", "Reset", "RestoreBackup" }) do
    hooksecurefunc(ns.Config, name, U.Clear)
end

-- The two buttons of the window's head and the keys. Returns undo and redo button.
local buttons
function U.Paint()
    if not buttons then return end
    for _, b in ipairs(buttons) do
        local steps = b.steps()
        local top = steps[#steps]
        b:SetEnabled(top ~= nil and not InCombatLockdown())
        b:EnableMouse(true)  -- pale, but its tooltip still says what it is; a click does nothing then
        if b.tip then b:Tip(top) end
    end
end

local function button(parent, text, steps, act)
    local b = UI.Button(parent, text, 96, act)
    b.steps = steps
    function b:Tip(top)
        self.tip = true
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L(text) .. (top and ": " .. top.label or ""))
        GameTooltip:Show()
    end
    b:HookScript("OnEnter", function(self) self:Tip(self.steps()[#self.steps()]) end)
    b:HookScript("OnLeave", function(self)
        self.tip = nil
        GameTooltip:Hide()
    end)
    return b
end

function U.Build(window, parent)
    buttons = { button(parent, "Rückgängig", function() return undo end, U.Undo),
        button(parent, "Wiederholen", function() return redo end, U.Redo) }
    U.buttons = buttons  -- tests
    -- Ctrl+Z, Ctrl+Y and Ctrl+F (search) while the window is open; every other key goes on to the game. Whether a key
    -- goes on cannot be changed in combat (combat lockdown): the keys are the game's before it starts.
    local function listen()
        window:SetPropagateKeyboardInput(true)
        window:EnableKeyboard(true)
    end
    window:SetScript("OnKeyDown", function(self, key)
        if InCombatLockdown() then return end
        local act = IsControlKeyDown() and not GetCurrentKeyBoardFocus() and (key == "Z" and U.Undo or key == "Y" and U.Redo or key == "F" and ns.Settings.FocusSearch)
        self:SetPropagateKeyboardInput(not (act and act()))
    end)
    if not InCombatLockdown() then listen() end
    ns.Events:Register("PLAYER_REGEN_DISABLED", U, function()
        window:SetPropagateKeyboardInput(true)
        -- Combat lockdown begins right after this event.
        for _, b in ipairs(buttons) do b:SetEnabled(false) end
    end)
    ns.Events:Register("PLAYER_REGEN_ENABLED", U, function()
        listen()
        U.Paint()
    end)
    U.Paint()
    return buttons[1], buttons[2]
end
