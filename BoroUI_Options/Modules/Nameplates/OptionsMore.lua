local ns = BoroUI_NS

-- Sections of the settings page "Namensplaketten" that have a picker of their own: how target,
-- pointer and focus are highlighted, the aura groups, and the name of friendly units.
local P = {}
ns.NameplatesPage = P

P.LIGHTS = { { "target", "Ziel" }, { "mouse", "Maus" }, { "focus", "Fokus" } }
P.GROUPS = { { "auras", "Debuffs" }, { "buffs", "Buffs" }, { "cc", "Kontrollverlust" }, { "defensive", "Schutzzauber" } }
local OWN = "Design"
local picked = { light = "target", group = "auras" }

function P._pick(what, key) picked[what] = key end  -- tests

-- x: o() the settings, d() the shown design, own(), apply(), step(...), part: which sections to add.
function P.More(s, f, x)
    local UI, N, Theme = ns.UI, ns.Nameplates, ns.Theme
    local px, pct = Theme.Px, Theme.Pct
    local function pt(v) return ("%s pt"):format(v) end
    local o, d, apply, step = x.o, x.d, x.apply, x.step
    local function show() s.refresh() end

    if x.part == "light" then
        local function m() return o().highlight[picked.light] end
        local function g(k) return function() return m()[k] end end
        local function st(k) return function(v) m()[k] = v end end
        local function pg(k) return function() return d().parts.arrows[k] end end
        local function pst(k) return function(v) d().parts.arrows[k] = v end end
        s.section("Hervorhebung")
        s.needs(x.own, OWN)
        s.row("Hervorhebung für", UI.Choice(f, P.LIGHTS, function() return picked.light end, function(v) picked.light = v end, show))
        s.note("Gilt in allen vier Designs. Gold trägt nur das Ziel; Maus und Fokus leuchten hell und neutral. "
            .. "Die Schalter „Ziel“, „Fokus“ und „Unter der Maus hervorheben“ stehen unter „Ziel“.")
        s.check("Rand oder Linie", g("edge"), st("edge"), apply)
        s.row("Stärke von Rand oder Linie", step(g("edgeSize"), st("edgeSize"), 1, 4, 1, px))
        s.check("Schein hinter dem Balken", g("glow"), st("glow"), apply)
        s.row("Stärke des Scheins", step(g("glowAlpha"), st("glowAlpha"), 0.1, 1, 0.05, pct))
        s.check("Text heller, am Ziel Zahl in Gold", g("text"), st("text"), apply)
        s.check("Pfeile neben dem Balken", g("arrows"), st("arrows"), apply)
        s.more(true)
        s.row("Form der Pfeile", UI.Choice(f, N.ARROWS, pg("form"), pst("form"), apply))
        s.row("Größe der Pfeile", step(pg("size"), pst("size"), 4, 24, 1, px))
        s.row("Abstand der Pfeile zum Balken", step(pg("gap"), pst("gap"), 0, 30, 1, px))
        s.more(false)
    elseif x.part == "auras" then
        local function p() return d().parts[picked.group] end
        local function g(k) return function() return p()[k] end end
        local function st(k) return function(v) p()[k] = v end end
        local function filter(key)
            return UI.Dropdown(f, 230, N.AURA_FILTERS[key], function() return d().parts[key].filter end,
                function(v) d().parts[key].filter = v end, apply)
        end
        s.section("Debuffs und Buffs")
        s.needs(x.own, OWN)
        s.check("Deine Debuffs an der Plakette", function() return o().auras end, function(v) o().auras = v end, apply)
        s.note("Die Symbole zeichnet Blizzard, BoroUI gibt Auswahl, Form und Platz vor. Lässt das Spiel eine Gruppe im "
            .. "Kampf nicht zu, schaltet sie sich bis zum nächsten Neuladen selbst ab und sagt es im Chat; die anderen bleiben.")
        s.row("Welche Debuffs", filter("auras"))
        s.row("Welche Buffs", filter("buffs"))
        s.note("Die Auswahl trifft das Spiel nach seinen eigenen Merkmalen. Eigene Listen einzelner Zauber stehen je "
            .. "Gruppe unter „Alles“.")
        s.row("Gruppe", UI.Choice(f, P.GROUPS, function() return picked.group end, function(v) picked.group = v end, show))
        s.note("Jede Gruppe hat ihren eigenen Platz (im Designer ziehen). Kontrollverlust und Schutzzauber mit eigener "
            .. "Gruppe fehlen in Debuffs und Buffs, wenn das Spiel das Ausschließen erlaubt; sonst stehen sie doppelt.")
        s.check("Gruppe zeigen", g("show"), st("show"), apply)
        s.row("Größe der Symbole", step(g("size"), st("size"), 10, 48, 1, px))
        s.row("Höchstzahl", step(g("max"), st("max"), 1, 8, 1, tostring))
        s.row("Wächst", UI.Choice(f, N.AURA_GROW, g("grow"), st("grow"), apply))
        s.row("Form der Symbole", UI.Choice(f, N.AURA_FORMS, g("form"), st("form"), apply))
        s.more(true)
        s.row("Reihen", step(g("rows"), st("rows"), 1, 2, 1, tostring))
        s.row("Abstand der Symbole", step(g("gap"), st("gap"), 0, 12, 1, px))
        s.check("Restzeit zeigen", g("time"), st("time"), apply)
        s.row("Größe der Restzeit", step(g("timeSize"), st("timeSize"), 0, 20, 1, function(v) return v == 0 and ns.L("Automatisch") or pt(v) end))
        s.check("Stapelzahl zeigen", g("count"), st("count"), apply)
        s.check("Ablaufschatten über dem Symbol", g("swipe"), st("swipe"), apply)
        s.row("Reihenfolge", UI.Choice(f, N.AURA_SORTS, g("sort"), st("sort"), apply))
        s.row("Restzeit schreiben", UI.Choice(f, N.AURA_TIMES, g("timeFormat"), st("timeFormat"), apply))
        s.note("Fein: Zehntel unter 3 Sekunden, darüber ganze Sekunden ohne „s“, ab einer Minute „2m“")
        s.check("Rand nach Art der Aura", g("rim"), st("rim"), apply)
        s.note("Farbe nach Magie, Fluch, Gift und so weiter; bei Buffs nur, wenn du sie bannen oder stehlen kannst")
        -- The player's own spell lists. The game tests single spells only for debuffs on enemies.
        local function list(label, key)
            local box = UI.Input(f, 230, "IDs oder Namen, Komma, Enter")
            box:SetMaxLetters(400)
            local function read()
                local ids, bad = N.AuraListRead(box:GetText())
                p()[key] = ids
                box:SetText(N.AuraListText(ids))
                box.bad = bad
                if bad then ns.Debug.Print(ns.L("Unbekannt: ") .. bad) end
                apply()
            end
            local function save() UI.Edit(box, read) end
            box:HookScript("OnEnterPressed", save)
            box:HookScript("OnEditFocusLost", save)
            function box:Refresh() if not self:HasFocus() then self:SetText(N.AuraListText(p()[key])) end end
            s.row(label, box)
            return box
        end
        s.needs(function() return x.own() and not N.AuraHelpful(picked.group) end, "Gruppe")
        f.auraOnly = list("Nur diese Zauber", "only")
        f.auraWithout = list("Diese Zauber nie", "without")
        s.needs(x.own, OWN)
        s.note("Für Debuffs und Kontrollverlust. Leer: keine Liste. Bei Buffs und Schutzzaubern von Gegnern prüft das "
            .. "Spiel einzelne Zauber nicht; dort bleibt es bei der Auswahl oben. Die ID steht im Tooltip des Zaubers "
            .. "(Seite „Tooltips“, „IDs in Tooltips zeigen“).")
        s.more(false)
    else
        local function m() return o().friendly end
        local function g(k) return function() return m()[k] end end
        local function st(k) return function(v) m()[k] = v end end
        local function og(k) return function() return o()[k] end end
        local function ost(k) return function(v) o()[k] = v end end
        s.section("Freundlich und neutral")
        s.needs(x.own, OWN)
        s.check("Freundliche Einheiten nur als Name", og("friendlyName"), ost("friendlyName"), apply)
        s.check("Neutrale Einheiten nur als Name", og("neutralName"), ost("neutralName"), apply)
        s.note("Bis sie kämpfen oder dein Ziel sind. Freundliche Plaketten in Dungeons und Raids bleiben immer Blizzards: "
            .. "das Spiel gibt sie Addons nicht.")
        s.row("Schrift des Namens", UI.Choice(f, N.FRIEND_FONTS, g("font"), st("font"), apply))
        s.row("Größe des Namens allein", step(g("size"), st("size"), 7, 24, 1, pt))
        s.row("Farbe des Namens", UI.Choice(f, N.FRIEND_COLORS, g("color"), st("color"), apply))
        s.more(true)
        s.row("Textrand des Namens", UI.Dropdown(f, 200, function() return ns.Look:OutlineChoices() end, g("edge"), st("edge"), apply))
        s.row("Höhe über der Einheit", step(g("y"), st("y"), -40, 40, 1, px))
        s.check("Gilde als zweite Zeile", g("guild"), st("guild"), apply)
        s.note("Nur bei Spielern, und nur wenn das Spiel den Gildennamen offen nennt")
        s.check("Beruf von NPCs als zweite Zeile", g("title"), st("title"), apply)
        s.note("Etwa „Schneiderbedarf“ bei einem Händler. Nicht in Dungeons und Schlachtzügen.")
        s.more(false)
    end
end
