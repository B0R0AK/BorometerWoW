local _, ns = ...
local L = ns.L

-- Info field "Spezialisierung" (02.12.2026): the active specialization and, when it differs, the
-- loot specialization. A click opens Blizzard's context menu (MenuUtil) to change either one.
-- C_SpecializationInfo.SetSpecialization and SetLootSpecialization are plain functions for addons
-- (APIDocumentation of Retail 12.1.5 and Forever 1.60.1: neither IsProtectedFunction nor
-- HasRestrictions; Blizzard's own UI calls the same two); the game refuses a change of
-- specialization in combat, so the menu does not open there. A client or character without
-- specializations gets no field.
local F = ns.MinimapFields
local S = C_SpecializationInfo

local function plain(v, kind) return ns.IsPlain(v) and type(v) == kind end

-- The player's specializations: { { index, id, name } }, the active index.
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

-- The active one and the loot specialization (nil: follows the active one).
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
    events = { "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_LOOT_SPEC_UPDATED", "PLAYER_ENTERING_WORLD" },
    available = function() return S ~= nil and S.GetSpecialization ~= nil and S.GetSpecializationInfo ~= nil end,
    text = function()
        local mine, loot = current()
        if not mine then return nil end
        return loot and ("%s (%s)"):format(mine.name, loot.name) or mine.name
    end,
    tip = function(_, add)
        local mine, loot = current()
        if not mine then return end
        add(L("Aktiv"), mine.name)
        add(L("Beute"), loot and loot.name or L("Wie die aktive"))
    end,
    hint = "Klick: Spezialisierung oder Beute-Spezialisierung wechseln (nicht im Kampf)",
    click = function(def)
        local b = F.buttons[def.key]
        if b then menu(def, b) end
    end,
})
