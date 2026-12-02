local _, ns = ...
local L = ns.L

-- Borometer's menu: one card with the entry points (skins, damage meter, ring, moving frames).
-- Opened by /bm, by Blizzard's addon compartment (the counter at the minimap, see the TOC field
-- AddonCompartmentFunc) and from the Borometer bar that appears in Blizzard's Edit Mode.
-- In Edit Mode, Borometer's own frames (XP bar, ring) become movable through ns.Mover. Blizzard
-- announces Edit Mode through EventRegistry ("EditMode.Enter"/"EditMode.Exit"), which other
-- Blizzard code listens to the same way; nothing is registered into Edit Mode itself (that taints).
local Hub = {}
ns.Hub = Hub
local Theme = ns.Theme
local C = Theme.color

local menu, bar

-- Blizzard decorations that can be hidden (menu, "Blizzard ausblenden").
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

-- End caps hidden as a whole, like the bag bar: Blizzard shows them in Edit Mode on purpose
-- (UpdateVisibility), which left an empty selection box (tested 30.11.2026). They hang on the
-- protected main bar, so hiding and showing happens only out of combat (ns.Combat:Defer).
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
            cap:UpdateVisibility()  -- Blizzard decides again (fits on screen, Edit Mode setting)
        else
            cap:Show()
        end
    end
end

-- The bag bar is hidden as a whole (no art left, no invisible buttons in the way). Blizzard and
-- Edit Mode show it again through Show/SetShown, so OnShow hides it while the switch is on.
local bagHook = false
local function applyBagBar(hidden)
    local bar = BagsBar
    if not bar then return end
    if not bagHook then
        bagHook = true
        bar:HookScript("OnShow", function(self)
            if ns.Config:Get("hide").bagBar then ns.Combat:Defer(self.Hide, self) end
        end)
    end
    if hidden then bar:Hide() else bar:Show() end
end

function Hub:ApplyHidden()
    ns.Combat:Defer(function()
        local hide = ns.Config:Get("hide")
        applyCaps(hide.endCaps)
        applyBagBar(hide.bagBar)
    end)
end

local ENTRIES = {
    { "Skins", "Fenster einzeln an- und ausschalten", function() ns.SkinsPanel:Toggle() end },
    { "Damage Meter", "Farben, eigene Zeile, Schrift, Kopf", function() ns.MeterOptions:Toggle() end },
    { "Minimap", "Form (Quadrat, 4:3, 16:9) und Knöpfe", function() ns.MinimapOptions:Toggle() end },
    { "Erfahrungsbalken", "Größe, Text, Farbe, Teilstriche", function() ns.XPBarOptions:Toggle() end },
    { "Einheitenfenster", "Klassenfarbe, Porträt, Name, Stufe", function() ns.UnitFrameOptions:Toggle() end },
    { "Rahmen verschieben", "Erfahrungsbalken, Minimap, Einheitenfenster", function() Hub:ToggleMovers() end },
}

-- Opens the move mode (never toggles: a stale "open" state made the first click close it, tested
-- 30.11.2026). Opened from the settings window, "Fertig" brings the settings back.
function Hub:ToggleMovers()
    Hub.returnToSettings = BorometerSettings ~= nil and BorometerSettings:IsShown()
    if BorometerSettings then BorometerSettings:Hide() end
    if ns.Mover:IsUnlocked() then ns.Mover:SetUnlocked(false) end
    ns.Mover:SetUnlocked(true)
end

local function build()
    local UI = ns.UI
    menu = UI.Dialog("Menü", nil, 300, 46 + 12 + #ENTRIES * 44 + 30 + 34 + 34 + 20 + 24, true)
    Hub.menu = menu
    local y = -46 - 12
    for _, e in ipairs(ENTRIES) do
        local b = UI.Button(menu, e[1], 268, function() UI.Go(menu, e[3]) end)
        b:SetPoint("TOPLEFT", 16, y)
        local hint = Theme:Text(menu, nil, C.dim, "hint")
        hint:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 2, -2)
        hint:SetText(L(e[2]))
        y = y - 44
    end
    local head = UI.FieldHead(menu, "Blizzard ausblenden")
    head:SetPoint("TOPLEFT", 16, y)
    y = y - 24
    local caps = UI.Check(menu, 268, "Greifen/Wyvern an der Aktionsleiste",
        function() return ns.Config:Get("hide").endCaps end,
        function(v) ns.Config:Get("hide").endCaps = v end,
        function()
            Hub:ApplyHidden()
            menu.caps:Refresh()
        end)
    caps:SetPoint("TOPLEFT", 16, y)
    menu.caps = caps
    caps:Refresh()
    y = y - 24
    local bags = UI.Check(menu, 268, "Taschenleiste (Öffnen mit Taste B)",
        function() return ns.Config:Get("hide").bagBar end,
        function(v) ns.Config:Get("hide").bagBar = v end,
        function()
            Hub:ApplyHidden()
            menu.bags:Refresh()
        end)
    bags:SetPoint("TOPLEFT", 16, y)
    menu.bags = bags
    bags:Refresh()
    local help = Theme:Text(menu, nil, C.dimmer, "hint")
    help:SetPoint("BOTTOMLEFT", 16, 12)
    help:SetText(L("Alle Befehle: /boro help"))
end

-- The menu became the settings window (Settings.lua, wish 30.11.2026); /bm, the compartment and
-- the minimap button open it. The old menu card (build) stays for the tests of the navigation.
function Hub:Toggle()
    ns.Settings:Toggle()
end

function Hub:Show()
    ns.Settings:Open()
end

function Hub:ShowMenu()
    if not menu then build() end
    menu:Show()
end

-- Switch "places per Edit Mode layout" for both bars (Core/MoverLayouts.lua); the sentence that
-- explains it is on the settings page (Grundlagen, Werkzeuge) and in the tooltip.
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
        GameTooltip:AddLine(L("BoroUI merkt die Plätze für jedes Layout von Blizzards Edit Mode einzeln und wechselt sie mit dem Layout."), 1, 1, 1, true)
        GameTooltip:AddLine(L("Beim Umschalten geht nichts verloren."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    c:HookScript("OnLeave", function() GameTooltip:Hide() end)
    layoutChecks[#layoutChecks + 1] = c
    c:Refresh()
    return c
end

-- The bar shown while Blizzard's Edit Mode is open: says that Borometer's frames move now and
-- opens the menus without leaving Edit Mode.
local function buildBar()
    local UI = ns.UI
    bar = CreateFrame("Frame", nil, UIParent)
    bar:SetFrameStrata("DIALOG")
    bar:SetPoint("TOP", 0, -12)
    Theme:Plate(bar, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local word = Theme:Display(bar, "wordmark", C.dim)
    word:SetPoint("LEFT", 14, 0)
    word:SetText("BOROUI")
    local x = 14 + 80
    for _, e in ipairs({ { "Skins", function() ns.SkinsPanel:Toggle() end },
        { "Damage Meter", function() ns.MeterOptions:Toggle() end },
        { "Positionen zurücksetzen", function() ns.Mover:ResetAll() end } }) do
        local width = e[1]:len() * 7 + 26
        local b = UI.Button(bar, e[1], width, e[2])
        b:SetPoint("LEFT", x, 0)
        x = x + width + 6
    end
    local perLayout = layoutCheck(bar)
    perLayout:SetPoint("LEFT", x + 4, 0)
    x = x + 4 + 150
    local hint = Theme:Text(bar, nil, C.dim, "hint")
    hint:SetPoint("LEFT", x + 6, 0)
    hint:SetText(L("Ziehen verschiebt, Klick öffnet die Einstellungen"))
    bar:SetSize(x + 6 + 250, 40)
    bar.perLayout = perLayout
    bar:SetScript("OnShow", function() perLayout:Refresh() end)
    bar:Hide()
end

-- Bar while Borometer's own frames are unlocked outside Edit Mode ("Rahmen verschieben"): says what
-- to do and is the way out (tested 30.11.2026: there was none but /bm unlock). Escape closes it too.
local moveBar
local inEditMode = false
local function buildMoveBar()
    local UI = ns.UI
    moveBar = CreateFrame("Frame", "BorometerMoveBar", UIParent)
    moveBar:SetFrameStrata("DIALOG")
    moveBar:SetPoint("TOP", 0, -12)
    moveBar:EnableMouse(true)
    Theme:Plate(moveBar, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local word = Theme:Display(moveBar, "wordmark", C.dim)
    word:SetPoint("LEFT", 14, 0)
    word:SetText("BOROUI")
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
    local reset = UI.Button(moveBar, "Zurücksetzen", 110, function() ns.Mover:ResetAll() end)
    reset:SetPoint("RIGHT", done, "LEFT", -6, 0)
    local back = UI.Button(moveBar, "‹ Menü", 80, function()
        Hub.returnToSettings = false
        ns.Mover:SetUnlocked(false)
        Hub:Show()
    end)
    back:SetPoint("RIGHT", reset, "LEFT", -6, 0)
    -- Snapping on/off (Shift while dropping skips it once).
    local snap = UI.Check(moveBar, 120, "Einrasten",
        function() return ns.Config:Get("moverOptions").snap end,
        function(v) ns.Config:Get("moverOptions").snap = v end,
        function() moveBar.snap:Refresh() end)
    snap:SetPoint("RIGHT", back, "LEFT", -10, 0)
    -- Blizzard's Edit Mode from here too (Borometer's frames take part in it).
    local edit = ns.UI.EditModeButton(moveBar, 100, function() ns.Mover:SetUnlocked(false) end)
    edit:SetPoint("RIGHT", snap, "LEFT", -8, 0)
    moveBar.snap = snap
    snap:Refresh()
    local perLayout = layoutCheck(moveBar)
    perLayout:SetPoint("RIGHT", edit, "LEFT", -8, 0)
    moveBar.perLayout = perLayout

    -- Designer line under the bar (wish 01.12.2026: "Designersystem, womit man pixelgenau Dinge
    -- verschieben kann"): the selected element with its centre as X and Y from the screen centre
    -- (type a number, Enter), its size, and the grid with its spacing.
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
    moveBar.grid = gridCheck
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
    -- Hidden before the OnHide script exists: the first build (inside SetUnlocked(true)) hid the
    -- new bar, its OnHide switched the move mode off again, and it took a second click
    -- (tested 30.11.2026).
    moveBar:Hide()
    moveBar:SetScript("OnHide", function()
        if ns.Mover:IsUnlocked() and not inEditMode then ns.Mover:SetUnlocked(false) end
    end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerMoveBar") end
end

hooksecurefunc(ns.Mover, "SetUnlocked", function(_, state)
    if inEditMode then return end
    if state then
        if not moveBar then buildMoveBar() end
        moveBar.perLayout:Refresh()
        moveBar:Show()
    elseif moveBar then
        moveBar:Hide()
    end
end)

local function onEnterEditMode()
    inEditMode = true
    if moveBar then moveBar:Hide() end
    if not bar then buildBar() end
    bar:Show()
    ns.Mover:SetUnlocked(true)
end

local function onExitEditMode()
    inEditMode = false
    if bar then bar:Hide() end
    if ns.Mover:IsUnlocked() then ns.Mover:SetUnlocked(false) end
end

-- A BoroUI button in Blizzard's game menu (Escape; wish 01.12.2026). Blizzard's own menu buttons
-- come from a pool that InitButtons refills; adding one there from an addon would taint pooled
-- buttons that later become Logout or Exit. So the button is BoroUI's own: the menu (a vertical
-- layout frame) is made taller after each of its layouts, and the button sits in that room at the
-- bottom of the card (tested 01.12.2026: below the card it looked stuck on).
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
        -- Size like Blizzard's buttons (first one of the pool), room below the last one.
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

-- The game menu can load after login on some clients.
ns.Events:Register("ADDON_LOADED", gameMenuButton, function(_, _, name)
    if name == "Blizzard_GameMenu" then gameMenuButton() end
end)

-- Blizzard's addon compartment calls this global by name (TOC: AddonCompartmentFunc). It is one
-- of the documented exceptions to "no globals", like the slash commands.
function Borometer_OnAddonCompartmentClick()
    Hub:Toggle()
end
