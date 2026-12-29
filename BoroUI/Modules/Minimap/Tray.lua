local _, ns = ...
local L = ns.L

-- Tray for addon minimap buttons (right click on the map, optional hover). Foreign buttons are
-- reparented and placed, their round art hidden, nothing else changed; their old state is
-- remembered. Protected buttons are never taken; a locked one waits for the fight's end.
local Tray = {}
ns.MinimapTray = Tray
local Theme = ns.Theme
local C = Theme.color

-- Tray card: rim, head band, grid.
local GAP, RIM, SIDE = 4, 3, 8
-- Columns and button size from the settings.
local function COLS() return math.max(2, math.min(10, ns.Config:Get("minimap").trayColumns or 5)) end
local function SIZE() return math.max(20, math.min(44, ns.Config:Get("minimap").traySize or 30)) end
local function HEAD()
    local L = ns.MinimapLook
    return L.Slant() and L.ZoneRow() or L.HeadHeight()  -- the slanted map's head has a second row, the tray none
end
-- Top of the grid.
local function TOP() return RIM + HEAD() + 1 + 7 end
-- Named children of Blizzard's and BoroUI's own: never taken.
local BLIZZARD = { HybridMinimap = true, MinimapBackdrop = true, ExpansionLandingPageMinimapButton = true,
    BorometerAddonTray = true,
    -- Buttons other addons measure and anchor to stay on the map.
    ZygorGuidesViewerMapIcon = true }
local TL = ns.MinimapTrayList
local frame, empty, anchorTo, band, count
local buttons = {}                                      -- in the tray now
local seen = setmetatable({}, { __mode = "k" })        -- every button the tray has looked at
local adopted = setmetatable({}, { __mode = "k" })     -- in the tray
local hiddenByUs = setmetatable({}, { __mode = "k" })  -- hidden for "hide"
local plates = setmetatable({}, { __mode = "k" })      -- a collected button's slot plate
local placing = false
local shownScratch = {}

local function locked(b)
    return InCombatLockdown() and type(b.IsProtected) == "function" and b:IsProtected() and true or false
end

local function layout()
    placing = true
    local shown = wipe(shownScratch)
    for _, b in ipairs(buttons) do
        -- Only shown buttons take a slot.
        if b:IsShown() then shown[#shown + 1] = b end
    end
    -- The player's order, else alphabetical.
    TL.SortButtons(shown)
    local cols, size, top = COLS(), SIZE(), TOP()
    -- Never more columns than buttons.
    cols = math.max(2, math.min(cols, #shown))
    for i, b in ipairs(shown) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE + col * (size + GAP), -top - row * (size + GAP))
    end
    placing = false
    local rows = math.max(1, math.ceil(#shown / cols))
    local w = SIDE * 2 + cols * size + (cols - 1) * GAP
    if #shown == 0 then w = math.max(w, 200) end
    frame:SetSize(w, top + rows * (size + GAP) - GAP + SIDE)
    band:SetHeight(HEAD())
    count:SetText(#shown > 0 and ("%d"):format(#shown) or "")
    empty:SetShown(#shown == 0)
end

-- One layout, however many asked for it.
local queued = false
local function runLayout()
    queued = false
    if frame then layout() end
end
local function requestLayout()
    if queued or not frame then return end
    if InCombatLockdown() then
        queued = true
        ns.Combat:Defer(runLayout)
    else
        layout()
    end
end
Tray.RequestLayout = requestLayout
function Tray:Ready() return frame ~= nil end

-- After the owner's own SetPoint: back into the grid.
local function keep(b)
    if placing or not frame or not adopted[b] then return end
    requestLayout()
end

-- A hidden button stays hidden when its addon shows it.
local function stayHidden(b)
    if placing or not seen[b] or locked(b) then return end
    if TL.Mode(TL.keyOf[b]) == "hide" then
        hiddenByUs[b] = true
        placing = true
        b:Hide()
        placing = false
    end
end

-- Square mark: ring and round background hidden, icon cropped.
local function style(b)
    for _, key in ipairs({ "border", "background" }) do
        local t = rawget(b, key)
        if type(t) == "table" and t.SetAlpha then t:SetAlpha(0) end
    end
    local icon = rawget(b, "icon")
    if type(icon) == "table" and icon.SetTexCoord then
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", 3, -3)
        icon:SetPoint("BOTTOMRIGHT", -3, 3)
        ns.TexCoord(icon, 0.08, 0.92, 0.08, 0.92)
    end
    local p = plates[b]
    if p then p:SetShown(true) return end
    -- A slot like the map's button boxes.
    p = Theme:Plate(b, { radius = Theme.radius.control, grad = Theme.grad.lift2, alpha = 0.75, ring = C.ctlEdge })
    plates[b] = p
    b:HookScript("OnEnter", function(self)
        local q = adopted[self] and plates[self]
        if q then q:SetFill(Theme.grad.lift3) q:SetRing(C.ctlEdgeHi) end
    end)
    b:HookScript("OnLeave", function(self)
        local q = adopted[self] and plates[self]
        if q then q:SetFill(Theme.grad.lift2, 0.75) q:SetRing(C.ctlEdge) end
    end)
end

-- Map pins are no addon buttons: they stay on the map.
local scanHbd  -- HereBeDragons, looked up once per scan (Tray:Scan)
local function isPin(b)
    local hbd = scanHbd or (LibStub and LibStub("HereBeDragons-Pins-2.0", true))
    if hbd and type(hbd.minimapPins) == "table" and hbd.minimapPins[b] then return true end
    local name = b.GetName and b:GetName()
    return type(name) == "string" and name:find("^QuestieFrame%d") ~= nil
end
Tray.IsPin = isPin

local setLayer = TL.SetLayer

local function adopt(b)
    if adopted[b] then return end
    if TL.IsEntry(b) then b:Show() else TL.Remember(b) end
    adopted[b] = true
    buttons[#buttons + 1] = b
    b:SetParent(frame)
    -- Above the tray's plate.
    setLayer(b, frame:GetFrameStrata(), frame:GetFrameLevel() + 5)
    b:SetSize(SIZE(), SIZE())
    style(b)
end

-- Back to its addon as it was before the tray.
local function release(b)
    if not adopted[b] then return end
    adopted[b] = nil
    for i = #buttons, 1, -1 do if buttons[i] == b then table.remove(buttons, i) end end
    if plates[b] then plates[b]:SetShown(false) end
    if not TL.Restore(b) then
        b:Hide()  -- our compartment button has no place outside the tray
    end
end

-- Puts a button where its setting says: tray, map or hidden.
function Tray.Place(b)
    if not frame or not seen[b] then return end
    if locked(b) then
        ns.Combat:Defer(Tray.Place, b)
        return
    end
    local mode = TL.Mode(TL.keyOf[b])
    if mode == "tray" then adopt(b) else release(b) end
    if mode == "hide" then
        if b:IsShown() then hiddenByUs[b] = true end
        placing = true
        b:Hide()
        placing = false
    elseif hiddenByUs[b] then
        hiddenByUs[b] = nil
        b:Show()
    end
    requestLayout()
end

function Tray:Add(b)
    if not frame or type(b) ~= "table" or not b.SetParent then return end
    if not seen[b] then
        if isPin(b) then return end
        if b.IsProtected and b:IsProtected() then return end
        if not TL.KeyFor(b) then return end
        seen[b] = true
        hooksecurefunc(b, "SetPoint", keep)
        b:HookScript("OnShow", function(self)
            stayHidden(self)
            keep(self)
        end)
        b:HookScript("OnHide", keep)
    end
    Tray.Place(b)
end

-- Every button again by its setting.
function Tray:ApplyModes()
    for b in pairs(seen) do Tray.Place(b) end
    requestLayout()
end

-- Collects LibDBIcon's buttons and other named ones.
local function scanChildren(self, ...)
    for i = 1, select("#", ...) do
        local child = (select(i, ...))
        local name = child and child.GetName and child:GetName()
        local button = child and child.IsObjectType and child:IsObjectType("Button")
        if type(name) == "string" and not BLIZZARD[name] and (button or name:find("^LibDBIcon10_")) then
            self:Add(child)
        end
    end
end

function Tray:Scan()
    if not frame then return end
    local lib = LibStub and LibStub("LibDBIcon-1.0", true)
    if lib and type(lib.objects) == "table" then
        for _, b in pairs(lib.objects) do self:Add(b) end
    end
    -- Named buttons directly on the minimap or its backdrop; children walked once as varargs.
    scanHbd = LibStub and LibStub("HereBeDragons-Pins-2.0", true) or nil
    if Minimap and Minimap.GetChildren then scanChildren(self, Minimap:GetChildren()) end
    if MinimapBackdrop and MinimapBackdrop.GetChildren then scanChildren(self, MinimapBackdrop:GetChildren()) end
    scanHbd = nil
    -- Blizzard's addon compartment: our own button per entry.
    local wanted = {}
    for _, e in ipairs(TL.Compartment()) do
        local b, key = TL.EntryButton(e, frame)
        wanted[key] = true
        self:Add(b)
    end
    -- Entries switched off or gone leave the tray.
    for b in pairs(seen) do
        if TL.IsEntry(b) and not wanted[TL.keyOf[b]] and adopted[b] then
            release(b)
            requestLayout()
        end
    end
end
Tray.adopted = adopted  -- tests

-- After a change of columns or size.
function Tray:Relayout()
    requestLayout()
end

function Tray:Open()
    if not frame or frame:IsShown() then return end
    self:Scan()
    frame:ClearAllPoints()
    -- Beside the map's card, towards the screen's middle.
    local cx = anchorTo.GetCenter and anchorTo:GetCenter()
    local sw = UIParent and UIParent.GetWidth and UIParent:GetWidth()
    local k = (anchorTo.GetEffectiveScale and anchorTo:GetEffectiveScale() or 1)
        / ((UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1)
    if cx and sw and cx * k < sw / 2 then
        frame:SetPoint("TOPLEFT", anchorTo, "TOPRIGHT", GAP, 0)
    else
        frame:SetPoint("TOPRIGHT", anchorTo, "TOPLEFT", -GAP, 0)
    end
    frame:Show()
end

function Tray:Toggle()
    if not frame then return end
    if frame:IsShown() then frame:Hide() return end
    self:Open()
end

-- Hover: the pointer resting on the map opens the tray (one timer per entering, no poll).
local HOVER_DELAY = 0.35
local hoverGen = 0
local function hoverEnter()
    if not frame or ns.Config:Get("minimap").trayHover ~= true or frame:IsShown() then return end
    hoverGen = hoverGen + 1
    local gen = hoverGen
    ns.Scheduler:After(HOVER_DELAY, function()
        if gen ~= hoverGen or frame:IsShown() then return end
        local V = ns.MinimapVisibility
        if V and V.hidden then return end
        if Minimap:IsMouseOver() then Tray:Open() end
    end)
end
local function hoverLeave() hoverGen = hoverGen + 1 end
Tray.HoverEnter = hoverEnter  -- tests

function Tray:Start(anchor)
    if frame then return end
    anchorTo = anchor or Minimap
    -- Named, so Escape closes it.
    frame = CreateFrame("Frame", "BorometerAddonTray", UIParent)
    frame:SetScale(ns.ElementScale and ns.ElementScale("tray") or 1)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    -- Card and band step, as on the map.
    Theme:Plate(frame, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hair, keepRing = true,
        lit = true })
    band = CreateFrame("Frame", nil, frame)
    band:SetPoint("TOPLEFT", frame, "TOPLEFT", RIM, -RIM)
    band:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -RIM, -RIM)
    band:SetHeight(HEAD())
    Theme:Plate(frame, { anchor = band, fill = C.pitch, alpha = 0.45, ring = false, base = 3 })
    local title = Theme:Display(frame, "headline", C.text)
    title:SetPoint("LEFT", band, "LEFT", SIDE - RIM + 2, 0)
    title:SetText(L("Addons"))
    -- Count beside the title.
    count = Theme:Display(frame, "headline", C.dim)
    count:SetPoint("LEFT", title, "RIGHT", 7, 0)
    empty = Theme:Text(frame, nil, C.dimmer, "hint")
    empty:SetPoint("TOPLEFT", SIDE, -TOP())
    empty:SetText(L("Keine Addon-Knöpfe gefunden."))
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerAddonTray") end
    -- Closes once the pointer has left tray and map, after a short grace time.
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

    if ns.MinimapExtras then ns.MinimapExtras.HookClicks() end
    Minimap:HookScript("OnEnter", hoverEnter)
    Minimap:HookScript("OnLeave", hoverLeave)
    local lib = LibStub and LibStub("LibDBIcon-1.0", true)
    if lib and type(lib.RegisterCallback) == "function" then
        lib.RegisterCallback(Tray, "LibDBIcon_IconCreated", function(_, b) Tray:Add(b) end)
    end
    layout()
    self:Scan()
end

-- /boro tray: what the tray holds.
function Tray:Report()
    if not frame then
        ns.Debug.Print("Addon-Tasche: aus (Minimap-Modul oder Einstellung tray).")
        return
    end
    self:Scan()
    ns.Debug.Print(L("Addon-Tasche: %d Knöpfe, Tasche %s / Ebene %d"):format(#buttons,
        tostring(frame:GetFrameStrata()), frame:GetFrameLevel()))
    for b in pairs(seen) do
        if not adopted[b] then
            ns.Debug.Print(("  %s: %s"):format(TL.Label(TL.keyOf[b]), TL.Mode(TL.keyOf[b])))
        end
    end
    for _, b in ipairs(buttons) do
        local point, rel = b:GetPoint()
        ns.Debug.Print(L("  %s: %s, %s/%d, Alpha %.2f, Eltern %s, Anker %s an %s"):format(
            tostring(b:GetName()), b:IsShown() and "sichtbar" or "versteckt", tostring(b:GetFrameStrata()),
            b:GetFrameLevel() or -1, b:GetAlpha() or -1, b:GetParent() == frame and "Tasche" or "fremd",
            tostring(point), rel and (rel.GetName and rel:GetName() or "?") or "-"))
    end
end
