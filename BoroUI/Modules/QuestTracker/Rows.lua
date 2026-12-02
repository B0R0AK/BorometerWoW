local _, ns = ...
local L = ns.L

-- Rows of BoroUI's quest tracker (redesign 02.12.2026, wish "Quest Tracker redesign": the old
-- tracker was cramped, titles gold or orange, objectives small and grey). One quest is one pooled
-- Button that owns everything drawn for it (level plate, title, objective lines, their counters
-- and tracks), so its hover wash lies under its own text. Rank order (DESIGN.md, Borometer):
--   title    in bright ink (gold only for the quest the arrow follows: selection carries gold),
--   objective indented, quiet ink (inkSoft), finished ones dimmed with a check,
--   counter  "3/8" on the right in a fixed column (Anton, numbers), taken out of the text,
--   track    a thin trace under the objective on a lane that shows where 100 % lies
--            ("Regel von der Spur": a quantity bar never lies under text).
-- States: a 3 px edge on the left (Zustandskanten-Regel) in gold for the selected quest, in amber
-- for "ready to turn in" (an open action); the hover lifts the row with a wash. Fixed line heights
-- per density; quests are further apart than objectives. Section heads (ash capitals with a
-- hairline, like the group heads of the former menu) are ready for later groupings.
local R = {}
ns.QuestTrackerRows = R
local Theme = ns.Theme
local C = Theme.color

R.PAD = 10        -- inner side padding of the card
R.PILL = 26       -- width of the level plate
R.COUNT = 44      -- the counter column on the right
R.MARK = 12       -- the column of the check before an objective
R.ITEM = 22       -- quest item button (placed by the module)

-- Density (setting "Dichte"): extra height per title and objective line, the gap between quests
-- and the track. Line height = font size + extra, so rows keep a fixed rhythm.
R.DENSITY = {
    airy = { title = 8, line = 6, questGap = 10, top = 5, spur = 3, spurGap = 2, head = 12 },
    compact = { title = 4, line = 3, questGap = 4, top = 3, spur = 2, spurGap = 1, head = 8 },
}
function R.Density(o) return R.DENSITY[o.density] or R.DENSITY.airy end

R.rows, R.heads = {}, {}

local function questClick(self, button)
    local id = self.questID
    if not id then return end
    if button == "RightButton" then
        if C_QuestLog.RemoveQuestWatch then C_QuestLog.RemoveQuestWatch(id) end
    elseif IsShiftKeyDown() and C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
        C_SuperTrack.SetSuperTrackedQuestID(id)
    elseif type(QuestMapFrame_OpenToQuestDetails) == "function" then
        QuestMapFrame_OpenToQuestDetails(id)
    elseif type(ToggleQuestLog) == "function" then
        ToggleQuestLog()
    end
end

-- Rest look of a row: the selected quest keeps a soft wash, the others none.
local function rest(r)
    if r.selected then
        local c = C.tintSoft
        r.wash:SetVertexColor(c[1], c[2], c[3], c[4])
        r.wash:Show()
    else
        r.wash:Hide()
    end
end

local function enter(self)
    local c = C.tint
    self.wash:SetVertexColor(c[1], c[2], c[3], c[4])
    self.wash:Show()
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(self.title:GetText() or "", 1, 1, 1, 1, true)
    -- Shortened lines (setting "Lange Zeilen: kürzen") show in full here.
    if self.trimmed and self.questID and C_QuestLog.GetQuestObjectives then
        local ink = C.inkSoft
        for _, obj in ipairs(C_QuestLog.GetQuestObjectives(self.questID) or {}) do
            if type(obj.text) == "string" and obj.text ~= "" then
                GameTooltip:AddLine(obj.text, ink[1], ink[2], ink[3], true)
            end
        end
    end
    GameTooltip:AddLine(L("Klick: Quest öffnen · Umschalt+Klick: Pfeil folgt ihr · Rechtsklick: nicht mehr verfolgen"),
        0.8, 0.8, 0.8, true)
    GameTooltip:AddLine(L("Klick auf die Stufe: einklappen"), 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
end

local function leave(self)
    rest(self)
    GameTooltip:Hide()
end

function R.Row(i, parent)
    local r = R.rows[i]
    if not r then
        r = CreateFrame("Button", nil, parent)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", questClick)
        r.wash = r:CreateTexture(nil, "BACKGROUND")
        r.wash:SetTexture(Theme.bar)
        r.wash:SetAllPoints()
        r.wash:Hide()
        -- The state edge (3 px, left): selection or "ready to turn in".
        r.edge = r:CreateTexture(nil, "BORDER")
        r.edge:SetTexture(Theme.bar)
        r.edge:SetWidth(3)
        r.edge:SetPoint("TOPLEFT", 0, 0)
        r.edge:SetPoint("BOTTOMLEFT", 0, 0)
        r.edge:Hide()
        -- Level plate: a click folds the quest.
        r.pill = CreateFrame("Button", nil, r)
        r.pill:SetSize(R.PILL, 16)
        r.pill.plate = Theme:Plate(r.pill, { radius = Theme.radius.control, fill = C.wellDeep, ring = C.hairStrong })
        r.pill.text = Theme:Text(r.pill, Theme.fs.micro, C.dim, "labelBold")
        r.pill.text:SetPoint("CENTER", 0, 0)
        r.pill:SetScript("OnClick", function(self)
            local id = self:GetParent().questID
            if id and R.onFold then R.onFold(id) end
        end)
        r.title = Theme:Text(r, nil, C.text, "labelBold")
        r.title:SetJustifyH("LEFT")
        r.title:SetJustifyV("TOP")
        -- Folded: a quiet "+" where the objectives would start.
        r.fold = Theme:Text(r, nil, C.dimmer, "labelBold")
        r.fold:SetText("+")
        r.fold:SetJustifyH("RIGHT")
        r.objs = {}
        r:SetScript("OnEnter", enter)
        r:SetScript("OnLeave", leave)
        R.rows[i] = r
    end
    r:Show()
    return r
end

-- One objective line of a row: check mark, text, counter on the right, track under the text.
local hideObjective
local function objective(r, i)
    local l = r.objs[i]
    if not l then
        l = {}
        l.mark = Theme:Text(r, nil, C.dim, "label")
        l.mark:SetJustifyH("LEFT")
        l.text = Theme:Text(r, nil, C.inkSoft, "label")
        l.text:SetJustifyH("LEFT")
        l.text:SetJustifyV("TOP")
        l.count = Theme:Display(r, "headline", C.text)
        l.count:SetJustifyH("RIGHT")
        l.count:SetWidth(R.COUNT)
        l.lane = r:CreateTexture(nil, "BORDER")
        l.lane:SetTexture(Theme.bar)
        l.spur = r:CreateTexture(nil, "ARTWORK")
        l.spur:SetTexture(Theme.bar)
        r.objs[i] = l
    end
    hideObjective(l)  -- each part shows again only when the line has it
    return l
end

function hideObjective(l)
    l.mark:Hide(); l.text:Hide(); l.count:Hide(); l.lane:Hide(); l.spur:Hide()
end

-- "3/8 Boars slain" or "Boars slain: 3/8": the counter goes to its column, the rest stays.
local function splitCount(text)
    local a, b, rest = text:match("^(%d+)%s*/%s*(%d+)%s+(.+)$")
    if a then return rest, a .. "/" .. b end
    rest, a, b = text:match("^(.-)[:%s]+(%d+)%s*/%s*(%d+)$")
    if a and rest ~= "" then return rest, a .. "/" .. b end
    return text
end
R.SplitCount = splitCount

local function num(v) return type(v) == "number" and ns.IsPlain(v) and v or nil end

-- Height of a text after SetText: one line at the given size when the client says nothing.
local function textHeight(fs, size, wrap)
    if not wrap then return size end
    local h = fs:GetStringHeight()
    return math.max(size, type(h) == "number" and h or size)
end

local P = { n = 0, y = 0 }
local EMPTY = {}

-- One objective line at the paint state P (no closure per quest: layouts follow every quest event).
local function line(markText, markInk, text, textInk, bold, count, countInk, have, need)
    local r, d, w, pad, lSize, wrap, ox = P.r, P.d, P.w, R.PAD, P.lSize, P.wrap, P.ox
    P.n = P.n + 1
    local l = objective(r, P.n)
    local y = P.y
    local top = y - math.floor(d.line / 2)
    l.mark:SetFont(Theme.body, lSize, Theme:Flags(""))
    l.mark:SetTextColor(markInk[1], markInk[2], markInk[3])
    l.mark:SetText(markText)
    l.mark:ClearAllPoints()
    l.mark:SetPoint("TOPLEFT", r, "TOPLEFT", ox, top)
    l.mark:Show()
    local tx = ox + R.MARK
    local tw = w - tx - pad - (count and R.COUNT or 0)
    l.text:SetFont(bold and Theme.bodyBold or Theme.body, lSize, Theme:Flags(""))
    l.text:SetTextColor(textInk[1], textInk[2], textInk[3])
    l.text:SetWordWrap(wrap)
    l.text:SetMaxLines(wrap and 0 or 1)
    l.text:ClearAllPoints()
    l.text:SetPoint("TOPLEFT", r, "TOPLEFT", tx, top)
    l.text:SetWidth(tw)
    l.text:SetText(text)
    l.text:Show()
    if count then
        l.count:SetFont(Theme.display, lSize, Theme:Flags(""))
        l.count:SetTextColor(countInk[1], countInk[2], countInk[3])
        l.count:ClearAllPoints()
        l.count:SetPoint("TOPRIGHT", r, "TOPRIGHT", -pad, top)
        l.count:SetText(count)
        l.count:Show()
    end
    y = y - (textHeight(l.text, lSize, wrap) + d.line)
    -- The track: a thin trace under the text on a lane as wide as the text column.
    if have and need then
        local lane, spur = l.lane, l.spur
        lane:ClearAllPoints()
        lane:SetPoint("TOPLEFT", r, "TOPLEFT", tx, y + math.ceil(d.line / 2) - d.spurGap)
        lane:SetSize(tw, d.spur)
        -- The lane is a dark well, not DESIGN.md's soft tint: over the brown card a 4.5 % gold tint
        -- does not show where 100 % lies.
        local c = C.wellDeep
        lane:SetVertexColor(c[1], c[2], c[3], c[4])
        lane:Show()
        spur:ClearAllPoints()
        spur:SetPoint("TOPLEFT", lane, "TOPLEFT")
        spur:SetSize(math.max(1, tw * math.min(1, math.max(0, have / need))), d.spur)
        -- A fill without a colour of its own is amber (DESIGN.md); gold for the selection.
        local f = P.selected and C.gold or C.amber
        spur:SetVertexColor(f[1], f[2], f[3], 1)
        spur:Show()
        y = y - d.spur - d.spurGap
    end
    P.y = y
end

-- Paints quest `q` into row `r`. ctx: width (of the row), tracked (super-tracked quest id),
-- ready (turn-in), item (an item button stands beside the title), objectives (list from the API).
-- Returns the height of the row.
function R.Quest(r, q, o, ctx)
    local d = R.Density(o)
    local id, info = q.id, q.info
    local w = ctx.width
    local wrap = o.wrap ~= false
    local selected = ctx.tracked == id
    local folded = o.folded[id]
    r.questID, r.selected, r.trimmed = id, selected, not wrap
    for _, l in ipairs(r.objs) do hideObjective(l) end

    -- State edge: gold for the selection, amber for "ready to turn in".
    local edge = selected and C.gold or (ctx.ready and C.amber) or nil
    if edge then
        r.edge:SetVertexColor(edge[1], edge[2], edge[3], 1)
        r.edge:Show()
    else
        r.edge:Hide()
    end
    rest(r)

    -- Title line: level plate, title (bright ink; gold when selected), fold mark.
    local y = -d.top
    local level = num(info.level)
    local pad = R.PAD
    local x = pad
    local showPill = o.showLevel ~= false and level and level > 0
    local tSize = o.titleSize
    local tLine = tSize + d.title
    if showPill then
        r.pill:Show()
        r.pill:ClearAllPoints()
        r.pill:SetPoint("TOPLEFT", r, "TOPLEFT", x, y - math.floor((tLine - 16) / 2))
        r.pill.text:SetText(level)
        local c = o.difficultyColor and type(GetQuestDifficultyColor) == "function" and GetQuestDifficultyColor(level)
        if c then
            r.pill.text:SetTextColor(c.r, c.g, c.b)
        else
            r.pill.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
        end
        r.pill.plate:SetRing(selected and C.gold or C.hairStrong)
        x = x + R.PILL + 6
    else
        r.pill:Hide()
    end
    local right = pad + (ctx.item and (R.ITEM + 6) or 0) + (folded and 14 or 0)
    local t = r.title
    t:SetFont(Theme.bodyBold, tSize, Theme:Flags(""))
    local ink = selected and C.gold or (folded and C.inkSoft) or C.text
    t:SetTextColor(ink[1], ink[2], ink[3])
    t:SetWordWrap(wrap)
    t:SetMaxLines(wrap and 0 or 1)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", r, "TOPLEFT", x, y - math.floor(d.title / 2))
    t:SetWidth(w - x - right)
    t:SetText(info.title or "")
    if folded then
        r.fold:SetFont(Theme.bodyBold, tSize, Theme:Flags(""))
        r.fold:ClearAllPoints()
        r.fold:SetPoint("TOPRIGHT", r, "TOPRIGHT", -(pad + (ctx.item and (R.ITEM + 6) or 0)), y - math.floor(d.title / 2))
        r.fold:Show()
    else
        r.fold:Hide()
    end
    r.titleTop = y
    r.titleLine = tLine
    y = y - (textHeight(t, tSize, wrap) + d.title)

    -- Objectives, indented under the title (not when folded).
    if not folded then
        P.r, P.d, P.w, P.lSize, P.wrap, P.selected = r, d, w, o.lineSize, wrap, selected
        P.ox, P.n, P.y = showPill and x or (x + 12), 0, y
        if ctx.ready then
            line("✓", C.lite, L("Bereit – beim Questgeber abgeben"), C.lite, true)
        else
            for _, obj in ipairs(ctx.objectives or EMPTY) do
                local text = obj.text
                if type(text) == "string" and text ~= "" and not (o.hideFinished and obj.finished) then
                    local label, count = splitCount(text)
                    local have, need = num(obj.numFulfilled), num(obj.numRequired)
                    if obj.finished then
                        line("✓", C.dimmer, label, C.dimmer, false, count, C.dimmer)
                    else
                        local bar = o.progressBars ~= false and have and need and need > 1
                        line("•", C.dimmer, label, C.inkSoft, false, count, selected and C.gold or C.text,
                            bar and have or nil, bar and need or nil)
                    end
                end
            end
        end
        y = P.y
        P.r = nil
    end
    return -y + d.top
end

-- Section head: ash capitals with a hairline to the right edge (unused until a grouping comes).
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

function R.HideAll()
    for _, r in ipairs(R.rows) do r:Hide() end
    for _, h in ipairs(R.heads) do h:Hide() end
end
