local ns = BoroUI_NS
local L = ns.L

-- The raid's rows on the page "Gruppe und Raid" (GroupPage.lua). Every tier (raid size) has its own
-- layout; the page's head picks the tier the rows show.
local OF = ns.OwnFramesModule
local R = OF.Raid

local selected
-- The picked tier; the first one when it is gone.
function R.Picked() return R.IsTier(selected) and selected or R.Tiers()[1].id end
function R.Pick(id)
    selected = id
    R.PreviewTier(R.Picked())
end

function R.BuildOptions(s, f)
    local UI = ns.UI
    local cfg, sel = R.Config, R.Picked
    -- The tier the rows write to: the picked one, or its siblings one by one.
    local tier, peers = ns.ApplyAll.Peers("Raidstufen", sel, function()
        local keys = {}
        for i, t in ipairs(R.Tiers()) do keys[i] = t.id end
        return OF.StoredFrames(keys)
    end)
    local function o() return OF.FrameConfig(tier()) end
    local function apply() OF:ApplyChanged() s.refresh() end
    local function g(k) return function() return cfg()[k] end end
    local function st(k) return function(v) cfg()[k] = v end end
    local function tg(k) return function() return o()[k] end end
    local function ts(k) return function(v) o()[k] = v end end
    local on, ON = g("enabled"), "Raidfenster zeigen"

    s.section("Größe und Platz")
    s.only({ "raid" })
    local rows = ns.SizeRows.Raid(tier)
    s.steps(rows.steps)
    s.check(ON, on, st("enabled"))
    s.reload()
    s.note("Ein Block je Raidgruppe. Blizzards Raidfenster sind aus, solange BoroUIs an sind; die Raid-Steuerung bleibt.")
    s.search("Eigene Raidfenster (Blizzards aus)", f.cells[#f.cells])
    s.needs(on, ON)
    s.peers(peers)
    s.row("Design", UI.SwatchPick(f, "plan", OF.TIER_DESIGNS, function() return OF.DesignOf(tier()) end,
        function(v) OF.SetDesign(tier(), v) end, apply, UI.PLANS.raid))
    s.rows(rows)
    s.search("Abstände …", f.cells[#f.cells])
    s.needs(on, ON)
    s.more(true)
    s.check("Gleicher Platz für alle Stufen", g("samePlace"), st("samePlace"), apply)
    s.note("Sonst hat jede Stufe ihren eigenen Platz im Bearbeitungsmodus.")
    s.more(false)

    s.section("Raidstufe")
    s.needs(on, ON)
    s.row("Gilt bis Spielerzahl", UI.Stepper(f, function() return R.Tier(sel()).max end, function(v)
        local cur = R.Tier(sel()).max
        -- A limit another tier has is skipped.
        if not R.SetMax(sel(), v) then R.SetMax(sel(), v + (v > cur and 1 or -1)) end
    end, 1, R.GROUPS * R.PER_GROUP, 1, tostring, apply, { edit = true }))
    s.note("Die Stufe richtet sich nach der Zahl der Spieler im Raid. Welche du hier einstellst, wählst du oben im Kopf.")
    s.search("Stufe bearbeiten", f.cells[#f.cells])
    local function changed(id)
        selected = id or selected
        OF:ApplyChanged()
        f.Reread()
    end
    local function new(from)
        local id = R.AddTier(from)
        if id then changed(id) else ns.Debug.Print(L("Mehr als sieben Raid-Stufen gehen nicht.")) end
    end
    s.button("Neue Stufe", 150, function() new() end)
    s.more(true)
    s.button("Diese Stufe kopieren", 170, function() new(sel()) end)
    s.button("Diese Stufe entfernen", 170, function()
        R.RemoveTier(sel())
        changed()
    end)
    s.more(false)

    s.section("Verhalten")
    s.needs(on, ON)
    -- "1 bis n" over the eight stored switches; a stored list with gaps shows as it is.
    local upTo = { { 1, "Nur 1" } }
    for i = 2, R.GROUPS do upTo[i] = { i, L("1 bis %d"):format(i) } end
    s.row("Gezeigte Raidgruppen", UI.Dropdown(f, 220, upTo, function()
        local list = {}
        for i = 1, R.GROUPS do if cfg().groups[i] ~= false then list[#list + 1] = i end end
        if #list == 0 then return L("Keine") end
        return list[#list] == #list and #list or table.concat(list, ", ")
    end, function(n)
        for i = 1, R.GROUPS do cfg().groups[i] = i <= n end
    end, apply))
    s.peers(peers)
    s.row("Sortierung", UI.Choice(f, { { "index", "Raidposition" }, { "role", "Rolle" }, { "name", "Name" } },
        tg("sort"), ts("sort"), apply))
    s.peers(nil)
    s.check("Auch in der Gruppe, statt der Gruppenfenster", g("inParty"), st("inParty"), apply)
end
