local _, ns = ...

-- The page "Weltkarte" (key "worldmap"; redesign 02.12.2026 like the pages of "Boroframes", wish:
-- "dass jeder Button klar ist, was er macht"): BoroUI's additions on Blizzard's world map
-- (Modules/WorldMap/MapExtras.lua). A small page: the head with the module's switch and one tile
-- that opens the map, one card with the two additions and a note. No areas.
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

    s.section("Auf der Karte", "Was BoroUI auf Blizzards Weltkarte zeichnet")
    s.check("Dungeoneingänge zeigen (Blizzards Kartensymbole)", cfgGet("dungeons"), cfgSet("dungeons"), mapx)
    s.check("Angrenzende Gebiete an der Grenze beschriften (Klick öffnet sie)", cfgGet("neighbors"),
        cfgSet("neighbors"), mapx)
    s.section("Gut zu wissen")
    s.note("Mit Leatrix Maps oder Leatrix Plus zeichnet BoroUI beides nicht selbst: Leatrix zeigt Eingänge und "
        .. "Übergänge genauer. Blizzards eigene Eingangssymbole schaltest du auf der Weltkarte im Filtermenü oben rechts.")
    s.note("Das Fenster der Karte verschieben: Seite „Werkzeuge“, Karte „Blizzard-Fenster ziehen“.")
    return Head.Finish(s, f, nil)
end
