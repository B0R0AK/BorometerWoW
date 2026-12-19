local _, ns = ...
local L = ns.L

-- Info field: active and loot specialization; a click opens a menu to change them.
-- Not in combat: the game refuses the change there.
local F = ns.MinimapFields
local S = C_SpecializationInfo

local function plain(v, kind) return ns.IsPlain(v) and type(v) == kind end

-- The player's specializations { { index, id, name } } and the active index.
local function specs()
    local list = {}
    local n = type(GetNumSpecializations) == "function" and GetNumSpecializations() or 0
    if not plain(n, "number") then n = 0 end
    for i = 1, n do
        local id, name = S.GetSpecializationInfo(i)
        if plain(id, "number") and plain(name, "string") then list[#list + 1] = { index = i, id = id, name = name } end
    end
    local active = S.GetSpecialization()
    return list, plain(active, "number") and active or nil
end

-- Active and loot specialization (nil: follows the active one).
local function current()
    local list, active = specs()
    local mine, loot
    local lootID = type(GetLootSpecialization) == "function" and GetLootSpecialization() or 0
    if not plain(lootID, "number") then lootID = 0 end
    for _, s in ipairs(list) do
        if s.index == active then mine = s end
        if lootID ~= 0 and s.id == lootID then loot = s end
    end
    if loot and mine and loot.id == mine.id then loot = nil end
    return mine, loot, list
end

local function menu(def, owner)
    local MU = rawget(_G, "MenuUtil")
    if not (MU and MU.CreateContextMenu) then return end
    if InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return
    end
    local mine, loot, list = current()
    MU.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(L("Spezialisierung"))
        for _, s in ipairs(list) do
            local text = s.name
            if mine and s.id == mine.id then text = ("%s (%s)"):format(text, L("aktiv")) end
            root:CreateButton(text, function()
                if InCombatLockdown() or (mine and s.id == mine.id) then return end
                if type(S.SetSpecialization) == "function" then S.SetSpecialization(s.index) end
            end)
        end
        if type(SetLootSpecialization) ~= "function" then return end
        root:CreateTitle(L("Beute-Spezialisierung"))
        root:CreateButton(loot and L("Wie die aktive") or ("%s (%s)"):format(L("Wie die aktive"), L("aktiv")), function()
            SetLootSpecialization(0)
        end)
        for _, s in ipairs(list) do
            local text = s.name
            if loot and s.id == loot.id then text = ("%s (%s)"):format(text, L("aktiv")) end
            root:CreateButton(L("Beute: %s"):format(text), function() SetLootSpecialization(s.id) end)
        end
    end)
end

F.Register({
    key = "spec", label = "Spezialisierung",
    events = { "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_LOOT_SPEC_UPDATED", "PLAYER_ENTERING_WORLD",
        "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE" },
    available = function()
        return ns.Spec.Known() or (S ~= nil and S.GetSpecialization ~= nil and S.GetSpecializationInfo ~= nil)
    end,
    text = function()
        -- Forever: the leading talent tree; with a tie only the class.
        if ns.Spec.Known() then
            ns.Spec.Forget()  -- the field's events arrive before or after Spec's own; read fresh
            local tree = ns.Spec.Get()
            return tree and tree.name or (UnitClass("player"))
        end
        local mine, loot = current()
        if not mine then return nil end
        return loot and ("%s (%s)"):format(mine.name, loot.name) or mine.name
    end,
    tip = function(_, add)
        if ns.Spec.Known() then
            for _, tree in ipairs(ns.Spec.Trees()) do add(tree.name, tostring(tree.points)) end
            return
        end
        local mine, loot = current()
        if not mine then return end
        add(L("Aktiv"), mine.name)
        add(L("Beute"), loot and loot.name or L("Wie die aktive"))
    end,
    hint = "Klick: Spezialisierung oder Beute-Spezialisierung wechseln (nicht im Kampf)",
    click = function(def, _, owner)
        if ns.Spec.Known() then return end  -- Forever has no spec to switch to
        local b = owner or F.buttons[def.key]
        if b then menu(def, b) end
    end,
})
