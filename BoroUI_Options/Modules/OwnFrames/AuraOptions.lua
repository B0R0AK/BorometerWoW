local ns = BoroUI_NS
local L = ns.L

-- Choosing the filters of an aura block (on the stage: Designer.lua, DesignerAuras.lua), and what all aura
-- blocks of group, raid and bosses share (on the page "Gruppe und Raid").
local OF = ns.OwnFramesModule

-- The filters of one aura kind as a list: a switch per filter with its sentence as tooltip, and a
-- line that says what shows now. entry(make): the aura entry.
-- Beside each filter a second switch "Ausblenden": its auras stay out of the whole block.
local ROW_H, HIDE_W = 26, 120
OF.AURA_HIDE_HELP = "„Ausblenden“ nimmt die Auren eines Filters aus dem ganzen Block, egal was sonst gezeigt wird."
local NO_HIDE = "Blizzard kann diesen Filter nicht umkehren, deshalb lässt er sich nicht ausblenden."

-- Stores one filter as hidden or not; a hidden filter is not shown as well.
function OF.SetAuraHidden(kind, e, name, on)
    local set, hide = OF.AuraFilterSet(kind, e), OF.AuraHiddenSet(e)
    set[name], hide[name] = nil, on or nil
    if not next(set) then set = { all = true } end
    OF.SetAuraFilters(kind, e, set, hide)
end
-- "A + B without C": what an entry shows, in the words of the list.
function OF.AuraShownText(kind, e)
    local labelOf, names, out = {}, {}, {}
    for _, choice in ipairs(OF.AURA_FILTERS[kind]) do labelOf[choice[1]] = L(choice[2]) end
    for _, name in ipairs(OF.AuraFilterList(kind, e)) do names[#names + 1] = labelOf[name] end
    for _, name in ipairs(OF.AuraHiddenList(kind, e)) do
        if OF.AuraCanHide(kind, name) then out[#out + 1] = labelOf[name] end
    end
    local text = table.concat(names, " + ")
    if #out > 0 then text = L("%s ohne %s"):format(text, table.concat(out, ", ")) end
    return text
end
-- The suggestions as one choice. A value is the filters in one word ("mine,boss"); a selection of
-- the player's own is one more step, named by what it shows.
local function filterWord(kind, e)
    local word = table.concat(OF.AuraFilterList(kind, e), ",")
    local out = table.concat(OF.AuraHiddenList(kind, e), ",")
    return out ~= "" and word .. "|" .. out or word
end
local function filterSet(text)
    local set = {}
    for name in text:gmatch("[^,]+") do set[name] = true end
    return set
end
-- presets(): the suggestions, as in OF.AURA_PRESETS.
OF.BOSS_PRESETS = { { "Nur meine", { "own" } }, { "Alles", { "all" } } }
function OF.AuraPresetPicker(parent, kind, entry, apply, presets)
    return ns.UI.Dropdown(parent, 168, function()
        local out, now, known = {}, filterWord(kind, entry()), false
        for i, p in ipairs(presets and presets() or OF.AURA_PRESETS[kind]) do
            local e = {}
            OF.SetAuraFilters(kind, e, filterSet(table.concat(p[2], ",")), {})
            out[i] = { filterWord(kind, e), p[1] }
            known = known or out[i][1] == now
        end
        if not known then out[#out + 1] = { now, OF.AuraShownText(kind, entry()) } end
        return out
    end, function() return filterWord(kind, entry()) end, function(v)
        local show, out = v:match("^([^|]*)|?(.*)$")
        OF.SetAuraFilters(kind, entry(true), filterSet(show), filterSet(out))
    end, apply)
end
function OF.AuraFilterPicker(parent, width, kind, entry, apply)
    local UI, Theme, C = ns.UI, ns.Theme, ns.Theme.color
    local filters, help = OF.AURA_FILTERS[kind], OF.AURA_FILTER_HELP[kind]
    local labelOf = {}
    for _, choice in ipairs(filters) do labelOf[choice[1]] = L(choice[2]) end
    local box = CreateFrame("Frame", nil, parent)
    box.minWidth = 300
    local function store(set, hide)
        OF.SetAuraFilters(kind, entry(true), set, hide)
        apply()
    end
    local y = 0
    -- What shows now, in the words of the list.
    local now = Theme:Text(box, nil, C.text, "label")
    now:SetPoint("TOPLEFT", 0, y - 2)
    now:SetWidth(width)
    now:SetJustifyH("LEFT")
    now:SetWordWrap(false)
    box.now = now
    y = y - 26
    box.rows = {}
    for _, choice in ipairs(filters) do
        local name = choice[1]
        local row = UI.Check(box, name == "all" and width or width - HIDE_W - 8, choice[2], function() return OF.AuraFilterSet(kind, entry())[name] == true end,
            function(on)
                -- "Alle" stands alone; the last filter switched off leaves "Alle".
                local set = name == "all" and {} or OF.AuraFilterSet(kind, entry())
                set.all = nil
                set[name] = on or nil
                if name == "all" or not next(set) then set = { all = true } end
                store(set)
            end)
        row:SetPoint("TOPLEFT", 0, y)
        row.help, row.key, row.german = L(help[name]), name, choice[2]
        row:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
            GameTooltip:SetText(L(choice[2]))
            Theme:TipLine(GameTooltip, self.help, true)
            GameTooltip:Show()
        end)
        row:HookScript("OnLeave", function() GameTooltip:Hide() end)
        box.rows[#box.rows + 1] = row
        if name ~= "all" then
            local hide = UI.Check(box, HIDE_W, "Ausblenden", function() return OF.AuraHiddenSet(entry())[name] == true end,
                function(on)
                    if OF.AuraCanHide(kind, name) then OF.SetAuraHidden(kind, entry(true), name, on) end
                end, apply)
            hide:SetPoint("TOPRIGHT", 0, y)
            hide.undoLabel = function() return L(choice[2]) .. ": " .. L("Ausblenden") end
            -- A filter the game cannot turn around: dimmed, the reason on hover.
            hide:HookScript("OnEnter", function(self)
                if OF.AuraCanHide(kind, name) then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(L("Ausblenden"))
                Theme:TipLine(GameTooltip, L(NO_HIDE), true)
                GameTooltip:Show()
            end)
            hide:HookScript("OnLeave", function() GameTooltip:Hide() end)
            row.hide = hide
        end
        y = y - ROW_H
    end
    local hideHelp = Theme:Text(box, nil, C.dimmer, "hint")
    hideHelp:SetPoint("TOPLEFT", 0, y - 2)
    hideHelp:SetWidth(width)
    hideHelp:SetJustifyH("LEFT")
    hideHelp:SetWordWrap(true)
    hideHelp:SetText(L(OF.AURA_HIDE_HELP))
    y = y - 34
    box:SetSize(width, -y)
    function box:FitWidth(w)
        w = math.min(w, width)
        self:SetWidth(w)
        now:SetWidth(w)
        hideHelp:SetWidth(w)
        for _, row in ipairs(self.rows) do row:SetWidth(row.hide and w - HIDE_W - 8 or w) end
    end
    -- The mouse stays on a dimmed "Ausblenden": its tooltip says why.
    local function paintHide(row, on)
        if not row.hide then return end
        local can = OF.AuraCanHide(kind, row.key)
        row.hide:SetEnabled(on and can)
        if on and not can then row.hide:EnableMouse(true) end
    end
    local enabled = true
    function box:SetEnabled(on)
        enabled = on ~= false
        for _, row in ipairs(self.rows) do
            row:SetEnabled(on)
            paintHide(row, enabled)
        end
    end
    function box:Refresh()
        local set = OF.AuraFilterSet(kind, entry())
        for _, row in ipairs(self.rows) do
            -- A filter that a bigger ticked one holds adds nothing: say so beside it.
            local inside
            for big, small in pairs(OF.AURA_HOLDS[kind]) do
                if set[big] and set[row.key] and small[row.key] then inside = labelOf[big] end
            end
            row:Refresh(inside and L("steckt schon in „%s“"):format(inside) or nil)
            if row.hide then
                row.hide:Refresh()
                paintHide(row, enabled)
            end
        end
        now:SetText(L("Gezeigt wird: %s"):format(OF.AuraShownText(kind, entry())))
    end
    return box
end

-- The settings with aura blocks: group, raid tiers, bosses.
function OF.AuraBlockKeys()
    local keys = { "party" }
    for _, t in ipairs(OF.Raid and OF.Raid.Tiers() or {}) do keys[#keys + 1] = t.id end
    keys[#keys + 1] = "boss"
    return keys
end

-- Every aura block of the group, the raid tiers and the bosses: fn(entry, kind).
local function eachBlock(fn)
    for _, key in ipairs(OF.AuraBlockKeys()) do
        for _, el in ipairs(OF.AURA_ELEMENTS) do
            local e = OF.AuraEntry(key, el.key)
            if e then fn(e, el.key) end
        end
    end
end
-- Reads the first block, writes into all of them.
function OF.SharedAura(field, default)
    return function()
        local v
        eachBlock(function(e, kind) if v == nil then v = OF.AuraValue(e, kind, field) or default end end)
        if v == nil then return default end
        return v
    end, function(v) eachBlock(function(e) e[field] = v end) end
end

-- What is the same on every aura block, on the page "Gruppe und Raid".
function OF.BuildSharedAuras(s, f)
    local UI = ns.UI
    local function apply()
        OF:ApplyChanged()
        s.refresh()
    end
    local get, set = OF.SharedAura("time", false)
    OF.sharedAuraRow = s.check("Restzeit auf den Symbolen", get, set, apply)
    s.note("Ein Klick hier setzt den Wert in allen Blöcken. Einen einzelnen Block stellst du im Bild anders ein: anklicken.")
    s.row("Form der Aura-Symbole", UI.SwatchPick(f, "plan", ns.ActionButtonSkin.SHAPES,
        function() return ns.Config:Get("ownframes").auraShape end, function(v) ns.Config:Get("ownframes").auraShape = v end, apply, UI.PLANS.slots))
    s.note("Gilt für alle Aura-Blöcke der Einheitenfenster, auch Spieler, Ziel und Fokus. Blizzards Aura-Reihe unter Ziel und Fokus und private Auren bleiben eckig.")
    s.fine()
    get, set = OF.SharedAura("sort", "auto")
    s.row("Reihenfolge der Auren", UI.Choice(f, OF.AURA_SORTS, get, set, apply))
    get, set = OF.SharedAura("mouse", "full")
    s.row("Maus auf den Symbolen", UI.Choice(f, OF.AURA_MOUSE, get, set, apply))
    s.note("Maus auf den Symbolen: „Nur Tooltip“ lässt Klicks auf das Fenster darunter durch. „Keine Maus“ lässt auch Mouseover-Makros durch, zeigt aber keinen Tooltip.")
    s.fineEnd()
end
