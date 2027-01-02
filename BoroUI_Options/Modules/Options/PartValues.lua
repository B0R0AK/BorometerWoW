local ns = BoroUI_NS
local L = ns.L

-- The values at the parts of a stage ("geändert"): every value a card shows is an entry like a row of the
-- page, without a frame. So the list of changed settings, the counts and the reset treat both alike.
-- Which values there are: PartLists.lua (nameplates, cast bars, meter), OwnFrames/UnitPartLists.lua.
local V = {}
ns.PartValues = V
local Theme, Row = ns.Theme, ns.FlatRow
local C = Theme.color
local LINE = 22

-- What the profile in use started with: the settings of its base profile (Welcome.lua), else those of a new
-- one, in the designs picked now. So what a design or a base profile sets is a default, not a change.
local start, madeFor
local function startNow()
    local Config, OF, DMS, W = ns.Config, ns.OwnFramesModule, ns.DamageMeterSkin, ns.Welcome
    local design, rows = OF.DesignName(), DMS.IsPoster() and DMS.PosterForm() or "own"
    local base = Config:Get("base")
    -- What BoroUI lays over a profile at a login is no change either, once that login was.
    local now, same = { Config:Get("movers"), design, rows, W.ProfileRole() or false,
        Config:Get("meter").lookVersion == DMS.LOOK_VERSION, base.look or false, base.rows or false, base.w, base.h }, start ~= nil
    for i, v in ipairs(now) do same = same and madeFor[i] == v end
    if same then return start end
    local data = W.StartSettings()
    start, madeFor = setmetatable({}, { __index = function(t, section)
        local s = ns.Copy(data[section] or {})
        Config._fill(s, Config:Defaults(section) or {})
        rawset(t, section, s)
        return s
    end }), now
    V.InStart(function()
        if now[5] then DMS.Migrate() end
        OF.PickDesign(design)
        if now[7] then DMS.RowDesigner.Lay("own") end  -- picked by the player, not by the base profile
        DMS.RowDesigner.Lay(rows)
    end)
    return start
end
-- Runs fn while the settings are those at the start, and returns its result.
function V.InStart(fn)
    local ok, v = Row.Default(fn, startNow())
    if not ok then error(v, 0) end
    return v
end
function V.Start(section) return startNow()[section] end

-- One value. o: { part, title (the part's name), label (as on the card), get, set, fresh() -> the default,
-- redraw, and as needed: fmt, choices, text(v) (the value in words), at (more labels that get the mark), view,
-- quiet() -> true: the value has its mark but is not counted (a field of a part that counts as added).
function V.Cell(o)
    local marks = { [L(o.label)] = true }
    for _, text in ipairs(o.at or {}) do marks[L(text)] = true end
    return { part = o.part, view = o.view, field = L(o.label), name = L(o.title) .. ": " .. L(o.label), marks = marks,
        control = { box = true, fmt = o.fmt, choices = o.choices }, text = o.text, defaults = {},
        src = { get = o.get, set = o.set }, fresh = o.fresh, redraw = o.redraw, quiet = o.quiet }
end

-- A value kept under `key` in a table. now(), base(): the table in use and the one of a new profile.
function V.Key(o, now, base, key)
    local function read(t) return t and t[key] end
    o.get = function()
        local v = read(now())
        if v == nil then v = read(base()) end  -- not stored yet
        return v
    end
    o.set = function(v) now()[key] = v end
    o.fresh = function() return read(base()) end
    return V.Cell(o)
end

-- Place of a part: anchor and offset are one value.
function V.Place(o, now, base)
    local function read(t) return { t.point or "", t.x or 0, t.y or 0 } end
    o.label = "Platz"
    o.get, o.fresh = function() return read(now()) end, function() return read(base()) end
    o.set = function(v)
        local t = now()
        t.point, t.x, t.y = v[1] ~= "" and v[1] or nil, v[2], v[3]
    end
    return V.Cell(o)
end

local function putBack(control, f, list)
    ns.UI.Edit(control, function()
        V.Put(list)
        f.Refresh()
    end)
    if ns.SettingsWindow.Only() then f.Relayout() end
end
-- Puts the defaults of some entries back and redraws what they belong to, each once.
function V.Put(list)
    local redraw = {}
    for _, cell in ipairs(list) do redraw[Row.PutDefault(cell)] = true end
    for fn in pairs(redraw) do fn() end
end

-- The changed values of the open window as lines in the page: a click leads to the part.
local function list(s, f)
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(s.inner, LINE)
    box.minWidth, box.rows = 200, {}
    local height = LINE
    local function row(i)
        local r = box.rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, box)
        r:SetHeight(LINE)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * LINE)
        r:SetPoint("RIGHT", box, "RIGHT", 0, 0)
        r.go = ns.FlatSheet.Link(r, function() f.bench.Reveal(r.cell) end)
        r.go:SetPoint("LEFT", 0, 0)
        r.back = ns.FlatSheet.Link(r, function(self) putBack(self, f, { r.cell }) end)
        r.back:SetText(L("zurück"))
        r.back:SetPoint("RIGHT", 0, 0)
        r.value = Theme:Text(r, nil, C.gold, "labelBold")
        r.value:SetPoint("LEFT", r.go, "RIGHT", 8, 0)
        r.value:SetPoint("RIGHT", r.back, "LEFT", -8, 0)
        r.value:SetJustifyH("RIGHT")
        r.value:SetWordWrap(false)
        r.go:Show()
        r.back:Show()
        box.rows[i] = r
        return r
    end
    function box:FitWidth(w) self:SetWidth(w) end
    function box:DynHeight() return height end
    function box:Refresh()
        local cells = f.parts.Changed(f.area)
        for i, cell in ipairs(cells) do
            local r = row(i)
            r.cell = cell
            r.go:SetText(cell.name)
            r.value:SetText(Row.ValueText(cell))
            r.back.undoLabel = cell.name
            r:Show()
        end
        for i = #cells + 1, #box.rows do box.rows[i]:Hide() end
        local was = height
        height = #cells * LINE + 4
        if height ~= was and f.laidOut then f.Relayout() end
    end
    return box
end

-- Gives a page with a stage its values at parts, in the section "Teile im Bild" that shows only while one is
-- changed. build(area) -> the entries of a window; only: the windows that have a stage, nil: all.
function V.Attach(s, f, build, only)
    local built = {}
    f.parts = { flows = {} }
    function f.parts.All(area)
        local key = area or ""
        built[key] = built[key] or build(area)
        return built[key]
    end
    -- part, view: only those of one card. all: also the quiet ones.
    function f.parts.Changed(area, part, view, all)
        local out = {}
        for _, cell in ipairs(f.parts.All(area)) do
            if (part == nil or cell.part == part and cell.view == view) and (all or not (cell.quiet and cell.quiet()))
                and Row.IsChanged(cell) then out[#out + 1] = cell end
        end
        return out
    end
    f.parts.sec = s.section("Teile im Bild")
    s.only(only)
    f.parts.box = s.custom(list(s, f))
    f.parts.box.flatCell.number = function() return #f.parts.Changed(f.area) end
    s.only(nil)
end

-- Marks the changed fields of a card. flow: its fields, posBar: X and Y under the picture (DesignKit.lua).
function V.Mark(f, flow, part, view, posBar)
    local cells = part and f.parts.Changed(f.area, part, view, true) or {}
    local function reset(button, cell)
        button.undoLabel = cell.name
        putBack(button, f, { cell })
    end
    flow.Mark(cells, reset)
    f.parts.flows[flow] = true  -- tests
    local mark = posBar.mark
    mark:Hide()
    for _, cell in ipairs(cells) do
        if (cell.marks[L("Platz")] or cell.marks[L("Platz und Größe")]) and posBar.posX:IsShown() then
            mark.cell, mark.reset = cell, reset
            mark:Show()
        end
    end
end
