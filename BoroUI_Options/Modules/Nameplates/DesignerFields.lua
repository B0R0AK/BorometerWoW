local ns = BoroUI_NS
local L = ns.L

-- The card of the nameplate designer: the fields of the picked part, or, with no part picked, of the
-- shown state (how target, pointer and focus are highlighted; the name of a friendly unit).
local D = ns.NameplateDesigner
local F = {}
D.Fields = F
local N, K, Theme = ns.Nameplates, ns.DesignKit, ns.Theme
local C = Theme.color

-- Where on the health bar a part hangs; "design": at its place in the design.
F.POINTS = { { "design", "Platz im Design" }, { "TOPLEFT", "Oben links" }, { "TOP", "Oben" }, { "TOPRIGHT", "Oben rechts" },
    { "LEFT", "Links" }, { "CENTER", "Mitte" }, { "RIGHT", "Rechts" }, { "BOTTOMLEFT", "Unten links" },
    { "BOTTOM", "Unten" }, { "BOTTOMRIGHT", "Unten rechts" } }

local groups, flow = {}, nil

function F.Build(bench)
    local UI, card, change = ns.UI, bench.card, D.Change
    local px = Theme.Px
    local function pt(v) return ("%s\194\160pt"):format(v) end
    flow = bench.flow
    local function add(group, ...)
        groups[group] = groups[group] or {}
        for _, c in ipairs({ ... }) do table.insert(groups[group], c) end
    end
    local function field(group, label, control)
        if control.FitTo then control:FitTo(K.FIELD_W) end
        add(group, flow.Field(label, control), control)
        return control
    end
    local function text(group, ink, role, words)
        local fs = flow.Text(ink, role, K.INNER_W)
        fs:SetText(L(words))
        add(group, fs)
        return fs
    end
    local function check(group, label, key)
        local c = UI.Check(card, K.INNER_W, label, function() return D.Part() and D.Part()[key] ~= false end,
            function(v) D.Part()[key] = v end, change)
        flow.Row(28, { c })
        add(group, c)
        return c
    end
    -- A number of the picked part (or, from = N.Design, of the whole design).
    local function step(group, label, key, min, max, fmt, from)
        from = from or D.Part
        return field(group, label, UI.Stepper(card, function() return from() and from()[key] or min end,
            function(v) from()[key] = v end, min, max, 1, fmt, change, { edit = true }))
    end

    -- A switch and a number of the shown state's highlight, or of the friendly name.
    local function light() return N.Config().highlight[D.LIGHT[D.State()] or "target"] end
    local function friend() return N.Config().friendly end
    local function flag(group, label, from, key)
        local c = UI.Check(card, K.INNER_W, label, function() return from()[key] and true or false end,
            function(v) from()[key] = v end, change)
        flow.Row(28, { c })
        add(group, c)
        return c
    end
    local function pick(group, label, choices, from, key)
        return field(group, label, UI.Dropdown(card, K.FIELD_W, choices, function() return from()[key] end,
            function(v) from()[key] = v end, change))
    end

    text("none", C.dim, "label", "Teile ziehen (Pfeiltasten: 1 px, mit Umschalt 10 px); Lebensbalken, Hinrichten-Marke und Absorbschild anklicken.")
    text("none", C.dimmer, "hint", "Vergrößerte Plakette mit erfundenen Werten. Jede Änderung gilt sofort für die Plaketten im Spiel. Jedes der vier Designs merkt sich eigene Plätze und Größen; die Knöpfe oben wechseln das Design auch im Spiel.")
    text("word", C.dim, "label", "Ein eigenes Teil ist „Elite“ nur im Design Block. In Leiste zeigt es der Rand des Stufenfelds, in Klinge und Plakat steht es als Wort bei der Stufe.")
    F.show = check("any", "Zeigen", "show")
    F.width = step("health", "Breite", "width", 60, 260, px, N.Design)
    F.height = step("health", "Höhe", "height", D.STEP.health[2], D.STEP.health[3], px, N.Design)
    F.size = {}
    for _, el in ipairs(D.ELEMENTS) do
        local key, s = el.key, D.STEP[el.key]
        if s and s[1] == "size" then
            F.size[key] = step(key, D.TEXT[key] and "Schriftgröße" or key == "combo" and "Höhe" or "Größe", "size", s[2], s[3], D.TEXT[key] and pt or px)
        end
    end
    F.castHeight = step("cast", "Höhe", "height", D.STEP.cast[2], D.STEP.cast[3], px)
    F.size.cast = step("cast", "Schriftgröße", "size", 7, 18, pt)
    F.icon = check("cast", "Symbol des Zaubers", "icon")
    F.shield = check("cast", "Schild-Zeichen: nicht unterbrechbar", "shield")
    F.aim = check("cast", "Ziel des Zaubers nennen", "target")
    F.questStyle = pick("quest", "Art", N.QUEST_STYLES, D.Part, "style")
    text("questText", C.dimmer, "hint", "Wie weit deine Quest mit diesem Gegner ist, etwa „3/8“ oder „45 %“. Nur außerhalb von Dungeons und Raids; ohne eigenen Platz steht die Zahl unter dem Quest-Zeichen.")
    F.arrowForm = pick("arrows", "Form", N.ARROWS, D.Part, "form")
    F.arrowGap = step("arrows", "Abstand zum Balken", "gap", 0, 30, px)
    text("arrows", C.dimmer, "hint", "Zu sehen an Ziel, Maus oder Fokus, wenn dort „Pfeile“ an ist (Zustand wählen, kein Teil). In Klinge und Plakat lehnen sie wie der Balken.")
    text("loot", C.dimmer, "hint", "Das Zeichen des Spiels an der Einheit, mit der du gerade etwas tun kannst (etwa ein Beutel an Beute). Es folgt Blizzards Einstellungen für weiche Ziele.")
    text("threatValue", C.dimmer, "hint", "Deine Bedrohung als Zahl. Sie kommt vom Spiel; ist sie verborgen, schreibt es sie selbst hin.")
    text("threatPercent", C.dimmer, "hint", "Deine Bedrohung in Prozent: bei 100 wendet sich der Gegner dir zu.")
    F.comboWidth = step("combo", "Breite eines Punkts", "width", 4, 40, px)
    F.comboGap = step("combo", "Abstand", "gap", 0, 12, px)
    text("combo", C.dimmer, "hint", "Nur an der Plakette deines Ziels, als Schurke und als Druide in Katzengestalt. Zaubert das Ziel, weicht die Reihe unter die Zauberleiste aus; an einem eigenen Platz bleibt sie stehen.")
    F.executeAt = step("execute", "Bei Prozent Leben", "at", D.STEP.execute[2], D.STEP.execute[3], function(v) return ("%d\194\160%%"):format(v) end)
    text("execute", C.dimmer, "hint", "Ein Strich im Lebensbalken, ab dem dein Hinrichten-Zauber wirkt. Er steht fest und rechnet nicht mit.")
    text("absorb", C.dimmer, "hint", "Der Schild beginnt, wo das Leben endet; was über das Balkenende hinausgeht, ist abgeschnitten.")
    -- The aura groups share their fields; only debuffs and buffs have a choice of what they show.
    F.auraFilter = pick("auras", "Welche", N.AURA_FILTERS.auras, D.Part, "filter")
    F.buffFilter = pick("buffs", "Welche", N.AURA_FILTERS.buffs, D.Part, "filter")
    F.auraMax = step("aura", "Höchstzahl", "max", 1, 8, tostring)
    F.auraRows = step("aura", "Reihen", "rows", 1, 2, tostring)
    F.auraGrow = pick("aura", "Wächst", N.AURA_GROW, D.Part, "grow")
    F.auraForm = pick("aura", "Form", N.AURA_FORMS, D.Part, "form")
    text("aura", C.dimmer, "hint", "Erfundene Symbole; im Spiel zeichnet sie Blizzard. Abstand, Restzeit, Stapel, Rand, Reihenfolge und eigene Zauberlisten stehen auf der Seite.")
    F.auraFight = text("auraFight", C.dim, "label", "Im Kampf lässt das Spiel Addons nicht an die Aura-Symbole. Was du jetzt an den Auren änderst, gilt nach dem Kampf; darum fehlen die Felder solange.")
    F.lightEdge = flag("light", "Rand oder Linie", light, "edge")
    F.lightEdgeSize = field("light", "Stärke", UI.Stepper(card, function() return light().edgeSize end,
        function(v) light().edgeSize = v end, 1, 4, 1, px, change))
    F.lightGlow = flag("light", "Schein hinter dem Balken", light, "glow")
    F.lightGlowAlpha = field("light", "Stärke des Scheins", UI.Stepper(card, function() return light().glowAlpha end,
        function(v) light().glowAlpha = v end, 0.1, 1, 0.05, Theme.Pct, change))
    F.lightText = flag("light", "Text heller, am Ziel Zahl in Gold", light, "text")
    F.lightArrows = flag("light", "Pfeile neben dem Balken", light, "arrows")
    text("light", C.dimmer, "hint", "Gilt in allen vier Designs. Gold trägt nur das Ziel; Maus und Fokus leuchten hell und neutral.")
    F.friendFont = pick("friendly", "Schrift", N.FRIEND_FONTS, friend, "font")
    F.friendSize = field("friendly", "Schriftgröße", UI.Stepper(card, function() return friend().size end,
        function(v) friend().size = v end, 7, 24, 1, pt, change))
    F.friendColor = pick("friendly", "Farbe", N.FRIEND_COLORS, friend, "color")
    F.friendEdge = pick("friendly", "Textrand", function() return ns.Look:OutlineChoices() end, friend, "edge")
    F.friendY = field("friendly", "Höhe über der Einheit", UI.Stepper(card, function() return friend().y end,
        function(v) friend().y = v end, -40, 40, 1, px, change))
    F.friendGuild = flag("friendly", "Gilde als zweite Zeile", friend, "guild")
    text("friendly", C.dimmer, "hint", "Für Einheiten, die nur als Name erscheinen. Einen Lebensbalken haben sie nicht.")
    F.point = field("move", "Ankerpunkt", UI.Dropdown(card, K.FIELD_W, F.POINTS,
        function() return D.Part() and D.Part().point or "design" end,
        function(v)
            local p = D.Part()
            p.point, p.x, p.y = v ~= "design" and v or nil, 0, 0
        end, change))
    text("move", C.dimmer, "hint", "Ein neuer Ankerpunkt setzt das Teil genau an diese Stelle des Lebensbalkens; X und Y zählen von dort.")
    F.reset = UI.Button(card, "Teil zurücksetzen", 150, D.ResetPart)
    flow.Row(40, { F.reset, 0, 4 })
    add("any", F.reset)
end

function F.Refresh()
    local p = D.Picked()
    local has = p and D.Has(p)
    -- An aura group in a fight: a hint stands for its fields.
    local fight = has and D.AURAS[p] and not N.AurasOpen() or false
    for name, list in pairs(groups) do
        local on = name == "none" and not p or name == "word" and p and not has
            or has and not fight and (name == "any" or name == p or name == "move" and D.Movable(p) and p ~= "arrows" or name == "aura" and D.AURAS[p])
            or fight and name == "auraFight"
            or not p and (name == "light" and D.LIGHT[D.State()] ~= nil or name == "friendly" and D.State() == "friendly")
        for _, c in ipairs(list) do
            c:SetShown(on and true or false)
            if on and c.Refresh then c:Refresh() end
        end
    end
    flow.Layout()
end
