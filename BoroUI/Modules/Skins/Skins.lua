local _, ns = ...
local L = ns.L

-- Options panel for the skins: one switch per skin, grouped, plus the master switch (this module).
-- Skins hide Blizzard art and install hooks that cannot be undone, so every change is marked
-- "nach /reload" until the UI is reloaded. Open with /bm skins.
local M = ns:NewModule("Skins")
ns.SkinsPanel = M
local Theme = ns.Theme
local C = Theme.color
local Labels = ns.SkinLabels

local COLUMNS, COL_WIDTH, ROW, PAD, HEAD = 3, 214, 22, 16, 46
ns.Config:Register("skinspanel", { open = {} })
local panel, rows, master, hint, reload

-- Button (DESIGN.md, Buttons): lift-2 plate, cool ring, gold light edge; lift-3 under the pointer.
-- No Blizzard template, nothing to strip. `hot` builds the one hot button of the bar.
local function button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 24)
    local plate = Theme:Plate(b, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true })
    local fs = Theme:Text(b, nil, C.text, "label")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(L(text))
    b.hot = false
    function b:SetHot(hot)
        self.hot = hot
        plate:SetFill(hot and Theme.grad.hot or Theme.grad.lift2)
        plate:SetRing(C.ctlEdge, hot and 0 or nil)
        Theme:SetRole(fs, hot and "labelBold" or "label", hot and C.inkOnGold or C.text)
    end
    b:SetScript("OnEnter", function(self)
        if self.hot then return end
        plate:SetFill(Theme.grad.lift3)
        plate:SetRing(C.ctlEdgeHi)
    end)
    b:SetScript("OnLeave", function(self)
        if self.hot then return end
        plate:SetFill(Theme.grad.lift2)
        plate:SetRing(C.ctlEdge)
    end)
    b:SetScript("OnClick", onClick)
    return b
end

-- Quiet glyph button (close): smoke, gold under the pointer.
local function glyph(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(24, 24)
    local fs = Theme:Text(b, Theme.fs.lg, C.dim, "label")
    fs:SetPoint("CENTER")
    fs:SetText(L(text))
    b:SetScript("OnEnter", function() Theme:SetRole(fs, "label", C.inkHi, Theme.fs.lg) end)
    b:SetScript("OnLeave", function() Theme:SetRole(fs, "label", C.dim, Theme.fs.lg) end)
    b:SetScript("OnClick", onClick)
    return b
end

-- One switch (DESIGN.md, Weeklies: the check is a gold square with dark ink; open is a well with
-- a hairline). A dim "nach /reload" stands beside it when the saved state differs from what runs.
local function toggle(parent, getState, setState, label)
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(COL_WIDTH - 12, ROW)
    local holder = CreateFrame("Frame", nil, t)
    holder:SetSize(14, 14)
    holder:SetPoint("LEFT", 0, 0)
    local off = Theme:Plate(holder, { radius = Theme.radius.control, fill = C.wellDeep, ring = C.hairStrong })
    local on = Theme:Plate(holder, { radius = Theme.radius.control, grad = Theme.grad.hot, ring = false, base = 1 })
    -- Quiet check (design review 01.12.2026), like UI.Check: a well, gold edge and lite check.
    local check = Theme:Text(holder, Theme.fs.sm, C.lite, "labelBold")
    check:SetPoint("CENTER", 0, 0)
    check:SetText("✓")
    local fs = Theme:Text(t, nil, C.text, "label")
    fs:SetPoint("LEFT", holder, "RIGHT", 8, 0)
    fs:SetText(L(label))
    local note = Theme:Text(t, nil, C.dimmer, "hint")
    note:SetPoint("LEFT", fs, "RIGHT", 6, 0)
    function t:Refresh(pending)
        local state = getState() and true or false
        on:SetShown(false)
        check:SetShown(state)
        off:SetRing(state and C.gold or C.hairStrong, state and 0.75 or nil)
        t.checked = state
        Theme:SetRole(fs, "label", state and C.text or C.dim)
        note:SetText(pending and L("nach /reload") or "")
    end
    t:SetScript("OnClick", function()
        setState(not getState())
        M:Refresh()
    end)
    t:SetScript("OnEnter", function() off:SetRing(C.ctlEdgeHi) end)
    t:SetScript("OnLeave", function() off:SetRing(t.checked and C.gold or C.hairStrong, t.checked and 0.75 or nil) end)
    return t
end

-- Groups in the order of Labels.groups, skins sorted by label inside a group.
local function grouped()
    local byGroup = {}
    for _, skin in ipairs(ns.Skin:List()) do
        local label, group = Labels:Get(skin.name)
        byGroup[group] = byGroup[group] or {}
        table.insert(byGroup[group], { name = skin.name, label = label })
    end
    local out = {}
    for _, group in ipairs(Labels.groups) do
        local list = byGroup[group]
        if list then
            table.sort(list, function(a, b) return a.label < b.label end)
            out[#out + 1] = { title = group, skins = list }
        end
    end
    return out
end

local function build()
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    panel:SetPoint("CENTER")
    panel:Hide()
    -- A dialog is a card (DESIGN.md: 11px, lift-1, light edge, cast shadow).
    panel.plate = Theme:Plate(panel, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong,
        lit = true })

    -- Head of the area (Kopfzeile, at least 46): name left in Anton 17, state beside it, actions
    -- right, a hairline under it.
    local head = CreateFrame("Frame", nil, panel)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(HEAD)
    Theme:Hairline(panel, head, "bottom", C.hair)
    local word = Theme:Display(head, "wordmark", C.dim)
    word:SetPoint("TOPLEFT", PAD, -8)
    word:SetText("BOROUI")
    local title = Theme:Display(head, "section", C.text)
    title:SetPoint("TOPLEFT", word, "BOTTOMLEFT", 0, -1)
    title:SetText("Skins")
    local count = Theme:Text(head, nil, C.dim, "hint")
    count:SetPoint("LEFT", head, "LEFT", PAD, 0)
    count:SetText(L("%d Fenster und Addons"):format(#ns.Skin:List()))

    local close = glyph(head, "×", function() panel:Hide() end)
    close:SetPoint("RIGHT", head, "RIGHT", -8, 0)
    -- Embedded in the settings window: the head keeps its buttons, the rest goes (UI.Embed).
    panel.word, panel.title, panel.close, panel.keepHead = word, title, close, true
    reload = button(head, "Neu laden", 92, ReloadUI)
    reload:SetPoint("RIGHT", close, "LEFT", -8, 0)
    local none = button(head, "Alle aus", 78, function() M:SetAll(false) end)
    none:SetPoint("RIGHT", reload, "LEFT", -6, 0)
    local allOn = button(head, "Alle an", 78, function() M:SetAll(true) end)
    allOn:SetPoint("RIGHT", none, "LEFT", -6, 0)
    panel.back = ns.UI.AddBack(panel, head)
    panel.back:SetPoint("RIGHT", allOn, "LEFT", -8, 0)

    rows = {}
    local y = -HEAD - 10
    master = toggle(panel, function() return ns.Config:IsModuleEnabled("Skins") end,
        function(v) ns.Config:Get("modules").Skins = v end, "Skins aktiv (alle)")
    master:SetPoint("TOPLEFT", PAD, y)

    -- Groups as fold-out sections (wish 01.12.2026: "aufklappbare Bereiche, sonst wird die Liste
    -- sehr lang"): one head per group with its count of skins switched on, the rows in COLUMNS
    -- columns below it while open. Which groups are open is kept per profile.
    panel.sections = {}
    for _, g in ipairs(grouped()) do
        local sec = { title = g.title, rows = {} }
        -- Each group a card like the sections of the other settings pages (redesign 01.12.2026);
        -- the head is the card's band.
        sec.card = ns.UI.SectionCard(panel, 30)
        local headBtn = CreateFrame("Button", nil, sec.card.inner)
        headBtn:SetHeight(28)
        local arrow = ns.UI.Chevron(headBtn, 9)
        arrow:SetPoint("LEFT", 0, 0)
        local name = Theme:Text(headBtn, Theme.fs.md, C.text, "labelBold")
        name:SetPoint("LEFT", 14, 0)
        name:SetText(L(g.title))
        local stat = Theme:Text(headBtn, nil, C.dim, "hint")
        stat:SetPoint("LEFT", name, "RIGHT", 10, 0)
        local wash = headBtn:CreateTexture(nil, "BACKGROUND")
        wash:SetAllPoints()
        wash:SetTexture(Theme.bar)
        wash:SetVertexColor(C.tint[1], C.tint[2], C.tint[3], C.tint[4] or 0.12)
        wash:Hide()
        headBtn:SetScript("OnEnter", function() wash:Show() arrow:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3]) end)
        headBtn:SetScript("OnLeave", function() wash:Hide() arrow:SetTextColor(C.dim[1], C.dim[2], C.dim[3]) end)
        headBtn:SetScript("OnClick", function()
            local open = ns.Config:Get("skinspanel").open
            open[g.title] = not open[g.title] or nil
            M:Layout()
        end)
        sec.head, sec.arrow, sec.stat = headBtn, arrow, stat
        for _, sk in ipairs(g.skins) do
            local nm = sk.name
            local row = toggle(panel, function() return ns.Skin:IsEnabled(nm) end,
                function(v) ns.Skin:SetEnabled(nm, v) end, sk.label)
            row.skin = nm
            rows[#rows + 1] = row
            sec.rows[#sec.rows + 1] = row
        end
        panel.sections[#panel.sections + 1] = sec
    end
    panel.top = y - ROW - 10

    hint = Theme:Text(panel, nil, C.dimmer, "hint")
    hint:SetText(L("Skins lassen sich nicht im laufenden Spiel zurücknehmen: Änderungen wirken nach /reload."))
    panel:SetWidth(PAD * 2 + COLUMNS * COL_WIDTH - 10)
    M:Layout()
end

-- Places the section heads and the rows of open sections; the panel takes the height it needs.
function M:Layout()
    if not panel then return end
    local open = ns.Config:Get("skinspanel").open
    local y = panel.top
    local width = COLUMNS * COL_WIDTH - 10
    local cardW = math.max(width + PAD * 2, (ns.Settings and ns.Settings.PAGE_W) or 0)
    for _, sec in ipairs(panel.sections) do
        local isOpen = open[sec.title] and true or false
        local top = y
        sec.head:ClearAllPoints()
        sec.head:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, top - 1)
        sec.head:SetWidth(cardW - PAD * 2)
        sec.arrow:SetText(isOpen and "▾" or "▸")
        local on = 0
        for _, row in ipairs(sec.rows) do if ns.Skin:IsEnabled(row.skin) then on = on + 1 end end
        sec.stat:SetText(L("%d von %d an"):format(on, #sec.rows))
        y = top - 30 - 10
        local perCol = math.ceil(#sec.rows / COLUMNS)
        for i, row in ipairs(sec.rows) do
            row:SetShown(isOpen)
            if isOpen then
                local c = math.floor((i - 1) / perCol)
                local r = (i - 1) % perCol
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", PAD + c * COL_WIDTH, y - r * ROW)
            end
        end
        local bottom = isOpen and (y - perCol * ROW - 8) or (top - 30)
        sec.card:Layout(0, top, cardW, top - bottom, isOpen)
        y = bottom - 12
    end
    hint:ClearAllPoints()
    hint:SetPoint("TOPLEFT", PAD, y - 10)
    panel:SetHeight(-y + 40)
    if ns.Settings and ns.Settings.Relayout then ns.Settings:Relayout(panel) end
    if panel:IsShown() then M:Refresh() end
end

function M:Refresh()
    if not panel or not panel:IsShown() then return end
    local active = ns.Config:IsModuleEnabled("Skins")
    local anyPending = active ~= self.startedActive
    master:Refresh(anyPending)
    for _, row in ipairs(rows) do
        local on = ns.Skin:IsEnabled(row.skin)
        local running = ns.Skin:IsApplied(row.skin)
        -- Switched off but running, or switched on although its addon is loaded and it did not
        -- run. A skin whose owner addon has not loaded yet is neither: it follows the switch.
        local pending = (running and not on)
            or (on and not running and self.startedActive and self.loadedAtOpen[row.skin])
        row:Refresh(pending)
        anyPending = anyPending or pending
    end
    for _, sec in ipairs(panel.sections or {}) do
        local on = 0
        for _, row in ipairs(sec.rows) do if ns.Skin:IsEnabled(row.skin) then on = on + 1 end end
        sec.stat:SetText(L("%d von %d an"):format(on, #sec.rows))
    end
    -- "Neu laden" glows only when there is something to reload: the one hot button of the bar.
    reload:SetHot(anyPending and true or false)
end

function M:SetAll(state)
    for _, skin in ipairs(ns.Skin:List()) do ns.Skin:SetEnabled(skin.name, state) end
    self:Refresh()
end

local function markLoaded()
    -- Which owner addons are loaded now: an enabled skin of a loaded addon that did not run
    -- was switched on after login and needs a reload.
    M.loadedAtOpen = {}
    for _, skin in ipairs(ns.Skin:List()) do
        M.loadedAtOpen[skin.name] = not skin.addon or C_AddOns.IsAddOnLoaded(skin.addon)
    end
end

-- As a page of the settings window (Settings.lua).
function M:Frame()
    if not panel then build() end
    panel.OnPage = function()
        markLoaded()
        M:Refresh()
    end
    return panel
end

function M:Toggle()
    ns.Settings:Toggle("skins")
end

-- `/bm skin <name> on|off`
function M:Set(name, state)
    if not ns.Skin:SetEnabled(name, state) then
        ns.Debug.Print(L("Unbekannter Skin: %s (Liste: /boro skins list)"):format(tostring(name)))
        return
    end
    ns.Debug.Print(L("Skin %s %s, wirkt nach /reload."):format(name, state and L("an") or L("aus")))
    self:Refresh()
end

function M:PrintList()
    for _, g in ipairs(grouped()) do
        local parts = {}
        for _, s in ipairs(g.skins) do
            -- On in accent, off dimmed: no green/red as a verdict (review 30.11.2026).
            local function hex(t) return ("%02x%02x%02x"):format(t[1] * 255, t[2] * 255, t[3] * 255) end
            local c = ns.Skin:IsEnabled(s.name) and hex(ns.Theme.color.lite) or hex(ns.Theme.color.dim)
            parts[#parts + 1] = ("|cff%s%s|r"):format(c, s.name)
        end
        ns.Debug.Print(L(g.title) .. ": " .. table.concat(parts, ", "))
    end
end

function M:OnInitialize()
    -- Recorded once: the master switch's state for this session (skins ran or not).
    self.startedActive = ns.Config:IsModuleEnabled("Skins")
end

function M:OnDisable()
    ns.Debug.Print("Skins: Ausschalten wirkt nach /reload.")
end
