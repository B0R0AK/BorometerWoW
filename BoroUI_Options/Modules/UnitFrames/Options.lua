local ns = BoroUI_NS
local L = ns.L

-- The page "Blizzard-Einheitenfenster".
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
    local UI = ns.UI
    local Head = ns.PageHead
    local s, f
    local function onChange() apply() if s then s.refresh() end end
    local own = Options.OwnOn()
    local tiles = {
        ns.BlizzardPage.MoveTile("Fenster verschieben", "Spieler, Ziel und Fokus an ihren Platz ziehen", "Holder_player"),
        { "editmode", "Edit Mode öffnen", "Rahmengröße und was Blizzard sonst an den Fenstern einstellt",
            function() Head.CloseSettings() end, macro = _G.SLASH_EDITMODE1 or "/editmode" },
    }
    if own then
        table.insert(tiles, 1, { "own", "BoroUIs Einheitenfenster öffnen", "Die eigenen Fenster sind an; dort stellst du sie ein",
            function() ns.Settings:Open("ownframes") end })
    end
    s, f = Head.Sheet({
        page = "unitframes", areas = Options.AREAS,
        get = function() return Options.area end, set = function(k) Options.area = k end,
        switch = { label = "Blizzards Einheitenfenster mit BoroUI-Skin",
            get = function() return ns.Config:IsModuleEnabled("UnitFrames") end,
            set = function(v) ns.Config:SetModuleEnabled("UnitFrames", v) end,
            hint = own and "Gilt nur ohne BoroUIs eigene Einheitenfenster – die sind gerade an, Blizzards Fenster also aus."
                or "Gilt, solange BoroUIs eigene Einheitenfenster aus sind. Ein- und Ausschalten wirkt nach /reload." },
        tiles = tiles,
    })
    f.ownOn = own  -- tests

    -- Fenster: a card per frame with what it shows and where it stands.
    s.area("frames", "Fenster")
    s.section("Alle vier Fenster", "Rahmen und Porträtring von Blizzard oder von BoroUI")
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
                replaced = "BoroUIs eigene Einheitenfenster ersetzen dieses Fenster; Platz und Größe stehen dort." })
        end
    end

    -- Aussehen: bars, health text, names and the frame (with the BoroUI frame).
    s.area("look", "Aussehen")
    local function getter(k) return function() return cfg()[k] end end
    local function setter(k) return function(v) cfg()[k] = v end end
    s.section("Balken und Rand", "Textur und Farben von Leben und Kraft, Rand der Platte dahinter")
    s.row("Textur", UI.Dropdown(f, 220, function() return ns.Look:BarChoices() end,
        getter("barTexture"), setter("barTexture"), onChange))
    s.row("Gegner und NPCs", UI.Choice(f, { { "reaction", "Reaktion" }, { "accent", "Akzent" },
        { "blizzard", "Blizzard" } }, getter("npcColor"), setter("npcColor"), onChange))
    s.row("Kraft (Mana, Wut …)", UI.Choice(f, { { "borometer", "Ruhig" }, { "blizzard", "Blizzard" } },
        getter("powerColor"), setter("powerColor"), onChange))
    s.row("Rand", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        getter("borderColor"), setter("borderColor"), onChange))
    s.note("Klassenfarbe nur bei Spielern; ist die Klasse im Kampf geheim, bleibt Blizzards Grün.")
    s.note("Textur, Farben, Schriften und Rahmen gelten mit dem BoroUI-Rahmen.")

    s.section("Lebenstext und Namen", "Zahl oder Prozent auf den Balken, Größe und Farbe der Texte")
    s.row("Lebenstext", UI.Choice(f, { { "blizzard", "Blizzard" }, { "numeric", "Zahl" }, { "percent", "Prozent" },
        { "both", "Beides" }, { "none", "Aus" } }, getter("text"), setter("text"), onChange))
    s.note("Die Anzeige ist Blizzards Einstellung „Statustext“ und gilt auch für Gruppenfenster.")
    s.fine()
    -- One size for the health text and the names; shows the health text's.
    s.row("Textgröße", UI.Stepper(f, getter("textSize"),
        function(v) cfg().textSize, cfg().nameSize = v, v end, 9, 16, 0.5, pt, onChange))
    s.fineEnd()
    s.row("Farbe der Namen", UI.Choice(f, { { "text", "Hell" }, { "class", "Klasse" }, { "accent", "Akzent" } },
        getter("nameColor"), setter("nameColor"), onChange))

    return Head.Finish(s, f, Options.area)
end

function Options:Refresh()
    local page = ns.Settings and ns.Settings.Page and ns.Settings.Page("unitframes")
    if page and page.Refresh then page:Refresh() end
end

function Options:Toggle()
    ns.Settings:Toggle("unitframes")
end
