local ns = BoroUI_NS
local L = ns.L

-- Which values the parts of a unit frame have (Options/PartValues.lua). They are stored in
-- frames[<frame>].elements[<part>]; a part without an entry stands as in the design. The default of a value
-- is the one at the start (V.InStart), which "Element zurücksetzen" leaves behind too. A part the player
-- added is one value: "Zeigen". Its fields have marks of their own against what it got when it was added.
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
    -- Parts that are not on every frame, and whether the player added this one.
    local function optional(el) return (el.slot or el.bar or el.aura) and not el.private end
    local function byPlayer(el) return optional(el) and not startEntry(el.key) end
    -- What a part began with.
    local function origin(el)
        local was, e = startEntry(el.key), entry(el.key)
        if was or not optional(el) then return was or {} end
        if e and e.start then return e.start end
        -- Added before `start` was kept: what it would get now.
        local g = OF.Geometry(key())
        was = { show = true }
        if el.slot then
            was.content, was.size = "hp_value", 11
            was.x, was.y = OF.TextDefault(el.slot, g.w, g.h, key())
        elseif el.bar then
            was.x, was.y, was.w, was.h = OF.BarDefault(el.key, g.w, g.h)
        end
        return was
    end
    local function current(el) return entry(el.key) or optional(el) and origin(el) or {} end
    -- fn(e) writes into the entry. One that the base profile brought and is gone comes back first; a part that
    -- was never added stays away.
    local function write(el, fn)
        if not entry(el.key) and optional(el) then
            if byPlayer(el) then return end
            make(el.key)
            frame().elements[el.key] = ns.Copy(origin(el))
        end
        fn(make(el.key))
    end
    -- o: label, get(e), set(e, v, was): e is the entry of the part, was the one it began with.
    local function add(el, o)
        out[#out + 1] = V.Cell({ part = el.key, title = el.label, label = o.label, at = o.at, fmt = o.fmt, choices = o.choices,
            text = o.text, redraw = redraw, quiet = function() return byPlayer(el) end,
            get = function() return o.get(current(el)) end, fresh = function() return o.get(origin(el)) end,
            set = function(v) write(el, function(e) o.set(e, v, origin(el)) end) end })
    end
    -- Puts back fields of the entry that are one value.
    local function fields(...)
        local names = { ... }
        return function(e, _, was) for _, k in ipairs(names) do e[k] = ns.Copy(was[k]) end end
    end
    local function color(el)
        add(el, { label = "Farbe", get = function(e) return e.color and { e.color, e.color == "custom" and e.rgb or "" } or false end,
            set = fields("color", "rgb") })
    end
    -- A value of the entry; nothing stored means std.
    local function field(el, label, name, std, more)
        local o = { label = label, get = function(e) if e[name] == nil then return std end return e[name] end,
            set = fields(name) }
        for k, v in pairs(more or {}) do o[k] = v end
        add(el, o)
    end
    local function layer(el) field(el, "Ebene", "layer", OF.Layers.STANDARD, { choices = LAYERS }) end
    -- A part that is not there until the player adds it, or that the base profile brings.
    local function added(el)
        out[#out + 1] = V.Cell({ part = el.key, title = el.label, label = "Zeigen", redraw = redraw,
            text = function(on) return L(not on and "Aus" or byPlayer(el) and "hinzugefügt" or "An") end,
            get = function()
                local e = entry(el.key)
                return e ~= nil and (byPlayer(el) or e.show ~= false)
            end, fresh = function()
                local was = startEntry(el.key)
                return was ~= nil and was.show ~= false
            end, set = function(v)
                if byPlayer(el) then
                    if entry(el.key) then frame().elements[el.key] = nil end
                else
                    write(el, function(e) e.show = v end)
                end
            end })
    end
    local function ownPlace(el)
        add(el, { label = "Platz", get = function(e)
            if not e.x then e = origin(el) end
            return { e.x or 0, e.y or 0 }
        end, set = fields("x", "y") })
    end
    local function free(el)
        added(el)
        field(el, "Inhalt", "content", "hp_value", { choices = OF.TEXT_CONTENTS })
        field(el, "Größe", "size", 11, { fmt = pt })
        ownPlace(el)
        field(el, "Schriftart", "font", "all", { choices = function() return ns.Look:TextFontChoices(true) end })
        field(el, "Kontur", "outline", "all", { choices = function() return ns.Look:OutlineChoices(true) end })
        color(el)
        layer(el)
    end
    local function bar(el)
        added(el)
        field(el, "Breite", "w", nil, { fmt = px })
        field(el, "Höhe", "h", nil, { fmt = px })
        ownPlace(el)
        if el.key == "power2" then field(el, "Art", "ptype", "mana", { choices = OF.POWER2_TYPES }) end
        if not OF.BUFFBARS[el.key] then return end
        field(el, "Buff", "spell", false, { set = fields("spell", "spells", "spellsOf") })  -- spells: its ranks, found by a scan
        for _, f in ipairs({ { "Nur meiner", "mine" }, { "Symbol", "icon" }, { "Name", "name" }, { "Restzeit", "time" } }) do
            field(el, f[1], f[2], true)
        end
        field(el, "Art", "kind", "buff", { choices = OF.BUFFBAR_KINDS })
        color(el)
        field(el, "Dauer bis", "maxDur", 0, { fmt = function(v) return v <= 0 and L("Aus") or ("%d\194\160s"):format(v) end })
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
        if not has then added(el) end
        local function value(e, name) return OF.AuraValue(e, part, name) end
        local function one(label, read, put, more)
            local o = { label = label, get = read, set = put }
            for k, v in pairs(more or {}) do o[k] = v end
            add(el, o)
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
        elseif has then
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
        one("Platz", function(e)
            if e.x or e.side then return e.x and { e.x, e.y or 0 } or { e.side } end
            local g = OF.Geometry(key())
            local x, y = OF.AuraDefault(part, g.w, g.h)
            return { x, y }
        end, function(e, v)
            if type(v[1]) == "number" then e.x, e.y, e.side = v[1], v[2], nil else e.x, e.y, e.side = nil, nil, v[1] end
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
        if part == "buffs" and area == "player" then plain("Rechtsklick entfernt den Buff", "cancel", false) end
        plain("Maus", "mouse", "full", { choices = OF.AURA_MOUSE })
    end

    for _, el in ipairs(D.ELEMENTS) do
        if SHOW_FIELD[el.key] then text(el)
        elseif el.icon then sign(el)
        elseif el.aura then aura(el)
        elseif el.slot then free(el)
        else bar(el) end
    end

    -- The power bar: its height belongs to the frame. The target's target has none.
    if area ~= "tot" then
        local power = { key = "powerbar", label = "Kraftbalken" }
        out[#out + 1] = V.Cell({ part = power.key, title = power.label, label = "Höhe", at = { "Zeigen" }, fmt = orPx("Aus"), redraw = redraw,
            get = function() return frame().power end, fresh = function() return start().power end, set = function(v)
                frame().power = v
                if entry(power.key) then entry(power.key).keep = nil end
            end })
        color(power)
        field(power, "Textur", "texture", "health", { choices = function() return ns.Look:BarChoices() end })
        field(power, "Breite", "width", 100, { fmt = percent })
        field(power, "Platz", "align", "LEFT", { choices = { { "LEFT", "Links" }, { "CENTER", "Mitte" }, { "RIGHT", "Rechts" } } })
        field(power, "Abstand", "gap", 1, { fmt = px })
    end
    return out
end
