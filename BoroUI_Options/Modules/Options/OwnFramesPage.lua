local ns = BoroUI_NS
local L = ns.L

-- Settings pages "Gruppe und Raid" and "Zauberleisten", and what the page "Spieler, Ziel, Fokus"
-- (UnitPage.lua) shares with them.
local P = {}
ns.OwnFramesPage = P

P.GROUP_AREAS = { { "party", "Gruppe" }, { "raid", "Raid" }, { "auras", "Auren der Gruppe" }, { "raidauras", "Auren im Raid" } }
P.groupArea = "party"
local castKey = "target"     -- the bar shown in "Zauberleisten an Ziel und Fokus"
local raidTier, setTier      -- getter and setter of the tier chosen in "Raid" (RaidOptions.lua)
P.NAMES = { player = "Spieler", target = "Ziel", tot = "Ziel des Ziels", focus = "Fokus", pet = "Begleiter",
    party = "Gruppe", boss = "Boss" }

-- Mover ids to areas.
local AREA_OF = { { "^Unit_player$", "player" }, { "^Unit_classpower$", "player" },
    { "^Unit_target$", "target" }, { "^Unit_tot$", "tot" }, { "^Unit_focus$", "focus" }, { "^Unit_pet$", "pet" },
    { "^Unit_party", "party" }, { "^Unit_raid", "raid" }, { "^Unit_boss", "boss" }, { "^RaidControl$", "party" } }
function P.AreaOf(id)
    if type(id) ~= "string" then return nil end
    for _, a in ipairs(AREA_OF) do if id:find(a[1]) then return a[2] end end
end

-- The mover the tile "Fenster verschieben" selects for an area.
function P.MoverOf(area)
    if area == "raid" then
        local tier = raidTier and raidTier()
        return "Unit_" .. (tier or "raid")
    end
    return "Unit_" .. (P.NAMES[area] and area or "player")
end

-- The frame each area's designer opens with (nil: the one shown last).
local function areaFrame(area)
    if area == "raid" then return raidTier and raidTier() or nil end
    if P.NAMES[area] then return area end
end
P.AreaFrame = areaFrame  -- tests

-- Opens the designer with a window.
function P.OpenDesigner(key)
    local D = ns.OwnFramesModule and ns.OwnFramesModule.Designer
    if D then D.Open(key) end
end

-- Place of the class resources; shared with the quick settings (QuickSettings.lua).
P.CLASSPOWER_POS = { "Platz", { { "below", "Unter dem Spielerfenster" }, { "above", "Über dem Spielerfenster" },
    { "free", "Frei" } } }

local function og(k) return function() return ns.Config:Get("ownframes")[k] end end
local function os_(k) return function(v) ns.Config:Get("ownframes")[k] = v end end
local px = function(v) return ("%d\194\160px"):format(v) end

-- Everything that shows whether the preview runs: calls its SetOn(on, "An" or "Aus").
local previews = {}
function P.WatchPreview(button)
    local OF = ns.OwnFramesModule
    previews[#previews + 1] = button
    OF.onPreview = function()
        local shown = OF.IsPreview and OF.IsPreview() and true or false
        for _, t in ipairs(previews) do t:SetOn(shown, shown and "An" or "Aus") end
    end
    OF.onPreview()
end

-- Head of the group page: designer, preview, move; get() names the open area.
local function sheet(page, areas, get, set)
    local OF = ns.OwnFramesModule
    local s, f
    local function designerText()
        local k = areaFrame(get())
        local name = k and (P.NAMES[k] or (OF.Raid and OF.Raid.IsTier(k) and "Raid")) or nil
        f.tiles.designer.text:SetText(name and L("Texte, Symbole und Auren für „%s“ frei anordnen"):format(L(name))
            or L("Texte, Symbole und Auren je Fenster frei anordnen"))
    end
    s, f = ns.PageHead.Sheet({ page = page, areas = areas, get = get, set = set, onArea = designerText,
        tiles = {
            { "designer", "Designer", "Texte, Symbole und Auren je Fenster frei anordnen",
                function() P.OpenDesigner(areaFrame(get())) end, hot = true },
            { "preview", "Vorschau", "Alle Fenster mit Beispielwerten zeigen, bis zum Kampf",
                function() if OF.SetPreview then OF.SetPreview(not OF.IsPreview()) end end },
            { "move", "Fenster verschieben", "Fenster, Zauberleisten und Ressourcen an ihren Platz ziehen",
                function() ns.BlizzardPage.MoveOne(P.MoverOf(get())) end },
        } })
    P.WatchPreview(f.tiles.preview)
    return s, f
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
    s.bare()
    s.action("Designer für Gruppe öffnen", 250, "Texte, Symbole und Auren der Gruppenfenster frei anordnen; alle vier teilen sich eine Einstellung",
        function() P.OpenDesigner("party") end)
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
