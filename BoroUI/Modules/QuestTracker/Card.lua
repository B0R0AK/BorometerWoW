local _, ns = ...
local L = ns.L

-- Frame of the quest tracker: a card with a head band (title, count, fold button); builds the parts
-- and paints the surface.
local Card = {}
ns.QuestTrackerCard = Card
local Theme = ns.Theme
local C = Theme.color

Card.HEAD = 28   -- height of the head band
Card.PAD = 10    -- inner side padding
local HEAD, PAD = Card.HEAD, Card.PAD

-- Builds the tracker; returns its parts. onToggle: a click on the fold button.
function Card.Build(o, onToggle)
    local ui = {}
    local frame = CreateFrame("Frame", "BorometerQuestTracker", UIParent)
    frame:SetSize(o.width, HEAD)
    frame:SetClampedToScreen(true)
    -- The card behind everything.
    local card = CreateFrame("Frame", nil, frame)
    card:SetAllPoints(frame)
    card:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    ui.cardPlate = Theme:Plate(card, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hair,
        keepRing = true, lit = true })
    -- Head band, clipped to its height, with a hairline under it.
    local band = CreateFrame("Frame", nil, card)
    band:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    band:SetHeight(HEAD)
    band:SetClipsChildren(true)
    local inner = CreateFrame("Frame", nil, band)
    inner:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    inner:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    Theme:Plate(inner, { radius = Theme.radius.popover, fill = C.pitch, alpha = 0.45, ring = false, keepRing = true })
    local bandLine = Theme:Hairline(band, band, "bottom", C.hair)
    bandLine:ClearAllPoints()
    bandLine:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT", 1, 0)
    bandLine:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", -1, 0)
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
    head:SetPoint("LEFT", frame, "TOPLEFT", PAD, -HEAD / 2)
    head:SetText(L("Quests"))
    -- Count beside the title (not gold).
    local count = Theme:Display(frame, "headline", C.dim)
    count:SetPoint("LEFT", head, "RIGHT", 7, 0)
    -- Fold button.
    local toggle = CreateFrame("Button", nil, frame)
    toggle:SetSize(20, 20)
    toggle:SetPoint("RIGHT", frame, "TOPRIGHT", -6, -HEAD / 2)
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

-- Paints the surface by `background` (card | glass | head | none) and its opacity.
function Card.Paint(ui, o)
    -- The look "Faden" stands free over the world.
    local bg = ns.QuestTrackerRows.Style(o) == "thread" and "none" or o.background or "card"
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

-- Fonts of the head band.
function Card.Fonts(ui, o)
    Theme:SetRole(ui.head, "headline", C.text, o.headSize)
    Theme:SetRole(ui.count, "headline", C.dim, math.max(Theme.fs.micro, o.headSize - 2))
end
