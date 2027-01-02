local ns = BoroUI_NS
local L = ns.L

-- The part of a flat page that does not scroll: title, switch, buttons, the picker of the window
-- and a preview, which so stays in sight; right of the rows the list "Auf dieser Seite".
local H = {}
ns.FlatHead = H
local Theme = ns.Theme
local C = Theme.color
local GAP, BUTTON_H = 6, 24
H.JUMP_W = 150
H.BANNER = 42  -- height of the title's head in the window style "Plakat"

-- A button that opens a menu. entries() gives { { value, "Name" }, ... }, pick(value, button) runs.
local function menu(parent, text, w, entries, pick)
    local b
    b = ns.UI.Dropdown(parent, w, entries, function() return nil end, function(v) pick(v, b) end)
    function b:Refresh() self.label:SetText(L(text)) end
    b.undoName = L(text)
    b:Refresh()
    return b
end

local function tooltip(b, title, text)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L(title))
        Theme:TipLine(GameTooltip, L(text), true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Closes the settings window.
function H.CloseSettings()
    local w = rawget(_G, "BorometerSettings")
    if w then w:Hide() end
end

-- A tile in the page that runs a slash command by a secure click (secure: the game trusts it even
-- where addon code may not act, here Blizzard's Edit Mode and settings windows).
function H.MacroTile(s, f, title, text, macro)
    local tile = ns.UI.ActionTile(f, 300, 52, title, text, function() ns.FlatHead.CloseSettings() end, { macro = macro })
    s.custom(tile, 60)
    s.search(title, tile, text)
    return tile
end
function H.EditMode(s, f, text) return H.MacroTile(s, f, "Edit Mode öffnen", text, _G.SLASH_EDITMODE1 or "/editmode") end

-- o.title; o.switch = { label, get, set, hint, reload }; o.buttons = { { id, "Text", width,
-- onClick, "Satz" } }; o.copy = { choices(), run(from) }; o.preview(head, f) gives a frame with
-- Fit(width), which returns its height, and, if it draws values, Paint(); o.reset = false: no button "Zurücksetzen …";
-- o.jump = false: no list "Auf dieser Seite".
-- o.second = { label, area, choices, get, set }: a second picker beside the first, only for one area.
-- s, f: the sheet of the page (FlatSheet.lua).
function H.Attach(s, f, o)
    local UI = ns.UI
    local head = CreateFrame("Frame", nil, ns.Settings.surface or UIParent)
    if ns.Settings.surface then head:SetFrameLevel(ns.Settings.surface:GetFrameLevel() + 4) end
    head:Hide()
    f.head = head
    head.side = o.jump == false and 0 or H.JUMP_W + 16  -- what the list "Auf dieser Seite" takes from the rows
    local title = Theme:Display(head, "section", C.text)
    Theme:SetRole(title, "section", C.text, Theme.fs.xl)
    title:SetPoint("TOPLEFT", 0, -12)
    title:SetText(Theme.Upper(L(o.title)))
    head.title = title
    if Theme:Poster() then
        title:ClearAllPoints()
        title:SetPoint("LEFT", head, "TOPLEFT", 0, -H.BANNER / 2)
        head.poster = Theme:OwnHead(head, ns.Settings.surface or head, H.BANNER, title)
    end

    if o.switch then
        local sw = o.switch
        local start = sw.get()
        local on = UI.Check(head, 34, sw.label, sw.get, sw.set, function()
            s.refresh()
            if sw.onChange then sw.onChange() end
        end)
        on.label:Hide()
        on.note:ClearAllPoints()
        on.note:SetPoint("LEFT", on.box, "RIGHT", 8, 0)
        on:SetPoint("LEFT", title, "RIGHT", 12, 0)
        on.Refresh0 = on.Refresh
        function on:Refresh() self:Refresh0(sw.reload and sw.get() ~= start and L("nach /reload") or nil) end
        tooltip(on, sw.label, sw.hint or "")
        s.watch(on)
        s.search(sw.label, on, sw.hint)
        f.switch, head.switch = on, on
    end

    -- Buttons, from the right.
    head.buttons = {}
    local list = {}
    for _, b in ipairs(o.buttons or {}) do
        local button = UI.Button(head, b[2], b[3], b[4])
        if b[5] then tooltip(button, b[2], b[5]) end
        s.search(b[2], button, b[5])
        head.buttons[b[1]] = button
        list[#list + 1] = button
    end
    if o.copy then
        head.copy = menu(head, "Kopieren von …", 110, o.copy.choices, o.copy.run)
        list[#list + 1] = head.copy
    end
    -- The whole page of the open window, or one section with changed values.
    if o.reset ~= false then head.reset = menu(head, "Zurücksetzen …", 112, function()
        local out = { { "all", "Alles auf dieser Seite" } }
        for _, sec in ipairs(f.sections) do
            if sec.exists and sec.changed > 0 then out[#out + 1] = { sec, sec.key } end
        end
        return out
    end, function(v, b) f.ResetRows(b, v ~= "all" and v or nil) end) end
    list[#list + 1] = head.reset
    if head.copy then s.search("Kopieren von …", head.copy) end
    for i = #list, 1, -1 do
        if i == #list then list[i]:SetPoint("TOPRIGHT", 0, -12)
        else list[i]:SetPoint("RIGHT", list[i + 1], "LEFT", -GAP, 0) end
    end

    -- The picker: chips, or a list in the small window.
    local names = {}
    for _, a in ipairs(f.areas) do names[#names + 1] = { a.key, a.label } end
    if #names > 1 then
        local function get() return f.area end
        head.chips = UI.Chips(head, 700, names, get, f.SetArea)
        head.pick = UI.Dropdown(head, 200, names, get, f.SetArea)
    end
    if o.second then
        local box = CreateFrame("Frame", nil, head)
        box:SetHeight(BUTTON_H)
        local cap = Theme:Text(box, nil, C.dim, "label")
        cap:SetPoint("LEFT", 0, 0)
        cap:SetText(L(o.second.label))
        local x = math.max(30, cap:GetStringWidth() or 0) + 10
        box.pick = UI.Dropdown(box, 190, o.second.choices, o.second.get, o.second.set, f.Reread)
        box.pick:SetPoint("LEFT", x, 0)
        box.pick.undoName = L(o.second.label)
        box:SetWidth(x + 190)
        s.watch(box.pick)
        head.second = box
    end
    if o.preview then head.preview = o.preview(head, f) end
    -- Small window: which section shows.
    head.part = UI.Dropdown(head, 200, function()
        local out = {}
        for _, sec in ipairs(f.sections) do if sec.exists then out[#out + 1] = { sec, sec.key } end end
        return out
    end, function() return f.smallSec end, function(sec) f.ShowSection(sec) end)

    -- "Auf dieser Seite" ---------------------------------------------------------------
    local jump = CreateFrame("Frame", nil, head)
    head.jump = jump
    local cap = Theme:Text(jump, Theme.fs.micro, C.dimmer, "labelBold")
    cap:SetPoint("TOPLEFT", 10, 0)
    cap:SetText(Theme.Upper(L("Auf dieser Seite")))
    local foot = Theme:Text(jump, nil, C.dimmer, "hint")
    foot:SetText(L("Zahl = geändert"))
    jump.rows = {}
    local function row(i)
        local b = jump.rows[i]
        if b then return b end
        b = CreateFrame("Button", nil, jump)
        b:SetSize(H.JUMP_W, 22)
        b:SetPoint("TOPLEFT", 0, -18 - (i - 1) * 23)
        if Theme:Poster() then  -- a gold stroke at its left
            b.on = b:CreateTexture(nil, "ARTWORK")
            b.on:SetTexture(Theme.bar)
            b.on:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
            b.on:SetSize(3, 12)
            b.on:SetPoint("LEFT", 2, 0)
        else
            b.on = Theme:Plate(b, { radius = Theme.radius.control, fill = C.tint, ring = false })
        end
        b.wash = Theme:Plate(b, { radius = Theme.radius.control, fill = C.tintSoft, ring = false, base = 1 })
        b.wash:SetShown(false)
        b.fs = Theme:Text(b, nil, C.inkSoft, "label")
        b.fs:SetPoint("LEFT", 10, 0)
        b.fs:SetWidth(H.JUMP_W - 40)
        b.fs:SetJustifyH("LEFT")
        b.fs:SetWordWrap(false)
        b.n = Theme:Text(b, nil, C.gold, "labelBold")
        b.n:SetPoint("RIGHT", -8, 0)
        b:SetScript("OnEnter", function(self) self.wash:SetShown(not self.active) end)
        b:SetScript("OnLeave", function(self) self.wash:SetShown(false) end)
        b:SetScript("OnClick", function(self) f.ShowSection(self.sec) end)
        jump.rows[i] = b
        return b
    end
    function jump:Paint()
        local here = f.marked or f.SectionAt(ns.Settings.Scroll())
        local n = 0
        for _, sec in ipairs(f.sections) do
            if sec.exists then
                n = n + 1
                local b = row(n)
                b.sec, b.active = sec, sec == here
                b.fs:SetText(sec.title)
                b.n:SetText(sec.changed > 0 and tostring(sec.changed) or "")
                b.on:SetShown(b.active)
                Theme:SetRole(b.fs, b.active and "labelBold" or "label", b.active and C.lite or C.inkSoft)
                b:Show()
            end
        end
        for i = n + 1, #jump.rows do jump.rows[i]:Hide() end
        foot:ClearAllPoints()
        foot:SetPoint("TOPLEFT", 10, -18 - n * 23 - 6)
        jump:SetSize(H.JUMP_W, 18 + n * 23 + 24)
        f.here = here
    end
    local function follow()
        jump:Paint()
        if head.part:IsShown() then head.part:Refresh() end
    end
    -- Values changed: the preview too. Scrolling changes none.
    local function paint()
        follow()
        if f.bench then f.bench.Follow() end
        if head.preview and head.preview.Paint then head.preview:Paint() end
    end
    f.onCount, f.onLayout, f.onScroll = paint, paint, follow
    local onArea = o.onArea
    f.onArea = function(key)
        if onArea then onArea(key) end
        if f.quiet then return end
        f.marked = nil
        if head.chips then head.chips:Refresh() head.pick:Refresh() end
        for _, b in ipairs(list) do if b.Refresh then b:Refresh() end end
        if (head.second or f.bench) and head:IsShown() then ns.Settings.Fit() end  -- they come and go with the pick
    end

    -- Places the parts for the width w (small: the strip); returns the height.
    -- tabsH: room under the title for the tabs of the page's family (FamilyTabs.lua).
    function head:Fit(w, small, tabsH)
        local stage = not small and f.bench and f.bench.On()  -- the picture of the page itself
        title:SetWidth(small and w or 0)  -- 0: as wide as its text
        for _, b in ipairs(list) do b:SetShown(not small) end
        head.part:SetShown(small)
        jump:SetShown(not small and not stage and head.side > 0)
        if head.preview then head.preview:SetShown(not small and not stage) end
        local y = -46 - tabsH
        if head.chips then
            head.chips:SetShown(not small)
            head.pick:SetShown(small)
            local pick = small and head.pick or head.chips
            pick:ClearAllPoints()
            pick:SetPoint("TOPLEFT", 0, y)
            if small then head.pick:SetWidth(w) end
            pick:Refresh()
            y = y - (pick:GetHeight() or 30) - 8
        end
        if head.second then
            local on = f.area == o.second.area
            head.second:SetShown(on)
            head.second:ClearAllPoints()
            if small then
                head.second:SetPoint("TOPLEFT", 0, y)
                if on then y = y - BUTTON_H - 8 end
            else head.second:SetPoint("LEFT", head.chips, "RIGHT", 20, 0) end
        end
        if small then
            head.part:ClearAllPoints()
            head.part:SetPoint("TOPLEFT", 0, y)
            head.part:SetWidth(w)
            head.part:Refresh()
            y = y - BUTTON_H - 6
        elseif head.preview and not stage then
            head.preview:ClearAllPoints()
            head.preview:SetPoint("TOPLEFT", 0, y)
            y = y - head.preview:Fit(w) - 8
        end
        jump:ClearAllPoints()
        jump:SetPoint("TOPRIGHT", head, "TOPRIGHT", 0, y - 4)
        head:SetSize(w, -y)
        return -y
    end
    return head
end
