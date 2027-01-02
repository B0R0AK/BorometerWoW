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
R.INSET = 2       -- a row starts this far inside the tracker
R.THREAD_X = 30   -- look "Faden": where titles, objectives and heads start, right of the thread

-- Density: extra height per line, gap between quests, track height.
R.DENSITY = {
    airy = { title = 8, line = 6, questGap = 10, top = 5, spur = 3, spurGap = 2, head = 12 },
    compact = { title = 4, line = 3, questGap = 4, top = 3, spur = 2, spurGap = 1, head = 8 },
}
function R.Density(o) return R.DENSITY[o.density] or R.DENSITY.airy end

-- The look to draw. Old profiles may still hold the removed "focus": it shows as the list.
function R.Style(o) return (o.style == "thread" or o.style == "poster") and o.style or "list" end
-- "Faden" and "Plakat" stand free over the world, without a surface.
function R.Free(o) return R.Style(o) ~= "list" end

-- Look "Plakat" at the right half of the screen: every text ends at the right edge. Set by the layout.
R.right = false
function R.FindSide(o, frame)
    local x, half = nil, (UIParent:GetWidth() or 0) / 2
    if R.Style(o) == "poster" then x = frame:GetCenter() end
    x = ns.IsPlain(x) and type(x) == "number" and x * frame:GetEffectiveScale() / UIParent:GetEffectiveScale() or 0
    R.right = x > half and half > 0
end

-- Where the texts start, from a row's left edge.
function R.TextX(o) return R.Style(o) == "thread" and R.THREAD_X or R.PAD end

-- Outline keys of titles and of lines. Without a plate the text needs an outline, unless one is chosen.
function R.Edges(o)
    local free = R.Free(o)
    return free and o.titleEdge == "all" and "outlineshadow" or o.titleEdge,
        free and o.lineEdge == "all" and "outlineshadow" or o.lineEdge
end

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

-- Runs draw() with another set of rows (the picture on the settings page), then puts the tracker's back.
local SET = { "rows", "heads", "thread", "seam" }
function R.With(set, draw)
    local own = {}
    for _, k in ipairs(SET) do own[k], R[k] = R[k], set[k] end
    local ok, err = pcall(draw)
    for _, k in ipairs(SET) do set[k], R[k] = R[k], own[k] end
    if not ok then error(err, 0) end
end

-- Rest look of a row. Without a surface the gold title (and ring) mark the selected quest, no wash.
local function rest(r)
    if r.selected and not r.free then
        local c = C.tint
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
        Theme:PixelLine(r.rule, true)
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
        -- The level, on a plate at the left or bare at the right: a click folds the quest.
        r.pill = CreateFrame("Button", nil, r)
        r.pill:SetSize(R.PILL, 16)
        r.pill.plate = Theme:Plate(r.pill, { radius = Theme.radius.control, fill = C.wellDeep, ring = C.hairStrong })
        r.pill.text = Theme:Text(r.pill, Theme.fs.micro, C.dim, "labelBold")
        r.pill:SetScript("OnClick", function(self)
            local id = self:GetParent().questID
            if id and R.onFold then R.onFold(id) end
        end)
        r.pill:SetScript("OnEnter", function(self) R.onEnter(self:GetParent()) end)
        r.pill:SetScript("OnLeave", function(self) R.onLeave(self:GetParent()) end)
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
        r.done = Theme:Text(r, nil, C.pos, "labelBold")
        r.done:SetText("✓")
        r.done:SetJustifyH("RIGHT")
        r.done:Hide()
        R.BuildProgress(r)  -- track, node and ring: Progress.lua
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

-- Column of a text at the right edge: as wide as the text, `least` when the font gives no width.
local function column(fs, least)
    local sw = fs:GetStringWidth()
    return type(sw) == "number" and ns.IsPlain(sw) and sw > 0 and math.ceil(sw) or least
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
    local marked = not (P.calm or P.right) or markText ~= "•"
    l.mark:SetShown(marked)
    local tx = ox + (marked and R.MARK or 0)
    if P.right then
        -- Mirrored: item button, check, counter and text from the right edge inwards, no bullet.
        l.mark:ClearAllPoints()
        l.mark:SetPoint("TOPRIGHT", r, "TOPRIGHT", -P.pad, top)
        pad, tx = P.pad + (marked and R.MARK or 0), ox
    end
    -- The counter first: its column is as wide as its text.
    local cw = 0
    if count then
        R.Font(l.count, Theme.display, lSize, P.font, P.edge)
        l.count:SetTextColor(countInk[1], countInk[2], countInk[3])
        l.count:ClearAllPoints()
        l.count:SetPoint("TOPRIGHT", r, "TOPRIGHT", -pad, top)
        l.count:SetText(count)
        cw = column(l.count, R.COUNT)
        l.count:SetWidth(cw)
        l.count:Show()
        cw = cw + R.COUNT_GAP
    end
    local tw = w - tx - pad - cw
    R.Font(l.text, bold and Theme.bodyBold or Theme.body, lSize, P.font, P.edge)
    l.text:SetTextColor(textInk[1], textInk[2], textInk[3])
    l.text:SetJustifyH(P.right and "RIGHT" or "LEFT")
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
    local thread, free, flip = R.Style(o) == "thread", R.Free(o), R.right
    local poster = free and not thread
    r.free = free
    local tEdge, lEdge = R.Edges(o)
    r.questID, r.selected, r.trimmed = id, selected, not wrap
    r.kind, r.hasItem, r.auto = q.kind or "quest", ctx.item or false, ctx.auto or false
    r.sub, r.objList = q.sub, extra and q.objectives or nil
    for _, l in ipairs(r.objs) do hideObjective(l) end

    local calm = o.calm ~= false
    -- State edge colour; the calm look marks a ready quest with a check instead, the thread with its ring.
    local edge = not free and (selected and C.gold or (ctx.ready and not calm and C.amber)) or nil
    if edge then
        r.edge:SetVertexColor(edge[1], edge[2], edge[3], 1)
        r.edge:Show()
    else
        r.edge:Hide()
    end
    local x = R.TextX(o)
    if r.ruled and o.dividers ~= false then
        local c = C.hair
        r.rule:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
        r.rule:ClearAllPoints()
        r.rule:SetPoint("TOPLEFT", x, 0)
        r.rule:SetPoint("TOPRIGHT", -R.PAD, 0)
        r.rule:Show()
    else
        r.rule:Hide()
    end

    -- Title line.
    local y = -d.top
    local level = num(info.level)
    local pad = R.PAD
    r.itemX = flip and ctx.width - pad - R.ITEM or x  -- the item button stands under the title's start (QuestTracker.lua)
    local tSize, lSize = o.titleSize, o.lineSize
    local tag = o.tagIcon ~= false and q.tag or nil
    local diff = level and level > 0 and type(GetQuestDifficultyColor) == "function" and GetQuestDifficultyColor(level) or nil
    if diff and not (ns.IsPlain(diff.r) and type(diff.r) == "number") then diff = nil end
    local tLine = tSize + d.title
    local textTop = y - math.floor(d.title / 2)
    -- Smaller text at the right stands on the title's baseline.
    local noteTop = textTop - math.floor((tSize - lSize) * 0.9 + 0.5)
    -- Dungeon or raid: its symbol before the title, in the title's ink.
    local tagFile = tag and R.TAG_ICON[tag]
    -- Ready at the quest giver: one line with a check.
    local check = calm and ctx.ready and not ctx.auto
    local levelText = o.showLevel ~= false and level and level > 0 and level .. (tag == "group" and "+" or "") or nil
    local plate = levelText ~= nil and not calm and not free  -- "Plakette": the level at the left
    local pill, note = r.pill, q.note
    pill.plate:SetShown(plate)
    pill.text:ClearAllPoints()
    if levelText then
        local c = o.difficultyColor and diff
        -- Calm look: coloured only when the quest is not of normal difficulty (yellow).
        if calm and c and c.r > 0.9 and c.g > 0.75 and c.b < 0.2 then c = nil end
        if c then
            pill.text:SetTextColor(c.r, c.g, c.b)
        else
            pill.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
        end
        pill.text:SetText(levelText)
    end
    if plate then
        local pw = R.PILL + (tag == "group" and 6 or 0)
        R.Font(pill.text, Theme.bodyBold, Theme.fs.micro)
        pill.text:SetPoint("CENTER", 0, 0)
        pill:ClearAllPoints()
        pill:SetPoint("TOPLEFT", r, "TOPLEFT", x, y - math.floor((tLine - 16) / 2))
        pill:SetSize(pw, 16)
        pill.plate:SetRing(selected and C.gold or C.hairStrong)
        x = x + pw + 6
    end
    local tagX = tagFile and not flip and x or nil
    if tagX then x = x + tSize + 3 + 4 end
    -- Right of the title, from the edge inwards: check, distance or time (else the level), "+" when folded.
    local right = pad
    r.done:SetShown(check and true or false)
    if check then
        R.Font(r.done, Theme.bodyBold, tSize, nil, tEdge)
        r.done:ClearAllPoints()
        r.done:SetPoint("TOPRIGHT", r, "TOPRIGHT", -right, textTop)
        right = right + column(r.done, tSize) + 6
    end
    r.note:SetShown(note ~= nil)
    if note then
        R.Font(r.note, Theme.body, lSize, o.lineFont, lEdge)
        r.note:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
        r.note:ClearAllPoints()
        r.note:SetPoint("TOPRIGHT", r, "TOPRIGHT", -right, noteTop)
        r.note:SetText(note)
        r.noteW = column(r.note, R.COUNT) + 4  -- some room: the distance changes in place (R.SetNote)
        right = right + r.noteW + 6
    elseif levelText and not plate and not check then
        R.Font(pill.text, Theme.body, lSize, o.lineFont, lEdge)
        pill.text:SetPoint("TOPRIGHT", r, "TOPRIGHT", -right, noteTop)
        right = right + column(pill.text, R.PILL) + 6
    end
    pill.text:SetShown(plate or not note and not check)
    if folded then
        R.Font(r.fold, Theme.bodyBold, tSize, nil, tEdge)
        r.fold:ClearAllPoints()
        r.fold:SetPoint("TOPRIGHT", r, "TOPRIGHT", -right, textTop)
        right = right + column(r.fold, 8) + 6
    end
    r.fold:SetShown(folded and true or false)
    local tagRight = right
    if tagFile and flip then right = right + tSize + 3 + 4 end
    -- Without the plate the button lies over the texts at the right (a ready quest has nothing to fold).
    if levelText and not plate then
        pill:ClearAllPoints()
        pill:SetPoint("TOPRIGHT", r, "TOPRIGHT", -pad, y)
        pill:SetSize(math.max(R.PILL, right - pad - 6), tLine)
    end
    pill:SetShown(plate or levelText and (folded or not check) and true or false)
    right = right + (right > pad and 2 or 0)  -- air to the title
    local share
    if thread then
        share = R.Progress(id, ctx.objectives, extra)
        R.Node(r, textTop - tSize / 2, share, selected, ctx.ready)
    else
        R.Node(r, nil)
    end
    rest(r)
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
        local ty = y - math.floor((tLine - tSize - 3) / 2)
        if flip then r.tag:SetPoint("TOPRIGHT", r, "TOPRIGHT", -tagRight, ty) else r.tag:SetPoint("TOPLEFT", r, "TOPLEFT", tagX, ty) end
        r.tag:Show()
    else
        r.tag:Hide()
    end
    r.tagKind = tag or nil
    t:SetWordWrap(wrap)
    t:SetMaxLines(wrap and 0 or 1)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", r, "TOPLEFT", x, textTop)
    t:SetWidth(w - x - right)
    t:SetJustifyH(flip and "RIGHT" or "LEFT")
    t:SetText(info.title or "")
    r.titleTop = y
    r.titleLine = tLine
    y = y - (textHeight(t, tSize, wrap) + d.title)

    -- Objectives (not when folded).
    local bars = o.progressBars ~= false and not free
    if not folded then
        P.r, P.d, P.w, P.lSize, P.wrap, P.selected = r, d, w, o.lineSize, wrap, selected
        P.font, P.edge = o.lineFont, lEdge
        -- The objectives start under the title's symbol or text; an item button moves them aside.
        local ox = tagX or x
        if not (plate or calm) then ox = ox + 12 end
        P.calm = calm
        local soft, countInk = calm and C.dim or C.inkSoft, (calm or selected or poster) and C.gold or C.text
        P.right, P.pad = flip, R.PAD + (ctx.item and flip and R.ITEM + 6 or 0)
        if ctx.item and not flip and ox < r.itemX + R.ITEM + 6 then ox = r.itemX + R.ITEM + 6 end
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
    -- Room for the item button under the title line.
    if ctx.item then y = math.min(y, r.titleTop - r.titleLine - R.ITEM_GAP - R.ITEM - 2) end
    -- List: one fine track for the whole quest. With tracks under the objectives it would be one too many.
    if not (free or folded or ctx.ready or bars) then share = R.Progress(id, ctx.objectives, extra) end
    if free or not share then
        R.Bar(r, nil)
    else
        local bx = tagX or x
        R.Bar(r, share, selected, bx, y, w - bx - pad)
        y = y - R.BAR - 1
    end
    return -y + d.top
end

-- Sets a row's note; true when the row needs a layout.
function R.SetNote(r, text)
    if (text ~= nil) ~= r.note:IsShown() then return true end
    if not text then return false end
    r.note:SetText(text)
    return column(r.note, 0) > r.noteW  -- wider than its column: the title has to make room
end
