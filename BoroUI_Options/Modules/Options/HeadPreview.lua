local ns = BoroUI_NS
local L = ns.L

-- What the pictures in the head of a settings page share: the frame that fits a picture in, and the
-- link between a part of it and its rows. Mouse on a row: its part lights up. Mouse on a part: its
-- card and rows light up, a click scrolls there. The pictures show invented values only.
local P = {}
ns.HeadPreview = P
local Theme = ns.Theme
local C = Theme.color
P.H = 144
local TOP, BOTTOM, SIDE = 26, 10, 16  -- free strips around the picture
local PALE = 0.35

-- Part and rows ----------------------------------------------------------------------------
local function paintPart(b)
    b.plate:SetRing(C.ctlEdgeHi, (b.over or b.lit) and 1 or 0)
    b.plate:SetFill(C.pitch, b.over and 0.2 or 0)
end

-- The card of a section in a light frame.
local function lightCard(page, sec, on)
    local g = page.cardLight
    if not g then
        if not on then return end
        g = CreateFrame("Frame", nil, page)
        Theme:Plate(g, { radius = Theme.radius.popover, fill = C.hair, ring = C.ctlEdgeHi, keepRing = true })
        page.cardLight = g
    end
    if on then
        g:SetFrameLevel(sec.card:GetFrameLevel() + 1)
        g:ClearAllPoints()
        g:SetAllPoints(sec.card)
    end
    g:SetShown(on)
end

local function sectionOf(page, key)
    for _, sec in ipairs(page.sections) do if sec.key == key then return sec end end
end

-- Whether a part names this row or the subhead above it.
local function names(link, row)
    if link.section ~= row.sec.key then return false end
    if row.name and link.rows[row.name] then return true end
    local sub
    for _, cell in ipairs(row.sec.cells) do
        if cell.isSub then sub = cell.name end
        if cell == row then break end
    end
    return sub ~= nil and link.rows[sub] == true
end

-- Lights the card and the rows of a part, or takes the light away.
local function lightRows(page, link, on)
    local sec = sectionOf(page, link.section)
    if not sec then return end
    lightCard(page, sec, on and sec.visible and true or false)
    for _, cell in ipairs(sec.cells) do
        if names(link, cell) then ns.FlatRow.Light(cell, on and cell.wants and true or false) end
    end
end

-- Scrolls to the section of a part and there to its first row that shows.
local function go(page, link)
    local sec = sectionOf(page, link.section)
    if not sec then return end
    -- The section belongs to another pick ("Für alle"): that one first.
    if not sec.exists and sec.cells[1] then page.RevealObj(sec.cells[1]) end
    page.ShowSection(sec)
    for _, cell in ipairs(sec.cells) do
        if cell.wants and names(link, cell) then
            local top, at = ns.Settings.Body():GetTop(), cell:GetTop()
            if top and at then ns.Settings.ScrollTo(top - at - 40, cell) end
            return
        end
    end
end

-- Links the button b (with a clear plate) of the preview v to a section and to the rows or subheads named.
function P.Link(v, page, b, section, title, rows)
    v.links = v.links or {}
    v.links[#v.links + 1] = b
    b.link = { section = section, rows = {} }
    for _, name in ipairs(rows or {}) do b.link.rows[L(name)] = true end
    b:SetScript("OnClick", function() go(page, b.link) end)
    b:SetScript("OnEnter", function(self)
        self.over = true
        paintPart(self)
        lightRows(page, self.link, true)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L(title or section))
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.over = false
        paintPart(self)
        lightRows(page, self.link, false)
        GameTooltip:Hide()
    end)
    paintPart(b)
end

-- A row lights the parts that name it; if none does, all parts of its section.
ns.FlatRow.OnHover(function(row, on)
    local head = row:GetParent().head
    local links = head and head.preview and head.preview.links
    if not (links and row.sec) then return end
    local named = false
    for _, b in ipairs(links) do named = named or names(b.link, row) end
    for _, b in ipairs(links) do
        b.lit = on and b.link.section == row.sec.key and (not named or names(b.link, row))
        paintPart(b)
    end
end)

-- The frame ----------------------------------------------------------------------------------
-- draw(v) paints on v.stage and returns width and height, the scale in the game (nil: 1) and, if the
-- thing is off, a sentence why. It runs when the page opens and once after changed settings.
-- high: the height of the frame, nil: P.H.
function P.New(head, page, draw, high)
    high = high or P.H
    local v = CreateFrame("Frame", nil, head)
    v.parts = {}
    Theme:Plate(v, { radius = Theme.radius.popover, fill = C.wellDeep, ring = C.hair })
    v.caption = Theme:Text(v, nil, C.dimmer, "hint")
    v.caption:SetPoint("TOPLEFT", 12, -8)
    v.small = Theme:Text(v, nil, C.dimmer, "hint")
    v.small:SetPoint("TOPRIGHT", -12, -8)
    v.stage = CreateFrame("Frame", nil, v)
    v.stage:SetPoint("CENTER", 0, (BOTTOM - TOP) / 2)
    v.stage:SetSize(1, 1)

    local drawn  -- the pick and the width drawn last
    local function pick() return (page.area or "") .. v.wide end
    local function drawNow()
        if not (v.wide and v:IsVisible()) then return end
        drawn = pick()
        local w, h, scale, reason = draw(v)
        w, h = math.max(1, w), math.max(1, h)
        -- As large as in the game, whatever the scale of the settings window, but never cut.
        local full = (scale or 1) * (UIParent:GetEffectiveScale() or 1) / (v:GetEffectiveScale() or 1)
        local fit = math.min(1, (v.wide - SIDE * 2) / (w * full), (high - TOP - BOTTOM) / (h * full))
        v.fit = fit
        v.stage:SetSize(w, h)
        v.stage:SetScale(full * fit)
        v.stage:ClearAllPoints()
        v.stage:SetPoint("CENTER", v, "CENTER", 0, (BOTTOM - TOP) / 2 / (full * fit))
        v.stage:SetAlpha(reason and PALE or 1)
        v.small:SetText(fit < 0.995 and L("Verkleinert: %d\194\160%%"):format(math.floor(fit * 100 + 0.5)) or "")
        v.caption:SetText(L(reason or "Ein Klick auf einen Teil führt zu seinen Einstellungen"))
        Theme:SetRole(v.caption, "hint", reason and C.text or C.dimmer)
    end
    local function now() ns.Debug.Guard("HeadPreview", drawNow) end
    local queue = ns.DesignKit.Batch(now).Queue
    -- Another pick or width shows at once, changed values with the next frame, all in one drawing.
    function v:Paint()
        if not self.wide then return end
        if drawn == pick() then queue() else now() end
    end
    function v:Fit(w)
        self.wide = w
        self:SetSize(w, high)
        self:Paint()
        return high
    end
    v:SetScript("OnShow", v.Paint)

    -- A part that can be clicked; P.Over puts it over what is drawn. Later ones lie on top.
    local count = 0
    function v.Part(key, section, title, rows)
        count = count + 1
        local b = CreateFrame("Button", nil, v.stage)
        b:SetFrameLevel(v.stage:GetFrameLevel() + 60 + count)
        b.plate = Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, alpha = 0, ring = C.ctlEdge,
            keepRing = true, inset = -2 })
        P.Link(v, page, b, section, title, rows)
        v.parts[key] = b
        return b
    end
    return v
end

-- Puts a part over a region, up to a second one; nil: the part does not show.
function P.Over(b, from, to)
    b:SetShown(from ~= nil)
    if not from then return end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", from, "TOPLEFT")
    b:SetPoint("BOTTOMRIGHT", to or from, "BOTTOMRIGHT")
end
