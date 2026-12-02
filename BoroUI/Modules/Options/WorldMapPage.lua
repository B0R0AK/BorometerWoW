local _, ns = ...

-- The page "Weltkarte" (key "worldmap"; redesign 02.12.2026 like the pages of "Boroframes", wish:
-- "dass jeder Button klar ist, was er macht"): BoroUI's additions on Blizzard's world map
-- (Modules/WorldMap/MapExtras.lua) and how they look. The look of the window itself (card,
-- navigation, quest log) is the skin "Weltkarte"; the page leads to its switch.
local P = {}
ns.WorldMapPage = P

local function cfgGet(key) return function() return ns.Config:Get("worldmap")[key] end end
local function cfgSet(key) return function(v) ns.Config:Get("worldmap")[key] = v end end

function P.Build()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "worldmap",
        switch = { label = "Zusätze auf der Weltkarte",
            get = function() return ns.Config:IsModuleEnabled("MapExtras") end,
            set = function(v) ns.Config:SetModuleEnabled("MapExtras", v) end,
            hint = "Dungeoneingänge und beschriftete Nachbargebiete auf Blizzards Karte. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "open", "Weltkarte öffnen", "Die Zusätze gleich auf der Karte ansehen",
                function()
                    Head.CloseSettings()
                    if ToggleWorldMap then ToggleWorldMap() end
                end },
        },
    })
    local function mapx() local m = ns:GetModule("MapExtras") if m and m.Apply then m:Apply() end end

    local UI = ns.UI
    s.section("Auf der Karte", "Was BoroUI auf Blizzards Weltkarte zeichnet")
    s.check("Dungeoneingänge zeigen (Blizzards Kartensymbole)", cfgGet("dungeons"), cfgSet("dungeons"), mapx)
    s.check("Angrenzende Gebiete an der Grenze beschriften (Klick öffnet sie)", cfgGet("neighbors"),
        cfgSet("neighbors"), mapx)
    s.check("Namen unter den Dungeoneingängen zeigen", cfgGet("entranceNames"), cfgSet("entranceNames"), mapx)

    s.section("Aussehen der Schilder und Symbole", "Gilt für BoroUIs Schilder der Nachbargebiete und die Eingangssymbole")
    s.row("Schilder der Nachbargebiete", UI.Choice(f, { { "plate", "Dunkle Platte" }, { "text", "Nur Schrift" } },
        cfgGet("signStyle"), cfgSet("signStyle"), mapx))
    s.row("Größe von Schildern und Symbolen", UI.Stepper(f,
        function() return math.floor((ns.Config:Get("worldmap").pinScale or 1) * 100 + 0.5) end,
        function(v) ns.Config:Get("worldmap").pinScale = v / 100 end, 70, 160, 10,
        function(v) return ("%d %%"):format(v) end, mapx))
    s.row("Kontur der Schrift auf der Karte", UI.Dropdown(f, 200, function() return ns.Look:OutlineChoices(true) end,
        cfgGet("textEdge"), cfgSet("textEdge"), mapx))

    s.section("Fenster der Karte")
    s.note("Platte, Titelband, Navigationsleiste, Knöpfe an der Karte und das Questlog daneben gehören zum Skin "
        .. "„Weltkarte“. Ein- und Ausschalten wirkt nach /reload.")
    s.action("Zu „Fenster und Skins“", 200, "Dort steht der Schalter des Skins „Weltkarte“ und das Aussehen aller Fenster",
        function() ns.Settings:Open("windows") end)

    s.section("Gut zu wissen")
    s.note("Mit Leatrix Maps oder Leatrix Plus zeichnet BoroUI beides nicht selbst: Leatrix zeigt Eingänge und "
        .. "Übergänge genauer. Blizzards eigene Eingangssymbole schaltest du auf der Weltkarte im Filtermenü oben rechts.")
    s.note("Das Fenster der Karte verschieben: Seite „Werkzeuge“, Karte „Blizzard-Fenster ziehen“.")
    return Head.Finish(s, f, nil)
end
