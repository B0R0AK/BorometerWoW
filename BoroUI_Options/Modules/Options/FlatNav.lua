local ns = BoroUI_NS
local L = ns.L

-- Moving about on a flat page (FlatSheet.lua): the picked window, scrolling to a section, the way to a
-- hit of the search, putting rows back.
local N = {}
ns.FlatNav = N
local Row = ns.FlatRow

-- f: the page; nameOf: window -> its name; refresh, layout: read all values again, place all rows again.
function N.Attach(f, nameOf, refresh, layout)
    local sections, cells = f.sections, f.cells
    -- The picker: another window. A key the page does not have is ignored.
    function f.SetArea(key)
        if f.spots[key] then return f.ShowSection(f.spots[key]) end
        local to = f.places[key]
        if to then
            if to[1] then f.SetArea(to[1]) end
            return f.ShowSection(to[2])
        end
        if not nameOf[key] or f.area == key then return end
        f.area = key
        if key ~= f.shared then f.window = key end
        for _, sec in ipairs(sections) do sec.areaLabel = #f.areas > 1 and L(nameOf[key]) or nil end
        if f.onArea then f.onArea(key) end
        refresh()
        layout()
    end
    -- The rows show another set of values under the same pick (a raid tier): their defaults are read anew.
    function f.Reread()
        for _, cell in ipairs(cells) do cell.defaults = {} end
        refresh()
        layout()
    end
    f.window = f.area ~= f.shared and f.area or nil  -- the window picked last
    for _, a in ipairs(f.areas) do if not f.window and a.key ~= f.shared then f.window = a.key end end
    -- Runs fn as if that window were picked: getters and setters follow the picked one. quiet: the head stays as it is.
    function f.At(key, fn)
        local was = f.area
        if key == nil or key == was then return fn() end
        f.area, f.quiet = key, true
        if f.onArea then f.onArea(key) end
        local ok, v = pcall(fn)
        f.area = was
        if f.onArea then
            -- A page remembers its last window also under "Für alle".
            if was == f.shared and f.window then f.onArea(f.window) end
            f.onArea(was)
        end
        f.quiet = nil
        if not ok then error(v, 0) end
        return v
    end
    -- Scrolls to a section and marks it in the list at the right.
    function f.ShowSection(sec)
        if type(sec) == "string" then
            local key = sec
            sec = nil
            for _, other in ipairs(sections) do if other.key == key then sec = other end end
        end
        -- "Geändert" hides the section: show it.
        if sec and not sec.exists and ns.SettingsWindow.Only() then ns.SettingsWindow.SetAll(ns.SettingsWindow.All()) end
        if not (sec and sec.exists) then return end
        if sec.area then f.area = sec.area end
        if f.small then
            f.smallSec = sec
            layout()
        end
        f.marked = sec
        ns.Settings.ScrollTo(-(sec.y or 0) - 4 + (f.gateOffset or 0), sec.card)
        if f.onCount then f.onCount() end
    end
    -- The section at the top of the view.
    function f.SectionAt(scroll)
        local found
        for _, sec in ipairs(sections) do
            -- Of two cards side by side the left one.
            if sec.visible and (not found or -sec.y <= scroll + 30 and sec.y ~= found.y) then found = sec end
        end
        return found
    end
    -- The row an object belongs to; for a part of a block (a tile, a line of a list) the block's.
    function f.CellOf(obj)
        local o = obj
        while o and o ~= f do
            if o.flatCell or o.sec and o.defaults then return o.flatCell or o end
            o = o.GetParent and o:GetParent()
        end
        return obj
    end
    -- Search: picks a window that has the row, switches to "Alles" if it needs that.
    function f.RevealObj(obj)
        local cell = f.CellOf(obj)
        if ns.SettingsWindow.Only() then ns.SettingsWindow.SetAll(ns.SettingsWindow.All()) end
        if not cell.sec then
            for _, sec in ipairs(sections) do
                if sec.head == obj then f.smallSec, f.area = sec, sec.area or f.area end
            end
            if f.small then layout() end
            return
        end
        if not Row.Allowed(cell, f.area) then
            for _, a in ipairs(f.areas) do if Row.Allowed(cell, a.key) then f.SetArea(a.key) break end end
        end
        f.smallSec, f.marked, f.area = cell.sec, cell.sec, cell.sec.area or f.area
        if cell.more and not ns.SettingsWindow.All() then ns.SettingsWindow.SetAll(true) else layout() end
    end
    -- Puts every changed row of the open window back, or those of one section. One step to undo.
    function f.ResetRows(control, sec)
        ns.UI.Edit(control, function()
            local redraw = {}
            for _, cell in ipairs(cells) do
                if (sec == nil or cell.sec == sec) and Row.Allowed(cell, f.area) and cell.changed then
                    local fn = Row.PutDefault(cell, f.area)
                    if fn then redraw[fn] = true end
                end
            end
            for fn in pairs(redraw) do fn() end
            refresh()
        end)
        if ns.SettingsWindow.Only() then layout() end
    end
    -- Under the gate of a switched-off module (Settings.lua) only the free sections show, whole.
    function f.HasFree() return next(f.freeAreas) ~= nil end
    function f.SetGated(on)
        on = on and true or false
        if f.gated == on then return end
        f.gated, f.small, f.sheetW = on, false, 640
        if on and not f.freeAreas[f.area] then f.area = next(f.freeAreas) end
        layout()
    end
end
