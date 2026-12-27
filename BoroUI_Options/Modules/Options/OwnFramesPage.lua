local ns = BoroUI_NS
local L = ns.L

-- Settings page "Zauberleisten", and what the pages "Spieler, Ziel, Fokus" (UnitPage.lua) and
-- "Gruppe und Raid" (GroupPage.lua) share with it.
local P = {}
ns.OwnFramesPage = P

local castKey = "target"     -- the bar shown in "Zauberleisten an Ziel und Fokus"
P.NAMES = { player = "Spieler", target = "Ziel", tot = "Ziel des Ziels", focus = "Fokus", pet = "Begleiter",
    party = "Gruppe", boss = "Boss" }

-- Mover ids to areas.
local AREA_OF = { { "^Unit_player$", "player" }, { "^Unit_classpower$", "player" },
    { "^Unit_target$", "target" }, { "^Unit_tot$", "tot" }, { "^Unit_focus$", "focus" }, { "^Unit_pet$", "pet" },
    { "^Unit_party", "party" }, { "^Unit_raid", "raid" }, { "^Unit_boss", "boss" }, { "^RaidControl$", "tab" } }
function P.AreaOf(id)
    if type(id) ~= "string" then return nil end
    for _, a in ipairs(AREA_OF) do if id:find(a[1]) then return a[2] end end
end

-- The mover the button "Verschieben" selects for an area.
function P.MoverOf(area)
    if area == "raid" then return "Unit_" .. ns.OwnFramesModule.Raid.Picked() end
    return "Unit_" .. (P.NAMES[area] and area or "player")
end

-- The frame each area's designer opens with (nil: the one shown last).
local function areaFrame(area)
    if area == "raid" then return ns.OwnFramesModule.Raid.Picked() end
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
