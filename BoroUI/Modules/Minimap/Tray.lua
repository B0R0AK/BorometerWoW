local _, ns = ...
local L = ns.L

-- Tray for addon minimap buttons: right-click on the minimap opens it (Escape or another
-- right-click closes it). Collected are LibDBIcon buttons (LibDBIcon-1.0, the library almost every
-- addon uses for its minimap button), found through the library itself, plus any other named
-- button on the minimap. Blizzard's own minimap buttons stay where they are.
-- Buttons belong to other addons: we reparent and place them, hide their round border art and
-- re-place them after their own SetPoint (LibDBIcon re-anchors on refresh or drag). Nothing else in
-- them is changed.
-- Right-click: Blizzard's OnMouseUp pings on any button, so the script is replaced by one that
-- opens the tray on the right button and passes every other click to Blizzard's handler (as
-- ElvUI and SexyMap do; Minimap is not protected). Tested 30.11.2026: a mere hook still pinged.
local Tray = {}
ns.MinimapTray = Tray
local Theme = ns.Theme
local C = Theme.color

local GAP, PAD, HEAD = 6, 12, 40
-- Columns and button size from the minimap settings (trayColumns, traySize).
local function COLS() return math.max(2, math.min(10, ns.Config:Get("minimap").trayColumns or 5)) end
local function SIZE() return math.max(20, math.min(44, ns.Config:Get("minimap").traySize or 30)) end
-- Named Blizzard children of Minimap/MinimapBackdrop (Forever 1.60.1) and Borometer's own.
local BLIZZARD = { HybridMinimap = true, MinimapBackdrop = true, ExpansionLandingPageMinimapButton = true,
    BorometerAddonTray = true,
    -- Buttons other addons measure and anchor to, so they stay on the map: Zygor places its
    -- notifications next to its map icon (NotificationCenter.lua: ZygorGuidesViewerMapIcon:GetLeft());
    -- in the closed tray the button had no position and Zygor's start failed ("attempt to compare
    -- number with nil", tested 01.12.2026).
    ZygorGuidesViewerMapIcon = true }
local frame, empty, anchorTo
local buttons, known = {}, {}
local placing = false

local function layout()
    placing = true
    local shown = {}
    for _, b in ipairs(buttons) do
        -- Addons can hide their button (LibDBIcon "hide"); only shown ones take a slot.
        if b:IsShown() then shown[#shown + 1] = b end
    end
    local cols, size = COLS(), SIZE()
    for i, b in ipairs(shown) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + col * (size + GAP), -HEAD - row * (size + GAP))
    end
    placing = false
    local rows = math.max(1, math.ceil(#shown / cols))
    frame:SetSize(PAD * 2 + cols * size + (cols - 1) * GAP, HEAD + rows * (size + GAP) - GAP + PAD)
    empty:SetShown(#shown == 0)
end

-- After the owner's own SetPoint (LibDBIcon refresh, drag), put the button back into the grid.
local function keep(b)
    if placing or not frame then return end
    ns.Combat:Defer(layout)
end

-- Square mark like an item slot: LibDBIcon's border ring and round background hidden, icon cropped.
local function style(b)
    for _, key in ipairs({ "border", "background" }) do
        local t = b[key]
        if type(t) == "table" and t.SetAlpha then t:SetAlpha(0) end
    end
    local icon = b.icon
    if type(icon) == "table" and icon.SetTexCoord then
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", 3, -3)
        icon:SetPoint("BOTTOMRIGHT", -3, 3)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    Theme:Plate(b, { radius = Theme.radius.control, fill = C.comb, ring = C.hairStrong })
end

-- Map pins are buttons on the minimap too, but no addon buttons: Questie's quest icons are named
-- buttons (QuestieFrame1..n) and went into the tray (tested 30.11.2026). Pins that HereBeDragons
-- places, and Questie's pool by name, stay on the map.
local function isPin(b)
    local hbd = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    if hbd and type(hbd.minimapPins) == "table" and hbd.minimapPins[b] then return true end
    local name = b.GetName and b:GetName()
    return type(name) == "string" and name:find("^QuestieFrame%d") ~= nil
end
Tray.IsPin = isPin

function Tray:Add(b)
    if not frame or type(b) ~= "table" or known[b] or not b.SetParent then return end
    if isPin(b) then return end
    if b.IsProtected and b:IsProtected() then return end
    known[b] = true
    buttons[#buttons + 1] = b
    table.sort(buttons, function(a, c) return (a:GetName() or "") < (c:GetName() or "") end)
    b:SetParent(frame)
    -- LibDBIcon sets MEDIUM strata on its buttons; under the tray (DIALOG) its plate covered them
    -- (tested 30.11.2026: tray looked empty, buttons gone from the map).
    -- Newer LibDBIcon also locks strata and level (SetFixedFrameStrata/Level), which makes the
    -- setters silently do nothing: unlock, set, lock again.
    local fixedStrata = b.IsFrameStrataFixed and b:IsFrameStrataFixed()
    local fixedLevel = b.IsFrameLevelFixed and b:IsFrameLevelFixed()
    if b.SetFixedFrameStrata then b:SetFixedFrameStrata(false) end
    if b.SetFixedFrameLevel then b:SetFixedFrameLevel(false) end
    b:SetFrameStrata(frame:GetFrameStrata())
    b:SetFrameLevel(frame:GetFrameLevel() + 5)
    if fixedStrata then b:SetFixedFrameStrata(true) end
    if fixedLevel then b:SetFixedFrameLevel(true) end
    b:SetSize(SIZE(), SIZE())
    style(b)
    hooksecurefunc(b, "SetPoint", keep)
    b:HookScript("OnShow", keep)
    b:HookScript("OnHide", keep)
    ns.Combat:Defer(layout)
end

-- LibDBIcon keeps its buttons in lib.objects (name -> button); other buttons are matched by name.
function Tray:Scan()
    if not frame then return end
    local lib = LibStub and LibStub("LibDBIcon-1.0", true)
    if lib and type(lib.objects) == "table" then
        for _, b in pairs(lib.objects) do self:Add(b) end
    end
    -- Buttons of addons with their own minimap code (not LibDBIcon): any named button directly on
    -- the minimap or its backdrop. In Forever 1.60.1 Blizzard puts no named button there (checked
    -- in its UI code: only HybridMinimap and MinimapBackdrop are named children); the day/night
    -- sun sits on MinimapContainer and is never touched. Tested 30.11.2026: a graphics addon's
    -- eye button stayed outside with the LibDBIcon-only rule.
    for _, parent in ipairs({ Minimap, MinimapBackdrop }) do
        if parent and parent.GetChildren then
            for i = 1, select("#", parent:GetChildren()) do
                local child = select(i, parent:GetChildren())
                local name = child and child.GetName and child:GetName()
                local button = child and child.IsObjectType and child:IsObjectType("Button")
                if type(name) == "string" and not BLIZZARD[name] and (button or name:find("^LibDBIcon10_")) then
                    self:Add(child)
                end
            end
        end
    end
end

-- After a change of columns or size in the settings.
function Tray:Relayout()
    if frame then ns.Combat:Defer(layout) end
end

function Tray:Toggle()
    if not frame then return end
    if frame:IsShown() then frame:Hide() return end
    self:Scan()
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", anchorTo, "TOPLEFT", -8, 0)
    frame:Show()
end

function Tray:Start(anchor)
    if frame then return end
    anchorTo = anchor or Minimap
    -- Named, so Escape closes it (UISpecialFrames needs a global name).
    frame = CreateFrame("Frame", "BorometerAddonTray", UIParent)
    frame:SetScale(ns.ElementScale and ns.ElementScale("tray") or 1)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    Theme:Plate(frame, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, lit = true })
    local title = Theme:Display(frame, "headline", C.text)
    title:SetPoint("TOPLEFT", PAD, -10)
    title:SetText(L("Addons"))
    empty = Theme:Text(frame, nil, C.dimmer, "hint")
    empty:SetPoint("TOPLEFT", PAD, -HEAD)
    empty:SetText(L("Keine Addon-Knöpfe gefunden."))
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerAddonTray") end
    -- Closes by itself once the pointer has left it (wish 01.12.2026: "sichtbar, solange die Maus
    -- drauf ist"): a light check while it is open, a short grace time after leaving; the minimap
    -- itself counts as "on it", so the way from the map into the tray does not close it.
    local away, check = 0, nil
    frame:HookScript("OnShow", function()
        away = 0
        if check then return end
        check = ns.Scheduler:Every(0.25, function()
            local over = frame:IsMouseOver() or (anchorTo and anchorTo.IsMouseOver and anchorTo:IsMouseOver())
            if over then away = 0 return end
            away = away + 0.25
            if away >= 1.5 then frame:Hide() end
        end, Tray)
    end)
    frame:HookScript("OnHide", function()
        if check then ns.Scheduler:Cancel(check) check = nil end
    end)

    local blizzard = Minimap:GetScript("OnMouseUp")
    Minimap:SetScript("OnMouseUp", function(self, button, ...)
        if button == "RightButton" then
            Tray:Toggle()
        elseif blizzard then
            blizzard(self, button, ...)
        end
    end)
    local lib = LibStub and LibStub("LibDBIcon-1.0", true)
    if lib and type(lib.RegisterCallback) == "function" then
        lib.RegisterCallback(Tray, "LibDBIcon_IconCreated", function(_, b) Tray:Add(b) end)
    end
    layout()
    self:Scan()
end

-- /bm tray: what the tray holds, for diagnosis in the game.
function Tray:Report()
    if not frame then
        ns.Debug.Print("Addon-Tasche: aus (Minimap-Modul oder Einstellung tray).")
        return
    end
    self:Scan()
    ns.Debug.Print(L("Addon-Tasche: %d Knöpfe, Tasche %s / Ebene %d"):format(#buttons,
        tostring(frame:GetFrameStrata()), frame:GetFrameLevel()))
    for _, b in ipairs(buttons) do
        local point, rel = b:GetPoint()
        ns.Debug.Print(L("  %s: %s, %s/%d, Alpha %.2f, Eltern %s, Anker %s an %s"):format(
            tostring(b:GetName()), b:IsShown() and "sichtbar" or "versteckt", tostring(b:GetFrameStrata()),
            b:GetFrameLevel() or -1, b:GetAlpha() or -1, b:GetParent() == frame and "Tasche" or "fremd",
            tostring(point), rel and (rel.GetName and rel:GetName() or "?") or "-"))
    end
end

