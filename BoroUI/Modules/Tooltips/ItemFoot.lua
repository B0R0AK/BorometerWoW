local _, ns = ...

-- The end of an item's tooltip: the lines of other addons in one quiet colour under the heading
-- "Andere Addons", and BoroUI's own facts (item ID, owned) as one small line at the very end.
-- Runs after the other addons' handlers (Core.lua, "ItemLast"). Their texts and order stay; only the
-- base colour of a line is set, colour codes inside a text keep working.
local Tips = ns.Tips
local C = ns.Theme.color
local L = ns.L

-- One line's colours, and its size against the text.
local function side(tooltip, index, right, c, more)
    local fs = Tips.Font(tooltip, index, right)
    if fs then fs:SetTextColor(c[1], c[2], c[3]) end
    if more then Tips.Size(tooltip, index, right, more) end
end
local function ink(tooltip, index, left, right, more)
    if not index then return end
    side(tooltip, index, false, left, more)
    side(tooltip, index, true, right, more)
end

-- "Item ID 766" and "Owned 1 (Bank 2)": what there is to say, the ID first.
local function facts(tooltip, data)
    local id = ns.SpellIDs and ns.SpellIDs.ItemText(data)
    local owned = Tips.On("itemCount") and ns.TipsItem.Owner(tooltip) and ns.TipsItem.Owned(data.id)
    owned = owned and L("Im Besitz") .. " " .. owned
    if id then return id, owned end
    return owned
end

Tips.Handle("ItemLast", function(tooltip, data)
    if not Tips.Usable(tooltip) or type(tooltip.AddDoubleLine) ~= "function" then return end
    local d = C.dimmer
    local styled = ns.TipsFoot.Owner(tooltip) and ns.TipsFoot.Styled(tooltip)
    local b, count = styled and Tips.Build(tooltip), styled and Tips.NumLines(tooltip)
    if not count then
        -- Any other tooltip (a comparison, a reward), no skin, or a line count Lua may not read: the facts
        -- as one line, nothing of the tooltip is read.
        local left, right = facts(tooltip, data)
        if left then
            tooltip:AddDoubleLine(left, right or " ", d[1], d[2], d[3], d[1], d[2], d[3])
            Tips.Value(tooltip)
        end
        return
    end
    -- Whatever follows Blizzard's lines and is not BoroUI's was added by another addon.
    local others = false
    if b.first and Tips.On("quietOthers") then
        for i = b.first, count do
            if not b.own[i] then
                others = true
                ink(tooltip, i, C.dim, C.inkSoft)
            end
        end
    end
    local left, right = facts(tooltip, data)
    local first, second
    local slot = b.slot and Tips.Font(tooltip, b.slot)
    if slot and others then
        slot:SetText(L("Andere Addons"))
        ink(tooltip, b.slot, d, d, -2)
        first = b.slot
    elseif slot and left then
        -- No other addon wrote: the waiting line is the foot.
        slot:SetText(left)
        local fs = right and Tips.Font(tooltip, b.slot, true)
        if fs then fs:SetText(right) end
        ink(tooltip, b.slot, d, d, -1)
        first, left = b.slot, nil
    elseif not slot and b.first and (left or count >= b.first) then
        first = b.first
    end
    if left then
        tooltip:AddDoubleLine(left, right or " ", d[1], d[2], d[3], d[1], d[2], d[3])
        local index = Tips.Mark(tooltip)
        ink(tooltip, index, d, d, -1)
        if index ~= first then second = index end
    end
    ns.TipsFoot.Plan(tooltip, first, second, b.bar, data)
end)
