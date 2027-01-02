local ns = BoroUI_NS
local L = ns.L

-- The page "Blizzard-Einheitenfenster".
local Options = {}
ns.UnitFrameOptions = Options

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

local SWITCHES = { { "classColor", "Klassenfarbe", 76 }, { "portrait", "Porträt", 50 }, { "name", "Name", 44 },
    { "level", "Stufe", 44, true }, { "text", "Lebenstext", 64, true } }
-- The lines of the table: name, key in the profile, what the search finds.
local FRAMES = { { "Spieler", "player", "Spielerfenster" }, { "Ziel", "target", "Zielfenster" },
    { "Ziel des Ziels", "tot", "Das kleine Fenster neben dem Ziel" } }
local HOLDERS = { "player", "target", "focus" }

-- A switch of the table: which frame shows what; nil for a part the frame does not have.
local function cell(key, opt)
    if cfg()[key][opt] == nil then return end
    return function(line)
        return ns.UI.Check(line, 34, "", function() return cfg()[key][opt] end, function(v) cfg()[key][opt] = v end)
    end
end

local function parts(s, f, onChange)
    s.area("frames", "Fenster")
    s.section("Größe und Platz")
    if ns.Config:Get("ownframes").enabled then
        s.text("BoroUIs eigene Einheitenfenster ersetzen diese Fenster; Platz und Größe stehen dort.")
    else
        for _, key in ipairs(HOLDERS) do s.rows(ns.SizeRows.Holder(key)) end
        ns.BlizzardPage.HolderRows(s, f, "player", {})
    end
    -- Secure button in a plain frame: in combat only the button is taken out.
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(136, 24)
    local edit = ns.UI.EditModeButton(box, 136, function() ns.FlatHead.CloseSettings() end)
    edit:SetPoint("LEFT", 0, 0)
    f.editMode = edit  -- tests
    s.row("Blizzards Edit Mode", box)
    s.also("Edit Mode öffnen")
    s.note("Rahmengröße und was Blizzard sonst an den Fenstern einstellt")

    s.section("Fenster", "Was die Fenster zeigen; das Fokusfenster folgt Blizzard")
    s.check("BoroUI-Rahmen", function() return cfg().style end, function(v) cfg().style = v end, onChange)
    s.also("BoroUI-Rahmen (Blizzards Rahmen und Porträtring aus)")
    s.note("Statt Blizzards Rahmen und Porträtring. Aus: Blizzards Balken und Rahmen kommen nach /reload ganz zurück. "
        .. "Änderungen im Kampf wirken nach dem Kampf.")
    local cols, rows = {}, {}
    for i, sw in ipairs(SWITCHES) do cols[i] = { sw[2], sw[3], extra = sw[4] } end
    for i, fr in ipairs(FRAMES) do
        local row = { label = fr[1], also = fr[3] }
        for n, sw in ipairs(SWITCHES) do row[n] = cell(fr[2], sw[1]) end
        rows[i] = row
    end
    f.partTable = ns.RowTable.Add(s, f, { first = "Fenster", cols = cols, rows = rows, apply = onChange })
end

-- Bars, names and the frame, all with the BoroUI frame.
local function look(s, f, onChange)
    local UI = ns.UI
    local function getter(k) return function() return cfg()[k] end end
    local function setter(k) return function(v) cfg()[k] = v end end
    local function styled() return cfg().style end
    s.area("look", "Aussehen")
    s.section("Balken und Rand")
    s.needs(styled, "BoroUI-Rahmen")
    s.row("Textur", UI.SwatchPick(f, "bar", function() return ns.Look:BarChoices() end,
        getter("barTexture"), setter("barTexture"), onChange))
    s.wide()
    s.row("Gegner und NPCs", UI.Choice(f, { { "reaction", "Reaktion" }, { "accent", "Akzent" },
        { "blizzard", "Blizzard" } }, getter("npcColor"), setter("npcColor"), onChange))
    s.row("Kraft", UI.Choice(f, { { "borometer", "Ruhig" }, { "blizzard", "Blizzard" } },
        getter("powerColor"), setter("powerColor"), onChange))
    s.also("Kraft (Mana, Wut …)")
    s.row("Rand", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "class", "Klasse" } },
        getter("borderColor"), setter("borderColor"), onChange))
    s.note("Klassenfarbe nur bei Spielern; ist die Klasse im Kampf geheim, bleibt Blizzards Grün.")

    s.section("Texte")
    s.row("Lebenstext", UI.Choice(f, { { "blizzard", "Blizzard" }, { "numeric", "Zahl" }, { "percent", "Prozent" },
        { "both", "Beides" }, { "none", "Aus" } }, getter("text"), setter("text"), onChange))
    s.note("Die Anzeige ist Blizzards Einstellung „Statustext“ und gilt auch für Gruppenfenster.")
    s.needs(styled, "BoroUI-Rahmen")
    s.row("Farbe der Namen", UI.Choice(f, { { "text", "Hell" }, { "class", "Klasse" }, { "accent", "Akzent" } },
        getter("nameColor"), setter("nameColor"), onChange))
    s.more(true)
    -- One size for the health text and the names; shows the health text's.
    s.row("Schriftgröße", UI.Stepper(f, getter("textSize"),
        function(v) cfg().textSize, cfg().nameSize = v, v end, 9, 16, 0.5, pt, onChange))
    s.also("Textgröße")
end

function Options.Build()
    local own = Options.OwnOn()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    f.ownOn = own  -- tests
    local function onChange() apply() s.refresh() end
    parts(s, f, onChange)
    look(s, f, onChange)
    local buttons = { { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne("Holder_player") end,
        "Spieler, Ziel und Fokus an ihren Platz ziehen" } }
    if own then
        table.insert(buttons, 1, { "own", "Eigene Fenster", 110, function() ns.Settings:Open("ownframes") end,
            "BoroUIs eigene Fenster sind an; dort stellst du sie ein" })
    end
    ns.FlatHead.Attach(s, f, {
        title = "Blizzard-Einheitenfenster",
        preview = ns.UnitFramesPreview.Build,
        switch = { label = "Blizzards Einheitenfenster mit BoroUI-Skin", reload = true,
            get = function() return ns.Config:IsModuleEnabled("UnitFrames") end,
            set = function(v) ns.Config:SetModuleEnabled("UnitFrames", v) end, onChange = ns.Settings.RefreshNav,
            hint = own and "Gilt nur ohne BoroUIs eigene Einheitenfenster – die sind gerade an, Blizzards Fenster also aus."
                or "Gilt, solange BoroUIs eigene Einheitenfenster aus sind. Ein- und Ausschalten wirkt nach /reload." },
        buttons = buttons,
    })
    s.search("BoroUIs Einheitenfenster öffnen", f.head.buttons.own or f.switch)
    return s.finish()
end

function Options:Refresh()
    local page = ns.Settings and ns.Settings.Page and ns.Settings.Page("unitframes")
    if page and page.Refresh then page:Refresh() end
end

function Options:Toggle()
    ns.Settings:Toggle("unitframes")
end
