local _, ns = ...
local L = ns.L

-- The page "Buffs und Debuffs" (key "auras"; redesign 02.12.2026 like "Unitframes", wishes: "dass
-- jeder Button klar ist, was er macht" and "warum muss ich in mehreren Bereichen klicken"): BoroUI's
-- own buff windows (Modules/Auras/PlayerAuras.lua). A head with the main switch and two tiles, then
-- areas by window: "Allgemein" holds what all windows share (also Blizzard's icons when the own
-- windows are off), every window has an area with all of its settings (grid, time, stacks, sorting
-- and filters, border, surface). Only the chosen area shows; the choice lasts for the session.
local P = {}
ns.AurasPage = P

P.AREAS = { { "general", "Allgemein" }, { "buffs", "Buffs" }, { "debuffs", "Debuffs" },
    { "highlight", "Hervorgehobene Buffs" } }
P.area = "general"

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode).
function P.AreaOf(id)
    local kind = type(id) == "string" and id:match("^PlayerAuras_(.+)$")
    if kind == "buffs" or kind == "debuffs" or kind == "highlight" then return kind end
end

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function px(v) return ("%d\194\160px"):format(v) end
local function pt(v) return ("%s pt"):format(v) end
local function n(v) return ("%d"):format(v) end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

-- The same words as the auras of the unit frames ("Wachsen nach", AuraModel.lua).
local GROW = { { "right", "Nach rechts, unten" }, { "left", "Nach links, unten" },
    { "right_up", "Nach rechts, oben" }, { "left_up", "Nach links, oben" } }

-- All settings of one window (kind: buffs | debuffs | highlight).
local function windowArea(s, f, kind, apply)
    local UI, K = ns.UI, ns.DesignKit
    local PA = ns.PlayerAurasModule
    local function kc() return PA.KindConfig(kind) end
    local function g(k) return function() return kc()[k] end end
    local function st(k) return function(v) kc()[k] = v end end
    local function rows(o) return math.max(1, math.ceil((o.max or 1) / math.max(1, o.perRow or 1))) end

    s.section("Raster", "Wie viele Symbole, wie groß und in welche Richtung")
    -- Icons per row and rows; the window's count is both together (as on the unit frames).
    s.row("Je Reihe", UI.Stepper(f, g("perRow"), function(v)
        local o = kc()
        o.max = v * rows(o)
        o.perRow = v
    end, 1, 24, 1, n, apply))
    s.row("Reihen", UI.Stepper(f, function() return rows(kc()) end, function(v)
        local o = kc()
        o.max = v * o.perRow
    end, 1, 10, 1, n, apply))
    s.row("Größe", UI.Stepper(f, g("size"), st("size"), 16, 64, 1, px, apply))
    s.row("Abstand", UI.Stepper(f, g("spacing"), st("spacing"), 0, 20, 1, px, apply))
    s.row("Abstand der Reihen", UI.Stepper(f, g("rowSpacing"), st("rowSpacing"), 0, 30, 1, px, apply))
    s.row("Wachsen nach", UI.Choice(f, GROW, function()
        local o = kc()
        return (o.growX or "left") .. (o.growY == "up" and "_up" or "")
    end, function(v)
        local o = kc()
        o.growX, o.growY = (v:gsub("_up$", "")), v:find("_up$") and "up" or "down"
    end, apply))

    -- Font and outline of a text: the shared pickers of the designers (DesignKit.lua) on the
    -- window's fields; "Wie alle" is stored as "all" (the text's own face, the look's outline).
    local function textGet(fontKey, edgeKey)
        return function(field)
            local v = kc()[field == "font" and fontKey or edgeKey]
            return v ~= "all" and v or nil
        end
    end
    local function textSet(fontKey, edgeKey)
        return function(field, v) kc()[field == "font" and fontKey or edgeKey] = v or "all" end
    end

    s.section("Restzeit", "Zahl unter oder auf dem Symbol, Schrift und ein Balken am Rand")
    s.check("Restzeit zeigen", g("timer"), st("timer"), apply)
    s.row("Ort", UI.Choice(f, { { "below", "Unter dem Symbol" }, { "on", "Auf dem Symbol" } }, g("timerPos"),
        st("timerPos"), apply))
    s.row("Format", UI.Choice(f, { { "short", "Kurz (45s, 2m)" }, { "long", "Lang (1 Min 30 Sek)" } },
        g("timerFormat"), st("timerFormat"), apply))
    s.row("Größe", UI.Stepper(f, g("timerSize"), st("timerSize"), 8, 20, 0.5, pt, apply))
    s.row("Schrift", K.FontPicker(f, 220, textGet("timerFont", "timerEdge"), textSet("timerFont", "timerEdge"), apply))
    s.row("Kontur", K.OutlinePicker(f, 220, textGet("timerFont", "timerEdge"), textSet("timerFont", "timerEdge"), apply))
    s.sub("Balken")
    s.check("Restzeit-Balken am unteren Rand", g("bar"), st("bar"), apply)
    s.row("Höhe", UI.Stepper(f, g("barHeight"), st("barHeight"), 1, 8, 1, px, apply))

    s.section("Stapelzahl", "Wie oft ein Buff oder Debuff gestapelt ist")
    s.row("Ort", UI.Choice(f, { { "BOTTOMRIGHT", "Unten rechts" }, { "TOPRIGHT", "Oben rechts" },
        { "CENTER", "Mitte" } }, g("countPos"), st("countPos"), apply))
    s.row("Größe", UI.Stepper(f, g("countSize"), st("countSize"), 9, 24, 0.5, pt, apply))
    s.row("Schrift", K.FontPicker(f, 220, textGet("countFont", "countEdge"), textSet("countFont", "countEdge"), apply))
    s.row("Kontur", K.OutlinePicker(f, 220, textGet("countFont", "countEdge"), textSet("countFont", "countEdge"), apply))

    s.section("Sortierung und Filter", kind == "highlight" and "Nur kurze eigene Buffs; welche und in welcher Reihenfolge"
        or "Welche zu sehen sind und in welcher Reihenfolge")
    s.row("Sortieren nach", UI.Choice(f, { { "time", "Restzeit" }, { "name", "Name" }, { "default", "Blizzard" } },
        g("sort"), st("sort"), apply))
    s.check("Umgekehrt", g("reverse"), st("reverse"), apply)
    if kind == "highlight" then
        -- Blizzard's container has no "longer than" filter: shorter ones show here and in the buffs.
        s.row("Höchstens so lang", UI.Stepper(f, g("maxDur"), st("maxDur"), 5, 300, 5,
            function(v) return ("%d\194\160s"):format(v) end, apply))
    end
    s.check("Nur eigene (von dir oder deinem Begleiter)", g("ownOnly"), st("ownOnly"), apply)
    s.check("Dauerhafte ausblenden (ohne Ablaufzeit)", g("hidePermanent"), st("hidePermanent"), apply)

    s.section("Rand und Ablauf")
    s.check("Rand in der Farbe des Typs (Magie, Fluch, Gift, Krankheit)", g("dispel"), st("dispel"), apply)
    s.check("Ablauf-Spirale", g("swipe"), st("swipe"), apply)
    s.check("Kurz vor Ablauf golden pulsieren", g("expiry"), st("expiry"), apply)

    s.section("Fläche", "Eine dunkle Fläche hinter dem Fenster, Einblenden mit der Maus")
    s.check("Fläche hinter dem Fenster", g("bg"), st("bg"), apply)
    s.row("Deckkraft", UI.Stepper(f, g("bgAlpha"), st("bgAlpha"), 0.1, 1, 0.05, pct, apply))
    s.check("Erst bei Maus darüber zeigen", g("fade"), st("fade"), apply)
end

function P.Build()
    local UI = ns.UI
    local Head = ns.PageHead
    local function apply()
        if ns.Skin.ApplyAuras then ns.Skin.ApplyAuras() end
        if ns.PlayerAurasModule then ns.PlayerAurasModule:Apply() end
    end
    local s, f = Head.Sheet({
        page = "auras", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Eigene Buff- und Debuff-Fenster (Blizzards aus)",
            get = cfgGet("playerauras", "enabled"), set = cfgSet("playerauras", "enabled"),
            hint = "Blizzard ordnet, filtert und aktualisiert die Auren auch im Kampf. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "move", "Fenster verschieben", "Buffs, Debuffs und hervorgehobene Buffs an ihren Platz ziehen",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
            { "list", "Auren auflisten", "Namen und Zauber-IDs von allem, was gerade auf dir liegt, im Chat",
                function() if SlashCmdList and SlashCmdList.BOROMETER then SlashCmdList.BOROMETER("auras") end end },
        },
    })
    local function applyAll() apply() s.refresh() end

    -- Allgemein: what every window shares, Blizzard's icons included.
    s.area("general", "Allgemein")
    s.section("Rahmen und Zeit", "Für alle Fenster; ohne eigene Fenster auch für Blizzards Symbole")
    s.row("Rahmenfarbe", UI.Choice(f, { { "hair", "Fein" }, { "accent", "Akzent" }, { "none", "Ohne" } },
        cfgGet("auralook", "border"), cfgSet("auralook", "border"), applyAll))
    s.row("Farbe der Zeit", UI.Choice(f, { { "soft", "Hell" }, { "accent", "Akzent" }, { "white", "Weiß" } },
        cfgGet("auralook", "durationColor"), cfgSet("auralook", "durationColor"), applyAll))
    s.check("Symbole eckig zuschneiden", cfgGet("auralook", "crop"), cfgSet("auralook", "crop"), applyAll)
    -- Look of the type (also the group auras and the designer's aura elements).
    s.row("Debuff-Typ als", UI.Choice(f, ns.DispelLook.STYLES, cfgGet("dispellook", "style"), cfgSet("dispellook", "style"),
        function() ns.DispelLook.RefreshAll() s.refresh() end))
    s.section("Gut zu wissen")
    s.note("Rechtsklick auf einen Buff bricht ihn ab. Waffenverzauberungen stehen bei den Buffs. Änderungen am Aussehen "
        .. "wirken außerhalb des Kampfes. Ohne eigene Fenster gelten Rahmen, Zeit und Zuschnitt für Blizzards Symbole, "
        .. "Größe und Reihen dann im Edit Mode.")

    s.area("buffs", "Buffs")
    windowArea(s, f, "buffs", applyAll)

    s.area("debuffs", "Debuffs")
    windowArea(s, f, "debuffs", applyAll)

    -- Highlighted buffs: switched on here, the rest like the other windows.
    s.area("highlight", "Hervorgehobene Buffs")
    s.section("Fenster", "Kurze eigene Buffs (Procs) zusätzlich groß; sie stehen auch bei den Buffs")
    local hlStart = ns.Config:Get("playerauras").highlightOn
    local hl = s.check("Hervorgehobene Buffs zeigen", cfgGet("playerauras", "highlightOn"),
        cfgSet("playerauras", "highlightOn"))
    hl.Refresh0 = hl.Refresh
    function hl:Refresh() self:Refresh0(ns.Config:Get("playerauras").highlightOn ~= hlStart and L("nach /reload") or nil) end
    s.note("Ein- und Ausschalten wirkt nach /reload. Welche Buffs: „Höchstens so lang“ unter „Sortierung und Filter“.")
    windowArea(s, f, "highlight", applyAll)

    return ns.PageHead.Finish(s, f, P.area)
end
