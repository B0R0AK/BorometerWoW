local ns = BoroUI_NS
local L = ns.L

-- Edit bar, second part: the list of groups, the fold-out behind "…", the way into Blizzard's Edit Mode and
-- BoroUI's button beside Blizzard's Edit Mode window.
local B = ns.EditBar
local Theme = ns.Theme
local C = Theme.color
local Mover, Session = ns.Mover, ns.MoverSession

local PAD, WIDTH, ROW = 14, 330, 30
local more, side

-- A button that opens Blizzard's Edit Mode. Opening it from addon code would "taint" it (the
-- game marks what addon code touches and later blocks protected actions), so the click runs
-- Blizzard's own /editmode (UI.EditModeButton). PreClick runs first and only notes what to
-- do with the changed places: "save" or "discard" (Hub.lua reads it when Edit Mode opens).
function B.BlizzardButton(parent, width, text, pending)
    local b = ns.UI.EditModeButton(parent, width)
    b.label:SetText(L(text))
    b:HookScript("PreClick", function() B.pending = pending end)
    b:HookScript("PostClick", function() B.pending = nil end)
    return b
end

-- The list below the pill "Gruppen": a switch per group of handles, then all and none.
function B.BuildGroupList()
    local UI, G, bar = ns.UI, ns.MoverGroups, B.Frame()
    local list = CreateFrame("Frame", nil, bar)
    list:SetFrameLevel(bar:GetFrameLevel() + 10)
    list:SetPoint("TOPLEFT", bar.groups, "BOTTOMLEFT", 0, -12)
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    Theme:Plate(list, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true,
        window = true })
    list.rows = {}
    local y = -PAD
    for _, g in ipairs(G.LIST) do
        local row = UI.Check(list, 176, g.label, function() return G.IsShown(g.key) end,
            function(on) G.SetShown(g.key, on) end)
        row:SetPoint("TOPLEFT", PAD, y)
        list.rows[g.key] = row
        y = y - 24
    end
    list.all = UI.Button(list, "Alle", 85, function() G.SetAll(true) end)
    list.all:SetPoint("TOPLEFT", PAD, y - 6)
    list.none = UI.Button(list, "Keine", 85, function() G.SetAll(false) end)
    list.none:SetPoint("LEFT", list.all, "RIGHT", 6, 0)
    list:SetSize(176 + 2 * PAD, -y + 6 + 24 + PAD)
    -- A click beside the list or Escape closes it; every other key goes on to the game.
    local function outside()
        if not (list:IsMouseOver() or bar.groups:IsMouseOver()) then list:Hide() end
    end
    list:Hide()
    list:SetScript("OnShow", function() ns.Events:Register("GLOBAL_MOUSE_DOWN", list, outside) end)
    list:SetScript("OnHide", function() ns.Events:Unregister("GLOBAL_MOUSE_DOWN", list) end)
    list:EnableKeyboard(true)
    list:SetScript("OnKeyDown", function(self, key)
        local escape = key == "ESCAPE"
        if not InCombatLockdown() then self:SetPropagateKeyboardInput(not escape) end
        if escape then self:Hide() end
    end)
    return list
end

local function buildMore()
    local UI, bar = ns.UI, B.Frame()
    more = CreateFrame("Frame", nil, bar)
    more:SetFrameLevel(bar:GetFrameLevel() + 10)
    more:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", -12, -6)
    more:SetClampedToScreen(true)
    more:EnableMouse(true)
    Theme:Plate(more, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true,
        window = true })
    local y = -PAD
    local function row(control, x)
        control:SetPoint("TOPLEFT", more, "TOPLEFT", x or PAD, y)
        y = y - ROW
        return control
    end
    local function label(text, x)
        local fs = Theme:Text(more, nil, C.inkSoft, "label")
        fs:SetPoint("TOPLEFT", more, "TOPLEFT", x or PAD, y - 5)
        fs:SetText(L(text))
        return fs
    end
    local function options() return ns.Config:Get("moverOptions") end

    more.perLayout = row(ns.Hub.LayoutCheck(more))
    label("Rastergröße")
    more.step = row(UI.Stepper(more, function() return options().gridSize or 16 end,
        function(v) options().gridSize = v end, 4, 64, 4,
        function(v) return ("%d\194\160px"):format(v) end, function() Mover.UpdateGrid() end), 150)

    -- Typed place of the selected element: X and Y from the middle of the screen.
    local which = label("")
    which:SetWidth(120)
    which:SetJustifyH("LEFT")
    local xi, yi = UI.Input(more, 52), UI.Input(more, 52)
    local size = Theme:Text(more, nil, C.dimmer, "hint")
    xi:SetPoint("TOPLEFT", more, "TOPLEFT", 150, y)
    yi:SetPoint("LEFT", xi, "RIGHT", 6, 0)
    size:SetPoint("LEFT", yi, "RIGHT", 8, 0)
    y = y - ROW
    local function commit()
        local x, yy = tonumber(xi:GetText()), tonumber(yi:GetText())
        if x and yy then Mover.MoveSelectedTo(x, yy) end
        xi:ClearFocus()
        yi:ClearFocus()
    end
    xi:SetScript("OnEnterPressed", commit)
    yi:SetScript("OnEnterPressed", commit)
    more.x, more.y = xi, yi
    Mover.onChange = function()
        local name, x, yy, w, h = Mover.Selected()
        which:SetText(name or L("Element anklicken"))
        if not xi:HasFocus() then xi:SetText(name and tostring(x) or "") end
        if not yi:HasFocus() then yi:SetText(name and tostring(yy) or "") end
        size:SetText(name and ("%d × %d"):format(w, h) or "")
    end
    Mover.onChange()

    local wide = WIDTH - 2 * PAD
    -- Reset asks with a second click.
    local reset
    reset = row(UI.Button(more, "Plätze zurücksetzen", wide, function()
        if reset.confirm.Click() then return end
        reset.confirm.Arm(L("Wirklich zurücksetzen?"), function() Mover:ResetAll() end)
    end))
    reset.confirm = ns.DesignKit.Confirm(reset, "Plätze zurücksetzen")
    more.reset = reset
    -- Every element to its default place, moved apart for this screen; "Verwerfen" takes it back.
    local arrange
    arrange = row(UI.Button(more, "Für diesen Bildschirm anordnen", wide, function()
        if arrange.confirm.Click() then return end
        arrange.confirm.Arm(L("Wirklich alle neu anordnen?"), function()
            ns.Config:Backup("vor: Für diesen Bildschirm anordnen")
            ns.Welcome.Arrange()
        end)
    end))
    arrange.confirm = ns.DesignKit.Confirm(arrange, "Für diesen Bildschirm anordnen")
    more.arrange = arrange
    local function settings(page)
        return function()
            Session.Leave(function()
                ns.Hub.returnToSettings = false
                ns.Settings:Open(page)
            end)
        end
    end
    more.open = row(UI.Button(more, "BoroUI-Einstellungen öffnen", wide, settings()))
    more.meter = row(UI.Button(more, "Damage-Meter-Einstellungen öffnen", wide, settings("meter")))
    -- Into Blizzard's Edit Mode: at once without changed places, else after the question.
    more.blizzard = UI.Button(more, "Blizzards Edit Mode öffnen", wide, function() B.Ask(true, true) end)
    more.blizzard:SetPoint("TOPLEFT", more, "TOPLEFT", PAD, y)
    more.blizzardNow = row(B.BlizzardButton(more, wide, "Blizzards Edit Mode öffnen", "save"))
    more:SetSize(WIDTH, -y + PAD - 6)
    more:Hide()
end

function B.ToggleMore()
    if not more then buildMore() end
    local list = B.Frame().groupList
    if list then list:Hide() end
    more:SetShown(not more:IsShown())
    B.Refresh()
end

-- n: changed places of the visit.
function B.RefreshMore(n)
    if not more then return end
    more.perLayout:Refresh()
    more.step:Refresh()
    -- The second of the two is a protected button: shown and hidden only out of combat.
    if not InCombatLockdown() then
        more.blizzard:SetShown(n > 0)
        more.blizzardNow:SetShown(n == 0)
    end
end
function B.More() return more end  -- tests

-- Beside Blizzard's Edit Mode window: "BoroUI bearbeiten". BoroUI's own frame; Blizzard's window
-- is only an anchor target: nothing is written into it, no script, no hook. Closing Edit Mode
-- from addon code would taint it, so the button only waits: once the player closes Edit Mode,
-- BoroUI's edit mode opens.
local function buildSide()
    side = CreateFrame("Frame", nil, UIParent)
    side:SetFrameStrata("DIALOG")
    side:SetFrameLevel(300)
    side:EnableMouse(true)
    side:SetSize(510, 40)
    Theme:Plate(side, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    side.hint = Theme:Text(side, nil, C.dim, "hint")
    side.button = ns.UI.Button(side, "BoroUI bearbeiten", 150, function() B.ArmSide(not side.armed) end)
    side.button:SetPoint("LEFT", PAD, 0)
    side.hint:SetPoint("LEFT", side.button, "RIGHT", 10, 0)
    side.hint:SetPoint("RIGHT", side, "RIGHT", -PAD, 0)
    side.hint:SetJustifyH("LEFT")
    side:Hide()
end

function B.ArmSide(on)
    side.armed = on and true or false
    side.button.label:SetText(L(on and "Abbrechen" or "BoroUI bearbeiten"))
    side.hint:SetText(L(on and "Schließe jetzt den Edit Mode (Esc): BoroUIs Bearbeitung öffnet danach."
        or "BoroUIs Rahmen haben eine eigene Bearbeitung."))
end

-- Shown with EditMode.Enter.
function B.ShowSide()
    if not side then buildSide() end
    local m = rawget(_G, "EditModeManagerFrame")
    side:ClearAllPoints()
    if ns.Skin.IsWidget(m) and type(m.IsShown) == "function" and m:IsShown() then
        side:SetPoint("TOPLEFT", m, "BOTTOMLEFT", 0, -2)
    else
        side:SetPoint("TOP", UIParent, "TOP", 0, -12)
    end
    B.ArmSide(false)
    side:Show()
end

-- Edit Mode closed: no anchor to Blizzard's window stays. Asked for: BoroUI's edit mode opens,
-- one frame later, when Blizzard's closing has run to its end.
function B.HideSide()
    if not side then return end
    local armed = side.armed
    side:Hide()
    side:ClearAllPoints()
    side.armed = false
    if armed then
        C_Timer.After(0, function()
            if not Mover:IsUnlocked() then Mover:SetUnlocked(true) end
        end)
    end
end
function B.Side() return side end  -- tests
