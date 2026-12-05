local _, ns = ...
local L = ns.L

-- Settings page "Übersicht": a plan of the player's own screen. Every element of the move mode
-- stands where it is on screen with its name; the list below names those without room for it. A click on either opens
-- the element's settings. Last: things that wait for the player.
local P = {}
ns.OverviewPage = P
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

-- TOP: where the plan starts under status line and caption.
local MIN_W, MIN_H, MAX_H, ROW_H, TOP, ITEM_H = 20, 14, 380, 30, 78, 20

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

-- Every element as shares of the screen: { id, label, key, x, y, w, h, shown }, x and y from the
-- top left; key is its settings page. The raid groups are one element.
function P.Rects()
    local out, raid = {}, nil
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
    -- Hidden ones come first, then the biggest, so shown and small ones lie on top.
    table.sort(out, function(a, b)
        if a.shown ~= b.shown then return b.shown end
        local aa, ab = a.w * a.h, b.w * b.h
        if aa ~= ab then return aa > ab end
        return a.id < b.id
    end)
    return out
end

-- The list under the plan: four columns by settings page; the last takes everything else.
local COLUMNS = {
    { "Einheitenfenster", ownframes = true },
    { "Leisten und Auren", actionbars = true, auras = true, xpbar = true },
    { "Karte und Quests", minimap = true, questtracker = true },
    { "Weitere" },
}
P.away = false  -- also draw what is not on screen now (until the next reload)

-- Sorts the elements into the columns; r.plan tells which stand on the plan.
function P.Columns(rects)
    local cols = {}
    for i in ipairs(COLUMNS) do cols[i] = {} end
    for _, r in ipairs(rects) do
        local at = #COLUMNS
        for i, c in ipairs(COLUMNS) do if r.key and c[r.key] then at = i end end
        table.insert(cols[at], r)
    end
    for _, col in ipairs(cols) do
        table.sort(col, function(a, b)
            if a.shown ~= b.shown then return a.shown end
            if a.y ~= b.y then return a.y < b.y end
            if a.x ~= b.x then return a.x < b.x end
            return a.id < b.id
        end)
        for _, r in ipairs(col) do r.plan = r.shown or P.away end
    end
    return cols
end

-- Played time of this character. The game tells it only when asked and writes it to the chat too,
-- so it is asked once per session; from then on the clock counts along.
local played, playedAt
function P.Played()
    if not played then return nil end
    local minutes = math.floor((played + GetTime() - playedAt) / 60)
    local days, hours = math.floor(minutes / 1440), math.floor(minutes % 1440 / 60)
    if days > 0 then return L("%d Tage %d Std"):format(days, hours) end
    return L("%d Std %d Min"):format(hours, minutes % 60)
end
ns.Events:Register("TIME_PLAYED_MSG", P, function(_, _, total)
    if type(total) ~= "number" then return end
    played, playedAt = total, GetTime()
    local f = ns.Settings.Page("overview")
    if f and f:IsShown() then f:Refresh() end
end)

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

-- One element on the plan: its name, or its number where the name has no room.
local function newPiece(plan, mark)
    local b = CreateFrame("Button", nil, plan)
    Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true, lit = true })
    b.pick = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true, base = 1 })
    b.pick:SetShown(false)
    b.num = Theme:Display(b, "headline", C.dim)
    Theme:SetRole(b.num, "headline", C.dim, 12)
    b.num:SetPoint("CENTER")
    b.text = Theme:Text(b, Theme.fs.micro, C.inkSoft, "labelBold")
    b.text:SetPoint("CENTER")
    b:SetScript("OnEnter", function(self) mark(self.rect) end)
    b:SetScript("OnLeave", function() mark(nil) end)
    b:SetScript("OnClick", function(self) P.Open(self.rect) end)
    return b
end

-- One line of the list: number and name; a dash for what is not on the plan.
local function newItem(parent, width, mark)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, ITEM_H)
    b.pick = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true })
    b.pick:SetShown(false)
    b.num = Theme:Display(b, "headline", C.dim)
    b.num:SetPoint("CENTER", b, "LEFT", 14, 0)
    b.text = Theme:Text(b, nil, C.inkSoft, "label")
    b.text:SetPoint("LEFT", 30, 0)
    b:SetScript("OnEnter", function(self) mark(self.rect) end)
    b:SetScript("OnLeave", function() mark(nil) end)
    b:SetScript("OnClick", function(self) P.Open(self.rect) end)
    return b
end

-- Opens the settings of an element.
function P.Open(r)
    if r and r.key then ns.Settings:Open(r.key, ns.Settings.AreaOf(r.key, r.id)) end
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
    local Settings = ns.Settings
    local width = Settings.PAGE_W
    local _, f = Settings.Sheet(width)

    -- Status line: profile and colour theme left, the modules as a big number right.
    local name = Theme:Text(f, Theme.fs.md, C.text, "labelBold")
    name:SetPoint("TOPLEFT", 0, -4)
    local theme = Theme:Text(f, nil, C.dimmer, "hint")
    theme:SetPoint("TOPLEFT", 0, -25)
    local modText = Theme:Text(f, nil, C.dimmer, "hint")
    modText:SetPoint("TOPRIGHT", 0, -22)
    local modCount = Theme:Display(f, "verdict", C.gold)
    modCount:SetPoint("BOTTOMRIGHT", modText, "BOTTOMLEFT", -6, -3)
    local under = line(f)
    under:SetPoint("TOPLEFT", 0, -TOP + 30)
    under:SetPoint("TOPRIGHT", 0, -TOP + 30)

    local head = caption(f, "Dein Bildschirm")
    head:SetPoint("TOPLEFT", 0, -TOP + 18)
    local plan = CreateFrame("Frame", nil, f)
    Theme:Plate(plan, { radius = R.nest, fill = C.pitch, ring = C.hairStrong, keepRing = true })
    local away = ns.UI.Check(f, 250, "Auch zeigen, was gerade fehlt", function() return P.away end,
        function(v) P.away = v end, function() f:Refresh() end)
    away:SetPoint("TOPRIGHT", 0, -TOP + 24)

    -- A gold frame around the real element on screen, behind this window.
    local glow = CreateFrame("Frame", nil, UIParent)
    glow:SetFrameStrata("HIGH")
    Theme:Plate(glow, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true })
    glow:Hide()
    f:SetScript("OnHide", function() glow:Hide() end)

    -- The element under the pointer turns gold on the plan, in the list and on screen.
    local pieces, items, rows = {}, {}, {}
    local function mark(r)
        for _, list in ipairs({ pieces, items }) do
            for _, b in ipairs(list) do b.pick:SetShown(r ~= nil and b.rect == r) end
        end
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        glow:SetShown(r ~= nil and sw ~= nil and sh ~= nil)
        if glow:IsShown() then
            glow:ClearAllPoints()
            glow:SetPoint("TOPLEFT", UIParent, "TOPLEFT", r.x * sw, -r.y * sh)
            glow:SetSize(r.w * sw, r.h * sh)
        end
    end

    local listHead = caption(f, "Ohne Namen im Plan")
    local colW = math.floor(width / #COLUMNS)
    local colHeads = {}
    for i, c in ipairs(COLUMNS) do colHeads[i] = caption(f, c[1]) end
    local noticeHead = caption(f, "Hinweise")
    local none = Theme:Text(f, nil, C.dimmer, "hint")
    none:SetText(L("Nichts offen."))

    local asked = false  -- the played time was asked for
    f.pieces, f.items, f.rows, f.plan, f.glow, f.theme = pieces, items, rows, plan, glow, theme  -- tests
    function f:Refresh()
        name:SetText(ns.Config:ProfileName() or "")
        local surface = ns.Look.inUse and ns.Look.inUse.surface
        for _, e in ipairs(ns.Look.SURFACES) do
            if e[1] == (surface or "bronze") then theme:SetText(L("Profil · Farbthema %s"):format(L(e[2]))) end
        end
        local time = P.Played()
        if time then
            theme:SetText(theme:GetText() .. " · " .. L("Spielzeit %s"):format(time))
        elseif not asked and RequestTimePlayed then
            asked = true
            RequestTimePlayed()
        end
        local on, all = 0, 0
        for _, m in ipairs(ns.ModulesPage.MODULES) do
            all = all + 1
            if ns.ModulesPage.FeatureOn(m[1]) then on = on + 1 end
        end
        modCount:SetText(tostring(on))
        modText:SetText(L("von %d Modulen an"):format(all))
        away:Refresh()
        mark(nil)

        -- The plan keeps the shape of the screen.
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        local ratio = sw and sh and sw > 0 and sh / sw or 9 / 16
        local pw, ph = width, math.floor(width * ratio)
        if ph > MAX_H then pw, ph = math.floor(MAX_H / ratio), MAX_H end
        plan:SetSize(pw, ph)
        plan:ClearAllPoints()
        plan:SetPoint("TOPLEFT", math.floor((width - pw) / 2), -TOP)

        local rects = P.Rects()
        local cols = P.Columns(rects)
        local used = 0
        for _, r in ipairs(rects) do
            if r.plan then
                used = used + 1
                local b = pieces[used] or newPiece(plan, mark)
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
                -- An element that is not on screen now is faint.
                b:SetAlpha(r.shown and 1 or 0.45)
                b.text:SetText(L(r.label))
                b:Show()
            end
        end
        for i = used + 1, #pieces do pieces[i]:Hide() end
        -- Texts from the top piece down: the name where it fits and nothing covers it, else the
        -- number, else nothing (the list below names every part).
        local taken = {}
        local function free(x, y, w)
            for _, o in ipairs(taken) do
                if x < o[1] + o[3] and o[1] < x + w and y < o[2] + o[4] and o[2] < y + 12 then return false end
            end
            return true
        end
        for i = used, 1, -1 do
            local b = pieces[i]
            local x, y, w, h = b.box[1], b.box[2], b.box[3], b.box[4]
            local tw = b.text:GetStringWidth()
            if not tw or tw < 1 then tw = #b.text:GetText() * 6 end
            local nw = 16  -- room for two digits
            local ty = y + h / 2 - 6
            local named = tw + 8 <= w and free(x + (w - tw) / 2, ty, tw)
            local numbered = not named and free(x + (w - nw) / 2, ty, nw)
            b.text:SetShown(named)
            b.num:SetShown(numbered)
            b.rect.named = named
            taken[#taken + 1] = b.box
            local sw = named and tw or (numbered and nw)
            if sw then taken[#taken + 1] = { x + (w - sw) / 2, ty, sw, 12 } end
        end

        -- The list: only what has no name on the plan, numbered, and what is not on the plan (a dash).
        local listTop = TOP + ph + 16
        local n, at, longest = 0, 0, 0
        for ci, col in ipairs(cols) do
            local ri = 0
            for _, r in ipairs(col) do
                if not r.named then
                    ri, at = ri + 1, at + 1
                    if r.plan then n = n + 1 end
                    local b = items[at] or newItem(f, colW - 10, mark)
                    items[at] = b
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", (ci - 1) * colW - 6, -listTop - 40 - (ri - 1) * ITEM_H)
                    b.rect = r
                    local ink = r.plan and C.inkSoft or C.dimmer
                    b.num:SetText(r.plan and tostring(n) or "–")
                    b.text:SetText(L(r.label))
                    b.text:SetTextColor(ink[1], ink[2], ink[3])
                    b:Show()
                    for _, piece in ipairs(pieces) do
                        if piece.rect == r then piece.num:SetText(tostring(n)) end
                    end
                end
            end
            colHeads[ci]:ClearAllPoints()
            colHeads[ci]:SetPoint("TOPLEFT", (ci - 1) * colW, -listTop - 22)
            colHeads[ci]:SetShown(ri > 0)
            longest = math.max(longest, ri)
        end
        for i = at + 1, #items do items[i]:Hide() end
        listHead:ClearAllPoints()
        listHead:SetPoint("TOPLEFT", 0, -listTop)
        listHead:SetShown(at > 0)
        if at == 0 then listTop = listTop - 56 end

        local rowsTop = listTop + 40 + longest * ITEM_H + 34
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
            row.button:SetText(L(n[3]))
            row.button:SetHot(n[5] and true or false)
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
    f:SetHeight(MAX_H)
    return f
end
