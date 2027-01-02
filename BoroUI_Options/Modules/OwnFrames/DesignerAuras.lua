local ns = BoroUI_NS
local L = ns.L

-- More fields of an aura block on the stage: its filters one by one, order, count, larger own debuffs
-- and switches. The button "Mehr …" swaps the usual fields for this panel.
local OF = ns.OwnFramesModule
local D = OF.Designer
local Theme = ns.Theme
local C = Theme.color
local A = { open = false }
D.Auras = A

local KINDS = { debuffs = true, buffs = true }
local more, panel, parts

local function kind() return KINDS[D.Picked()] and D.Picked() or nil end
local function entry(make) return OF.AuraEntry(D.Current(), kind(), make) end
local function get(field) return function() return OF.AuraValue(entry(), kind(), field) end end
local function set(field) return function(v) entry(true)[field] = v end end
-- A switch that is on unless set to false.
local function isOn(field) return function() return OF.AuraValue(entry(), kind(), field) ~= false end end

-- Shows the button or the panel for the element picked now.
function A.Sync()
    if not more then return end
    local k = kind()
    if not k then A.open = false end
    more:SetShown(k ~= nil and not A.open)
    panel:SetShown(A.open)
    if not A.open then
        if D._inspector:IsShown() then D.Laid(D._flow.Layout()) end
        return
    end
    D._inspector:Hide()
    parts.head:SetText(L(k == "buffs" and "Mehr zu den Buffs" or "Mehr zu den Debuffs"))
    for _, part in ipairs(parts.debuffs) do part:SetShown(k == "debuffs") end
    parts.cancel:SetShown(k == "buffs" and D.Current() == "player")
    for key, list in pairs(parts.lists) do
        list:SetShown(key == k)
        if key == k then list:Refresh() end
    end
    for _, part in ipairs(parts.all) do part:Refresh() end
    D.Laid(parts.flow.Layout())
end

D.builders[#D.builders + 1] = function()
    local UI = ns.UI
    local inspector = D._inspector
    more = UI.Button(inspector, "Mehr …", 110, function()
        A.open = true
        A.Sync()
    end)
    D._timeRow[2] = { more, 198 }  -- beside "Restzeit"

    panel = D.Panel()
    local flow = ns.DesignKit.Flow(panel, 16, -14)
    local wide = inspector:GetWidth() - 32
    local head = UI.FieldHead(panel, "Mehr zu den Debuffs")
    flow.Row(36, { head })
    local back = UI.Button(panel, "Zurück", 90, function()
        A.open = false
        D._inspector:Show()
        A.Sync()
    end)
    flow.Row(36, { back })
    -- The filters one by one, each with a switch that takes it out of the block.
    local lists = {}
    for k in pairs(KINDS) do
        lists[k] = OF.AuraFilterPicker(panel, wide, k, function(make) return OF.AuraEntry(D.Current(), k, make) end, function()
            D.Apply()
            D.redraw()
        end)
        flow.Row(lists[k]:GetHeight() + 8, { lists[k] })
    end
    local function apply() D.Apply() end
    local sort = UI.Dropdown(panel, 200, OF.AURA_SORTS, function() return get("sort")() or "auto" end, set("sort"), apply)
    flow.Field("Reihenfolge", sort)
    local reverse = UI.Check(panel, wide, "Reihenfolge umkehren", function() return get("reverse")() and true or false end,
        set("reverse"), apply)
    flow.Row(34, { reverse })
    -- The count on its own: the last row may stay partly empty.
    local max = UI.Stepper(panel, get("max"), set("max"), 1, 200, 1, tostring, apply, { edit = true })
    flow.Field("Höchstens", max)
    local own = UI.Stepper(panel, function() return tonumber(get("ownSize")()) or 0 end,
        function(v) entry(true).ownSize = v > 0 and v or nil end, 0, 60, 1, OF.AuraOwnText, apply, { edit = true })
    local ownLabel = flow.Field("Eigene größer", own)
    local count = UI.Check(panel, wide, "Stapelzahl zeigen", isOn("count"), set("count"), apply)
    local swipe = UI.Check(panel, wide, "Abklingwischer zeigen", isOn("swipe"), set("swipe"), apply)
    local tip = UI.Check(panel, wide, "Tooltip auch im Kampf", isOn("tipCombat"), set("tipCombat"), apply)
    local cancel = UI.Check(panel, wide, "Rechtsklick entfernt den Buff", function() return get("cancel")() and true or false end,
        set("cancel"), apply)
    for _, c in ipairs({ count, swipe, tip, cancel }) do flow.Row(30, { c }) end
    local mouse = UI.Dropdown(panel, 200, OF.AURA_MOUSE, function() return get("mouse")() or "full" end, set("mouse"), apply)
    flow.Field("Maus", mouse)
    local note = flow.Text(C.dim, "hint", wide)
    note:SetText(L("„Eigene größer“ zeigt deine Debuffs zuerst und in dieser Größe; greift erst über der normalen Größe und nicht beim Filter „Von mir“. Die Höchstzahl gilt dann für beide Teile einzeln. Maus: „Nur Tooltip“ lässt Klicks auf das Fenster darunter durch; „Keine Maus“ auch Mouseover-Makros."))
    parts = { lists = lists, head = head, flow = flow, debuffs = { ownLabel, own }, cancel = cancel,
        all = { sort, reverse, max, own, count, swipe, tip, cancel, mouse } }
    A.more, A.panel, A.back, A.fields = more, panel, back, parts  -- tests
    A.sort, A.reverse, A.max, A.own, A.count, A.swipe, A.tip, A.cancel, A.mouse = sort, reverse, max, own, count, swipe, tip, cancel, mouse
    A.lists = lists
end

-- The stage redraws: follow.
local afterDraw = D.afterDraw
D.afterDraw = function()
    afterDraw()
    A.Sync()
end
