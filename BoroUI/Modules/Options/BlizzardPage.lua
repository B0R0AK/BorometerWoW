local _, ns = ...
local L = ns.L

-- The page "Blizzard-Rahmen" (key "holders"; redesign 02.12.2026 like the pages of "Boroframes",
-- wishes: "dass jeder Button klar ist, was er macht" and "warum muss ich in mehreren Bereichen
-- klicken"): Blizzard's frames that BoroUI places in frames of its own (Core/Holder.lua,
-- Modules/Holders) and the parts of Blizzard's interface BoroUI hides (Hub: hide.*, RaidControl).
-- The old page "Blizzard ausblenden" is part of it (Settings:Open("blizzard") opens "Leisten und
-- Menüs"): a part and its hiding belong to the same thing. A head with the module's switch and
-- the tiles for the move mode and Edit Mode, then areas by the thing: Leisten und Menüs, Buffs,
-- Chat und Meter. Every frame is one card: place it with BoroUI or not, scale, move it, and where
-- its look is set. The unit frames' holders are on the page "Blizzard-Einheitenfenster".
local P = {}
ns.BlizzardPage = P

P.AREAS = { { "bars", "Leisten und Menüs" }, { "buffs", "Buffs" }, { "chatmeter", "Chat und Meter" } }
P.area = "bars"
P.started = {}   -- per holder: its switch at the first build (what runs this session)

-- Mover ids to areas (right click "Alle Einstellungen" in the move mode).
local AREA_OF = { Holder_buffs = "buffs", Holder_debuffs = "buffs", Holder_bagbar = "bars", Holder_micromenu = "bars",
    RaidControl = "bars", Holder_chat = "chatmeter", Holder_meter = "chatmeter" }
function P.AreaOf(id) return AREA_OF[id] end

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

-- Move mode with one element selected (its quick settings beside it).
function P.MoveOne(id)
    if ns.Hub then ns.Hub:ToggleMovers() end
    local M = ns.Mover
    local o = M and M.Overlays and M.Overlays() and M.Overlays()[id]
    if o and o:IsShown() then
        M.Select(o)
        if ns.QuickSettings then ns.QuickSettings.Open(o) end
    end
end

local function specOf(key)
    for _, e in ipairs(ns.Holder:Entries()) do if e.key == key then return e.spec end end
end

-- The rows of one held frame: place it with BoroUI (after /reload), its scale, move it. A frame
-- replaced by BoroUI's own (own unit frames, own buff windows, Chattynator) gets a sentence and
-- the way to its page instead. o: hold (switch label), move (button), replaced (sentence),
-- link = { "Knopf", page, area }.
function P.HolderRows(s, f, key, o)
    local H, UI = ns.Holder, ns.UI
    local spec = specOf(key)
    if spec and spec.skipIf and spec.skipIf() then
        s.note(o.replaced or "Diesen Rahmen ersetzt gerade BoroUI selbst; Platz und Größe stehen dort.")
        return
    end
    local default = spec and spec.default
    if P.started[key] == nil then P.started[key] = H:Config(key, default).enabled end
    local check = s.check(o.hold, function() return H:Config(key, default).enabled end,
        function(v) H:Config(key, default).enabled = v end)
    check.Refresh0 = check.Refresh
    function check:Refresh() self:Refresh0(H:Config(key, default).enabled ~= P.started[key] and L("nach /reload") or nil) end
    s.row("Skalierung", UI.Stepper(f, function() return H:Config(key, default).scale end,
        function(v) H:Config(key, default).scale = v end, 0.4, 2.5, 0.05, pct, function() H:Apply(key) s.refresh() end))
    s.action(o.move, 190, "Öffnet den Verschiebemodus mit diesem Rahmen ausgewählt", function() P.MoveOne("Holder_" .. key) end)
end

-- A button to the page where the thing's look is set.
local function link(s, text, hint, page, area)
    s.action(text, 190, hint, function() ns.Settings:Open(page, area) end)
end

function P.Build()
    local Head = ns.PageHead
    local s, f = Head.Sheet({
        page = "holders", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Blizzards Rahmen von BoroUI platzieren",
            get = function() return ns.Config:IsModuleEnabled("Holders") end,
            set = function(v) ns.Config:SetModuleEnabled("Holders", v) end,
            hint = "BoroUI trägt die Rahmen in eigenen Haltern: Ort im Verschiebemodus, Größe mit der Skalierung; Blizzard rechnet weiter alles. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "move", "Rahmen verschieben", "Den Verschiebemodus öffnen und die Rahmen an ihren Platz ziehen",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
            { "editmode", "Edit Mode öffnen", "Größe und Inhalt der Rahmen (Symbolgröße, Breite) stellt Blizzards Edit Mode ein",
                function() Head.CloseSettings() end, macro = _G.SLASH_EDITMODE1 or "/editmode" },
        },
    })
    local function hidden() if ns.Hub then ns.Hub:ApplyHidden() end s.refresh() end

    -- Leisten und Menüs: the micro menu, the bag bar, the end caps of the main bar, the group tab.
    s.area("bars", "Leisten und Menüs")
    s.section("Mikromenü", "Die kleinen Menüknöpfe für Charakter, Talente, Sammlungen und das Spielmenü")
    P.HolderRows(s, f, "micromenu", { hold = "Mikromenü von BoroUI platzieren", move = "Mikromenü verschieben" })
    link(s, "Aussehen einstellen", "Stil und Einblenden: Seite „Aktionsleisten“, Bereich „Mikromenü“", "actionbars", "micro")
    s.section("Taschenleiste", "Rucksack und Taschenplätze neben dem Mikromenü")
    s.check("Taschenleiste ausblenden", cfgGet("hide", "bagBar"), cfgSet("hide", "bagBar"), hidden)
    s.note("Taschen öffnen weiter mit der Taste B. Haken raus: die Leiste ist sofort wieder da.")
    P.HolderRows(s, f, "bagbar", { hold = "Taschenleiste von BoroUI platzieren", move = "Taschenleiste verschieben" })
    s.section("Greifen an der Aktionsleiste", "Die Wappentiere links und rechts der Hauptleiste")
    s.check("Greifen/Wyvern ausblenden", cfgGet("hide", "endCaps"), cfgSet("hide", "endCaps"), hidden)
    s.note("Wirkt sofort; Haken raus holt sie zurück.")
    s.section("Gruppen-Lasche", "Blizzards Gruppenverwaltung am linken Bildschirmrand")
    if P.started.raidcontrol == nil then P.started.raidcontrol = ns.Config:Get("raidcontrol").enabled end
    local rc = s.check("Gruppen-Lasche am Rand als Knopf „Gruppe/Raid“", cfgGet("raidcontrol", "enabled"),
        cfgSet("raidcontrol", "enabled"))
    rc.Refresh0 = rc.Refresh
    function rc:Refresh() self:Refresh0(ns.Config:Get("raidcontrol").enabled ~= P.started.raidcontrol and L("nach /reload") or nil) end
    s.note("Aus: Blizzards Lasche kommt nach /reload zurück.")
    s.action("Knopf verschieben", 190, "Öffnet den Verschiebemodus mit dem Knopf ausgewählt", function() P.MoveOne("RaidControl") end)

    -- Buffs: Blizzard's buff and debuff icons (only while BoroUI's own buff windows are off).
    s.area("buffs", "Buffs")
    local own = "BoroUIs eigene Buff-Fenster sind an; Blizzards Symbole ruhen. Platz und Größe stehen bei den eigenen Fenstern."
    s.section("Buffs", "Blizzards Buff-Symbole oben rechts")
    P.HolderRows(s, f, "buffs", { hold = "Buffs von BoroUI platzieren", move = "Buffs verschieben", replaced = own })
    s.section("Debuffs", "Blizzards Debuff-Symbole unter den Buffs")
    P.HolderRows(s, f, "debuffs", { hold = "Debuffs von BoroUI platzieren", move = "Debuffs verschieben", replaced = own })
    link(s, "Buffs einstellen", "Rahmen, Zeit und Zuschnitt: Seite „Buffs und Debuffs“", "auras", "general")

    -- Chat und Meter.
    s.area("chatmeter", "Chat und Meter")
    s.section("Chat", "Das Hauptfenster des Chats mit seinen angedockten Reitern")
    P.HolderRows(s, f, "chat", { hold = "Chat von BoroUI platzieren", move = "Chat verschieben",
        replaced = "Chattynator ist geladen und zeichnet den Chat selbst; BoroUI platziert ihn nicht." })
    link(s, "Chat einstellen", "Fläche, Schrift, Teile: Seite „Chat“", "chat", "look")
    s.section("Damage Meter (riskant)", "Aus ist die Vorgabe; Platz und Größe stellt Blizzards Edit Mode ein")
    s.note("Von BoroUI platziert lief Blizzards Meter-Code mit BoroUIs Spur („tainted“): im Edit Mode und in den "
        .. "Zeilen kamen Fehler wie „attempt to compare … (a secret number value)“, weil Blizzard im Kampf geheime "
        .. "Werte vergleicht. Deshalb steht der Schalter seit dem 01.12.2026 aus. Einschalten nur zum Ausprobieren.")
    P.HolderRows(s, f, "meter", { hold = "Damage Meter von BoroUI platzieren (riskant)", move = "Meter verschieben" })
    link(s, "Meter einstellen", "Farben, Zeilen, Schrift: Seite „Damage Meter“", "meter", nil)

    return Head.Finish(s, f, P.area)
end
