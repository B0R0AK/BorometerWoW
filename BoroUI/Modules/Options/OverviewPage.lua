local _, ns = ...
local L = ns.L

-- Settings page "Übersicht": the character with the profile, four big buttons, a plan of the
-- player's own screen in the screen's shape, and a switch for every part of BoroUI. A click on
-- the plan picks an element, a double click opens its settings.
local P = {}
ns.OverviewPage = P
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

local MIN_W, MIN_H, MAX_PLAN_H, ROW_H, CARD_H, FACE = 20, 14, 420, 30, 92, 58
local TILE_TOP, TILE_H, PLAN_TOP, PICK_H, CELL_H, COLS = 102, 62, 234, 52, 40, 3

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

-- The character for the card: { name, level, class, spec, guild, realm, itemLevel }. A field is
-- nil where the game does not tell. Only shown, never saved.
function P.Character()
    local function text(v) return ns.IsPlain(v) and type(v) == "string" and v ~= "" and v or nil end
    local function number(v) return ns.IsPlain(v) and type(v) == "number" and v > 0 and v or nil end
    local c = { name = text(UnitName("player")), level = number(UnitLevel("player")),
        class = text(UnitClass("player")), guild = GetGuildInfo and text(GetGuildInfo("player")),
        realm = GetRealmName and text(GetRealmName()) }
    -- Forever: the talent tree with the most points. Retail: the chosen specialization.
    local tree, S = ns.Spec.Get(), C_SpecializationInfo
    if tree then
        c.spec = text(tree.name)
    elseif not ns.Spec.Known() and S and S.GetSpecialization and S.GetSpecializationInfo then
        local index = S.GetSpecialization()
        if number(index) then c.spec = text(select(2, S.GetSpecializationInfo(index))) end
    end
    if GetAverageItemLevel then
        local _, worn = GetAverageItemLevel()
        c.itemLevel = number(worn) and math.floor(worn) or nil
    end
    return c
end

-- Two words with a dot between; one alone when the other is missing.
local function both(a, b)
    if a and b then return a .. " · " .. b end
    return a or b or ""
end

-- What waits for the player: { text, sub, button, onClick, hot }.
function P.Notices()
    local St, out = ns.Settings, {}
    local look, mods = ns.LookPage, ns.ModulesPage
    if (look and look.Pending()) or (mods and mods.Pending()) then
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

local function caption(parent, text)
    local fs = Theme:Text(parent, Theme.fs.micro, C.dimmer, "labelBold")
    fs:SetText(L(text):upper())
    return fs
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
    t:SetScript("OnClick", function() set(not get()) end)
    return t
end

-- One element on the plan; its name stands inside when it fits.
local function newPiece(plan, mark, pick)
    local b = CreateFrame("Button", nil, plan)
    Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true, lit = true })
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
    local _, f = Settings.Sheet(width)
    local refresh = function() f:Refresh() end

    -- The card: round portrait with the level on it, name, class, guild; right profile and item level.
    local card = CreateFrame("Frame", nil, f)
    card:SetPoint("TOPLEFT")
    card:SetSize(width, CARD_H)
    Theme:Plate(card, { radius = R.nest, grad = Theme.grad.lift2, ring = C.hairStrong, keepRing = true, lit = true })
    local Art = ns.OwnFramesModule.RingArt
    local face = card:CreateTexture(nil, "ARTWORK")
    face:SetSize(FACE, FACE)
    face:SetPoint("LEFT", 22, 3)
    local circle = card:CreateMaskTexture()
    circle:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    circle:SetAllPoints(face)
    face:AddMaskTexture(circle)
    local rim = Art.Texture(card, Art.RING, "ARTWORK", 2)
    rim:SetVertexColor(C.ctlEdgeHi[1], C.ctlEdgeHi[2], C.ctlEdgeHi[3], 1)
    Art.PlaceRing(rim, face, FACE)
    local badge = CreateFrame("Frame", nil, card)
    badge:SetSize(34, 17)
    badge:SetPoint("CENTER", face, "BOTTOM", 0, 1)
    Theme:Plate(badge, { radius = R.control, fill = C.pitch, ring = C.gold, keepRing = true })
    local level = Theme:Display(badge, "headline", C.gold)
    level:SetPoint("CENTER")
    local who = Theme:Display(card, "verdict", C.text)
    who:SetPoint("TOPLEFT", 104, -14)
    local class = Theme:Text(card, Theme.fs.md, C.inkSoft, "label")
    class:SetPoint("TOPLEFT", 104, -46)
    local guild = Theme:Text(card, nil, C.dimmer, "hint")
    guild:SetPoint("TOPLEFT", 104, -66)
    -- Long names end before the profile.
    for _, fs in ipairs({ who, class, guild }) do
        fs:SetWidth(250)
        fs:SetJustifyH("LEFT")
        if fs.SetWordWrap then fs:SetWordWrap(false) end
    end
    -- The profile of this character; another one is used after a reload.
    local Cfg = ns.Config
    local profileHead = caption(card, "Profil")
    profileHead:SetPoint("TOPLEFT", 380, -14)
    local profile = UI.Dropdown(card, 150, function()
        local out = {}
        for _, n in ipairs(Cfg:ProfileList()) do out[#out + 1] = { n, n } end
        return out
    end, function() return Cfg:ProfileName() end, function(n)
        if n ~= Cfg:ProfileName() and Cfg:UseProfile(n) then
            UI.AskReload("Das Profil ist gewechselt. Damit es wirkt, muss die Oberfläche neu geladen werden.")
        end
    end, refresh)
    profile:SetPoint("TOPLEFT", 380, -30)
    local theme = Theme:Text(card, nil, C.dimmer, "hint")
    theme:SetPoint("TOPLEFT", 380, -66)
    local gearHead = caption(card, "Gegenstandsstufe")
    gearHead:SetPoint("TOPRIGHT", -22, -14)
    local gear = Theme:Display(card, "verdict", C.gold)
    gear:SetPoint("TOPRIGHT", -22, -30)

    -- Four big buttons.
    local OF = ns.OwnFramesModule
    local function pending()
        local look, mods = ns.LookPage, ns.ModulesPage
        return Settings.TogglePending() or (look and look.Pending()) or (mods and mods.Pending()) or false
    end
    local tileW = math.floor((width - 3 * 8) / 4)
    local tiles = {}
    for i, t in ipairs({
        { "move", "Rahmen verschieben", "Alles mit der Maus an seinen Platz ziehen",
            function() if ns.Hub then ns.Hub:ToggleMovers() end end, { hot = true } },
        { "preview", "Vorschau", "Einheitenfenster mit Beispielwerten zeigen",
            function() if OF.SetPreview then OF.SetPreview(not OF.IsPreview()) end refresh() end },
        { "editmode", "Edit Mode", "Blizzards Rahmen anordnen",
            function() ns.PageHead.CloseSettings() end, { macro = _G.SLASH_EDITMODE1 or "/editmode" } },
        { "reload", "Neu laden", "Lädt die Oberfläche neu", ReloadUI },
    }) do
        local b = UI.ActionTile(f, tileW, TILE_H, t[2], t[3], t[4], t[5])
        b:SetPoint("TOPLEFT", (i - 1) * (tileW + 8), -TILE_TOP)
        tiles[t[1]] = b
    end

    -- The plan with its filter.
    local head = caption(f, "Dein Bildschirm")
    head:SetPoint("TOPLEFT", 0, -TILE_TOP - TILE_H - 14)
    local items = { { "all", "Alle" } }
    for _, g in ipairs(Settings.GROUPS) do
        if g.screen then items[#items + 1] = { g.name, g.name } end
    end
    local chips = UI.Chips(f, 400, items, function() return P.filter end, function(v) P.filter = v refresh() end)
    chips:SetPoint("TOPLEFT", 0, -PLAN_TOP + 38)
    local away = UI.Check(f, 250, "Auch zeigen, was gerade fehlt", function() return P.away end,
        function(v) P.away = v end, refresh)
    away:SetPoint("TOPRIGHT", 0, -PLAN_TOP + 32)
    local plan = CreateFrame("Frame", nil, f)
    Theme:Plate(plan, { radius = R.nest, fill = C.pitch, ring = C.hairStrong, keepRing = true })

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
                local x, y, w = b.box[1], b.box[2], b.box[3]
                local tw = b.tw + 12
                tip.text:SetText(b.text:GetText())
                tip:SetSize(tw, 18)
                tip:ClearAllPoints()
                tip:SetPoint("TOPLEFT", plan, "TOPLEFT", math.max(0, math.min(plan:GetWidth() - tw, x + (w - tw) / 2)),
                    -(y >= 22 and y - 22 or y + b.box[4] + 4))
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

    -- The line under the plan: the picked element with its switch and its buttons.
    local sel = CreateFrame("Frame", nil, f)
    sel:SetSize(width, PICK_H)
    Theme:Plate(sel, { radius = R.nest, grad = Theme.grad.lift2, ring = C.hairStrong, keepRing = true, lit = true })
    sel.name = Theme:Text(sel, Theme.fs.md, C.text, "labelBold")
    sel.name:SetPoint("TOPLEFT", 14, -9)
    sel.sub = Theme:Text(sel, nil, C.dimmer, "hint")
    sel.sub:SetPoint("TOPLEFT", 14, -29)
    local function selPage() return sel.rect and Settings.PageEntry(sel.rect.key) end
    local function flip(p, on)
        Settings.SetToggle(p, on)
        Settings.RefreshNav()
        refresh()
    end
    sel.move = UI.Button(sel, "Verschieben", 100, function() ns.BlizzardPage.MoveOne(sel.rect.id) end)
    sel.move:SetPoint("RIGHT", -12, 0)
    sel.designer = UI.Button(sel, "Designer", 90, function() P.DesignerOf(sel.rect.id)() end)
    sel.designer:SetPoint("RIGHT", sel.move, "LEFT", -6, 0)
    sel.open = UI.Button(sel, "Einstellungen", 110, function() P.Open(sel.rect) end)
    sel.switch = newSwitch(sel, function() local p = selPage() return p and Settings.ToggleOn(p) end,
        function(on) if selPage() then flip(selPage(), on) end end)
    local function pick(r)
        P.picked = r and r.id or nil
        refresh()
    end

    -- Every part of BoroUI that can be turned off, with its switch; the name opens its page.
    local partHead = caption(f, "Teile von BoroUI")
    local cells = {}
    local cellW = math.floor((width - (COLS - 1) * 8) / COLS)
    for _, p in ipairs(Settings.PAGES) do
        if p.toggle and not p.under and not (p.hide and p.hide()) then
            local cell = CreateFrame("Button", nil, f)
            cell:SetSize(cellW, CELL_H)
            Theme:Plate(cell, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true, lit = true })
            cell.wash = Theme:Plate(cell, { radius = R.control, fill = C.tint, ring = false, base = 1 })
            cell.wash:SetShown(false)
            cell.name = Theme:Text(cell, nil, C.text, "labelBold")
            cell.name:SetPoint("TOPLEFT", 12, -6)
            cell.name:SetText(L(p[2]))
            cell.state = Theme:Text(cell, Theme.fs.micro, C.dimmer, "hint")
            cell.state:SetPoint("TOPLEFT", 12, -22)
            cell.switch = newSwitch(cell, function() return Settings.ToggleOn(p) end, function(on) flip(p, on) end)
            cell.switch:SetPoint("RIGHT", -10, 0)
            cell.key, cell.page = p[1], p
            cell:SetScript("OnEnter", function(self) self.wash:SetShown(true) end)
            cell:SetScript("OnLeave", function(self) self.wash:SetShown(false) end)
            cell:SetScript("OnClick", function() Settings:Open(p[1]) end)
            cells[#cells + 1] = cell
        end
    end
    local noticeHead = caption(f, "Hinweise")
    local none = Theme:Text(f, nil, C.dimmer, "hint")
    none:SetText(L("Nichts offen."))

    f.pieces, f.rows, f.plan, f.glow, f.theme, f.tip = pieces, rows, plan, glow, theme, tip  -- tests
    f.card = { face = face, level = level, who = who, class = class, guild = guild, gear = gear, badge = badge,
        profile = profile }
    f.tiles, f.chips, f.sel, f.cells = tiles, chips, sel, cells
    function f:Refresh()
        local c = P.Character()
        if SetPortraitTexture then SetPortraitTexture(face, "player") end
        level:SetText(c.level and tostring(c.level) or "")
        badge:SetShown(c.level ~= nil)
        who:SetText((c.name or ""):upper())
        class:SetText(both(c.spec, c.class))
        guild:SetText(both(c.guild, c.realm))
        gear:SetText(c.itemLevel and tostring(c.itemLevel) or "")
        gearHead:SetShown(c.itemLevel ~= nil)
        profile:Refresh()

        -- The grid of parts, and how many of them are on.
        local on, colour = 0, ""
        for i, cell in ipairs(cells) do
            local p = cell.page
            local isOn = Settings.ToggleOn(p)
            if isOn then on = on + 1 end
            cell.switch:Paint()
            local reason, addon = Settings.GateReason(p)
            local word = isOn and L("An") or L("Aus")
            if reason == "addon" then
                word = L("%s übernimmt"):format(Settings.AddonTitle(addon))
            elseif Settings.toggleStart[p[1]] ~= nil and Settings.toggleStart[p[1]] ~= isOn then
                word = L("%s, nach /reload"):format(word)
            end
            cell.state:SetText(word)
            Theme:SetRole(cell.name, "labelBold", isOn and C.text or C.dimmer)
            cell.col, cell.line = (i - 1) % COLS, math.floor((i - 1) / COLS)
        end
        local surface = ns.Look.inUse and ns.Look.inUse.surface or "bronze"
        for _, e in ipairs(ns.Look.SURFACES) do if e[1] == surface then colour = L(e[2]) end end
        theme:SetText(L("Farbthema %s · %d von %d Teilen an"):format(colour, on, #cells))

        local shown = OF.IsPreview and OF.IsPreview() and true or false
        tiles.preview:SetOn(shown, shown and "An" or "Aus")
        local waits = pending()
        tiles.reload:SetOn(waits, waits and "wartet" or nil)
        tiles.reload.state:SetShown(waits)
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
        local used, picked = 0, nil
        for _, r in ipairs(rects) do
            if r.shown or P.away then
                used = used + 1
                local b = pieces[used] or newPiece(plan, mark, pick)
                pieces[used] = b
                -- Kept inside the plan and big enough to hit.
                local w, h = math.max(MIN_W, r.w * pw), math.max(MIN_H, r.h * ph)
                local x = math.max(0, math.min(pw - w, r.x * pw))
                local y = math.max(0, math.min(ph - h, r.y * ph))
                b:SetSize(w, h)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", plan, "TOPLEFT", x, -y)
                b:SetFrameLevel(plan:GetFrameLevel() + used)
                b.rect, b.id, b.key, b.box = r, r.id, r.key, { x, y, w, h }
                -- Faint: not on screen now, or not in the chosen group.
                local inGroup = P.filter == "all" or groupOf(r.key) == P.filter
                b:SetAlpha((inGroup and 1 or 0.3) * (r.shown and 1 or 0.45))
                b.text:SetText(L(r.label))
                b:Show()
            end
            -- Stays picked while hidden, so its switch can turn it on again.
            if r.id == P.picked then picked = r end
        end
        for i = used + 1, #pieces do pieces[i]:Hide() end
        -- Names from the top piece down: inside where nothing covers the name. A name that is too
        -- long breaks into lines or is cut off; the whole name then shows under the pointer.
        local taken = {}
        for i = used, 1, -1 do
            local b = pieces[i]
            local x, y, w, h = b.box[1], b.box[2], b.box[3], b.box[4]
            b.text:SetWidth(0)
            local tw = b.text:GetStringWidth()
            if not tw or tw < 1 then tw = #b.text:GetText() * 6 end
            local whole = tw + 8 <= w
            local nw = whole and tw or w - 6
            local tx, ty = x + (w - nw) / 2, y + h / 2 - 6
            -- Stacked bars overlap by a pixel or two on the plan: only the middle of the name must be free.
            local free = whole or w >= 30
            for _, o in ipairs(taken) do
                if tx < o[1] + o[3] and o[1] < tx + nw and ty + 3 < o[2] + o[4] and o[2] < ty + 9 then free = false end
            end
            if free and not whole then
                b.text:SetWidth(nw)
                b.text:SetWordWrap(true)
                if b.text.SetMaxLines then b.text:SetMaxLines(math.max(1, math.floor((h - 2) / 11))) end
            end
            b.tw, b.named = tw, free and whole
            b.text:SetShown(free)
            taken[#taken + 1] = b.box
            if free then taken[#taken + 1] = { tx, ty, nw, 12 } end
        end

        -- The picked element; it is forgotten when it has no place any more.
        P.picked = picked and picked.id or nil
        sel.rect = picked
        local y = PLAN_TOP + ph + 8
        sel:ClearAllPoints()
        sel:SetPoint("TOPLEFT", 0, -y)
        local p = selPage()
        local design = picked and P.DesignerOf(picked.id) ~= nil
        sel.move:SetShown(picked ~= nil)
        sel.designer:SetShown(design or false)
        sel.open:SetShown(picked ~= nil)
        sel.open:ClearAllPoints()
        sel.open:SetPoint("RIGHT", design and sel.designer or sel.move, "LEFT", -6, 0)
        sel.switch:SetShown(p ~= nil and p.toggle ~= nil)
        sel.switch:ClearAllPoints()
        sel.switch:SetPoint("RIGHT", sel.open, "LEFT", -12, 0)
        sel.switch:Paint()
        if picked then
            sel.name:SetText(L(picked.label))
            local size = sw and sh and ("%d × %d\194\160px"):format(picked.w * sw + 0.5, picked.h * sh + 0.5) or nil
            sel.sub:SetText(both(both(groupOf(picked.key), p and L(p[2])), size))
        else
            sel.name:SetText(L("Kein Teil gewählt"))
            sel.sub:SetText(L("Ein Klick auf den Plan wählt ein Teil, ein Doppelklick öffnet seine Einstellungen."))
        end
        Theme:SetRole(sel.name, "labelBold", picked and C.text or C.dimmer, Theme.fs.md)
        mark(nil)

        y = y + PICK_H + 30
        partHead:ClearAllPoints()
        partHead:SetPoint("TOPLEFT", 0, -y + 18)
        for _, cell in ipairs(cells) do
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", cell.col * (cellW + 8), -y - cell.line * (CELL_H + 6))
        end
        local rowsTop = y + math.ceil(#cells / COLS) * (CELL_H + 6) + 28
        noticeHead:ClearAllPoints()
        noticeHead:SetPoint("TOPLEFT", 0, -rowsTop + 18)
        none:ClearAllPoints()
        none:SetPoint("TOPLEFT", 0, -rowsTop - 4)
        local notices = P.Notices()
        for i, n in ipairs(notices) do
            local row = rows[i] or newRow(f, width)
            rows[i] = row
            row:SetPoint("TOPLEFT", 0, -rowsTop - (i - 1) * ROW_H)
            row.text:SetText(n[1])
            row.sub:SetText(n[2] or "")
            row.button.label:SetText(L(n[3]))
            row.button:SetHot(false)
            row.onClick = n[4]
            local ink = n[5] and C.gold or C.hairStrong
            row.mark:SetVertexColor(ink[1], ink[2], ink[3], ink[4] or 1)
            row:Show()
        end
        for i = #notices + 1, #rows do rows[i]:Hide() end
        none:SetShown(#notices == 0)
        self:SetHeight(rowsTop + math.max(1, #notices) * ROW_H + 8)
        Settings:Relayout(self)
    end
    f:SetHeight(PLAN_TOP + 300)
    return f
end
