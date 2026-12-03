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
-- hairline, like the group heads of the former menu) and the quiet note lines are in Heads.lua.
local R = {}
ns.QuestTrackerRows = R
local Theme = ns.Theme
local C = Theme.color

R.PAD = 10        -- inner side padding of the card
R.PILL = 26       -- width of the level plate
R.COUNT = 44      -- the note column right of the title; a counter column is as wide as its text
R.COUNT_GAP = 8   -- air between an objective's text and its counter
R.MARK = 12       -- the column of the check before an objective
R.ITEM = 22       -- quest item button (placed by the module)

-- Density (setting "Dichte"): extra height per title and objective line, the gap between quests
-- and the track. Line height = font size + extra, so rows keep a fixed rhythm.
R.DENSITY = {
    airy = { title = 8, line = 6, questGap = 10, top = 5, spur = 3, spurGap = 2, head = 12 },
    compact = { title = 4, line = 3, questGap = 4, top = 3, spur = 2, spurGap = 1, head = 8 },
}
function R.Density(o) return R.DENSITY[o.density] or R.DENSITY.airy end

-- Font and outline of a text (settings "Schrift" and "Kontur", 02.12.2026): fontKey a key of
-- Look:TextFontChoices, edgeKey a key of Look.OUTLINE_LIST; nil or "all" ("Wie alle") leaves the
-- text's own face `base` and the look's outline. One way for all texts: Theme:ApplyOutline.
-- The tracker lays out all its rows again on every quest event; a text whose face, size, outline
-- and the look's outline are the same as last time is left alone (SetFont re-flows the text). The
-- tracker's texts get their font only here, so the memory is exact.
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
        -- A quiet note right of the title (time left of a world quest, distance).
        r.note = Theme:Text(r, nil, C.dim, "label")
        r.note:SetJustifyH("RIGHT")
        r.objs = {}
        r:SetScript("OnEnter", R.onEnter)
        r:SetScript("OnLeave", R.onLeave)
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
    -- A text the client keeps secret (scenario criteria in a run) has a secret height.
    local h = fs:GetStringHeight()
    return math.max(size, type(h) == "number" and ns.IsPlain(h) and h or size)
end

local P = { n = 0, y = 0 }
local EMPTY = {}

-- One objective line at the paint state P (no closure per quest: layouts follow every quest event).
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
    l.mark:Show()
    local tx = ox + R.MARK
    -- The counter first: its column is only as wide as its text (fix 02.12.2026: a fixed column of
    -- 44 px left a narrow tracker an objective column of a few words, "Intact / Makrura / Eye").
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
-- ready (turn-in), auto (handed in with a click), item (an item button stands beside the title),
-- objectives (list from the API). q.note: a quiet text right of the title. q.extra: an entry that
-- is no quest (achievement, recipe, scenario ...): no fold by the plate, no selection by the arrow;
-- its objectives may carry their counter (obj.count) and percent (obj.percent) themselves.
-- Returns the height of the row.
function R.Quest(r, q, o, ctx)
    local d = R.Density(o)
    local id, info = q.id, q.info
    local w = ctx.width
    local wrap = o.wrap ~= false
    local extra = q.extra
    local selected = not extra and ctx.tracked == id
    local folded = not extra and o.folded[id]
    r.questID, r.selected, r.trimmed = id, selected, not wrap
    r.kind, r.hasItem, r.auto = q.kind or "quest", ctx.item or false, ctx.auto or false
    r.sub, r.objList = q.sub, extra and q.objectives or nil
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
    local itemW = ctx.item and (R.ITEM + 6) or 0
    local right = pad + itemW + (folded and 14 or 0)
    local note = q.note
    if note then
        R.Font(r.note, Theme.body, o.lineSize, o.lineFont, o.lineEdge)
        r.note:ClearAllPoints()
        r.note:SetPoint("TOPRIGHT", r, "TOPRIGHT", -right, y - math.floor((tLine - o.lineSize) / 2))
        r.note:SetText(note)
        r.note:Show()
        right = right + R.COUNT
    else
        r.note:Hide()
    end
    local t = r.title
    R.Font(t, Theme.bodyBold, tSize, o.titleFont, o.titleEdge)
    local ink = selected and C.gold or (folded and C.inkSoft) or C.text
    t:SetTextColor(ink[1], ink[2], ink[3])
    t:SetWordWrap(wrap)
    t:SetMaxLines(wrap and 0 or 1)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", r, "TOPLEFT", x, y - math.floor(d.title / 2))
    t:SetWidth(w - x - right)
    t:SetText(info.title or "")
    if folded then
        R.Font(r.fold, Theme.bodyBold, tSize, nil, o.titleEdge)
        r.fold:ClearAllPoints()
        r.fold:SetPoint("TOPRIGHT", r, "TOPRIGHT", -(pad + itemW + (note and R.COUNT or 0)), y - math.floor(d.title / 2))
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
        P.font, P.edge = o.lineFont, o.lineEdge
        P.ox, P.n, P.y = showPill and x or (x + 12), 0, y
        if ctx.ready then
            -- An auto-complete quest is handed in with a click on the row (Clicks.lua).
            line("✓", C.lite, ctx.auto and L("Fertig – klicken zum Abgeben") or L("Bereit – beim Questgeber abgeben"),
                C.lite, true)
        else
            for oi, obj in ipairs(ctx.objectives or EMPTY) do
                local text = obj.text
                P.oi = oi
                if obj.type == "progressbar" and not obj.finished then
                    -- A progress bar objective (bonus objectives, world quests): its percent as the
                    -- counter and the track.
                    local pct = obj.percent
                    if pct == nil and not extra then pct = ns.QuestTrackerData.Percent(id) end
                    if pct == nil and obj.count then
                        -- A percent the client keeps secret: as it is in the counter, no track.
                        line("•", C.dimmer, type(text) == "string" and text ~= "" and text or L("Fortschritt"), C.inkSoft,
                            false, obj.count, selected and C.gold or C.text)
                    elseif pct then
                        local label = type(text) == "string" and text ~= "" and text or L("Fortschritt")
                        local bar = o.progressBars ~= false
                        line("•", C.dimmer, label, C.inkSoft, false, ("%d\194\160%%"):format(pct),
                            selected and C.gold or C.text, bar and pct or nil, bar and 100 or nil)
                    end
                elseif type(text) == "string" and text ~= "" and not (o.hideFinished and obj.finished) then
                    local label, count = text, obj.count
                    if not count then label, count = splitCount(text) end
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

-- A new text for the note of a row that is already laid out (distance while walking). True when
-- the row needs a layout: the note came or went, so the title's width changes.
function R.SetNote(r, text)
    if (text ~= nil) ~= r.note:IsShown() then return true end
    if text then r.note:SetText(text) end
    return false
end
