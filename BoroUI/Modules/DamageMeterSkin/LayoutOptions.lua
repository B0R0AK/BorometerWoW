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

-- `bl`: a function that gives the layout to show (Core/EditLayout.lua): the meter's, or the one
-- of the swing timer bar chosen on its page.
local function meter() return BL end

-- A control follows the lock with its alpha.
local function dim(control, bl)
    local refresh = control.Refresh
    function control:Refresh(...)
        if refresh then refresh(self, ...) end
        self:SetAlpha(bl().Locked() and LOCKED_ALPHA or 1)
    end
    return control
end

-- A line that says which layout is shown and why it is locked.
local function status(s, bl)
    bl = bl or meter
    local fs = s.note(" ")  -- the text is set by Refresh (already translated)
    s.skip(14)  -- room for a second line
    function fs:Refresh() self:SetText(bl().StatusText()) end
    s.watch(fs)
    return fs
end
LO.Status = status

-- The rows of one area of a layout's settings; `into` takes the controls by key.
function LO.Rows(s, f, bl, area, into)
    local UI = ns.UI
    for _, d in ipairs(bl().SETTINGS) do
        if d.area == area then
            local key = d.key
            local function set(v) bl().Set(key, v) end
            local control
            if d.kind == "slider" then
                -- The stepper counts in multiples of its step; Blizzard's slider counts from its
                -- minimum (the swing timer's width: 213, 223, ...). `off` keeps BoroUI on that grid.
                local off = d.min % d.step
                local fmt = d.unit == "pct" and pct or px
                control = s.row(bl().Label(d), dim(UI.Stepper(f, function() return (bl().Value(key) or d.min) - off end,
                    function(v) set(v + off) end, d.min - off, d.max - off, d.step, function(v) return fmt(v + off) end, nil,
                    { edit = true, toShown = function(v) return v + off end, fromShown = function(v) return v - off end }), bl))
            elseif d.kind == "choice" then
                local choices = bl().Choices(d)
                control = s.row(bl().Label(d), dim(UI.Choice(f, choices, function()
                    local v = bl().Value(key)
                    if v == nil then return choices[1][1] end
                    return v
                end, set), bl))
            else
                control = dim(s.check(bl().Label(d), function() return bl().Value(key) == true end, set), bl)
            end
            into[key] = control
        end
    end
end

-- The card of one area ("window" or "rows") with Blizzard's settings of that part.
function LO.Card(s, f, area)
    if area == "window" then
        s.section("Blizzards Fenster-Einstellungen", "Aus Blizzards Edit-Mode-Layout: Größe, Transparenz, Stil, Sichtbarkeit")
    else
        s.section("Blizzards Zeilen-Einstellungen", "Aus Blizzards Edit-Mode-Layout: Balkenhöhe, Abstand, Text, Zahlen")
    end
    f.blizz = f.blizz or {}
    f.blizz[area .. "Status"] = status(s)
    LO.Rows(s, f, meter, area, f.blizz)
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
