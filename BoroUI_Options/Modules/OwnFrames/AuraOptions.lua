local ns = BoroUI_NS
local L = ns.L

-- Settings cards of the aura elements (group, raid, bosses); same entries as the designer.
local OF = ns.OwnFramesModule

local px = ns.Theme.Px
local function upTo(v)
    if v <= 0 then return L("Aus") end
    return v >= 60 and ("%d\194\160min"):format(math.floor(v / 60 + 0.5)) or ("%d\194\160s"):format(v)
end

-- Listeners of a change to an aura entry.
local listeners = {}
function OF.OnAuraChanged(owner, fn) listeners[owner] = fn end
function OF.AuraChanged(from)
    for owner, fn in pairs(listeners) do
        if owner ~= from then ns.Debug.Guard("AuraOptions", fn) end
    end
end

-- The filters of one aura kind as a list: a switch and a plain sentence per filter, suggestions
-- on top, and a line that says what shows now. entry(make): the aura entry; presets: false = none.
-- Beside each filter a second switch "Ausblenden": its auras stay out of the whole block.
local ROW_H, HIDE_W = 40, 120
OF.AURA_HIDE_HELP = "„Ausblenden“ nimmt die Auren eines Filters aus dem ganzen Block, egal was sonst gezeigt wird."
local NO_HIDE = "Blizzard kann diesen Filter nicht umkehren, deshalb lässt er sich nicht ausblenden."

-- Stores one filter as hidden or not; a hidden filter is not shown as well.
function OF.SetAuraHidden(kind, e, name, on)
    local set, hide = OF.AuraFilterSet(kind, e), OF.AuraHiddenSet(e)
    set[name], hide[name] = nil, on or nil
    if not next(set) then set = { all = true } end
    OF.SetAuraFilters(kind, e, set, hide)
end
-- "A + B without C": what an entry shows, in the words of the list.
function OF.AuraShownText(kind, e)
    local labelOf, names, out = {}, {}, {}
    for _, choice in ipairs(OF.AURA_FILTERS[kind]) do labelOf[choice[1]] = L(choice[2]) end
    for _, name in ipairs(OF.AuraFilterList(kind, e)) do names[#names + 1] = labelOf[name] end
    for _, name in ipairs(OF.AuraHiddenList(kind, e)) do
        if OF.AuraCanHide(kind, name) then out[#out + 1] = labelOf[name] end
    end
    local text = table.concat(names, " + ")
    if #out > 0 then text = L("%s ohne %s"):format(text, table.concat(out, ", ")) end
    return text
end
function OF.AuraFilterPicker(parent, width, kind, entry, apply, presets)
    local UI, Theme, C = ns.UI, ns.Theme, ns.Theme.color
    local filters, help = OF.AURA_FILTERS[kind], OF.AURA_FILTER_HELP[kind]
    local labelOf = {}
    for _, choice in ipairs(filters) do labelOf[choice[1]] = L(choice[2]) end
    local box = CreateFrame("Frame", nil, parent)
    local function store(set, hide)
        OF.SetAuraFilters(kind, entry(true), set, hide)
        apply()
    end
    local y = 0
    box.presets = {}
    if presets ~= false then
        local cap = Theme:Text(box, nil, C.dim, "label")
        cap:SetPoint("TOPLEFT", 0, -5)
        cap:SetText(L("Vorschlag"))
        local x = 80
        for _, p in ipairs(presets or OF.AURA_PRESETS[kind]) do
            local b = UI.Button(box, p[1], 124, function()
                local set = {}
                for _, name in ipairs(p[2]) do set[name] = true end
                -- A suggestion is a whole choice: nothing stays hidden.
                store(set, {})
            end)
            b:SetPoint("TOPLEFT", x, 0)
            box.presets[#box.presets + 1] = b
            x = x + 130
        end
        y = -32
    end
    -- What shows now, in the words of the list.
    local now = Theme:Text(box, nil, C.text, "label")
    now:SetPoint("TOPLEFT", 0, y - 2)
    now:SetWidth(width)
    now:SetJustifyH("LEFT")
    now:SetWordWrap(false)
    box.now = now
    y = y - 26
    box.rows = {}
    for _, choice in ipairs(filters) do
        local name = choice[1]
        local row = UI.Check(box, name == "all" and width or width - HIDE_W - 8, choice[2], function() return OF.AuraFilterSet(kind, entry())[name] == true end,
            function(on)
                -- "Alle" stands alone; the last filter switched off leaves "Alle".
                local set = name == "all" and {} or OF.AuraFilterSet(kind, entry())
                set.all = nil
                set[name] = on or nil
                if name == "all" or not next(set) then set = { all = true } end
                store(set)
            end)
        row:SetPoint("TOPLEFT", 0, y)
        local hint = Theme:Text(box, nil, C.dimmer, "hint")
        hint:SetPoint("TOPLEFT", 34, y - 21)
        hint:SetWidth(width - 34)
        hint:SetJustifyH("LEFT")
        hint:SetWordWrap(false)
        hint:SetText(L(help[name]))
        row.hint, row.key, row.german = hint, name, choice[2]
        box.rows[#box.rows + 1] = row
        if name ~= "all" then
            local hide = UI.Check(box, HIDE_W, "Ausblenden", function() return OF.AuraHiddenSet(entry())[name] == true end,
                function(on)
                    if OF.AuraCanHide(kind, name) then OF.SetAuraHidden(kind, entry(true), name, on) end
                end, apply)
            hide:SetPoint("TOPLEFT", width - HIDE_W, y)
            hide.undoLabel = function() return L(choice[2]) .. ": " .. L("Ausblenden") end
            -- A filter the game cannot turn around: dimmed, the reason on hover.
            hide:HookScript("OnEnter", function(self)
                if OF.AuraCanHide(kind, name) then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(L("Ausblenden"))
                Theme:TipLine(GameTooltip, L(NO_HIDE), true)
                GameTooltip:Show()
            end)
            hide:HookScript("OnLeave", function() GameTooltip:Hide() end)
            row.hide = hide
            hint:SetWidth(width - 34 - HIDE_W - 8)
        end
        y = y - ROW_H
    end
    local hideHelp = Theme:Text(box, nil, C.dimmer, "hint")
    hideHelp:SetPoint("TOPLEFT", 0, y - 2)
    hideHelp:SetWidth(width)
    hideHelp:SetJustifyH("LEFT")
    hideHelp:SetWordWrap(false)
    hideHelp:SetText(L(OF.AURA_HIDE_HELP))
    y = y - 22
    box:SetSize(width, -y)
    -- The mouse stays on a dimmed "Ausblenden": its tooltip says why.
    local function paintHide(row, on)
        if not row.hide then return end
        local can = OF.AuraCanHide(kind, row.key)
        row.hide:SetEnabled(on and can)
        if on and not can then row.hide:EnableMouse(true) end
    end
    local enabled = true
    function box:SetEnabled(on)
        enabled = on ~= false
        for _, b in ipairs(self.presets) do b:SetEnabled(on) end
        for _, row in ipairs(self.rows) do
            row:SetEnabled(on)
            paintHide(row, enabled)
        end
    end
    function box:Refresh()
        local set = OF.AuraFilterSet(kind, entry())
        for _, row in ipairs(self.rows) do
            -- A filter that a bigger ticked one holds adds nothing: say so beside it.
            local inside
            for big, small in pairs(OF.AURA_HOLDS[kind]) do
                if set[big] and set[row.key] and small[row.key] then inside = labelOf[big] end
            end
            row:Refresh(inside and L("steckt schon in „%s“"):format(inside) or nil)
            if row.hide then
                row.hide:Refresh()
                paintHide(row, enabled)
            end
        end
        now:SetText(L("Gezeigt wird: %s"):format(OF.AuraShownText(kind, entry())))
    end
    return box
end

-- The settings with aura blocks: group, raid tiers, bosses.
local function blockKeys()
    local keys = { "party" }
    for _, t in ipairs(OF.Raid and OF.Raid.Tiers() or {}) do keys[#keys + 1] = t.id end
    keys[#keys + 1] = "boss"
    return keys
end

-- Rows of one aura kind on a sheet. key: frame setting or a getter; opts: check, filters, sides.
function OF.BuildAuraRows(s, f, key, kind, opts)
    local UI = ns.UI
    local value = OF.AuraValue
    local frameKey, peers = ns.ApplyAll.Peers(kind == "buffs" and "Buffs an Gruppe, Raid und Bossen"
        or "Debuffs an Gruppe, Raid und Bossen", key, function()
        local out = {}
        for _, k in ipairs(OF.StoredFrames(blockKeys())) do
            if OF.AuraEntry(k, kind) then out[#out + 1] = k end
        end
        return out
    end)
    local function entry(make) return OF.AuraEntry(frameKey(), kind, make) end
    local function apply()
        OF:ApplyChanged()
        s.refresh()
        OF.AuraChanged(f)
    end
    local function get(field) return function() return value(entry(), kind, field) end end
    local function set(field) return function(v) entry(true)[field] = v end end
    local function rows() return OF.AuraRows(entry(), kind) end

    local function shown()
        local e = entry()
        return e ~= nil and e.show ~= false
    end
    s.check(opts.check, shown, set("show"), apply)
    s.needs(shown)
    -- Which auras show: the list of filters, several at once.
    local pick = OF.AuraFilterPicker(f, s.inner or 560, kind, entry, apply, opts.presets)
    s.custom(pick, pick:GetHeight() + 8)
    for _, row in ipairs(pick.rows) do
        if s.search then s.search(row.german, row) end
    end
    s.peers(peers)
    -- Icons per row and rows.
    s.row("Je Reihe", UI.Stepper(f, get("perRow"), function(v)
        local r = rows()
        local e = entry(true)
        e.perRow, e.max = v, v * r
    end, 1, 20, 1, tostring, apply))
    s.row("Reihen", UI.Stepper(f, rows, function(v)
        local e = entry(true)
        e.max = v * value(e, kind, "perRow")
    end, 1, 10, 1, tostring, apply))
    s.row("Größe", UI.Stepper(f, get("size"), set("size"), 8, 40, 1, px, apply))
    if kind == "debuffs" then
        s.fine()
        s.peers(nil)
        -- Own debuffs first and larger (0 = off).
        s.row("Eigene größer", UI.Stepper(f, function() return tonumber(value(entry(), kind, "ownSize")) or 0 end,
            function(v) entry(true).ownSize = v > 0 and v or nil end, 0, 60, 1, OF.AuraOwnText, apply, { edit = true }))
        s.peers(peers)
        s.fineEnd()
    end
    -- A free designer place shows as no side.
    s.row("An der Seite", UI.Choice(f, opts.sides or OF.AURA_SIDES, function()
        local e = entry()
        if not e then return nil end
        return e.x and "free" or e.side or "under"
    end, function(v)
        -- Boss windows stand in a column: they only have the sides left and right.
        if frameKey() == "boss" and v ~= "left" and v ~= "right" then return false end
        OF.SetAuraSide(entry(true), kind, v)
    end, apply))
    s.fine()
    s.row("Wachsen nach", UI.Choice(f, OF.AURA_GROW_GRID, function()
        local e = entry()
        local x = value(e, kind, "grow") or "right"
        return (e and e.growY == "up") and (x .. "_up") or x
    end, function(v)
        local e = entry(true)
        e.grow, e.growY = (v:gsub("_up$", "")), v:find("_up$") and "up" or nil
    end, apply))
    s.fineEnd()
    s.peers(nil)
    if kind == "buffs" then
        -- Longest buff duration.
        s.row("Buffs bis", UI.Stepper(f, function()
            local e = entry()
            return e and tonumber(e.maxDur) or 0
        end, function(v) entry(true).maxDur = v > 0 and v or nil end, 0, 3600, 10, upTo, apply, { edit = true }))
    end
    s.needs(nil)
    -- Follow changes made in the designer.
    OF.OnAuraChanged(f, function() if f:IsVisible() then s.refresh() end end)
end

-- Every aura block of the group, the raid tiers and the bosses: fn(entry, kind).
local function eachBlock(fn)
    for _, key in ipairs(blockKeys()) do
        for _, el in ipairs(OF.AURA_ELEMENTS) do
            local e = OF.AuraEntry(key, el.key)
            if e then fn(e, el.key) end
        end
    end
end
-- Reads the first block, writes into all of them.
function OF.SharedAura(field, default)
    return function()
        local v
        eachBlock(function(e, kind) if v == nil then v = OF.AuraValue(e, kind, field) or default end end)
        if v == nil then return default end
        return v
    end, function(v) eachBlock(function(e) e[field] = v end) end
end

-- Card "Für alle Auren": what is the same on every block. It stands once, on the group's area.
local function sharedCard(s, f)
    local UI = ns.UI
    local function apply()
        OF:ApplyChanged()
        s.refresh()
        OF.AuraChanged(f)
    end
    s.section("Für alle Auren", "Einmal für die Auren an Gruppe, Raid (alle Stufen) und Bossen")
    local get, set = OF.SharedAura("time", false)
    OF.sharedAuraRow = s.check("Restzeit auf den Symbolen", get, set, apply)
    get, set = OF.SharedAura("sort", "auto")
    s.row("Reihenfolge der Auren", UI.Choice(f, OF.AURA_SORTS, get, set, apply))
    get, set = OF.SharedAura("mouse", "full")
    s.row("Maus auf den Symbolen", UI.Choice(f, OF.AURA_MOUSE, get, set, apply))
    s.note("Maus auf den Symbolen: „Nur Tooltip“ lässt Klicks auf das Fenster darunter durch. „Keine Maus“ lässt auch Mouseover-Makros durch, zeigt aber keinen Tooltip.")
    s.note("Ein Klick hier setzt den Wert in allen Blöcken. Einen einzelnen Block stellst du im Designer anders ein.")
end
-- The way to that card, for the raid and boss cards.
local function sharedLink(s)
    s.action("Für alle Auren …", 190, "Restzeit, Reihenfolge und Maus: einmal für Gruppe, Raid und Bosse", function()
        ns.Settings:Open("groupframes", "auras")
        ns.Settings:GoTo({ key = "groupframes", area = "auras", obj = OF.sharedAuraRow })
    end)
end

-- Card of the party rows.
function OF.BuildGroupAuraOptions(s, f)
    s.section("Auren an der Gruppe", "Debuffs und Buffs an jedem Gruppenfenster; dieselben Elemente wie im Designer", true)
    s.sub("Debuffs")
    OF.BuildAuraRows(s, f, "party", "debuffs", { check = "Debuffs an der Gruppe zeigen" })
    s.sub("Buffs")
    OF.BuildAuraRows(s, f, "party", "buffs", { check = "Buffs an der Gruppe zeigen" })
    s.note("Mehrere Filter zugleich stehen im selben Block hintereinander. Die Zahl der Symbole gilt dann je Filter; ein Symbol steht nur beim ersten Filter, der es zeigt. „Ausblenden“ nimmt die Auren eines Filters ganz aus dem Block. Mit mehreren Filtern gibt es keine größeren eigenen Debuffs.")
    s.note("„Buffs bis“ blendet längere Buffs aus, z. B. 60 s: HoTs und Schaden-Cooldowns bleiben, Mal der Wildnis oder Seelenstärke verschwinden. Aus = keine Grenze.")
    s.note("„Oben“ setzt den Block über das Gruppenfenster oder die Kachel; die Gruppe rückt dafür auseinander. „Innen“ füllt aus der Ecke, die „Wachsen nach“ vorgibt. Im Designer (Fenster „Gruppe“) lässt sich jeder Block frei ziehen und nach Zaubern filtern; „Seite“ setzt ihn wieder ans Fenster.")
    sharedCard(s, f)
end

-- Card of a raid tier (tier: getter of the tier chosen on the page).
-- pick: adds the row that chooses the tier, right under the card's head.
function OF.BuildRaidAuraOptions(s, f, tier, pick)
    s.section("Auren an den Raidkacheln", "Debuffs und Buffs der gewählten Stufe; dieselben Elemente wie im Designer")
    if pick then pick() end
    s.sub("Debuffs")
    OF.BuildAuraRows(s, f, tier, "debuffs", { check = "Debuffs an den Raidkacheln zeigen" })
    s.sub("Buffs")
    OF.BuildAuraRows(s, f, tier, "buffs", { check = "Buffs an den Raidkacheln zeigen" })
    s.note("Mehrere Filter zugleich stehen im selben Block hintereinander. Die Zahl der Symbole gilt dann je Filter; ein Symbol steht nur beim ersten Filter, der es zeigt. „Ausblenden“ nimmt die Auren eines Filters ganz aus dem Block.")
    sharedLink(s)
    s.note("Jede Stufe hat ihre eigenen Auren. Ausgeschaltete Auren kosten nichts: BoroUI baut ihre Anzeige erst, wenn sie an sind und die Kachel einen Spieler zeigt.")
end

-- Card of the boss frames.
function OF.BuildBossAuraOptions(s, f)
    s.section("Auren an den Bossen", "Deine Debuffs neben jedem Bossfenster, in Reihen; im Designer frei setzbar")
    OF.BuildAuraRows(s, f, "boss", "debuffs", { check = "Debuffs an den Bossen zeigen",
        sides = { { "left", "Links" }, { "right", "Rechts" } },
        presets = { { "Nur meine", { "own" } }, { "Alles", { "all" } } } })
    sharedLink(s)
    s.note("Blizzard zeigt die Auren der Bosse auch im Kampf, BoroUI gibt nur Form und Platz vor. Im Designer (Fenster „Boss“) lässt sich der Block frei ziehen und filtern; „Seite“ setzt ihn wieder neben das Fenster.")
end
