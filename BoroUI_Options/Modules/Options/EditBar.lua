local ns = BoroUI_NS
local L = ns.L

-- The bar of BoroUI's own edit mode: groups of handles, raid size, grid, snapping, save and discard.
-- The list of groups, the fold-out behind "…" and the button beside Blizzard's Edit Mode: EditBarMore.lua.
local B = {}
ns.EditBar = B
local Theme = ns.Theme
local C = Theme.color
local Mover, Session = ns.Mover, ns.MoverSession

-- Small on purpose: the bar must not cover the screen it helps to arrange.
local PAD, GAP, LEAD, ROW, HEIGHT, PILL, MARGIN = 12, 5, 10, 28, 34, 22, 20
local TYPE = Theme.fs.sm  -- size of the words in the bar
local START_Y = -60  -- below the top edge: an experience bar often sits right at it
local COUNT = 26  -- room for the number of changes; kept free, so the bar never jumps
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
    local right = COUNT + bar.moreButton:GetWidth() + bar.discard:GetWidth() + bar.save:GetWidth() + 2 * GAP + PAD
    local natural = PAD + bar.titleW + LEAD + right
    for _, item in ipairs(bar.flow) do
        if item:IsShown() then natural = natural + (item.lead or 0) + (item:GetWidth() or 0) + GAP end
    end
    local w = math.min(natural, (UIParent:GetWidth() or 1920) - 2 * MARGIN)
    local x, row, limit = PAD + bar.titleW + LEAD, 0, w - right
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
    Theme:OwnHead(ask, ask, 36, head, 16)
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
-- nil: a plain button. Hot: the one golden button. No other gold ("Plakat": a gold line under what is on).
local function paintPill(b)
    local on, hover = b.active, b.hover
    if b.hot then
        b.plate:SetFill(Theme.grad.hot)
        b.plate:SetRing(C.ctlEdge, hover and 0.7 or 0)
        Theme:SetRole(b.label, Theme:WordRole("labelBold"), C.inkOnGold, TYPE)
        return
    end
    b.plate:SetFill(C.ridge, on and 1 or (hover and 0.5 or 0))
    b.plate:SetRing(on and Theme:Poster() and C.gold or hover and C.ctlEdgeHi or (on ~= false and C.ctlEdge or C.hairStrong))
    local ink = on == false and (hover and C.inkSoft or C.dimmer) or (hover and C.inkHi or C.text)
    Theme:SetRole(b.label, Theme:WordRole(on and "labelBold" or "label"), ink, TYPE)
end
local function setActive(b, on)
    b.active = on and true or false
    paintPill(b)
end
-- The label is measured in bold: the row stands still when a pill turns on.
local function setText(b, text)
    Theme:SetRole(b.label, Theme:WordRole("labelBold"), C.text, TYPE)
    b.label:SetText(text)
    b:SetWidth(math.floor((b.label:GetStringWidth() or #text * 7) + 0.5) + 16)
    paintPill(b)
end
local function newPill(text, onClick)
    local b = CreateFrame("Button", nil, bar)
    b:SetHeight(PILL)
    b.plate = Theme:Plate(b, { radius = Theme.radius.pill, fill = C.ridge, ring = C.ctlEdge, keepRing = true,
        grain = false, control = true })
    b.label = Theme:Text(b, TYPE, C.text, Theme:WordRole())
    b.label:SetPoint("CENTER")
    b.hot, b.SetActive, b.SetLabel = false, setActive, setText
    b:SetScript("OnEnter", function(self) self.hover = true paintPill(self) end)
    b:SetScript("OnLeave", function(self) self.hover = false paintPill(self) end)
    b:SetScript("OnClick", onClick)
    setText(b, text)
    return b
end
-- A tooltip below the frame. title may be a function; when it returns nil, there is no tooltip.
local function tip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
        local head = title
        if type(title) == "function" then head = title() end
        if not head then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(head)
        if text then Theme:TipLine(GameTooltip, L(text), true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end
-- A pill for a switch of the edit mode (grid, snapping).
local function switchPill(text, key, onChange)
    local b
    b = newPill(L(text), function()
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

-- "Raid 1–20": which raid size has its handle on the screen. A click shows the next one.
local function raidPill()
    local R = ns.OwnFramesModule.Raid
    local b = newPill("", function()
        local tiers = R.Tiers()
        local _, i = R.Tier(R.EditTier())
        R.SetEditTier(tiers[i % #tiers + 1].id)
    end)
    -- Opening: as wide as the longest text, so the row stands still while clicking through.
    -- Away without raid frames, with one size or one place for all.
    function b:Fill()
        local tiers = R.IsActive() and not R.Config().samePlace and R.Tiers() or {}
        self:SetShown(#tiers > 1)
        local w = 0
        for _, t in ipairs(tiers) do
            self:SetLabel(R.Label(t.id))
            w = math.max(w, self:GetWidth())
        end
        self:SetWidth(w)
    end
    -- Dim while the unit frames are switched off: then no size has a handle.
    function b:Refresh()
        if not self:IsShown() then return end
        local on = ns.MoverGroups.IsShown("unit")
        self:SetAlpha(on and 1 or 0.4)
        self:EnableMouse(on)
        self.label:SetText(R.Label(R.EditTier()))
    end
    tip(b, L("Raidgröße"), "Jede Raidgröße hat einen eigenen Platz. Ein Klick zeigt die nächste.")
    return b
end

-- "Gruppen 7/7": how many groups of handles show; dim while one is hidden.
local function groupsPill()
    local G = ns.MoverGroups
    local b = newPill("", function()
        local list = bar.groupList or B.BuildGroupList()
        bar.groupList = list
        if B.More() then B.More():Hide() end
        GameTooltip:Hide()
        if list:IsShown() then list:Hide() else list:Show() end
        B.Refresh()
    end)
    local function text(n) return ("%s %d/%d"):format(L("Gruppen"), n, #G.LIST) end
    b:SetLabel(text(#G.LIST))
    b:SetWidth(b:GetWidth() + 14)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 8, 0)
    local arrow = ns.UI.Chevron(b, 9)
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetOpen(true)
    function b:Refresh()
        local n = 0
        for _, g in ipairs(G.LIST) do if G.IsShown(g.key) then n = n + 1 end end
        self.label:SetText(text(n))
        self:SetActive(n == #G.LIST)
        if bar.groupList then
            for _, row in pairs(bar.groupList.rows) do row:Refresh() end
        end
    end
    -- No tooltip over the open list.
    tip(b, function() return not (bar.groupList and bar.groupList:IsShown()) and L("Gruppen") or nil end,
        "Welche Griffe du siehst. Ein Klick öffnet die Liste.")
    return b
end

local function build()
    bar = CreateFrame("Frame", "BorometerEditBar", UIParent)
    bar:SetFrameStrata("DIALOG")
    bar:SetFrameLevel(300)  -- above the handles
    bar:EnableMouse(true)   -- a click on the bar is no click into the world
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    Theme:Plate(bar, { radius = Theme.radius.bar, grad = Theme.grad.bar, ring = C.hairStrong })

    -- The title is the grip: drag moves the bar, a double click puts it back.
    local title = Theme:Display(bar, "headline", C.text)
    title:SetPoint("LEFT", bar, "TOPLEFT", PAD, -HEIGHT / 2)
    title:SetText("EDIT")
    bar.titleW = math.floor((title:GetStringWidth() or 28) + 0.5)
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
    tip(grip, L("Leiste verschieben"),
        "Ziehen verschiebt die Leiste, ein Doppelklick setzt sie an ihren Startplatz.")
    bar.grip = grip

    bar.groups = groupsPill()
    bar.raid = raidPill()
    bar.grid = switchPill("Raster", "grid", Mover.UpdateGrid)
    bar.grid.lead = LEAD
    bar.snap = switchPill("Einrasten", "snap")
    -- Hides the handles of elements that show nothing right now.
    bar.onlyShown = switchPill("Sichtbare", "shownOnly", Mover.RefreshHandles)
    tip(bar.onlyShown, L("Nur sichtbare Elemente"), "Blendet die Griffe von Elementen aus, die gerade nichts zeigen.")
    bar.flow = { bar.groups, bar.raid, bar.grid, bar.snap, bar.onlyShown }

    -- Right: save (the one hot button), discard, "…", the number of changed places.
    bar.save = newPill(L("Speichern"), function() leave(false) end)
    bar.save.hot = true
    paintPill(bar.save)
    bar.save:SetPoint("RIGHT", bar, "TOPRIGHT", -PAD, -HEIGHT / 2)
    bar.discard = newPill(L("Verwerfen"), function() leave(true) end)
    bar.discard:SetPoint("RIGHT", bar.save, "LEFT", -GAP, 0)
    bar.moreButton = newPill("…", function() B.ToggleMore() end)
    bar.moreButton:SetWidth(28)
    bar.moreButton:SetPoint("RIGHT", bar.discard, "LEFT", -GAP, 0)
    bar.count = CreateFrame("Frame", nil, bar)
    bar.count:SetSize(COUNT, PILL)
    bar.count:SetPoint("RIGHT", bar.moreButton, "LEFT", 0, 0)
    bar.count:EnableMouse(true)
    bar.num = Theme:Text(bar.count, Theme.fs.md, C.gold, "value")
    bar.num:SetPoint("CENTER")
    tip(bar.count, function()
        local n = Session.Count()
        return n .. " " .. L(n == 1 and "Änderung" or "Änderungen")
    end)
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
        -- The next visit starts with the list closed.
        if bar and bar.groupList then bar.groupList:Hide() end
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
    bar.groups:Refresh()
    bar.raid:Refresh()
    local n = Session.Count()
    bar.num:SetText(n > 0 and tostring(n) or "")
    bar.count:SetShown(n > 0)
    if B.RefreshMore then B.RefreshMore(n) end
end
Mover.Watch(B.Refresh)

function B.Frame() return bar end            -- tests
function B.AskFrame() return ask end         -- tests
function B.PauseLine() return pauseLine end  -- tests
