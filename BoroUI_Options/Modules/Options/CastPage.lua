local ns = BoroUI_NS
local L = ns.L

-- Settings page "Zauberleisten": a pick per bar with the bar as a picture to click (CastDesigner.lua), and
-- "Für alle" for look and colours.
local P = ns.OwnFramesPage
P.CASTS = { "player", "target", "focus", "pet", "boss" }
P.castArea = "player"
local PLAYER, ALL = { "player" }, { "general" }

-- Mover ids to areas.
function P.CastAreaOf(id)
    local key = id:match("^CastBar_(%l+)")
    return key and ns.CastLayout.LABELS[key] and key or nil
end

function P.BuildCast()
    local CL, D = ns.CastLayout, ns.CastDesigner
    local areas, bar = {}, "player"  -- bar: the picked one; under "Für alle" the one before
    for i, k in ipairs(P.CASTS) do areas[i] = { k, P.NAMES[k] } end
    areas[#areas + 1] = { "general", "Für alle" }
    if P.castArea ~= "general" then bar = P.castArea end
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), areas = areas, area = P.castArea, shared = "general",
        sharedText = "Für alle Zauberleisten: %d ›" })

    s.only(P.CASTS)
    CL.BuildBarCard(s, f, function() return bar end)
    for _, el in ipairs(D.ELEMENTS) do s.part(el.key, el.label, D.WORDS[el.key]) end
    ns.PartValues.Attach(s, f, ns.PartLists.Cast, P.CASTS)
    s.only(ALL)
    CL.BuildSharedOptions(s, f)
    s.only(PLAYER)
    s.section("Ticks")
    CL.BuildTicks(s, f)
    s.section("Verhalten")
    CL.BuildYield(s)

    ns.FlatHead.Attach(s, f, {
        title = "Zauberleisten",
        switch = { label = "Zauberleisten an BoroUIs Einheitenfenstern", reload = true,
            get = function() return ns.ModulesPage.FeatureOn("CastBar") end,
            set = function(v) ns.ModulesPage.SetFeature("CastBar", v) end, onChange = ns.Settings.RefreshNav,
            hint = "Ein- und Ausschalten wirkt nach /reload" },
        buttons = {
            { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("CastBar_" .. bar) end,
                "Eigenständige Zauberleisten an ihren Platz ziehen" },
        },
        onArea = function(k)
            P.castArea = k
            if k ~= "general" and k ~= bar then
                bar = k
                -- The count of changed values walks through all bars silently: the stage stays as it is.
                if not f.quiet then D.SetLeaf(k) end
            end
        end,
        preview = function(head) return ns.CastPreview.Build(head, f) end,
    })
    D.SetLeaf(bar)
    f.bench = D.StageFor(f)
    return s.finish()
end
