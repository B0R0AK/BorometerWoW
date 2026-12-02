local _, ns = ...
local L = ns.L

-- The rows of Blizzard's own meter settings on the meter page (BlizzLayout.lua holds the data and
-- the one way to write). The rows always show what Blizzard's active layout holds; while locked
-- (switch off, combat, Edit Mode open, a preset) they are dimmed and a change does nothing.
local LO = {}
ns.MeterLayoutOptions = LO
local BL = ns.MeterLayout

local LOCKED_ALPHA = 0.45

local function px(v) return ("%d\194\160px"):format(v) end
local function pct(v) return ("%d\194\160%%"):format(v) end

-- A control follows the lock with its alpha.
local function dim(control)
    local refresh = control.Refresh
    function control:Refresh(...)
        if refresh then refresh(self, ...) end
        self:SetAlpha(BL.Locked() and LOCKED_ALPHA or 1)
    end
    return control
end

-- A line that says which layout is shown and why it is locked.
local function status(s)
    local fs = s.note(" ")  -- the text is set by Refresh (already translated)
    s.skip(14)  -- room for a second line
    function fs:Refresh() self:SetText(BL.StatusText()) end
    s.watch(fs)
    return fs
end

-- The card of one area ("window" or "rows") with Blizzard's settings of that part.
function LO.Card(s, f, area)
    local UI = ns.UI
    if area == "window" then
        s.section("Blizzards Fenster-Einstellungen", "Aus Blizzards Edit-Mode-Layout: Größe, Transparenz, Stil, Sichtbarkeit")
    else
        s.section("Blizzards Zeilen-Einstellungen", "Aus Blizzards Edit-Mode-Layout: Balkenhöhe, Abstand, Text, Zahlen")
    end
    f.blizz = f.blizz or {}
    f.blizz[area .. "Status"] = status(s)
    for _, d in ipairs(BL.SETTINGS) do
        if d.area == area then
            local key = d.key
            local function set(v) BL.Set(key, v) end
            local control
            if d.kind == "slider" then
                control = s.row(BL.Label(d), dim(UI.Stepper(f, function() return BL.Value(key) or d.min end, set,
                    d.min, d.max, d.step, d.unit == "pct" and pct or px, nil, { edit = true })))
            elseif d.kind == "choice" then
                local choices = BL.Choices(d)
                control = s.row(BL.Label(d), dim(UI.Choice(f, choices, function()
                    local v = BL.Value(key)
                    if v == nil then return choices[1][1] end
                    return v
                end, set)))
            else
                control = dim(s.check(BL.Label(d), function() return BL.Value(key) == true end, set))
            end
            f.blizz[key] = control
        end
    end
end

-- "Allgemein": where the settings stand, the switch, the active layout, a layout of one's own.
function LO.General(s, f)
    s.note("Blizzards eigene Einstellungen des Meters (Größe, Balkenhöhe, Abstand, Zahlen, Transparenz, Textgröße, "
        .. "Sichtbarkeit, Spec-Symbol, Klassenfarbe) stehen unter „Fenster“ und „Zeilen“. BoroUI zeigt dort immer, was "
        .. "Blizzards aktives Edit-Mode-Layout enthält.")
    f.blizz = f.blizz or {}
    f.blizz.write = s.check("Blizzards Meter-Einstellungen von BoroUI aus ändern",
        function() return BL.WriteOn() end,
        function(v) ns.Config:Get("meter").blizzWrite = v and true or false end)
    s.note("Standard aus: dann ändert sie nur der Edit Mode. Eingeschaltet schreibt BoroUI die Werte in Blizzards aktives "
        .. "Layout, Blizzard wendet es selbst an. Nur außerhalb des Kampfes, nicht bei offenem Edit Mode, ohne Rückgängig. "
        .. "Aus, weil erst das Spiel zeigt, ob Blizzards Meter danach im Kampf ohne Fehler läuft. Zum Testen: einschalten, "
        .. "einen Wert ändern, kämpfen; meldet das Meter einen Fehler, /reload und wieder ausschalten. /boro meterlayout "
        .. "zeigt, was BoroUI liest.")
    f.blizz.generalStatus = status(s)
    local own
    own = s.action("Eigenes Layout anlegen", 220,
        "Nur wenn eine Vorlage von Blizzard aktiv ist: kopiert sie als Konto-Layout „BoroUI“ und wählt es aus",
        function()
            local ok, why = BL.CreateOwn()
            local p = ns.Debug.Print
            if ok then p(L("Layout „%s“ angelegt."):format(why))
            elseif why == "own" then p("Das aktive Layout ist schon ein eigenes.")
            elseif why == "full" then p("Blizzard erlaubt keine weiteren Konto-Layouts. Lösche eines im Edit Mode.")
            elseif why == "name" or why == "none" then p("Das ging nicht. Lege das Layout im Edit Mode an.")
            else p(BL.ReasonText(why)) end
            s.refresh()
        end)
    function own:Refresh() self:SetAlpha(BL.Locked() == "preset" and 1 or LOCKED_ALPHA) end
    s.watch(own)
    f.blizz.own = own
end

BL.Changed = function() if ns.MeterOptions then ns.MeterOptions:Refresh() end end
