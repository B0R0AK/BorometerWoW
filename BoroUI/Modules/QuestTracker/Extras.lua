local _, ns = ...

-- Shared parts of the sections without quests (achievements, recipes, collections, activities).
-- Their entries look like quest entries with q.extra and own objectives.
local X = {}
ns.QuestTrackerExtras = X
local D = ns.QuestTrackerData
local R = ns.QuestTrackerRows

D.EXTRAS = {}   -- { key, head, setting, list = fn(o) } in the order of the sections
X.EVENTS = {}   -- events after which a layout follows (registered by QuestTracker.lua)

local slot = 0

function X.Number(v) return type(v) == "number" and ns.IsPlain(v) and v or nil end
function X.Text(v) return type(v) == "string" and ns.IsPlain(v) and v ~= "" and v or nil end

function X.Section(key, head, setting, list)
    D.EXTRAS[#D.EXTRAS + 1] = { key = key, head = head, setting = setting, list = list }
end

function X.Kind(kind, def)
    R.kinds[kind] = def
    if def.refresh then D.RefreshKind[kind] = def.refresh end
end

function X.Events(...)
    for i = 1, select("#", ...) do X.EVENTS[#X.EVENTS + 1] = select(i, ...) end
end

-- An event that only matters while `cond()` is true.
X.COND = {}
function X.EventWhen(event, cond)
    X.Events(event)
    X.COND[event] = cond
end

-- Every event of the sections asks for a layout.
function X.Enable(request)
    for _, e in ipairs(X.EVENTS) do
        local cond = X.COND[e]
        ns.Events:Register(e, X, cond and function() if cond() then request() end end or request)
    end
    if ns.QuestTrackerKeystone then ns.QuestTrackerKeystone.Enable() end
end

-- Fills q as an entry without a quest.
function X.Fill(q, title, sub)
    q.extra, q.sub = true, sub
    local info = q.xinfo or {}
    q.xinfo = info
    info.title, info.level = title, 0
    q.info, q.level, q.order, q.index = info, 0, 0, nil
    q.objList = q.objList or {}
    q.objectives, q.nObj = q.objList, 0
    return q
end

-- Start behind the quests and tasks in the pool.
function X.Begin() slot = D.poolUsed or 0 end
function X.Entry(id, kind, title, sub)
    slot = slot + 1
    D.poolUsed = slot
    return X.Fill(D.Entry(slot, id, kind), title, sub)
end

-- One objective of q; returns its reused table.
function X.Objective(q, text, finished, have, need, count)
    local n = q.nObj + 1
    q.nObj = n
    local obj = q.objList[n]
    if not obj then
        obj = {}
        q.objList[n] = obj
    end
    obj.text, obj.finished, obj.count = text, finished == true, count
    obj.numFulfilled, obj.numRequired, obj.type, obj.percent = have, need, nil, nil
    return obj
end

-- Clears the objectives after the last one written.
function X.Done(q)
    for i = q.nObj + 1, #q.objList do q.objList[i] = nil end
    return q
end

function X.Trim(t, n)
    for i = n + 1, #t do t[i] = nil end
    return t
end

-- "3/8", or nil without numbers.
function X.Count(have, need)
    if have and need and need > 0 then return ("%d/%d"):format(have, need) end
    return nil
end

-- Puts a link into an open chat input; true when done.
function X.ChatLink(link)
    local CU = rawget(_G, "ChatFrameUtil")
    if not (IsShiftKeyDown() and type(CU) == "table" and type(CU.GetActiveWindow) == "function") then return false end
    if not CU.GetActiveWindow() or type(link) ~= "string" then return false end
    CU.InsertLink(link)
    return true
end
