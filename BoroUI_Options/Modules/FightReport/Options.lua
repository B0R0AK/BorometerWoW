local ns = BoroUI_NS
local L = ns.L

-- The section "Kampfbericht" of the page Damage Meter.
local FO = {}
ns.FightReportOptions = FO
local M = ns.FightReport

local function getter(key) return function() return M.cfg()[key] end end
local function setter(key) return function(v) M.cfg()[key] = v end end
local function seconds(v) return ("%d\194\160s"):format(v) end

function FO.Card(s, f)
    local UI = ns.UI
    s.section("Kampfbericht")
    ns.ModulesPage.Switch(s, "FightReport", "Kämpfe nach dem Ende lesen und speichern")
    s.action("Letzten Kampf zeigen", 200, "Auch mit /boro fight", M.ToggleCard)
    s.action("Verlauf öffnen", 200, "Auch mit /boro history", M.ToggleHistory)
    s.fine()
    s.row("Mindestdauer", UI.Stepper(f, getter("minTime"), setter("minTime"), 0, 120, 5, seconds))
    s.note("Kürzere Kämpfe werden nicht gespeichert")
    s.check("Karte nach dem Kampf von selbst zeigen", getter("card"), setter("card"))
    s.needs(getter("card"), "Karte nach dem Kampf von selbst zeigen")
    s.row("Anzeigedauer", UI.Stepper(f, getter("showTime"), setter("showTime"), 3, 60, 1, seconds))
    s.note("Die Maus auf der Karte hält sie fest")
    s.row("Von selbst zeigen", UI.Choice(f, { { "always", "Immer" }, { "group", "In Gruppe" }, { "solo", "Allein" } },
        getter("where"), setter("where")))
    s.needs(nil)
    local clear
    clear = s.action("Verlauf leeren", 200, "Zweimal klicken; löscht alle gespeicherten Kämpfe dieses Charakters", function()
        if clear.confirm.Click() then return end
        clear.confirm.Arm(L("Wirklich leeren?"), M.Clear)
    end)
    clear.confirm = ns.DesignKit.Confirm(clear, "Verlauf leeren")
    s.fineEnd()
end
