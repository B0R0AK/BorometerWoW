local _, ns = ...
local L = ns.L

-- The page "Blizzard-Einheitenfenster" (key "unitframes", /boro frames; redesign 02.12.2026 like
-- the pages of "Boroframes", wishes: "dass jeder Button klar ist, was er macht" and "warum muss
-- ich in mehreren Bereichen klicken um Party Frames zu bearbeiten"): Blizzard's player, target,
-- target-of-target and focus frames in BoroUI's look (UnitFrames.lua) and placed by BoroUI
-- (Core/Holder.lua, before on the page "Blizzard-Rahmen"). It only counts while BoroUI's own unit
-- frames are off: the head says so and leads to them. Areas by the thing: Fenster (one card per
-- frame: what it shows, its place and scale), Aussehen (bars, health text, names, frame).
local Options = {}
ns.UnitFrameOptions = Options

Options.AREAS = { { "frames", "Fenster" }, { "look", "Aussehen" } }
Options.area = "frames"

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode).
function Options.AreaOf(id)
    if id == "Holder_player" or id == "Holder_target" or id == "Holder_focus" then return "frames" end
end

local function cfg() return ns.Config:Get("unitframes") end
local function apply() if ns.UnitFrames then ns.UnitFrames:Apply() end end
local function pt(v) return ("%s pt"):format((v % 1 == 0) and ("%d"):format(v) or ("%.1f"):format(v)) end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

-- BoroUI's own unit frames run (then Blizzard's frames are off and this page waits).
function Options.OwnOn()
    return ns.Config:IsModuleEnabled("OwnFrames") and ns.Config:Get("ownframes").enabled and true or false
end

local SWITCHES = { { "classColor", "Leben in Klassenfarbe" }, { "portrait", "Porträt" }, { "name", "Name" },
    { "level", "Stufe" }, { "text", "Lebenstext" } }
-- Per frame: the card, its skin key (nil: no switches) and its holder.
local FRAMES = {
    { "Spieler", "Dein eigenes Fenster", skin = "player", holder = "player",
        hold = "Spielerfenster von BoroUI platzieren", move = "Spielerfenster verschieben" },
    { "Ziel", "Das Fenster deines Ziels", skin = "target", holder = "target",
        hold = "Zielfenster von BoroUI platzieren", move = "Zielfenster verschieben" },
    { "Ziel des Ziels", "Das kleine Fenster neben dem Ziel", skin = "tot" },
    { "Fokus", "Das Fenster deines Fokus", holder = "focus",
        hold = "Fokusfenster von BoroUI platzieren", move = "Fokusfenster verschieben" },
}

function Options.Build()
    local UI, K = ns.UI, ns.DesignKit
    local Head = ns.PageHead
    local s, f
    local function onChange() apply() if s then s.refresh() end end
    local own = Options.OwnOn()
    local tiles = {
        { "move", "Fenster verschieben", "Spieler, Ziel und Fokus an ihren Platz ziehen",
            function() if ns.Hub then ns.Hub:ToggleMovers() end end },
        { "editmode", "Edit Mode öffnen", "Rahmengröße und was Blizzard sonst an den Fenstern einstellt",
            function() Head.CloseSettings() end, macro = _G.SLASH_EDITMODE1 or "/editmode" },
    }
    if own then
        table.insert(tiles, 1, { "own", "BoroUIs Unitframes öffnen", "Die eigenen Fenster sind an; dort stellst du sie ein",
            function() ns.Settings:Open("ownframes") end })
    end
    s, f = Head.Sheet({
        page = "unitframes", areas = Options.AREAS,
        get = function() return Options.area end, set = function(k) Options.area = k end,
        switch = { label = "Blizzards Einheitenfenster im BoroUI-Look",
            get = function() return ns.Config:IsModuleEnabled("UnitFrames") end,
            set = function(v) ns.Config:SetModuleEnabled("UnitFrames", v) end,
            hint = own and "Gilt nur ohne BoroUIs eigene Unitframes – die sind gerade an, Blizzards Fenster also aus."
                or "Gilt, solange BoroUIs eigene Unitframes aus sind. Ein- und Ausschalten wirkt nach /reload." },
        tiles = tiles,
    })
    f.ownOn = own  -- tests

    -- Fenster: a card per frame with what it shows and where it stands.
    s.area("frames", "Fenster")
    s.section("Alle Fenster", "Rahmen und Porträtring von Blizzard oder von BoroUI")
    s.check("BoroUI-Rahmen (Blizzards Rahmen und Porträtring aus)", function() return cfg().style end,
        function(v) cfg().style = v end, onChange)
    s.note("Aus: Blizzards Balken und Rahmen kommen nach /reload ganz zurück. Änderungen im Kampf wirken nach dem Kampf.")
    for _, fr in ipairs(FRAMES) do
        s.section(fr[1], fr[2])
        if fr.skin then
            s.sub("Zeigen")
            for _, sw in ipairs(SWITCHES) do
                local key, opt = fr.skin, sw[1]
                if cfg()[key][opt] ~= nil then
                    s.check(sw[2], function() return cfg()[key][opt] end, function(v) cfg()[key][opt] = v end, onChange)
                end
            end
        end
        if fr.holder then
            s.sub("Platz und Größe")
            ns.BlizzardPage.HolderRows(s, f, fr.holder, { hold = fr.hold, move = fr.move,
                replaced = "BoroUIs eigene Unitframes ersetzen dieses Fenster; Platz und Größe stehen dort." })
        end
    end

    -- Aussehen: bars, health text, names and the frame (with the BoroUI frame).
    s.area("look", "Aussehen")
    local function getter(k) return function() return cfg()[k] end end
    local function setter(k) return function(v) cfg()[k] = v end end
    -- Font and outline: the shared pickers of the designers (DesignKit.lua); "Wie alle" is stored
    -- as "all" (BoroUI's text face, the outline from "Aussehen").
    local function textGet(fontKey, edgeKey)
        return function(field)
            local v = cfg()[field == "font" and fontKey or edgeKey]
            return v ~= "all" and v or nil
        end
    end
    local function textSet(fontKey, edgeKey)
        return function(field, v) cfg()[field == "font" and fontKey or edgeKey] = v or "all" end
    end
    s.section("Balken", "Textur und Farben von Leben und Kraft")
    s.row("Textur", UI.Dropdown(f, 220, function() return ns.Look:BarChoices() end,
        getter("barTexture"), setter("barTexture"), onChange))
    s.row("Gegner und NPCs", UI.Choice(f, { { "reaction", "Reaktion" }, { "accent", "Akzent" },
        { "blizzard", "Blizzard" } }, getter("npcColor"), setter("npcColor"), onChange))
    s.row("Kraft (Mana, Wut …)", UI.Choice(f, { { "borometer", "Ruhig" }, { "blizzard", "Blizzard" } },
        getter("powerColor"), setter("powerColor"), onChange))
    s.note("Klassenfarbe nur bei Spielern; ist die Klasse im Kampf geheim, bleibt Blizzards Grün.")

    s.section("Lebenstext", "Zahl oder Prozent auf den Balken")
    s.row("Anzeige", UI.Choice(f, { { "blizzard", "Blizzard" }, { "numeric", "Zahl" }, { "percent", "Prozent" },
        { "both", "Beides" }, { "none", "Aus" } }, getter("text"), setter("text"), onChange))
    s.row("Schrift", K.FontPicker(f, 220, textGet("textFont", "textEdge"), textSet("textFont", "textEdge"), onChange))
    s.row("Kontur", K.OutlinePicker(f, 220, textGet("textFont", "textEdge"), textSet("textFont", "textEdge"), onChange))
    s.row("Größe", UI.Stepper(f, getter("textSize"), setter("textSize"), 8, 16, 0.5, pt, onChange))
    s.note("Die Anzeige ist Blizzards Einstellung „Statustext“ und gilt auch für Gruppenfenster.")

    s.section("Namen", "Schrift und Farbe der Namen")
    s.row("Schrift", K.FontPicker(f, 220, textGet("nameFont", "nameEdge"), textSet("nameFont", "nameEdge"), onChange))
    s.row("Größe", UI.Stepper(f, getter("nameSize"), setter("nameSize"), 9, 18, 0.5, pt, onChange))
    s.row("Farbe", UI.Choice(f, { { "text", "Hell" }, { "class", "Klasse" }, { "accent", "Akzent" } },
        getter("nameColor"), setter("nameColor"), onChange))

    s.section("Platte und Rand", "Die Platte hinter den Balken (mit dem BoroUI-Rahmen)")
    s.row("Deckkraft", UI.Stepper(f, getter("plateAlpha"), setter("plateAlpha"), 0.2, 1, 0.05, pct, onChange))
    s.row("Rahmenfarbe", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        getter("borderColor"), setter("borderColor"), onChange))
    s.check("Stufe als Abzeichen", getter("badge"), setter("badge"), onChange)
    s.note("Textur, Farben, Schriften und Rahmen gelten mit dem BoroUI-Rahmen.")

    return Head.Finish(s, f, Options.area)
end

function Options:Refresh()
    local page = ns.Settings and ns.Settings.Page and ns.Settings.Page("unitframes")
    if page and page.Refresh then page:Refresh() end
end

function Options:Toggle()
    ns.Settings:Toggle("unitframes")
end
