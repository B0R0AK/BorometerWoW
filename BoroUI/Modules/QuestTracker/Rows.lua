local _, ns = ...
local L = ns.L

-- Rows of the quest tracker: one pooled Button per quest with level plate, title, objective lines,
-- counters and tracks; a state edge for selection and "ready to turn in".
local R = {}
ns.QuestTrackerRows = R
local Theme = ns.Theme
local C = Theme.color

R.PAD = 10        -- inner side padding of the card
R.PILL = 26       -- width of the level plate
R.COUNT = 44      -- the note column right of the title; a counter column is as wide as its text
R.COUNT_GAP = 8   -- air between an objective's text and its counter
R.MARK = 12       -- the column of the check before an objective
R.ITEM = 26       -- quest item button under the level plate (placed by the module)
R.ITEM_GAP = 2    -- between the title line and the button
R.TAG_ICON = { dungeon = "Interface\\AddOns\\BoroUI\\Media\\map-dungeon.tga",
    raid = "Interface\\AddOns\\BoroUI\\Media\\map-raid.tga" }
R.TINT = 0.78     -- share of the difficulty colour in a title, the rest is the text ink
R.DISC = "Interface\\AddOns\\BoroUI\\Media\\disc.tga"
R.DOT_X = 6      -- look "Faden": the thread's place from the row's left edge

-- Density: extra height per line, gap between quests, track height.
R.DENSITY = {
    airy = { title = 8, line = 6, questGap = 10, top = 5, spur = 3, spurGap = 2, head = 12 },
    compact = { title = 4, line = 3, questGap = 4, top = 3, spur = 2, spurGap = 1, head = 8 },
}
function R.Density(o) return R.DENSITY[o.density] or R.DENSITY.airy end

-- Sets font and outline of a text, only when they changed (SetFont re-flows the text).
local fontOf = setmetatable({}, { __mode = "k" })
function R.Font(fs, base, size, fontKey, edgeKey)
    local file = fontKey and fontKey ~= "all" and ns.Look:FontPath(fontKey) or base
    local edge = edgeKey ~= "all" and edgeKey or nil
    local m = fontOf[fs]
    if m and m[1] == file and m[2] == size and m[3] == edge and m[4] == Theme.outline
        and m[5] == Theme.outlineShadow then
        return
    end
    if not m then
        m = {}
        fontOf[fs] = m
    end
    m[1], m[2], m[3], m[4], m[5] = file, size, edge, Theme.outline, Theme.outlineShadow
    Theme:ApplyOutline(fs, file, size, edge, "")
end

R.rows, R.heads = {}, {}
R.NONE = {}  -- the quests of a folded section

-- Rest look of a row.
local function rest(r)
    if r.selected then
        local c = C.tintSoft
        r.wash:SetVertexColor(c[1], c[2], c[3], c[4])
        r.wash:Show()
    else
        r.wash:Hide()
    end
end

R.Rest = rest

function R.Row(i, parent)
    local r = R.rows[i]
    if not r then
        r = CreateFrame("Button", nil, parent)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", R.onClick)  -- clicks and tooltip: Clicks.lua
        r.wash = r:CreateTexture(nil, "BACKGROUND")
        r.wash:SetTexture(Theme.bar)
        r.wash:SetAllPoints()
        r.wash:Hide()
        -- Hairline to the quest above.
        r.rule = r:CreateTexture(nil, "BORDER")
        r.rule:SetTexture(Theme.bar)
        r.rule:SetHeight(1)
        r.rule:SetPoint("TOPLEFT", R.PAD, 0)
        r.rule:SetPoint("TOPRIGHT", -R.PAD, 0)
        r.rule:Hide()
        -- Symbol of dungeon and raid quests.
        r.tag = r:CreateTexture(nil, "ARTWORK")
        r.tag:Hide()
        -- State edge.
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
        -- Folded mark.
        r.fold = Theme:Text(r, nil, C.dimmer, "labelBold")
        r.fold:SetText("+")
        r.fold:SetJustifyH("RIGHT")
        -- Note right of the title.
        r.note = Theme:Text(r, nil, C.dim, "label")
        r.note:SetJustifyH("RIGHT")
        -- Check right of the title: the quest is ready to hand in (calm look).
        r.done = Theme:Text(r, nil, C.gold, "labelBold")
        r.done:SetText("✓")
        r.done:SetJustifyH("RIGHT")
        r.done:Hide()
        -- Look "Fokus": a caption over the next quest and its distance.
        r.cap = Theme:Text(r, Theme.fs.micro, C.gold, "labelBold")
        r.cap:SetJustifyH("LEFT")
        r.cap:Hide()
        r.capNote = Theme:Text(r, Theme.fs.micro, C.lite, "labelBold")
        r.capNote:SetJustifyH("RIGHT")
        r.capNote:Hide()
        -- Look "Faden": a thread down the left side and a dot per quest.
        r.thread = r:CreateTexture(nil, "BACKGROUND")
        r.thread:SetTexture(Theme.bar)
        r.thread:SetWidth(2)
        r.thread:Hide()
        r.dotRing = r:CreateTexture(nil, "BORDER")
        r.dotRing:SetTexture(R.DISC)
        r.dotRing:SetSize(13, 13)
        r.dotRing:Hide()
        r.dot = r:CreateTexture(nil, "ARTWORK")
        r.dot:SetTexture(R.DISC)
        r.dot:SetSize(9, 9)
        r.dot:Hide()
        -- One track for the whole quest (both looks).
        r.sumLane = r:CreateTexture(nil, "BORDER")
        r.sumLane:SetTexture(Theme.bar)
        r.sumLane:Hide()
        r.sumSpur = r:CreateTexture(nil, "ARTWORK")
        r.sumSpur:SetTexture(Theme.bar)
        r.sumSpur:Hide()
        r.objs = {}
        r:SetScript("OnEnter", R.onEnter)
        r:SetScript("OnLeave", R.onLeave)
        R.rows[i] = r
    end
    r:Show()
    return r
end

-- One objective line: mark, text, counter, track.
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

-- Splits "3/8" off the objective text.
local function splitCount(text)
    local a, b, rest = text:match("^(%d+)%s*/%s*(%d+)%s+(.+)$")
    if a then return rest, a .. "/" .. b end
    rest, a, b = text:match("^(.-)[:%s]+(%d+)%s*/%s*(%d+)$")
    if a and rest ~= "" then return rest, a .. "/" .. b end
    return text
end
R.SplitCount = splitCount

local function num(v) return type(v) == "number" and ns.IsPlain(v) and v or nil end

-- Height of a text after SetText.
local function textHeight(fs, size, wrap)
    if not wrap then return size end
    -- A secret text has a secret height.
    local h = fs:GetStringHeight()
    return math.max(size, type(h) == "number" and ns.IsPlain(h) and h or size)
end

local P = { n = 0, y = 0 }
local EMPTY = {}

-- Draws one objective line at the paint state P.
local function line(markText, markInk, text, textInk, bold, count, countInk, have, need)
    local r, d, w, pad, lSize, wrap, ox = P.r, P.d, P.w, R.PAD, P.lSize, P.wrap, P.ox
    P.n = P.n + 1
    local l = objective(r, P.n)
    l.oi = P.oi  -- the objective's index in the list (Glow.lua finds the line of an objective)
    local y = P.y
    local top = y - math.floor(d.line / 2)
    R.Font(l.mark, Theme.body, lSize, nil, P.edge)  -- the marks stay in BoroUI's face (✓ and • are in it)
    l.mark:SetTextColor(markInk[1], markInk[2], markInk[3])
    l.mark:SetText(markText)
    l.mark:ClearAllPoints()
    l.mark:SetPoint("TOPLEFT", r, "TOPLEFT", ox, top)
    -- Calm look: no bullet, the text starts where the mark would stand.
    local marked = not P.calm or markText ~= "•"
    l.mark:SetShown(marked)
    local tx = ox + (marked and R.MARK or 0)
    -- The counter first: its column is as wide as its text.
    local cw = 0
    if count then
        R.Font(l.count, Theme.display, lSize, P.font, P.edge)
        l.count:SetTextColor(countInk[1], countInk[2], countInk[3])
        l.count:ClearAllPoints()
        l.count:SetPoint("TOPRIGHT", r, "TOPRIGHT", -pad, top)
        l.count:SetText(count)
        local sw = l.count:GetStringWidth()
        cw = type(sw) == "number" and ns.IsPlain(sw) and sw > 0 and math.ceil(sw) or R.COUNT
        l.count:SetWidth(cw)
        l.count:Show()
        cw = cw + R.COUNT_GAP
    end
    local tw = w - tx - pad - cw
    R.Font(l.text, bold and Theme.bodyBold or Theme.body, lSize, P.font, P.edge)
    l.text:SetTextColor(textInk[1], textInk[2], textInk[3])
    l.text:SetWordWrap(wrap)
    l.text:SetMaxLines(wrap and 0 or 1)
    l.text:ClearAllPoints()
    l.text:SetPoint("TOPLEFT", r, "TOPLEFT", tx, top)
    l.text:SetWidth(tw)
    l.text:SetText(text)
    l.text:Show()
    y = y - (textHeight(l.text, lSize, wrap) + d.line)
    -- Track under the text.
    if have and need then
        local lane, spur = l.lane, l.spur
        lane:ClearAllPoints()
        lane:SetPoint("TOPLEFT", r, "TOPLEFT", tx, y + math.ceil(d.line / 2) - d.spurGap)
        lane:SetSize(tw, d.spur)
        -- The lane is a dark well.
        local c = C.wellDeep
        lane:SetVertexColor(c[1], c[2], c[3], c[4])
        lane:Show()
        spur:ClearAllPoints()
        spur:SetPoint("TOPLEFT", lane, "TOPLEFT")
        spur:SetSize(math.max(1, tw * math.min(1, math.max(0, have / need))), d.spur)
        -- Fill: amber, gold for the selection.
        local f = P.selected and C.gold or C.amber
        spur:SetVertexColor(f[1], f[2], f[3], 1)
        spur:Show()
        y = y - d.spur - d.spurGap
    end
    P.y = y
end

-- How far a quest is: the share of its objectives that is done (0 to 1) and a short text for it.
local function progress(objs)
    local sum, n, done, open, have1, need1 = 0, 0, 0, 0
    for _, obj in ipairs(objs or EMPTY) do
        n = n + 1
        local have, need = num(obj.numFulfilled), num(obj.numRequired)
        if obj.finished then
            sum, done = sum + 1, done + 1
        else
            open = open + 1
            have1, need1 = have, need
            local pct = obj.type == "progressbar" and num(obj.percent)
            if pct then
                sum = sum + math.min(1, math.max(0, pct / 100))
            elseif have and need and need > 0 then
                sum = sum + math.min(1, math.max(0, have / need))
            end
        end
    end
    if n == 0 then return nil end
    local text
    if open == 1 and have1 and need1 and need1 > 1 then
        text = have1 .. "/" .. need1
    elseif n > 1 then
        text = done .. "/" .. n
    end
    return sum / n, text
end
R.Progress = progress

-- Paints quest `q` into row `r` by ctx (width, tracked, ready, auto, item, objectives); returns the
-- row's height.
function R.Quest(r, q, o, ctx)
    local d = R.Density(o)
    local id, info = q.id, q.info
    local w = ctx.width
    local wrap = o.wrap ~= false
    local extra = q.extra
    local selected = not extra and ctx.tracked == id
    local folded = not extra and o.folded[id]
    -- Looks: "focus" shows the next quest in full and the others as one line; "thread" has no plate.
    local thread = o.style == "thread"
    local focus = o.style == "focus" and not extra and ctx.focus == id
    local brief = o.style == "focus" and not extra and not focus
    local lit = selected or focus
    -- Without a plate the text needs an outline, unless one is chosen.
    local tEdge = thread and o.titleEdge == "all" and "outlineshadow" or o.titleEdge
    local lEdge = thread and o.lineEdge == "all" and "outlineshadow" or o.lineEdge
    r.questID, r.selected, r.trimmed = id, lit, not wrap
    r.kind, r.hasItem, r.auto = q.kind or "quest", ctx.item or false, ctx.auto or false
    r.sub, r.objList = q.sub, extra and q.objectives or nil
    for _, l in ipairs(r.objs) do hideObjective(l) end

    local calm = o.calm ~= false
    -- State edge colour; the calm look marks a ready quest with a check instead.
    local edge = lit and C.gold or (ctx.ready and not calm and C.amber) or nil
    if edge then
        r.edge:SetVertexColor(edge[1], edge[2], edge[3], 1)
        r.edge:Show()
    else
        r.edge:Hide()
    end
    rest(r)
    if r.ruled and o.dividers ~= false then
        local c = C.hair
        r.rule:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
        r.rule:Show()
    else
        r.rule:Hide()
    end

    -- Title line.
    local y = -d.top
    local level = num(info.level)
    local pad = R.PAD
    local x = pad
    -- The next quest: a caption and the distance over the title.
    local dist = focus and ns.QuestTrackerData.DistText(ns.QuestTrackerData.Distance(id)) or nil
    r.cap:SetShown(focus)
    r.capNote:SetShown(dist ~= nil)
    if focus then
        local size = Theme.fs.micro
        R.Font(r.cap, Theme.bodyBold, size, o.lineFont, lEdge)
        r.cap:SetText(L("Nächste Quest"))
        r.cap:ClearAllPoints()
        r.cap:SetPoint("TOPLEFT", r, "TOPLEFT", pad, y - 2)
        if dist then
            R.Font(r.capNote, Theme.bodyBold, size, o.lineFont, lEdge)
            r.capNote:SetText(dist)
            r.capNote:ClearAllPoints()
            r.capNote:SetPoint("TOPRIGHT", r, "TOPRIGHT", -pad, y - 2)
        end
        y = y - size - 6
    end
    local showPill = not thread and o.showLevel ~= false and level and level > 0
    local tSize = o.titleSize + (focus and 2 or 0)
    local tag = o.tagIcon ~= false and q.tag or nil
    local diff = level and level > 0 and type(GetQuestDifficultyColor) == "function" and GetQuestDifficultyColor(level) or nil
    if diff and not (ns.IsPlain(diff.r) and type(diff.r) == "number") then diff = nil end
    local tLine = tSize + d.title
    if showPill then
        r.pill:Show()
        r.pill:ClearAllPoints()
        r.pill:SetPoint("TOPLEFT", r, "TOPLEFT", x, y - math.floor((tLine - 16) / 2))
        local plus = tag == "group" and "+" or ""
        r.pill:SetWidth(R.PILL + (plus ~= "" and 6 or 0))
        r.pill.text:SetText(level .. plus)
        local c = o.difficultyColor and diff
        -- Calm look: the bare number; coloured only when the quest is not of normal difficulty (yellow).
        r.pill.plate:SetShown(not calm)
        if calm and c and c.r > 0.9 and c.g > 0.75 and c.b < 0.2 then c = nil end
        if c then
            r.pill.text:SetTextColor(c.r, c.g, c.b)
        else
            r.pill.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
        end
        r.pill.plate:SetRing(selected and C.gold or C.hairStrong)
        x = x + R.PILL + (plus ~= "" and 6 or 0) + 6
    else
        r.pill:Hide()
    end
    -- Thread: a dot in the quest's difficulty colour (green when ready) on a line down the side.
    r.thread:SetShown(thread)
    r.dot:SetShown(thread)
    r.dotRing:SetShown(thread)
    if thread then
        local p, c = C.pitch, C.dim
        if ctx.ready then c = C.pos elseif diff then c = { diff.r, diff.g, diff.b } end
        r.thread:SetVertexColor(p[1], p[2], p[3], 0.85)
        r.thread:ClearAllPoints()
        r.thread:SetPoint("TOP", r, "TOPLEFT", pad + R.DOT_X, 0)
        r.thread:SetPoint("BOTTOM", r, "BOTTOMLEFT", pad + R.DOT_X, -d.questGap)
        r.dotRing:SetVertexColor(p[1], p[2], p[3], 1)
        r.dotRing:ClearAllPoints()
        r.dotRing:SetPoint("CENTER", r, "TOPLEFT", pad + R.DOT_X, y - tLine / 2)
        r.dot:SetVertexColor(c[1], c[2], c[3], 1)
        r.dot:ClearAllPoints()
        r.dot:SetPoint("CENTER", r.dotRing, "CENTER", 0, 0)
        x = pad + R.DOT_X + 14
    end
    -- Dungeon or raid: its symbol before the title, in the title's ink.
    local tagFile = tag and R.TAG_ICON[tag]
    local tagX = tagFile and x or nil
    if tagFile then x = x + tSize + 3 + 4 end
    local itemW = 0  -- the item button stands under the level plate (Items.lua)
    -- A ready quest that is handed in at the quest giver: one line with a check.
    local check = calm and ctx.ready and not ctx.auto
    r.done:SetShown(check and true or false)
    local right = pad + itemW + (folded and 14 or 0) + (check and 16 or 0)
    local note = q.note
    -- The quest's state as one number: on a brief line, and as its track under the thread look.
    local frac, sum
    if (brief or thread) and not ctx.ready and not folded then frac, sum = progress(ctx.objectives) end
    local noteInk = C.dim
    if brief and sum then
        note, noteInk = sum, C.gold
    elseif thread and not note and level and level > 0 and o.showLevel ~= false then
        -- The level stands at the right, where the plate has no place.
        note = level .. (tag == "group" and "+" or "")
        if o.difficultyColor and diff then noteInk = { diff.r, diff.g, diff.b } end
    end
    -- The right text shows progress or level here, not the distance: the distance tick leaves it alone.
    r.noteOther = note ~= nil and note ~= q.note
    if note then
        r.note:SetTextColor(noteInk[1], noteInk[2], noteInk[3])
        R.Font(r.note, Theme.body, o.lineSize, o.lineFont, lEdge)
        r.note:ClearAllPoints()
        r.note:SetPoint("TOPRIGHT", r, "TOPRIGHT", -right, y - math.floor((tLine - o.lineSize) / 2))
        r.note:SetText(note)
        r.note:Show()
        right = right + R.COUNT
    else
        r.note:Hide()
    end
    local t = r.title
    R.Font(t, Theme.bodyBold, tSize, o.titleFont, tEdge)
    local ink = selected and C.gold or (folded and C.inkSoft) or C.text
    local ir, ig, ib = ink[1], ink[2], ink[3]
    if diff and not selected and o.titleColor ~= false then
        -- Difficulty colour, softened towards the text ink; a folded quest dimmer.
        local k, base = folded and R.TINT * 0.7 or R.TINT, C.text
        ir, ig, ib = diff.r * k + base[1] * (1 - k), diff.g * k + base[2] * (1 - k), diff.b * k + base[3] * (1 - k)
    end
    t:SetTextColor(ir, ig, ib)
    if tagFile then
        r.tag:SetTexture(tagFile)
        r.tag:SetSize(tSize + 3, tSize + 3)
        r.tag:SetVertexColor(ir, ig, ib, 1)
        r.tag:ClearAllPoints()
        r.tag:SetPoint("TOPLEFT", r, "TOPLEFT", tagX, y - math.floor((tLine - tSize - 3) / 2))
        r.tag:Show()
    else
        r.tag:Hide()
    end
    r.tagKind = tag or nil
    t:SetWordWrap(wrap)
    t:SetMaxLines(wrap and 0 or 1)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", r, "TOPLEFT", x, y - math.floor(d.title / 2))
    t:SetWidth(w - x - right)
    t:SetText(info.title or "")
    if check then
        R.Font(r.done, Theme.bodyBold, tSize, nil, tEdge)
        r.done:ClearAllPoints()
        r.done:SetPoint("TOPRIGHT", r, "TOPRIGHT", -(pad + (folded and 14 or 0)), y - math.floor(d.title / 2))
    end
    if folded then
        R.Font(r.fold, Theme.bodyBold, tSize, nil, tEdge)
        r.fold:ClearAllPoints()
        r.fold:SetPoint("TOPRIGHT", r, "TOPRIGHT", -(pad + itemW + (note and R.COUNT or 0)), y - math.floor(d.title / 2))
        r.fold:Show()
    else
        r.fold:Hide()
    end
    r.titleTop = y
    r.titleLine = tLine
    y = y - (textHeight(t, tSize, wrap) + d.title)

    -- Objectives (not when folded, not on a brief line).
    local bars = focus or (o.progressBars ~= false and not thread)
    if not folded and not brief then
        P.r, P.d, P.w, P.lSize, P.wrap, P.selected = r, d, w, o.lineSize, wrap, lit
        P.font, P.edge = o.lineFont, lEdge
        -- With an item button and no level plate, the objectives step aside for it.
        local ox = (showPill or calm) and x or (x + 12)
        P.calm = calm
        local soft, countInk = calm and C.dim or C.inkSoft, (calm or selected) and C.gold or C.text
        if ctx.item and ox < pad + R.ITEM + 6 then ox = pad + R.ITEM + 6 end
        P.ox, P.n, P.y = ox, 0, y
        if check then
            -- Nothing under the title: the check says it.
        elseif ctx.ready then
            -- An auto-complete quest is handed in with a click on the row.
            line("✓", C.lite, ctx.auto and L("Fertig – klicken zum Abgeben") or L("Bereit – beim Questgeber abgeben"),
                C.lite, true)
        else
            for oi, obj in ipairs(ctx.objectives or EMPTY) do
                local text = obj.text
                P.oi = oi
                if obj.type == "progressbar" and not obj.finished then
                    -- Progress bar objective: percent as counter and track.
                    local pct = obj.percent
                    if pct == nil and not extra then pct = ns.QuestTrackerData.Percent(id) end
                    if pct == nil and obj.count then
                        -- A secret percent: shown as it is, no track.
                        line("•", C.dimmer, type(text) == "string" and text ~= "" and text or L("Fortschritt"), soft,
                            false, obj.count, countInk)
                    elseif pct then
                        local label = type(text) == "string" and text ~= "" and text or L("Fortschritt")
                        local bar = bars
                        line("•", C.dimmer, label, soft, false, ("%d\194\160%%"):format(pct),
                            countInk, bar and pct or nil, bar and 100 or nil)
                    end
                elseif type(text) == "string" and text ~= "" and not (o.hideFinished and obj.finished) then
                    local label, count = text, obj.count
                    if not count then label, count = splitCount(text) end
                    local have, need = num(obj.numFulfilled), num(obj.numRequired)
                    if obj.finished then
                        line("✓", C.dimmer, label, C.dimmer, false, count, C.dimmer)
                    else
                        local bar = bars and have and need and need > 1
                        line("•", C.dimmer, label, soft, false, count, countInk,
                            bar and have or nil, bar and need or nil)
                    end
                end
            end
        end
        y = P.y
        P.r = nil
    end
    -- One track for the whole quest.
    if frac then
        local lane, spur, tw = r.sumLane, r.sumSpur, w - x - pad
        local c, f = C.wellDeep, thread and C.gold or C.amber
        lane:ClearAllPoints()
        lane:SetPoint("TOPLEFT", r, "TOPLEFT", x, y - 1)
        lane:SetSize(tw, 2)
        lane:SetVertexColor(c[1], c[2], c[3], thread and 0.85 or c[4])
        spur:ClearAllPoints()
        spur:SetPoint("TOPLEFT", lane, "TOPLEFT")
        spur:SetSize(math.max(1, tw * frac), 2)
        spur:SetVertexColor(f[1], f[2], f[3], 1)
        y = y - 6
    end
    r.sumLane:SetShown(frac ~= nil)
    r.sumSpur:SetShown(frac ~= nil)
    -- Room for the item button under the title line.
    if ctx.item then
        local need = -(r.titleTop - r.titleLine - R.ITEM_GAP - R.ITEM - 2)
        if -y < need then y = -need end
    end
    return -y + d.top
end

-- Sets a row's note; true when the row needs a layout.
function R.SetNote(r, text)
    if text and r.capNote:IsShown() then r.capNote:SetText(text) end
    if r.noteOther then return false end
    if (text ~= nil) ~= r.note:IsShown() then return true end
    if text then r.note:SetText(text) end
    return false
end
