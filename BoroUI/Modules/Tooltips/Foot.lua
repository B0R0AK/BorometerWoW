local _, ns = ...

-- Where Blizzard's lines end and the added ones start, and BoroUI's own marks in a tooltip: hairlines
-- above added lines and a red strip behind "cannot equip". BoroUI cannot move or sort lines. The marks
-- need the tooltip skin: its hooks tell when a tooltip is emptied.
local Tips = ns.Tips
local plain = ns.IsPlain
local C = ns.Theme.color

local TF = {}
ns.TipsFoot = TF

local kits = setmetatable({}, { __mode = "k" })   -- tooltip -> its marks (hairlines 1 and 2, `bar`) and its plan
local plans = setmetatable({}, { __mode = "k" })  -- tooltip -> the lines that get a mark at the next look
TF._kits, TF._plans = kits, plans  -- tests

-- Hides the marks. They are remembered as "was shown" for a rebuild of the same content; forget: not even that.
local function hide(tooltip, forget)
    plans[tooltip] = nil
    local kit = kits[tooltip]
    if not kit then return end
    for _, mark in pairs(kit.marks) do
        if forget then mark.was = false elseif mark:IsShown() then mark.was = true end
        mark:Hide()
    end
    if forget then kit.id, kit.kind = nil, nil end
end

local function owner(tooltip)
    return tooltip ~= nil and (tooltip == rawget(_G, "GameTooltip") or tooltip == rawget(_G, "ItemRefTooltip"))
end
TF.Owner = owner
-- Has the tooltip BoroUI's skin? Only then lines are counted and marks are set.
function TF.Styled(tooltip)
    local skin = ns.TooltipSkin
    return skin ~= nil and skin.Styled ~= nil and skin.Styled(tooltip)
end
local function number(v) return plain(v) and type(v) == "number" end

local function kitOf(tooltip)
    kits[tooltip] = kits[tooltip] or { marks = {}, plan = {} }
    return kits[tooltip]
end
local function mark(tooltip, key)
    local marks = kitOf(tooltip).marks
    if not marks[key] then
        -- "BORDER" lies under the texts, "ARTWORK" beside them.
        local tex = tooltip:CreateTexture(nil, key == "bar" and "BORDER" or "ARTWORK")
        tex:SetTexture(ns.Theme.bar)
        local c = key == "bar" and C.neg or C.hairStrong
        tex:SetVertexColor(c[1], c[2], c[3], key == "bar" and 0.16 or c[4])
        marks[key] = tex
    end
    return marks[key]
end

-- One mark at its line: a hairline 1 px above it, or the strip behind it. Places are only read, never
-- set on Blizzard's lines; a secret place (hidden from addons in combat): no mark.
local function place(tooltip, plan, key, count, top)
    local index = plan[key]
    local line = index and count >= index and Tips.Font(tooltip, index)
    if not line then return end
    local lineTop, lineBottom = line:GetTop(), line:GetBottom()
    if not (number(lineTop) and number(lineBottom)) then return end
    local x = ns.TooltipSkin.Poster() and 10 or 1  -- "Plakat" has a coloured edge at the left
    local tex = mark(tooltip, key)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", tooltip, "TOPLEFT", x, lineTop - top + 1)
    tex:SetPoint("TOPRIGHT", tooltip, "TOPRIGHT", -x, lineTop - top + 1)
    tex:SetHeight(key == "bar" and lineTop - lineBottom + 2 or 1)
    tex:Show()
    kits[tooltip].id, kits[tooltip].kind = plan.id, plan.kind
end
local function look(tooltip)
    local plan = plans[tooltip]
    if not plan or not Tips.Usable(tooltip) then return end
    hide(tooltip, true)
    if not tooltip:IsShown() or tooltip:GetPrimaryTooltipData() ~= plan.primary then return end
    local count, top = Tips.NumLines(tooltip), tooltip:GetTop()
    if not count or not number(top) then return end
    place(tooltip, plan, 1, count, top)
    place(tooltip, plan, 2, count, top)
    place(tooltip, plan, "bar", count, top)
end

-- One look for all waiting tooltips, one frame after the build: the tooltip has its size and places then.
local waiting = false
local function lookAll()
    waiting = false
    for tooltip in pairs(plans) do Tips.Safe(look, tooltip) end
end
TF._look = lookAll  -- tests

-- first, second: the lines that get a hairline above them; bar: the line with the red strip (indices or nil).
function TF.Plan(tooltip, first, second, bar, data)
    if not Tips.On("foot") then first, second = nil, nil end
    if not (first or bar) or not TF.Styled(tooltip) or type(tooltip.GetPrimaryTooltipData) ~= "function" then
        return hide(tooltip, true)
    end
    local kit, id, kind = kitOf(tooltip), data.id, data.type
    id, kind = plain(id) and id or nil, plain(kind) and kind or nil
    -- Blizzard builds an open tooltip anew several times a second. The same content again: the marks
    -- show where they were until the look, so they do not blink.
    if id ~= nil and id == kit.id and kind == kit.kind then
        for _, m in pairs(kit.marks) do
            if m.was then m:Show() end
        end
    else
        hide(tooltip, true)
    end
    local plan = kit.plan
    plan[1], plan[2], plan.bar, plan.primary, plan.id, plan.kind = first, second, bar, tooltip:GetPrimaryTooltipData(), id, kind
    plans[tooltip] = plan
    if waiting then return end
    waiting = true
    ns.Scheduler:After(0, lookAll)
end

local TINY = -20  -- points under the text size: the smallest font, a line almost without height
-- Blizzard calls this before the handlers of single types: the lines so far are Blizzard's.
Tips.Handle("ALL", function(tooltip, data)
    if not Tips.Usable(tooltip) then return end
    local types, skin, kind = Enum and Enum.TooltipDataType, ns.TooltipSkin, data.type
    local item = owner(tooltip) and types and plain(kind) and kind == types.Item
    if item then Tips._dispatch("ItemBody", tooltip, data) end
    if not owner(tooltip) or not TF.Styled(tooltip) then
        -- A comparison tooltip, or no skin: only the red strip, when ItemHead.lua added its line in this build.
        local built = Tips.Built(tooltip)
        if built and built.bar then TF.Plan(tooltip, nil, nil, built.bar, data) end
        return
    end
    local b, count = Tips.Build(tooltip), Tips.NumLines(tooltip)
    if not count then return end
    -- A line of BoroUI's own before the other addons add theirs. ItemFoot.lua makes it their heading
    -- or the foot; unused it stays almost without height. Not in a tooltip of one line (an item not loaded yet).
    if item and Tips.On("quietOthers") and skin.CanFont(tooltip) and type(data.lines) == "table" and data.lines[2] ~= nil then
        tooltip:AddDoubleLine(" ", " ")
        b.slot = Tips.Mark(tooltip)
        Tips.Size(tooltip, b.slot, false, TINY)
        Tips.Size(tooltip, b.slot, true, TINY)
    end
    b.first = (b.slot or count) + 1
    TF.Plan(tooltip, b.first, nil, b.bar, data)
end)

-- The skin tells when a tooltip is hidden or emptied: the marks go with its lines.
local skin = ns.TooltipSkin
if skin then
    local reset = skin.OnReset
    skin.OnReset = function(tooltip)
        if reset then reset(tooltip) end
        hide(tooltip, true)
    end
    skin.OnClear = function(tooltip)
        hide(tooltip)
        Tips.Forget(tooltip)
    end
end
