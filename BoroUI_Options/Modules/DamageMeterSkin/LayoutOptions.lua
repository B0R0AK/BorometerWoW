local ns = BoroUI_NS
local L = ns.L

-- Rows for Blizzard's own meter settings on the meter page; dimmed and inert while locked.
local LO = {}
ns.MeterLayoutOptions = LO
local BL = ns.MeterLayout

local LOCKED_ALPHA = 0.45

local px = ns.Theme.Px
local function pct(v) return ("%d\194\160%%"):format(v) end

-- `bl`: a function giving the layout to show.
local function meter() return BL end

-- Dims a control while locked.
local function dim(control, bl)
    local refresh = control.Refresh
    function control:Refresh(...)
        if refresh then refresh(self, ...) end
        self:SetAlpha(bl().Locked() and LOCKED_ALPHA or 1)
    end
    return control
end

-- Status line: which layout, why locked.
local function status(s, bl)
    if s.text then  -- a flat page
        local box = s.text(bl().StatusText())
        function box:Refresh() self.fs:SetText(bl().StatusText()) end
        s.watch(box)
        return box.fs
    end
    local fs = s.note(" ")  -- the text is set by Refresh (already translated)
    s.skip(14)  -- room for a second line
    function fs:Refresh() self:SetText(bl().StatusText()) end
    s.watch(fs)
    return fs
end
LO.Status = status

-- Rows of one area of a layout; `into` takes the controls by key.
function LO.Rows(s, f, bl, area, into)
    local UI = ns.UI
    for _, d in ipairs(bl().SETTINGS) do
        if d.area == area then
            local key = d.key
            -- d.own: our word where Blizzard's misleads; its name follows as a note.
            local name = d.own and L(d.own) or bl().Label(d)
            local function set(v) bl().Set(key, v) end
            local control
            if d.kind == "slider" then
                -- `off` keeps the stepper on Blizzard's grid, which counts from its minimum.
                local off = d.min % d.step
                local fmt = d.unit == "pct" and pct or px
                control = s.row(name, dim(UI.Stepper(f, function() return (bl().Value(key) or d.min) - off end,
                    function(v) set(v + off) end, d.min - off, d.max - off, d.step, function(v) return fmt(v + off) end, nil,
                    { edit = true, toShown = function(v) return v + off end, fromShown = function(v) return v - off end }), bl))
            elseif d.kind == "choice" then
                local choices = bl().Choices(d)
                control = s.row(name, dim(UI.Choice(f, choices, function()
                    local v = bl().Value(key)
                    if v == nil then return choices[1][1] end
                    return v
                end, set), bl))
            else
                control = dim(s.check(name, function() return bl().Value(key) == true end, set), bl)
            end
            into[key] = control
            if d.own then
                s.search(bl().Label(d), control)
                s.note(L("Im Edit Mode heißt dieser Wert „%s“."):format(bl().Label(d)))
            end
        end
    end
end

-- Button that copies Blizzard's preset into a layout of the player's own.
function LO.OwnButton(s, bl)
    local own
    own = s.action("Eigenes Layout anlegen", 220,
        "Nur wenn eine Vorlage von Blizzard aktiv ist: kopiert sie als Konto-Layout „BoroUI“ und wählt es aus",
        function()
            local ok, why = bl().CreateOwn()
            local p = ns.Debug.Print
            if ok then p(L("Layout „%s“ angelegt."):format(why))
            elseif why == "own" then p("Das aktive Layout ist schon ein eigenes.")
            elseif why == "full" then p("Blizzard erlaubt keine weiteren Konto-Layouts. Lösche eines im Edit Mode.")
            elseif why == "name" or why == "none" then p("Das ging nicht. Lege das Layout im Edit Mode an.")
            else p(bl().ReasonText(why)) end
            s.refresh()
        end)
    function own:Refresh() self:SetAlpha(bl().Locked() == "preset" and 1 or LOCKED_ALPHA) end
    s.watch(own)
    return own
end

-- The meter page's area "Blizzards Layout": switch, state, own layout, then all values.
function LO.Card(s, f)
    f.blizz = {}
    s.section("Blizzards Layout", "Was Blizzards Edit Mode für das Meter speichert")
    f.blizz.write = s.check("BoroUI schreibt in Blizzards Layout",
        function() return BL.WriteOn() end,
        function(v) ns.Config:Get("meter").blizzWrite = v and true or false end)
    s.note("Aus (Vorgabe): die Werte stehen hier nur zum Lesen, ändern geht im Edit Mode (Kachel oben). An: ändern geht "
        .. "auch hier, nur außerhalb des Kampfes und ohne Rückgängig.")
    s.note("Der Schalter greift in Blizzards eigenen Code ein. Meldet das Meter im Kampf einen Fehler: ausschalten und "
        .. "/reload. /boro meterlayout zeigt, was BoroUI liest.")
    f.blizz.status = status(s, meter)
    f.blizz.own = LO.OwnButton(s, meter)
    s.sub("Zeilen")
    LO.Rows(s, f, meter, "rows", f.blizz)
    s.sub("Fenster")
    LO.Rows(s, f, meter, "window", f.blizz)
end

BL.Changed = function() if ns.MeterOptions then ns.MeterOptions:Refresh() end end
