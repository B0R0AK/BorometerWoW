local _, ns = ...
local L = ns.L

-- More fields of an aura block in the unit frame designer: order, count, larger own debuffs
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
    if not A.open then return end
    D._inspector:Hide()
    parts.head:SetText(L(k == "buffs" and "Mehr zu den Buffs" or "Mehr zu den Debuffs"))
    for _, part in ipairs(parts.debuffs) do part:SetShown(k == "debuffs") end
    parts.cancel:SetShown(k == "buffs" and D.Current() == "player")
    for _, part in ipairs(parts.all) do part:Refresh() end
end

local function build()
    local UI = ns.UI
    local win = D._state()
    local inspector = D._inspector
    more = UI.Button(inspector, "Mehr …", 110, function()
        A.open = true
        A.Sync()
    end)
    more:SetPoint("TOPLEFT", 548, -168)

    panel = CreateFrame("Frame", nil, win)
    panel:SetPoint("TOPLEFT", inspector, "TOPLEFT", 0, 0)
    panel:SetSize(inspector:GetWidth(), inspector:GetHeight())
    local head = UI.FieldHead(panel, "Mehr zu den Debuffs")
    head:SetPoint("TOPLEFT", 0, 0)
    local back = UI.Button(panel, "Zurück", 90, function()
        A.open = false
        D._inspector:Show()
        A.Sync()
    end)
    back:SetPoint("TOPLEFT", 568, 0)
    local function label(text, x, y)
        local fs = Theme:Text(panel, nil, C.dim, "label")
        fs:SetPoint("TOPLEFT", x, y - 4)
        fs:SetText(L(text))
        return fs
    end
    local function apply() D.Apply() end
    label("Reihenfolge", 0, -34)
    local sort = UI.Dropdown(panel, 170, OF.AURA_SORTS, function() return get("sort")() or "auto" end, set("sort"), apply)
    sort:SetPoint("TOPLEFT", 100, -34)
    local reverse = UI.Check(panel, 220, "Reihenfolge umkehren", function() return get("reverse")() and true or false end,
        set("reverse"), apply)
    reverse:SetPoint("TOPLEFT", 290, -34)
    -- The count on its own: the last row may stay partly empty.
    label("Höchstens", 0, -70)
    local max = UI.Stepper(panel, get("max"), set("max"), 1, 200, 1, tostring, apply, { edit = true })
    max:SetPoint("TOPLEFT", 100, -70)
    local ownLabel = label("Eigene größer", 290, -70)
    local own = UI.Stepper(panel, function() return tonumber(get("ownSize")()) or 0 end,
        function(v) entry(true).ownSize = v > 0 and v or nil end, 0, 60, 1, OF.AuraOwnText, apply, { edit = true })
    own:SetPoint("TOPLEFT", 400, -70)
    local count = UI.Check(panel, 200, "Stapelzahl zeigen", isOn("count"), set("count"), apply)
    count:SetPoint("TOPLEFT", 0, -106)
    local swipe = UI.Check(panel, 220, "Abklingwischer zeigen", isOn("swipe"), set("swipe"), apply)
    swipe:SetPoint("TOPLEFT", 210, -106)
    local tip = UI.Check(panel, 210, "Tooltip auch im Kampf", isOn("tipCombat"), set("tipCombat"), apply)
    tip:SetPoint("TOPLEFT", 440, -106)
    local cancel = UI.Check(panel, 320, "Rechtsklick entfernt den Buff", function() return get("cancel")() and true or false end,
        set("cancel"), apply)
    cancel:SetPoint("TOPLEFT", 0, -138)
    label("Maus", 340, -138)
    local mouse = UI.Dropdown(panel, 250, OF.AURA_MOUSE, function() return get("mouse")() or "full" end, set("mouse"), apply)
    mouse:SetPoint("TOPLEFT", 400, -138)
    -- Filters taken out of the block: a click in the list hides one or brings it back.
    label("Ausblenden", 0, -174)
    local function hideChoices()
        local k, list = kind(), {}
        local set = OF.AuraHiddenSet(entry())
        for _, c in ipairs(k and OF.AURA_FILTERS[k] or {}) do
            if OF.AuraCanHide(k, c[1]) then
                list[#list + 1] = { c[1], set[c[1]] and L("%s (ausgeblendet)"):format(L(c[2])) or c[2] }
            end
        end
        return list
    end
    local hide = UI.Dropdown(panel, 250, hideChoices, function()
        local k, names = kind(), {}
        if not k then return "" end
        local labelOf = {}
        for _, c in ipairs(OF.AURA_FILTERS[k]) do labelOf[c[1]] = L(c[2]) end
        for _, name in ipairs(OF.AuraHiddenList(k, entry())) do names[#names + 1] = labelOf[name] end
        return #names > 0 and table.concat(names, ", ") or L("Nichts")
    end, function(name)
        local e = entry(true)
        OF.SetAuraHidden(kind(), e, name, not OF.AuraHiddenSet(e)[name])
    end, apply)
    hide:SetPoint("TOPLEFT", 100, -174)
    local hideHelp = Theme:Text(panel, nil, C.dimmer, "hint")
    hideHelp:SetPoint("TOPLEFT", 360, -170)
    hideHelp:SetWidth(inspector:GetWidth() - 360)
    hideHelp:SetJustifyH("LEFT")
    hideHelp:SetWordWrap(true)
    hideHelp:SetText(L(OF.AURA_HIDE_HELP))
    local note = Theme:Text(panel, nil, C.dim, "label")
    note:SetPoint("TOPLEFT", 0, -210)
    note:SetWidth(inspector:GetWidth())
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    note:SetText(L("„Eigene größer“ zeigt deine Debuffs zuerst und in dieser Größe; greift erst über der normalen Größe und nicht beim Filter „Von mir“. Die Höchstzahl gilt dann für beide Teile einzeln. Maus: „Nur Tooltip“ lässt Klicks auf das Fenster darunter durch; „Keine Maus“ auch Mouseover-Makros."))
    parts = { head = head, debuffs = { ownLabel, own }, cancel = cancel,
        all = { sort, reverse, max, own, count, swipe, tip, cancel, mouse, hide } }
    A.more, A.panel, A.back, A.fields = more, panel, back, parts  -- tests
    A.sort, A.reverse, A.max, A.own, A.count, A.swipe, A.tip, A.cancel, A.mouse = sort, reverse, max, own, count, swipe, tip, cancel, mouse
    A.hide = hide
end

-- The designer redraws: follow.
local afterDraw = D.afterDraw
D.afterDraw = function()
    afterDraw()
    A.Sync()
end
-- Built with the designer's window, on its first opening.
local open = D.Open
function D.Open(k)
    open(k)
    if not more and D._state() then build() end
    A.Sync()
end
