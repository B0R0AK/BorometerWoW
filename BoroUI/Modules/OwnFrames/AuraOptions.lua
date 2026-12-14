local _, ns = ...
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

-- Rows of one aura kind on a sheet. key: frame setting or a getter; opts: check, filters, sides.
function OF.BuildAuraRows(s, f, key, kind, opts)
    local UI = ns.UI
    local value = OF.AuraValue
    local function frameKey() return type(key) == "function" and key() or key end
    local function entry(make) return OF.AuraEntry(frameKey(), kind, make) end
    local function apply()
        OF:ApplyChanged()
        s.refresh()
        OF.AuraChanged(f)
    end
    local function get(field) return function() return value(entry(), kind, field) end end
    local function set(field) return function(v) entry(true)[field] = v end end
    local function rows() return OF.AuraRows(entry(), kind) end

    s.check(opts.check, function()
        local e = entry()
        return e ~= nil and e.show ~= false
    end, set("show"), apply)
    local filters = opts.filters or OF.AURA_FILTERS[kind]
    s.row("Welche", UI.Choice(f, filters, get("filter"), set("filter"), apply))
    -- Further filters shown as well: every filter but "all" and the main one, several at once.
    local extra = {}
    for _, choice in ipairs(filters) do
        if choice[1] ~= "all" then extra[#extra + 1] = choice end
    end
    local also = UI.Chips(f, 430, extra, nil, function(name)
        local e = entry(true)
        e.more = type(e.more) == "table" and e.more or {}
        e.more[name] = not e.more[name] or nil
        if not next(e.more) then e.more = nil end
        apply()
    end)
    function also:Refresh()
        local e = entry()
        local main, more = value(e, kind, "filter"), e and type(e.more) == "table" and e.more or {}
        local keys = {}
        for _, chip in ipairs(self.chips) do
            keys[chip.key] = main ~= "all" and chip.key ~= main
            chip:SetActive(more[chip.key] == true)
        end
        self:Only(keys)
    end
    s.row("Dazu auch", also, kind == "buffs" and 92 or 64)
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
    -- The count on its own: the last row may stay partly empty.
    s.row("Höchstens", UI.Stepper(f, get("max"), set("max"), 1, 200, 1, tostring, apply, { edit = true }))
    s.row("Größe", UI.Stepper(f, get("size"), set("size"), 8, 40, 1, px, apply))
    s.row("Abstand der Symbole", UI.Stepper(f, function() return value(entry(), kind, "spacing") or 2 end, set("spacing"),
        0, 12, 1, px, apply))
    -- A free designer place shows as no side.
    s.row("An der Seite", UI.Choice(f, opts.sides or OF.AURA_SIDES, function()
        local e = entry()
        if not e then return nil end
        return e.x and "free" or e.side or "under"
    end, function(v) OF.SetAuraSide(entry(true), kind, v) end, apply))
    s.row("Wachsen nach", UI.Choice(f, OF.AURA_GROW_GRID, function()
        local e = entry()
        local x = value(e, kind, "grow") or "right"
        return (e and e.growY == "up") and (x .. "_up") or x
    end, function(v)
        local e = entry(true)
        e.grow, e.growY = (v:gsub("_up$", "")), v:find("_up$") and "up" or nil
    end, apply))
    if kind == "buffs" then
        -- Longest buff duration.
        s.row("Buffs bis", UI.Stepper(f, function()
            local e = entry()
            return e and tonumber(e.maxDur) or 0
        end, function(v) entry(true).maxDur = v > 0 and v or nil end, 0, 3600, 10, upTo, apply, { edit = true }))
    end
    s.check(kind == "buffs" and "Restzeit auf den Buffs" or "Restzeit auf den Debuffs",
        function() return value(entry(), kind, "time") and true or false end, set("time"), apply)
    s.row("Reihenfolge", UI.Choice(f, OF.AURA_SORTS, function() return value(entry(), kind, "sort") or "auto" end,
        set("sort"), apply))
    s.check("Reihenfolge umkehren", function() return value(entry(), kind, "reverse") and true or false end,
        set("reverse"), apply)
    if kind == "debuffs" then
        -- Own debuffs first and larger (0 = off).
        s.row("Eigene größer", UI.Stepper(f, function() return tonumber(value(entry(), kind, "ownSize")) or 0 end,
            function(v) entry(true).ownSize = v > 0 and v or nil end, 0, 60, 1, OF.AuraOwnText, apply, { edit = true }))
    end
    local function isOn(field) return function() return value(entry(), kind, field) ~= false end end
    s.check("Stapelzahl zeigen", isOn("count"), set("count"), apply)
    s.check("Abklingwischer zeigen", isOn("swipe"), set("swipe"), apply)
    s.check("Tooltip auch im Kampf", isOn("tipCombat"), set("tipCombat"), apply)
    s.row("Maus auf den Symbolen", UI.Choice(f, OF.AURA_MOUSE, function() return value(entry(), kind, "mouse") or "full" end,
        set("mouse"), apply))
    -- Follow changes made in the designer.
    OF.OnAuraChanged(f, function() if f:IsVisible() then s.refresh() end end)
end

-- Card of the party rows.
function OF.BuildGroupAuraOptions(s, f)
    s.section("Auren an der Gruppe", "Debuffs und Buffs an jedem Gruppenfenster; dieselben Elemente wie im Designer")
    s.sub("Debuffs")
    OF.BuildAuraRows(s, f, "party", "debuffs", { check = "Debuffs an der Gruppe zeigen" })
    s.sub("Buffs")
    OF.BuildAuraRows(s, f, "party", "buffs", { check = "Buffs an der Gruppe zeigen" })
    s.note("„Dazu auch“ zeigt weitere Filter im selben Block, z. B. Entfernbare und dazu Boss-Auren. „Höchstens“ gilt dann je Filter; überschneiden sich zwei Filter, kann ein Symbol doppelt stehen. Mit mehreren Filtern gibt es keine größeren eigenen Debuffs.")
    s.note("„Buffs bis“ blendet längere Buffs aus, z. B. 60 s: HoTs und Schaden-Cooldowns bleiben, Mal der Wildnis oder Seelenstärke verschwinden. Aus = keine Grenze.")
    s.note("„Oben“ setzt den Block über das Gruppenfenster oder die Kachel; die Gruppe rückt dafür auseinander. „Innen“ füllt aus der Ecke, die „Wachsen nach“ vorgibt. Im Designer (Fenster „Gruppe“) lässt sich jeder Block frei ziehen und nach Zaubern filtern; „Seite“ setzt ihn wieder ans Fenster.")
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
    s.note("„Dazu auch“ zeigt weitere Filter im selben Block, z. B. Entfernbare und dazu Boss-Auren. „Höchstens“ gilt dann je Filter; überschneiden sich zwei Filter, kann ein Symbol doppelt stehen.")
    s.note("Maus auf den Symbolen: „Nur Tooltip“ lässt Klicks auf die Kachel darunter durch. „Keine Maus“ lässt auch Mouseover-Makros durch, zeigt aber keinen Tooltip.")
    s.note("Jede Stufe hat ihre eigenen Auren. Ausgeschaltete Auren kosten nichts: BoroUI baut ihre Anzeige erst, wenn sie an sind und die Kachel einen Spieler zeigt.")
end

-- Card of the boss frames.
function OF.BuildBossAuraOptions(s, f)
    s.section("Auren an den Bossen", "Deine Debuffs neben jedem Bossfenster, in Reihen; im Designer frei setzbar")
    OF.BuildAuraRows(s, f, "boss", "debuffs", { check = "Debuffs an den Bossen zeigen",
        sides = { { "left", "Links" }, { "right", "Rechts" } } })
    s.note("Blizzard zeigt die Auren der Bosse auch im Kampf, BoroUI gibt nur Form und Platz vor. Im Designer (Fenster „Boss“) lässt sich der Block frei ziehen und filtern; „Seite“ setzt ihn wieder neben das Fenster.")
end
