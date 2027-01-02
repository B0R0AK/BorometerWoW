local ns = BoroUI_NS
local L = ns.L

-- What the pictures in the head of a settings page share: the frame that fits a picture in, and the
-- link between a part of it and its rows. Mouse on a row: its part lights up. Mouse on a part: its
-- card and rows light up, a click scrolls there. The pictures show invented values only. Above the
-- picture: its scenes (rest, combat ...) and "Vorher zeigen", the settings as they were on opening.
local P = {}
ns.HeadPreview = P
local Theme = ns.Theme
local C = Theme.color
P.H = 162
P.TOP, P.BOTTOM, P.SIDE = 34, 20, 16  -- free strips around the picture
P.PALE = 0.35
local TOP, BOTTOM, SIDE = P.TOP, P.BOTTOM, P.SIDE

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

-- Scrolls to the section of a part and there to its first row that shows. Is none of its rows in sight
-- (only under "Alles", or another pick), they are brought up like a hit of the search.
local function go(page, link)
    local sec = sectionOf(page, link.section)
    if not sec then return end
    local function first(shown)
        for _, cell in ipairs(sec.cells) do
            if names(link, cell) and (not shown or cell.wants) and not cell.strip then return cell end
        end
    end
    local row = first(true)
    if not row then
        local hidden = first()
        if hidden then page.RevealObj(hidden)
        -- The section belongs to another pick ("Für alle"): that one first.
        elseif not sec.exists and sec.cells[1] then page.RevealObj(sec.cells[1]) end
        row = first(true)
    end
    page.ShowSection(sec)
    local top, at = ns.Settings.Body():GetTop(), row and row:GetTop()
    if top and at then ns.Settings.ScrollTo(top - at - 40, row) end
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
        if title then Theme:TipLine(GameTooltip, L(section), true) end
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

-- Before and after -----------------------------------------------------------------------------
-- base: a copy of the settings, made when the settings window opened; nil while it is closed.
local UI, U = ns.UI, ns.MenuUndo
local base, window
local frames = {}
local function keep() base = U.Snapshot() end
hooksecurefunc(ns.Settings, "Open", function()
    if window then return end
    window = _G.BorometerSettings
    window:HookScript("OnShow", keep)
    window:HookScript("OnHide", function()
        UI.EndPreview()
        base = nil
    end)
    keep()
end)

-- The button works outside combat and only if something has changed since.
local function paintBefore(v)
    if UI.previewing then return end  -- held right now: it must get the release of the mouse
    v.before:SetEnabled(base ~= nil and not InCombatLockdown() and #UI.OldChanges(base) > 0)
end
ns.Events:Register("PLAYER_REGEN_DISABLED", P, function()
    for _, v in ipairs(frames) do v.before:SetEnabled(false) end
end)
ns.Events:Register("PLAYER_REGEN_ENABLED", P, function()
    for _, v in ipairs(frames) do paintBefore(v) end
end)

-- v:Paint() draws the picture again.
local function beforeButton(v)
    local b = UI.Button(v, "Vorher zeigen", 110)
    b:SetPoint("TOPRIGHT", -8, -6)
    b:SetScript("OnMouseDown", function(_, mouse)
        if mouse == "LeftButton" and base then UI.ShowOld(base, function() v:Paint() end) end
    end)
    b:SetScript("OnMouseUp", function() UI.EndPreview() end)
    b:HookScript("OnHide", function() UI.EndPreview() end)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Vorher zeigen"))
        Theme:TipLine(GameTooltip, L("Gedrückt halten: Vorschau und Spiel zeigen den Stand vom Öffnen der Einstellungen. Loslassen: wieder der jetzige."), true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- The button for a picture of another kind (the stage of the unit frames, DesignerPage.lua).
function P.Before(v)
    v.before = beforeButton(v)
    frames[#frames + 1] = v
    return v.before
end
P.PaintBefore = paintBefore

-- Scenes ---------------------------------------------------------------------------------------
-- One small button per scene. v.scene is the picked one, kept until the next login or /reload.
local function sceneButtons(v, scenes)
    v.scene, v.chips = scenes[1] and scenes[1][1], {}
    for i, sc in ipairs(scenes) do
        local b = UI.Segment(v, sc[2])
        b.scene = sc[1]
        b:SetScript("OnClick", function()
            v.scene = sc[1]
            v.DrawNow()
        end)
        v.chips[i] = b
    end
end
-- The scene to draw: the picked one, or the first if this window cannot show it.
function P.Scene(v)
    if v.offers and not v.offers(v.scene) then return v.chips[1].scene end
    return v.scene
end
local function paintScenes(v)
    local x, now = 8, P.Scene(v)
    for _, b in ipairs(v.chips) do
        local on = not v.offers or v.offers(b.scene)
        b:SetShown(on)
        b:SetActive(b.scene == now)
        if on then
            b:SetPoint("TOPLEFT", x, -5)
            x = x + b.natural + 2
        end
    end
end

-- The frame ----------------------------------------------------------------------------------
-- What all pictures share. paint(v) draws and returns how far it was scaled down (1: not at all), a
-- sentence why the thing is off, or a sentence about the scene.
-- scenes: { { key, "Name" }, ... }, the first one shows at the start; v.offers(key), if set, says
-- whether the picked window can show a scene.
function P.Frame(head, page, high, scenes, paint)
    local v = CreateFrame("Frame", nil, head)
    v.parts = {}
    Theme:Plate(v, { radius = Theme.radius.popover, fill = C.wellDeep, ring = C.hair })
    v.caption = Theme:Text(v, nil, C.dimmer, "hint")
    v.caption:SetPoint("BOTTOMLEFT", 12, 6)
    v.small = Theme:Text(v, nil, C.dimmer, "hint")
    v.small:SetPoint("BOTTOMRIGHT", -12, 6)
    v.before = beforeButton(v)
    frames[#frames + 1] = v
    sceneButtons(v, scenes or {})

    local drawn  -- the pick and the width drawn last
    local function pick() return (page.area or "") .. v.wide end
    local function drawNow()
        if not (v.wide and v:IsVisible()) then return end
        drawn = pick()
        paintScenes(v)
        local fit, reason, note = paint(v)
        v.fit = fit
        v.small:SetText(fit < 0.995 and L("Verkleinert: %d\194\160%%"):format(math.floor(fit * 100 + 0.5)) or "")
        v.caption:SetText(L(reason or note or "Ein Klick auf einen Teil führt zu seinen Einstellungen"))
        Theme:SetRole(v.caption, "hint", (reason or note) and C.text or C.dimmer)
        paintBefore(v)
    end
    function v.DrawNow() ns.Debug.Guard("HeadPreview", drawNow) end
    -- However many values change at once: one drawing, in the next frame.
    v.Queue = ns.DesignKit.Batch(v.DrawNow).Queue
    -- Another pick or width shows at once, changed values with the next frame.
    function v:Paint()
        if not self.wide then return end
        if drawn == pick() then v.Queue() else v.DrawNow() end
    end
    function v:Fit(w)
        self.wide = w
        self:SetSize(w, high)
        self:Paint()
        return high
    end
    v:SetScript("OnShow", v.Paint)
    return v
end

-- draw(v, scene) paints on v.stage and returns width and height, the scale in the game (nil: 1), a sentence
-- why the thing is off, and one about the scene. It runs when the page opens and once after changed settings.
-- high: the height of the frame, nil: P.H.
function P.New(head, page, draw, high, scenes)
    high = high or P.H
    local v = P.Frame(head, page, high, scenes, function(v)
        local w, h, scale, reason, note = draw(v, P.Scene(v))
        w, h = math.max(1, w), math.max(1, h)
        -- As large as in the game, whatever the scale of the settings window, but never cut.
        local full = (scale or 1) * (UIParent:GetEffectiveScale() or 1) / (v:GetEffectiveScale() or 1)
        local fit = math.min(1, (v.wide - SIDE * 2) / (w * full), (high - TOP - BOTTOM) / (h * full))
        v.stage:SetSize(w, h)
        v.stage:SetScale(full * fit)
        v.stage:ClearAllPoints()
        v.stage:SetPoint("CENTER", v, "CENTER", 0, (BOTTOM - TOP) / 2 / (full * fit))
        v.stage:SetAlpha(reason and P.PALE or 1)
        return fit, reason, note
    end)
    v.stage = CreateFrame("Frame", nil, v)
    v.stage:SetPoint("CENTER", 0, (BOTTOM - TOP) / 2)
    v.stage:SetSize(1, 1)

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
