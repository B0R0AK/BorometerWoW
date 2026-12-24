local ns = BoroUI_NS
local L = ns.L

-- Cards "Raidfenster" and "Stufen nach Raidgröße". Returns getter and setter of the chosen tier.
local OF = ns.OwnFramesModule
local R = OF.Raid

function R.BuildOptions(s, f)
    local UI = ns.UI
    local cfg = R.Config
    local selected = R.Tiers()[1].id
    local function sel()
        if not R.IsTier(selected) then selected = R.Tiers()[1].id end
        return selected
    end
    -- The tier the rows write to: the chosen one, or its siblings one by one.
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
    local start = cfg().enabled

    s.section("Raidfenster", "Ein Block je Raidgruppe; Ein- und Ausschalten wirkt nach /reload")
    local on = s.check("Eigene Raidfenster (Blizzards aus)", g("enabled"), st("enabled"))
    on.Refresh0 = on.Refresh
    function on:Refresh() self:Refresh0(cfg().enabled ~= start and L("nach /reload") or nil) end
    s.needs(g("enabled"))
    s.fine()
    s.check("Gleicher Platz für alle Stufen", g("samePlace"), st("samePlace"), apply)
    s.fineEnd()
    s.check("Auch in der Gruppe, statt der Gruppenfenster", g("inParty"), st("inParty"), apply)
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
    s.note("Blizzards Raidfenster sind aus, solange BoroUIs an sind; die Raid-Steuerung bleibt. Größe, Anordnung und Stufe ändern sich nur außerhalb des Kampfes, im Kampf erst danach.")

    s.section("Stufen nach Raidgröße", "Je Raidgröße ein eigenes Layout: Größe, Design, Anordnung, Texte und Elemente")
    s.needs(g("enabled"))
    s.row("Stufe bearbeiten", UI.Dropdown(f, 220, R.Choices, sel, function(v) selected = v end, function()
        R.PreviewTier(sel())
        s.refresh()
    end))
    s.row("Gilt bis Spielerzahl", UI.Stepper(f, function() return R.Tier(sel()).max end, function(v)
        local cur = R.Tier(sel()).max
        -- A limit another tier has is skipped.
        if not R.SetMax(sel(), v) then R.SetMax(sel(), v + (v > cur and 1 or -1)) end
    end, 1, R.GROUPS * R.PER_GROUP, 1, tostring, apply, { edit = true }))
    s.button("Neue Stufe", 150, function()
        selected = R.AddTier() or selected
        apply()
    end)
    s.button("Diese Stufe kopieren", 170, function()
        selected = R.AddTier(sel()) or selected
        apply()
    end, 158)
    s.button("Diese Stufe entfernen", 170, function()
        R.RemoveTier(sel())
        apply()
    end, 336)
    s.skip(34)
    -- The same size fields as in the designer, here where the tier is chosen.
    s.sub("Kachelgröße")
    for i, field in ipairs(OF.SizeFields("raid20")) do
        if i == 3 then s.fine() end
        s.row(field[2], OF.SizeStepper(UI, f, tier, field, apply))
    end
    s.fineEnd()
    s.sub("Design und Anordnung")
    s.peers(peers)
    s.row("Design", UI.Choice(f, OF.TIER_DESIGNS, function() return OF.DesignOf(tier()) end,
        function(v) OF.SetDesign(tier(), v) end, apply))
    s.row("Raidgruppen", UI.Choice(f, { { "columns", "Nebeneinander" }, { "rows", "Untereinander" } },
        tg("orient"), ts("orient"), apply))
    s.fine()
    s.row("Gruppen je Reihe", UI.Stepper(f, tg("perLine"), ts("perLine"), 1, R.GROUPS, 1, tostring, apply))
    s.fineEnd()
    s.row("Sortierung", UI.Choice(f, { { "index", "Raidposition" }, { "role", "Rolle" }, { "name", "Name" } },
        tg("sort"), ts("sort"), apply))
    s.action("Abstände …", 150, "Kachel- und Gruppenabstand stehen beim Verschieben neben dem Raidfenster",
        function() ns.BlizzardPage.MoveOne("Unit_" .. (cfg().samePlace and "raid" or sel())) end)
    s.sub("Vorschau und Designer")
    s.button("Vorschau dieser Stufe zeigen", 220, function()
        local show = not (OF.IsPreview and OF.IsPreview())
        if OF.SetPreview and OF.SetPreview(show) and show then R.PreviewTier(sel()) end
    end)
    s.button("Designer für diese Stufe öffnen", 240, function()
        if OF.Designer then OF.Designer.Open(sel()) end
    end, 228)
    s.skip(34)
    s.note("Die Stufe richtet sich nach der Zahl der Spieler im Raid. Größe, Texte, Symbole und Auren jeder Stufe setzt der Designer; dort lässt sich auch das Layout einer anderen Stufe übernehmen. Jede Stufe hat ihren eigenen Platz im Bearbeitungsmodus, außer bei „Gleicher Platz“.")
    return sel, function(v) selected = v end
end
