local _, ns = ...
local L = ns.L

-- Settings page "Übersicht": the plan of the player's own screen fills the page. A click on a
-- part opens a small card at the part (settings, designer, move), a double click opens its
-- settings. Above the plan: the profile and what waits. Under it: three buttons, then the filter.
local P = {}
ns.OverviewPage = P
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

local MIN_W, MIN_H, MAX_PLAN_H, ROW_H = 20, 14, 420, 30
local PLAN_TOP, TILE_H, CARD_W, CARD_H = 44, 30, 310, 92

-- Group frames stand on screen even when nobody is in them: these tell when they are empty.
local EMPTY = {
    { "^Unit_raid", function() return not IsInRaid() end },
    { "^Unit_party$", function() return not IsInGroup() or IsInRaid() end },
    { "^Unit_boss$", function() return not UnitExists("boss1") end },
}
local function onScreen(id, f)
    if not f:IsVisible() then return false end
    for _, e in ipairs(EMPTY) do
        if id:find(e[1]) and e[2]() then return false end
    end
    return true
end

-- Action bars that touch become one element ("Leisten 1–3"): stacked bars are too thin on the
-- plan for a name each. `bars` holds the bar elements of P.Rects; the others are dropped from `out`.
local function joinBars(out, bars)
    local GAP = 0.004  -- closer than this share of the screen counts as touching
    local function touch(a, b)
        return a.shown == b.shown and a.x < b.x + b.w + GAP and b.x < a.x + a.w + GAP
            and a.y < b.y + b.h + GAP and b.y < a.y + a.h + GAP
    end
    local joined = true
    while joined do
        joined = false
        for i = 1, #bars do
            for j = #bars, i + 1, -1 do
                local a, b = bars[i], bars[j]
                if touch(a, b) then
                    local x1, y1 = math.max(a.x + a.w, b.x + b.w), math.max(a.y + a.h, b.y + b.h)
                    a.x, a.y = math.min(a.x, b.x), math.min(a.y, b.y)
                    a.w, a.h = x1 - a.x, y1 - a.y
                    for _, n in ipairs(b.bars) do table.insert(a.bars, n) end
                    table.remove(bars, j)
                    b.gone, joined = true, true
                end
            end
        end
    end
    for i = #out, 1, -1 do if out[i].gone then table.remove(out, i) end end
    for _, r in ipairs(bars) do
        if #r.bars > 1 then
            table.sort(r.bars)
            -- "1–3" for a run without a gap, else "1, 3, 6".
            local run = r.bars[#r.bars] - r.bars[1] == #r.bars - 1
            r.label = L("Leisten %s"):format(run and (r.bars[1] .. "–" .. r.bars[#r.bars]) or table.concat(r.bars, ", "))
        end
    end
end

-- Every element as shares of the screen: { id, label, key, x, y, w, h, shown }, x and y from the
-- top left; key is its settings page. The raid groups are one element.
function P.Rects()
    local out, raid, bars = {}, nil, {}
    local sw, sh, us = UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale()
    if not (sw and sh and us and sw > 0 and sh > 0 and us > 0) then return out end
    ns.Mover.Each(function(id, entry)
        -- A bar that is switched off in the game's options is left out.
        local bar = tonumber(id:match("^ActionBar(%d+)$"))
        if bar and not ns.ActionBarsModule.BarShown(bar) then return end
        local f = entry.frame
        local left, bottom, w, h, fs = f:GetLeft(), f:GetBottom(), f:GetWidth(), f:GetHeight(), f:GetEffectiveScale()
        -- A frame without a place answers nil; a secret value (hidden from addons in combat) cannot be used.
        for _, v in ipairs({ left or false, bottom or false, w or false, h or false, fs or false }) do
            if not ns.IsPlain(v) or v == false then return end
        end
        if w <= 0 or h <= 0 then return end
        local k = fs / us
        local r = { id = id, label = entry.label, key = ns.Mover.PageOf(id), x = left * k / sw,
            y = 1 - (bottom + h) * k / sh, w = w * k / sw, h = h * k / sh, shown = onScreen(id, f) }
        if bar then r.bars = { bar } bars[#bars + 1] = r end
        if not id:find("^Unit_raid") then
            out[#out + 1] = r
        elseif not raid then
            raid, r.label = r, "Raid"
            out[#out + 1] = r
        else
            -- The box around both.
            local x1, y1 = math.max(raid.x + raid.w, r.x + r.w), math.max(raid.y + raid.h, r.y + r.h)
            raid.x, raid.y = math.min(raid.x, r.x), math.min(raid.y, r.y)
            raid.w, raid.h, raid.shown = x1 - raid.x, y1 - raid.y, raid.shown or r.shown
        end
    end)
    joinBars(out, bars)
    -- Hidden ones come first, then the biggest, so shown and small ones lie on top.
    table.sort(out, function(a, b)
        if a.shown ~= b.shown then return b.shown end
        local aa, ab = a.w * a.h, b.w * b.h
        if aa ~= ab then return aa > ab end
        return a.id < b.id
    end)
    return out
end

P.away = false   -- also draw what is not on screen now (until the next reload)
P.filter = "all" -- the group of the sidebar whose elements stand out on the plan
P.picked = nil   -- id of the picked element

-- Two words with a dot between; one alone when the other is missing.
local function both(a, b)
    if a and b then return a .. " · " .. b end
    return a or b or ""
end

-- What waits for the player: { text, sub, button, onClick, hot }.
function P.Notices()
    local St, out = ns.Settings, {}
    local look, mods = ns.LookPage, ns.ModulesPage
    if St.TogglePending() or (look and look.Pending()) or (mods and mods.Pending()) then
        out[#out + 1] = { L("Änderungen warten auf /reload"), L("Aussehen oder Module"), "Neu laden", ReloadUI, true }
    end
    for _, p in ipairs(St.PAGES) do
        local reason, addon = nil, nil
        if not p.header then reason, addon = St.GateReason(p) end
        if reason == "addon" then
            out[#out + 1] = { L("%s steht zurück"):format(L(p[2])), L("%s übernimmt"):format(St.AddonTitle(addon)),
                "Öffnen", function() St:Open(p[1]) end }
        end
    end
    local D = ns.DetailsProfile
    if D and C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Details") and not D.Exists() then
        out[#out + 1] = { L("Details hat kein Profil „%s“"):format(D.Name()), L("passend zum Farbthema"),
            "Öffnen", function() St:Open("meter") end }
    end
    return out
end

local function line(owner)
    local t = owner:CreateTexture(nil, "ARTWORK")
    t:SetTexture(Theme.bar)
    t:SetVertexColor(C.hair[1], C.hair[2], C.hair[3], C.hair[4] or 1)
    Theme:PixelLine(t, true)
    return t
end

-- Opens the settings of an element.
function P.Open(r)
    if r and r.key then ns.Settings:Open(r.key, ns.Settings.AreaOf(r.key, r.id)) end
end

-- The designer of an element, where it has one.
function P.DesignerOf(id)
    local unit = id:match("^Unit_(.+)$")
    if unit and unit ~= "classpower" then return function() ns.OwnFramesPage.OpenDesigner(unit) end end
    local cast = id:match("^CastBar_(.+)$")
    if cast and ns.CastDesigner then return function() ns.CastDesigner.Open(cast) end end
end

-- Sidebar group of a page key: "Fenster und Leisten", "Karte und Quests", ...
local function groupOf(key)
    for _, g in ipairs(ns.Settings.GROUPS) do
        for _, p in ipairs(g.pages) do if p[1] == key then return g.name end end
    end
end

-- A small switch; get() tells its state, a click calls set(not state).
local function newSwitch(parent, get, set)
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(26, 14)
    Theme:Plate(t, { radius = R.control, fill = C.wellDeep, ring = C.ctlEdge, keepRing = true })
    local knob = t:CreateTexture(nil, "OVERLAY")
    knob:SetTexture(Theme.bar)
    knob:SetSize(10, 8)
    function t:Paint()
        local on = get() and true or false
        local c = on and C.gold or C.dimmer
        knob:ClearAllPoints()
        knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
        knob:SetVertexColor(c[1], c[2], c[3], 1)
        self.on = on
    end
    t:SetScript("OnClick", function() ns.UI.Edit(t, function() set(not get()) end) end)
    return t
end

-- One element on the plan; its name stands inside when it fits.
local function newPiece(plan, mark, pick)
    local b = CreateFrame("Button", nil, plan)
    Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift3, ring = C.ctlEdge, keepRing = true })
    b.pick = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true, base = 1 })
    b.pick:SetShown(false)
    b.text = Theme:Text(b, Theme.fs.micro, C.inkSoft, "labelBold")
    b.text:SetPoint("CENTER")
    b:SetScript("OnEnter", function() mark(b.rect) end)
    b:SetScript("OnLeave", function() mark(nil) end)
    b:SetScript("OnClick", function() pick(b.rect) end)
    b:SetScript("OnDoubleClick", function() P.Open(b.rect) end)
    return b
end

-- One notice: a mark, a sentence, a quiet second sentence, a button.
local function newRow(parent, width)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, ROW_H)
    local top = line(row)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    row.mark = row:CreateTexture(nil, "ARTWORK")
    row.mark:SetTexture(Theme.bar)
    row.mark:SetSize(2, 14)
    row.mark:SetPoint("LEFT", 0, 0)
    row.text = Theme:Text(row, nil, C.text, "labelBold")
    row.text:SetPoint("LEFT", 12, 0)
    row.sub = Theme:Text(row, nil, C.dimmer, "hint")
    row.sub:SetPoint("LEFT", row.text, "RIGHT", 10, 0)
    row.button = ns.UI.Button(row, "", 110, function() if row.onClick then row.onClick() end end)
    row.button:SetPoint("RIGHT", 0, 0)
    return row
end

function P.Build()
    local Settings, UI = ns.Settings, ns.UI
    local width = Settings.PAGE_W
    local s, f = Settings.Sheet(width)
    local refresh = function() f:Refresh() end

    -- Head: the profile of this character (another one is used after a reload) and a line of state.
    local Cfg = ns.Config
    local profileHead = Theme:Text(f, nil, C.dimmer, "hint")
    profileHead:SetPoint("TOPLEFT", 0, -10)
    profileHead:SetText(L("Profil"))
    local profile = UI.Dropdown(f, 150, function()
        local out = {}
        for _, n in ipairs(Cfg:ProfileList()) do out[#out + 1] = { n, n } end
        return out
    end, function() return Cfg:ProfileName() end, function(n)
        if n ~= Cfg:ProfileName() and Cfg:UseProfile(n) then
            UI.AskReload("Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden.")
        end
    end, refresh)
    profile:SetPoint("TOPLEFT", 48, -4)
    local theme = Theme:Text(f, nil, C.dimmer, "hint")
    theme:SetPoint("TOPLEFT", 212, -10)
    theme:SetJustifyH("LEFT")
    if theme.SetWordWrap then theme:SetWordWrap(false) end

    -- What waits stands at the right of the head, only while something waits.
    local notice = CreateFrame("Frame", nil, f)
    notice:SetHeight(28)
    notice:SetPoint("TOPRIGHT", 0, -2)
    Theme:Plate(notice, { radius = R.nest, fill = C.tint, ring = false })
    notice.dot = notice:CreateTexture(nil, "ARTWORK")
    notice.dot:SetTexture(Theme.bar)
    notice.dot:SetSize(6, 6)
    notice.dot:SetPoint("LEFT", 10, 0)
    notice.dot:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
    notice.text = Theme:Text(notice, nil, C.text, "label")
    notice.text:SetPoint("LEFT", 24, 0)
    notice.button = UI.Button(notice, "", 96, function() if notice.onClick then notice.onClick() end end)
    notice.button:SetPoint("RIGHT", -2, 0)

    -- The plan: the screen in its shape, a faint cross through its middle.
    local OF = ns.OwnFramesModule
    local plan = CreateFrame("Frame", nil, f)
    Theme:Plate(plan, { radius = R.nest, fill = C.wellDeep, ring = false })
    for _, across in ipairs({ true, false }) do
        local t = plan:CreateTexture(nil, "BACKGROUND", nil, 1)
        t:SetTexture(Theme.bar)
        t:SetVertexColor(C.hair[1], C.hair[2], C.hair[3], 0.16)
        Theme:PixelLine(t, across)
        if across then
            t:SetPoint("LEFT", 6, 0)
            t:SetPoint("RIGHT", -6, 0)
        else
            t:SetPoint("TOP", 0, -6)
            t:SetPoint("BOTTOM", 0, 6)
        end
    end

    -- Under the plan: one hot button, two quiet ones, the filter by group.
    local tiles = {}
    local x = 0
    for _, t in ipairs({
        { "move", "Rahmen verschieben", 170, function() if ns.Hub then ns.Hub:ToggleMovers() end end, { hot = true } },
        { "preview", "Vorschau", 150, function() if OF.SetPreview then OF.SetPreview(not OF.IsPreview()) end refresh() end },
        { "editmode", "Blizzards Edit Mode", 170, function() ns.PageHead.CloseSettings() end,
            { macro = _G.SLASH_EDITMODE1 or "/editmode" } },
    }) do
        local b = UI.ActionTile(f, t[3], TILE_H, t[2], "", t[4], t[5])
        b.title:ClearAllPoints()
        b.title:SetPoint("LEFT", 14, 0)
        b.state:ClearAllPoints()
        b.state:SetPoint("RIGHT", -12, 0)
        b.x = x
        x = x + t[3] + 8
        tiles[t[1]] = b
        s.search(t[2], b)
    end
    local items = { { "all", "Alle" } }
    for _, g in ipairs(Settings.GROUPS) do
        if g.screen then items[#items + 1] = { g.name, g.name } end
    end
    local chips = UI.Chips(f, 420, items, function() return P.filter end, function(v) P.filter = v refresh() end)
    local hint = Theme:Text(f, nil, C.dimmer, "hint")
    hint:SetText(L("Ein Klick wählt ein Teil, ein zweiter schließt die Karte, ein Doppelklick öffnet seine Einstellungen."))
    local away = UI.Check(f, 250, "Auch zeigen, was gerade fehlt", function() return P.away end,
        function(v) P.away = v end, refresh)
    s.search("Auch zeigen, was gerade fehlt", away)

    -- A gold frame around the real element on screen, behind this window.
    local glow = CreateFrame("Frame", nil, UIParent)
    glow:SetFrameStrata("HIGH")
    Theme:Plate(glow, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true })
    glow:Hide()
    f:SetScript("OnHide", function() glow:Hide() end)

    -- The name of a small element shows up while the pointer is on it.
    local tip = CreateFrame("Frame", nil, plan)
    Theme:Plate(tip, { radius = R.control, fill = C.pitch, ring = C.gold, keepRing = true })
    tip.text = Theme:Text(tip, Theme.fs.micro, C.gold, "labelBold")
    tip.text:SetPoint("CENTER")
    tip:Hide()

    -- The element under the pointer, else the picked one, is gold: on the plan and on screen.
    local pieces, rows = {}, {}
    local function mark(r)
        tip:Hide()
        local lit
        for _, b in ipairs(pieces) do
            local hover = r ~= nil and b.rect == r
            local on = b:IsShown() and (hover or b.id == P.picked)
            b.pick:SetShown(on)
            if on and (hover or not lit) then lit = b.rect end
            if hover and not b.named then
                local bx, by, bw = b.box[1], b.box[2], b.box[3]
                local tw = b.tw + 12
                tip.text:SetText(b.text:GetText())
                tip:SetSize(tw, 18)
                tip:ClearAllPoints()
                tip:SetPoint("TOPLEFT", plan, "TOPLEFT", math.max(0, math.min(plan:GetWidth() - tw, bx + (bw - tw) / 2)),
                    -(by >= 22 and by - 22 or by + b.box[4] + 4))
                tip:SetFrameLevel(plan:GetFrameLevel() + #pieces + 3)
                tip:Show()
            end
        end
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        glow:SetShown(lit ~= nil and sw ~= nil and sh ~= nil)
        if glow:IsShown() then
            glow:ClearAllPoints()
            glow:SetPoint("TOPLEFT", UIParent, "TOPLEFT", lit.x * sw, -lit.y * sh)
            glow:SetSize(lit.w * sw, lit.h * sh)
        end
    end

    -- The card of the picked element stands on the plan, beside the element.
    local sel = CreateFrame("Frame", nil, plan)
    sel:SetSize(CARD_W, CARD_H)
    sel:EnableMouse(true)  -- clicks on the card do not reach the parts under it
    Theme:Plate(sel, { radius = R.nest, fill = C.comb, ring = C.hairStrong, keepRing = true })
    sel.name = Theme:Text(sel, nil, C.text, "section")
    sel.name:SetPoint("TOPLEFT", 14, -9)
    sel.sub = Theme:Text(sel, nil, C.dimmer, "hint")
    sel.sub:SetPoint("TOPLEFT", 14, -35)
    local function selPage() return sel.rect and Settings.PageEntry(sel.rect.key) end
    local function flip(p, on)
        Settings.SetToggle(p, on)
        Settings.RefreshNav()
        refresh()
    end
    sel.open = UI.Button(sel, "Einstellungen", 104, function() P.Open(sel.rect) end)
    sel.open:SetPoint("BOTTOMLEFT", 12, 10)
    sel.designer = UI.Button(sel, "Designer", 84, function() P.DesignerOf(sel.rect.id)() end)
    sel.designer:SetPoint("LEFT", sel.open, "RIGHT", 6, 0)
    sel.move = UI.Button(sel, "Verschieben", 96, function() ns.BlizzardPage.MoveOne(sel.rect.id) end)
    sel.switch = newSwitch(sel, function() local p = selPage() return p and Settings.ToggleOn(p) end,
        function(on) if selPage() then flip(selPage(), on) end end)
    sel.switch:SetPoint("TOPRIGHT", -12, -12)
    sel.switch.undoLabel = function() return selPage() and L(selPage()[2]) end
    -- A click on the picked element closes its card again.
    local function pick(r)
        local id = r and r.id or nil
        P.picked = id ~= P.picked and id or nil
        refresh()
    end

    f.pieces, f.rows, f.plan, f.glow, f.theme, f.tip = pieces, rows, plan, glow, theme, tip  -- tests
    f.profile, f.notice, f.tiles, f.chips, f.sel = profile, notice, tiles, chips, sel
    function f:Refresh()
        profile:Refresh()
        -- How many parts with a switch are on (the switches stand in the sidebar).
        local on, parts, colour = 0, 0, ""
        for _, p in ipairs(Settings.PAGES) do
            if p.toggle and not p.under and not (p.hide and p.hide()) then
                parts = parts + 1
                if Settings.ToggleOn(p) then on = on + 1 end
            end
        end
        local surface = ns.Look.inUse and ns.Look.inUse.surface or "bronze"
        for _, e in ipairs(ns.Look.SURFACES) do if e[1] == surface then colour = L(e[2]) end end
        theme:SetText(L("Farbthema %s · %d von %d Teilen an"):format(colour, on, parts))

        -- The first notice in the head; more of them as lines under the page.
        local notices = P.Notices()
        local first = notices[1]
        notice:SetShown(first ~= nil)
        if first then
            notice.text:SetText(first[1])
            notice.button.label:SetText(L(first[3]))
            notice.onClick = first[4]
            local tw = notice.text:GetStringWidth()
            if not tw or tw < 1 then tw = #first[1] * 6 end
            notice:SetWidth(math.min(width - 420, 24 + tw + 12 + 96 + 2))
        end
        theme:SetWidth(math.max(60, width - 212 - (first and notice:GetWidth() + 12 or 0)))

        local shown = OF.IsPreview and OF.IsPreview() and true or false
        tiles.preview:SetOn(shown, shown and "An" or "Aus")
        chips:Refresh()
        away:Refresh()

        -- The plan has the shape of the screen; a very high screen makes it narrower.
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        local pw, ph = width, math.floor(width * (sh or 9) / math.max(1, sw or 16))
        if ph > MAX_PLAN_H then pw, ph = math.floor(pw * MAX_PLAN_H / ph), MAX_PLAN_H end
        plan:SetSize(pw, ph)
        plan:ClearAllPoints()
        plan:SetPoint("TOPLEFT", math.floor((width - pw) / 2), -PLAN_TOP)

        local rects = P.Rects()
        local used, picked, pickedPiece = 0, nil, nil
        for _, r in ipairs(rects) do
            if r.shown or P.away then
                used = used + 1
                local b = pieces[used] or newPiece(plan, mark, pick)
                pieces[used] = b
                -- Kept inside the plan and big enough to hit.
                local w, h = math.max(MIN_W, r.w * pw), math.max(MIN_H, r.h * ph)
                local bx = math.max(0, math.min(pw - w, r.x * pw))
                local by = math.max(0, math.min(ph - h, r.y * ph))
                b:SetSize(w, h)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", plan, "TOPLEFT", bx, -by)
                b:SetFrameLevel(plan:GetFrameLevel() + used)
                b.rect, b.id, b.key, b.box = r, r.id, r.key, { bx, by, w, h }
                -- Faint: not on screen now, or not in the chosen group.
                local inGroup = P.filter == "all" or groupOf(r.key) == P.filter
                b:SetAlpha((inGroup and 1 or 0.3) * (r.shown and 1 or 0.45))
                b.text:SetText(L(r.label))
                b:Show()
                if r.id == P.picked then pickedPiece = b end
            end
            -- Stays picked while hidden, so its switch can turn it on again.
            if r.id == P.picked then picked = r end
        end
        for i = used + 1, #pieces do pieces[i]:Hide() end
        -- Names from the top piece down: inside where the whole name fits and nothing covers it,
        -- else beside the piece where the plan is free, else broken into lines inside. A name
        -- that found no place shows under the pointer.
        local taken, busy = {}, {}
        for i = 1, used do busy[i] = pieces[i].box end
        local function clear(tx, ty, tw)
            if tx < 0 or tx + tw > pw then return false end
            for _, o in ipairs(busy) do
                if tx < o[1] + o[3] and o[1] < tx + tw and ty < o[2] + o[4] and o[2] < ty + 12 then return false end
            end
            return true
        end
        for i = used, 1, -1 do
            local b = pieces[i]
            local bx, by, w, h = b.box[1], b.box[2], b.box[3], b.box[4]
            b.text:SetWidth(0)
            b.text:ClearAllPoints()
            b.text:SetPoint("CENTER")
            Theme:SetRole(b.text, "labelBold", C.inkSoft, Theme.fs.micro)
            local tw = b.text:GetStringWidth()
            if not tw or tw < 1 then tw = #b.text:GetText() * 6 end
            local whole = tw + 8 <= w
            local nw = whole and tw or w - 6
            local tx, ty = bx + (w - nw) / 2, by + h / 2 - 6
            -- Stacked bars overlap by a pixel or two on the plan: only the middle of the name must be free.
            local free = whole or w >= 30
            for _, o in ipairs(taken) do
                if tx < o[1] + o[3] and o[1] < tx + nw and ty + 3 < o[2] + o[4] and o[2] < ty + 9 then free = false end
            end
            local beside = false
            if not (free and whole) then
                local side = clear(bx + w + 5, ty, tw) and "right" or (clear(bx - 5 - tw, ty, tw) and "left") or nil
                if side then
                    beside, free = true, true
                    b.text:ClearAllPoints()
                    if side == "right" then b.text:SetPoint("LEFT", b, "RIGHT", 5, 0)
                    else b.text:SetPoint("RIGHT", b, "LEFT", -5, 0) end
                    Theme:SetRole(b.text, "label", C.dim, Theme.fs.micro)
                    busy[#busy + 1] = { side == "right" and bx + w + 5 or bx - 5 - tw, ty, tw, 12 }
                end
            end
            if free and not whole and not beside then
                b.text:SetWidth(nw)
                b.text:SetWordWrap(true)
                if b.text.SetMaxLines then b.text:SetMaxLines(math.max(1, math.floor((h - 2) / 11))) end
            end
            b.tw, b.named, b.beside = tw, free and (whole or beside), beside
            b.text:SetShown(free)
            taken[#taken + 1] = b.box
            if free and not beside then taken[#taken + 1] = { tx, ty, nw, 12 } end
        end

        -- The picked element; it is forgotten when it has no place any more.
        P.picked = picked and picked.id or nil
        sel.rect = picked
        local p = selPage()
        local design = picked and P.DesignerOf(picked.id) ~= nil
        sel:SetShown(picked ~= nil)
        sel.open:SetShown(picked ~= nil)
        sel.move:SetShown(picked ~= nil)
        sel.designer:SetShown(design or false)
        sel.move:ClearAllPoints()
        sel.move:SetPoint("LEFT", design and sel.designer or sel.open, "RIGHT", 6, 0)
        sel.switch:SetShown(p ~= nil and p.toggle ~= nil)
        sel.switch:Paint()
        if picked then
            sel.name:SetText(Theme.Upper(L(picked.label)))
            local size = sw and sh and ("%d × %d\194\160px"):format(picked.w * sw + 0.5, picked.h * sh + 0.5) or nil
            sel.sub:SetText(both(p and L(p[2]), size))
            -- Right of the element where there is room, else left; kept inside the plan.
            local box = pickedPiece and pickedPiece.box or { picked.x * pw, picked.y * ph, picked.w * pw, picked.h * ph }
            local cx = box[1] + box[3] + 10
            if cx + CARD_W > pw - 4 then cx = box[1] - CARD_W - 10 end
            cx = math.max(4, math.min(pw - CARD_W - 4, cx))
            local cy = math.max(4, math.min(ph - CARD_H - 4, box[2] + box[4] / 2 - CARD_H / 2))
            sel:ClearAllPoints()
            sel:SetPoint("TOPLEFT", plan, "TOPLEFT", cx, -cy)
            sel:SetFrameLevel(plan:GetFrameLevel() + used + 6)
        end
        mark(nil)

        local y = PLAN_TOP + ph + 12
        for _, b in pairs(tiles) do
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", b.x, -y)
        end
        -- The filter has a line of its own: its chips are as wide as their words.
        y = y + TILE_H + 10
        -- The switch stands right of the filter: beside the tiles it ran into them.
        away:ClearAllPoints()
        away:SetPoint("TOPRIGHT", 0, -y - 4)
        chips:ClearAllPoints()
        chips:SetPoint("TOPLEFT", 0, -y)
        y = y + 34
        hint:ClearAllPoints()
        hint:SetPoint("TOPLEFT", 0, -y)
        y = y + 24

        for i = 2, #notices do
            local n = notices[i]
            local row = rows[i - 1] or newRow(f, width)
            rows[i - 1] = row
            row:SetPoint("TOPLEFT", 0, -y - (i - 2) * ROW_H)
            row.text:SetText(n[1])
            row.sub:SetText(n[2] or "")
            row.button.label:SetText(L(n[3]))
            row.button:SetHot(false)
            row.onClick = n[4]
            local ink = n[5] and C.gold or C.hairStrong
            row.mark:SetVertexColor(ink[1], ink[2], ink[3], ink[4] or 1)
            row:Show()
        end
        for i = math.max(1, #notices), #rows do rows[i]:Hide() end
        self:SetHeight(y + math.max(0, #notices - 1) * ROW_H + 8)
        Settings:Relayout(self)
    end
    f:SetHeight(PLAN_TOP + 300)
    return f
end
