local ns = BoroUI_NS
local L = ns.L

-- The card beside the picture of the page "Namensplaketten": the fields of the picked part, and only
-- these. What holds for the whole plate stands in the page's rows (Options.lua).
local D = ns.NameplateDesigner
local F = { size = {} }
D.Fields = F
local N, K, Theme = ns.Nameplates, ns.DesignKit, ns.Theme
local C = Theme.color

-- Where on the health bar a part hangs; "design": at its place in the design.
F.POINTS = { { "design", "Platz im Design" }, { "TOPLEFT", "Oben links" }, { "TOP", "Oben" }, { "TOPRIGHT", "Oben rechts" },
    { "LEFT", "Links" }, { "CENTER", "Mitte" }, { "RIGHT", "Rechts" }, { "BOTTOMLEFT", "Unten links" },
    { "BOTTOM", "Unten" }, { "BOTTOMRIGHT", "Unten rechts" } }

local groups = {}   -- part, or a name below -> its fields
local make = {}     -- what builds a field
local card, flow

local function add(group, ...)
    groups[group] = groups[group] or {}
    for _, c in ipairs({ ... }) do table.insert(groups[group], c) end
end
function make.field(group, label, control)
    if control.FitTo then control:FitTo(K.FIELD_W) end
    add(group, flow.Field(label, control), control)
    return control
end
function make.text(group, words, ink, role)
    local fs = flow.Text(ink or C.dimmer, role or "hint", K.INNER_W)
    fs:SetText(L(words))
    add(group, fs)
    return fs
end
-- from: the table that holds the value, nil: the picked part.
function make.check(group, label, key, from)
    from = from or D.Part
    local c = ns.UI.Check(card, K.INNER_W, label, function() return from() and from()[key] ~= false end,
        function(v) from()[key] = v end, D.Change)
    flow.Row(28, { c })
    add(group, c)
    return c
end
function make.step(group, label, key, min, max, fmt, from, by)
    from = from or D.Part
    return make.field(group, label, ns.UI.Stepper(card, function() return from() and from()[key] or min end,
        function(v) from()[key] = v end, min, max, by or 1, fmt, D.Change, { edit = true }))
end
function make.pick(group, label, choices, key, from)
    from = from or D.Part
    return make.field(group, label, ns.UI.Dropdown(card, K.FIELD_W, choices, function() return from() and from()[key] end,
        function(v) from()[key] = v end, D.Change))
end

local px = Theme.Px
local function pt(v) return ("%s\194\160pt"):format(v) end

local function small()
    F.questStyle = make.pick("quest", "Art", N.QUEST_STYLES, "style")
    make.text("questText", "Wie weit deine Quest mit diesem Gegner ist, etwa „3/8“ oder „45 %“. Nur außerhalb von Dungeons und Raids; ohne eigenen Platz steht die Zahl unter dem Quest-Zeichen.")
    make.text("focus", "Eine kleine helle Raute an der Plakette deines Fokus; braucht „Fokus hervorheben“")
    F.arrowForm = make.pick("arrows", "Form", N.ARROWS, "form")
    F.arrowGap = make.step("arrows", "Abstand zum Balken", "gap", 0, 30, px)
    make.text("arrows", "Zu sehen an Ziel, Maus oder Fokus, wenn dort „Pfeile neben dem Balken“ an ist. In Klinge und Plakat lehnen sie wie der Balken.")
    make.text("loot", "Das Zeichen des Spiels an der Einheit, mit der du gerade etwas tun kannst (etwa ein Beutel an Beute). Es folgt Blizzards Einstellungen für weiche Ziele.")
    make.text("threatValue", "Deine Bedrohung als Zahl. Sie kommt vom Spiel; ist sie verborgen, schreibt es sie selbst hin.")
    make.text("threatPercent", "Deine Bedrohung in Prozent: bei 100 wendet sich der Gegner dir zu.")
    F.comboWidth = make.step("combo", "Breite eines Punkts", "width", 4, 40, px)
    F.comboGap = make.step("combo", "Abstand", "gap", 0, 12, px)
    make.text("combo", "Nur an der Plakette deines Ziels, als Schurke und als Druide in Katzengestalt. Zaubert das Ziel, weicht die Reihe unter die Zauberleiste aus; an einem eigenen Platz bleibt sie stehen.")
    F.executeAt = make.step("execute", "Bei Prozent Leben", "at", D.STEP.execute[2], D.STEP.execute[3], function(v) return ("%d\194\160%%"):format(v) end)
    make.text("execute", "Ein Strich im Lebensbalken, ab dem dein Hinrichten-Zauber wirkt. Er steht fest und rechnet nicht mit.")
    make.text("absorb", "Der Schild beginnt, wo das Leben endet; was über das Balkenende hinausgeht, ist abgeschnitten.")
    make.text("level", "In Schwierigkeitsfarbe: grau gibt keine Erfahrung, gelb ist etwa deine Stufe, rot deutlich höher")
end

local function cast()
    F.castHeight = make.step("cast", "Höhe", "height", D.STEP.cast[2], D.STEP.cast[3], px)
    F.size.cast = make.step("cast", "Schriftgröße", "size", 7, 18, pt)
    F.icon = make.check("cast", "Symbol des Zaubers", "icon")
    F.shield = make.check("cast", "Schild-Zeichen: nicht unterbrechbar", "shield")
    F.aim = make.check("cast", "Ziel des Zaubers nennen", "target")
    make.text("cast", "Zauber, die sich nicht unterbrechen lassen, haben eine eigene Farbe. Die Farben sind die der Seite „Zauberleisten“.")
    make.text("cast", "In allen vier Designs gleich:", C.dim, "label")
    F.aimClass = make.check("cast", "Ziel des Zaubers in Klassenfarbe", "castAimClass", N.Config)
    F.aimMe = make.check("cast", "Marke, wenn der Zauber auf dich zielt", "castAimMe", N.Config)
    make.text("cast", "Eine kleine orange Raute am linken Ende der Zauberleiste")
    F.kick = make.check("cast", "Farbe nach deinem Unterbrecher", "castKick", N.Config)
    make.text("cast", "Solange dein Unterbrecher nicht bereit ist, ist die Leiste dunkler. Nicht unterbrechbare Zauber behalten ihre Farbe.")
    F.hold = make.step("cast", "Unterbrochen", "castHold", 0, 3, function(v) return ("%s\194\160s"):format(v) end, N.Config, 0.25)
    make.text("cast", "So lange bleibt die Leiste in der Warnfarbe stehen, mit dem Namen des Unterbrechers, wenn das Spiel ihn nennt. 0: aus.")
end

-- The player's own spell lists. Enter stores the IDs and shows the cleaned text.
local function list(label, key)
    local box = ns.UI.Input(card, K.FIELD_W, "IDs oder Namen")
    box:SetMaxLetters(400)
    local at  -- the part the text was typed for: a click may pick another one before the field gives up the keys
    local function read()
        local ids, bad = N.AuraListRead(box:GetText())
        local p = at or D.Part()
        if not p then return end
        p[key] = ids
        box:SetText(N.AuraListText(ids))
        box.bad = bad
        if bad then ns.Debug.Print(L("Unbekannt: ") .. bad) end
        D.Change()
    end
    local function save() ns.UI.Edit(box, read) end
    box:HookScript("OnEditFocusGained", function() at = D.Part() end)
    box:HookScript("OnEnterPressed", save)
    box:HookScript("OnEditFocusLost", function()
        save()
        at = nil
    end)
    function box:Refresh() if D.Part() and not self:HasFocus() then self:SetText(N.AuraListText(D.Part()[key])) end end
    return make.field("auraList", label, box)
end

-- The aura groups share their fields; only debuffs and buffs have a choice of what they show.
local function auras()
    F.aurasOn = make.check("auras", "Deine Debuffs an der Plakette", "auras", N.Config)
    make.text("auras", "„Deine Debuffs an der Plakette“ gilt in allen vier Designs, „Zeigen“ nur in diesem.")
    F.auraFilter = make.pick("auras", "Welche", N.AURA_FILTERS.auras, "filter")
    F.buffFilter = make.pick("buffs", "Welche", N.AURA_FILTERS.buffs, "filter")
    F.auraMax = make.step("aura", "Höchstzahl", "max", 1, 8, tostring)
    F.auraRows = make.step("aura", "Reihen", "rows", 1, 2, tostring)
    F.auraGap = make.step("aura", "Abstand", "gap", 0, 12, px)
    F.auraGrow = make.pick("aura", "Wächst", N.AURA_GROW, "grow")
    F.auraForm = make.pick("aura", "Form", N.AURA_FORMS, "form")
    F.auraSort = make.pick("aura", "Reihenfolge", N.AURA_SORTS, "sort")
    F.auraRim = make.check("aura", "Rand nach Art der Aura", "rim")
    make.text("aura", "Farbe nach Magie, Fluch, Gift und so weiter; bei Buffs nur, wenn du sie bannen oder stehlen kannst")
    F.auraCount = make.check("aura", "Stapelzahl zeigen", "count")
    F.auraSwipe = make.check("aura", "Ablaufschatten über dem Symbol", "swipe")
    F.auraTime = make.check("aura", "Restzeit zeigen", "time")
    F.auraTimeSize = make.step("aura", "Größe der Zeit", "timeSize", 0, 20, function(v) return v == 0 and L("Automatisch") or pt(v) end)
    F.auraTimeFormat = make.pick("aura", "Schreibweise", N.AURA_TIMES, "timeFormat")
    make.text("aura", "Fein: Zehntel unter 3 Sekunden, darüber ganze Sekunden ohne „s“, ab einer Minute „2m“")
    F.auraOnly = list("Nur diese", "only")
    F.auraWithout = list("Diese nie", "without")
    make.text("auraList", "Eigene Listen einzelner Zauber: IDs oder Namen mit Komma, dann Enter. Leer: keine Liste. Die ID steht im Tooltip des Zaubers (Seite „Tooltips“, „IDs in Tooltips zeigen“).")
    make.text("aura", "Erfundene Symbole; im Spiel zeichnet sie Blizzard und trifft die Auswahl nach seinen eigenen Merkmalen. Kontrollverlust und Schutzzauber mit eigener Gruppe fehlen in Debuffs und Buffs, wenn das Spiel das Ausschließen erlaubt; sonst stehen sie doppelt. Lässt das Spiel eine Gruppe im Kampf nicht zu, schaltet sie sich bis zum nächsten Neuladen selbst ab und sagt es im Chat.")
    F.auraFight = make.text("auraFight", "Im Kampf lässt das Spiel Addons nicht an die Aura-Symbole. Was du jetzt an den Auren änderst, gilt nach dem Kampf; darum fehlen die Felder solange.", C.dim, "label")
end

function F.Build(bench)
    card, flow = bench.card, bench.flow
    F.show = make.check("any", "Zeigen", "show")
    make.text("word", "Ein eigenes Teil ist „Elite“ nur im Design Block. In Leiste zeigt es der Rand des Stufenfelds, in Klinge und Plakat steht es als Wort bei der Stufe.")
    F.healthText = make.pick("percent", "Inhalt", ns.NameplatesPage.TEXTS, "healthText", N.Config)
    F.height = make.step("health", "Höhe", "height", D.STEP.health[2], D.STEP.health[3], px, N.Design)
    for _, el in ipairs(D.ELEMENTS) do
        local key, s = el.key, D.STEP[el.key]
        if s and s[1] == "size" then
            F.size[key] = make.step(key == "kind" and "kindSize" or key, D.TEXT[key] and "Schriftgröße" or key == "combo" and "Höhe" or "Größe",
                "size", s[2], s[3], D.TEXT[key] and pt or px)
        end
    end
    make.text("percent", "Der Wert ist gekürzt (12,3K). Leben ist für Addons verborgen; die Zahlen schreibt das Spiel selbst.")
    small()
    cast()
    auras()
    F.point = make.field("move", "Ankerpunkt", ns.UI.Dropdown(card, K.FIELD_W, F.POINTS,
        function() return D.Part() and D.Part().point or "design" end,
        function(v)
            local p = D.Part()
            p.point, p.x, p.y = v ~= "design" and v or nil, 0, 0
        end, D.Change))
    make.text("move", "Ein neuer Ankerpunkt setzt das Teil genau an diese Stelle des Lebensbalkens; X und Y zählen von dort.")
    F.reset = ns.UI.Button(card, "Teil zurücksetzen", 150, D.ResetPart)
    flow.Row(40, { F.reset, 0, 4 })
    add("any", F.reset)
end

function F.Refresh()
    local p = D.Picked()
    local aura = p and D.AURAS[p]
    -- An aura group in a fight: a hint stands for its fields.
    local fight = aura and not N.AurasOpen()
    local show = {}
    if fight then
        show.auraFight = true
    elseif p then
        show[p], show.any, show.aura = true, true, aura
        show.auraList = aura and not N.AuraHelpful(p)  -- the game tests single spells only for debuffs on enemies
        show.word, show.kindSize = not D.Has(p), p == "kind" and D.Has(p)
        show.move = D.Movable(p) and p ~= "arrows"
    end
    for name, fields in pairs(groups) do
        for _, c in ipairs(fields) do
            c:SetShown(show[name] and true or false)
            if show[name] and c.Refresh then c:Refresh() end
        end
    end
end
