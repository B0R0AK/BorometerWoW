local ns = BoroUI_NS
local L = ns.L

-- What the pages "Spieler, Ziel, Fokus" (UnitPage.lua), "Gruppe und Raid" (GroupPage.lua) and
-- "Zauberleisten" (CastPage.lua) share.
local P = {}
ns.OwnFramesPage = P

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
