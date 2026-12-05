local _, ns = ...
local L = ns.L

-- Blizzard's frames that BoroUI places in holders, and the parts it hides. Until 05.12.2026 a page
-- of its own; now every part is a section of the page where one looks for it (P.Micro, P.Bags, …).
local P = {}
ns.BlizzardPage = P

P.started = {}  -- per holder: its switch at the first build

local function cfgGet(section, key) return function() return ns.Config:Get(section)[key] end end
local function cfgSet(section, key) return function(v) ns.Config:Get(section)[key] = v end end
local pct = ns.Theme.Pct

-- Move mode with one element selected.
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

-- Whether BoroUI places a held frame: the page's switch, the frame's switch, no other addon.
function P.HolderOn(key)
    if not ns.Config:IsModuleEnabled("Holders") then return false end
    local spec = specOf(key)
    if spec and spec.skipIf and spec.skipIf() then return false end
    return ns.Holder:Config(key, spec and spec.default).enabled and true or false
end

-- A head tile (PageHead) that opens the move mode with its element selected. id: a mover id or
-- a function giving one. holder/reason: a held frame that moves only while its switch here is on.
function P.MoveTile(title, text, id, holder, reason)
    local function blocked() if holder and not P.HolderOn(holder) then return reason end end
    return { "move", title, text, function()
        if blocked() then return end
        P.MoveOne(type(id) == "function" and id() or id)
    end, blocked = holder and blocked or nil }
end

-- Rows of one held frame: switch (after /reload), scale, move. o: hold, move, replaced,
-- link = { "Knopf", page, area }.
function P.HolderRows(s, f, key, o)
    local H, UI = ns.Holder, ns.UI
    if not ns.Config:IsModuleEnabled("Holders") then
        s.note("Das Modul „Blizzard-Rahmen“ ist aus: BoroUI platziert diesen Rahmen nicht.")
        s.action("Module öffnen", 190, "Dort lässt es sich einschalten (wirkt nach /reload)", function() ns.Settings:Open("modules") end)
        return
    end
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

local function hidden(s)
    return function()
        if ns.Hub then ns.Hub:ApplyHidden() end
        s.refresh()
    end
end

-- Rows for the section "Mikromenü" of the page "Aktionsleisten".
function P.Micro(s, f)
    P.HolderRows(s, f, "micromenu", { hold = "Mikromenü von BoroUI platzieren", move = "Mikromenü verschieben" })
end

-- Sections "Taschenleiste" and "Greifen" of the page "Aktionsleisten".
function P.Bags(s, f)
    s.section("Taschenleiste", "Rucksack und Taschenplätze neben dem Mikromenü")
    s.check("Taschenleiste ausblenden", cfgGet("hide", "bagBar"), cfgSet("hide", "bagBar"), hidden(s))
    s.note("Taschen öffnen weiter mit der Taste B. Haken raus: die Leiste ist sofort wieder da.")
    P.HolderRows(s, f, "bagbar", { hold = "Taschenleiste von BoroUI platzieren", move = "Taschenleiste verschieben" })
    s.section("Greifen an der Aktionsleiste", "Die Wappentiere links und rechts der Hauptleiste")
    s.check("Greifen/Wyvern ausblenden", cfgGet("hide", "endCaps"), cfgSet("hide", "endCaps"), hidden(s))
    s.note("Wirkt sofort; Haken raus holt sie zurück.")
end

-- Section "Gruppen-Lasche" of the page "Einheitenfenster".
function P.GroupTab(s)
    s.section("Gruppen-Lasche", "Blizzards Gruppenverwaltung am linken Bildschirmrand")
    if P.started.raidcontrol == nil then P.started.raidcontrol = ns.Config:Get("raidcontrol").enabled end
    local rc = s.check("Gruppen-Lasche am Rand als Knopf „Gruppe/Raid“", cfgGet("raidcontrol", "enabled"),
        cfgSet("raidcontrol", "enabled"))
    rc.Refresh0 = rc.Refresh
    function rc:Refresh() self:Refresh0(ns.Config:Get("raidcontrol").enabled ~= P.started.raidcontrol and L("nach /reload") or nil) end
    s.note("Aus: Blizzards Lasche kommt nach /reload zurück.")
    s.action("Knopf verschieben", 190, "Öffnet den Verschiebemodus mit dem Knopf ausgewählt", function() P.MoveOne("RaidControl") end)
end

-- Sections for Blizzard's own buff and debuff symbols, page "Buffs und Debuffs".
function P.Buffs(s, f)
    local own = "BoroUIs eigene Buff-Fenster sind an; Blizzards Symbole ruhen. Platz und Größe stehen bei den eigenen Fenstern."
    s.section("Blizzards Buffs", "Blizzards Buff-Symbole oben rechts, wenn BoroUIs eigene Fenster aus sind")
    P.HolderRows(s, f, "buffs", { hold = "Buffs von BoroUI platzieren", move = "Buffs verschieben", replaced = own })
    s.section("Blizzards Debuffs", "Blizzards Debuff-Symbole unter den Buffs")
    P.HolderRows(s, f, "debuffs", { hold = "Debuffs von BoroUI platzieren", move = "Debuffs verschieben", replaced = own })
end

-- Section "Platz" of the page "Chat".
function P.Chat(s, f)
    s.section("Platz", "Das Hauptfenster des Chats mit seinen angedockten Reitern")
    P.HolderRows(s, f, "chat", { hold = "Chat von BoroUI platzieren", move = "Chat verschieben",
        replaced = "Chattynator ist geladen und zeichnet den Chat selbst; BoroUI platziert ihn nicht." })
end

-- Section "Platz" of the page "Damage Meter".
function P.Meter(s, f)
    s.section("Platz (riskant)", "Aus ist die Vorgabe; Platz und Größe stellt Blizzards Edit Mode ein")
    s.note("Von BoroUI platziert lief Blizzards Meter-Code mit BoroUIs Spur („tainted“): im Edit Mode und in den "
        .. "Zeilen kamen Fehler wie „attempt to compare … (a secret number value)“, weil Blizzard im Kampf geheime "
        .. "Werte vergleicht. Deshalb steht der Schalter seit dem 01.12.2026 aus. Einschalten nur zum Ausprobieren.")
    P.HolderRows(s, f, "meter", { hold = "Damage Meter von BoroUI platzieren (riskant)", move = "Meter verschieben" })
end
