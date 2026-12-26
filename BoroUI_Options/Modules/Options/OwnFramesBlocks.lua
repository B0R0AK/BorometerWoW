local ns = BoroUI_NS
local L = ns.L

-- Cards of the unit frame page that more than one area uses. Builders take the sheet api `s`,
-- the frame `f` and, per window, `key` (a frame key or a function giving one).
local B = {}
ns.OwnFramesBlocks = B

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local pct = ns.Theme.Pct
local function keyOf(key) return type(key) == "function" and key() or key end

-- A choice of colours with the swatch for an own colour beside it, on one line. The own colour
-- is the choice "custom"; getRGB and setRGB read and store it.
local function colorChoice(f, choices, get, set, getRGB, setRGB, apply)
    local UI = ns.UI
    -- Too narrow a room makes the choice a dropdown: then it names the own colour.
    local function shown() return get() == "custom" and L("Eigene Farbe") or get() end
    local row = UI.Choice(f, choices, shown, set, apply)
    local swatch = UI.ColorSwatch(row, getRGB, function(rgb)
        setRGB(rgb)
        set("custom")
        row:Refresh()
    end, function() apply() end, function() return get() == "custom" end)
    swatch:SetPoint("LEFT", row, "RIGHT", 8, 0)
    row.swatch = swatch
    local refresh, enable, fit = row.Refresh, row.SetEnabled, row.FitTo
    function row:Refresh() refresh(self) swatch:Refresh() end
    function row:SetEnabled(on)
        enable(self, on)
        swatch:SetEnabled(on, true)
    end
    function row:FitTo(maxW) return fit(self, maxW - swatch:GetWidth() - 8) end
    return row
end

-- Designs with a short sentence each.
B.DESIGNS = ns.OwnFramesModule.DESIGNS

-- The windows whose texts may be set together. Group and raid are arranged in another way.
B.SINGLES = { "player", "target", "tot", "focus", "pet", "boss" }

-- Texts of one window. Its sizes, the power text and the font size are set in the designer.
function B.FrameBlock(s, f, key)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local peers
    if key ~= "party" then
        key, peers = ns.ApplyAll.Peers("Einheitenfenster", key, function() return OF.StoredFrames(B.SINGLES) end)
    end
    local function fc() return OF.FrameConfig(keyOf(key)) end
    local function apply() OF:ApplyChanged() s.refresh() end
    local function fg(k) return function() return fc()[k] end end
    local function fs_(k) return function(v) fc()[k] = v end end
    s.section("Texte und Anordnung", "Gilt nur für dieses Fenster")
    s.peers(peers)
    s.check("Name", fg("showName"), fs_("showName"), apply)
    s.check("Stufe", fg("showLevel"), fs_("showLevel"), apply)
    -- A window with the text switched off (showHealth) reads as "Aus"; any other choice switches it on.
    s.row("Lebenstext", UI.Choice(f, { { "all", "Wie alle" }, { "percent", "Prozent" }, { "value", "Zahl" },
        { "both", "Beides" }, { "none", "Aus" } },
        function() return fc().showHealth == false and "none" or fc().text or "all" end,
        function(v)
            fc().text = v ~= "all" and v or nil
            if v ~= "none" then fc().showHealth = true end
        end, apply))
    s.row("Anordnung", UI.Choice(f, { { "split", "Name links" }, { "reverse", "Name rechts" }, { "center", "Mitte" },
        { "tile", "Kachel" } }, fg("layout"), fs_("layout"), apply))
    s.peers(nil)
    s.action("Größe im Designer …", 200, "Breite, Balken, Porträt, Kraft-Text und Schriftgröße dieses Fensters",
        function() ns.OwnFramesPage.OpenDesigner(keyOf(key)) end)
end

-- Colouring by a buff: one card for all windows. Each window keeps its own table `bufftint`;
-- the card shows the first one in use and writes to every window that is switched on.
B.TINT_GROUPS = { { "Spieler", { "player" } }, { "Ziel und Fokus", { "target", "tot", "focus" } }, { "Begleiter", { "pet" } },
    { "Boss", { "boss" } }, { "Gruppe", { "party" } }, { "Raid" } }
local TINT_NEW = { enabled = false, mine = true, color = "gold", mode = "fill", alpha = 0.3 }

-- The windows of one group; the raid has one setting per tier.
local function tintKeys(group)
    if group[2] then return group[2] end
    local keys, R = {}, ns.OwnFramesModule.Raid
    for _, t in ipairs(R and R.Tiers() or {}) do keys[#keys + 1] = t.id end
    return keys
end
-- Calls fn(table) for the stored colouring of every window in use.
local function eachTint(fn)
    for _, g in ipairs(B.TINT_GROUPS) do
        for _, k in ipairs(tintKeys(g)) do
            local t = ns.OwnFramesModule.FrameConfig(k).bufftint
            if t and t.enabled then fn(t) end
        end
    end
end
-- What the card shows: the first window in use, else one with a spell, else any stored one.
local function shownTint()
    local spare
    for _, g in ipairs(B.TINT_GROUPS) do
        for _, k in ipairs(tintKeys(g)) do
            local t = ns.OwnFramesModule.FrameConfig(k).bufftint
            if t and t.enabled then return t end
            if t and (not spare or (t.spell and not spare.spell)) then spare = t end
        end
    end
    return spare or TINT_NEW
end
local function tintOn(group)
    for _, k in ipairs(tintKeys(group)) do
        local t = ns.OwnFramesModule.FrameConfig(k).bufftint
        if t and t.enabled then return true end
    end
    return false
end
-- A group switched on takes over what the card shows.
local function setTintOn(group, on)
    local now = shownTint()
    for _, k in ipairs(tintKeys(group)) do
        local o = ns.OwnFramesModule.FrameConfig(k)
        if on then
            o.bufftint = ns.Copy(now)
            o.bufftint.enabled = true
        elseif o.bufftint then
            o.bufftint.enabled = false
        end
    end
end

-- The trigger as one choice over kind, mine and anyOwn.
local function trigger()
    local t = shownTint()
    if t.kind ~= "debuff" then return t.mine ~= false and "buff" or "anyBuff" end
    if t.anyOwn then return "anyDebuff" end
    return t.mine ~= false and "debuff" or nil
end
local function setTrigger(v)
    eachTint(function(t)
        t.kind = (v == "debuff" or v == "anyDebuff") and "debuff" or "buff"
        t.mine = v ~= "anyBuff"
        t.anyOwn = v == "anyDebuff"
        -- A stored spell would still filter the debuffs on enemies.
        if t.anyOwn then t.spell, t.spells, t.spellsOf = nil, nil, nil end
    end)
end

function B.BuffTint(s, f)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function apply() OF:ApplyChanged() s.refresh() end
    local function get(k) return function() return shownTint()[k] end end
    local function set(k) return function(v) eachTint(function(t) t[k] = ns.Copy(v) end) end end
    s.section("Färbung durch einen Buff", "Das Fenster nimmt eine Farbe an, solange der Buff liegt; Debuffs färben darüber")
    s.sub("Gilt für")
    for _, g in ipairs(B.TINT_GROUPS) do
        s.check(g[1], function() return tintOn(g) end, function(v) setTintOn(g, v) end, apply)
    end
    local function anyOn() return shownTint().enabled end
    s.sub("Auslöser und Farbe")
    s.needs(anyOn)
    s.row("Auslöser", UI.Choice(f, { { "buff", "Mein Buff" }, { "anyBuff", "Jeder Buff" }, { "debuff", "Mein Debuff" },
        { "anyDebuff", "Jeder eigene Debuff" } }, trigger, setTrigger, apply))
    s.note("„Mein Debuff“ wirkt nur an Ziel, Fokus und Boss. An dir, deinem Begleiter, der Gruppe und im Raid erlaubt das Spiel nur „Jeder eigene Debuff“.")
    s.needs(function() return anyOn() and trigger() ~= "anyDebuff" end)
    local spellBox = UI.Input(f, 220, "Zauber-ID oder Name, Enter")
    local spellNote = ns.Theme:Text(spellBox, nil, ns.Theme.color.dimmer, "hint")
    spellNote:SetPoint("LEFT", spellBox, "RIGHT", 10, 0)
    function spellBox:Refresh()
        local id = shownTint().spell
        if not self:HasFocus() then self:SetText(id and tostring(id) or "") end
        spellNote:SetText(id and OF.SpellLabel and OF.SpellLabel(id) or "")
    end
    spellBox:SetScript("OnEnterPressed", function(self)
        local text = self:GetText() or ""
        local id = OF.ResolveSpell and OF.ResolveSpell(text)
        if id or not text:find("%S") then
            UI.Edit(self, function()
                eachTint(function(t) t.spell, t.spells, t.spellsOf = id, nil, nil end)
                apply()
            end)
        else
            spellNote:SetText(L("Unbekannt: ID eingeben"))
        end
        self:ClearFocus()
    end)
    s.row("Zauber", spellBox)
    s.needs(anyOn)
    s.row("Farbe", colorChoice(f, OF.BUFFBAR_COLORS or {}, get("color"), set("color"), get("rgb"), set("rgb"), apply))
    s.fine()
    s.row("Farbe liegt auf", UI.Choice(f, OF.TINT_MODES or {}, get("mode"), set("mode"), apply))
    s.fineEnd()
end

-- Debuffs and buffs of the party rows.
function B.GroupAuras(s, f)
    local OF = ns.OwnFramesModule
    if OF.BuildGroupAuraOptions then OF.BuildGroupAuraOptions(s, f) end
end

-- Colouring by a dispellable debuff, on the page "Einheitenfenster" under "Allgemein".
function B.DispelGlow(s, f)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function dg(k) return cfgGet("dispelglow", k) end
    local function ds(k) return cfgSet("dispelglow", k) end
    local function apply() if OF.DispelGlow then OF.DispelGlow.Apply() end s.refresh() end
    s.section("Färbung durch Debuffs", "Entfernbare Debuffs färben das Fenster; gilt für alle Fenster, auch Spieler und Ziel")
    B.dispelSwitch = s.check("Fenster färben sich nach entfernbarem Debuff", dg("enabled"), ds("enabled"), apply)
    s.needs(dg("enabled"))
    s.row("Färben bei", UI.Choice(f, { { "mine", "Nur meine Klasse" }, { "dispellable", "Alle entfernbaren" } },
        dg("mode"), ds("mode"), apply))
    s.fine()
    s.check("Auch Blizzards Raidfenster färben", dg("raid"), ds("raid"), apply)
    s.fineEnd()
    local function look(want) return function() return dg("enabled")() and (ns.Config:Get("dispelglow").look == "blizzard") == want end end
    s.row("Stil", UI.Choice(f, { { "wash", "Tönung" }, { "blizzard", "Wie Blizzard" } }, dg("look"), ds("look"), apply))
    s.note("Wie Blizzard: Verlauf von oben, leuchtender Rand und feine Streifen über dem ganzen Fenster.")
    s.fine()
    s.needs(look(true))
    s.check("Pulsieren", dg("pulse"), ds("pulse"), apply)
    s.needs(look(false))
    s.row("Farbe liegt auf", UI.Choice(f, { { "health", "Lebensbalken" }, { "frame", "Ganzes Fenster" } },
        dg("area"), ds("area"), apply))
    s.note("Auf dem Lebensbalken färbt sich nur das verbleibende Leben, seine Länge bleibt lesbar. In der Vorschau zeigen die Fenster eine Magie-Probe; Schilde liegen darüber. Die Fläche wirkt nach /reload.")
    s.fineEnd()
    -- The look of the type on aura icons also styles the own buff windows: it stays on their page.
    s.needs(nil)
    s.action("Debuff-Typ an Symbolen …", 200, "Rand oder Blizzards Symbol: Seite „Buffs und Debuffs“, Bereich „Allgemein“",
        function() ns.Settings:Open("auras", "general") end)
end

-- Leads to that card from another page; the card is built with its page, so open first.
function B.DispelLink(s)
    s.bare()
    s.action("Färbung durch Debuffs …", 210, "Gilt für alle Fenster: Seite „Einheitenfenster“, Bereich „Allgemein“", function()
        ns.Settings:Open("ownframes", "general")
        ns.Settings:GoTo({ key = "ownframes", area = "general", obj = B.dispelSwitch })
    end)
end

-- What only the designer sets, with a way there; the search finds each term here.
B.DESIGNER_ONLY = { "Symbole: Rolle, Anführer, Markierung, Bereitschaft, Kampf, Ausruhen", "Freie Texte",
    "Buff-Zeitleisten", "Private Auren", "Porträt", "Ebene, Schrift und Kontur je Text", "Kopieren von …" }
B.DESIGNER_TERMS = { "Rollensymbol", "Anführer", "Zielmarkierung", "Bereitschaft", "Kampfsymbol", "Ausruhen",
    "Freie Texte", "Buff-Zeitleisten", "Private Auren", "Porträt", "Ebene je Text", "Schrift je Text",
    "Kontur je Text", "Kopieren von …" }
function B.DesignerOnly(s, f, open)
    s.section("Nur im Designer", "Das stellt nur der Designer ein, je Fenster")
    local list
    for _, line in ipairs(B.DESIGNER_ONLY) do
        local fs = s.note(line)
        list = list or fs
    end
    for _, term in ipairs(B.DESIGNER_TERMS) do s.search(term, list, "Nur im Designer") end
    s.action("Designer", 160, "Öffnet den Designer mit dem Fenster, das du zuletzt eingestellt hast", open)
end

-- "Allgemein": what holds for every window.
function B.General(s, f)
    local UI, OF = ns.UI, ns.OwnFramesModule
    local function apply() OF:ApplyChanged() s.refresh() end
    local function og(k) return cfgGet("ownframes", k) end
    local function os_(k) return cfgSet("ownframes", k) end
    local function round() return OF.DesignName() == "round" end

    s.section("Design", "Gilt für alle Fenster; der Raid hat ein Design je Stufe")
    local designs = UI.ChoiceTiles(f, s.inner, 4, B.DESIGNS, function() return OF.DesignName() end, OF.PickDesign, apply)
    s.custom(designs, designs:GetHeight() + 8)
    s.note("Im Designer verschobene Texte gehören zu dem Design, in dem du sie verschoben hast; ein anderes Design zeigt seine eigenen Plätze.")
    s.check("Schatten unter den Fenstern", og("shadow"), os_("shadow"), apply)
    s.note("Nicht unter Gruppe und Raid: dort stehen die Fenster zu dicht.")
    s.section("Größe und Texte", "Gilt für alle Fenster")
    s.action("Textplätze zurücksetzen", 200, "Setzt Name, Leben, Stufe und Ressource aller Fenster auf die Plätze des Designs", function()
        OF.ResetTextPlaces()
        apply()
    end)
    s.row("Größe aller Fenster", UI.Stepper(f, function() return ns.Config:Get("ownframes").allScale or 0.85 end, os_("allScale"), 0.5, 1.5, 0.05, pct, apply))
    s.row("Lebenstext", UI.Choice(f, { { "percent", "Prozent" }, { "value", "Zahl" }, { "both", "Beides" },
        { "none", "Aus" } }, og("text"), os_("text"), apply))
    s.note("Der Lebenstext gilt für alle Fenster, die unter „Texte und Anordnung“ „Wie alle“ haben.")

    s.section("Farben", "Gilt für alle Fenster")
    -- One list over colour mode and fixed colour: a colour's name means mode "fixed".
    s.row("Lebensfarbe", UI.Dropdown(f, 220, { { "class", "Klasse" }, { "reaction", "Reaktion" }, { "gradient", "Nach Leben" },
        { "jade", "Jade" }, { "gold", "Gold" }, { "frost", "Frost" }, { "crimson", "Karmin" }, { "smoke", "Rauch" },
        { "dark", "Dunkel" } }, function()
        local mode = OF.ColorMode()
        return mode == "fixed" and og("fixedColor")() or mode
    end, function(v)
        local o = ns.Config:Get("ownframes")
        if OF.FIXED[v] then o.colorMode, o.fixedColor = "fixed", v else o.colorMode = v end
    end, apply))
    s.row("Balkentextur", UI.Dropdown(f, 220, function() return ns.Look:BarChoices() end, og("barTexture"),
        os_("barTexture"), apply))
    s.fine()
    s.row("Hintergrund", colorChoice(f, { { "comb", "Dunkel" }, { "pitch", "Schwarz" }, { "loss", "Verlust (rot)" } },
        og("lane"), os_("lane"), og("laneRGB"), os_("laneRGB"), apply))
    s.fineEnd()
    s.row("Kraftfarbe", UI.Choice(f, { { "type", "Nach Art" }, { "accent", "Akzent" } }, og("powerColor"), os_("powerColor"), apply))
    s.row("Namensfarbe", UI.Choice(f, { { "text", "Hell" }, { "class", "Klasse" } }, og("nameColor"), os_("nameColor"), apply))
    -- Outlines of the designs with a round portrait: light, dark, or a picked colour.
    s.section("Ränder im Design „Rund“", "Balkenende, Balkenrand und Porträtring; in anderen Designs ohne Wirkung")
    s.needs(round)
    s.row("Balkenende", UI.Choice(f, { { "soft", "Leicht rund" }, { "full", "Ganz rund" } },
        function() return ns.Config:Get("ownframes").barEnds or "soft" end, os_("barEnds"), apply))
    s.fine()
    for _, e in ipairs({ { "barEdge", "Rand der Balken" }, { "ringEdge", "Porträtring" } }) do
        local field = e[1]
        s.row(e[2], colorChoice(f, { { "light", "Hell" }, { "dark", "Dunkel" } },
            function() return og(field)() or "light" end, os_(field), og(field .. "RGB"), os_(field .. "RGB"), apply))
    end
    s.fineEnd()

    -- Shields and healing.
    s.section("Schilde und Heilung", "Absorbschild, Heilabsorption und eingehende Heilung; gilt für alle Fenster")
    local function swatch(field)
        return UI.ColorSwatch(f, og(field), os_(field), function() apply() end, function() return og(field)() ~= nil end)
    end
    s.check("Heilvorhersage: eingehende Heilung (eigene kräftiger) und Heilabsorption", og("healPrediction"),
        os_("healPrediction"), apply)
    s.fine()
    s.needs(function() return og("healPrediction")() ~= false end)
    s.row("Heilabsorption", swatch("healAbsorbRGB"))
    s.row("Eingehende Heilung", swatch("healRGB"))
    s.fineEnd()
    s.needs(nil)
    s.sub("Farben")
    s.row("Schild", swatch("shieldRGB"))
    s.action("Eigene Farben zurücksetzen", 210, "Schild, Heilabsorption, Heilung, Hintergrund, Balkenrand und Porträtring wieder in BoroUIs Farben",
        function()
            ns.Config:Backup("vor: Farben zurücksetzen")
            local o = ns.Config:Get("ownframes")
            o.shieldRGB, o.healAbsorbRGB, o.healRGB, o.laneRGB = nil, nil, nil, nil
            if o.lane == "custom" then o.lane = "comb" end
            for _, field in ipairs({ "barEdge", "ringEdge" }) do
                o[field .. "RGB"] = nil
                if o[field] == "custom" then o[field] = nil end
            end
            apply()
        end)

    s.section("Aggro", "Gilt für alle Fenster")
    s.check("Aggro als farbiger Rand (gelb, orange, rot)", og("threat"), os_("threat"), apply)
    local function threat() return og("threat")() ~= false end
    s.needs(threat)
    s.fine()
    s.check("Aggro-Rand pulsiert leicht", og("threatPulse"), os_("threatPulse"), apply)
    s.check("Aggro auch an Ziel, Fokus und Boss zeigen", og("threatEnemy"), os_("threatEnemy"), apply)
    s.needs(function() return threat() and round() end)
    s.row("Aggro im Design „Rund“", UI.Choice(f, { { "ring", "Nur Porträtring" }, { "all", "Ring und Balkenrand" } },
        function() return ns.Config:Get("ownframes").threatRound or "ring" end,
        function(v) ns.Config:Get("ownframes").threatRound = v end, apply))
    s.fineEnd()
    s.section("Tooltip und Zustand", "Gilt für alle Fenster")
    s.sub("Tooltip")
    s.check("Tooltip beim Überfahren", og("tooltip"), os_("tooltip"), apply)
    s.action("Tooltips im Kampf …", 190, "Steht auf der Seite „Tooltips“ unter „Platz“",
        function() ns.Settings:Open("tooltips", "place") end)
    s.sub("Zustand")
    -- One choice over statusText and statusAway; only AFK and DND without "Tot" is no step of it.
    s.row("Zustand statt Leben", UI.Choice(f, { { "off", "Aus" }, { "dead", "Tot und Geist" }, { "away", "Auch AFK und DND" } },
        function()
            local dead, away = og("statusText")() ~= false, og("statusAway")() == true
            if dead then return away and "away" or "dead" end
            return not away and "off" or nil
        end, function(v)
            os_("statusText")(v ~= "off")
            os_("statusAway")(v == "away")
        end, apply))
    s.check("Symbole für Wiederbelebung, Beschwörung und andere Phase (Gruppe, Ziel, Fokus)", og("statusIcons"),
        os_("statusIcons"), apply)
    s.check("Aktuelles Ziel in Gruppe und Boss hell umranden", og("targetBorder"), os_("targetBorder"), apply)
    s.note("Linksklick wählt das Ziel, Rechtsklick öffnet Blizzards Menü. Größe und Platz ändern sich nur außerhalb des Kampfes.")
end
