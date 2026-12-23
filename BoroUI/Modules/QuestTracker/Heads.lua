local _, ns = ...

-- Tracker lines that are no quest: section heads, notes and pop-up hints. Pooled like the rows.
local L = ns.L
local R = ns.QuestTrackerRows
local Theme = ns.Theme
local C = Theme.color

R.notes = {}

local function headClick(self)
    if self.key and R.onSection then R.onSection(self.key) end
end
local function headEnter(self)
    if not self.key then return end
    local c = C.inkSoft
    self.text:SetTextColor(c[1], c[2], c[3])
end
local function headLeave(self)
    local c = self.ink or C.dimmer
    self.text:SetTextColor(c[1], c[2], c[3])
end

-- sec: { key, head, note, quests }; a section with a key folds on a click.
function R.Head(i, parent, sec, o, width, folded)
    local h = R.heads[i]
    if not h then
        h = CreateFrame("Button", nil, parent)
        h.text = Theme:Text(h, Theme.fs.micro, C.dimmer, "labelBold")
        h.text:SetPoint("LEFT", h, "LEFT", R.PAD, 0)
        h.note = Theme:Text(h, Theme.fs.micro, C.dimmer, "labelBold")
        h.note:SetPoint("RIGHT", h, "RIGHT", -R.PAD, 0)
        h.line = h:CreateTexture(nil, "BORDER")
        h.line:SetTexture(Theme.bar)
        local c = C.hair
        h.line:SetVertexColor(c[1], c[2], c[3], c[4])
        Theme:PixelLine(h.line, true)
        h:SetScript("OnClick", headClick)
        h:SetScript("OnEnter", headEnter)
        h:SetScript("OnLeave", headLeave)
        R.heads[i] = h
    end
    local d = R.Density(o)
    h.key = sec.key
    -- Without a plate (look "Faden") the head is brighter and outlined.
    local thread = R.Style(o) == "thread"
    local edge = thread and o.titleEdge == "all" and "outlineshadow" or o.titleEdge
    local ink = thread and C.text or C.dimmer
    R.Font(h.text, Theme.bodyBold, Theme.fs.micro, o.titleFont, edge)
    R.Font(h.note, Theme.bodyBold, Theme.fs.micro, o.titleFont, edge)
    h.ink = ink
    h.text:SetTextColor(ink[1], ink[2], ink[3])
    h.note:SetTextColor(ink[1], ink[2], ink[3])
    h:SetSize(width, Theme.fs.micro + d.head)
    h.text:SetText(tostring(sec.head):upper())
    local note = sec.note
    if folded then note = (note and (note .. "  ") or "") .. ("+%d"):format(#sec.quests) end
    h.note:SetText(note or "")
    h.note:SetShown(note ~= nil)
    -- Hairline from the text to the note or the right edge.
    h.line:ClearAllPoints()
    h.line:SetPoint("LEFT", h.text, "RIGHT", 8, 0)
    if note then
        h.line:SetPoint("RIGHT", h.note, "LEFT", -8, 0)
    else
        h.line:SetPoint("RIGHT", h, "RIGHT", -R.PAD, 0)
    end
    h:Show()
    return h, Theme.fs.micro + d.head
end

-- A quiet line.
function R.Note(i, parent, text, o, width)
    local n = R.notes[i]
    if not n then
        n = CreateFrame("Frame", nil, parent)
        n.text = Theme:Text(n, nil, C.dimmer, "label")
        n.text:SetPoint("LEFT", n, "LEFT", R.PAD, 0)
        R.notes[i] = n
    end
    local d = R.Density(o)
    local h = o.lineSize + d.line
    R.Font(n.text, Theme.body, o.lineSize, o.lineFont, o.lineEdge)
    n.text:SetText(text)
    n:SetSize(width, h)
    n:Show()
    return n, h
end

-- Pop-up hint above the quests; the click is in Clicks.lua.
R.popups = {}
local function popupEnter(self) self.plate:SetFill(Theme.grad.lift3) end
local function popupLeave(self) self.plate:SetFill(Theme.grad.lift2) end

function R.Popup(i, parent, p, o, width)
    local b = R.popups[i]
    if not b then
        b = CreateFrame("Button", nil, parent)
        b.plate = Theme:Plate(b, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.hairStrong,
            keepRing = true })
        b.edge = b:CreateTexture(nil, "ARTWORK")
        b.edge:SetTexture(Theme.bar)
        b.edge:SetWidth(3)
        b.edge:SetPoint("TOPLEFT", 1, -3)
        b.edge:SetPoint("BOTTOMLEFT", 1, 3)
        local c = C.amber
        b.edge:SetVertexColor(c[1], c[2], c[3], 1)
        b.top = Theme:Text(b, Theme.fs.micro, C.lite, "labelBold")
        b.top:SetPoint("TOPLEFT", 10, -5)
        b.title = Theme:Text(b, nil, C.text, "labelBold")
        b.title:SetJustifyH("LEFT")
        b.title:SetPoint("TOPLEFT", b.top, "BOTTOMLEFT", 0, -2)
        b.title:SetPoint("RIGHT", b, "RIGHT", -8, 0)
        b:SetScript("OnClick", R.onPopupClick)
        b:SetScript("OnEnter", popupEnter)
        b:SetScript("OnLeave", popupLeave)
        R.popups[i] = b
    end
    local h = Theme.fs.micro + o.titleSize + 14
    b.questID, b.offer = p.id, p.offer
    b.top:SetText(p.offer and L("Quest entdeckt – klicken zum Ansehen") or L("Quest fertig – klicken zum Abgeben"))
    R.Font(b.title, Theme.bodyBold, o.titleSize, o.titleFont, o.titleEdge)
    b.title:SetText(p.title)
    b:SetSize(width - 2 * R.PAD, h)
    b:Show()
    return b, h
end

function R.HideAll()
    for _, r in ipairs(R.rows) do r:Hide() end
    for _, h in ipairs(R.heads) do h:Hide() end
    for _, n in ipairs(R.notes) do n:Hide() end
    for _, b in ipairs(R.popups) do b:Hide() end
end
