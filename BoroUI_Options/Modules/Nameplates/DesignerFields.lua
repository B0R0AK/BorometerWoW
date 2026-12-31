local ns = BoroUI_NS
local L = ns.L

-- The card of the nameplate designer: the fields of the picked part.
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
            F.size[key] = step(key, D.TEXT[key] and "Schriftgröße" or "Größe", "size", s[2], s[3], D.TEXT[key] and pt or px)
        end
    end
    F.castHeight = step("cast", "Höhe", "height", D.STEP.cast[2], D.STEP.cast[3], px)
    F.size.cast = step("cast", "Schriftgröße", "size", 7, 18, pt)
    F.icon = check("cast", "Symbol des Zaubers", "icon")
    F.shield = check("cast", "Schild-Zeichen: nicht unterbrechbar", "shield")
    F.aim = check("cast", "Ziel des Zaubers nennen", "target")
    F.executeAt = step("execute", "Bei Prozent Leben", "at", D.STEP.execute[2], D.STEP.execute[3], function(v) return ("%d\194\160%%"):format(v) end)
    text("execute", C.dimmer, "hint", "Ein Strich im Lebensbalken, ab dem dein Hinrichten-Zauber wirkt. Er steht fest und rechnet nicht mit.")
    text("absorb", C.dimmer, "hint", "Der Schild beginnt, wo das Leben endet; was über das Balkenende hinausgeht, ist abgeschnitten.")
    F.auraMax = step("auras", "Höchstzahl", "max", 1, 8, tostring)
    text("auras", C.dimmer, "hint", "Im Test: zu sehen nur mit dem Schalter „Deine Debuffs“ auf der Seite. Hier stehen erfundene Symbole; im Spiel zeichnet sie Blizzard.")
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
    for name, list in pairs(groups) do
        local on = name == "none" and not p or name == "word" and p and not has
            or has and (name == "any" or name == p or name == "move" and D.Movable(p))
        for _, c in ipairs(list) do
            c:SetShown(on and true or false)
            if on and c.Refresh then c:Refresh() end
        end
    end
    flow.Layout()
end
