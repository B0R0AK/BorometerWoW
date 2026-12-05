local _, ns = ...
local L = ns.L

-- Settings page "Einheitenfenster": main switch, three action tiles, area chips; one area per window.
local P = {}
ns.OwnFramesPage = P
local Theme = ns.Theme
local C = Theme.color

P.AREAS = {
    { "general", "Allgemein" }, { "player", "Spieler" }, { "target", "Ziel und Fokus" }, { "pet", "Begleiter" },
    { "party", "Gruppe" }, { "raid", "Raid" }, { "boss", "Boss" }, { "cast", "Zauberleisten" },
    { "blizzard", "Blizzards Einheitenfenster" },
}
P.area = "general"
local targetKey = "target"   -- the window shown in "Ziel und Fokus"
local castKey = "target"     -- its cast bar (the target of target has none)
local raidTier               -- getter of the tier chosen in "Raid" (RaidOptions.lua)
local NAMES = { player = "Spieler", target = "Ziel", tot = "Ziel des Ziels", focus = "Fokus", pet = "Begleiter",
    party = "Gruppe", boss = "Boss" }

-- Designer buttons, whole texts (translated as one).
local OPEN = { player = "Designer für Spieler öffnen", target = "Designer für Ziel öffnen",
    tot = "Designer für Ziel des Ziels öffnen", focus = "Designer für Fokus öffnen", pet = "Designer für Begleiter öffnen",
    party = "Designer für Gruppe öffnen", boss = "Designer für Boss öffnen" }

-- Mover ids to areas.
local AREA_OF = { { "^Unit_player$", "player" }, { "^Unit_classpower$", "player" }, { "^CastBar_player$", "player" },
    { "^Unit_target$", "target" }, { "^Unit_tot$", "target" }, { "^Unit_focus$", "target" },
    { "^CastBar_target$", "target" }, { "^CastBar_focus$", "target" }, { "^Unit_pet$", "pet" },
    { "^CastBar_pet$", "pet" }, { "^Unit_party", "party" }, { "^Unit_raid", "raid" }, { "^Unit_boss", "boss" },
    { "^CastBar_boss", "boss" }, { "^RaidControl$", "party" } }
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

local HEAD_GAP, TILE_H = 10, 68

-- Place of the class resources; shared with the quick settings (QuickSettings.lua).
P.CLASSPOWER_POS = { "Platz", { { "below", "Unter dem Spielerfenster" }, { "above", "Über dem Spielerfenster" },
    { "free", "Frei" } } }

-- One state with the switch on the page "Module" (ModulesPage.FEATURES).
local function featureOn() return ns.ModulesPage.FeatureOn("OwnFrames") end

function P.Build()
    local Settings, UI = ns.Settings, ns.UI
    local OF = ns.OwnFramesModule
    local B = ns.OwnFramesBlocks
    local CL = ns.CastLayout
    local width = Settings.PAGE_W
    local start = featureOn()

    -- The chips first, to know the head's height.
    local chips = UI.Chips(UIParent, width, P.AREAS, function() return P.area end, function(k)
        local page = Settings.Page("ownframes")
        if page and page.SetArea then page.SetArea(k) end
    end)
    local chipsY = -(28 + 22 + TILE_H + 16)
    local headH = -chipsY + (chips:GetHeight() or 32) + 14
    local s, f = Settings.Sheet(width, { top = headH, area = P.area })
    chips:SetParent(f)
    chips:SetPoint("TOPLEFT", f, "TOPLEFT", 0, chipsY)

    -- Main switch.
    local function apply() OF:ApplyChanged() s.refresh() end
    local on = UI.Check(f, 420, "Eigene Einheitenfenster (Blizzards aus)", featureOn,
        function(v) ns.ModulesPage.SetFeature("OwnFrames", v) end, function() s.refresh() end)
    on:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -2)
    on.Refresh0 = on.Refresh
    function on:Refresh() self:Refresh0(featureOn() ~= start and L("nach /reload") or nil) end
    s.watch(on)
    s.search("Eigene Einheitenfenster (Blizzards aus)", on)
    local onHint = Theme:Text(f, nil, C.dimmer, "hint")
    onHint:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -26)
    onHint:SetText(L("Spieler, Ziel, Fokus, Begleiter, Gruppe, Raid und Boss. Ein- und Ausschalten wirkt nach /reload."))

    -- Action tiles.
    local tw = math.floor((width - 2 * HEAD_GAP) / 3)
    local designer = UI.ActionTile(f, tw, TILE_H, "Designer", "Texte, Symbole und Auren je Fenster frei anordnen",
        function() P.OpenDesigner(areaFrame(P.area)) end, { hot = true })
    designer:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -50)
    local preview = UI.ActionTile(f, tw, TILE_H, "Vorschau", "Alle Fenster mit Beispielwerten zeigen, bis zum Kampf",
        function() if OF.SetPreview then OF.SetPreview(not OF.IsPreview()) end end)
    preview:SetPoint("TOPLEFT", designer, "TOPRIGHT", HEAD_GAP, 0)
    local move = UI.ActionTile(f, tw, TILE_H, "Fenster verschieben", "Fenster, Zauberleisten und Ressourcen an ihren Platz ziehen",
        function() ns.BlizzardPage.MoveOne(P.MoverOf(P.area)) end)
    move:SetPoint("TOPLEFT", preview, "TOPRIGHT", HEAD_GAP, 0)
    f.tiles = { designer = designer, preview = preview, move = move }
    f.chips = chips
    for _, t in ipairs({ designer, preview, move }) do s.search(t.searchText, t, t.searchHint) end
    local function previewState()
        local shown = OF.IsPreview and OF.IsPreview() and true or false
        preview:SetOn(shown, shown and "An" or "Aus")
    end
    OF.onPreview = previewState
    previewState()
    local function designerText()
        local k = areaFrame(P.area)
        local name = k and (NAMES[k] or (OF.Raid and OF.Raid.IsTier(k) and "Raid")) or nil
        designer.text:SetText(name and L("Texte, Symbole und Auren für „%s“ frei anordnen"):format(L(name))
            or L("Texte, Symbole und Auren je Fenster frei anordnen"))
    end
    f.onArea = function(k)
        P.area = k
        chips:Refresh()
        designerText()
    end

    -- Allgemein.
    s.area("general", "Allgemein")
    B.General(s, f)
    B.DispelGlow(s, f)
    B.DesignerOnly(s, f, function() P.OpenDesigner(areaFrame(P.area)) end)

    -- Spieler.
    s.area("player", "Spieler")
    lead(s, "player", "Texte, Symbole und Auren des Spielerfensters frei anordnen")
    B.FrameBlock(s, f, "player")
    -- Class resources and totems under the player frame.
    s.section("Klassenressourcen", "Blizzards Leisten (Combopunkte, Runen, Heilige Kraft, Totems …) am Spielerfenster")
    local function cpApply() if OF.ClassPower then OF.ClassPower.Apply() end s.refresh() end
    s.check("Klassenressourcen und Totems zeigen", function() return ns.Config:Get("ownframes").classPower end,
        function(v) ns.Config:Get("ownframes").classPower = v end, cpApply)
    s.needs(function() return ns.Config:Get("ownframes").classPower ~= false end)
    -- "Frei": a place of its own in the move mode.
    s.row(P.CLASSPOWER_POS[1], UI.Choice(f, P.CLASSPOWER_POS[2], function() return ns.Config:Get("ownframes").classPowerPos end,
        function(v) ns.Config:Get("ownframes").classPowerPos = v end, cpApply))
    s.note("„Frei“: die Leisten bekommen im Verschiebemodus einen eigenen Platz, z. B. zwischen Spieler- und Zielfenster.")
    if CL and CL.BuildBarCard then CL.BuildBarCard(s, f, "player") end
    B.BuffTint(s, f, "player")

    -- Ziel und Fokus.
    s.area("target", "Ziel und Fokus")
    s.bare()
    s.row("Fenster", UI.Choice(f, { { "target", "Ziel" }, { "tot", "Ziel des Ziels" }, { "focus", "Fokus" } },
        function() return targetKey end, function(v)
            targetKey = v
            if v ~= "tot" then castKey = v end
        end, function() s.refresh() designerText() end))
    local tfDesigner = s.action(OPEN.target, 250, "Größe, Texte und Färbung darunter gelten für das gewählte Fenster",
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
    s.row("Symbolgröße", UI.Stepper(f, ag("size"), as("size"), 14, 40, 1, function(v) return ("%d\194\160px"):format(v) end,
        apply))
    if CL and CL.BuildBarCard then
        CL.BuildBarCard(s, f, function() return castKey end, { title = "Zauberleisten an Ziel und Fokus",
            choose = { "Leiste", UI.Choice(f, { { "target", "Ziel" }, { "focus", "Fokus" } }, function() return castKey end,
                function(v) castKey = v end, function() s.refresh() end) } })
    end
    B.BuffTint(s, f, function() return targetKey end)

    -- Begleiter.
    s.area("pet", "Begleiter")
    lead(s, "pet", "Texte, Symbole und Auren des Begleiterfensters frei anordnen")
    s.section("Begleiterfenster", "Ein- und Ausschalten wirkt nach /reload")
    s.check("Begleiterfenster zeigen", function() return ns.Config:Get("ownframes").pet end,
        function(v) ns.Config:Get("ownframes").pet = v end)
    B.FrameBlock(s, f, "pet")
    if CL and CL.BuildBarCard then CL.BuildBarCard(s, f, "pet") end
    B.BuffTint(s, f, "pet")

    -- Gruppe.
    s.area("party", "Gruppe")
    lead(s, "party", "Texte, Symbole und Auren der Gruppenfenster frei anordnen; alle vier teilen sich eine Einstellung")
    local function og(k) return function() return ns.Config:Get("ownframes")[k] end end
    local function os_(k) return function(v) ns.Config:Get("ownframes")[k] = v end end
    s.section("Gruppenfenster", "Ein- und Ausschalten wirkt nach /reload")
    s.check("Gruppenfenster zeigen (ich und 1–4)", og("party"), os_("party"))
    s.skip(0)  -- the master alone on its line
    s.needs(og("party"))
    s.check("Mich in der Gruppe zeigen", og("partySelf"), os_("partySelf"))
    s.check("Gruppenfenster immer zeigen, auch allein (mit mir)", og("partyAlways"), os_("partyAlways"))
    s.check("Gruppe auch im Schlachtzug zeigen", og("partyInRaid"), os_("partyInRaid"))
    s.sub("Liste oder Kacheln")
    s.row("Gruppe als", UI.Choice(f, { { "list", "Liste" }, { "tiles", "Kacheln" } }, og("partyStyle"), os_("partyStyle"), apply))
    s.row("Kacheln", UI.Choice(f, { { "horizontal", "Nebeneinander" }, { "vertical", "Untereinander" } },
        og("partyDir"), os_("partyDir"), apply))
    s.row("Je Reihe", UI.Stepper(f, og("partyPerRow"), os_("partyPerRow"), 1, 5, 1, tostring, apply))
    s.row("Abstand", UI.Stepper(f, function() local o = ns.Config:Get("ownframes") return o.partyGap or o.groupGap or 8 end,
        os_("partyGap"), 0, 60, 1, function(v) return ("%d\194\160px"):format(v) end, apply, { edit = true }))
    s.action("Kacheln wie Blizzards Raidfenster einrichten", 300, "Kacheln, Größe und Texte wie Blizzards Gruppenkacheln",
        function() OF.ApplyTilePreset() s.refresh() end)
    B.FrameBlock(s, f, "party")
    B.GroupAuras(s, f)
    B.BuffTint(s, f, "party")
    ns.BlizzardPage.GroupTab(s)

    -- Raid (Modules/OwnFrames/RaidOptions.lua).
    s.area("raid", "Raid")
    if OF.Raid and OF.Raid.BuildOptions then
        s.bare()
        s.note("Größe, Design und Anordnung je Raidgröße. Den Designer einer Stufe öffnet ihr Knopf unter „Stufen nach Raidgröße“; die Färbung durch Debuffs steht unter „Allgemein“.")
        raidTier = OF.Raid.BuildOptions(s, f)
        -- Auras of the chosen tier.
        if raidTier and OF.BuildRaidAuraOptions then OF.BuildRaidAuraOptions(s, f, raidTier) end
        if raidTier then B.BuffTint(s, f, raidTier) end
    end

    -- Boss.
    s.area("boss", "Boss")
    lead(s, "boss", "Texte, Symbole und Auren der Bossfenster frei anordnen; alle fünf teilen sich eine Einstellung")
    s.section("Bossfenster", "Ein- und Ausschalten wirkt nach /reload")
    s.check("Bossfenster zeigen (1–5)", og("boss"), os_("boss"))
    s.needs(og("boss"))
    s.row("Abstand der Bossfenster", UI.Stepper(f, og("groupGap"), os_("groupGap"), 0, 60, 1,
        function(v) return ("%d\194\160px"):format(v) end, apply, { edit = true }))
    B.FrameBlock(s, f, "boss")
    -- Debuffs beside the boss frames.
    if OF.BuildBossAuraOptions then OF.BuildBossAuraOptions(s, f) end
    if CL and CL.BuildBarCard then CL.BuildBarCard(s, f, "boss") end
    B.BuffTint(s, f, "boss")

    -- Zauberleisten.
    s.area("cast", "Zauberleisten")
    if CL and CL.BuildSharedOptions then CL.BuildSharedOptions(s, f) end

    -- Blizzards Fenster: their skin has a page of its own, opened from here.
    s.area("blizzard", "Blizzards Einheitenfenster", { free = true })
    s.section("Aussehen und Platz", "Spieler, Ziel und Fokus von Blizzard, wenn BoroUIs eigene aus sind")
    s.note("Blizzards Fenster sind nur zu sehen, solange BoroUIs eigene Einheitenfenster aus sind. Ihr Aussehen "
        .. "im BoroUI-Look und ihr Platz stehen auf einer eigenen Seite.")
    s.action("Blizzards Fenster einstellen", 220, "Rahmen, Balken, Texte und Platz von Blizzards Fenstern",
        function() ns.Settings:Open("unitframes") end)

    f.onArea(P.area)
    return s.finish()
end
