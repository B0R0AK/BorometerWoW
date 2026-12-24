local _, ns = ...
local L = ns.L

-- The overview beside Forever's talent window: the split over the three trees, the chosen talents as a
-- list and the free points. BoroUI's own frame, hung on the window's right edge; the window keeps its size.
-- Where the screen has no room beside the window, it lies over the window's right part instead.
-- It shows what the window shows, so points that are set but not applied yet count and carry a mark.
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local IsPlain = ns.IsPlain  -- false for a "secret value" (data the game hides from addons in combat)
local D = ns.TalentData

local OV = {}
ns.TalentOverview = OV

local WIDTH, SIDE, ROW, HEAD, GAP = 248, 14, 18, 24, 6
local INNER = WIDTH - 2 * SIDE
local SPLIT = { C.amber, C.dim, C.deep }  -- one quiet ink per tree in the split line

local frame, scroll, body, thumb, owner
local rows, heads, parts = {}, {}, {}
local total, offset = 0, 0

local function enter(self)
    local tip = GameTooltip
    if not (tip and self.spell and type(tip.SetSpellByID) == "function") then return end
    tip:SetOwner(self, "ANCHOR_RIGHT")
    tip:SetSpellByID(self.spell)
    tip:Show()
end
local function leave() if GameTooltip then GameTooltip:Hide() end end

local function row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, body)
    r:SetSize(INNER, ROW)
    r.rank = Theme:Text(r, nil, C.gold, "headline")
    r.rank:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.label = Theme:Text(r, nil, C.inkSoft, "label")
    r.label:SetPoint("LEFT", r, "LEFT", 8, 0)
    r.label:SetPoint("RIGHT", r.rank, "LEFT", -6, 0)
    r.label:SetJustifyH("LEFT")
    -- A short amber stroke: this talent is set, but not applied yet.
    r.mark = r:CreateTexture(nil, "ARTWORK")
    r.mark:SetTexture(Theme.bar)
    r.mark:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
    r.mark:SetSize(2, 10)
    r.mark:SetPoint("LEFT", r, "LEFT", 0, 0)
    r:EnableMouse(true)
    r:SetScript("OnEnter", enter)
    r:SetScript("OnLeave", leave)
    rows[i] = r
    return r
end

-- The head of a tree in the list: small capitals and a line to the right edge.
local function head(i, title, y)
    local h = heads[i]
    if not h then
        h = { text = Theme:Text(body, Theme.fs.micro, C.dimmer, "labelBold") }
        h.line = Theme:PixelLine(body:CreateTexture(nil, "ARTWORK"), true)
        h.line:SetTexture(Theme.bar)
        h.line:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4] or 1)
        h.line:SetPoint("LEFT", h.text, "RIGHT", 8, 0)
        h.line:SetPoint("RIGHT", h.text, "LEFT", INNER, 0)
        heads[i] = h
    end
    h.text:ClearAllPoints()
    h.text:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(y + 9))
    h.text:SetText(IsPlain(title) and type(title) == "string" and Theme.Upper(title) or title)
    h.text:Show()
    h.line:Show()
end

local function placeThumb()
    local view = scroll:GetHeight()
    view = IsPlain(view) and type(view) == "number" and view > 0 and view or 400
    local range = math.max(0, total - view)
    offset = math.max(0, math.min(range, offset))
    scroll:SetVerticalScroll(offset)
    thumb:SetShown(range > 0)
    if range <= 0 then return end
    local size = math.max(20, view * view / total)
    thumb:SetHeight(size)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 10, -(view - size) * offset / range)
end

local function plain(v) return IsPlain(v) and type(v) == "number" and v or nil end

-- Beside the window; over its right part when the screen ends there (the window can be dragged).
local function place(win, t)
    local right, scale = plain(win:GetRight()), plain(win:GetEffectiveScale())
    local screen, screenScale = plain(UIParent:GetWidth()), plain(UIParent:GetEffectiveScale())
    local inside = right and scale and screen and screenScale
        and (right + 6 + WIDTH) * scale > screen * screenScale or false
    local level = plain(t:GetFrameLevel()) or 100
    frame:ClearAllPoints()
    if inside then
        frame:SetPoint("TOPRIGHT", win, "TOPRIGHT", -6, -28)
        frame:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -6, 6)
    else
        frame:SetPoint("TOPLEFT", win, "TOPRIGHT", 6, 0)
        frame:SetPoint("BOTTOMLEFT", win, "BOTTOMRIGHT", 6, 0)
    end
    -- Over the window it must lie above the nodes (Blizzard puts them 900 levels over the tab).
    frame:SetFrameLevel(level + (inside and 1500 or 1))
    OV.inside = inside
end

local function build(win, t)
    if frame then frame:Hide() end
    wipe(rows)
    wipe(heads)
    frame = CreateFrame("Frame", nil, t)  -- a child of the talent tab: it goes when the tab goes
    frame:SetWidth(WIDTH)
    frame:EnableMouse(true)  -- clicks on the card do not reach the world behind it
    Theme:Plate(frame, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    parts.label = Theme:Text(frame, Theme.fs.micro, C.dimmer, "labelBold")
    parts.label:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE, -18)
    parts.label:SetText(Theme.Upper(L("Verteilung")))
    parts.split = Theme:Text(frame, Theme.fs.xl, C.gold, "section")
    parts.split:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -SIDE, -10)
    parts.track = frame:CreateTexture(nil, "ARTWORK")
    parts.track:SetTexture(Theme.bar)
    parts.track:SetVertexColor(C.text[1], C.text[2], C.text[3], 0.1)
    parts.track:SetSize(INNER, 4)
    parts.track:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE, -42)
    parts.segments = {}
    for i, ink in ipairs(SPLIT) do
        local s = frame:CreateTexture(nil, "ARTWORK", nil, 1)
        s:SetTexture(Theme.bar)
        s:SetVertexColor(ink[1], ink[2], ink[3], 1)
        s:SetHeight(4)
        if i == 1 then
            s:SetPoint("LEFT", parts.track, "LEFT", 0, 0)
        else
            s:SetPoint("LEFT", parts.segments[i - 1], "RIGHT", 0, 0)
        end
        parts.segments[i] = s
    end
    scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDE, -56)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -SIDE, 58)
    body = CreateFrame("Frame", nil, scroll)
    body:SetSize(INNER, 1)
    scroll:SetScrollChild(body)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta * ROW * 3
        placeThumb()
    end)
    thumb = frame:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(Theme.bar)
    thumb:SetWidth(3)
    thumb:SetVertexColor(C.thumb[1], C.thumb[2], C.thumb[3], 1)
    parts.empty = Theme:Text(frame, nil, C.dim, "hint")
    parts.empty:SetPoint("TOP", scroll, "TOP", 0, -16)
    parts.empty:SetText(L("Noch keine Talente gewählt"))
    -- What the amber stroke means; only shown while something waits.
    parts.legendMark = frame:CreateTexture(nil, "ARTWORK")
    parts.legendMark:SetTexture(Theme.bar)
    parts.legendMark:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
    parts.legendMark:SetSize(2, 10)
    parts.legendMark:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", SIDE, 38)
    parts.legend = Theme:Text(frame, nil, C.dim, "hint")
    parts.legend:SetPoint("LEFT", parts.legendMark, "RIGHT", 6, 0)
    parts.legend:SetText(L("noch nicht angewendet"))
    parts.freeLabel = Theme:Text(frame, Theme.fs.micro, C.dimmer, "labelBold")
    parts.freeLabel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", SIDE, 14)
    parts.freeLabel:SetText(Theme.Upper(L("Freie Punkte")))
    parts.free = Theme:Display(frame, "headline", C.gold)
    parts.free:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -SIDE, 11)
    owner = t
    OV.frame, OV.scroll, OV.parts = frame, scroll, parts
end

-- The split "31 / 20 / 0" and its line in three parts.
local function paintSplit(m)
    local text, all = "", m.spent + (m.free or 0)
    for i, tr in ipairs(m.trees) do
        text = text .. (i > 1 and " / " or "") .. tr.spent
    end
    parts.split:SetText(text)
    for i, s in ipairs(parts.segments) do
        local tr = m.trees[i]
        local wide = tr and all > 0 and INNER * tr.spent / all or 0
        s:SetShown(wide > 0)
        s:SetWidth(math.max(wide, 0.001))
    end
end

local function paintList(m)
    local y, n, h = 0, 0, 0
    for _, tr in ipairs(m.trees) do
        if tr.count > 0 then
            h = h + 1
            head(h, tr.name, y)
            y = y + HEAD
            for _, item in ipairs(tr.rows) do
                n = n + 1
                local r = row(n)
                r.spell = item.spell
                r.label:SetText(item.name)
                r.rank:SetText(item.rank .. "/" .. item.max)
                r.mark:SetShown(item.pending)
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
                r:Show()
                y = y + ROW
            end
            y = y + GAP
        end
    end
    for i = n + 1, #rows do rows[i]:Hide() end
    for i = h + 1, #heads do
        heads[i].text:Hide()
        heads[i].line:Hide()
    end
    total = y
    body:SetHeight(math.max(1, y))
    placeThumb()
    parts.empty:SetShown(n == 0)
    OV.count, OV.heads = n, h  -- tests
end

function OV.Rows() return rows, heads end  -- tests

-- `m`: the summary of the talent tab while the overview is open, nil while it is closed.
function OV.Paint(win, t, m)
    if not m then
        if frame and owner == t then frame:Hide() end
        return
    end
    if owner ~= t or not frame then build(win, t) end
    place(win, t)
    frame:Show()
    D.Rows(m)
    paintSplit(m)
    paintList(m)
    parts.legend:SetShown(m.pending)
    parts.legendMark:SetShown(m.pending)
    parts.free:SetText(m.free and tostring(m.free) or "")
    parts.freeLabel:SetShown(m.free ~= nil)
end
