local ns = BoroUI_NS
local L = ns.L

-- Settings pages "Einheitenfenster" (one area per window), "Gruppe und Raid" and "Zauberleisten".
local P = {}
ns.OwnFramesPage = P
local Theme = ns.Theme
local C = Theme.color

P.AREAS = {
    { "general", "Allgemein" }, { "player", "Spieler" }, { "target", "Ziel und Fokus" }, { "pet", "Begleiter" },
    { "boss", "Boss" },
}
P.GROUP_AREAS = { { "party", "Gruppe" }, { "raid", "Raid" }, { "auras", "Auren der Gruppe" }, { "raidauras", "Auren im Raid" } }
P.area, P.groupArea = "general", "party"
local targetKey = "target"   -- the window shown in "Ziel und Fokus"
local castKey = "target"     -- its cast bar (the target of target has none)
local raidTier, setTier      -- getter and setter of the tier chosen in "Raid" (RaidOptions.lua)
local NAMES = { player = "Spieler", target = "Ziel", tot = "Ziel des Ziels", focus = "Fokus", pet = "Begleiter",
    party = "Gruppe", boss = "Boss" }

-- Designer buttons, whole texts (translated as one).
local OPEN = { player = "Designer für Spieler öffnen", target = "Designer für Ziel öffnen",
    tot = "Designer für Ziel des Ziels öffnen", focus = "Designer für Fokus öffnen", pet = "Designer für Begleiter öffnen",
    party = "Designer für Gruppe öffnen", boss = "Designer für Boss öffnen" }

-- Mover ids to areas.
local AREA_OF = { { "^Unit_player$", "player" }, { "^Unit_classpower$", "player" },
    { "^Unit_target$", "target" }, { "^Unit_tot$", "target" }, { "^Unit_focus$", "target" }, { "^Unit_pet$", "pet" },
    { "^Unit_party", "party" }, { "^Unit_raid", "raid" }, { "^Unit_boss", "boss" }, { "^RaidControl$", "party" } }
function P.AreaOf(id)
    if type(id) ~= "string" then return nil end
    for _, a in ipairs(AREA_OF) do if id:find(a[1]) then return a[2] end end
end

-- The mover the tile "Fenster verschieben" selects for an area.
function P.MoverOf(area)
    if area == "target" then return "Unit_" .. targetKey end
    if area == "pet" or area == "party" or area == "boss" then return "Unit_" .. area end
    if area == "raid" then
        local tier = raidTier and raidTier()
        return "Unit_" .. (tier or "raid")
    end
    return "Unit_player"
end

-- The frame each area's designer opens with (nil: the one shown last).
local function areaFrame(area)
    if area == "target" then return targetKey end
    if area == "raid" then return raidTier and raidTier() or nil end
    if area == "player" or area == "pet" or area == "party" or area == "boss" then return area end
end
P.AreaFrame = areaFrame  -- tests

-- Opens the designer with a window.
function P.OpenDesigner(key)
    local D = ns.OwnFramesModule and ns.OwnFramesModule.Designer
    if D then D.Open(key) end
end

-- Lead line of a window's area.
local function lead(s, key, text)
    s.bare()
    return s.action(OPEN[key], 250, text, function() P.OpenDesigner(key) end)
end

-- Place of the class resources; shared with the quick settings (QuickSettings.lua).
P.CLASSPOWER_POS = { "Platz", { { "below", "Unter dem Spielerfenster" }, { "above", "Über dem Spielerfenster" },
    { "free", "Frei" } } }

-- One state with the switch in the list of modules (ModulesPage.FEATURES).
local function featureOn() return ns.ModulesPage.FeatureOn("OwnFrames") end
local function og(k) return function() return ns.Config:Get("ownframes")[k] end end
local function os_(k) return function(v) ns.Config:Get("ownframes")[k] = v end end
local px = function(v) return ("%d\194\160px"):format(v) end

-- Head of both pages with unit frames: designer, preview, move; get() names the open area.
local previews = {}
local function sheet(page, areas, get, set, switch)
    local OF = ns.OwnFramesModule
    local s, f
    local function designerText()
        local k = areaFrame(get())
        local name = k and (NAMES[k] or (OF.Raid and OF.Raid.IsTier(k) and "Raid")) or nil
        f.tiles.designer.text:SetText(name and L("Texte, Symbole und Auren für „%s“ frei anordnen"):format(L(name))
            or L("Texte, Symbole und Auren je Fenster frei anordnen"))
    end
    s, f = ns.PageHead.Sheet({ page = page, areas = areas, get = get, set = set, switch = switch, onArea = designerText,
        tiles = {
            { "designer", "Designer", "Texte, Symbole und Auren je Fenster frei anordnen",
                function() P.OpenDesigner(areaFrame(get())) end, hot = true },
            { "preview", "Vorschau", "Alle Fenster mit Beispielwerten zeigen, bis zum Kampf",
                function() if OF.SetPreview then OF.SetPreview(not OF.IsPreview()) end end },
            { "move", "Fenster verschieben", "Fenster, Zauberleisten und Ressourcen an ihren Platz ziehen",
                function() ns.BlizzardPage.MoveOne(P.MoverOf(get())) end },
        } })
    -- Every preview tile shows the same state.
    previews[#previews + 1] = f.tiles.preview
    OF.onPreview = function()
        local shown = OF.IsPreview and OF.IsPreview() and true or false
        for _, t in ipairs(previews) do t:SetOn(shown, shown and "An" or "Aus") end
    end
    OF.onPreview()
    return s, f, designerText
end

-- The way to the page with the look of Blizzard's own unit frames.
local function blizzardLink(s)
    s.bare()
    s.action("Blizzards Fenster einstellen", 220, "Rand, Balken, Texte und Platz von Blizzards Fenstern; zu sehen, solange BoroUIs eigene aus sind",
        function() ns.Settings:Open("unitframes") end)
end

function P.Build()
    local UI = ns.UI
    local OF = ns.OwnFramesModule
    local B = ns.OwnFramesBlocks
    local s, f, designerText = sheet("ownframes", P.AREAS, function() return P.area end, function(k) P.area = k end,
        { label = "Eigene Einheitenfenster (Blizzards aus)", get = featureOn,
            set = function(v) ns.ModulesPage.SetFeature("OwnFrames", v) end,
            hint = "Spieler, Ziel, Fokus, Begleiter, Gruppe, Raid und Boss. Ein- und Ausschalten wirkt nach /reload." })
    local function apply() OF:ApplyChanged() s.refresh() end

    -- Allgemein.
    s.area("general", "Allgemein")
    B.General(s, f)
    B.DispelGlow(s, f)
    B.BuffTint(s, f)
    B.DesignerOnly(s, f, function() P.OpenDesigner(areaFrame(P.area)) end)
    OF.AuraRolesLink(s)
    blizzardLink(s)

    -- Spieler.
    s.area("player", "Spieler")
    lead(s, "player", "Texte, Symbole und Auren des Spielerfensters frei anordnen")
    B.FrameBlock(s, f, "player")
    s.sub("Kraftbalken")
    s.check("Kosten des Zaubers am Kraftbalken des Spielers zeigen", og("manaCost"), os_("manaCost"), apply)
    -- Class resources and totems under the player frame.
    s.section("Klassenressourcen", "Blizzards Leisten (Combopunkte, Runen, Heilige Kraft, Totems …) am Spielerfenster")
    local function cpApply() if OF.ClassPower then OF.ClassPower.Apply() end s.refresh() end
    s.check("Klassenressourcen und Totems zeigen", og("classPower"), os_("classPower"), cpApply)
    s.needs(function() return ns.Config:Get("ownframes").classPower ~= false end)
    -- "Frei": a place of its own in the move mode.
    s.row(P.CLASSPOWER_POS[1], UI.Choice(f, P.CLASSPOWER_POS[2], og("classPowerPos"), os_("classPowerPos"), cpApply))
    s.note("„Frei“: die Leisten bekommen im Bearbeitungsmodus einen eigenen Platz, z. B. zwischen Spieler- und Zielfenster.")
    -- Forever only: there Blizzard has the combo points on its target frame.
    if rawget(_G, "ComboFrame") then
        s.row("Combopunkte", UI.Choice(f, { { "segments", "Segmente am Ziel" }, { "dots", "Punkte am Ziel" },
            { "row", "Reihe am Spieler" } }, og("comboAt"), os_("comboAt"), cpApply))
        s.note("Segmente und Punkte sitzen außen am Porträtring des Zielfensters (Design „Rund“). In einem anderen Design: eine Reihe an der Stelle der Klassenressourcen.")
    end

    -- Ziel und Fokus.
    s.area("target", "Ziel und Fokus")
    s.bare()
    s.row("Fenster", UI.Choice(f, { { "target", "Ziel" }, { "tot", "Ziel des Ziels" }, { "focus", "Fokus" } },
        function() return targetKey end, function(v) targetKey = v end, function() s.refresh() designerText() end))
    local tfDesigner = s.action(OPEN.target, 250, "Texte und Anordnung darunter gelten für das gewählte Fenster",
        function() P.OpenDesigner(targetKey) end)
    function tfDesigner:Refresh() self.label:SetText(L(OPEN[targetKey])) end
    s.watch(tfDesigner)
    B.FrameBlock(s, f, function() return targetKey end)
    s.section("Auren an Ziel und Fokus", "Blizzards Aurenanzeige unter BoroUIs Fenster; Anzahl und Reihen wie bei Blizzard")
    local function ag(k) return function() return ns.Config:Get("ownframes").auras[k] end end
    local function as(k) return function(v) ns.Config:Get("ownframes").auras[k] = v end end
    s.check("Am Ziel zeigen", ag("target"), as("target"), apply)
    s.check("Am Fokus zeigen", ag("focus"), as("focus"), apply)
    s.needs(function() return ag("target")() or ag("focus")() end)
    s.row("Symbolgröße", UI.Stepper(f, ag("size"), as("size"), 14, 40, 1, px, apply))

    -- Begleiter.
    s.area("pet", "Begleiter")
    lead(s, "pet", "Texte, Symbole und Auren des Begleiterfensters frei anordnen")
    s.check("Begleiterfenster zeigen (wirkt nach /reload)", og("pet"), os_("pet"))
    B.FrameBlock(s, f, "pet")

    -- Boss.
    s.area("boss", "Boss")
    lead(s, "boss", "Texte, Symbole und Auren der Bossfenster frei anordnen; alle fünf teilen sich eine Einstellung")
    s.section("Bossfenster", "Ein- und Ausschalten wirkt nach /reload")
    s.check("Bossfenster zeigen (1–5)", og("boss"), os_("boss"))
    s.needs(og("boss"))
    s.row("Abstand der Bossfenster", UI.Stepper(f, og("groupGap"), os_("groupGap"), 0, 60, 1, px, apply, { edit = true }))
    B.FrameBlock(s, f, "boss")
    -- Debuffs beside the boss frames.
    if OF.BuildBossAuraOptions then OF.BuildBossAuraOptions(s, f) end

    -- With BoroUI's frames off the page is closed, and that is when Blizzard's frames show: this
    -- area without a chip keeps the link in reach then.
    s.area("blizzard", nil, { free = true })
    blizzardLink(s)
    f.searchItems[#f.searchItems] = nil  -- the search has the same line under "Allgemein"
    local onGate = f.onGate
    f.onGate = function(gated)
        if not gated and f.area == "blizzard" then
            f.area = "general"
            f.onArea("general")
        end
        onGate(gated)
    end
    return ns.PageHead.Finish(s, f, P.area)
end

-- Page "Gruppe und Raid".
function P.BuildGroup()
    local UI = ns.UI
    local OF = ns.OwnFramesModule
    local B = ns.OwnFramesBlocks
    local s, f = sheet("groupframes", P.GROUP_AREAS, function() return P.groupArea end, function(k) P.groupArea = k end)
    local function apply() OF:ApplyChanged() s.refresh() end

    -- Gruppe.
    s.area("party", "Gruppe")
    lead(s, "party", "Texte, Symbole und Auren der Gruppenfenster frei anordnen; alle vier teilen sich eine Einstellung")
    s.section("Gruppenfenster", "Ein- und Ausschalten wirkt nach /reload")
    s.check("Gruppenfenster zeigen (ich und 1–4)", og("party"), os_("party"))
    s.needs(og("party"))
    s.fine()
    s.check("Gruppenfenster immer zeigen, auch allein (mit mir)", og("partyAlways"), os_("partyAlways"), apply)
    s.check("Gruppe auch im Raid zeigen", og("partyInRaid"), os_("partyInRaid"), apply)
    s.fineEnd()
    s.check("Mich in der Gruppe zeigen", og("partySelf"), os_("partySelf"))
    s.sub("Liste oder Kacheln")
    -- One choice over style and direction.
    s.row("Anordnung", UI.Choice(f, { { "list", "Liste" }, { "horizontal", "Kacheln nebeneinander" },
        { "vertical", "Kacheln untereinander" } },
        function() return og("partyStyle")() == "tiles" and og("partyDir")() or "list" end,
        function(v)
            os_("partyStyle")(v == "list" and "list" or "tiles")
            if v ~= "list" then os_("partyDir")(v) end
        end, apply))
    s.fine()
    s.needs(function() return og("party")() and og("partyStyle")() == "tiles" end)
    s.row("Je Reihe", UI.Stepper(f, og("partyPerRow"), os_("partyPerRow"), 1, 5, 1, tostring, apply))
    s.needs(og("party"))
    s.row("Abstand", UI.Stepper(f, function() return ns.Config:Get("ownframes").partyGap or 8 end,
        os_("partyGap"), 0, 60, 1, px, apply, { edit = true }))
    s.fineEnd()
    s.action("Kacheln wie Blizzards Raidfenster einrichten", 300, "Kacheln, Größe und Texte wie Blizzards Gruppenkacheln",
        function() OF.ApplyTilePreset() s.refresh() end)
    B.FrameBlock(s, f, "party")
    ns.BlizzardPage.GroupTab(s)

    -- Raid (Modules/OwnFrames/RaidOptions.lua).
    s.area("raid", "Raid")
    if OF.Raid and OF.Raid.BuildOptions then
        s.bare()
        s.note("Größe, Design und Anordnung je Raidgröße. Den Designer einer Stufe öffnet ihr Knopf unter „Stufen nach Raidgröße“; Buffs, Debuffs und ihre Filter stehen im Bereich „Auren im Raid“.")
        raidTier, setTier = OF.Raid.BuildOptions(s, f)
    end

    -- Buffs and debuffs of the party rows, then those of a raid tier.
    s.area("auras", "Auren der Gruppe")
    B.DispelLink(s)
    OF.BuildAuraRoles(s, f)
    B.GroupAuras(s, f)
    s.area("raidauras", "Auren im Raid")
    B.DispelLink(s)
    OF.AuraRolesLink(s)
    if raidTier and OF.BuildRaidAuraOptions then
        OF.BuildRaidAuraOptions(s, f, raidTier, function()
            s.row("Stufe bearbeiten", UI.Dropdown(f, 220, OF.Raid.Choices, raidTier, setTier, function() s.refresh() end))
        end)
    end
    return ns.PageHead.Finish(s, f, P.groupArea)
end

-- Page "Zauberleisten": what all bars share, then a card per window.
function P.BuildCast()
    local UI, CL = ns.UI, ns.CastLayout
    local s, f = ns.PageHead.Sheet({ page = "castbars", tiles = {
        { "designer", "Designer", "Höhe, Symbol, Name, Restzeit, Funke und Latenz frei gestalten",
            function() if ns.CastDesigner then ns.CastDesigner.Open("player") end end, hot = true },
        { "move", "Leisten verschieben", "Eigenständige Zauberleisten an ihren Platz ziehen",
            function() ns.BlizzardPage.MoveOne("CastBar_player") end },
    } })
    if CL and CL.BuildSharedOptions then
        CL.BuildSharedOptions(s, f)
        CL.BuildBarCard(s, f, "player", { title = "Zauberleiste des Spielers" })
        CL.BuildBarCard(s, f, function() return castKey end, { title = "Zauberleisten an Ziel und Fokus",
            choose = { "Leiste", UI.Choice(f, { { "target", "Ziel" }, { "focus", "Fokus" } }, function() return castKey end,
                function(v) castKey = v end, function() s.refresh() end) } })
        CL.BuildBarCard(s, f, "pet", { title = "Zauberleiste des Begleiters" })
        CL.BuildBarCard(s, f, "boss", { title = "Zauberleisten der Bosse" })
    end
    return ns.PageHead.Finish(s, f, nil)
end
