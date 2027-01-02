local ns = BoroUI_NS
local L = ns.L

-- Which values the parts of a unit frame have (Options/PartValues.lua). They are stored in
-- frames[<frame>].elements[<part>]; a part without an entry stands as in the design. The default of a value
-- is the one at the start (V.InStart), which "Element zurücksetzen" leaves behind too. A part the player
-- added is one value: "Zeigen".
local OF, V = ns.OwnFramesModule, ns.PartValues
local D, Theme = OF.Designer, ns.Theme
local px = Theme.Px
local function pt(v) return ("%s\194\160px"):format(v) end
local function percent(v) return ("%d\194\160%%"):format(v) end
local function orPx(word) return function(v) return v == 0 and L(word) or px(v) end end
local SHOW_FIELD = D.SHOW_FIELD
local LAYERS = {}
for v = OF.Layers.MIN, OF.Layers.MAX do LAYERS[#LAYERS + 1] = { v, OF.Layers.NAMES[v] } end

-- The setting of a frame or raid tier as it was at the start.
function ns.PartLists.UnitStart(key) return V.InStart(function() return OF.FrameConfig(key) end) end

-- area: a frame, "raid": the raid tier picked in the head.
function ns.PartLists.Unit(area)
    local out = {}
    if area == "general" then return out end
    local function key() return area == "raid" and OF.Raid.Picked() or area end
    local function frame() return OF.FrameConfig(key()) end
    local function entry(part) return type(frame().elements) == "table" and frame().elements[part] or nil end
    local function start() return ns.PartLists.UnitStart(key()) end
    local function startEntry(part) return type(start().elements) == "table" and start().elements[part] or nil end
    local function make(part)
        local o = frame()
        if type(o.elements) ~= "table" then o.elements = {} end
        o.elements[part] = o.elements[part] or {}
        return o.elements[part]
    end
    local function redraw() OF:ApplyChanged() end
    -- o: label, get(e), set(e, v, start): e is the entry of the part, start the one it had at the start.
    local function add(el, o)
        out[#out + 1] = V.Cell({ part = el.key, title = el.label, label = o.label, at = o.at, fmt = o.fmt, choices = o.choices,
            text = o.text, redraw = redraw, get = function() return o.get(entry(el.key) or {}) end,
            set = function(v) o.set(make(el.key), v, startEntry(el.key) or {}) end,
            fresh = function() return o.get(startEntry(el.key) or {}) end })
    end
    -- Puts back fields that are one value.
    local function fields(...)
        local names = { ... }
        return function(e, _, was) for _, k in ipairs(names) do e[k] = was[k] end end
    end
    local function color(el)
        add(el, { label = "Farbe", get = function(e) return e.color and { e.color, e.color == "custom" and e.rgb or "" } or false end,
            set = function(e, _, was) e.color, e.rgb = was.color, ns.Copy(was.rgb) end })
    end
    -- A value of the entry; nothing stored means std, and std is stored as nothing.
    local function field(el, label, name, std, more)
        local o = { label = label, get = function(e) if e[name] == nil then return std end return e[name] end,
            set = function(e, v) if v == std then v = nil end e[name] = v end }
        for k, v in pairs(more or {}) do o[k] = v end
        add(el, o)
    end
    local function layer(el) field(el, "Ebene", "layer", OF.Layers.STANDARD, { choices = LAYERS }) end
    -- A part that is not there until the player adds it, or that the base profile brings.
    local function added(el)
        out[#out + 1] = V.Cell({ part = el.key, title = el.label, label = "Zeigen", redraw = redraw,
            text = function(on) return L(on and "hinzugefügt" or "Aus") end, get = function() return entry(el.key) ~= nil end,
            set = function()
                make(el.key)
                frame().elements[el.key] = ns.Copy(startEntry(el.key))
            end, fresh = function() return startEntry(el.key) ~= nil end })
    end

    local function text(el)
        local name = SHOW_FIELD[el.key]
        local function shown(o, e)
            if e and e.show ~= nil then return e.show end
            return o[name] ~= false
        end
        -- The switch of the frame and the one of the entry each go back: a design that leaves the entry out shows the first.
        out[#out + 1] = V.Cell({ part = el.key, title = el.label, label = "Zeigen", redraw = redraw,
            get = function() return shown(frame(), entry(el.key)) end, set = function()
                frame()[name] = start()[name]
                local was = startEntry(el.key)
                if was or entry(el.key) then make(el.key).show = was and was.show end
            end, fresh = function() return shown(start(), startEntry(el.key)) end })
        if el.key == "health" then
            out[#out + 1] = V.Cell({ part = el.key, title = el.label, label = "Inhalt", redraw = redraw,
                choices = { { "all", "Wie alle" }, { "percent", "Prozent" }, { "value", "Zahl" }, { "both", "Beides" } },
                get = function() return frame().text or "all" end, set = function(v) frame().text = v ~= "all" and v or nil end,
                fresh = function() return start().text or "all" end })
        end
        -- Moved or sized, a text gets both from then on and no longer follows the design.
        add(el, { label = "Platz und Größe", at = { "Größe" },
            get = function(e) return (e.x ~= nil or e.size ~= nil) and { e.x or "", e.y or "", e.size or "" } end,
            set = fields("x", "y", "size", "centerWidth", "justify") })
        field(el, "Schriftart", "font", "all", { choices = function() return ns.Look:TextFontChoices(true) end })
        field(el, "Kontur", "outline", "all", { choices = function() return ns.Look:OutlineChoices(true) end })
        color(el)
        if el.key == "name" then
            field(el, "Textausrichtung", "justify", "LEFT", { choices = { { "LEFT", "Links" }, { "CENTER", "Mitte" } },
                set = fields("justify", "centerWidth") })
        end
        layer(el)
    end

    -- An own place, unless it is the one the design gives: changing another value stores that one.
    local function place(el, usual)
        add(el, { label = "Platz", get = function(e)
            if not e.x then return false end
            local g = OF.Geometry(key())
            local x, y = usual(g.w, g.h)
            return (e.x ~= x or e.y ~= y) and { e.x, e.y or 0 } or false
        end, set = fields("x", "y") })
    end
    local function sign(el)
        local ic = el.icon
        local function std() return ic.default(key()) and true or false end
        add(el, { label = "Zeigen", set = function(e, v) e.show = v end,
            get = function(e) if e.show == nil then return std() end return e.show end })
        field(el, "Größe", "size", ic.size, { fmt = pt })
        place(el, function(w, h) return OF.IconDefault(ic, w, h, key()) end)
        local styles = OF.ICON_STYLES[ic.key]
        if styles then
            field(el, "Stil", "style", styles[1][1], { choices = styles })
            layer(el)
        end
    end

    -- Aura blocks: group, raid and bosses start with one; private auras are there without an entry.
    local function aura(el)
        local part, private = el.key, el.private
        local has = private or OF.AuraHasDefault(key(), part)
        if not has then return added(el) end
        local function std() return startEntry(part) or {} end
        local function value(e, name) return OF.AuraValue(e, part, name) end
        local function one(label, read, write, more)
            local o = { part = part, title = el.label, label = label, redraw = redraw,
                get = function() return read(entry(part) or std()) end, fresh = function() return read(std()) end,
                -- A block that is gone comes back with its defaults.
                set = function(v)
                    local e = entry(part)
                    if not e then
                        e = make(part)
                        for k, d in pairs(std()) do e[k] = ns.Copy(d) end
                    end
                    write(e, v)
                end }
            for k, v in pairs(more or {}) do o[k] = v end
            out[#out + 1] = V.Cell(o)
            return out[#out]
        end
        local function plain(label, name, usual, more)
            one(label, function(e)
                local v = value(e, name)
                if v == nil then return usual end
                return v
            end, function(e, v) e[name] = v end, more)
        end
        if private then
            out[#out + 1] = V.Cell({ part = part, title = el.label, label = "Zeigen", redraw = redraw,
                get = function() return OF.PrivateShown(key(), frame()) and true or false end,
                fresh = function() return OF.PrivateShown(key(), start()) and true or false end, set = function(v) make(part).show = v end })
        else
            local function shown(e) return e ~= nil and e.show ~= false end
            local cell = one("Zeigen", shown, function(e, v) e.show = v end)
            cell.src.get, cell.fresh = function() return shown(entry(part)) end, function() return shown(startEntry(part)) end
        end
        plain("Größe", "size", nil, { fmt = pt })
        -- The rows go with the icons per row; a count between two rows is set under "Mehr …".
        one("Je Reihe", function(e) return value(e, "perRow") end, function(e, v)
            local rows = OF.AuraRows(e, part)
            e.perRow, e.max = v, v * rows
        end)
        one("Reihen", function(e)
            local max, per = value(e, "max"), value(e, "perRow")
            return max % per == 0 and max / per or L("Höchstens") .. " " .. max
        end, function(e, v) e.max = v * value(e, "perRow") end, { at = { "Höchstens" } })
        if private then
            return place(el, function(w, h) return OF.AuraDefault(part, w, h) end)
        end
        one("Platz", function(e) return e.x and { e.x, e.y or 0 } or { e.side or "free" } end, function(e, v)
            if type(v[1]) == "number" then e.x, e.y, e.side = v[1], v[2], nil else e.x, e.y, e.side = nil, nil, v[1] ~= "free" and v[1] or nil end
        end)
        one("Richtung", function(e) return (e.grow or "right") .. (e.growY == "up" and "_up" or "") end, function(e, v)
            e.grow, e.growY = (v:gsub("_up$", "")), v:find("_up$") and "up" or nil
        end, { choices = OF.AURA_GROW_GRID })
        plain("Abstand", "spacing", 2, { fmt = px })
        one("Filter", function(e) return { OF.AuraFilterSet(part, e), OF.AuraHiddenSet(e) } end,
            function(e, v) OF.SetAuraFilters(part, e, v[1], v[2]) end,
            { text = function() return OF.AuraShownText(part, entry(part)) end })
        plain("Restzeit", "time", false)
        if part == "buffs" then plain("Bis", "maxDur", 0) end
        plain("Nur", "only", false)
        plain("Ohne", "without", false)
        plain("Reihenfolge", "sort", "auto", { choices = OF.AURA_SORTS })
        plain("Reihenfolge umkehren", "reverse", false)
        if part == "debuffs" then plain("Eigene größer", "ownSize", 0, { fmt = orPx("Aus") }) end
        plain("Stapelzahl zeigen", "count", true)
        plain("Abklingwischer zeigen", "swipe", true)
        plain("Tooltip auch im Kampf", "tipCombat", true)
        plain("Maus", "mouse", "full", { choices = OF.AURA_MOUSE })
    end

    for _, el in ipairs(D.ELEMENTS) do
        if SHOW_FIELD[el.key] then text(el)
        elseif el.icon then sign(el)
        elseif el.aura then aura(el)
        else added(el) end
    end

    -- The power bar: its height belongs to the frame. The target's target has none.
    if area ~= "tot" then
        local bar = { key = "powerbar", label = "Kraftbalken" }
        out[#out + 1] = V.Cell({ part = bar.key, title = bar.label, label = "Höhe", at = { "Zeigen" }, fmt = orPx("Aus"), redraw = redraw,
            get = function() return frame().power end, fresh = function() return start().power end, set = function(v)
                frame().power = v
                if entry(bar.key) then entry(bar.key).keep = nil end
            end })
        color(bar)
        field(bar, "Textur", "texture", "health", { choices = function() return ns.Look:BarChoices() end })
        field(bar, "Breite", "width", 100, { fmt = percent })
        field(bar, "Platz", "align", "LEFT", { choices = { { "LEFT", "Links" }, { "CENTER", "Mitte" }, { "RIGHT", "Rechts" } } })
        field(bar, "Abstand", "gap", 1, { fmt = px })
    end
    return out
end
