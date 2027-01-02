local ns = BoroUI_NS

-- Two sections of the settings page "Namensplaketten": how target, pointer and focus are highlighted
-- (with a picker of its own), and the name of friendly units.
local P = {}
ns.NameplatesPage = P
local D = ns.NameplateDesigner

P.LIGHTS = { { "target", "Ziel" }, { "mouse", "Maus" }, { "focus", "Fokus" } }
local OWN = "Design"
local light = "target"  -- the one whose rows show

-- A state was picked in the picture: its rows come into view.
function P.ShowState(state)
    local f = D.bench and ns.Settings.Page("nameplates")
    if not (f and D.SECTION[state]) then return end
    light = D.LIGHT[state] or light
    f:Refresh()
    f.ShowSection(D.SECTION[state])
end

-- x: o() the settings, own() whether one of BoroUI's designs is chosen, apply(), step(...).
function P.Light(s, f, x)
    local UI, Theme = ns.UI, ns.Theme
    local o, apply, step = x.o, x.apply, x.step
    local px, pct = Theme.Px, Theme.Pct
    local function m() return o().highlight[light] end
    local function g(k) return function() return m()[k] end end
    local function st(k) return function(v) m()[k] = v end end
    s.section("Hervorhebung")
    s.needs(x.own, OWN)
    s.row("Hervorhebung für", UI.Choice(f, P.LIGHTS, function() return light end, function(v)
        light = v
        for state, key in pairs(D.LIGHT) do if key == v then D.ShowState(state) end end
    end, function() s.refresh() end))
    s.note("Gilt in allen vier Designs. Gold trägt nur das Ziel; Maus und Fokus leuchten hell und neutral. "
        .. "Die Schalter „Ziel“, „Fokus“ und „Unter der Maus hervorheben“ stehen unter „Ziel“.")
    s.check("Rand oder Linie", g("edge"), st("edge"), apply)
    s.row("Stärke von Rand oder Linie", step(g("edgeSize"), st("edgeSize"), 1, 4, 1, px))
    s.check("Schein hinter dem Balken", g("glow"), st("glow"), apply)
    s.row("Stärke des Scheins", step(g("glowAlpha"), st("glowAlpha"), 0.1, 1, 0.05, pct))
    s.check("Text heller, am Ziel Zahl in Gold", g("text"), st("text"), apply)
    s.check("Pfeile neben dem Balken", g("arrows"), st("arrows"), apply)
    s.note("Form, Größe und Abstand: im Bild die Pfeile anklicken")
end

function P.Friendly(s, f, x)
    local UI, N = ns.UI, ns.Nameplates
    local o, apply, step = x.o, x.apply, x.step
    local px = ns.Theme.Px
    local function pt(v) return ("%s pt"):format(v) end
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
