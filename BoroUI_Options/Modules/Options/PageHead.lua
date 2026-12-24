local ns = BoroUI_NS
local L = ns.L

-- Head of a settings page: main switch, action tiles, area chips. The sheet shows only the
-- chosen area.
local H = {}
ns.PageHead = H
local Theme = ns.Theme
local C = Theme.color

local GAP, TILE_H = 10, 68
H.TILE_H = TILE_H

-- o.page, o.areas = { { key, "Label" } }, o.get(), o.set(key), o.onArea(key),
-- o.switch = { label, get, set, hint, onChange }, o.tiles = { { id, "Titel", "Satz", onClick,
-- hot, macro, blocked } }. Returns the sheet api and its frame; the page calls H.Finish(s, f).
function H.Sheet(o)
    local Settings, UI = ns.Settings, ns.UI
    local width = Settings.PAGE_W
    local chips
    if o.areas and #o.areas > 1 then
        chips = UI.Chips(UIParent, width, o.areas, o.get, function(k)
            local page = Settings.Page(o.page)
            if page and page.SetArea then page.SetArea(k) end
        end)
    end
    local tilesY = o.switch and -50 or 0
    local chipsY = tilesY - ((o.tiles and #o.tiles > 0) and (TILE_H + 16) or 0)
    local headH = -chipsY + (chips and ((chips:GetHeight() or 32) + 14) or 0)
    local s, f = Settings.Sheet(width, { top = headH, area = o.get and o.get() or nil })
    if chips then
        chips:SetParent(f)
        chips:SetPoint("TOPLEFT", f, "TOPLEFT", 0, chipsY)
    end
    f.chips = chips

    -- Main switch.
    if o.switch then
        local sw = o.switch
        local start = sw.get()
        local on = UI.Check(f, 420, sw.label, sw.get, sw.set, function()
            s.refresh()
            if sw.onChange then sw.onChange() end
        end)
        on:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -2)
        on.Refresh0 = on.Refresh
        function on:Refresh() self:Refresh0(sw.get() ~= start and L("nach /reload") or nil) end
        s.watch(on)
        s.search(sw.label, on)
        if sw.hint then
            local hint = Theme:Text(f, nil, C.dimmer, "hint")
            hint:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -26)
            hint:SetPoint("RIGHT", f, "LEFT", width, 0)
            hint:SetJustifyH("LEFT")
            hint:SetText(L(sw.hint))
            f.switchHint = hint
        end
        f.switch = on
    end

    -- Action tiles side by side.
    f.tiles = {}
    local list = o.tiles or {}
    local cols = math.max(2, math.min(3, #list))
    local tw = math.floor((width - (cols - 1) * GAP) / cols)
    for i, t in ipairs(list) do
        local tile = UI.ActionTile(f, tw, TILE_H, t[2], t[3], t[4], { hot = t.hot, macro = t.macro })
        tile:SetPoint("TOPLEFT", f, "TOPLEFT", (i - 1) * (tw + GAP), tilesY)
        -- t.blocked() gives a reason while the tile cannot act (a switch on another page is off).
        if t.blocked then
            function tile:Refresh() self:SetBlocked(t.blocked()) end
            s.watch(tile)
        end
        f.tiles[t[1]] = tile
        f.tiles[i] = tile
        s.search(t[2], tile, t[3])
    end

    f.onArea = function(k)
        if o.set then o.set(k) end
        if chips then chips:Refresh() end
        if o.onArea then o.onArea(k) end
    end
    -- Under a closed gate (Settings.lua) switch and tiles go; the chips of the free areas move up.
    f.onGate = function(gated)
        if f.switch then f.switch:SetShown(not gated) end
        if f.switchHint then f.switchHint:SetShown(not gated) end
        for _, t in ipairs(f.tiles) do t:SetShown(not gated) end
        f.gateTop = 0
        if not chips then return end
        local n = 0
        for _ in pairs(f.freeAreas) do n = n + 1 end
        chips:Only(gated and f.freeAreas or nil)
        chips:Refresh()
        chips:ClearAllPoints()
        chips:SetPoint("TOPLEFT", f, "TOPLEFT", 0, gated and 0 or chipsY)
        chips:SetShown(not gated or n > 1)
        if gated and n > 1 then f.gateTop = (chips:GetHeight() or 32) + 14 end
    end
    return s, f
end

-- Ends the page: the chosen area shows (a stale choice falls back to the first).
function H.Finish(s, f, area)
    local known = false
    for _, a in ipairs(f.areas) do if a.key == area then known = true end end
    if not known and f.areas[1] then area = f.areas[1].key end
    f.area = area
    if area then f.onArea(area) end
    return s.finish()
end

-- Closes the settings window.
function H.CloseSettings()
    local w = rawget(_G, "BorometerSettings")
    if w then w:Hide() end
end
