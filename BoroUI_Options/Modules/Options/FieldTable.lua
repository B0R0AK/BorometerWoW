local ns = BoroUI_NS
local L = ns.L

-- The info fields as a table: one line per field with a switch for the info bar and one for the
-- minimap. A line is dragged up or down by its grip; the order holds for both places.
local T = {}
ns.FieldTable = T
local Theme = ns.Theme
local C = Theme.color
local HEAD, ROW = 24, 28
local AT = { bar = -108, map = -14 }  -- the two columns, from the right edge

-- Shown on the minimap or not. On again takes the place it had, else the field's own.
local lastPlace = {}
local function onMap(key) return ns.MinimapFields.Place(key) ~= "off" end
local function setMap(key, on)
    local F = ns.MinimapFields
    if not on then
        lastPlace[key] = F.Place(key)
        F.SetPlace(key, "off")
        return
    end
    local def = F.DEFS[key]
    local place = lastPlace[key] or def.default
    if not place or place == "off" then
        for _, p in ipairs(def.places) do if p ~= "off" then place = p break end end
    end
    F.SetPlace(key, place)
end

-- inBar(): the info bar is on; setBar(key, on); apply(): redraws bar and minimap.
function T.Build(parent, inBar, setBar, apply)
    local F, UI = ns.MinimapFields, ns.UI
    local t = CreateFrame("Frame", nil, parent)
    t.minWidth, t.rows = 290, {}
    local function caption(text, x)
        local fs = Theme:Text(t, nil, C.dimmer, "hint")
        fs:SetText(L(text))
        if x then fs:SetPoint("TOP", t, "TOPRIGHT", x - 13, -4) else fs:SetPoint("TOPLEFT", 30, -4) end
    end
    caption("Feld")
    caption("Leiste", AT.bar)
    caption("Minimap", AT.map)

    local function changed()
        apply()
        t:Refresh()
    end
    local function row(i)
        local r = CreateFrame("Frame", nil, t)
        r:SetHeight(ROW)
        r:SetMovable(true)
        r.band = r:CreateTexture(nil, "BACKGROUND")
        r.band:SetTexture(Theme.bar)
        r.band:SetAllPoints(r)
        r.band:SetVertexColor(1, 1, 1, i % 2 == 1 and 0.035 or 0)
        r.name = Theme:Text(r, nil, C.inkSoft, "label")
        r.name:SetPoint("LEFT", 30, 0)
        r.name:SetPoint("RIGHT", r, "RIGHT", AT.bar - 34, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        -- The grip: six dots.
        local grip = CreateFrame("Button", nil, r)
        grip:SetSize(24, ROW)
        grip:SetPoint("LEFT", 2, 0)
        local dots = {}
        for d = 0, 5 do
            local dot = grip:CreateTexture(nil, "ARTWORK")
            dot:SetTexture(Theme.bar)
            dot:SetSize(2, 2)
            dot:SetPoint("CENTER", (d % 2) * 5 - 2.5, (math.floor(d / 2) - 1) * 5)
            dots[#dots + 1] = dot
        end
        local function paint(c) for _, dot in ipairs(dots) do dot:SetVertexColor(c[1], c[2], c[3], 1) end end
        paint(C.dimmer)
        grip:SetScript("OnEnter", function(self)
            paint(C.inkHi)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("Ziehen ändert die Reihenfolge in Infoleiste und Minimap"))
            GameTooltip:Show()
        end)
        grip:SetScript("OnLeave", function() paint(C.dimmer) GameTooltip:Hide() end)
        grip:RegisterForDrag("LeftButton")
        grip:SetScript("OnDragStart", function()
            t.dragging = r
            r:SetFrameLevel(t:GetFrameLevel() + 20)
            r:SetAlpha(0.8)
            r:SetWidth(t:GetWidth())  -- moving drops the two anchors that gave the width
            r:StartMoving()
        end)
        local function drop()
            if t.dragging ~= r then return end
            t.dragging = nil
            r:StopMovingOrSizing()
            r:SetFrameLevel(t:GetFrameLevel() + 1)
            r:SetAlpha(1)
        end
        grip:SetScript("OnDragStop", function()
            if t.dragging ~= r then return end
            drop()
            local _, y = GetCursorPosition()
            local scale = t:GetEffectiveScale() or 1
            t:MoveTo(r.key, math.floor(((t:GetTop() or 0) - HEAD - y / scale) / ROW) + 1)
        end)
        grip:SetScript("OnHide", function()  -- the window closed while dragging: back to its place
            if t.dragging == r then drop() t:Refresh() end
        end)
        r.grip, r.undoName = grip, ""
        r.bar = UI.Check(r, 26, "", function() return ns.Config:Get("infobar").fields[r.key] == true end,
            function(v) setBar(r.key, v) end, changed)
        r.bar:SetPoint("RIGHT", AT.bar, 0)
        r.map = UI.Check(r, 26, "", function() return onMap(r.key) end, function(v) setMap(r.key, v) end, changed)
        r.map:SetPoint("RIGHT", AT.map, 0)
        r.bar.undoLabel = function() return L("Infoleiste") .. " › " .. L(F.DEFS[r.key].label) end
        r.map.undoLabel = function() return L("Minimap") .. " › " .. L(F.DEFS[r.key].label) end
        t.rows[i] = r
        return r
    end
    t.undoName = L("Reihenfolge")

    -- Puts a field at a place in the order (1 = first).
    function t:MoveTo(key, to)
        local order = F.Order()
        to = math.max(1, math.min(#order, to))
        local from
        for i, k in ipairs(order) do if k == key then from = i end end
        if from and from ~= to then
            UI.Edit(t, function()
                for _ = 1, math.abs(to - from) do F.Move(key, to > from and 1 or -1) end
                apply()
            end)
        end
        t:Refresh()
    end
    function t:Refresh()
        local on = inBar()
        for i, key in ipairs(F.Order()) do
            local r = t.rows[i] or row(i)
            r.key = key
            r.name:SetText(L(F.DEFS[key].label))
            if t.dragging ~= r then
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", t, "TOPLEFT", 0, -HEAD - (i - 1) * ROW)
                r:SetPoint("RIGHT", t, "RIGHT", 0, 0)
            end
            r.bar:Refresh()
            r.map:Refresh()
            r.bar:SetEnabled(on)
        end
    end
    function t:FitWidth(w) self:SetWidth(math.min(w, 560)) end
    t:SetSize(t.minWidth, HEAD + #F.Order() * ROW + 6)
    t:Refresh()
    return t
end
