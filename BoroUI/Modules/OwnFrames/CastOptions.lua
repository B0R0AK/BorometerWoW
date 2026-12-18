local _, ns = ...
local L = ns.L

-- Cast bar cards of the unit frame page.
local CL = ns.CastLayout

local function apply(s)
    if ns.CastBarModule then ns.CastBarModule:Apply() end
    local OF = ns.OwnFramesModule
    if OF and OF.ClassPower then OF.ClassPower.Apply() end
    if s then s.refresh() end
end

-- One choice for mode and side: below | above | veil | free.
function CL.PlaceChoice(key)
    local p = CL.Place(key)
    if p.mode == "free" then return "free" end
    return (p.side == "above" or p.side == "veil") and p.side or "below"
end
function CL.SetPlaceChoice(key, v)
    local p = CL.Place(key)
    if v == "free" then p.mode = "free" else p.mode, p.side = "attached", v end
end
CL.PLACE_CHOICES = { { "below", "Unter dem Fenster" }, { "above", "Über dem Fenster" },
    { "veil", "Im Fenster (Lichtkante)" }, { "free", "Eigenständig" } }

-- Card for one window's bar; key: a bar key or a getter.
function CL.BuildBarCard(s, f, key, opts)
    opts = opts or {}
    local UI = ns.UI
    local function k() return type(key) == "function" and key() or key end
    local function cast() return CL.Config() end
    local px = ns.Theme.Px
    local function ap() apply(s) end
    s.section(opts.title or "Zauberleiste", opts.note or "Am Fenster oder eigenständig mit eigenem Platz")
    if opts.choose then s.row(opts.choose[1], opts.choose[2]) end
    s.check("Zauberleiste zeigen", function() return cast()[k()] end, function(v) cast()[k()] = v end, ap)
    if k() == "player" and not opts.choose then
        s.check("Blizzards Zauberleiste ausblenden", function() return cast().hideBlizzardPlayer end,
            function(v) cast().hideBlizzardPlayer = v end, ap)
        s.check("Weichen, wenn ein anderes Addon die Zauberleiste ersetzt", function() return cast().yield ~= false end,
            function(v) cast().yield = v end, ap)
        if ns.CastBarModule.Replaced() then
            s.note("Gerade ersetzt ein anderes Addon Blizzards Zauberleiste. BoroUIs Leiste für den Spieler ist deshalb aus.")
        end
    end
    -- Place, gap and width follow "zeigen" and the chosen place.
    local function shown() return cast()[k()] and true or false end
    s.needs(shown)
    s.row("Platz", UI.Choice(f, CL.PLACE_CHOICES, function() return CL.PlaceChoice(k()) end,
        function(v) CL.SetPlaceChoice(k(), v) end, ap))
    s.needs(function() return shown() and CL.PlaceChoice(k()) ~= "free" and CL.PlaceChoice(k()) ~= "veil" end)
    s.row("Abstand zum Fenster", UI.Stepper(f, function() return CL.Place(k()).gap end,
        function(v) CL.Place(k()).gap = v end, -20, 60, 1, px, ap, { edit = true }))
    s.needs(function() return shown() and CL.PlaceChoice(k()) == "free" end)
    s.row("Breite, wenn eigenständig", UI.Stepper(f, function() return CL.Place(k()).width end,
        function(v) CL.Place(k()).width = v end, 40, 800, 1, px, ap, { edit = true }))
    s.needs(nil)
    s.action("Zauberleiste gestalten", 190, "Höhe, Symbol, Name, Restzeit, Funke und Latenz im Zauberleisten-Designer",
        function() if ns.CastDesigner then ns.CastDesigner.Open(k()) end end)
    s.note("Im Fenster (Lichtkante): der Lebensbalken selbst ist die Leiste. Ein heller Schleier mit Lichtkante läuft darüber, grau, wenn der Zauber nicht unterbrechbar ist; Symbol, Zauber und Restzeit stehen unten links. Höhe und Plätze aus dem Designer gelten hier nicht.")
    s.note("Eigenständig: die Leiste bekommt einen eigenen Platz im Verschiebemodus (Rechtsklick: Breite, Höhe, Platz). Umstellen wirkt sofort, im Kampf erst danach.")
end

function CL.BuildSharedOptions(s, f)
    local UI = ns.UI
    local function cast() return CL.Config() end
    local function cs(k) return function(v) cast()[k] = v end end
    local function ap() apply(s) end
    s.section("Für alle Zauberleisten", "Zauber anderer laufen über Blizzards Zeitobjekte, auch im Kampf")
    s.check("Alle Zauberleisten sehen aus wie die des Spielers", function() return cast().shared ~= false end, cs("shared"), ap)
    s.check("Kurz aufleuchten, wenn ein Zauber gelingt", function() return cast().flash ~= false end, cs("flash"), ap)
    s.check("Ticks bei kanalisierten Zaubern (nur deine Leiste)", function() return cast().ticks ~= false end, cs("ticks"), ap)
    -- The player's own list: "spell ID = ticks", separated by commas.
    local function listText()
        local ids, parts = {}, {}
        for id in pairs(cast().tickSpells or {}) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do parts[#parts + 1] = id .. "=" .. cast().tickSpells[id] end
        return table.concat(parts, ", ")
    end
    local box = UI.Input(f, 300, "z. B. 15407=3, 5143=5")
    local function read()
        local list = {}
        for id, n in box:GetText():gmatch("(%d+)%s*=%s*(%d+)") do list[tonumber(id)] = tonumber(n) end
        cast().tickSpells = list
        box:SetText(listText())
        ap()
    end
    box:HookScript("OnEnterPressed", read)
    box:HookScript("OnEditFocusLost", read)
    function box:Refresh() if not self:HasFocus() then self:SetText(listText()) end end
    s.needs(function() return cast().ticks ~= false end)
    s.row("Ticks je Zauber", box)
    s.needs(nil)
    f.tickBox = box  -- tests
    s.note("Ein Strich je Tick auf deiner Leiste, während du kanalisierst. Das Spiel verrät die Zahl der Ticks nicht: BoroUI nimmt einen Tick je Sekunde an. Stimmt das bei einem Zauber nicht, trag ihn hier ein: Zauber-ID, Gleichheitszeichen, Zahl der Ticks, mehrere mit Komma. Die ID steht im Tooltip des Zaubers (Seite „Tooltips“, „IDs in Tooltips zeigen“).")
    s.action("Zauberleisten gestalten", 190, "Öffnet den Zauberleisten-Designer mit der Leiste des Spielers",
        function() if ns.CastDesigner then ns.CastDesigner.Open("player") end end)

    s.section("Farben der Zauberleisten", "Je Zustand; nur das Spiel kennt im Kampf den Zustand, die Farbe setzt es selbst")
    local function color(state)
        return UI.ColorSwatch(f, function() return cast().colors[state] or CL.DEFAULT_COLORS[state] end, function(rgb)
            cast().colors[state] = rgb
        end, ap, function() return cast().colors[state] ~= nil end)
    end
    for _, st in ipairs(CL.STATES) do s.row(st[2], color(st[1])) end
    s.action("Farben der Zauberleisten zurücksetzen", 260, nil, function()
        wipe(cast().colors)
        ap()
    end)
end
