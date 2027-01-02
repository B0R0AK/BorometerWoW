local _, ns = ...

-- How far a quest is, and what shows it: the fine track under its objectives (look "Ruhige Liste"),
-- the ring on the thread (look "Faden") and the thread itself.
local R = ns.QuestTrackerRows
local Theme = ns.Theme
local C = Theme.color

local MEDIA = "Interface\\AddOns\\BoroUI\\Media\\"
R.DISC = MEDIA .. "disc.tga"
R.RINGS = { MEDIA .. "quest-ring.tga", MEDIA .. "quest-ring-64.tga" }  -- tools/gen-media.py
R.STEPS = 12      -- steps of the ring; the picture after them is the full ring with a check
R.NODE, R.RING = 18, 17  -- size of the dark disc and of the ring on it
R.NODE_X = 10     -- centre of thread and nodes, from the row's left edge
R.BAR = 2         -- height of the quest's track

local EMPTY = {}
local function num(v) return type(v) == "number" and ns.IsPlain(v) and v or nil end
local function clamp(v) return math.min(1, math.max(0, v)) end

-- Last known share of each quest, [questID] = 0 to 1.
local last = {}

-- Share of a quest that is done: the counts of its objectives added up (3/8 and 0/1 give 3/9). An
-- objective without a number counts as one, a percent as its part of one. nil: nothing to count, or
-- a single yes or no. A secret number (hidden from addons, no arithmetic allowed) leaves the last
-- known share; `extra` entries are no quests and have none.
function R.Progress(id, objs, extra)
    local have, need, counted, percent, hidden = 0, 0, false, false, false
    for _, obj in ipairs(objs or EMPTY) do
        local h, n = num(obj.numFulfilled), num(obj.numRequired)
        local bar = obj.type == "progressbar"
        local pct = bar and (num(obj.percent) or not extra and obj.percent == nil and ns.QuestTrackerData.Percent(id)) or nil
        if pct and not obj.finished then
            have, need, counted, percent = have + clamp(pct / 100), need + 1, true, true
        elseif h and n and n > 0 then
            have, need, counted = have + (obj.finished and n or math.min(n, math.max(0, h))), need + n, true
        elseif obj.finished then
            have, need, counted = have + 1, need + 1, true
        else
            need = need + 1
            hidden = hidden or ns.IsSecret(obj.numFulfilled) or ns.IsSecret(obj.numRequired)
                or ns.IsSecret(obj.percent) or ns.IsSecret(obj.count)
        end
    end
    if hidden then return not extra and last[id] or 0 end
    local share = counted and (need > 1 or percent) and have / need or nil
    if not extra then last[id] = share end
    return share
end

local function forget(_, _, id) if id ~= nil and ns.IsPlain(id) then last[id] = nil end end
ns.Events:Register("QUEST_REMOVED", R, forget)
ns.Events:Register("QUEST_TURNED_IN", R, forget)

-- Step of the ring: empty only at nothing, full only when all is done.
function R.Step(share)
    if not share or share <= 0 then return 0 end
    if share >= 1 then return R.STEPS end
    return math.min(R.STEPS - 1, math.max(1, math.floor(share * R.STEPS + 0.5)))
end

-- `units` rounded to whole pixels of the monitor, so equal lines look equally thick everywhere.
local function thick(region, units)
    local px = Theme.PixelSize(region)
    return math.max(1, math.floor(units / px + 0.5)) * px
end

-- Textures of a row, made once with it.
function R.BuildProgress(r)
    r.sumLane = r:CreateTexture(nil, "BORDER")
    r.sumLane:SetTexture(Theme.bar)
    r.sumSpur = r:CreateTexture(nil, "ARTWORK")
    r.sumSpur:SetTexture(Theme.bar)
    r.disc = r:CreateTexture(nil, "BORDER")
    r.disc:SetTexture(R.DISC)
    r.disc:SetSize(R.NODE, R.NODE)
    r.disc:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 1)
    r.ring = r:CreateTexture(nil, "ARTWORK", nil, 0)   -- the empty ring
    r.fill = r:CreateTexture(nil, "ARTWORK", nil, 1)   -- the done part of it
    for _, t in ipairs({ r.ring, r.fill }) do
        t:SetSize(R.RING, R.RING)
        t:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
    end
end

-- The quest's track with its top at x, y; share nil hides it.
function R.Bar(r, share, selected, x, y, width)
    r.sumLane:SetShown(share ~= nil)
    r.sumSpur:SetShown(share ~= nil and share > 0)
    if not share then return end
    local lane, spur, h = r.sumLane, r.sumSpur, thick(r, R.BAR)
    lane:ClearAllPoints()
    lane:SetPoint("TOPLEFT", r, "TOPLEFT", x, y)
    lane:SetSize(width, h)
    local c, f = C.wellDeep, selected and C.gold or C.amber
    lane:SetVertexColor(c[1], c[2], c[3], c[4])
    spur:ClearAllPoints()
    spur:SetPoint("TOPLEFT", lane, "TOPLEFT")
    spur:SetSize(math.max(1, width * share), h)
    spur:SetVertexColor(f[1], f[2], f[3], 1)
end

-- Shows cell n of the ring pictures (4 by 4) on t.
local function cell(t, file, n)
    t:SetTexture(file)
    local col, row = (n - 1) % 4, math.floor((n - 1) / 4)
    t:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
end

-- The quest's node with its centre at y; y nil hides it. Ready: a green ring with a check.
function R.Node(r, y, share, selected, ready)
    r.nodeY = y
    r.disc:SetShown(y ~= nil)
    r.ring:SetShown(y ~= nil and not ready)
    local step = ready and R.STEPS + 1 or R.Step(share)
    r.step = step
    r.fill:SetShown(y ~= nil and step > 0)
    if not y then return end
    r.disc:ClearAllPoints()
    r.disc:SetPoint("CENTER", r, "TOPLEFT", R.NODE_X, y)
    -- On a large monitor the ring covers more than 40 pixels: the larger picture.
    local file = R.RINGS[R.RING / Theme.PixelSize(r) > 40 and 2 or 1]
    local e = selected and C.gold or C.dim
    cell(r.ring, file, R.STEPS)
    r.ring:SetVertexColor(e[1], e[2], e[3], 0.3)
    if step > 0 then
        local f = ready and C.pos or selected and C.gold or C.amber
        cell(r.fill, file, step)
        r.fill:SetVertexColor(f[1], f[2], f[3], 1)
    end
end

-- The thread: one line on `content`, behind the rows, from the first node to the last.
function R.Thread(content, on)
    local thread, seam = R.thread, R.seam
    local first, final
    for _, r in ipairs(on and R.rows or EMPTY) do
        if r:IsShown() and r.nodeY then
            first = first or r
            final = r
        end
    end
    on = first ~= final
    if not thread then
        if not on then return end
        seam = content:CreateTexture(nil, "BACKGROUND", nil, 0)
        thread = content:CreateTexture(nil, "BACKGROUND", nil, 1)
        seam:SetTexture(Theme.bar)
        seam:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 0.85)
        thread:SetTexture(Theme.bar)
        thread:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1)
        R.thread, R.seam = thread, seam
    end
    thread:SetShown(on)
    seam:SetShown(on)
    if not on then return end
    thread:ClearAllPoints()
    thread:SetPoint("TOP", first.disc, "CENTER", 0, 0)
    thread:SetPoint("BOTTOM", final.disc, "CENTER", 0, 0)
    seam:ClearAllPoints()
    seam:SetPoint("TOP", thread, "TOP", 0, 0)
    seam:SetPoint("BOTTOM", thread, "BOTTOM", 0, 0)
    thread:SetWidth(thick(content, 2))
    seam:SetWidth(thick(content, 2) + 2 * Theme.PixelSize(content))
end
