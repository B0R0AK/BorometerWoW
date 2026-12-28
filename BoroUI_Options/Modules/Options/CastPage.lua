local ns = BoroUI_NS
local L = ns.L

-- Settings page "Zauberleisten": a pick per bar, and "Für alle" for look, colours.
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
    local CL = ns.CastLayout
    local areas, bar = {}, "player"  -- bar: the picked one; under "Für alle" the one before
    for i, k in ipairs(P.CASTS) do areas[i] = { k, P.NAMES[k] } end
    areas[#areas + 1] = { "general", "Für alle" }
    if P.castArea ~= "general" then bar = P.castArea end
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), areas = areas, area = P.castArea, shared = "general",
        sharedText = "Für alle Zauberleisten: %d ›" })

    s.only(P.CASTS)
    CL.BuildBarCard(s, f, function() return bar end, { flat = P.CASTS, page = true })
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
            { "designer", "Designer …", 84, function() if ns.CastDesigner then ns.CastDesigner.Open(bar) end end,
                "Höhe, Symbol, Name, Restzeit, Funke und Latenz frei gestalten" },
            { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("CastBar_" .. bar) end,
                "Eigenständige Zauberleisten an ihren Platz ziehen" },
        },
        onArea = function(k)
            P.castArea = k
            if k ~= "general" then bar = k end
        end,
        preview = function(head) return ns.CastPreview.Build(head, f, function() return bar end) end,
    })
    return s.finish()
end
