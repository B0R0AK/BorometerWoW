local ns = BoroUI_NS
local L = ns.L

-- Settings page "Blizzards Fenster", a flat page: look of all windows, then a table of switches per
-- group of Blizzard's windows and for other addons. Merchants and gossip: ComfortPage.lua.
local P = {}
ns.WindowsPage = P

P.filter = ""    -- the filter of the skin lists (lower case)

local function look() return ns.Config:Get("skinLook") end
local function cfgGet(key) return function() return look()[key] end end
local function cfgSet(key) return function(v) look()[key] = v end end

local BORDER = { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } }

local function lookSections(s, f)
    local UI, Skin = ns.UI, ns.Skin
    s.area("look", "Aussehen")
    s.section("Alle Fenster", "Fläche, Rand und Titel jedes Fensters mit BoroUI-Skin")
    s.row("Deckkraft", UI.Stepper(f, cfgGet("alpha"), cfgSet("alpha"), 0.3, 1, 0.05, ns.Theme.Pct, Skin.ApplyAllLooks))
    s.also("Alle Blizzard-Fenster")
    s.row("Rand", UI.Choice(f, BORDER, cfgGet("border"), cfgSet("border"), Skin.ApplyAllLooks))
    s.check("Qualität als Strich unter dem Symbol", cfgGet("qualityStroke"), cfgSet("qualityStroke"))
    s.reload()
    s.also("Gegenstände: Qualität als Strich unter dem Symbol (statt farbigem Rand; wirkt nach /reload)")
    s.note("Statt des farbigen Rands, in Taschen, Bank, Händler, Post und Beute")
    -- Only old profiles hold values per window; such a window does not follow this page until they are cleared.
    if next(look().per) then
        s.needs(function() return next(look().per) ~= nil end)
        s.action("Eigene Werte löschen", 170, "Fenster mit eigener Deckkraft, eigenem Rand oder Titel folgen wieder dieser Seite",
            function()
                wipe(look().per)
                Skin.ApplyAllLooks()
                s.refresh()
            end)
    end

    s.section("Quest- und Gesprächsfenster", "Questtext, Gespräche mit NPCs, Bücher und Briefe")
    s.check("Dunkel mit heller Schrift", cfgGet("questDark"), cfgSet("questDark"), function() Skin.ApplyQuestDark() end)
    s.also("Dunkel mit heller Schrift (statt Pergament)")
    s.note("Statt Pergament. Nutzt Blizzards Barrierefreiheits-Einstellung „Questtext-Kontrast“; ausgeschaltet kehrt dein alter "
        .. "Wert zurück. Fenster, die schon offen waren, zeigen den Hintergrund nach /reload richtig.")
    s.check("BoroUI-Schrift in Questtexten", cfgGet("questFont"), cfgSet("questFont"), function() Skin.ApplyQuestFonts() end)
    s.reload()
    s.also("BoroUI-Schrift in Questtexten (Ausschalten wirkt nach /reload)")
end

local BAR, ROW, GAP_X, WIDEST = 32, 28, 16, 700
local function matches(sk)
    local q = P.filter
    if q == "" then return true end
    for _, t in ipairs({ L(sk.label), L(sk.sentence or ""), sk.name }) do
        if t:lower():find(q, 1, true) then return true end
    end
    return false
end

-- One skin: its switch, or a button to the page that has it.
local function skinCell(s, grid, sk)
    local UI, Theme, SP = ns.UI, ns.Theme, ns.SkinsPanel
    local cell = CreateFrame("Frame", nil, grid)
    cell:SetHeight(ROW)
    cell.isTile = true  -- the search lights up the line
    cell.band = cell:CreateTexture(nil, "BACKGROUND")
    cell.band:SetTexture(Theme.bar)
    cell.band:SetAllPoints(cell)
    cell.band:SetVertexColor(1, 1, 1, 0.035)
    local obj, target
    if sk.page then
        local name = Theme:Text(cell, nil, Theme.color.text, "label")
        name:SetPoint("LEFT", 26, 0)
        name:SetText(L(sk.label))
        obj = UI.Button(cell, "Seite öffnen", 100, function() ns.Settings:Open(sk.page, sk.area) end)
        obj:SetPoint("RIGHT", -4, 0)
        name:SetPoint("RIGHT", obj, "LEFT", -8, 0)
        name:SetJustifyH("LEFT")
        name:SetWordWrap(false)
        obj.undoLabel = L(sk.label)
        target = obj
    else
        local nm = sk.name
        obj = UI.Check(cell, 200, sk.label, function() return ns.Skin:IsEnabled(nm) end,
            function(v) ns.Skin:SetEnabled(nm, v) end, function() s.refresh() end)
        obj:SetPoint("LEFT", 4, 0)
        obj:SetPoint("RIGHT", -4, 0)
        obj.Refresh0 = obj.Refresh
        -- Another addon's skin without that addon: greyed out, its stored value kept.
        function obj:Refresh()
            local missing = SP.AddonMissing(sk.addon)
            self:SetEnabled(not missing)
            self:Refresh0(missing and "Addon nicht geladen" or (SP.Pending(nm) and "nach /reload" or nil))
        end
        obj.skin = nm
        target = obj
    end
    cell.tip = L(sk.sentence or "")
    target:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(L(sk.label))
        Theme:TipLine(GameTooltip, cell.tip, true)
        GameTooltip:Show()
    end)
    target:HookScript("OnLeave", function() GameTooltip:Hide() end)
    cell.skin, cell.obj = sk, obj
    return cell
end

-- The table of one group: all or none (after a question), how many are on, the switches in two columns.
local function skinTable(s, f, g)
    local UI, Theme, SP, K = ns.UI, ns.Theme, ns.SkinsPanel, ns.DesignKit
    local C = Theme.color
    local switchable = {}
    for _, sk in ipairs(g.skins) do if not sk.page then switchable[#switchable + 1] = sk.name end end
    local grid = CreateFrame("Frame", nil, f)
    grid.minWidth = 260
    local top = #switchable > 1 and BAR or 0
    if top > 0 then
        local bar = CreateFrame("Frame", nil, grid)
        bar:SetPoint("TOPLEFT", 0, 0)
        bar:SetPoint("RIGHT", grid, "RIGHT", 0, 0)
        bar:SetHeight(26)
        -- Skins of addons that are not loaded stay as they are.
        function bar.loadable()
            local out = {}
            for _, sk in ipairs(g.skins) do
                if not sk.page and not SP.AddonMissing(sk.addon) then out[#out + 1] = sk.name end
            end
            return out
        end
        local function both(state, label)
            local b
            b = UI.Button(bar, label, 96, function()
                if b.confirm.Click() then return end
                local list = bar.loadable()
                b.confirm.Arm(L(state and "Wirklich alle %d an?" or "Wirklich alle %d aus?"):format(#list),
                    function() SP:SetAll(state, list) s.refresh() end)
            end)
            b.confirm = K.Confirm(b, label, 6)
            b.undoLabel = L(g.title) .. ": " .. L(label)
            return b
        end
        bar.on = both(true, "Alle")
        bar.on:SetPoint("LEFT", 0, 0)
        bar.off = both(false, "Keine")
        bar.off:SetPoint("LEFT", bar.on, "RIGHT", 6, 0)
        bar.count = Theme:Text(bar, nil, C.dim, "hint")
        bar.count:SetPoint("LEFT", bar.off, "RIGHT", 12, 0)
        function bar:Refresh()
            local on = 0
            for _, n in ipairs(switchable) do if ns.Skin:IsEnabled(n) then on = on + 1 end end
            self.count:SetText(L("%d von %d an"):format(on, #switchable))
        end
        g.bar = bar
    end
    local cells = {}
    for i, sk in ipairs(g.skins) do cells[i] = skinCell(s, grid, sk) end
    local none = Theme:Text(grid, nil, C.dimmer, "hint")
    none:SetPoint("TOPLEFT", 0, -top - 2)
    none:SetText(L("Kein Fenster dieser Gruppe passt zum Filter."))
    local width, height = s.inner, ROW
    function grid.Filter()
        local cols = width >= 440 and 2 or 1
        local colW = math.floor((width - (cols - 1) * GAP_X) / cols)
        local n = 0
        for _, cell in ipairs(cells) do
            local show = matches(cell.skin)
            cell:SetShown(show)
            if show then
                local line = math.floor(n / cols)
                cell:SetWidth(colW)
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT", grid, "TOPLEFT", (n % cols) * (colW + GAP_X), -top - line * ROW)
                cell.band:SetShown(line % 2 == 0)
                n = n + 1
            end
        end
        none:SetShown(n == 0)
        height = top + (n == 0 and 22 or math.ceil(n / cols) * ROW) + 4
        grid:SetSize(width, height)
        grid.matches = n
    end
    function grid:FitWidth(w)
        width = math.min(w, WIDEST)
        self.Filter()
    end
    function grid:DynHeight() return height end
    function grid:Refresh()
        if g.bar then g.bar:Refresh() end
        for _, cell in ipairs(cells) do if cell.obj.Refresh then cell.obj:Refresh() end end
    end
    -- All switches as one value: marked when changed, put back together.
    if #switchable > 0 then
        grid.source = {
            get = function()
                local out = {}
                for i, n in ipairs(switchable) do out[i] = ns.Skin:IsEnabled(n) and true or false end
                return out
            end,
            set = function(list)
                for i, n in ipairs(switchable) do
                    if ns.Skin:IsEnabled(n) ~= list[i] then ns.Skin:SetEnabled(n, list[i]) end
                end
            end,
        }
    end
    grid.cells = cells
    grid.Filter()
    s.custom(grid, height)
    -- The search finds each line, the undo knows where it stands.
    local at = grid.flatCell
    for _, cell in ipairs(cells) do
        local obj = cell.obj
        obj.flatCell, obj.flatRow, obj.undoSec = at, cell, at.sec
        f.items[#f.items + 1] = { obj = obj, sec = at.sec, cell = at, x = 0, y = 0 }
        s.search(cell.skin.label, obj, cell.skin.sentence)
    end
    g.grid = grid
    return grid
end

-- Windows added with /boro skin add, each with a button that forgets it.
local function customList(s, f)
    local UI, Theme = ns.UI, ns.Theme
    local C = Theme.color
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, 22)
    local rows, height = {}, 22
    local none = Theme:Text(box, nil, C.dimmer, "hint")
    none:SetPoint("TOPLEFT", 0, -2)
    none:SetText(L("Noch keine eigenen Fenster."))
    function box:DynHeight() return height end
    function box:Refresh()
        local names = {}
        for n in pairs(ns.Config:Get("customSkins").names) do names[#names + 1] = n end
        table.sort(names)
        for i, n in ipairs(names) do
            local r = rows[i]
            if not r then
                r = CreateFrame("Frame", nil, box)
                r:SetSize(s.inner, 28)
                r:SetPoint("TOPLEFT", 0, -(i - 1) * 30)
                r.name = Theme:Text(r, nil, C.text, "label")
                r.name:SetPoint("LEFT", 0, 0)
                r.forget = UI.Button(r, "Vergessen", 110, function()
                    ns.Skin.RemoveCustom(r.key)
                    box:Refresh()
                end)
                r.forget:SetPoint("RIGHT", 0, 0)
                rows[i] = r
            end
            r.key = n
            r.name:SetText(n)
            r:Show()
        end
        for i = #names + 1, #rows do rows[i]:Hide() end
        none:SetShown(#names == 0)
        local h = #names == 0 and 22 or #names * 30
        if h ~= height then
            height = h
            if f.Relayout then f.Relayout() end
        end
    end
    box.rows = rows  -- tests
    return box
end

-- Filter and reload button above the tables.
local function filterBar(s, f, lists)
    local UI, Theme, SP = ns.UI, ns.Theme, ns.SkinsPanel
    local top = CreateFrame("Frame", nil, f)
    top:SetSize(s.inner, 30)
    local filter = UI.Input(top, 220, "Fenster filtern")
    filter:SetPoint("LEFT", 0, 0)
    local reload = UI.Button(top, "Neu laden", 100, ReloadUI)
    reload:SetPoint("RIGHT", top, "RIGHT", 0, 0)
    local state = Theme:Text(top, nil, Theme.color.dimmer, "hint")
    state:SetPoint("RIGHT", reload, "LEFT", -12, 0)
    state:SetPoint("LEFT", filter, "RIGHT", 14, 0)
    state:SetJustifyH("RIGHT")
    function top:Refresh()
        -- Hot only while a change waits.
        local pending = SP.AnyPending()
        reload:SetHot(pending)
        state:SetText(L(pending and "Änderungen warten auf /reload" or "Alles wirkt schon"))
    end
    s.custom(top, 34)
    P.filterBox, P.reload = filter, reload  -- tests
    local function apply()
        P.filter = (filter:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        for _, grid in ipairs(lists) do grid.Filter() end
        f.Relayout()
    end
    filter:HookScript("OnTextChanged", apply)
    P.ClearFilter = function()
        if P.filter == "" then return end
        filter:SetText("")
        apply()
    end
end

-- The tables.
local function skinSections(s, f)
    local lists, byTitle = {}, {}
    P.filter = ""
    P.groups = ns.SkinsPanel.Grouped()
    for _, g in ipairs(P.groups) do byTitle[g.title] = g end
    local function group(g, title)
        s.section(title or g.title)
        lists[#lists + 1] = skinTable(s, f, g)
    end

    s.area("blizzard", "Blizzards Fenster")
    s.section("Einzelne Fenster", "Welche Fenster den BoroUI-Skin tragen; Änderungen wirken nach /reload")
    filterBar(s, f, lists)
    for _, g in ipairs(P.groups) do
        if g.title ~= "Addons" and g.title ~= "Weitere" then group(g) end
    end

    s.area("addons", "Andere Addons")
    if byTitle.Addons then group(byTitle.Addons, "Andere Addons") end
    if C_AddOns.IsAddOnLoaded("Baganator") then
        s.check("Baganator: im Titel nur den Vornamen zeigen", function() return ns.Config:Get("baganator").firstName end,
            function(v) ns.Config:Get("baganator").firstName = v and true or false end)
        s.note("Aus „Anna Bell“ wird „Anna“. Wirkt beim nächsten Öffnen der Taschen.")
    end
    if ns.ForeverWispTheme and C_AddOns.IsAddOnLoaded("ForeverWisp") then ns.ForeverWispTheme.Options(s, f) end
    s.section("Eigene Fenster", "Fenster anderer Addons, die BoroUI nicht kennt")
    s.custom(customList(s, f), 22)
    s.note("Maus über das Fenster halten und /boro skin add eingeben: das Fenster bekommt den BoroUI-Skin, "
        .. "auch nach dem Neuladen. Vergessen wirkt nach /reload.")
    if byTitle.Weitere then group(byTitle.Weitere) end
end

function P.Build()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    lookSections(s, f)
    skinSections(s, f)
    ns.FlatHead.Attach(s, f, {
        title = "Blizzards Fenster",
        switch = { label = "Fenster mit BoroUI-Skin", reload = true,
            get = function() return ns.Config:IsModuleEnabled("Skins") end,
            set = function(v) ns.Config:SetModuleEnabled("Skins", v) end, onChange = ns.Settings.RefreshNav,
            hint = "Alle Skins auf einmal: Blizzards Fenster und die unterstützter Addons. Ein- und Ausschalten wirkt nach /reload." },
        buttons = { { "open", "Im Spiel zeigen", 110, function()
            ns.PageHead.CloseSettings()
            if ToggleCharacter then ns.Combat:Defer(ToggleCharacter, "PaperDollFrame") end
        end, "Öffnet das Charakterfenster: das Aussehen gleich an einem Fenster ansehen" } },
    })
    -- The search and a jump to another part show the whole list again.
    for _, name in ipairs({ "RevealObj", "SetArea" }) do
        local fn = f[name]
        f[name] = function(what)
            P.ClearFilter()
            fn(what)
        end
    end
    return s.finish()
end
