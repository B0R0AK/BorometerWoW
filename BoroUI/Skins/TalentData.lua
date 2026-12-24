local _, ns = ...

-- Reads the talents shown in Forever's talent tab: the three trees, their points and the chosen talents.
-- Only reading calls of C_Traits, the same ones Blizzard's window uses; nothing here changes a talent.
-- The numbers include points that are set in the window but not applied yet.
local isWidget = ns.Skin.IsWidget
local IsPlain = ns.IsPlain  -- false for a "secret value" (data the game hides from addons in combat)

local D = {}
ns.TalentData = D

local model = { trees = {} }
local names = {}   -- entry of a node -> { name, spell }; these never change in a session
local spare = {}   -- row tables waiting for their next use
local groups, staged, treeOf = {}, {}, {}

local function num(v) return IsPlain(v) and type(v) == "number" and v or nil end
local function list(v) return type(v) == "table" and v or {} end

-- The config (one set of talents) and the tree the tab shows, asked from Blizzard's frame.
local function ids(t)
    local T = rawget(_G, "C_Traits")
    if type(T) ~= "table" or not isWidget(t) then return end
    if type(t.GetConfigID) ~= "function" or type(t.GetTalentTreeID) ~= "function" then return end
    local config, tree = num(t:GetConfigID()), num(t:GetTalentTreeID())
    if config and tree then return T, config, tree end
end

-- Trees with name and points spent, and the free points. nil when the client gives no talents.
function D.Summary(t)
    local T, config, tree = ids(t)
    if not T then return nil end
    local infos = T.GetGroupDisplayInfoByTreeID(tree)
    if type(infos) ~= "table" or #infos == 0 then return nil end
    wipe(groups)
    wipe(treeOf)
    local trees, n = model.trees, 0
    for _, info in ipairs(infos) do
        local id = num(info.groupID)
        if id then
            n = n + 1
            groups[n] = id
            local tr = trees[n] or { rows = {} }
            trees[n] = tr
            tr.group, tr.name, tr.spent, tr.count = id, info.displayName, 0, 0
            treeOf[id] = tr
        end
    end
    for i = n + 1, #trees do trees[i] = nil end
    for _, g in ipairs(list(T.GetGroupCurrencyInfo(config, groups))) do
        local tr = treeOf[num(g.traitNodeGroupID) or 0]
        local first = list(g.currencyInfos)[1]
        if tr and type(first) == "table" then tr.spent = num(first.spent) or 0 end
    end
    local spent = 0
    for i = 1, n do spent = spent + trees[i].spent end
    local first = list(T.GetTreeCurrencyInfo(config, tree, false))[1]
    model.free = type(first) == "table" and num(first.quantity) or nil
    model.spent, model.config, model.tree, model.api = spent, config, tree, T
    return model
end

-- Name and spell of a talent; nil while the client has not loaded the name.
local function talent(T, config, entry)
    local e = names[entry]
    if e then return e end
    local info = T.GetEntryInfo(config, entry)
    local def = type(info) == "table" and num(info.definitionID) and T.GetDefinitionInfo(info.definitionID)
    if type(def) ~= "table" then return nil end
    local spell, name = num(def.spellID), def.overrideName
    if not (IsPlain(name) and type(name) == "string" and name ~= "") then
        name = spell and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell) or nil
    end
    if not name then return nil end
    e = { name = name, spell = spell }
    names[entry] = e
    return e
end

local function byPlace(a, b)
    if a.y ~= b.y then return a.y < b.y end
    return a.x < b.x
end

-- Fills the chosen talents of every tree of a summary, in the order of the tree (top to bottom).
function D.Rows(m)
    local T, config = m.api, m.config
    for _, tr in ipairs(m.trees) do
        for i = #tr.rows, 1, -1 do
            spare[#spare + 1] = tr.rows[i]
            tr.rows[i] = nil
        end
    end
    -- Nodes with points that are set but not applied yet.
    wipe(staged)
    m.pending = false
    if type(T.GetStagedChanges) == "function" then
        for _, id in ipairs(list((T.GetStagedChanges(config)))) do
            if num(id) then staged[id] = true end
        end
    end
    for _, id in ipairs(list(T.GetTreeNodes(m.tree))) do
        local node = num(id) and T.GetNodeInfo(config, id)
        local rank = type(node) == "table" and num(node.ranksPurchased) or 0
        if rank > 0 then
            local tr
            for _, g in ipairs(list(node.groupIDs)) do
                tr = tr or treeOf[num(g) or 0]
            end
            local active = node.activeEntry
            local entry = type(active) == "table" and num(active.entryID) or num(list(node.entryIDs)[1])
            local info = tr and entry and talent(T, config, entry)
            if info then
                local row = table.remove(spare) or {}
                row.name, row.spell, row.rank, row.max = info.name, info.spell, rank, num(node.maxRanks) or rank
                row.x, row.y, row.pending = num(node.posX) or 0, num(node.posY) or 0, staged[id] == true
                tr.rows[#tr.rows + 1] = row
                if row.pending then m.pending = true end
            end
        end
    end
    for _, tr in ipairs(m.trees) do
        table.sort(tr.rows, byPlace)
        tr.count = #tr.rows
    end
    return m
end
