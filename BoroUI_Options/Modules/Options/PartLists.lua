local ns = BoroUI_NS

-- Which values the parts on a stage have (PartValues.lua): nameplates, cast bars and rows of the meter. The
-- labels are those of the fields on the card.
local P = {}
ns.PartLists = P
local V, Theme = ns.PartValues, ns.Theme
local px = Theme.Px
local function pt(v) return ("%s\194\160pt"):format(v) end
local function auto(fmt) return function(v) return v == 0 and ns.L("Auto") or fmt(v) end end
local function fonts() return ns.Look:TextFontChoices(true) end
local function outlines() return ns.Look:OutlineChoices(true) end
-- "Wie alle" stores nothing.
local function likeAll(v) return v == nil and ns.L("Wie alle") or nil end

-- rows: { label, key, fmt or choices, more labels }. Adds one entry each to `out`.
local function fill(out, rows, el, now, base, redraw, view)
    for _, r in ipairs(rows) do
        local list = type(r[3]) == "table" and r[3] or nil
        out[#out + 1] = V.Key({ part = el.key, title = el.label, label = r[1], fmt = not list and r[3] or nil, choices = list,
            at = r[4], redraw = redraw, view = view }, now, base, r[2])
    end
end

-- Nameplates; design: the one in use.
function P.Nameplates(design)
    local N, D, out = ns.Nameplates, ns.NameplateDesigner, {}
    if not design or design == "blizzard" then return out end
    local function own() return N.Config()[design] end
    local function std() return ns.Config:Defaults("nameplates")[design] end
    local function all() return ns.Config:Defaults("nameplates") end
    for _, el in ipairs(D.ELEMENTS) do
        local key, aura = el.key, D.AURAS[el.key]
        local function now() return own().parts[key] end
        local function base() return std().parts[key] end
        local text = D.TEXT[key] or key == "cast"
        local rows = { { "Zeigen", "show" }, { text and "Schriftgröße" or key == "combo" and "Höhe" or "Größe", "size", text and pt or px } }
        local function add(...) for _, r in ipairs({ ... }) do rows[#rows + 1] = r end end
        if key == "quest" then add({ "Art", "style", N.QUEST_STYLES })
        elseif key == "arrows" then add({ "Form", "form", N.ARROWS }, { "Abstand zum Balken", "gap", px })
        elseif key == "combo" then add({ "Breite eines Punkts", "width", px }, { "Abstand", "gap", px })
        elseif key == "execute" then add({ "Bei Prozent Leben", "at", function(v) return ("%d\194\160%%"):format(v) end })
        elseif key == "cast" then
            add({ "Höhe", "height", px }, { "Symbol des Zaubers", "icon" }, { "Schild-Zeichen: nicht unterbrechbar", "shield" },
                { "Ziel des Zaubers nennen", "target" })
        elseif aura then
            add({ "Welche", "filter", N.AURA_FILTERS[key] }, { "Höchstzahl", "max" }, { "Reihen", "rows" }, { "Abstand", "gap", px },
                { "Wächst", "grow", N.AURA_GROW }, { "Form", "form", N.AURA_FORMS }, { "Reihenfolge", "sort", N.AURA_SORTS },
                { "Rand nach Art der Aura", "rim" }, { "Stapelzahl zeigen", "count" }, { "Ablaufschatten über dem Symbol", "swipe" },
                { "Restzeit zeigen", "time" }, { "Größe der Zeit", "timeSize", auto(pt) }, { "Schreibweise", "timeFormat", N.AURA_TIMES },
                { "Nur diese", "only" }, { "Diese nie", "without" })
        end
        fill(out, rows, el, now, base, D.Change)
        if D.Movable(key) then out[#out + 1] = V.Place({ part = key, title = el.label, at = { "Ankerpunkt" }, redraw = D.Change }, now, base) end
        -- What the design or all designs share stands at one part only.
        if key == "health" then fill(out, { { "Höhe", "height", px } }, el, own, std, D.Change)
        elseif key == "percent" then fill(out, { { "Inhalt", "healthText", ns.NameplatesPage.TEXTS } }, el, N.Config, all, D.Change)
        elseif key == "auras" then fill(out, { { "Deine Debuffs an der Plakette", "auras" } }, el, N.Config, all, D.Change)
        elseif key == "cast" then
            fill(out, { { "Ziel des Zaubers in Klassenfarbe", "castAimClass" }, { "Marke, wenn der Zauber auf dich zielt", "castAimMe" },
                { "Farbe nach deinem Unterbrecher", "castKick" },
                { "Unterbrochen", "castHold", function(v) return ("%s\194\160s"):format(v) end } }, el, N.Config, all, D.Change)
        end
    end
    return out
end

-- Cast bars. Bars that look like the player's have no values of their own: they count once, at the player. A
-- bar with its own look starts with the player's: that copy is its default, made or not made yet.
function P.Cast(bar)
    local CL, D, out = ns.CastLayout, ns.CastDesigner, {}
    if bar == "general" then return out end
    -- Only looks: a layout that was never opened is not made here.
    local function stored() return CL.LayoutKey(bar) == bar and CL.Config().layouts and CL.Config().layouts[bar] end
    local function std()
        local lay = stored()
        return lay and lay.start or CL.StartLayout(bar)
    end
    local function own() return stored() or bar == "player" and CL.Default(true) or std() end
    local ROWS = {
        icon = { { "Lage", "side", { { "left", "Links" }, { "right", "Rechts" } } }, { "Größe", "size", auto(px) }, { "Abstand", "gap", px } },
        spark = { { "Breite", "w", px }, { "Höhe", "h", auto(px) } },
        shield = { { "Lage", "on", { { "icon", "Am Symbol" }, { "bar", "Am Balken" } } }, { "Größe", "size", auto(px) } },
    }
    for _, el in ipairs(D.ELEMENTS) do
        local key = el.key
        if key == "bar" then
            fill(out, { { "Höhe", "height", px } }, el, own, std, D.Change)
            local texture = V.Key({ part = key, title = el.label, label = "Balkentextur", redraw = D.Change,
                choices = function() return ns.Look:BarChoices() end }, own, std, "texture")
            out[#out + 1] = texture
        else
            local function now() return own()[key] end
            local function base() return std()[key] end
            fill(out, { { "Zeigen", "show" } }, el, now, base, D.Change)
            fill(out, ROWS[key] or {}, el, now, base, D.Change)
            if key == "name" or key == "time" then P.Text(out, el, now, base, D.Change, auto(pt)) end
            if CL.DEFAULT[key].x then out[#out + 1] = V.Place({ part = key, title = el.label, redraw = D.Change }, now, base) end
        end
    end
    return out
end

-- Font, outline and, with sizeFmt, size of a text.
function P.Text(out, el, now, base, redraw, sizeFmt, view)
    if sizeFmt then fill(out, { { "Schriftgröße", "size", sizeFmt } }, el, now, base, redraw, view) end
    for _, t in ipairs({ { "Schrift", "font", fonts }, { "Kontur", "outline", outlines } }) do
        local cell = V.Key({ part = el.key, title = el.label, label = t[1], choices = t[3], redraw = redraw, view = view }, now, base, t[2])
        cell.src.get = function() return now()[t[2]] end  -- nothing stored is a value of its own here: "Wie alle"
        cell.text = likeAll
        out[#out + 1] = cell
    end
end

-- Rows of the meter and of the breakdown; only the first window has the stage.
function P.Meter(area)
    local DMS, out = ns.DamageMeterSkin, {}
    if area ~= "1" then return out end
    local cfg = DMS.Config
    local function all() return ns.ProfileStart.Section("meter") end
    local redraw = DMS.RowDesigner.Changed
    for _, v in ipairs({ { "row", "%s" }, { "spellRow", "%s (Aufschlüsselung)" } }) do
        local view, where = v[1], v[2]
        for _, part in ipairs(DMS.RowDesigner.ELEMENTS) do
            local key = part.key
            local el = { key = key, label = ns.L(where):format(ns.L(part.label)) }
            local function now() return cfg()[view][key] end
            local function base() return all()[view][key] end
            if key == "bar" then
                fill(out, { { "Form", "mode", { { "full", "Volle Höhe" }, { "bottom", "Streifen unten" }, { "top", "Streifen oben" } } },
                    { "Höhe", "h", px }, { "Abstand", "gap", px } }, el, now, base, redraw, view)
                if view == "row" then fill(out, { { "Schräg geschnitten", "barCut" } }, el, cfg, all, redraw, view) end
            else
                fill(out, { { "Zeigen", "show" } }, el, now, base, redraw, view)
                if key == "icon" then
                    fill(out, { { "Lage", "side", { { "left", "Links" }, { "right", "Rechts" } } }, { "Größe", "size", auto(px) } }, el, now, base, redraw, view)
                    if view == "row" then
                        fill(out, { { "Symbolsatz", "iconSet", DMS.ICON_SETS } }, el, function() return cfg().row end,
                            function() return all().row end, redraw, view)
                    end
                else
                    local size = view == "row" and { name = "nameSize", value = "valueSize" } or { name = "bdNameSize", value = "bdValueSize" }
                    local cell = V.Key({ part = key, title = el.label, label = "Schriftgröße", redraw = redraw, view = view,
                        text = function(v) return v == nil and ns.L("Wie das Meter") or pt(v) end }, cfg, all, size[key])
                    cell.src.get = function() return cfg()[size[key]] end
                    out[#out + 1] = cell
                    P.Text(out, el, now, base, redraw, nil, view)
                    out[#out + 1] = V.Place({ part = key, title = el.label, redraw = redraw, view = view }, now, base)
                    if key == "value" then
                        fill(out, { { "Neben dem Balken", "beside" } }, el, now, base, redraw, view)
                        -- Off is stored as nothing or as false.
                        local last = out[#out]
                        last.src.get, last.fresh = function() return now().beside == true end, function() return base().beside == true end
                    elseif view == "row" then
                        fill(out, { { "Nur Vorname", "nameMode", { { "full", "Aus" }, { "first", "An" } } } }, el, function() return cfg().row end,
                            function() return all().row end, redraw, view)
                    end
                end
            end
        end
    end
    return out
end
