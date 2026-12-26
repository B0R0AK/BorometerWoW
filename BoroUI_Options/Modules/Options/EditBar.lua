local ns = BoroUI_NS
local L = ns.L

-- The bar of BoroUI's own edit mode: groups of handles, grid, snapping, save and discard.
-- The fold-out behind "…" and the button beside Blizzard's Edit Mode: EditBarMore.lua.
local B = {}
ns.EditBar = B
local Theme = ns.Theme
local C = Theme.color
local Mover, Session = ns.Mover, ns.MoverSession

-- Small on purpose: the bar must not cover the screen it helps to arrange.
local PAD, GAP, LEAD, ROW, HEIGHT, PILL, MARGIN = 14, 5, 10, 28, 34, 22, 20
local TYPE = Theme.fs.sm  -- size of the words in the bar
local START_Y = -60  -- below the top edge: an experience bar often sits right at it
local WIDE, DOTS = 84, 30  -- save and discard, "…"
local RIGHT = 12 + 110 + 12 + DOTS + GAP + WIDE + GAP + WIDE + 12  -- counter, "…", discard, save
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
    local natural = PAD + bar.titleW + LEAD + RIGHT
    for _, item in ipairs(bar.flow) do
        if item:IsShown() then natural = natural + (item.lead or 0) + (item:GetWidth() or 0) + GAP end
    end
    local w = math.min(natural, (UIParent:GetWidth() or 1920) - 2 * MARGIN)
    local x, row, limit = PAD + bar.titleW + LEAD, 0, w - RIGHT
    for _, item in ipairs(bar.flow) do
        if item:IsShown() then
            local iw, lead = item:GetWidth() or 0, item.lead or 0
            if x + lead + iw > limit then
                row, x, limit, lead = row + 1, PAD, w - PAD, 0
            end
            item:ClearAllPoints()
            item:SetPoint("LEFT", bar, "TOPLEFT", x + lead, -HEIGHT / 2 - row * ROW)
            x = x + lead + iw + GAP
        end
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

-- A quiet pill. active true: filled, bright (switched on); false: only an edge, dim (off);
-- nil: a plain button. Hot: the one golden button. No other gold.
local function paintPill(b)
    local on, hover = b.active, b.hover
    if b.hot then
        b.plate:SetFill(Theme.grad.hot)
        b.plate:SetRing(C.ctlEdge, hover and 0.7 or 0)
        Theme:SetRole(b.label, "labelBold", C.inkOnGold, TYPE)
        return
    end
    b.plate:SetFill(C.ridge, on and 1 or (hover and 0.5 or 0))
    -- bare: no edge while off (the raid tiers share one).
    b.plate:SetRing(hover and C.ctlEdgeHi or (on ~= false and C.ctlEdge or C.hairStrong), on == false and b.bare and 0 or nil)
    local ink = on == false and (hover and C.inkSoft or C.dimmer) or (hover and C.inkHi or C.text)
    Theme:SetRole(b.label, on and "labelBold" or "label", ink, TYPE)
end
local function setActive(b, on)
    b.active = on and true or false
    paintPill(b)
end
-- The label is measured in bold: the row stands still when a pill turns on.
local function setText(b, text)
    Theme:SetRole(b.label, "labelBold", C.text, TYPE)
    b.label:SetText(text)
    b:SetWidth(math.floor((b.label:GetStringWidth() or #text * 7) + 0.5) + 16)
    paintPill(b)
end
local function newPill(parent, text, onClick, height, radius)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(height or PILL)
    b.plate = Theme:Plate(b, { radius = radius or Theme.radius.pill, fill = C.ridge, ring = C.ctlEdge, keepRing = true,
        grain = false })
    b.label = Theme:Text(b, TYPE, C.text, "label")
    b.label:SetPoint("CENTER")
    b.hot, b.SetActive, b.SetLabel = false, setActive, setText
    b:SetScript("OnEnter", function(self) self.hover = true paintPill(self) end)
    b:SetScript("OnLeave", function(self) self.hover = false paintPill(self) end)
    b:SetScript("OnClick", onClick)
    setText(b, text)
    return b
end
-- A pill for a switch of the edit mode (grid, snapping).
local function switchPill(text, key, onChange)
    local b
    b = newPill(bar, L(text), function()
        options()[key] = not options()[key]
        b:Refresh()
        if onChange then onChange() end
    end)
    function b:Refresh()
        self.checked = options()[key] and true or false
        self:SetActive(self.checked)
    end
    return b
end

-- "Raid 1–20 | 21–30 | 31–40": which raid tier has its handle on the screen.
local function raidSwitch()
    local R = ns.OwnFramesModule.Raid
    local w = CreateFrame("Frame", nil, bar)
    w:SetHeight(PILL)
    w.lead, w.buttons = LEAD, {}
    Theme:Plate(w, { radius = Theme.radius.pill, fill = C.well, ring = C.hairStrong, grain = false })
    local head = Theme:Text(w, Theme.fs.md, C.dim, "label")
    head:SetPoint("LEFT", 14, 0)
    head:SetText(L("Raid"))
    -- Opening: a button per tier. Away without raid frames, with one tier or one place for all.
    function w:Fill()
        local tiers = R.IsActive() and not R.Config().samePlace and R.Tiers() or {}
        self:SetShown(#tiers > 1)
        local x = 14 + (head:GetStringWidth() or 30) + 8
        for i = 1, math.max(#tiers, #self.buttons) do
            local t, b = tiers[i], self.buttons[i]
            if t then
                b = b or newPill(self, "", function(me) R.SetEditTier(me.tier) end, PILL - 6, Theme.radius.surface)
                self.buttons[i], b.tier, b.bare = b, t.id, true
                b:SetLabel(R.Range(t.id))
                b:SetPoint("LEFT", x, 0)
                x = x + b:GetWidth() + 2
            end
            if b then b:SetShown(t ~= nil) end
        end
        self:SetWidth(x + 1)
    end
    -- Dim while the pill of the unit frames is off: then no tier has a handle.
    function w:Refresh()
        if not self:IsShown() then return end
        local on = ns.MoverGroups.IsShown("unit")
        self:SetAlpha(on and 1 or 0.4)
        for _, b in ipairs(self.buttons) do
            b:EnableMouse(on)
            b:SetActive(b.tier == R.EditTier())
        end
    end
    return w
end

local function build()
    local G = ns.MoverGroups
    bar = CreateFrame("Frame", "BorometerEditBar", UIParent)
    bar:SetFrameStrata("DIALOG")
    bar:SetFrameLevel(300)  -- above the handles
    bar:EnableMouse(true)   -- a click on the bar is no click into the world
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    Theme:Plate(bar, { radius = Theme.radius.bar, grad = Theme.grad.bar, ring = C.hairStrong })

    -- The title is the grip: drag moves the bar, a double click puts it back.
    local title = Theme:Display(bar, "headline", C.text)
    Theme:SetRole(title, "section", C.text, Theme.fs.xl)
    title:SetPoint("LEFT", bar, "TOPLEFT", PAD, -HEIGHT / 2)
    title:SetText("BOROUI EDIT")
    bar.titleW = math.max(70, math.floor((title:GetStringWidth() or 100) + 0.5))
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

    -- Groups of handles as pills, the raid tier, then grid and snapping.
    bar.flow, bar.groups = {}, {}
    for _, g in ipairs(G.LIST) do
        local pill = newPill(bar, L(g.label), function()
            G.SetShown(g.key, not G.IsShown(g.key))
            B.Refresh()
        end)
        bar.groups[g.key] = pill
        bar.flow[#bar.flow + 1] = pill
    end
    bar.raid = raidSwitch()
    bar.grid = switchPill("Raster", "grid", Mover.UpdateGrid)
    bar.grid.lead = LEAD
    bar.snap = switchPill("Einrasten", "snap")
    bar.flow[#bar.flow + 1] = bar.raid
    bar.flow[#bar.flow + 1] = bar.grid
    bar.flow[#bar.flow + 1] = bar.snap
    -- Hides the handles of elements that show nothing right now.
    bar.onlyShown = switchPill("Sichtbare", "shownOnly", Mover.RefreshHandles)
    bar.flow[#bar.flow + 1] = bar.onlyShown

    -- Right: save (the one hot button), discard, "…", the count of changed places.
    bar.save = newPill(bar, L("Speichern"), function() leave(false) end)
    bar.save.hot = true
    bar.save:SetWidth(WIDE)
    paintPill(bar.save)
    bar.save:SetPoint("RIGHT", bar, "TOPRIGHT", -12, -HEIGHT / 2)
    bar.discard = newPill(bar, L("Verwerfen"), function() leave(true) end)
    bar.discard:SetWidth(WIDE)
    bar.discard:SetPoint("RIGHT", bar.save, "LEFT", -GAP, 0)
    bar.moreButton = newPill(bar, "…", function() B.ToggleMore() end)
    bar.moreButton:SetWidth(DOTS)
    bar.moreButton:SetPoint("RIGHT", bar.discard, "LEFT", -GAP, 0)
    bar.word = Theme:Text(bar, TYPE, C.dim, "label")
    bar.word:SetPoint("RIGHT", bar.moreButton, "LEFT", -12, 0)
    bar.num = Theme:Text(bar, Theme.fs.md, C.gold, "value")
    bar.num:SetPoint("RIGHT", bar.word, "LEFT", -6, 0)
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
        Theme:Plate(pauseLine, { radius = Theme.radius.pill, fill = C.pitch, alpha = 0.8, ring = C.hair })
        local fs = Theme:Text(pauseLine, Theme.fs.md, C.dim, "label")
        fs:SetPoint("CENTER")
        fs:SetText(L("Bearbeitung pausiert (Kampf)"))
        pauseLine:SetSize((fs:GetStringWidth() or 200) + 36, PILL)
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
        bar.raid:Fill()
        layout()
        bar.grid:Refresh()
        bar.snap:Refresh()
        bar.onlyShown:Refresh()
        bar:Show()
    end
    for key, pill in pairs(bar.groups) do pill:SetActive(ns.MoverGroups.IsShown(key)) end
    bar.raid:Refresh()
    local n = Session.Count()
    bar.num:SetText(n > 0 and tostring(n) or "")
    bar.word:SetText(L(n == 0 and "Keine Änderungen" or (n == 1 and "Änderung" or "Änderungen")))
    if B.RefreshMore then B.RefreshMore(n) end
end
Mover.Watch(B.Refresh)

function B.Frame() return bar end            -- tests
function B.AskFrame() return ask end         -- tests
function B.PauseLine() return pauseLine end  -- tests
