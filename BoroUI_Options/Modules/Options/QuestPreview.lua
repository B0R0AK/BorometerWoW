local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Quest-Tracker": a tracker of its own with invented quests, built and painted
-- by the functions of the real one (Modules/QuestTracker: Card, Heads, Rows).
local V = {}
ns.QuestPreview = V
local HIGH = 260  -- a tracker is tall: in the usual height its texts would be too small to read
local TRACKED, DUNGEON, READY, WORLD = -1, -2, -3, -4  -- no real quest has a number below zero

local function cfg() return ns.Config:Get("questtracker") end
local function goal(text, have, need)
    return { text = ("%d/%d %s"):format(have, need, L(text)), numFulfilled = have, numRequired = need, finished = have >= need }
end

-- The sections as Sections.lua sorts them: { key, head, note, quests }.
local function sections(o)
    local function quest(id, title, level, tag, goals)
        return { id = id, kind = "quest", info = { title = L(title), level = level }, tag = tag, goals = goals,
            note = o.showDistance and ns.QuestTrackerData.DistText(({ 240, 820, 65 })[-id]) or nil }
    end
    local open = { quest(TRACKED, "Ruf der Eisenwacht", 42, nil, { goal("Wachfeuer entzündet", 2, 2), goal("Späher vertrieben", 3, 8) }),
        quest(DUNGEON, "Das versunkene Archiv", 44, "dungeon", { goal("Siegel gebrochen", 1, 4) }) }
    local done = quest(READY, "Brot für Tannenhall", 41)
    local out = {}
    if o.group == "campaign" then
        out[1] = { key = "campaign", head = L("Die Eisenwacht"), note = L("Kapitel %d/%d"):format(2, 5), quests = open }
    elseif o.group == "zone" then
        out[1] = { key = "zone", head = L("Tannenhall"), quests = open }
    else
        out[1] = { key = "quests", quests = open }
    end
    if o.doneLast ~= false then out[2] = { key = "ready", head = L("Abgeben"), quests = { done } }
    else table.insert(open, 1, done) end
    if o.showWorld then
        out[#out + 1] = { key = "world", head = L("Weltquests"), quests = { { id = WORLD, kind = "world", note = "1 h",
            info = { title = L("Sturm über der Küste") }, goals = { goal("Boote gesichert", 4, 6) } } } }
    end
    return out
end

-- Draws the list like QuestTracker.lua; returns the rows by quest, the heads by section, and the height.
local function list(v, o)
    local R, content = ns.QuestTrackerRows, v.ui.content
    local d = R.Density(o)
    local y = -(ns.QuestTrackerCard.HEAD + math.floor(d.questGap / 2) + 2)
    local rows, heads, nr, nh, total = {}, {}, 0, 0, 0
    for _, list in ipairs({ R.rows, R.heads }) do for _, f in ipairs(list) do f:Hide() end end
    for _, sec in ipairs(sections(o)) do
        total = total + #sec.quests
        if sec.head then
            if nh > 0 then y = y - math.ceil(d.questGap / 2) end
            nh = nh + 1
            local h, high = R.Head(nh, content, sec, o, o.width, false)
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", 0, y)
            heads[sec.key] = h
            y = y - high
        end
        for i, q in ipairs(sec.quests) do
            nr = nr + 1
            local r = R.Row(nr, content)
            r.ruled = i > 1
            local high = R.Quest(r, q, o, { width = o.width - 2 * R.INSET, tracked = TRACKED, ready = q.id == READY, objectives = q.goals })
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", R.INSET, y)
            r:SetPoint("RIGHT", -R.INSET, 0)
            r:SetHeight(high)
            rows[q.id] = r
            y = y - high - d.questGap
        end
    end
    R.Thread(content, R.Style(o) == "thread")
    return rows, heads, 2 - y, total
end

local function draw(v)
    local o, ui, Card = cfg(), v.ui, ns.QuestTrackerCard
    local rows, heads, high, total
    ns.QuestTrackerRows.With(v.set, function() rows, heads, high, total = list(v, o) end)
    ui.frame:SetSize(o.width, high)
    ui.content:SetSize(o.width, high)
    ui.count:SetText(total)
    ui.glyph:SetText("–")
    Card.Fonts(ui, o)
    Card.Paint(ui, o, false)
    v.rows = rows
    -- The parts to click.
    local Over, parts = ns.HeadPreview.Over, v.parts
    local first, objs = rows[TRACKED], rows[TRACKED].objs
    local function shown(f) return f and f:IsShown() and f or nil end
    Over(parts.ground, ui.frame)
    Over(parts.place, v.band)
    Over(parts.title, first.title)
    Over(parts.level, shown(first.pill))
    Over(parts.distance, o.showDistance and first.note or nil)
    Over(parts.tag, shown(rows[DUNGEON].tag))
    Over(parts.ready, rows[READY])
    Over(parts.world, heads.world, rows[WORLD])
    Over(parts.group, heads.campaign or heads.zone)
    -- The finished objective stands first, or is left out.
    local open = o.hideFinished and objs[1] or objs[2]
    Over(parts.finished, not o.hideFinished and objs[1].text or nil)
    Over(parts.text, open.text)
    Over(parts.track, shown(open.lane) or shown(first.sumLane) or open.count)
    local reason = not ns.ModulesPage.FeatureOn("QuestTracker")
        and "BoroUIs Quest-Tracker ist aus. Der Schalter steht oben neben dem Titel." or nil
    return o.width, high, nil, reason
end

function V.Build(head, page)
    local v = ns.HeadPreview.New(head, page, draw, HIGH)
    v.set = { rows = {}, heads = {} }
    v.ui = ns.QuestTrackerCard.Build(cfg(), nil, v.stage)
    v.ui.frame:SetPoint("TOPLEFT")
    v.band = CreateFrame("Frame", nil, v.ui.frame)
    v.band:SetPoint("TOPLEFT")
    v.band:SetPoint("TOPRIGHT")
    v.band:SetHeight(ns.QuestTrackerCard.HEAD)
    v.Part("ground", "Hintergrund")
    v.Part("place", "Größe und Platz")
    v.Part("world", "Abschnitte", "Weltquests", { "Weltquests" })
    v.Part("group", "Auswahl und Reihenfolge", "Gruppieren", { "Gruppieren" })
    v.Part("ready", "Je Quest", "Abgabebereite Quest", { "Abgabebereite Quests am Ende" })
    v.Part("title", "Je Quest", "Stufe und Titel", { "Stufe und Titel" })
    v.Part("level", "Je Quest", "Stufe und Titel", { "Stufe und Titel" })
    v.Part("distance", "Je Quest", "Entfernung", { "Entfernung zeigen" })
    v.Part("tag", "Je Quest", "Symbol", { "Symbole für Dungeon, Raid, Gruppe" })
    v.Part("finished", "Je Quest", "Erledigtes Ziel", { "Erledigte Ziele ausblenden" })
    v.Part("text", "Schrift")
    v.Part("track", "Je Quest", "Fortschritt", { "Fortschrittsspur je Ziel" })
    return v
end
