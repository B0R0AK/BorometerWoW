local _, ns = ...

-- Lines of BoroUI's quest tracker that are no quest: section heads (ash capitals with a hairline,
-- like the group heads of the former menu) and quiet notes ("+3 weitere" when the highest height
-- is reached). Pooled like the quest rows (Rows.lua), hidden together by R.HideAll.
local R = ns.QuestTrackerRows
local Theme = ns.Theme
local C = Theme.color

R.notes = {}

function R.Head(i, parent, text, o, width)
    local h = R.heads[i]
    if not h then
        h = CreateFrame("Frame", nil, parent)
        h.text = Theme:Text(h, Theme.fs.micro, C.dimmer, "labelBold")
        h.text:SetPoint("LEFT", h, "LEFT", R.PAD, 0)
        h.line = h:CreateTexture(nil, "BORDER")
        h.line:SetTexture(Theme.bar)
        local c = C.hair
        h.line:SetVertexColor(c[1], c[2], c[3], c[4])
        Theme:PixelLine(h.line, true)
        h.line:SetPoint("LEFT", h.text, "RIGHT", 8, 0)
        h.line:SetPoint("RIGHT", h, "RIGHT", -R.PAD, 0)
        R.heads[i] = h
    end
    local d = R.Density(o)
    h:SetSize(width, Theme.fs.micro + d.head)
    h.text:SetText(tostring(text):upper())
    h:Show()
    return h, Theme.fs.micro + d.head
end

-- A quiet line in the objectives' ink and size (what the tracker leaves out).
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
    n.text:SetFont(Theme.body, o.lineSize, Theme:Flags(""))
    n.text:SetText(text)
    n:SetSize(width, h)
    n:Show()
    return n, h
end

function R.HideAll()
    for _, r in ipairs(R.rows) do r:Hide() end
    for _, h in ipairs(R.heads) do h:Hide() end
    for _, n in ipairs(R.notes) do n:Hide() end
end
