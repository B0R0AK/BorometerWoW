local _, ns = ...
local L = ns.L

-- Entry points: /boro, addon compartment, move mode, Edit Mode. Edit Mode is followed through
-- EventRegistry only; nothing is registered into Edit Mode itself (taint).
local Hub = {}
ns.Hub = Hub
local Theme = ns.Theme
local C = Theme.color

-- Blizzard decorations that can be hidden.
ns.Config:Register("hide", { endCaps = false, bagBar = false })

local function capFrames()
    local caps = MainActionBar and MainActionBar.EndCaps
    if type(caps) ~= "table" then return {} end
    local out = {}
    for _, key in ipairs({ "LeftEndCap", "RightEndCap" }) do
        local cap = caps[key]
        if type(cap) == "table" and cap.Hide then out[#out + 1] = cap end
    end
    return out
end

-- End caps hang on the protected main bar: hidden and shown only out of combat.
local capHooked = setmetatable({}, { __mode = "k" })
local function applyCaps(hidden)
    for _, cap in ipairs(capFrames()) do
        if not capHooked[cap] then
            capHooked[cap] = true
            cap:HookScript("OnShow", function(self)
                if ns.Config:Get("hide").endCaps then ns.Combat:Defer(self.Hide, self) end
            end)
        end
        if type(cap.Texture) == "table" then cap.Texture:SetAlpha(hidden and 0 or 1) end
        if hidden then
            cap:Hide()
        elseif type(cap.UpdateVisibility) == "function" then
            cap:UpdateVisibility()  -- Blizzard decides again
        else
            cap:Show()
        end
    end
end

-- The bag bar is hidden as a whole; OnShow hides it again while the switch is on.
local bagHook = false
local function applyBagBar(hidden)
    local bar = BagsBar
    if not bar then return end
    if not bagHook then
        bagHook = true
        bar:HookScript("OnShow", function(self)
            if ns.Config:Get("hide").bagBar then ns.Combat:Defer(ns.HideBase, self) end
        end)
    end
    if hidden then ns.HideBase(bar) else bar:Show() end
end

function Hub:ApplyHidden()
    ns.Combat:Defer(function()
        local hide = ns.Config:Get("hide")
        applyCaps(hide.endCaps)
        applyBagBar(hide.bagBar)
    end)
end

-- Opens the move mode (never toggles).
function Hub:ToggleMovers()
    Hub.returnToSettings = BorometerSettings ~= nil and BorometerSettings:IsShown()
    if BorometerSettings then BorometerSettings:Hide() end
    if ns.Mover:IsUnlocked() then ns.Mover:SetUnlocked(false) end
    ns.Mover:SetUnlocked(true)
end

-- Opens the settings window.
function Hub:Toggle()
    ns.Settings:Toggle()
end

function Hub:Show()
    ns.Settings:Open()
end

-- Switch "places per Edit Mode layout".
local layoutChecks = {}
local function layoutCheck(parent)
    local c
    c = ns.UI.Check(parent, 150, "Plätze je Layout",
        function() return ns.MoverLayouts.Mode() == "layout" end,
        function(v) ns.MoverLayouts:SetMode(v and "layout" or "profile") end,
        function() for _, other in ipairs(layoutChecks) do other:Refresh() end end)
    c:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L("Plätze je Layout"))
        Theme:TipLine(GameTooltip, L("BoroUI merkt die Plätze für jedes Layout von Blizzards Edit Mode einzeln und wechselt sie mit dem Layout."), true)
        Theme:TipLine(GameTooltip, L("Beim Umschalten geht nichts verloren."), true)
        GameTooltip:Show()
    end)
    c:HookScript("OnLeave", function() GameTooltip:Hide() end)
    layoutChecks[#layoutChecks + 1] = c
    c:Refresh()
    return c
end
Hub.LayoutCheck = layoutCheck

-- Bar of the move mode: says what to do and is the way out.
local moveBar
local inEditMode = false
local function buildMoveBar()
    local UI = ns.UI
    moveBar = CreateFrame("Frame", "BorometerMoveBar", UIParent)
    moveBar:SetFrameStrata("DIALOG")
    moveBar:SetFrameLevel(300)  -- above the handles of the move mode
    moveBar:SetPoint("TOP", 0, -12)
    moveBar:EnableMouse(true)
    Theme:Plate(moveBar, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local word = Theme:Display(moveBar, "wordmark", C.dim)
    word:SetPoint("LEFT", 14, 0)
    word:SetText("BoroUI")
    local hint = Theme:Text(moveBar, nil, C.text, "label")
    hint:SetPoint("LEFT", word, "RIGHT", 12, 0)
    hint:SetText(L("Ziehen verschiebt, Klick öffnet die Einstellungen"))
    local done = UI.Button(moveBar, "Fertig", 80, function()
        ns.Mover:SetUnlocked(false)
        if Hub.returnToSettings then
            Hub.returnToSettings = false
            ns.Settings:Open()
        end
    end)
    done:SetHot(true)
    done:SetPoint("RIGHT", -12, 0)
    -- Reset asks with a second click.
    local reset
    reset = UI.Button(moveBar, "Zurücksetzen", 110, function()
        if reset.confirm.Click() then return end
        reset.confirm.Arm(L("Wirklich zurücksetzen?"), function() ns.Mover:ResetAll() end)
    end)
    reset.confirm = ns.DesignKit.Confirm(reset, "Zurücksetzen")
    reset:SetPoint("RIGHT", done, "LEFT", -6, 0)
    local back = UI.Button(moveBar, "‹ Menü", 80, function()
        Hub.returnToSettings = false
        ns.Mover:SetUnlocked(false)
        Hub:Show()
    end)
    back:SetPoint("RIGHT", reset, "LEFT", -6, 0)
    -- Snapping.
    local snap = UI.Check(moveBar, 120, "Einrasten",
        function() return ns.Config:Get("moverOptions").snap end,
        function(v) ns.Config:Get("moverOptions").snap = v end,
        function() moveBar.snap:Refresh() end)
    snap:SetPoint("RIGHT", back, "LEFT", -10, 0)
    -- Blizzard's Edit Mode from here.
    local edit = ns.UI.EditModeButton(moveBar, 100, function() ns.Mover:SetUnlocked(false) end)
    edit:SetPoint("RIGHT", snap, "LEFT", -8, 0)
    moveBar.snap = snap
    snap:Refresh()
    local perLayout = layoutCheck(moveBar)
    perLayout:SetPoint("RIGHT", edit, "LEFT", -8, 0)
    moveBar.perLayout = perLayout

    -- Designer line: X, Y and size of the selected element, grid.
    local design = CreateFrame("Frame", nil, moveBar)
    design:SetPoint("TOP", moveBar, "BOTTOM", 0, -6)
    design:SetSize(620, 36)
    Theme:Plate(design, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong })
    local which = Theme:Text(design, nil, C.dim, "label")
    which:SetPoint("LEFT", 12, 0)
    which:SetWidth(150)
    which:SetJustifyH("LEFT")
    which:SetWordWrap(false)
    local xl = Theme:Text(design, nil, C.dim, "label")
    xl:SetPoint("LEFT", which, "RIGHT", 6, 0)
    xl:SetText("X")
    local xi = UI.Input(design, 64)
    xi:SetPoint("LEFT", xl, "RIGHT", 6, 0)
    local yl = Theme:Text(design, nil, C.dim, "label")
    yl:SetPoint("LEFT", xi, "RIGHT", 10, 0)
    yl:SetText("Y")
    local yi = UI.Input(design, 64)
    yi:SetPoint("LEFT", yl, "RIGHT", 6, 0)
    local size = Theme:Text(design, nil, C.dimmer, "hint")
    size:SetPoint("LEFT", yi, "RIGHT", 10, 0)
    local function commit()
        local x, y = tonumber(xi:GetText()), tonumber(yi:GetText())
        if x and y then ns.Mover.MoveSelectedTo(x, y) end
        xi:ClearFocus()
        yi:ClearFocus()
    end
    xi:SetScript("OnEnterPressed", commit)
    yi:SetScript("OnEnterPressed", commit)
    local gridCheck = UI.Check(design, 90, "Raster",
        function() return ns.Config:Get("moverOptions").grid end,
        function(v) ns.Config:Get("moverOptions").grid = v end,
        function() moveBar.grid:Refresh() ns.Mover.UpdateGrid() end)
    gridCheck:SetPoint("RIGHT", design, "RIGHT", -136, 0)
    local step = UI.Stepper(design, function() return ns.Config:Get("moverOptions").gridSize or 16 end,
        function(v) ns.Config:Get("moverOptions").gridSize = v end, 4, 64, 4,
        function(v) return ("%d\194\160px"):format(v) end, function() ns.Mover.UpdateGrid() end)
    step:SetPoint("RIGHT", design, "RIGHT", -10, 0)
    moveBar.grid, moveBar.step = gridCheck, step
    gridCheck:Refresh()
    step:Refresh()
    ns.Mover.onChange = function()
        local label, x, y, w, h = ns.Mover.Selected()
        if not label then
            which:SetText(L("Element anklicken"))
            if not xi:HasFocus() then xi:SetText("") end
            if not yi:HasFocus() then yi:SetText("") end
            size:SetText("")
            return
        end
        which:SetText(label)
        if not xi:HasFocus() then xi:SetText(tostring(x)) end
        if not yi:HasFocus() then yi:SetText(tostring(y)) end
        size:SetText(("%d × %d"):format(w, h))
    end
    ns.Mover.onChange()
    moveBar:SetSize(14 + 80 + 12 + 260 + 150 + 8 + 100 + 8 + 120 + 10 + 80 + 6 + 110 + 6 + 80 + 12, 44)
    -- Hidden before the OnHide script exists, or the first build switched the move mode off.
    moveBar:Hide()
    moveBar:SetScript("OnHide", function()
        if ns.Mover:IsUnlocked() and not inEditMode then ns.Mover:SetUnlocked(false) end
    end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerMoveBar") end
end

-- "Im Spiel anklicken …": the handles show, a click on one opens the element's settings.
local pickBar
local reopen  -- the settings window was open before
local function buildPickBar()
    pickBar = CreateFrame("Frame", "BorometerPickBar", UIParent)
    pickBar:SetFrameStrata("FULLSCREEN")  -- above the handles
    pickBar:SetPoint("TOP", 0, -12)
    pickBar:EnableMouse(true)
    Theme:Plate(pickBar, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local text = Theme:Text(pickBar, nil, C.text, "label")
    text:SetPoint("LEFT", 14, 0)
    text:SetText(L("Klick auf ein Element öffnet seine Einstellungen · Esc bricht ab"))
    pickBar.cancel = ns.UI.Button(pickBar, "Abbrechen", 90, function() Hub:EndPick() end)
    pickBar.cancel:SetPoint("RIGHT", -10, 0)
    pickBar:SetSize(14 + (text:GetStringWidth() or 400) + 16 + 90 + 10, 40)
end

function Hub:Pick()
    if InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return
    end
    reopen = ns.Settings:IsShown()
    if reopen then BorometerSettings:Hide() end
    if ns.Mover:IsUnlocked() then ns.Mover:SetUnlocked(false) end
    ns.Mover.picking = true
    ns.Mover:SetUnlocked(true)
end

-- id: the element clicked; nil: cancelled, the settings come back as they were.
function Hub:EndPick(id)
    ns.Mover:SetUnlocked(false)
    if inEditMode then ns.Mover:SetUnlocked(true) end  -- Edit Mode keeps its handles
    if id then
        local key = ns.QuickSettings.PageOf(id)
        ns.Settings:Open(key or "move", key and ns.Settings.AreaOf(key, id))
    elseif reopen then
        ns.Settings:Open()
    end
end

-- Tooltip of a handle: "Einheitenfenster › Ziel".
function Hub.PickTitle(entry)
    local p = ns.Settings.PageEntry(ns.QuickSettings.PageOf(entry.id) or "move")
    return L(p[2]) .. " › " .. L(entry.label)
end

hooksecurefunc(ns.Mover, "SetUnlocked", function(_, state)
    local picking = ns.Mover.picking
    if picking and not pickBar then buildPickBar() end
    if pickBar then pickBar:SetShown(picking and true or false) end
    if picking or inEditMode then return end
    if state then
        if not moveBar then buildMoveBar() end
        -- The page "Werkzeuge" sets the same values.
        moveBar.perLayout:Refresh()
        moveBar.snap:Refresh()
        moveBar.grid:Refresh()
        moveBar.step:Refresh()
        moveBar:Show()
    elseif moveBar then
        moveBar:Hide()
    end
end)

local function onEnterEditMode()
    if ns.Mover.picking then ns.Mover:SetUnlocked(false) end
    inEditMode = true
    if moveBar then moveBar:Hide() end
    -- Group switches count from here on.
    ns.MoverGroups.SetFilter(true)
    ns.EditDock:Show()
    ns.Mover:SetUnlocked(true)
end

local function onExitEditMode()
    inEditMode = false
    ns.EditDock:Hide()
    if ns.Mover:IsUnlocked() then ns.Mover:SetUnlocked(false) end
    ns.MoverGroups.SetFilter(false)
end

-- BoroUI's button in the game menu: our own frame, never from Blizzard's button pool (taint).
local function gameMenuButton()
    local menu = GameMenuFrame
    if not ns.Skin.IsWidget(menu) or Hub.gameMenuButton then return end
    local b = ns.UI.Button(menu, "BoroUI", 200, function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) end
        if HideUIPanel then HideUIPanel(menu) else menu:Hide() end
        ns.Settings:Open()
    end)
    Hub.gameMenuButton = b
    local ROOM = 14
    local function fit()
        -- Size like Blizzard's buttons, room below the last one.
        local first = type(menu.buttons) == "table" and menu.buttons[1]
        local w = first and first.GetWidth and first:GetWidth() or 200
        local h = first and first.GetHeight and first:GetHeight() or 28
        if w and w > 20 then b:SetWidth(w) end
        if h and h > 10 then b:SetHeight(h) end
        b:ClearAllPoints()
        b:SetPoint("BOTTOM", menu, "BOTTOM", 0, (menu.bottomPadding or 34) - 4)
        local height = menu:GetHeight() or 0
        if height > 0 then menu:SetHeight(height + (b:GetHeight() or 28) + ROOM) end
    end
    if type(menu.Layout) == "function" then hooksecurefunc(menu, "Layout", fit) end
    fit()
end

ns.Events:Register("PLAYER_LOGIN", Hub, function()
    Hub:ApplyHidden()
    gameMenuButton()
    if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
        EventRegistry:RegisterCallback("EditMode.Enter", onEnterEditMode, Hub)
        EventRegistry:RegisterCallback("EditMode.Exit", onExitEditMode, Hub)
    end
end)

-- The game menu can load after login.
ns.Events:Register("ADDON_LOADED", gameMenuButton, function(_, _, name)
    if name == "Blizzard_GameMenu" then gameMenuButton() end
    if Hub.gameMenuButton then ns.Events:Unregister("ADDON_LOADED", gameMenuButton) end
end)

-- Called by name from the addon compartment (TOC: AddonCompartmentFunc).
function Borometer_OnAddonCompartmentClick()
    Hub:Toggle()
end
