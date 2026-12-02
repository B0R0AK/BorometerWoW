local _, ns = ...
local L = ns.L

-- The page "Fenster" (key "windows"; redesign 02.12.2026 like the pages of "Boroframes", wishes:
-- "dass jeder Button klar ist, was er macht" and "warum muss ich in mehreren Bereichen klicken"):
-- Blizzard's windows and those of other addons in BoroUI's look (Skins/Look.lua, Character.lua).
-- A head with the skins' main switch and a tile that opens a window to look at, then areas by the
-- thing edited: Aussehen (all windows, one window on its own, quest and character window),
-- Blizzards Fenster (which of Blizzard's windows get a skin: one switch with a sentence each, by
-- group, a filter, all on or off per group after a question), Andere Addons (the skins of other
-- addons and the windows added with /boro skin add). The page "Skins" of before is this page's
-- area "Blizzards Fenster" (Settings:Open("skins") opens it). The chat's and Edit Mode's skins
-- are switched on their own pages; the list leads there.
local P = {}
ns.WindowsPage = P

-- The fourth area, "Händler und Gespräch" (02.12.2026): the helpers at merchant, trainer, loot and
-- gossip windows (Modules/Npc, Options/NpcSection.lua). An area of its own and not a card under
-- "Aussehen": they are functions, not looks, and four cards more would bury the look settings.
P.AREAS = { { "look", "Aussehen" }, { "blizzard", "Blizzards Fenster" }, { "addons", "Andere Addons" },
    { "npc", "Händler und Gespräch" } }
P.area = "look"
P.window = nil   -- the window shown in "Ein Fenster eigens" (a name of Skin.WindowNames)
P.filter = ""    -- the filter of the skin lists (lower case)

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end
local function pt(v) return ("%s pt"):format(v) end

local BORDER = { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } }

-- Aussehen: the look of every skinned window, one window with values of its own, and the two
-- windows with settings of their own.
local function lookArea(s, f)
    local UI, Skin = ns.UI, ns.Skin
    local function applyLook() Skin.ApplyAllLooks() s.refresh() end

    s.section("Alle Fenster", "Fläche, Rand und Titel jedes Fensters mit BoroUI-Skin")
    s.row("Deckkraft", UI.Stepper(f, cfgGet("skinLook", "alpha"), cfgSet("skinLook", "alpha"), 0.3, 1, 0.05, pct, applyLook))
    s.row("Rahmenfarbe", UI.Choice(f, BORDER, cfgGet("skinLook", "border"), cfgSet("skinLook", "border"), applyLook))
    s.row("Titelgröße", UI.Stepper(f, cfgGet("skinLook", "titleSize"), cfgSet("skinLook", "titleSize"), 12, 24, 0.5, pt,
        applyLook))
    s.row("Kontrast", UI.Choice(f, { { "normal", "Normal" }, { "high", "Hoch" } },
        cfgGet("skinLook", "contrast"), cfgSet("skinLook", "contrast"), applyLook))
    s.note("„Hoch“ legt die Fenster auf den dunkelsten Grund und zieht den feinen Rand kräftiger nach.")

    -- One window on its own: values of its own over those of "Alle Fenster".
    s.section("Ein Fenster eigens", "Deckkraft, Rand und Titel nur für ein Fenster")
    local function names() return Skin.WindowNames() end
    local function current()
        local list = names()
        for _, n in ipairs(list) do if n == P.window then return n end end
        P.window = list[1]
        return P.window
    end
    local function own(create)
        local n = current()
        if not n then return nil end
        local per = ns.Config:Get("skinLook").per
        if create and not per[n] then per[n] = {} end
        return per[n]
    end
    local function get(key)
        return function()
            local n = current()
            if n then return Skin.LookValue(n, key) end
            return ns.Config:Get("skinLook")[key]
        end
    end
    local function set(key) return function(v) local o = own(true) if o then o[key] = v end end end
    s.row("Fenster", UI.Dropdown(f, 240, function()
        local out = {}
        for _, n in ipairs(names()) do
            out[#out + 1] = { n, ns.SkinLabels and ns.SkinLabels:Get(n) or n }
        end
        if #out == 0 then out[1] = { "-", "(noch kein Fenster offen gewesen)" } end
        return out
    end, function() return current() or "-" end, function(v) if v ~= "-" then P.window = v end end,
        function() s.refresh() end))
    s.row("Deckkraft", UI.Stepper(f, get("alpha"), set("alpha"), 0.3, 1, 0.05, pct, applyLook))
    s.row("Rahmenfarbe", UI.Choice(f, BORDER, get("border"), set("border"), applyLook))
    s.row("Titelgröße", UI.Stepper(f, get("titleSize"), set("titleSize"), 12, 24, 0.5, pt, applyLook))
    s.action("Eigene Werte löschen", 170, "Das Fenster folgt wieder „Alle Fenster“", function()
        local n = current()
        if n then ns.Config:Get("skinLook").per[n] = nil end
        applyLook()
    end)
    local state = s.note("")
    function state:Refresh()
        local n = current()
        if not n then
            self:SetText(L("Die Liste zeigt die Fenster, die seit dem Laden einmal offen waren."))
        elseif own(false) then
            self:SetText(L("Dieses Fenster hat eigene Werte."))
        else
            self:SetText(L("Dieses Fenster folgt „Alle Fenster“; eine Änderung hier gibt ihm eigene Werte."))
        end
    end
    s.watch(state)

    s.section("Quest- und Gesprächsfenster", "Questtext, Gespräche mit NPCs, Bücher und Briefe")
    s.check("Dunkel mit heller Schrift (statt Pergament)", cfgGet("skinLook", "questDark"), cfgSet("skinLook", "questDark"),
        function() Skin.ApplyQuestDark() end)
    s.check("BoroUI-Schrift in Questtexten (Ausschalten wirkt nach dem Neuladen)", cfgGet("skinLook", "questFont"),
        cfgSet("skinLook", "questFont"), function() Skin.ApplyQuestFonts() end)
    s.note("Nutzt Blizzards Barrierefreiheits-Einstellung „Questtext-Kontrast“; ausgeschaltet kehrt dein alter Wert zurück. "
        .. "Fenster, die schon offen waren, zeigen den Hintergrund nach dem Neuladen richtig.")

    -- The card "Charakterfenster": Options/CharacterSection.lua.
    ns.CharacterOptions.Build(s, f)
end

-- The skins of one group as a list in two columns: a switch with its sentence under it, or for a
-- skin switched on its own page the name, the sentence and a button to that page. The list hides
-- the skins that do not match the filter (DynHeight: the card follows on the next relayout).
local ROW, GAP_X = 40, 16
local function matches(sk)
    local q = P.filter
    if q == "" then return true end
    for _, t in ipairs({ L(sk.label), L(sk.sentence or ""), sk.name }) do
        if t:lower():find(q, 1, true) then return true end
    end
    return false
end

local function skinList(s, f, list)
    local UI, Theme, SP = ns.UI, ns.Theme, ns.SkinsPanel
    local C = Theme.color
    local grid = CreateFrame("Frame", nil, f)
    local colW = math.floor((s.inner - GAP_X) / 2)
    grid:SetSize(s.inner, ROW)
    local cells = {}
    for _, sk in ipairs(list) do
        local cell = CreateFrame("Frame", nil, grid)
        cell:SetSize(colW, ROW)
        local obj
        if sk.page then
            local name = Theme:Text(cell, nil, C.text, "label")
            name:SetPoint("TOPLEFT", 22, -4)
            name:SetText(L(sk.label))
            obj = UI.Button(cell, "Seite öffnen", 110, function() ns.Settings:Open(sk.page) end)
            obj:SetPoint("TOPRIGHT", cell, "TOPRIGHT", 0, -2)
            name:SetPoint("RIGHT", obj, "LEFT", -8, 0)
            name:SetJustifyH("LEFT")
            name:SetWordWrap(false)
        else
            local nm = sk.name
            obj = UI.Check(cell, colW, sk.label, function() return ns.Skin:IsEnabled(nm) end,
                function(v) ns.Skin:SetEnabled(nm, v) end, function() s.refresh() end)
            obj:SetPoint("TOPLEFT", 0, 0)
            obj.Refresh0 = obj.Refresh
            function obj:Refresh() self:Refresh0(SP.Pending(nm) and "nach /reload" or nil) end
            obj.skin = nm
        end
        local d = Theme:Text(cell, nil, C.dimmer, "hint")
        d:SetPoint("TOPLEFT", 22, -24)
        d:SetWidth(colW - 22)
        d:SetJustifyH("LEFT")
        d:SetWordWrap(false)
        d:SetText(L(sk.sentence or ""))
        cell.skin, cell.obj, cell.sentence = sk, obj, d
        cells[#cells + 1] = cell
        s.search(sk.label, obj, sk.sentence)
    end
    local none = Theme:Text(grid, nil, C.dimmer, "hint")
    none:SetPoint("TOPLEFT", 0, -2)
    none:SetText(L("Kein Fenster dieser Gruppe passt zum Filter."))
    local height = ROW
    function grid.Filter()
        local n = 0
        for _, cell in ipairs(cells) do
            local show = matches(cell.skin)
            cell:SetShown(show)
            if show then
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT", grid, "TOPLEFT", (n % 2) * (colW + GAP_X), -math.floor(n / 2) * ROW)
                n = n + 1
            end
        end
        none:SetShown(n == 0)
        height = n == 0 and 22 or math.ceil(n / 2) * ROW
        grid:SetHeight(height)
        grid.matches = n
    end
    function grid:DynHeight() return height end
    function grid:Refresh() for _, cell in ipairs(cells) do if cell.obj.Refresh then cell.obj:Refresh() end end end
    grid.cells = cells  -- tests
    grid.Filter()
    local full = height
    if P.filter ~= "" then
        -- Built while filtered (the search index builds pages hidden): the room is the whole list.
        local q = P.filter
        P.filter = ""
        grid.Filter()
        full = height
        P.filter = q
        grid.Filter()
    end
    return grid, full
end

-- A group of skins as a card: all on or all off (after a question), how many are on, the list.
local function skinGroup(s, f, g, lists)
    local UI, Theme, SP, K = ns.UI, ns.Theme, ns.SkinsPanel, ns.DesignKit
    local C = Theme.color
    local switchable = {}
    for _, sk in ipairs(g.skins) do if not sk.page then switchable[#switchable + 1] = sk.name end end
    s.section(g.title, nil)
    if #switchable > 1 then
        local bar = CreateFrame("Frame", nil, f)
        bar:SetSize(s.inner, 26)
        local function both(state, label)
            local b
            b = UI.Button(bar, label, 96, function()
                if b.confirm.Click() then return end
                b.confirm.Arm(L(state and "Wirklich alle %d an?" or "Wirklich alle %d aus?"):format(#switchable),
                    function() SP:SetAll(state, switchable) s.refresh() end)
            end)
            b.confirm = K.Confirm(b, label, 6)
            return b
        end
        bar.on = both(true, "Alle an")
        bar.on:SetPoint("LEFT", 0, 0)
        bar.off = both(false, "Alle aus")
        bar.off:SetPoint("LEFT", bar.on, "RIGHT", 8, 0)
        bar.count = Theme:Text(bar, nil, C.dim, "hint")
        bar.count:SetPoint("LEFT", bar.off, "RIGHT", 14, 0)
        function bar:Refresh()
            local on = 0
            for _, n in ipairs(switchable) do if ns.Skin:IsEnabled(n) then on = on + 1 end end
            self.count:SetText(L("%d von %d an"):format(on, #switchable))
        end
        s.custom(bar, 36)
        g.bar = bar
    end
    local grid, full = skinList(s, f, g.skins)
    s.custom(grid, full)
    lists[#lists + 1] = grid
    g.grid = grid
end

-- Windows added with /boro skin add: each with a button that forgets it.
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

-- Blizzards Fenster and Andere Addons: the skin lists.
local function skinAreas(s, f)
    local UI, Theme, SP = ns.UI, ns.Theme, ns.SkinsPanel
    local C = Theme.color
    local lists = {}
    local groups = SP.Grouped()
    local byTitle = {}
    for _, g in ipairs(groups) do byTitle[g.title] = g end
    P.groups = groups  -- tests

    s.area("blizzard", "Blizzards Fenster")
    s.bare()
    local top = CreateFrame("Frame", nil, f)
    top:SetSize(s.inner, 30)
    local filter = UI.Input(top, 260, "Fenster filtern")
    filter:SetPoint("LEFT", 0, 0)
    local reload = UI.Button(top, "Neu laden", 120, ReloadUI)
    reload:SetPoint("RIGHT", top, "RIGHT", 0, 0)
    local state = Theme:Text(top, nil, C.dimmer, "hint")
    state:SetPoint("RIGHT", reload, "LEFT", -12, 0)
    state:SetPoint("LEFT", filter, "RIGHT", 14, 0)
    state:SetJustifyH("RIGHT")
    function top:Refresh()
        -- "Neu laden" glows only when there is something to reload: the page's one hot button.
        local pending = SP.AnyPending()
        reload:SetHot(pending)
        state:SetText(L(pending and "Änderungen warten auf /reload" or "Alles wirkt schon"))
    end
    s.custom(top, 38)
    s.note("Skins lassen sich nicht im laufenden Spiel zurücknehmen: Änderungen wirken nach /reload.")
    P.filterBox, P.reload = filter, reload  -- tests
    local function apply()
        P.filter = (filter:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        for _, grid in ipairs(lists) do grid.Filter() end
        if f.Relayout then f.Relayout() end
    end
    filter:HookScript("OnTextChanged", apply)
    P.ClearFilter = function()
        if P.filter == "" then return end
        filter:SetText("")
        apply()
    end
    for _, g in ipairs(groups) do
        if g.title ~= "Addons" and g.title ~= "Weitere" then skinGroup(s, f, g, lists) end
    end

    s.area("addons", "Andere Addons")
    if byTitle.Addons then skinGroup(s, f, byTitle.Addons, lists) end
    if ns.ForeverWispTheme and C_AddOns.IsAddOnLoaded("ForeverWisp") then ns.ForeverWispTheme.Options(s, f) end
    s.section("Eigene Fenster", "Fenster anderer Addons, die BoroUI nicht kennt")
    s.note("Maus über das Fenster halten und /boro skin add eingeben: das Fenster bekommt den BoroUI-Skin, "
        .. "auch nach dem Neuladen. Vergessen wirkt nach /reload.")
    s.custom(customList(s, f), 22)
    if byTitle.Weitere then skinGroup(s, f, byTitle.Weitere, lists) end
end

function P.Build()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "windows", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Fenster im BoroUI-Look",
            get = function() return ns.Config:IsModuleEnabled("Skins") end,
            set = function(v) ns.Config:SetModuleEnabled("Skins", v) end,
            hint = "Alle Skins auf einmal: Blizzards Fenster und die unterstützter Addons in BoroUIs Aussehen. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "open", "Charakterfenster öffnen", "Das Aussehen gleich an einem Fenster ansehen",
                function()
                    Head.CloseSettings()
                    if ToggleCharacter then ns.Combat:Defer(ToggleCharacter, "PaperDollFrame") end
                end },
        },
    })
    s.area("look", "Aussehen")
    lookArea(s, f)
    skinAreas(s, f)
    s.area("npc", "Händler und Gespräch")
    ns.NpcOptions.Build(s, f)
    local done = Head.Finish(s, f, P.area)
    -- The search and another area show the whole list again.
    local reveal, onArea = f.RevealObj, f.onArea
    function f.RevealObj(obj)
        if P.ClearFilter then P.ClearFilter() end
        reveal(obj)
    end
    f.onArea = function(k)
        if P.ClearFilter then P.ClearFilter() end
        onArea(k)
    end
    return done
end
