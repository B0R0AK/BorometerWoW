local ns = BoroUI_NS

-- Settings page "Mikromenü und Taschen": BoroUI's micro menu and Blizzard's bag bar.
local P = {}
ns.MicroPage = P
P.STYLES = { { "bar", "Eine Leiste" }, { "buttons", "Kacheln" }, { "icons", "Nur Symbole" } }
P.ORIENT = { { "blizzard", "Wie Blizzard" }, { "horizontal", "Waagerecht" }, { "vertical", "Senkrecht" } }

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function own() return ns.ModulesPage.FeatureOn("MicroMenu") end
local OWN = "BoroUIs eigenes Mikromenü"

function P.Build()
    local UI, BP = ns.UI, ns.BlizzardPage
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    local function apply() if ns.Skin.ApplyMicroMenu then ns.Skin.ApplyMicroMenu() end s.refresh() end
    s.section("Größe und Platz")
    s.needs(own, OWN)
    s.row("Ausrichtung", UI.Choice(f, P.ORIENT, cfgGet("micromenu", "orient"), cfgSet("micromenu", "orient"), apply))
    s.note("„Wie Blizzard“ folgt Blizzards Edit Mode")
    s.rows(ns.SizeRows.Holder("micromenu"))
    s.needs(nil)
    BP.HolderRows(s, f, "micromenu", {})
    s.section("Aussehen")
    s.needs(own, OWN)
    s.row("Stil", UI.SwatchPick(f, "plan", P.STYLES, cfgGet("micromenu", "style"), cfgSet("micromenu", "style"), apply, UI.PLANS.micro))
    s.check("Porträt am Charakterknopf", cfgGet("micromenu", "portrait"), cfgSet("micromenu", "portrait"), apply)
    s.check("Blizzards Symbole statt BoroUIs Zeichen", cfgGet("micromenu", "blizzard"), cfgSet("micromenu", "blizzard"), apply)
    s.section("Taschenleiste")
    BP.Bags(s, f)
    s.section("Verhalten")
    s.needs(own, OWN)
    s.check("Erst bei Maus darüber zeigen", cfgGet("micromenu", "fade"), cfgSet("micromenu", "fade"), apply)

    ns.FlatHead.Attach(s, f, {
        title = "Mikromenü und Taschen",
        preview = ns.MicroPreview.Build,
        switch = { label = OWN, reload = true, get = own, onChange = ns.Settings.RefreshNav,
            set = function(v) ns.ModulesPage.SetFeature("MicroMenu", v) end, hint = "Aus: Blizzards Mikromenü" },
        buttons = {
            { "move", "Verschieben", 84, function() BP.MoveOne("Holder_micromenu") end, "Das Mikromenü an seinen Platz ziehen" },
        },
    })
    return s.finish()
end
