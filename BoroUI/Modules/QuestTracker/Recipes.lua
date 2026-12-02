local _, ns = ...
local L = ns.L

-- Section "Rezepte" of BoroUI's quest tracker: the tracked recipes (C_TradeSkillUI.GetRecipesTracked,
-- first the normal ones, then the recrafts), read like Blizzard's ProfessionsRecipeTracker. The
-- objectives are the required reagent slots: a basic slot shows its reagent with "have/need" (all
-- qualities of the slot counted, bank, reagent bank and warband bank included, as
-- ItemUtil.GetCraftingReagentCount counts), a slot the player fills with a choice
-- (modifying, required) shows its slot text. A met slot is done (check, dimmed). Item names the
-- client has not loaded yet are asked for (C_Item.RequestLoadItemDataByID); ITEM_DATA_LOAD_RESULT
-- brings the next layout. Bags and currencies are followed only while a recipe shows.
--
-- Click: the recipe in the profession window (C_TradeSkillUI.OpenRecipe) when the profession is
-- learned, not a recraft and not in combat; otherwise the row is only shown. Blizzard's tracker
-- calls Professions.InspectRecipe for unlearned recipes: that is Blizzard's Lua in a load-on-demand
-- addon and stays out (taint). Menu: "Rezept öffnen" (same rule), "Nicht mehr verfolgen".
local X = ns.QuestTrackerExtras

local list = {}
local pending = false   -- an item name is still loading

local function available()
    local T = C_TradeSkillUI
    return T and T.GetRecipesTracked and T.GetRecipeSchematic and Enum and Enum.CraftingReagentType ~= nil
end

local function itemCount(id)
    if not (C_Item and C_Item.GetItemCount) then return nil end
    return X.Number(C_Item.GetItemCount(id, true, false, true, true))
end

local function reagentName(r)
    local item, currency = X.Number(r.itemID), X.Number(r.currencyID)
    if item then
        local name = C_Item and C_Item.GetItemNameByID and X.Text(C_Item.GetItemNameByID(item))
        if not name and C_Item and C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(item)
            pending = true
        end
        return name or L("Wird geladen …")
    elseif currency and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local info = C_CurrencyInfo.GetCurrencyInfo(currency)
        return type(info) == "table" and X.Text(info.name) or nil
    end
    return nil
end

local function owned(r)
    local item, currency = X.Number(r.itemID), X.Number(r.currencyID)
    if item then return itemCount(item) end
    if currency and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local info = C_CurrencyInfo.GetCurrencyInfo(currency)
        return type(info) == "table" and X.Number(info.quantity) or nil
    end
    return nil
end

local function slot(q, s)
    if s.required ~= true or type(s.reagents) ~= "table" then return end
    local T = Enum.CraftingReagentType
    if s.reagentType == T.Basic then
        local first = s.reagents[1]
        local name = type(first) == "table" and reagentName(first)
        if not name then return end
        local need = X.Number(s.quantityRequired)
        if type(s.variableQuantities) == "table" and #s.variableQuantities > 0 then need = nil end
        local have = 0
        for _, r in ipairs(s.reagents) do have = have + (owned(r) or 0) end
        local done = need and have >= need or false
        X.Objective(q, name, done, need and math.min(have, need) or nil, need, need and X.Count(have, need) or nil)
    elseif s.reagentType == T.Modifying then
        local text = type(s.slotInfo) == "table" and X.Text(s.slotInfo.slotText)
        if text then X.Objective(q, text, false) end
    end
end

local function fill(q)
    local id, recraft = q.id, q.sub == true
    local schematic = C_TradeSkillUI.GetRecipeSchematic(id, recraft)
    local name = type(schematic) == "table" and X.Text(schematic.name)
    if not name then return false end
    X.Fill(q, recraft and L("Umarbeiten: %s"):format(name) or name, recraft)
    -- Required modifying slots first, as Blizzard orders them.
    local slots = type(schematic.reagentSlotSchematics) == "table" and schematic.reagentSlotSchematics or {}
    for _, s in ipairs(slots) do
        if type(s) == "table" and s.reagentType == Enum.CraftingReagentType.Modifying then slot(q, s) end
    end
    for _, s in ipairs(slots) do
        if type(s) == "table" and s.reagentType ~= Enum.CraftingReagentType.Modifying then slot(q, s) end
    end
    return X.Done(q)
end

local function canOpen(row)
    local T = C_TradeSkillUI
    return row.sub ~= true and not InCombatLockdown() and T.OpenRecipe ~= nil and T.IsRecipeProfessionLearned ~= nil
        and T.IsRecipeProfessionLearned(row.questID) == true
end

local function open(row)
    if canOpen(row) then C_TradeSkillUI.OpenRecipe(row.questID) end
end

X.Kind("recipe", {
    hint = "Klick: Rezept öffnen (wenn der Beruf gelernt ist) · Rechtsklick: Menü",
    refresh = function(q) return available() and fill(q) or false end,
    click = function(row)
        local link = C_TradeSkillUI.GetRecipeLink and C_TradeSkillUI.GetRecipeLink(row.questID) or nil
        if not X.ChatLink(link) then open(row) end
    end,
    menu = function(root, row)
        if canOpen(row) then root:CreateButton(L("Rezept öffnen"), function() open(row) end) end
        if C_TradeSkillUI.SetRecipeTracked then
            root:CreateButton(L("Nicht mehr verfolgen"), function()
                C_TradeSkillUI.SetRecipeTracked(row.questID, false, row.sub == true)
            end)
        end
    end,
})

local function add(n, recraft)
    local ids = C_TradeSkillUI.GetRecipesTracked(recraft)
    for i = 1, type(ids) == "table" and #ids or 0 do
        local id = X.Number(ids[i])
        if id then
            local q = X.Entry(id, "recipe", "", recraft)
            if fill(q) then
                n = n + 1
                list[n] = q
            end
        end
    end
    return n
end

X.Section("recipes", "Rezepte", "showRecipes", function()
    pending = false
    if not available() then return X.Trim(list, 0) end
    return X.Trim(list, add(add(0, false), true))
end)

local function showing() return #list > 0 end
X.Events("TRACKED_RECIPE_UPDATE")
X.EventWhen("BAG_UPDATE_DELAYED", showing)
X.EventWhen("CURRENCY_DISPLAY_UPDATE", showing)
X.EventWhen("ITEM_DATA_LOAD_RESULT", function() return pending end)
