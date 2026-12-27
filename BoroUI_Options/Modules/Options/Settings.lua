local ns = BoroUI_NS
local L = ns.L

-- BoroUI's settings window: a sidebar with groups and their pages, a scrolling body. Pages are built
-- on first use.
local Settings = {}
ns.Settings = Settings
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

-- Padding; the window's size is SettingsWindow.lua's. PAGE: width of a page with cards.
-- RAIL: width of the sidebar with its gap.
local PAGE, PAD = 666, 20
local RAIL, TITLE, STATUS, GAP, HEAD = 190, 38, 26, 8, 66
local frame, title, hint, scroll, body, current
local navs, built = {}, {}

-- Pages: key, label, hint, builder (returns the page frame).
local PAGES

-- Open state of the cards, and size, place and view of the window (SettingsWindow.lua), per profile.
ns.Config:Register("settingsopen", { open = {} })

-- Section cards: content CARD_PX inside, labels in one column, controls at LABEL_W.
local CARD_PX, CARD_GAP, CARD_TOP, CARD_BOTTOM, LABEL_W = 16, 12, 12, 12, 170

-- A sheet: api.area(key, label) starts an area (only the open one shows), api.bare() a section
-- without a card; opts.top leaves room for a page head.
local function sheet(width, opts)
    opts = opts or {}
    local f = CreateFrame("Frame", nil, body)
    f:SetWidth(width)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        local handler = scroll:GetScript("OnMouseWheel")
        if handler then handler(scroll, delta) end
    end)
    local inner = width - CARD_PX * 2   -- usable width inside a card
    local top0 = -2 - (opts.top or 0)
    local y, controls = top0, {}
    local cardTop = top0                -- top of the next card
    local pending  -- the line of a short switch alone in the left half
    local api = { inner = inner, labelW = LABEL_W }
    -- Fold-out sections: every placed object is remembered with its line and section.
    local items, sections, cur = {}, {}, nil
    -- Fine rows: api.fine() puts the next rows behind a cogwheel at the row built last (master).
    local fines, fine, master, indent = {}, nil, nil, 0
    local curArea, curAreaLabel, areaFirst = nil, nil, {}
    f.area = opts.area
    f.areas = {}
    f.freeAreas = {}  -- areas that work without the page's module (shown under a closed gate)
    -- Dependent controls: api.needs(pred) ties the next rows to a master; api.refresh dims
    -- them while pred() is false.
    local deps, needs = {}, nil
    local function refreshDeps()
        for _, d in ipairs(deps) do
            local on = d.pred() and true or false
            d.obj:SetEnabled(on)
            if d.label then Theme:SetRole(d.label, "label", on and C.inkSoft or C.dimmer) end
        end
    end
    local function depend(obj, label, pred)
        pred = pred or needs
        if pred and type(obj.SetEnabled) == "function" then
            deps[#deps + 1] = { obj = obj, label = label, pred = pred }
        end
        -- A choice, stepper or dropdown that changes refreshes its dependents at once.
        if obj.changed == nil then obj.changed = refreshDeps end
    end
    function api.needs(pred) needs = pred end
    -- api.peers(spec): the next rows get a button that gives their value to their siblings
    -- (ApplyAll.lua), until the card ends or api.peers(nil).
    local peers
    function api.peers(spec) peers = spec end
    function api.enable(obj, pred, label) depend(obj, label, pred) return obj end
    f.searchItems = {}  -- labels for the settings search (text, object, section)
    local function track(obj, x, yy)
        items[#items + 1] = { obj = obj, x = x, y = yy, sec = cur, fine = fine }
        obj.undoSec = cur  -- Undo.lua names a step after its card
        return obj
    end
    -- The button stands in the free edge right of the row, so the row keeps its width.
    local function peerButton(control, x, yy)
        if not (peers and control.get and control.set) then return end
        local b, pred = ns.ApplyAll.Button(f, control, peers, api.refresh), needs
        b.undoName = L("Auf alle anwenden") .. ": " .. (control.undoName or control.searchText or "")
        track(b, x, yy)
        depend(b, nil, function() return (not pred or pred()) and b.Known() end)
    end
    -- Every second row of a card lies on a faint band, so the eye stays in its line.
    local stripes = {}
    local function stripe(yy, height)
        if not cur or cur.bare or fine then return end
        cur.rows = (cur.rows or 0) + 1
        if cur.rows % 2 == 0 then return end
        local band = f:CreateTexture(nil, "BORDER")
        band:SetTexture(Theme.bar)
        band:SetVertexColor(1, 1, 1, 0.035)
        band:SetSize(inner + 16, height)
        stripes[#stripes + 1] = { obj = band, x = -8, y = yy, sec = cur }
    end
    local function isOpen(sec)
        if sec.bare then return true end
        local o = ns.Config:Get("settingsopen").open
        if o[sec.key] == nil then return sec.first end
        return o[sec.key]
    end
    local function search(text, obj, hint)
        f.searchItems[#f.searchItems + 1] = { text = text, hint = hint, obj = obj, sec = cur, fine = fine,
            areaLabel = cur and cur.areaLabel }
    end
    -- An explaining sentence: the search finds with it the row it stands under (or its area).
    local function explain(text)
        local last = f.searchItems[#f.searchItems]
        if last and (last.sec == cur or last.areaKey) then last.hint = (last.hint and last.hint .. " " or "") .. text end
    end
    -- The values of a choice or a fixed dropdown, as words the search also finds ("16:9", "Rund").
    local function choiceWords(control)
        local list = type(control) == "table" and control.choices
        if type(list) ~= "table" then return nil end
        local words = {}
        for _, c in ipairs(list) do
            if type(c) == "table" and c[2] ~= nil then words[#words + 1] = L(tostring(c[2])) end
        end
        return #words > 0 and table.concat(words, " · ") or nil
    end
    api.search = function(text, obj, hint) search(L(text), obj, hint and L(hint)) end
    local relayout
    -- The rows up to api.fineEnd() or the end of the card are details of the last row: closed at
    -- first, one click on its cogwheel shows them below it. Open or closed is not saved.
    function api.fine()
        api.fineEnd()
        pending = nil
        local row = master
        -- A switch in the right half has no free edge for the cogwheel: it gets a line of its own.
        if row.x > 0 then
            stripe(y + 2, 26)
            for i = row.first, #items do
                local it = items[i]
                it.x, it.y = it.x - row.x, it.y + y + 1 - row.y
            end
            row.x, row.y = 0, y + 1
            y = y - 26
        end
        local g = { sec = cur, y = y, names = {}, open = false }
        g.button = ns.FineRows.Button(f, g, function()
            g.open = not g.open
            g.button:Paint()
            relayout()
        end)
        track(g.button, row.x - ns.FineRows.W, row.y)
        if row.needs then depend(g.button, nil, row.needs) end
        fines[#fines + 1] = g
        fine, indent = g, ns.FineRows.INDENT
        -- One dark ground behind all of them.
        g.ground = f:CreateTexture(nil, "BORDER")
        g.ground:SetTexture(Theme.bar)
        g.ground:SetVertexColor(C.well[1], C.well[2], C.well[3], C.well[4])
        stripes[#stripes + 1] = { obj = g.ground, x = -8, y = y, sec = cur, fine = g }
        y = y - 6
    end
    function api.fineEnd()
        if not fine then return end
        pending = nil
        y = y - 2
        fine.h = fine.y - y
        fine.ground:SetSize(inner + 16, fine.h - 4)
        fine, indent = nil, 0
    end
    local function close()
        api.fineEnd()
        master = nil
        pending = nil
        needs = nil
        peers = nil
        if cur then
            cur.y1 = y
            cardTop = y - (cur.bare and 0 or CARD_BOTTOM) - CARD_GAP
        end
    end
    -- opts.free: the area works without the page's module and stays reachable under the gate.
    function api.area(key, label, aopts)
        close()
        curArea, curAreaLabel = key, label and L(label) or nil
        f.areas[#f.areas + 1] = { key = key, label = label }
        if aopts and aopts.free then f.freeAreas[key] = true end
        if f.area == nil then f.area = key end
        cur = nil
        -- The area's name is a hit of its own; it opens the area.
        if label then
            f.searchItems[#f.searchItems + 1] = { text = L(label), areaKey = key, areaLabel = curAreaLabel }
        end
    end
    function api.bare()
        close()
        local sec = { bare = true, y0 = cardTop, headH = 0, index = #sections + 1, area = curArea,
            areaLabel = curAreaLabel }
        sections[#sections + 1] = sec
        y = cardTop
        cur = sec
        return sec
    end
    -- open: starts open although it is not the first card of its area.
    function api.section(text, note, open)
        close()
        needs = nil
        local headH = note and 46 or 30
        local card = ns.UI.SectionCard(f, headH)
        local h = ns.UI.FieldHead(card.inner, text, note)
        h:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PX + 14, -6)
        local first = not areaFirst[curArea or false]
        areaFirst[curArea or false] = true
        local sec = { card = card, head = h, y0 = cardTop, headH = headH, index = #sections + 1,
            key = curArea and (curArea .. "/" .. text) or text, first = first or open, area = curArea, areaLabel = curAreaLabel,
            title = L(text) }
        cur = sec
        search(L(text), h, note and L(note))
        sections[#sections + 1] = sec
        local arrow = ns.UI.Chevron(card.inner, 9)
        arrow:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PX, -11)
        sec.arrow = arrow
        local btn = CreateFrame("Button", nil, f)
        btn:SetPoint("TOPLEFT", card.band, "TOPLEFT")
        btn:SetPoint("BOTTOMRIGHT", card.band, "BOTTOMRIGHT")
        btn:SetScript("OnClick", function()
            ns.Config:Get("settingsopen").open[sec.key] = not isOpen(sec)
            relayout()
        end)
        btn:SetScript("OnEnter", function()
            arrow:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
            Theme:SetRole(h, "section", C.inkHi)
        end)
        btn:SetScript("OnLeave", function()
            arrow:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
            Theme:SetRole(h, "section", C.text)
        end)
        sec.btn = btn
        y = cardTop - headH - CARD_TOP
    end
    -- A subhead inside a card.
    function api.sub(text)
        pending = nil
        -- The dependency set by api.needs stays over a sub-head; only a new card ends it.
        if cur and y < cur.y0 - cur.headH - CARD_TOP then y = y - 6 end
        local fs = Theme:Text(f, nil, C.dim, "labelBold")
        fs:SetText(L(text))
        track(fs, indent, y - 2)
        search(L(text), fs)
        y = y - 24
        return fs
    end
    -- Notes the row built last; a row behind a cogwheel gives its name to the tooltip there.
    local function named(text, x, yy, first)
        if fine then fine.names[#fine.names + 1] = text
        else master = { x = x, y = yy, needs = needs, first = first } end
    end
    function api.row(label, control, height)
        pending = nil
        local fs = Theme:Text(f, nil, C.inkSoft, "label")
        fs:SetText(L(label))
        -- Stay inside the label column, one line.
        fs:SetWidth(LABEL_W - 8)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        if label ~= "" then search(L(label), fs, choiceWords(control)) end
        -- A choice wider than its room becomes a dropdown.
        if control.FitTo then control:FitTo(inner - LABEL_W) end
        -- The label on the middle of a taller control (a choice's well).
        local ch = tonumber(control:GetHeight()) or 24
        stripe(y + 4, height or 32)
        local mid = y - math.floor((ch - 24) / 2)  -- a small button on the middle of the control
        track(fs, indent, y - 5 - math.max(0, math.floor((ch - 24) / 2)))
        track(control, LABEL_W, y)
        control.undoName = L(label)
        peerButton(control, inner, mid)
        named(L(label), 0, mid)
        if control.Refresh then controls[#controls + 1] = control end
        depend(control, fs)
        y = y - (height or 32)
        return control
    end
    -- Switches in two columns: a short one after a short one takes the right half.
    local half = math.floor(inner / 2)
    local function short(label) return #L(label) <= 40 end
    function api.check(label, get, set, onChange)
        local pair = pending ~= nil and short(label)
        local c = ns.UI.Check(f, (short(label) and half - 16 or inner) - (pair and 0 or indent), label, get, set, function()
            api.refresh()
            if onChange then onChange() end
        end)
        if pair then
            local first = #items + 1
            track(c, half, pending)
            peerButton(c, inner, pending + 1)
            named(L(label), half, pending + 1, first)
            pending = nil
        else
            stripe(y + 2, 26)
            track(c, indent, y)
            peerButton(c, short(label) and half - 16 or inner, y + 1)
            named(L(label), 0, y + 1)
            pending = short(label) and y or nil
            y = y - 26
        end
        search(L(label), c)
        controls[#controls + 1] = c
        depend(c)
        return c
    end
    function api.button(text, w, onClick, x)
        pending = nil
        local b = ns.UI.Button(f, text, w, onClick)
        search(L(text), b)
        depend(b)
        return track(b, (x or 0) + indent, y)
    end
    -- A button with a short hint beside it.
    function api.action(text, w, hintText, onClick)
        local b = api.button(text, w, onClick)
        if hintText then
            local h = Theme:Text(f, nil, C.dimmer, "hint")
            h:SetPoint("LEFT", b, "RIGHT", 12, 0)
            h:SetPoint("RIGHT", f, "LEFT", width - CARD_PX, 0)
            h:SetJustifyH("LEFT")
            h:SetWordWrap(true)
            h:SetText(L(hintText))
            b.hintText = h
            explain(L(hintText))
            items[#items + 1] = { obj = h, sec = cur, fine = fine, follow = true }
        end
        y = y - 34
        return b
    end
    function api.skip(dy) pending = nil y = y - dy end
    -- Any region or frame at the current line. An object with DynHeight() may change its
    -- height later; card and rows follow on the next relayout.
    function api.custom(obj, height, x)
        pending = nil
        if obj.FitTo then obj:FitTo(inner - (x or 0)) end
        track(obj, x or 0, y)
        if obj.DynHeight then items[#items].dynH = height or 24 end
        if obj.Refresh then controls[#controls + 1] = obj end
        depend(obj)
        y = y - (height or 24)
        return obj
    end
    function api.note(text)
        pending = nil
        local fs = Theme:Text(f, nil, C.dimmer, "hint")
        fs:SetWidth((cur and cur.bare and width or inner) - indent)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        fs:SetText(L(text))
        track(fs, indent, y)
        explain(L(text))
        y = y - math.max(18, (fs:GetStringHeight() or 14) + 6)
        return fs
    end
    function api.refresh()
        for _, c in ipairs(controls) do c:Refresh() end
        refreshDeps()
    end
    -- Anything with a Refresh takes part in api.refresh.
    function api.watch(obj) controls[#controls + 1] = obj return obj end
    relayout = function()
        -- Under a closed gate only the free areas show, from the top of the page.
        local top, shiftOf = f.gated and (-2 - (f.gateTop or 0)) or top0, {}
        -- Lists that changed their height: how much each section grows and each item moves.
        local growOf, dyns = {}, {}
        for _, it in ipairs(items) do
            if it.dynH and it.sec then
                local d = (it.obj:DynHeight() or it.dynH) - it.dynH
                growOf[it.sec] = (growOf[it.sec] or 0) + d
                dyns[#dyns + 1] = { it = it, d = d }
            end
        end
        -- Closed fine rows are a list that shrank to nothing.
        for _, g in ipairs(fines) do
            if not g.open then
                growOf[g.sec] = (growOf[g.sec] or 0) - g.h
                dyns[#dyns + 1] = { it = g, d = -g.h }
            end
        end
        local function pushed(it)
            local p = 0
            for _, dy in ipairs(dyns) do
                if dy.it ~= it and dy.it.sec == it.sec and dy.it.y > it.y then p = p + dy.d end
            end
            return p
        end
        for _, sec in ipairs(sections) do
            local visible = sec.area == nil or sec.area == f.area
            if f.gated and not (sec.area and f.freeAreas[sec.area]) then visible = false end
            sec.visible = visible
            local open = isOpen(sec)
            sec.open = open
            if sec.card then
                sec.card:SetVisible(visible)
                sec.btn:SetShown(visible)
            end
            if visible then
                local fullH = sec.y0 - (sec.y1 - (sec.bare and 0 or CARD_BOTTOM)) + (growOf[sec] or 0)
                local h = open and fullH or sec.headH
                if sec.card then
                    sec.card:Layout(0, top, width, h, open)
                    sec.arrow:SetOpen(open)
                end
                shiftOf[sec] = top - sec.y0
                top = top - h - CARD_GAP
            end
        end
        local function place(it)
            local sec = it.sec
            local obj = it.obj
            if sec and not (sec.visible and sec.open) or it.fine and not it.fine.open then
                if not it.folded then it.wasShown = obj:IsShown() end
                it.folded = true
                obj:Hide()
            else
                if it.folded then
                    it.folded = false
                    if it.wasShown then obj:Show() end
                end
                if not it.follow then
                    obj:ClearAllPoints()
                    local x = it.x + ((sec and sec.bare) and 0 or CARD_PX)
                    obj:SetPoint("TOPLEFT", f, "TOPLEFT", x, it.y + (sec and shiftOf[sec] or 0) - (#dyns > 0 and pushed(it) or 0))
                end
            end
        end
        for _, it in ipairs(items) do place(it) end
        for _, it in ipairs(stripes) do place(it) end
        f:SetHeight(-(top + CARD_GAP) + 10)
        if ns.Settings and ns.Settings.Relayout then ns.Settings:Relayout(f) end
    end
    -- Shows one area.
    function f.SetArea(key)
        if f.area == key then return end
        f.area = key
        if f.onArea then f.onArea(key) end
        relayout()
    end
    -- Closed gate: only the free areas show; the head (PageHead) hides its switch and tiles.
    function f.SetGated(on)
        on = on and true or false
        if f.gated == on then return end
        f.gated = on
        if on and not f.freeAreas[f.area] then
            for _, a in ipairs(f.areas) do
                if f.freeAreas[a.key] then
                    f.area = a.key
                    if f.onArea then f.onArea(a.key) end
                    break
                end
            end
        end
        if f.onGate then f.onGate(on) end
        relayout()
    end
    function f.HasFree() return next(f.freeAreas) ~= nil end
    -- Search: shows the area of an item, opens its section and the fine rows it is one of.
    function f.RevealObj(obj)
        local sec, g
        for _, it in ipairs(f.searchItems) do if it.obj == obj then sec, g = it.sec, it.fine break end end
        if not sec then
            for _, it in ipairs(items) do if it.obj == obj then sec, g = it.sec, it.fine break end end
        end
        if not sec then return end
        local change = false
        if g and not g.open then
            g.open = true
            g.button:Paint()
            change = true
        end
        if sec.area and sec.area ~= f.area then
            f.area = sec.area
            if f.onArea then f.onArea(sec.area) end
            change = true
        end
        if not isOpen(sec) then
            ns.Config:Get("settingsopen").open[sec.key] = true
            change = true
        end
        if change then relayout() end
    end
    function api.finish()
        close()
        f.Refresh = api.refresh
        f.sections, f.items, f.inner, f.cardPX, f.stripes = sections, items, inner, CARD_PX, stripes  -- tests
        f.fines = fines  -- tests
        f.Relayout = relayout
        relayout()
        api.refresh()
        return f
    end
    return api, f
end
Settings.Sheet = sheet

local CONTENT_W = PAGE

-- Pages in groups; the keys are what slash commands and movers open. toggle: the page's line in the
-- sidebar has a switch, for the page's module (true) or for one skin (its name).
PAGES = {
    { header = "Start", icon = "screen" },
    { "overview", "Übersicht", "Alle Teile von BoroUI mit Stand und Schalter, und was auf dich wartet",
        function() return ns.OverviewPage and ns.OverviewPage.Build() end },
    { "profiles", "Profile", "Profil je Charakter, wechseln, kopieren, Basisprofile, Import und Export",
        function() return ns.ProfilesPage and ns.ProfilesPage.Build() end },
    -- moved: areas that became pages of their own; old links still find them.
    { "look", "Aussehen für alles", "Schrift, Kontur, Akzentfarbe, Flächen und Ränder",
        function() return ns.LookPage and ns.LookPage.Build() end, moved = { general = { "general" } } },
    { header = "Auf dem Bildschirm", icon = "bars" },
    { "ownframes", "Spieler, Ziel, Fokus", "BoroUIs Einheitenfenster: Spieler, Ziel, Fokus, Begleiter, Boss",
        function() return ns.OwnFramesPage and ns.OwnFramesPage.Build() end,
        module = "OwnFrames", toggle = true, addons = { "ElvUI", "ShadowedUnitFrames", "PitBull4", "UnhaltedUnitFrames" },
        -- gateLink: a page worth opening while the module is off.
        gateLink = { "Blizzards Fenster einstellen", "unitframes" },
        moved = { party = { "groupframes", "party" }, raid = { "groupframes", "raid" }, cast = { "castbars" } },
        areaOf = function(id) return ns.OwnFramesPage and ns.OwnFramesPage.AreaOf(id) end },
    { "groupframes", "Gruppe und Raid", "Gruppenfenster, Raidfenster je Raidgröße, ihre Auren und die Raid-Steuerung",
        function() return ns.OwnFramesPage and ns.OwnFramesPage.BuildGroup() end,
        module = "OwnFrames", addons = { "ElvUI", "ShadowedUnitFrames", "PitBull4", "UnhaltedUnitFrames" },
        areaOf = function(id) return ns.OwnFramesPage and ns.OwnFramesPage.AreaOf(id) end },
    { "castbars", "Zauberleisten", "Zauberleisten an BoroUIs Einheitenfenstern: zeigen, Platz und Aussehen",
        function() return ns.OwnFramesPage and ns.OwnFramesPage.BuildCast() end,
        module = "CastBar", toggle = true, addons = {},
        areaOf = function(id) return ns.OwnFramesPage and ns.OwnFramesPage.CastAreaOf(id) end },
    { "actionbars", "Aktionsleisten", "Aussehen der Knöpfe, Texte, Raster, Sichtbarkeit",
        function() return ns.ActionBarsPage and ns.ActionBarsPage.Build() end,
        -- headSwitch: "Leisten von BoroUI anordnen" is the module's switch; the skin parts work without it.
        module = "ActionBars", headSwitch = true, addons = { "Bartender4", "Dominos", "ElvUI" },
        moved = { special = { "actionbars", "buttons" }, micro = { "micromenu" } },
        areaOf = function(id) return ns.ActionBarsPage and ns.ActionBarsPage.AreaOf(id) end },
    -- headSwitch: the bag bar works without BoroUI's own menu.
    { "micromenu", "Mikromenü und Taschen", "BoroUIs Menüknöpfe und Blizzards Taschenleiste",
        function() return ns.MicroPage and ns.MicroPage.Build() end,
        module = "Skins", headSwitch = true, toggle = "MicroMenu", addons = {} },
    { "auras", "Buffs und Debuffs", "Eigene Fenster: Raster, Zeit, Sortierung, Filter",
        function() return ns.AurasPage and ns.AurasPage.Build() end,
        -- headSwitch: border and colours style Blizzard's icons as well.
        module = "PlayerAuras", headSwitch = true, toggle = true, addons = { "ElvUI" }, areaOf = function(id) return ns.AurasPage and ns.AurasPage.AreaOf(id) end },
    { "cooldowns", "Abklingzeiten", "Blizzards Cooldown Manager: Symbole, Balken, Schrift",
        function() return ns.CooldownsPage and ns.CooldownsPage.Build() end, module = "Skins", toggle = "CooldownManager", addons = {},
        moved = { swing = { "swing" } } },
    -- hide: no line in the sidebar where the client has no swing timer (it exists in WoW Forever only).
    { "swing", "Swingtimer", "Blizzards Schlagbalken: Haupthand, Nebenhand, Distanz",
        function() return ns.CooldownsPage and ns.CooldownsPage.BuildSwing() end, module = "Skins", toggle = "SwingTimer", addons = {},
        hide = function() return not (ns.SwingSkin and ns.SwingSkin.Available()) end },
    { "meter", "Damage Meter", "Darstellung des Blizzard-Meters, Fenster koppeln",
        function() return ns.MeterOptions and ns.MeterOptions:Frame() end ,
        module = "DamageMeterSkin", toggle = true, addons = {},
        areaOf = function(id) return ns.MeterOptions and ns.MeterOptions.AreaOf(id) end },
    { "minimap", "Minimap", "Form und Größe, Kopfleiste, Knöpfe, Infofelder, Zoom, Verhalten",
        function() return ns.MinimapOptions and ns.MinimapOptions:Frame() end,
        module = "Minimap", toggle = true, addons = { "SexyMap", "BasicMinimap", "ElvUI" },
        -- The module stands back for these addons; "Trotzdem anzeigen" starts it.
        takenBy = function() local m = ns:GetModule("Minimap") return m and m.OtherAddon and m.OtherAddon() end,
        anyway = function() local m = ns:GetModule("Minimap") if m and m.ShowBeside then m.ShowBeside() end end,
        areaOf = function(id) return ns.MinimapOptions and ns.MinimapOptions.AreaOf(id) end },
    { "questtracker", "Quest-Tracker", "Eigener Tracker und Blizzards Tracker",
        function() return ns.QuestTrackerPage and ns.QuestTrackerPage.Build() end,
        module = "QuestTracker", toggle = true, addons = { "Questie", "!KalielsTracker", "KalielsTracker" },
        areaOf = function(id) return ns.QuestTrackerPage and ns.QuestTrackerPage.AreaOf(id) end },
    -- toggle as a table: a switch that works at once, without a module.
    { "hud", "Infoleiste", "Gold, Taschen, Uhr und mehr in einer Leiste, die überall stehen kann",
        function() return ns.HudPage and ns.HudPage.Build() end, moved = { layout = { "move", "move" }, rest = { "rest" } },
        toggle = { get = function() return ns.Config:Get("infobar").enabled end,
            set = function(on) ns.Config:Get("infobar").enabled = on ns.InfoBar:Apply() end },
        areaOf = function(id) return ns.HudPage and ns.HudPage.AreaOf(id) end },
    { "xpbar", "Erfahrungsbalken", "Balken, Text, Inhalt und Verhalten", function() return ns.XPBarOptions and ns.XPBarOptions:Frame() end,
        module = "XPBar", toggle = true, addons = {}, areaOf = function(id) return ns.XPBarOptions and ns.XPBarOptions.AreaOf(id) end },
    { "tooltips", "Tooltips", "Fläche, Schrift, Lebensbalken, Platz an der Maus oder an fester Stelle",
        function() return ns.TooltipsPage and ns.TooltipsPage.Build() end, module = "Skins", toggle = "Tooltips", addons = {},
        areaOf = function(id) return ns.TooltipsPage and ns.TooltipsPage.AreaOf(id) end },
    { "chat", "Chat", "Fläche, Schrift, Teile ein- und ausblenden, Eingabe",
        function() return ns.ChatPage and ns.ChatPage.Build() end, module = "Skins", toggle = "Chat", addons = {},
        areaOf = function(id) return ns.ChatPage and ns.ChatPage.AreaOf(id) end },
    -- Blizzard's own unit frames: no line in the sidebar, opened from the page "Spieler, Ziel, Fokus"
    -- (under). headSwitch: no gate when the module is off, the holders work anyway.
    { "unitframes", "Blizzard-Einheitenfenster", "Spieler, Ziel und Fokus von Blizzard, wenn BoroUIs eigene aus sind",
        function() return ns.UnitFrameOptions and ns.UnitFrameOptions.Build() end,
        module = "UnitFrames", headSwitch = true, under = "ownframes", addons = { "ElvUI", "ShadowedUnitFrames", "PitBull4", "UnhaltedUnitFrames" },
        areaOf = function(id) return ns.UnitFrameOptions and ns.UnitFrameOptions.AreaOf(id) end },
    { header = "Fenster und Karte", icon = "window" },
    { "windows", "Blizzards Fenster", "Blizzards Fenster und die anderer Addons mit BoroUI-Skin",
        function() return ns.WindowsPage and ns.WindowsPage.Build() end, module = "Skins", toggle = true, addons = {} },
    { "character", "Charakter und Talente", "Charakterfenster, Betrachten-Fenster und Talentfenster",
        function() return ns.CharacterOptions and ns.CharacterOptions.Page() end, module = "Skins", addons = {} },
    { "worldmap", "Weltkarte", "Dungeon-Eingänge und Wege in andere Gebiete",
        function() return ns.WorldMapPage and ns.WorldMapPage.Build() end, module = "MapExtras", toggle = true, addons = {} },
    { header = "System", icon = "gear" },
    -- No module gate: the helpers at merchants and NPCs have none.
    { "comfort", "Komfort", "Händler, Lehrer, Beute und Gespräch mit NPCs",
        function() return ns.ComfortPage and ns.ComfortPage.Build() end },
    { "rest", "Ruhemodus", "Außerhalb des Kampfs werden BoroUIs Teile durchscheinend",
        function() return ns.HudPage and ns.HudPage.BuildRest() end,
        toggle = { get = function() return ns.Config:Get("restmode").enabled end,
            set = function(on) ns.Config:Get("restmode").enabled = on ns.RestMode:Apply() end } },
    { "general", "Allgemein", "Sprache, Skalierung der Oberfläche, Größe dieses Fensters",
        function() return ns.GeneralPage and ns.GeneralPage.Build() end },
    { "move", "Verschieben", "Rahmen verschieben, Layout-Vorlagen, Blizzards Teile platzieren, Fenster ziehen",
        function() return ns.ToolsPage and ns.ToolsPage.BuildMove() end },
    { "tools", "Befehle und Diagnose", "Zauber-IDs, Befehle, Diagnose",
        function() return ns.ToolsPage and ns.ToolsPage.Build() end, moved = { move = { "move" }, modules = { "overview" } } },
}
-- The group of each page.
local GROUPS = {}
do
    local group
    for _, p in ipairs(PAGES) do
        if p.header then
            group = { name = p.header, icon = p.icon, pages = {} }
            GROUPS[#GROUPS + 1] = group
        else
            p.group = group.name
            group.pages[#group.pages + 1] = p
        end
    end
end
Settings.GROUPS = GROUPS  -- tests
Settings.PAGES = PAGES  -- tests
Settings.PAGE_W = CONTENT_W  -- width of a page; UI.Foldify makes its cards this wide

-- Old page keys that became an area of another page.
local ALIASES = {
    modules = { "overview" },           -- the list of modules became the overview's tiles
    skins = { "windows", "blizzard" },  -- the skin switches
    blizzard = { "micromenu" },  -- hidden Blizzard parts
    holders = { "micromenu" },   -- the page "Blizzard-Rahmen" was shared out (05.12.2026)
}
Settings.ALIASES = ALIASES
local function resolve(key, area)
    local a = key and ALIASES[key]
    if a then return a[1], a[2] end
    -- An area that became a page of its own.
    for _, p in ipairs(PAGES) do
        local m = p[1] == key and p.moved and p.moved[area]
        if m then return m[1], m[2], true end
    end
    return key, nil
end
Settings.Resolve = resolve

local function page(key)
    key = resolve(key)
    for _, p in ipairs(PAGES) do if p[1] == key then return p end end
end
Settings.PageEntry = page

-- The area of a page that holds a mover's element.
function Settings.AreaOf(key, id)
    local p = page(key)
    local area = p and p.areaOf and type(id) == "string" and p.areaOf(id) or nil
    return area or select(2, resolve(key))
end

-- Builds a page on first use.
local function ensurePage(p)
    local f = built[p[1]]
    if f then return f end
    f = p[4]()
    if not f then return nil end
    if f:GetParent() ~= body then ns.UI.Embed(f, body) else f:SetPoint("TOPLEFT", 0, 0) end
    built[p[1]] = f
    f:Hide()
    return f
end

-- Gate: instead of a page a card says why (module off, another addon), with the way out.
local shownAnyway = {}
local function addonTitle(name)
    local t = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(name, "Title")
    t = type(t) == "string" and t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or name
    return t
end
Settings.AddonTitle = addonTitle
-- The addon that takes over a page, or nil.
function Settings.TakenBy(p)
    if p.takenBy then return p.takenBy() or nil end
    for _, a in ipairs(p.addons or {}) do
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(a) then
            -- Questie only takes over while its own tracker is on.
            local qt = ns.QuestTrackerModule
            if not (a == "Questie" and qt and qt.QuestieOwns and not qt.QuestieOwns()) then return a end
        end
    end
end
-- A module with a key of its own counts as on only with both (ModulesPage.FEATURES).
local function moduleOn(name)
    local MP = ns.ModulesPage
    if MP and MP.FeatureOn then return MP.FeatureOn(name) end
    return ns.Config:IsModuleEnabled(name)
end
local function setModule(name, on)
    local MP = ns.ModulesPage
    if MP and MP.SetFeature then return MP.SetFeature(name, on) end
    ns.Config:SetModuleEnabled(name, on)
end
-- The switch in the sidebar: a skin counts as on only while the module "Skins" is on too.
local function toggleOn(p)
    if type(p.toggle) == "table" then return p.toggle.get() and true or false end
    if p.toggle == true then return moduleOn(p.module) end
    return moduleOn("Skins") and ns.Skin:IsEnabled(p.toggle)
end
local function setToggle(p, on)
    if type(p.toggle) == "table" then return p.toggle.set(on) end
    if p.toggle == true then return setModule(p.module, on) end
    ns.Skin:SetEnabled(p.toggle, on)
    if on then setModule("Skins", true) end
end
Settings.ToggleOn, Settings.SetToggle = toggleOn, setToggle  -- tests
local toggleStart = {}  -- page key -> on when the window was built
Settings.toggleStart = toggleStart  -- tests
-- A switch in the sidebar differs from then: the change waits for a reload.
function Settings.TogglePending()
    for _, p in ipairs(PAGES) do
        if toggleStart[p[1]] ~= nil and type(p.toggle) ~= "table" and toggleOn(p) ~= toggleStart[p[1]] then return true end
    end
    return false
end
local function gateReason(p)
    if shownAnyway[p[1]] then return nil end
    if p.module and not p.headSwitch and ns.modules[p.module] and not moduleOn(p.module) then
        return "off"
    end
    local a = Settings.TakenBy(p)
    if a then return "addon", a end
    return nil
end
Settings.GateReason = gateReason  -- tests
function Settings.Page(key) return built[(resolve(key))] end  -- tests

local gate
-- free: the page shows its free areas under the card. Returns the card's height.
local function showGate(p, reason, addon, free)
    if not gate then
        gate = CreateFrame("Frame", nil, body)
        gate:SetSize(CONTENT_W, 200)
        Theme:Plate(gate, { radius = R.popover, grad = Theme.grad.lift2, ring = C.hair, keepRing = true, lit = true })
        gate.head = Theme:Text(gate, Theme.fs.md, C.text, "labelBold")
        gate.head:SetPoint("TOPLEFT", 16, -14)
        gate.text = Theme:Text(gate, nil, C.inkSoft, "body")
        gate.text:SetPoint("TOPLEFT", 16, -40)
        gate.text:SetWidth(CONTENT_W - 32)
        gate.text:SetJustifyH("LEFT")
        gate.text:SetWordWrap(true)
        gate.a = ns.UI.Button(gate, "", 260, function() if gate.onA then gate.onA() end end)
        gate.b = ns.UI.Button(gate, "", 200, function() if gate.onB then gate.onB() end end)
        gate.link = ns.UI.Button(gate, "", 300, function() Settings:Open(gate.linkTo) end)
        built.__gate = gate
        Settings.gate = gate  -- tests
    end
    local label = L(p[2])
    if reason == "off" then
        gate.head:SetText(L("Modul aus"))
        gate.text:SetText(L("Das Modul „%s“ ist aus. BoroUI lässt diesen Teil in Ruhe; es gilt Blizzards Standard oder ein anderes Addon."):format(label))
        gate.a.label:SetText(L("Modul einschalten und neu laden"))
        gate.onA = function() setModule(p.module, true) ns.UI.AskReload() end
    else
        gate.head:SetText(L("Ein anderes Addon übernimmt"))
        gate.text:SetText(L("%s ist geladen und übernimmt „%s“. BoroUIs Einstellungen dafür sind ausgeblendet; stell es in %s ein. Damit sich nichts doppelt, kannst du BoroUIs Modul ausschalten."):format(addonTitle(addon), label, addonTitle(addon)))
        gate.a.label:SetText(L("BoroUI-Modul ausschalten und neu laden"))
        gate.onA = function() setModule(p.module, false) ns.UI.AskReload() end
    end
    if free then gate.text:SetText(gate.text:GetText() .. " " .. L("Was auch ohne BoroUIs Modul wirkt, steht darunter.")) end
    gate.b.label:SetText(L("Trotzdem anzeigen"))
    gate.onB = function()
        shownAnyway[p[1]] = true
        -- A module that stood back takes its part up again.
        if reason == "addon" and p.anyway then p.anyway() end
        Settings:Open(p[1])
    end
    local th = math.max(20, gate.text:GetStringHeight() or 20)
    gate.a:ClearAllPoints()
    gate.a:SetPoint("TOPLEFT", 16, -40 - th - 16)
    gate.b:ClearAllPoints()
    gate.b:SetPoint("LEFT", gate.a, "RIGHT", 8, 0)
    local gh = 40 + th + 16 + 24 + 16
    local to = p.gateLink
    gate.link:SetShown(to ~= nil)
    if to then
        gate.linkTo = to[2]
        gate.link.label:SetText(L(to[1]))
        gate.link:SetPoint("TOPLEFT", gate.a, "BOTTOMLEFT", 0, -8)
        gh = gh + 32
    end
    gate:SetHeight(gh)
    gate:SetPoint("TOPLEFT", 0, -2)
    gate:Show()
    body:SetHeight(gh + 10)
    scroll:SetVerticalScroll(0)
    return gh
end

-- Gated pages in quiet ink.
local reloadButton  -- in the title bar
local function refreshNav()
    for _, p in ipairs(PAGES) do
        local nav = not p.header and navs[p[1]]
        if nav then
            nav:SetMuted(gateReason(p) ~= nil)
            if nav.toggle then nav.toggle:Paint() end
        end
    end
    -- Hot while a switch waits for the reload.
    if reloadButton then reloadButton:SetHot(Settings.TogglePending() or ns.ModulesPage.Pending()) end
end

Settings.RefreshNav = refreshNav  -- the overview has the same switches

local showGroup  -- below, with the sidebar
local flat  -- the open page while it is a flat one (FlatSheet.lua)
function Settings.IsFlat() return flat ~= nil end
function Settings.Body() return body end

-- Fits sidebar, head and page to the window's size and mode. sizing: the player is dragging its corner.
function Settings.Fit(sizing)
    if not frame then return end
    local Win = ns.SettingsWindow
    local small = Win.IsSmall()
    if not sizing then Win.Place(flat ~= nil) end
    Settings.PaintBar(small, flat ~= nil)
    local left, pad = small and GAP or RAIL, small and 12 or PAD
    Settings.surface:ClearAllPoints()
    Settings.surface:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -TITLE)
    Settings.surface:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -GAP, STATUS)
    local room = Win.w - left - GAP - pad * 2
    local headH, side = HEAD + 12, 0
    title:SetShown(not flat)
    hint:SetShown(not flat)
    if flat then
        flat.head:ClearAllPoints()
        flat.head:SetPoint("TOPLEFT", Settings.surface, "TOPLEFT", pad, 0)
        headH = flat.head:Fit(room, small)
        side = small and 0 or ns.FlatHead.JUMP_W + 16
    end
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", Settings.surface, "TOPLEFT", pad, -headH)
    scroll:SetPoint("BOTTOMRIGHT", Settings.surface, "BOTTOMRIGHT", -pad - 6 - side, 10)
    body:SetWidth(flat and room - 8 - side or CONTENT_W)
    if flat then flat.SetSheetWidth(room - 8 - side, small) end
end

-- Scrolling, also for the rows and lists of a flat page.
function Settings.Scroll() return scroll and scroll:GetVerticalScroll() or 0 end
local function scrolled()
    local handler = scroll:GetScript("OnScrollRangeChanged")
    if handler then handler(scroll) end
    if flat and flat.onScroll then flat.onScroll() end
end
function Settings.Wheel(delta)
    if not scroll then return end
    Settings.wheelAt = GetTime()
    local range = scroll:GetVerticalScrollRange() or 0
    scroll:SetVerticalScroll(math.max(0, math.min(range, Settings.Scroll() - delta * 40)))
    if flat then flat.marked = nil end
    scrolled()
end
-- y: from the top of the page; obj, if given, lights up.
local lightUp  -- below, with the search
function Settings.ScrollTo(y, obj)
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange() or 0, y)))
    scrolled()
    if obj then lightUp(obj) end
end
local function showPage(key)
    local p = page(key) or PAGES[2]
    current = p[1]
    refreshNav()
    for k, nav in pairs(navs) do nav:SetActive(k == (p.under or current)) end
    if showGroup then showGroup(p.group, p[1]) end
    title:SetText(Theme.Upper(L(p[2])))
    hint:SetText(L(p[3]))
    for _, f in pairs(built) do
        f:Hide()
        if f.head and f.flat then f.head:Hide() end
    end
    flat = nil
    local reason, addon = gateReason(p)
    if reason then
        -- Areas that work without the module stay reachable under the card.
        local ok, f = pcall(ensurePage, p)
        f = ok and f and f.SetGated and f.HasFree() and f or nil
        Settings.Fit()
        local gh = showGate(p, reason, addon, f ~= nil)
        if not f then return end
        f.SetGated(true)
        f.gateOffset = gh + 14
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", 0, -f.gateOffset)
        f:Show()
        if f.Refresh then f:Refresh() end
        body:SetHeight(math.max(1, (f:GetHeight() or 0) + f.gateOffset))
        return
    end
    local f = ensurePage(p)
    if not f then return end
    if f.SetGated and f.gateOffset then
        f.SetGated(false)
        f.gateOffset = nil
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", 0, 0)
    end
    f:Show()
    if f.flat then
        flat = f
        f.marked = nil
        f.head:Show()
    end
    Settings.Fit()
    if f.Refresh then f:Refresh() end
    if f.embedded and f.OnPage then f:OnPage() end
    local h = (f:GetHeight() or 0) - (f.embedded and not f.keepHead and 46 or 0)
    body:SetHeight(math.max(1, h))
    scroll:SetVerticalScroll(0)
end

-- The open page's entry in PAGES.
function Settings.Current() return current and page(current) end

-- Values changed from outside the open page (Undo.lua): it shows them, or its gate.
function Settings.Follow()
    if not (frame and current) then return end
    refreshNav()
    local f = built[current]
    if (gateReason(page(current)) ~= nil) ~= (gate ~= nil and gate:IsShown()) then showPage(current)
    elseif f and f.Refresh then f:Refresh() end
end

-- Search: the index is built once, on the first search (every page built hidden, labels
-- collected). A hit opens page and section, scrolls and lights the item.
local index
local function collect(obj, out, depth)
    if depth > 7 or not obj then return end
    if obj.searchText then out[#out + 1] = { text = obj.searchText, hint = obj.searchHint, obj = obj } end
    if type(obj.GetRegions) == "function" then
        for _, rg in ipairs({ obj:GetRegions() }) do
            if rg.searchText then out[#out + 1] = { text = rg.searchText, hint = rg.searchHint, obj = rg } end
        end
    end
    if type(obj.GetChildren) == "function" then
        for _, ch in ipairs({ obj:GetChildren() }) do collect(ch, out, depth + 1) end
    end
end

local function buildIndex()
    index = {}
    for _, p in ipairs(PAGES) do
        -- Not a page this client does not have (the swing timer outside Forever).
        if not p.header and not (p.hide and p.hide()) then
            index[#index + 1] = { key = p[1], page = L(p[2]), text = L(p[2]), hint = L(p[3]), isPage = true }
            local ok, f = pcall(ensurePage, p)
            if ok and f then
                local list = f.searchItems
                if not list then
                    list = {}
                    collect(f, list, 0)
                end
                -- The same label in two areas is two hits; an area named like its first card is one.
                local seen, areaHit = {}, {}
                for _, it in ipairs(list) do
                    local t = type(it.text) == "string" and it.text or nil
                    -- The full path: page › area › card, so labels of the same name can be told apart.
                    local where = it.areaLabel and (L(p[2]) .. " › " .. it.areaLabel) or L(p[2])
                    local card = it.sec and it.sec.title
                    if card and card ~= t and card ~= it.areaLabel then where = where .. " › " .. card end
                    local id = t and (t .. "\0" .. where .. "\0" .. (it.sec and it.sec.key or ""))
                    local same = t and areaHit[t .. "\0" .. where]
                    if same and not same.obj then
                        same.obj = it.obj
                        same.hint = (same.hint or "") .. " " .. (it.hint or "")
                    elseif t and #t > 1 and not seen[id] then
                        seen[id] = true
                        local e = { key = p[1], page = where, text = t, hint = it.hint, obj = it.obj, area = it.areaKey }
                        index[#index + 1] = e
                        if it.areaKey then areaHit[t .. "\0" .. where] = e end
                    end
                end
            end
        end
    end
    return index
end
Settings.BuildIndex = buildIndex  -- tests

-- Rows of the result list; 12 of 37 px still end above the window's foot.
Settings.MAX_HITS = 12

-- Lower case; Lua's own lower leaves the German capitals Ä, Ö, Ü as they are.
local function low(text)
    return (text:lower():gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"))
end

-- Words that mean the same to a player, German and English. A search for one also finds the others.
local SAME = {
    { "modules", "module", "übersicht", "overview" }, { "loot", "beute", "plündern" }, { "itemlevel", "item level", "ilvl", "gegenstandsstufe" },
    { "bags", "bag", "taschen", "inventory", "inventar" },
    { "castbar", "cast bar", "zauberleiste" }, { "unitframes", "unit frames", "einheitenfenster" },
    { "raidframes", "raid frames", "raidfenster" }, { "partyframes", "party frames", "group frames", "gruppenfenster" },
    { "buffs", "debuffs", "auras", "auren" }, { "minimap", "minikarte" }, { "tooltip", "mouseover", "überfahren" },
    { "micromenu", "micro menu", "mikromenü" }, { "talents", "talente", "skill tree", "talentbaum" },
    { "durability", "haltbarkeit", "repair", "reparatur", "reparieren" },
    { "edit mode", "editmode", "bearbeitungsmodus", "verschiebemodus", "verschieben", "bewegen", "move" },
    { "font", "schrift", "schriftart" }, { "scale", "skalierung", "größe", "size" },
    { "profile", "profil", "import", "export" }, { "xp", "experience", "erfahrung", "erfahrungsbalken" },
    { "meter", "dps", "damage meter", "recount", "schadensmeter" },
    { "action bars", "actionbars", "aktionsleisten" }, { "cooldowns", "cooldown", "abklingzeit" },
    { "keybinds", "hotkeys", "keybinding", "tastenbelegung", "tastenkürzel" },
    { "quests", "quest tracker", "questlog", "objectives" }, { "vendor", "merchant", "händler" },
    { "junk", "plunder", "grey items", "verkaufen" }, { "threat", "aggro", "bedrohung" },
    { "skin", "look", "aussehen", "theme", "design" }, { "color", "colour", "farbe" },
    { "character", "charakter", "paperdoll" }, { "stats", "werte", "wertespalte", "attribute" },
}

-- A search word and what else it may be called. Three letters or fewer count only as a whole word.
local function meanings(word)
    local out = { word }
    for _, group in ipairs(SAME) do
        local hit = false
        for _, w in ipairs(group) do hit = hit or w == word or #word > 3 and w:sub(1, #word) == word end
        -- Short ones ("xp") would be found inside other words.
        if hit then for _, w in ipairs(group) do if w ~= word and #w > 3 then out[#out + 1] = w end end end
    end
    return out
end

-- Hits: whole words first, then starts of words, then anywhere; pages before items.
-- Several words: each must stand in the label, its hint or the page's name ("chat schrift").
-- Second return: how many entries matched in all.
function Settings:Search(query)
    query = low(query or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #query < 2 then return {}, 0 end
    if not index then buildIndex() end
    -- Per word its meanings; two words that are one name ("item level") stay together.
    local words = {}
    local whole = meanings(query)
    if #whole > 1 then words[1] = whole
    else for w in query:gmatch("%S+") do words[#words + 1] = meanings(w) end end
    local hits = {}
    for _, e in ipairs(index) do
        -- Lower case once per entry.
        if not e.low then
            e.low = low(e.text)
            e.hintLow = e.hint and low(e.hint) or ""
            e.pageLow = low(e.page or "")
        end
        local t = e.low
        -- The whole query in the label counts best; else every word somewhere.
        local pos = t:find(query, 1, true)
        local all, other = pos ~= nil, false
        if not all then
            all = true
            for _, list in ipairs(words) do
                local found = false
                for i, w in ipairs(list) do
                    local at = t:find(w, 1, true)
                    if at or e.hintLow:find(w, 1, true) or e.pageLow:find(w, 1, true) then
                        found, pos, other = true, pos or at, other or i > 1
                        break
                    end
                end
                if not found then all = false break end
            end
        end
        if all then
            local score = pos and (pos == 1 and 0 or (t:sub(pos - 1, pos - 1):match("[%s%-/(„]") and 1 or 2)) or 3
            if e.isPage then score = score - 0.5 end
            if other then score = score + 0.2 end  -- the player's own word comes first
            hits[#hits + 1] = { entry = e, score = score }
        end
    end
    table.sort(hits, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return a.entry.text < b.entry.text
    end)
    local out = {}
    for i = 1, math.min(Settings.MAX_HITS, #hits) do out[i] = hits[i].entry end
    return out, #hits
end

local flash
lightUp = function(obj)
    if not flash then
        flash = CreateFrame("Frame", nil, body)
        flash.plate = Theme:Plate(flash, { radius = R.nest, fill = C.pickWash, ring = C.gold })
        local ag = flash:CreateAnimationGroup()
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1)
        a:SetToAlpha(0)
        a:SetDuration(0.9)
        a:SetStartDelay(1.1)
        ag:SetScript("OnFinished", function() flash:Hide() end)
        flash.anim = ag
    end
    flash:ClearAllPoints()
    if obj.isTile then  -- not the whole line: other tiles stand beside it
        flash:SetPoint("TOPLEFT", obj, "TOPLEFT", -4, 4)
        flash:SetPoint("BOTTOMRIGHT", obj, "BOTTOMRIGHT", 4, -4)
    else
        flash:SetPoint("TOPLEFT", body, "TOPLEFT", -6, 0)
        flash:SetPoint("RIGHT", body, "RIGHT", 4, 0)
        flash:SetPoint("TOP", obj, "TOP", 0, 5)
        flash:SetPoint("BOTTOM", obj, "BOTTOM", 0, -5)
    end
    flash:SetFrameLevel(body:GetFrameLevel() + 1)
    flash:SetAlpha(1)
    flash:Show()
    flash.anim:Stop()
    flash.anim:Play()
end

-- Opens a hit.
function Settings:GoTo(e)
    if not e then return end
    self:Open(e.key, e.area)
    local f = built[e.key]
    if not (f and e.obj) then return end
    if f.RevealObj then f.RevealObj(e.obj) end
    local obj = f.CellOf and f.CellOf(e.obj) or e.obj
    local bt, ot = body:GetTop(), obj:GetTop()
    if bt and ot then
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        local range = scroll:GetVerticalScrollRange() or 0
        scroll:SetVerticalScroll(math.max(0, math.min(range, bt - ot - 40)))
        scrolled()
    end
    lightUp(obj)
end

local function buildSearch(side)
    local UI = ns.UI
    local box = UI.Input(side, 240, "Einstellung suchen")
    local results = CreateFrame("Frame", nil, frame)
    results:SetWidth(380)
    results:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -4)
    results:SetFrameLevel(frame:GetFrameLevel() + 30)
    Theme:Plate(results, { radius = R.popover, grad = Theme.grad.lift2, ring = C.hairStrong, lit = true })
    results:Hide()
    local rows = {}
    local none = Theme:Text(results, nil, C.dim, "label")
    none:SetPoint("TOPLEFT", 12, -10)
    none:SetText(L("Nichts gefunden"))
    -- Under the last row: how many more there are, so the player narrows the search.
    local more = Theme:Text(results, nil, C.dim, "label")
    more:SetPoint("BOTTOMLEFT", 12, 8)
    local hits = {}
    local function row(i)
        if rows[i] then return rows[i] end
        local b = CreateFrame("Button", nil, results)
        b:SetSize(364, 36)
        b:SetPoint("TOPLEFT", 8, -6 - (i - 1) * 37)
        local wash = Theme:Plate(b, { radius = R.nest, fill = C.pickWash, ring = false })
        wash:SetShown(false)
        b.t = Theme:Text(b, nil, C.text, "labelBold")
        b.t:SetPoint("TOPLEFT", 8, -4)
        b.t:SetWidth(348)
        b.t:SetJustifyH("LEFT")
        b.p = Theme:Text(b, nil, C.dim, "hint")
        b.p:SetPoint("TOPLEFT", b.t, "BOTTOMLEFT", 0, -2)
        b.p:SetWidth(348)
        b.p:SetJustifyH("LEFT")
        b:SetScript("OnEnter", function() wash:SetShown(true) end)
        b:SetScript("OnLeave", function() wash:SetShown(false) end)
        b:SetScript("OnClick", function()
            box:ClearFocus()
            results:Hide()
            Settings:GoTo(b.entry)
        end)
        rows[i] = b
        return b
    end
    local function show()
        local total
        hits, total = Settings:Search(box:GetText())
        local rest = (total or 0) - #hits
        more:SetShown(rest > 0)
        if rest > 0 then more:SetText(L("%d weitere Treffer: genauer suchen, auch mit zwei Wörtern"):format(rest)) end
        local q = box:GetText() or ""
        if #q:gsub("%s", "") < 2 then results:Hide() return end
        for i, e in ipairs(hits) do
            local b = row(i)
            b.entry = e
            b.t:SetText(e.text)
            b.p:SetText(e.isPage and L("Seite") or e.page)
            b:Show()
        end
        for i = #hits + 1, #rows do rows[i]:Hide() end
        none:SetShown(#hits == 0)
        results:SetHeight(math.max(36, #hits * 37 + 12 + (rest > 0 and 22 or 0)))
        results:Show()
    end
    box:HookScript("OnTextChanged", show)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        results:Hide()
        if hits[1] then Settings:GoTo(hits[1]) end
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
        results:Hide()
    end)
    frame:HookScript("OnHide", function() results:Hide() end)
    Settings.searchBox, Settings.searchResults = box, results
    return box
end

-- Sidebar row of a page: quiet text, the open page on a gold field. icon: a group's symbol.
local NAV_H, NAV_W = 19, RAIL - GAP * 2 - 12
local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
local function navButton(parent, label, key, icon)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(NAV_W, NAV_H)
    -- The open page: a quiet gold field with a short stroke at its left.
    b.on = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = false })
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetTexture(Theme.bar)
    b.mark:SetSize(3, NAV_H - 10)
    b.mark:SetPoint("LEFT", 0, 0)
    b.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    b.wash = Theme:Plate(b, { radius = R.control, fill = C.tintSoft, ring = false, base = 1 })
    b.fs = Theme:Text(b, nil, C.inkSoft, "label")
    b.fs:SetPoint("LEFT", 28, 0)
    -- One line that ends before the switch.
    b.fs:SetWidth(NAV_W - 28 - 34)
    b.fs:SetJustifyH("LEFT")
    b.fs:SetWordWrap(false)
    b.fs:SetText(L(label))
    if icon then
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexture(MEDIA .. "nav-" .. icon .. ".tga")
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("LEFT", 8, 0)
    end
    local function paint()
        local ink = b.active and C.lite or (b.hover and C.inkHi or (b.muted and C.dimmer or C.inkSoft))
        b.on:SetShown(b.active and true or false)
        b.mark:SetShown(b.active and true or false)
        b.wash:SetShown(b.hover and not b.active or false)
        Theme:SetRole(b.fs, b.active and "labelBold" or "label", ink)
        if b.icon then b.icon:SetVertexColor(ink[1], ink[2], ink[3], 1) end
    end
    function b:SetActive(v) self.active = v and true or false paint() end
    function b:SetMuted(v) self.muted = v and true or false paint() end
    b:SetScript("OnEnter", function(self) self.hover = true paint() end)
    b:SetScript("OnLeave", function(self) self.hover = false paint() end)
    b:SetScript("OnClick", function() showPage(key) end)
    paint()
    return b
end

-- The switch at the right end of a sidebar row: turns the page's part of BoroUI on and off.
local function navToggle(b, p)
    local t = CreateFrame("Button", nil, b)
    t:SetSize(24, 14)
    t:SetPoint("RIGHT", -6, 0)
    -- The same small switch as in the pages: a gold wash and a round knob while it is on.
    local off = Theme:Plate(t, { radius = R.control, fill = C.wellDeep, ring = C.ctlEdge, keepRing = true })
    local wash = Theme:Plate(t, { radius = R.control, fill = C.gold, alpha = 0.28, ring = false, base = 1 })
    local knob = CreateFrame("Frame", nil, t)
    knob:SetSize(10, 10)
    local dot = Theme:Plate(knob, { radius = R.control, round = true, fill = C.dimmer, ring = false })
    function t:Paint()
        local on = toggleOn(p)
        knob:ClearAllPoints()
        knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
        dot:SetFill(on and C.gold or C.dimmer)
        wash:SetShown(on)
        off:SetRing(on and C.gold or C.ctlEdge, on and 0.4 or nil)
        self.on = on
    end
    t:SetScript("OnClick", function()
        ns.UI.Edit(t, function()
            setToggle(p, not toggleOn(p))
            -- The open page shows its gate or its settings anew.
            showPage(current)
        end)
    end)
    t.undoLabel = L(p[2])
    toggleStart[p[1]] = toggleOn(p)
    t:Paint()
    b.toggle = t
    -- The name ends before the switch.
    b.fs:SetPoint("RIGHT", t, "LEFT", -4, 0)
    b.fs:SetJustifyH("LEFT")
    b.fs:SetWordWrap(false)
end

-- Sidebar head of a group: symbol, name in capitals, a sign that tells folded from open.
local function railButton(parent, group, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(NAV_W, NAV_H)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(MEDIA .. "nav-" .. group.icon .. ".tga")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", 8, 0)
    local fs = Theme:Text(b, Theme.fs.micro, C.dimmer, "labelBold")
    fs:SetPoint("LEFT", 28, 0)
    fs:SetText(Theme.Upper(L(group.name)))
    local sign = Theme:Text(b, nil, C.dimmer, "labelBold")
    sign:SetPoint("RIGHT", -8, 0)
    local function paint(hover)
        local c = hover and C.inkHi or C.dimmer
        icon:SetVertexColor(c[1], c[2], c[3], 1)
        fs:SetTextColor(c[1], c[2], c[3])
    end
    function b:SetFolded(v) sign:SetText(v and "+" or "–") end
    b:SetScript("OnEnter", function() paint(true) end)
    b:SetScript("OnLeave", function() paint(false) end)
    b:SetScript("OnClick", onClick)
    b.icon, b.sign = icon, sign
    b:SetFolded(false)
    paint(false)
    return b
end

local function build()
    local UI = ns.UI
    frame = CreateFrame("Frame", "BorometerSettings", UIParent)
    frame:SetScale(ns.ElementScale and ns.ElementScale("settings") or 1)
    -- Above Edit Mode's panel and the move handles.
    frame:SetFrameStrata("FULLSCREEN")
    -- Not clamped: clamping held the scrolled content still at larger UI scales.
    frame:SetClampedToScreen(false)
    frame:EnableMouse(true)
    frame:Hide()
    frame:SetScript("OnHide", function()
        local OF = ns.OwnFramesModule
        if OF and OF.IsPreview and OF.IsPreview() then OF.SetPreview(false) end
    end)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BorometerSettings") end
    -- Ground: pitch.
    Theme:Plate(frame, { radius = R.surface, fill = C.pitch, ring = C.hairStrong, keepRing = true, lit = true })

    -- Size, place and dragging.
    ns.SettingsWindow.Setup(frame)
    ns.SettingsWindow.Place(false)

    -- Content surface.
    local surface = CreateFrame("Frame", nil, frame)
    surface:SetPoint("TOPLEFT", frame, "TOPLEFT", RAIL, -TITLE)
    surface:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -GAP, STATUS)
    surface:SetFrameLevel(frame:GetFrameLevel() + 1)
    Theme:Plate(surface, { radius = R.surface, grad = Theme.grad.lift1, ring = false })
    Settings.surface = surface

    -- `over` carries everything drawn above the surface; it takes no mouse.
    local over = CreateFrame("Frame", nil, frame)
    over:SetAllPoints(frame)
    over:SetFrameLevel(frame:GetFrameLevel() + 3)

    reloadButton = Settings.BuildBar(frame, over, buildSearch, STATUS, TITLE)

    -- Surface head: page title and hint.
    title = Theme:Display(over, "section", C.text)
    Theme:SetRole(title, "section", C.text, Theme.fs.xl)
    title:SetPoint("TOPLEFT", surface, "TOPLEFT", PAD, -11)
    hint = Theme:Text(over, nil, C.dim, "hint")
    hint:SetPoint("TOPLEFT", surface, "TOPLEFT", PAD, -41)
    hint:SetPoint("RIGHT", surface, "RIGHT", -PAD, 0)
    hint:SetJustifyH("LEFT")

    -- Sidebar: every group with its pages as a list. A click on a group's name folds it; a group
    -- with one page (the overview) is that page alone.
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", GAP, -TITLE)
    bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", RAIL - GAP, STATUS)
    bar:SetFrameLevel(frame:GetFrameLevel() + 3)
    Theme:Plate(bar, { radius = R.surface, fill = C.comb, ring = false })
    Settings.bar = bar
    local rails, folded = {}, {}
    local function layoutBar()
        local y, lastSingle = -8, false
        for _, g in ipairs(GROUPS) do
            local single = #g.pages == 1
            -- Pages that stand alone follow each other closely.
            if single and lastSingle then y = y + 6 end
            lastSingle = single
            rails[g.name]:SetShown(not single)
            rails[g.name]:SetFolded(folded[g.name])
            if not single then
                rails[g.name]:ClearAllPoints()
                rails[g.name]:SetPoint("TOPLEFT", bar, "TOPLEFT", 6, y)
                y = y - NAV_H
            end
            for _, p in ipairs(g.pages) do
                local b = navs[p[1]] or over  -- a page under another has no line
                local open = b ~= over and (single or not folded[g.name])
                if b ~= over then b:SetShown(open) end
                if open then
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", bar, "TOPLEFT", 6, y)
                    y = y - NAV_H
                end
            end
            y = y - 4
        end
    end
    for _, g in ipairs(GROUPS) do
        rails[g.name] = railButton(bar, g, function()
            folded[g.name] = not folded[g.name] or nil
            layoutBar()
        end)
        for _, p in ipairs(g.pages) do
            if not p.under and not (p.hide and p.hide()) then
                navs[p[1]] = navButton(bar, p[2], p[1], #g.pages == 1 and g.icon or nil)
                if p.toggle then navToggle(navs[p[1]], p) end
            end
        end
    end
    Settings.rails, Settings.navs = rails, navs  -- tests
    -- The group of the open page is never folded.
    showGroup = function(name)
        folded[name] = nil
        layoutBar()
    end

    -- Scrolling body with a thin thumb.
    scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetFrameLevel(frame:GetFrameLevel() + 3)
    body = CreateFrame("Frame", nil, scroll)
    body:SetSize(CONTENT_W, 1)
    body:SetClampedToScreen(false)
    scroll:SetScrollChild(body)
    scroll:EnableMouseWheel(true)
    local thumb = over:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(Theme.bar)
    thumb:SetWidth(3)
    local t = C.thumb
    thumb:SetVertexColor(t[1], t[2], t[3], 1)
    local function placeThumb()
        local range = scroll:GetVerticalScrollRange() or 0
        local view = scroll:GetHeight() or 1
        thumb:SetShown(range > 1)
        if range <= 1 then return end
        local hgt = math.max(30, view * view / (view + range))
        -- A page that got shorter: the scroll goes back into its range.
        local cur = scroll:GetVerticalScroll() or 0
        if cur > range then
            cur = range
            scroll:SetVerticalScroll(cur)
        end
        local pos = cur / range * (view - hgt)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 10, -pos)
        thumb:SetHeight(hgt)
    end
    scroll:SetScript("OnMouseWheel", function(_, delta) Settings.Wheel(delta) end)
    scroll:SetScript("OnScrollRangeChanged", placeThumb)
    thumb:Hide()
end

-- Opens a page; area: an area of it.
function Settings:Open(key, area)
    local alias, moved
    key, alias, moved = resolve(key, area)
    if moved then area = alias else area = area or alias end
    if not frame then build() end
    frame:Show()
    showPage(key or current or "overview")
    local f = area and built[current]
    if f and f.SetArea then
        scroll:SetVerticalScroll(0)  -- first: a flat page may scroll on to a section
        f.SetArea(area)
    end
end

-- /boro <page> [area]: opens a page by its key, the area only if the page has it. An old key
-- (alias) opens the area it became.
function Settings.OpenPage(key, area)
    if type(key) ~= "string" or not page(key) then return false end
    if ALIASES[key] then
        Settings:Open(key)
        return true
    end
    local k, a, moved = resolve(key, area)
    if moved then key, area = k, a end
    Settings:Open(key)
    local f = built[current]
    if area and f and f.places and f.places[area] then
        f.SetArea(area)
    elseif area and f and f.SetArea and f.areas then
        for _, a in ipairs(f.areas) do
            if a.key == area then
                f.SetArea(area)
                scroll:SetVerticalScroll(0)
                break
            end
        end
    end
    return true
end

-- Page keys that /boro opens: all but those that are commands of their own.
function Settings.CommandKeys(taken)
    local out = {}
    for _, p in ipairs(PAGES) do
        if not p.header and not (taken and taken[p[1]]) then out[#out + 1] = p[1] end
    end
    return out
end

function Settings:Toggle(key)
    if frame and frame:IsShown() and (key == nil or resolve(key) == current) then
        frame:Hide()
        return
    end
    self:Open(key)
end

function Settings:IsShown() return frame and frame:IsShown() end

-- A page changed its height: the scroll body follows.
function Settings:Relayout(f)
    if not (body and f and built[current] == f) then return end
    local h = (f:GetHeight() or 0) - (f.embedded and not f.keepHead and 46 or 0) + (f.gateOffset or 0)
    body:SetHeight(math.max(1, h))
end

-- /boro settings debug: scroll state of the open page.
function Settings:Report()
    local P = ns.Debug.Print
    if not frame then P("Einstellungen: nicht gebaut.") return end
    local f = current and built[current]
    P(L("Seite %s: Bereich %.0f, gescrollt %.0f, Ansicht %.0f, Inhalt %.0f"):format(tostring(current),
        scroll:GetVerticalScrollRange() or -1, scroll:GetVerticalScroll() or -1, scroll:GetHeight() or -1,
        body:GetHeight() or -1))
    P(L("  Fenster oben %.0f, Inhalt oben %.0f, Seite oben %s, geklemmt: Fenster %s, Seite %s, Skala %.3f"):format(
        frame:GetTop() or -1, body:GetTop() or -1, f and f:GetTop() and ("%.0f"):format(f:GetTop()) or "-",
        tostring((frame:IsClampedToScreen())), tostring((f and f:IsClampedToScreen())), UIParent:GetScale()))
end
