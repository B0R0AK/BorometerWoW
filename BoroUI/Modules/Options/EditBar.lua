local _, ns = ...
local L = ns.L

-- The bar of BoroUI's own edit mode: groups of handles, grid, snapping, save and discard.
-- The fold-out behind "…" and the button beside Blizzard's Edit Mode: EditBarMore.lua.
local B = {}
ns.EditBar = B
local Theme = ns.Theme
local C = Theme.color
local Mover, Session = ns.Mover, ns.MoverSession

local PAD, GAP, ROW, HEIGHT, MARGIN = 14, 6, 30, 44, 20
local START_Y = -60  -- below the top edge: an experience bar often sits right at it
local RIGHT = 12 + 130 + 10 + 28 + GAP + 96 + GAP + 96 + PAD  -- counter, "…", discard, save
local bar, pauseLine, ask

local function options() return ns.Config:Get("moverOptions") end

-- At the remembered place, else at the start place.
local function place()
    local at = options().bar
    local x, y = 0, START_Y
    if type(at) == "table" and type(at[1]) == "number" and type(at[2]) == "number" then x, y = at[1], at[2] end
    bar:ClearAllPoints()
    bar:SetPoint("TOP", UIParent, "TOP", x, y)
end

-- One line when the screen is wide enough; else the switches wrap into further lines.
local function layout()
    local natural = PAD + bar.titleW + 16 + RIGHT
    for _, item in ipairs(bar.flow) do natural = natural + (item:GetWidth() or 0) + GAP end
    local w = math.min(natural, (UIParent:GetWidth() or 1920) - 2 * MARGIN)
    local x, row, limit = PAD + bar.titleW + 16, 0, w - RIGHT
    for _, item in ipairs(bar.flow) do
        local iw = item:GetWidth() or 0
        if x + iw > limit then
            row, x, limit = row + 1, PAD, w - PAD
        end
        item:ClearAllPoints()
        item:SetPoint("LEFT", bar, "TOPLEFT", x, -HEIGHT / 2 - row * ROW)
        x = x + iw + GAP
    end
    bar.rows = row + 1
    bar:SetSize(w, HEIGHT + row * ROW)
end

-- Leaves through the bar's buttons; the settings window comes back when the visit began there.
local function leave(discard)
    local back = ns.Hub.returnToSettings
    ns.Hub.returnToSettings = false
    if discard then Session.Discard() else Session.Save() end
    if back then ns.Settings:Open() end
end

-- The question on leaving with changed places: save, discard or go on.
-- toBlizzard: save and discard are buttons that also open Blizzard's Edit Mode.
local function buildAsk()
    local UI = ns.UI
    ask = CreateFrame("Frame", nil, UIParent)
    ask:SetFrameStrata("FULLSCREEN_DIALOG")
    ask:SetSize(430, 118)
    ask:SetPoint("CENTER", 0, 80)
    ask:EnableMouse(true)
    Theme:Plate(ask, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local head = Theme:Display(ask, "section", C.text)
    head:SetPoint("TOPLEFT", 16, -14)
    head:SetText(Theme.Upper(L("Offene Änderungen")))
    ask.text = Theme:Text(ask, nil, C.inkSoft, "label")
    ask.text:SetPoint("TOPLEFT", 16, -44)
    ask.save = UI.Button(ask, "Speichern", 110, function() ask:Hide() leave(false) end)
    ask.save:SetHot(true)
    ask.save:SetPoint("BOTTOMRIGHT", -16, 14)
    ask.discard = UI.Button(ask, "Verwerfen", 110, function() ask:Hide() leave(true) end)
    ask.discard:SetPoint("RIGHT", ask.save, "LEFT", -GAP, 0)
    ask.stay = UI.Button(ask, "Weiter bearbeiten", 150, function() B.Ask(false) end)
    ask.stay:SetPoint("BOTTOMLEFT", 16, 14)
    -- The same two answers on the way into Blizzard's Edit Mode (EditBarMore.lua).
    ask.saveBlizzard = B.BlizzardButton(ask, 110, "Speichern", "save")
    ask.saveBlizzard:SetPoint("BOTTOMRIGHT", -16, 14)
    ask.discardBlizzard = B.BlizzardButton(ask, 110, "Verwerfen", "discard")
    ask.discardBlizzard:SetPoint("RIGHT", ask.saveBlizzard, "LEFT", -GAP, 0)
    ask:Hide()
end

-- on = false: go on editing. Asked again while it shows (Escape): the same.
function B.Ask(on, toBlizzard)
    if on == nil then on = not (ask and ask:IsShown()) end
    if not on then
        if ask then ask:Hide() end
        Session.Stay()
        return
    end
    -- Not in combat: the dialog holds buttons that can only be built outside of it.
    if InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        Session.Stay()
        return
    end
    if not ask then buildAsk() end
    local n = Session.Count()
    ask.text:SetText(L(n == 1 and "%d Platz wurde geändert. Speichern oder verwerfen?"
        or "%d Plätze wurden geändert. Speichern oder verwerfen?"):format(n))
    toBlizzard = toBlizzard and true or false
    ask.save:SetShown(not toBlizzard)
    ask.discard:SetShown(not toBlizzard)
    ask.saveBlizzard:SetShown(toBlizzard)
    ask.discardBlizzard:SetShown(toBlizzard)
    ask:Show()
end
Session.ask = function() B.Ask() end

local function build()
    local UI, G = ns.UI, ns.MoverGroups
    bar = CreateFrame("Frame", "BorometerEditBar", UIParent)
    bar:SetFrameStrata("DIALOG")
    bar:SetFrameLevel(300)  -- above the handles
    bar:EnableMouse(true)   -- a click on the bar is no click into the world
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    Theme:Plate(bar, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })

    -- The title is the grip: drag moves the bar, a double click puts it back.
    local title = Theme:Display(bar, "headline", C.text)
    title:SetPoint("LEFT", bar, "TOPLEFT", PAD, -HEIGHT / 2)
    title:SetText("BOROUI EDIT")
    bar.titleW = math.max(90, math.floor((title:GetStringWidth() or 90) + 0.5))
    local grip = CreateFrame("Button", nil, bar)
    grip:SetPoint("TOPLEFT", 0, 0)
    grip:SetSize(PAD + bar.titleW + 8, HEIGHT)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart", function() bar:StartMoving() end)
    grip:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        local cx, top = bar:GetCenter(), bar:GetTop()
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        if cx and top and sw and sh then options().bar = { cx - sw / 2, top - sh } end
        place()
    end)
    grip:SetScript("OnDoubleClick", function()
        options().bar = nil
        place()
    end)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L("Leiste verschieben"))
        Theme:TipLine(GameTooltip, L("Ziehen verschiebt die Leiste, ein Doppelklick setzt sie an ihren Startplatz."), true)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar.grip = grip

    -- Groups of handles as pills, then grid and snapping.
    bar.flow, bar.groups = {}, {}
    for _, g in ipairs(G.LIST) do
        local pill = UI.Segment(bar, g.label)
        pill:SetScript("OnClick", function()
            G.SetShown(g.key, not G.IsShown(g.key))
            B.Refresh()
        end)
        bar.groups[g.key] = pill
        bar.flow[#bar.flow + 1] = pill
    end
    bar.grid = UI.Check(bar, 84, "Raster", function() return options().grid end, function(v) options().grid = v end,
        function() bar.grid:Refresh() Mover.UpdateGrid() end)
    bar.snap = UI.Check(bar, 104, "Einrasten", function() return options().snap end, function(v) options().snap = v end,
        function() bar.snap:Refresh() end)
    bar.flow[#bar.flow + 1] = bar.grid
    bar.flow[#bar.flow + 1] = bar.snap

    -- Right: save (the one hot button), discard, "…", the count of changed places.
    bar.save = UI.Button(bar, "Speichern", 96, function() leave(false) end)
    bar.save:SetHot(true)
    bar.save:SetPoint("RIGHT", bar, "TOPRIGHT", -PAD, -HEIGHT / 2)
    bar.discard = UI.Button(bar, "Verwerfen", 96, function() leave(true) end)
    bar.discard:SetPoint("RIGHT", bar.save, "LEFT", -GAP, 0)
    bar.moreButton = UI.Button(bar, "…", 28, function() B.ToggleMore() end)
    bar.moreButton:SetPoint("RIGHT", bar.discard, "LEFT", -GAP, 0)
    bar.word = Theme:Text(bar, nil, C.dim, "label")
    bar.word:SetPoint("RIGHT", bar.moreButton, "LEFT", -10, 0)
    bar.num = Theme:Text(bar, nil, C.gold, "value")
    bar.num:SetPoint("RIGHT", bar.word, "LEFT", -4, 0)
    bar:Hide()
end

-- "Bearbeitung pausiert (Kampf)": a plain frame, so it may show and hide in combat.
local function showPause(on)
    if not on then
        if pauseLine then pauseLine:Hide() end
        return
    end
    if not pauseLine then
        pauseLine = CreateFrame("Frame", nil, UIParent)
        pauseLine:SetFrameStrata("DIALOG")
        pauseLine:SetPoint("TOP", UIParent, "TOP", 0, START_Y)
        Theme:Plate(pauseLine, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.8, ring = C.hair })
        local fs = Theme:Text(pauseLine, nil, C.dim, "hint")
        fs:SetPoint("CENTER")
        fs:SetText(L("Bearbeitung pausiert (Kampf)"))
        pauseLine:SetSize((fs:GetStringWidth() or 200) + 24, 24)
    end
    pauseLine:Show()
end

-- Follows the edit mode: shown while it is open, away while it pauses or only an element is chosen.
function B.Refresh()
    local open = Mover:IsUnlocked() and not Mover.picking
    local paused = open and Mover:IsPaused()
    showPause(paused)
    if not open or paused then
        if bar then bar:Hide() end
        if B.More and B.More() then B.More():Hide() end  -- the next visit starts folded
        if ask and ask:IsShown() then B.Ask(false) end
        return
    end
    if not bar then build() end
    if not bar:IsShown() then
        place()
        layout()
        bar.grid:Refresh()
        bar.snap:Refresh()
        bar:Show()
    end
    for key, pill in pairs(bar.groups) do pill:SetActive(ns.MoverGroups.IsShown(key)) end
    local n = Session.Count()
    bar.num:SetText(n > 0 and tostring(n) or "")
    bar.word:SetText(L(n == 0 and "Keine Änderungen" or (n == 1 and "Änderung" or "Änderungen")))
    if B.RefreshMore then B.RefreshMore(n) end
end
Mover.Watch(B.Refresh)

function B.Frame() return bar end            -- tests
function B.AskFrame() return ask end         -- tests
function B.PauseLine() return pauseLine end  -- tests
