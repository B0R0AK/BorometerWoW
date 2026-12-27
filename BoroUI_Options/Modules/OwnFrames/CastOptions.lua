local ns = BoroUI_NS

-- Rows of the cast bars, on their own page (CastPage.lua) and with their window (UnitPage.lua).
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
    { "veil", "Im Fenster" }, { "free", "Eigenständig" } }

CL.PLACE_HELP = "Im Fenster: der Lebensbalken selbst ist die Leiste, Höhe und Plätze aus dem Designer gelten dann nicht. Eigenständig: die Leiste bekommt einen eigenen Platz im Bearbeitungsmodus."

-- The windows with a stored cast bar.
local function barKeys()
    local c, out = CL.Config(), {}
    for _, k in ipairs({ "player", "target", "focus", "pet", "boss" }) do
        if c[k] ~= nil and c.place and c.place[k] then out[#out + 1] = k end
    end
    return out
end

-- Only the player's bar: what happens with Blizzard's own.
function CL.BuildYield(s)
    local function cast() return CL.Config() end
    s.check("Blizzards Zauberleiste ausblenden", function() return cast().hideBlizzardPlayer end,
        function(v) cast().hideBlizzardPlayer = v end, function() apply(s) end)
    s.check("Weichen, wenn ein anderes Addon die Zauberleiste ersetzt", function() return cast().yield ~= false end,
        function(v) cast().yield = v end, function() apply(s) end)
    if ns.CastBarModule.Replaced() then
        s.text("Gerade ersetzt ein anderes Addon Blizzards Zauberleiste. BoroUIs Leiste für den Spieler ist deshalb aus.")
    end
end

-- The rows of one bar. key(): the picked bar; opts.flat: the picks that have one. opts.page: on the
-- cast bars' own page, with the sizes.
function CL.BuildBarCard(s, f, key, opts)
    local UI = ns.UI
    local k, peers = ns.ApplyAll.Peers("Zauberleisten", key, barKeys)
    local function cast() return CL.Config() end
    local function ap() apply(s) end
    s.section(opts.page and "Größe und Platz" or "Zauberleiste")
    local rows = opts.page and ns.SizeRows.CastBar(k)
    if rows then s.steps(rows.steps) end
    s.peers(peers)
    s.check("Zauberleiste zeigen", function() return cast()[k()] end, function(v) cast()[k()] = v end, ap)
    s.peers(nil)
    if not opts.page then
        s.only({ "player" })
        s.fine()
        CL.BuildYield(s)
        s.fineEnd()
        s.only(opts.flat)
    end
    s.needs(function() return cast()[k()] and true or false end, "Zauberleiste zeigen")
    s.peers(peers)
    if rows then
        s.rows(rows)
        s.needs(function() return cast()[k()] and true or false end, "Zauberleiste zeigen")
    else
        s.row("Platz", UI.Choice(f, CL.PLACE_CHOICES, function() return CL.PlaceChoice(k()) end,
            function(v) CL.SetPlaceChoice(k(), v) end, ap))
        s.note(CL.PLACE_HELP)
    end
    s.action("Abstand und Breite …", 190, "Im Designer des Fensters, Element „Zauberleiste“", function()
        local D = ns.OwnFramesModule.Designer
        D.Open(k())
        D.Cast.Pick()
    end)
    s.needs(nil)
    if opts.page then return end
    s.action("Zauberleiste gestalten", 190, "Höhe, Symbol, Name, Restzeit, Funke und Latenz im Zauberleisten-Designer",
        function() if ns.CastDesigner then ns.CastDesigner.Open(k()) end end)
end

-- What all bars share: look and colours.
function CL.BuildSharedOptions(s, f)
    local UI = ns.UI
    local function cast() return CL.Config() end
    local function ap() apply(s) end
    s.section("Aussehen")
    s.check("Alle Zauberleisten sehen aus wie die des Spielers", function() return cast().shared ~= false end,
        function(v) cast().shared = v end, ap)
    s.section("Farben")
    local function color(state)
        return UI.ColorSwatch(f, function() return cast().colors[state] or CL.DEFAULT_COLORS[state] end, function(rgb)
            cast().colors[state] = rgb
        end, ap, function() return cast().colors[state] ~= nil end)
    end
    for _, st in ipairs(CL.STATES) do s.row(st[2], color(st[1])) end
    s.fine()
    s.action("Farben der Zauberleisten zurücksetzen", 260, nil, function()
        ns.Config:Backup("vor: Farben zurücksetzen")
        wipe(cast().colors)
        ap()
    end)
    s.fineEnd()
end

-- A line per tick on the player's bar while channelling.
function CL.BuildTicks(s, f)
    local UI = ns.UI
    local function cast() return CL.Config() end
    local function ap() apply(s) end
    s.check("Ticks bei kanalisierten Zaubern", function() return cast().ticks ~= false end, function(v) cast().ticks = v end, ap)
    s.note("Ein Strich je Tick auf deiner Leiste, während du kanalisierst")
    -- The player's own list: "spell ID = ticks", separated by commas.
    local function listText()
        local ids, parts = {}, {}
        for id in pairs(cast().tickSpells or {}) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do parts[#parts + 1] = id .. "=" .. cast().tickSpells[id] end
        return table.concat(parts, ", ")
    end
    local box = UI.Input(f, 160, "z. B. 15407=3, 5143=5")
    local function read()
        local list = {}
        for id, n in box:GetText():gmatch("(%d+)%s*=%s*(%d+)") do list[tonumber(id)] = tonumber(n) end
        cast().tickSpells = list
        box:SetText(listText())
        ap()
    end
    local function save() UI.Edit(box, read) end
    box:HookScript("OnEnterPressed", save)
    box:HookScript("OnEditFocusLost", save)
    function box:Refresh() if not self:HasFocus() then self:SetText(listText()) end end
    s.fine()
    s.needs(function() return cast().ticks ~= false end, "Ticks bei kanalisierten Zaubern")
    s.row("Ticks je Zauber", box)
    s.needs(nil)
    s.note("Das Spiel verrät die Zahl der Ticks nicht: BoroUI nimmt einen Tick je Sekunde an. Stimmt das bei einem Zauber nicht, trag ihn hier ein: Zauber-ID, Gleichheitszeichen, Zahl der Ticks, mehrere mit Komma. Die ID steht im Tooltip des Zaubers (Seite „Tooltips“, „IDs in Tooltips zeigen“).")
    s.fineEnd()
    f.tickBox = box  -- tests
end
