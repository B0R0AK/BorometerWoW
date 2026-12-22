local _, ns = ...
local L = ns.L

-- Blizzard's frames that BoroUI places in holders, and the parts it hides. The switches of all
-- holders are one list on the page "Verschieben" (P.PartsList); what a part hides stands on the
-- page where one looks for it (P.Micro, P.Bags, …), with a line that leads to the list.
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

-- Every part of Blizzard's screen that BoroUI can place: holder key, name, has a scale
-- (not the chat: it is not its holder's child, a scale would only shift it).
P.PARTS = { { "micromenu", "Mikromenü", true }, { "bagbar", "Taschenleiste", true }, { "chat", "Chat" },
    { "buffs", "Blizzards Buffs", true }, { "debuffs", "Blizzards Debuffs", true },
    { "player", "Blizzards Spielerfenster", true }, { "target", "Blizzards Zielfenster", true },
    { "focus", "Blizzards Fokusfenster", true }, { "petbar", "Begleiterleiste" }, { "possessbar", "Besessenheitsleiste" },
    { "loot", "Beutefenster" }, { "durability", "Haltbarkeit" }, { "queue", "Gruppensuche" },
    { "control", "Kontrollverlust" }, { "timers", "Dauerbalken" }, { "meter", "Damage Meter (riskant)", true } }

local function holderCfg(key)
    local spec = specOf(key)
    return ns.Holder:Config(key, spec and spec.default)
end

-- On the page of a held frame: one line that says who places it and leads to the page "Verschieben".
-- o.replaced: the note while BoroUI's own part stands in for the frame.
function P.HolderRows(s, f, key, o)
    local spec = specOf(key)
    if spec and spec.skipIf and spec.skipIf() then
        s.note(o.replaced or "Diesen Rahmen ersetzt gerade BoroUI selbst; Platz und Größe stehen dort.")
        return
    end
    local b = s.action("Platz und Skalierung …", 190, "", function() ns.Settings:Open("move") end)
    function b:Refresh()
        self.hintText:SetText(L(P.HolderOn(key) and "BoroUI platziert diesen Teil; umstellen auf der Seite „Verschieben“"
            or "Blizzards Edit Mode platziert diesen Teil; umstellen auf der Seite „Verschieben“"))
    end
    s.watch(b)
    b:Refresh()
end

local PART_ROW = 32
-- The list on the page "Verschieben": per part its switch (after /reload), scale and move button.
function P.PartsList(s, f)
    local UI = ns.UI
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, #P.PARTS * PART_ROW)
    box.rows = {}
    for i, part in ipairs(P.PARTS) do
        local key = part[1]
        local row = CreateFrame("Frame", nil, box)
        row:SetSize(s.inner, PART_ROW)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * PART_ROW)
        local cfg = function() return holderCfg(key) end
        if P.started[key] == nil then P.started[key] = cfg().enabled end
        local check = UI.Check(row, 330, part[2], function() return cfg().enabled end, function(v) cfg().enabled = v end,
            function() s.refresh() end)
        check:SetPoint("LEFT", 0, 0)
        check.Refresh0 = check.Refresh
        function check:Refresh()
            -- BoroUI's own part stands in for the frame: nothing to place.
            local spec = specOf(key)
            local replaced = spec and spec.skipIf and spec.skipIf()
            self:SetEnabled(not replaced and ns.Config:IsModuleEnabled("Holders"))
            self:Refresh0(replaced and L("ersetzt BoroUI selbst") or (cfg().enabled ~= P.started[key] and L("nach /reload") or nil))
        end
        if part[3] then
            row.scale = UI.Stepper(row, function() return cfg().scale end, function(v) cfg().scale = v end, 0.4, 2.5, 0.05,
                pct, function() ns.Holder:Apply(key) s.refresh() end)
            row.scale:SetPoint("LEFT", 350, 0)
        end
        row.move = UI.Button(row, "Verschieben", 130, function() P.MoveOne("Holder_" .. key) end)
        row.move:SetPoint("RIGHT", 0, 0)
        row.key, row.check = key, check
        box.rows[i] = row
        s.search(part[2], check)
    end
    function box:Refresh()
        for _, row in ipairs(self.rows) do
            row.check:Refresh()
            if row.scale then row.scale:Refresh() end
            -- Only a part BoroUI places has a handle in the move mode.
            row.move:SetEnabled(P.HolderOn(row.key))
        end
    end
    return box, #P.PARTS * PART_ROW + 4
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

-- Section "Taschenleiste" of the page "Aktionsleisten".
function P.Bags(s, f)
    s.section("Taschenleiste", "Rucksack und Taschenplätze neben dem Mikromenü")
    s.check("Taschenleiste ausblenden", cfgGet("hide", "bagBar"), cfgSet("hide", "bagBar"), hidden(s))
    s.note("Taschen öffnen weiter mit der Taste B. Haken raus: die Leiste ist sofort wieder da.")
    P.HolderRows(s, f, "bagbar", { hold = "Taschenleiste von BoroUI platzieren", move = "Taschenleiste verschieben" })
end

-- Section "Greifen" of the page "Aktionsleisten", beside the look of the bars.
function P.EndCaps(s)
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

-- Card for Blizzard's own buff and debuff symbols, page "Buffs und Debuffs".
function P.Buffs(s, f)
    local own = "BoroUIs eigene Buff-Fenster sind an; Blizzards Symbole ruhen. Platz und Größe stehen bei den eigenen Fenstern."
    s.section("Blizzards Buffs und Debuffs", "Blizzards Symbole oben rechts, wenn BoroUIs eigene Fenster aus sind")
    local spec = specOf("buffs")
    if spec and spec.skipIf and spec.skipIf() then return s.note(own) end
    s.sub("Buffs")
    P.HolderRows(s, f, "buffs", {})
    s.sub("Debuffs")
    P.HolderRows(s, f, "debuffs", {})
end

-- Lines "Platz" in the last card of the chat's look.
function P.Chat(s, f)
    s.sub("Platz")
    P.HolderRows(s, f, "chat", {
        replaced = "Chattynator ist geladen und zeichnet den Chat selbst; BoroUI platziert ihn nicht." })
end

-- Section "Platz" of the page "Damage Meter": the switch and the way to its size.
function P.Meter(s, f)
    s.section("Platz", "Wer das Meter platziert: Blizzards Edit Mode oder BoroUI")
    f.placeSwitch = P.MeterSwitch(s)
    P.HolderRows(s, f, "meter", {})
end

-- The switch that lets BoroUI place the meter, on the page "Damage Meter".
function P.MeterSwitch(s)
    local function cfg() return holderCfg("meter") end
    if P.started.meter == nil then P.started.meter = cfg().enabled end
    local check = s.check("BoroUI platziert das Meter (riskant)", function() return cfg().enabled end,
        function(v) cfg().enabled = v end, function() s.refresh() end)
    s.enable(check, function() return ns.Config:IsModuleEnabled("Holders") end)
    check.Refresh0 = check.Refresh
    function check:Refresh() self:Refresh0(cfg().enabled ~= P.started.meter and L("nach /reload") or nil) end
    s.note("Wofür: das Meter frei setzen, ohne den Edit Mode zu öffnen. Wirkt nach /reload.")
    s.note("Riskant, weil es in Blizzards eigenen Code eingreift. Meldet das Meter im Kampf einen Fehler: ausschalten und /reload.")
    return check
end
