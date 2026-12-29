local ns = BoroUI_NS
local L = ns.L

-- Settings page "Buffs und Debuffs": a pick per buff window, and "Für alle".
local P = {}
ns.AurasPage = P

P.AREAS = { { "buffs", "Buffs" }, { "debuffs", "Debuffs" }, { "highlight", "Hervorgehobene" }, { "general", "Für alle" } }
P.area = "buffs"
local KINDS, ALL = { "buffs", "debuffs", "highlight" }, { "general" }

-- Mover ids to areas.
function P.AreaOf(id)
    local kind = type(id) == "string" and id:match("^PlayerAuras_(.+)$")
    if kind == "buffs" or kind == "debuffs" or kind == "highlight" then return kind end
    if id == "Holder_buffs" or id == "Holder_debuffs" then return "general" end
end

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function pt(v) return ("%s pt"):format(v) end
local function n(v) return ("%d"):format(v) end

-- Growth directions.
local GROW = { { "right", "Nach rechts, unten" }, { "left", "Nach links, unten" },
    { "right_up", "Nach rechts, oben" }, { "left_up", "Nach links, oben" } }

-- What is the same in all three windows: reads the first one, writes into all of them.
local function sharedGet(k) return function() return ns.PlayerAurasModule.KindConfig(KINDS[1])[k] end end
local function sharedSet(k)
    return function(v) for _, kind in ipairs(KINDS) do ns.PlayerAurasModule.KindConfig(kind)[k] = v end end
end
-- The ground behind the windows: one choice for its switch (bg) and its opacity (bgAlpha).
P.GROUNDS = { { "off", "Aus" }, { "light", "Leicht" }, { "strong", "Kräftig" } }
local GROUND_ALPHA = { light = 0.4, strong = 0.8 }
function P.Ground()
    if not sharedGet("bg")() then return "off" end
    return sharedGet("bgAlpha")() > 0.6 and "strong" or "light"  -- the nearest step of a stored value
end
function P.SetGround(v)
    sharedSet("bg")(v ~= "off")
    if GROUND_ALPHA[v] then sharedSet("bgAlpha")(GROUND_ALPHA[v]) end
end

local OWN = "Eigene Buff- und Debuff-Fenster"
local function own() return ns.ModulesPage.FeatureOn("PlayerAuras") end

-- The rows of the picked window. window(): buffs | debuffs | highlight.
-- Returns a function that adds the section "Verhalten", the last one of the page.
local function windowRows(s, f, window, apply)
    local UI, PA = ns.UI, ns.PlayerAurasModule
    local peers
    window, peers = ns.ApplyAll.Peers("Buffs, Debuffs und hervorgehobene Buffs", window, function() return KINDS end)
    local function kc() return PA.KindConfig(window()) end
    local function g(k) return function() return kc()[k] end end
    local function st(k) return function(v) kc()[k] = v end end
    local function on() return own() and (window() ~= "highlight" or ns.Config:Get("playerauras").highlightOn) and true or false end

    s.only(KINDS)
    s.section("Größe und Platz")
    local rows = ns.SizeRows.PlayerAuras(window)
    s.steps(rows.steps)
    s.only({ "highlight" })
    s.needs(own, OWN)
    s.check("Hervorgehobene Buffs zeigen", cfgGet("playerauras", "highlightOn"), cfgSet("playerauras", "highlightOn"))
    s.reload()
    s.note("Kurze eigene Buffs (Procs) zusätzlich groß; sie stehen auch bei den Buffs")
    s.only(KINDS)
    s.peers(peers)
    s.rows(rows)
    s.needs(on, OWN)
    s.fine()
    s.row("Wachsen nach", UI.Choice(f, GROW, function()
        local o = kc()
        return (o.growX or "left") .. (o.growY == "up" and "_up" or "")
    end, function(v)
        local o = kc()
        o.growX, o.growY = (v:gsub("_up$", "")), v:find("_up$") and "up" or "down"
    end, apply))
    s.fineEnd()

    s.section("Restzeit")
    s.needs(on, OWN)
    s.peers(peers)
    s.check("Restzeit zeigen", g("timer"), st("timer"), apply)
    s.needs(function() return on() and kc().timer and true or false end, "Restzeit zeigen")
    s.row("Platz", UI.Choice(f, { { "below", "Unter dem Symbol" }, { "on", "Auf dem Symbol" } }, g("timerPos"),
        st("timerPos"), apply))
    s.row("Schriftgröße", UI.Stepper(f, g("timerSize"), st("timerSize"), 8, 20, 0.5, pt, apply))

    s.section("Sortierung und Filter")
    s.needs(on, OWN)
    s.peers(peers)
    s.row("Sortieren nach", UI.Choice(f, { { "time", "Restzeit" }, { "name", "Name" }, { "default", "Blizzard" } },
        g("sort"), st("sort"), apply))
    -- What a window filters is its own.
    s.peers(nil)
    s.only({ "highlight" })
    -- Blizzard's container has no "longer than" filter.
    s.row("Höchstens so lang", UI.Stepper(f, g("maxDur"), st("maxDur"), 5, 300, 5,
        function(v) return ("%d\194\160s"):format(v) end, apply))
    s.only(KINDS)
    s.check("Nur eigene", g("ownOnly"), st("ownOnly"), apply)
    s.note("Von dir oder deinem Begleiter")
    s.check("Dauerhafte ausblenden", g("hidePermanent"), st("hidePermanent"), apply)
    s.note("Alles ohne Ablaufzeit")

    return function()
        s.only(KINDS)
        s.section("Verhalten")
        s.needs(on, OWN)
        s.peers(peers)
        s.check("Erst bei Maus darüber zeigen", g("fade"), st("fade"), apply)
    end
end

local function sharedRows(s, f, apply)
    local UI = ns.UI
    s.only(ALL)
    s.section("Rand und Farben")
    s.needs(own, OWN)
    s.row("Form", UI.SwatchPick(f, "plan", ns.ActionButtonSkin.SHAPES, cfgGet("playerauras", "shape"),
        cfgSet("playerauras", "shape"), apply, UI.PLANS.slots))
    s.note("„Schräg“ passt zum Design „Plakat“; die Restzeit steht dann in der Zahlenschrift. Blizzards eigene Ränder für den Debuff-Typ gibt es nur eckig, BoroUI-Rand ersetzt sie.")
    s.needs(nil)
    -- These style Blizzard's icons too, so they work without the own windows.
    local both = "Gilt ohne eigene Fenster auch für Blizzards Symbole"
    s.row("Rand", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "none", "Ohne" } },
        cfgGet("auralook", "border"), cfgSet("auralook", "border"), apply))
    s.note(both)
    s.row("Farbe der Zeit", UI.Choice(f, { { "soft", "Hell" }, { "accent", "Akzent" }, { "white", "Weiß" } },
        cfgGet("auralook", "durationColor"), cfgSet("auralook", "durationColor"), apply))
    s.note(both)
    s.row("Debuff-Typ als", UI.Choice(f, ns.DispelLook.STYLES, cfgGet("dispellook", "style"), cfgSet("dispellook", "style"),
        function() ns.DispelLook.RefreshAll() s.refresh() end))
    s.needs(own, OWN)
    s.check("Rand in Typfarbe", sharedGet("dispel"), sharedSet("dispel"), apply)
    s.note("Magie, Fluch, Gift und Krankheit haben je eine Farbe")

    s.section("Darstellung")
    s.needs(own, OWN)
    s.row("Hintergrund der Fenster", UI.Choice(f, P.GROUNDS, P.Ground, P.SetGround, apply))
    s.check("Ablauf-Spirale", sharedGet("swipe"), sharedSet("swipe"), apply)
    s.check("Pulsieren vor Ablauf", sharedGet("expiry"), sharedSet("expiry"), apply)
    s.section("Texte")
    s.needs(own, OWN)
    s.row("Format der Restzeit", UI.Choice(f, { { "short", "Kurz" }, { "long", "Lang" } },
        sharedGet("timerFormat"), sharedSet("timerFormat"), apply))
    s.note("Kurz: 45s, 2m. Lang: 1 Min 30 Sek.")
    s.row("Größe der Stapelzahl", UI.Stepper(f, sharedGet("countSize"), sharedSet("countSize"), 9, 24, 0.5, pt, apply))
    s.needs(nil)
    ns.BlizzardPage.Buffs(s, f)
end

function P.Build()
    local kind = P.area ~= "general" and P.area or "buffs"  -- the picked window; under "Für alle" the one before
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body(), areas = P.AREAS, area = P.area, shared = "general" })
    local function apply()
        if ns.Skin.ApplyAuras then ns.Skin.ApplyAuras() end
        if ns.PlayerAurasModule then ns.PlayerAurasModule:Apply() end
        s.refresh()
    end
    local behaviour = windowRows(s, f, function() return kind end, apply)
    sharedRows(s, f, apply)
    behaviour()

    ns.FlatHead.Attach(s, f, {
        title = "Buffs und Debuffs",
        -- One state with the switch on the overview (ModulesPage.FEATURES).
        switch = { label = OWN, reload = true, get = own, onChange = ns.Settings.RefreshNav,
            set = function(v) ns.ModulesPage.SetFeature("PlayerAuras", v) end,
            hint = "Aus: Blizzards Symbole; ihre Größe und Reihen stellt dann der Edit Mode ein." },
        buttons = {
            -- The picked window; without own windows Blizzard's buffs in their holder.
            { "move", "Verschieben", 84, function() ns.BlizzardPage.MoveOne(own() and "PlayerAuras_" .. kind or "Holder_buffs") end,
                "Buffs, Debuffs und hervorgehobene Buffs an ihren Platz ziehen" },
            { "list", "Auflisten", 84, function() if SlashCmdList and SlashCmdList.BOROMETER then SlashCmdList.BOROMETER("auras") end end,
                "Namen und Zauber-IDs von allem, was gerade auf dir liegt, im Chat" },
        },
        onArea = function(k)
            P.area = k
            if k ~= "general" then kind = k end
        end,
        preview = ns.AurasPreview.Build,
    })
    return s.finish()
end
