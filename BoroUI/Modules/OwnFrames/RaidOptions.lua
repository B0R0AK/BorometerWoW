local _, ns = ...
local L = ns.L

-- Cards "Raidfenster" and "Stufen nach Raidgröße" in the area "Raid" of the unit frame page
-- (Options/OwnFramesPage.lua; wishes 02.12.2026): BoroUI's raid frames on and off, which raid
-- groups show, and per tier (raid size) its limit, design, tile size, the arrangement of the
-- groups, sorting, preview and designer. Returns the getter of the chosen tier.
local OF = ns.OwnFramesModule
local R = OF.Raid

local function px(v) return ("%d\194\160px"):format(v) end

function R.BuildOptions(s, f)
    local UI = ns.UI
    local cfg = R.Config
    local selected = R.Tiers()[1].id
    local function sel()
        if not R.IsTier(selected) then selected = R.Tiers()[1].id end
        return selected
    end
    local function o() return OF.FrameConfig(sel()) end
    local function apply() OF:Apply() s.refresh() end
    local function g(k) return function() return cfg()[k] end end
    local function st(k) return function(v) cfg()[k] = v end end
    local function tg(k) return function() return o()[k] end end
    local function ts(k) return function(v) o()[k] = v end end
    local start = cfg().enabled

    s.section("Raidfenster", "Ein Block je Raidgruppe; Ein- und Ausschalten wirkt nach /reload")
    local on = s.check("Eigene Raidfenster (Blizzards aus)", g("enabled"), st("enabled"))
    on.Refresh0 = on.Refresh
    function on:Refresh() self:Refresh0(cfg().enabled ~= start and L("nach /reload") or nil) end
    s.check("Auch in der Gruppe, statt der Gruppenfenster", g("inParty"), st("inParty"), apply)
    s.check("Gleicher Platz für alle Stufen", g("samePlace"), st("samePlace"), apply)
    s.sub("Gezeigte Raidgruppen")
    for i = 1, R.GROUPS do
        s.check("Raidgruppe " .. i, function() return cfg().groups[i] ~= false end,
            function(v) cfg().groups[i] = v and true or false end, apply)
    end
    s.note("Blizzards Raidfenster sind aus, solange BoroUIs an sind; die Raid-Steuerung bleibt. Größe, Anordnung und Stufe ändern sich nur außerhalb des Kampfes, im Kampf erst danach.")

    s.section("Stufen nach Raidgröße", "Je Raidgröße ein eigenes Layout: Größe, Design, Anordnung, Texte und Elemente")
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
    s.sub("Aussehen der Stufe")
    s.row("Design", UI.Choice(f, { { "default", "Standard" }, { "flat", "Flach" }, { "metal", "Glühendes Metall" },
        { "glass", "Glas" }, { "compact", "Kompakt" } }, function() return o().style or "default" end,
        function(v) o().style = v ~= "default" and v or nil end, apply))
    local typed = { edit = true }
    s.row("Kachelbreite", UI.Stepper(f, tg("width"), ts("width"), 30, 300, 1, px, apply, typed))
    s.row("Kachelhöhe", UI.Stepper(f, tg("health"), ts("health"), 12, 120, 1, px, apply, typed))
    s.row("Kraftbalken", UI.Stepper(f, tg("power"), ts("power"), 0, 20, 1,
        function(v) return v == 0 and L("Aus") or px(v) end, apply, typed))
    s.row("Skalierung", UI.Stepper(f, function() return o().scale or 1 end, ts("scale"), 0.5, 2, 0.05,
        function(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end, apply))
    s.sub("Anordnung")
    s.row("Raidgruppen", UI.Choice(f, { { "columns", "Nebeneinander" }, { "rows", "Untereinander" } },
        tg("orient"), ts("orient"), apply))
    s.row("Gruppen je Reihe", UI.Stepper(f, tg("perLine"), ts("perLine"), 1, R.GROUPS, 1, tostring, apply))
    s.row("Abstand der Kacheln", UI.Stepper(f, tg("gap"), ts("gap"), 0, 30, 1, px, apply, typed))
    s.row("Abstand der Raidgruppen", UI.Stepper(f, tg("groupGap"), ts("groupGap"), 0, 80, 1, px, apply, typed))
    s.row("Sortierung", UI.Choice(f, { { "index", "Raidposition" }, { "role", "Rolle" }, { "name", "Name" } },
        tg("sort"), ts("sort"), apply))
    s.sub("Vorschau und Designer")
    s.row("Kacheln in der Vorschau", UI.Stepper(f, g("previewCount"), st("previewCount"), 0, R.GROUPS * R.PER_GROUP, 5,
        function(v) return v == 0 and L("Wie die Stufe") or tostring(v) end, apply))
    s.button("Vorschau dieser Stufe zeigen", 220, function()
        local show = not (OF.IsPreview and OF.IsPreview())
        if OF.SetPreview and OF.SetPreview(show) and show then R.PreviewTier(sel()) end
    end)
    s.button("Designer für diese Stufe öffnen", 240, function()
        if OF.Designer then OF.Designer.Open(sel()) end
    end, 228)
    s.skip(34)
    s.note("Die Stufe richtet sich nach der Zahl der Spieler im Raid. Texte, Symbole, Auren und Färbung jeder Stufe setzt der Designer; dort lässt sich auch das Layout einer anderen Stufe übernehmen. Jede Stufe hat ihren eigenen Platz im Verschiebemodus, außer bei „Gleicher Platz“.")
    return sel
end
