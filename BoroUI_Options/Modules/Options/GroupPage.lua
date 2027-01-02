local ns = BoroUI_NS
local L = ns.L

-- Settings page "Gruppe und Raid": the pick "Gruppe" or "Raid", for the raid a second one for its
-- tier. Each shows the stage of the designer (DesignerPage.lua). What holds for the auras of both and of
-- the bosses stands under both picks.
local P = ns.OwnFramesPage
P.GROUP_AREAS = { { "party", "Gruppe" }, { "raid", "Raid" } }
P.groupArea = "party"
local ALL_AURAS = "Auren an Gruppe, Raid und Boss"
-- Areas of the older page and what they are now.
local PLACES = { auras = { "party", "Teile im Bild" }, raidauras = { "raid", "Teile im Bild" }, allauras = { nil, ALL_AURAS },
    tab = { nil, "Gruppen-Lasche" } }

local function og(k) return function() return ns.Config:Get("ownframes")[k] end end
local function os_(k) return function(v) ns.Config:Get("ownframes")[k] = v end end
local ON = "Gruppenfenster zeigen"
local PARTY = { "party" }

local function partySize(s, f, apply)
    local UI, OF = ns.UI, ns.OwnFramesModule
    s.section("Größe und Platz")
    s.only(PARTY)
    local rows = ns.SizeRows.Party()
    s.steps(rows.steps)
    s.check(ON, og("party"), os_("party"))
    s.reload()
    s.note("Du und Mitglied 1–4")
    s.needs(og("party"))
    -- One choice over style and direction.
    s.row("Anordnung", UI.Choice(f, { { "list", "Liste" }, { "horizontal", "Kacheln nebeneinander" },
        { "vertical", "Kacheln untereinander" } },
        function() return og("partyStyle")() == "tiles" and og("partyDir")() or "list" end,
        function(v)
            os_("partyStyle")(v == "list" and "list" or "tiles")
            if v ~= "list" then os_("partyDir")(v) end
        end, apply))
    s.rows(rows)
    s.note("Im Design „Plakat 1“ gelten Breite und Höhe für das ganze Fenster: Zahl, Lebensbalken und Kraftstreifen teilen sich den Platz. In einem schmalen Fenster steht die Zahl im Balken.")
    s.note("„Plakat 2“ gilt für die Liste: Zahl, Name und Rolle über einem feinen Strich. Kacheln sehen aus wie in „Plakat 1“.")
    s.more(true)
    s.needs(function() return og("party")() and og("partyStyle")() == "tiles" end, "Anordnung: Kacheln")
    s.row("Je Reihe", UI.Stepper(f, og("partyPerRow"), os_("partyPerRow"), 1, 5, 1, tostring, apply))
    s.needs(og("party"), ON)
    s.action("Kacheln wie Blizzards Raidfenster einrichten", 300, "Kacheln, Größe und Texte wie Blizzards Gruppenkacheln",
        function() OF.ApplyTilePreset() s.refresh() end)
    s.more(false)
end

local function auras(s, f)
    local OF = ns.OwnFramesModule
    s.only(nil)
    s.section(ALL_AURAS)
    OF.BuildAuraRoles(s, f)
    OF.BuildSharedAuras(s, f)
    s.more(true)
    ns.OwnFramesBlocks.DispelLink(s)
    s.more(false)
end

local function partyTexts(s, f, apply)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function o() return OF.FrameConfig("party") end
    local function get(k) return function() return o()[k] end end
    local function set(k) return function(v) o()[k] = v end end
    s.section("Texte")
    s.only(PARTY)
    s.row("Anordnung der Texte", UI.Choice(f, { { "split", "Name links" }, { "reverse", "Name rechts" }, { "center", "Mitte" },
        { "tile", "Kachel" } }, get("layout"), set("layout"), apply))
    s.more(true)
    s.row("Schriftgröße", UI.Stepper(f, function() return o().textSize or 0 end, set("textSize"), 0, 30, 1,
        function(v) return v == 0 and L("Automatisch") or ("%d pt"):format(v) end, apply))
    s.needs(OF.IsPoster, "Design „Plakat 1“ oder „Plakat 2“")
    s.row("Größe der Zahl", UI.Stepper(f, function() return o().numberSize or 0 end, set("numberSize"), 0, 120, 1,
        function(v) return v == 0 and L("Automatisch") or ("%d pt"):format(v) end, apply))
    s.needs(nil)
    s.more(false)
end

local function partyBehaviour(s, f, apply)
    s.section("Verhalten")
    s.only(PARTY)
    s.needs(og("party"), ON)
    s.check("Mich in der Gruppe zeigen", og("partySelf"), os_("partySelf"))
    s.reload()
    s.check("Auch allein zeigen", og("partyAlways"), os_("partyAlways"), apply)
    s.search("Gruppenfenster immer zeigen, auch allein (mit mir)", f.cells[#f.cells])
    s.check("Gruppe auch im Raid zeigen", og("partyInRaid"), os_("partyInRaid"), apply)
end

function P.BuildGroup()
    local OF, R = ns.OwnFramesModule, ns.OwnFramesModule.Raid
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), areas = P.GROUP_AREAS, area = P.groupArea, places = PLACES })
    local function apply() OF:ApplyChanged() s.refresh() end
    -- Opens the sections in their order; the raid's builder adds its rows to them.
    partySize(s, f, apply)
    s.section("Raidstufe")
    auras(s, f)
    s.section("Gruppen-Lasche")
    s.only(nil)
    ns.BlizzardPage.GroupTab(s)
    partyTexts(s, f, apply)
    partyBehaviour(s, f, apply)
    R.BuildOptions(s, f)
    local function key() return f.area == "raid" and R.Picked() or "party" end
    P.Parts(s, f, key)
    P.PartWords(s, f)
    f.bench = OF.Designer.Bench(f, key)

    local head = ns.FlatHead.Attach(s, f, {
        title = "Gruppe und Raid",
        second = { label = "Raidstufe", area = "raid", choices = R.Choices, get = R.Picked, set = R.Pick },
        buttons = {
            { "preview", "Im Spiel zeigen", 116, function()
                local show = not OF.IsPreview()
                if OF.SetPreview(show) and show and f.area == "raid" then R.PreviewTier(R.Picked()) end
            end, "Alle Fenster mit Beispielwerten zeigen, bis zum Kampf" },
            { "move", "Verschieben", 84, function()
                ns.BlizzardPage.MoveOne(f.area == "raid" and R.Config().samePlace and "Unit_raid" or P.MoverOf(f.area))
            end, "Die Fenster an ihren Platz ziehen" },
        },
        copy = P.CopyFrom(key, apply),
        onArea = function(k) P.groupArea = k end,
    })
    local show = head.buttons.preview
    function show:SetOn(on) self.label:SetText(L(on and "Vorschau beenden" or "Im Spiel zeigen")) end
    s.search("Vorschau", show)
    P.WatchPreview(show)
    return s.finish()
end
