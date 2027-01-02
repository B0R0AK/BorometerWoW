local _, ns = ...
local L = ns.L

-- Frame of the quest tracker: a card with a head band (title, count, fold button); builds the parts
-- and paints the surface.
local Card = {}
ns.QuestTrackerCard = Card
local Theme = ns.Theme
local C = Theme.color

Card.HEAD = 28   -- height of the head band
Card.PAD = 12    -- inner side padding: flush with the titles and counters (Rows.INSET + Rows.PAD)
local HEAD, PAD = Card.HEAD, Card.PAD

-- Builds the tracker; returns its parts. onToggle: a click on the fold button. parent: for the picture on the
-- settings page, a tracker of its own.
function Card.Build(o, onToggle, parent)
    local ui = {}
    local frame = CreateFrame("Frame", not parent and "BorometerQuestTracker" or nil, parent or UIParent)
    frame:SetSize(o.width, HEAD)
    frame:SetClampedToScreen(not parent)
    -- The card behind everything.
    local card = CreateFrame("Frame", nil, frame)
    card:SetAllPoints(frame)
    card:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    ui.cardPlate = Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hair,
        keepRing = true, lit = true })
    -- Head band: only a hairline under it, the card is one surface.
    local band = CreateFrame("Frame", nil, card)
    band:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    band:SetHeight(HEAD)
    ui.bandLine = Theme:Hairline(band, band, "bottom", C.hairStrong)
    ui.bandLine:ClearAllPoints()
    ui.bandLine:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT", PAD, 0)
    ui.bandLine:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", -PAD, 0)
    -- "Nur Kopf": the head band as a plate of its own; the quests stand free.
    local headOnly = CreateFrame("Frame", nil, frame)
    headOnly:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    headOnly:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    headOnly:SetHeight(HEAD)
    headOnly:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    ui.headPlate = Theme:Plate(headOnly, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hair,
        keepRing = true, lit = true })
    headOnly:Hide()
    ui.headOnly = headOnly
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT")
    content:SetSize(o.width, HEAD)
    local head = Theme:Display(frame, "headline", C.text)
    head:SetText(Theme.Upper(L("Quests")))
    -- Count beside the title (not gold).
    local count = Theme:Display(frame, "headline", C.dim)
    -- Fold button.
    local toggle = CreateFrame("Button", nil, frame)
    toggle:SetSize(20, 20)
    local tp = Theme:Plate(toggle, { radius = Theme.radius.control, grad = Theme.grad.lift3, ring = C.ctlEdgeHi })
    tp:SetShown(false)
    local glyph = Theme:Text(toggle, Theme.fs.lg, C.inkSoft, "label")
    glyph:SetPoint("CENTER", 0, 1)
    toggle:SetScript("OnClick", onToggle)
    toggle:SetScript("OnEnter", function()
        tp:SetShown(true)
        glyph:SetTextColor(C.text[1], C.text[2], C.text[3])
    end)
    toggle:SetScript("OnLeave", function()
        tp:SetShown(false)
        glyph:SetTextColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3])
    end)
    ui.frame, ui.card, ui.band, ui.content = frame, card, band, content
    ui.head, ui.count, ui.toggle, ui.glyph = head, count, toggle, glyph
    return ui
end

-- Places the parts of the head: title, count and the fold button at the far end. Look "Plakat" at the
-- right of the screen: the other way round, so the count stands flush with the quests.
local function placeHead(ui, o)
    local R, frame = ns.QuestTrackerRows, ui.frame
    for _, f in ipairs({ ui.head, ui.count, ui.toggle }) do f:ClearAllPoints() end
    if R.right then
        ui.count:SetPoint("RIGHT", frame, "TOPRIGHT", -(R.INSET + R.PAD), -HEAD / 2)
        ui.head:SetPoint("RIGHT", ui.count, "LEFT", -5, 0)
        ui.toggle:SetPoint("RIGHT", ui.head, "LEFT", -4, 0)
        return
    end
    ui.head:SetPoint("LEFT", frame, "TOPLEFT", R.INSET + R.TextX(o), -HEAD / 2)
    ui.count:SetPoint("LEFT", ui.head, "RIGHT", 7, 0)
    ui.toggle:SetPoint("RIGHT", frame, "TOPRIGHT", -6, -HEAD / 2)
end

-- Paints the surface by `background` (card | glass | head | none) and its opacity.
function Card.Paint(ui, o, collapsed)
    local R = ns.QuestTrackerRows
    local bg = R.Free(o) and "none" or o.background or "card"
    placeHead(ui, o)
    ui.bandLine:SetShown(not collapsed)
    local alpha = o.bgAlpha or 0.85
    local whole = bg == "card" or bg == "glass"
    local plate = ui.cardPlate
    ui.card:SetShown(whole)
    ui.band:SetShown(whole)
    ui.headOnly:SetShown(bg == "head")
    if bg == "glass" then
        plate:SetFill(C.pitch, alpha)
        if plate.lit then plate.lit:Hide() end
    elseif bg == "head" then
        ui.headPlate:SetFill(Theme.grad.lift1, alpha)
    else
        plate:SetFill(Theme.grad.lift1, alpha)
        if plate.lit then plate.lit:Show() end
    end
end

-- Fonts of the head band; free over the world with an outline.
function Card.Fonts(ui, o)
    local small = math.max(Theme.fs.micro, o.headSize - 2)
    Theme:SetRole(ui.head, "headline", C.text, o.headSize)
    Theme:SetRole(ui.count, "headline", C.dim, small)
    local R = ns.QuestTrackerRows
    local edge = R.Free(o) and "outlineshadow" or nil
    if R.Style(o) == "poster" then
        -- "Plakat": a small quiet caption, the quests are what counts.
        for _, fs in ipairs({ ui.head, ui.count }) do
            Theme:ApplyOutline(fs, Theme.bodyBold, small - 1, edge)
            fs:SetTextColor(C.inkSoft[1], C.inkSoft[2], C.inkSoft[3])
        end
    else
        Theme:ApplyOutline(ui.head, Theme.display, o.headSize, edge)
        Theme:ApplyOutline(ui.count, Theme.display, small, edge)
    end
    Theme:ApplyOutline(ui.glyph, Theme.body, Theme.fs.lg, edge)
end
