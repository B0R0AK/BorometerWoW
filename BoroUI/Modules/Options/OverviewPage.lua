local _, ns = ...
local L = ns.L

-- Settings page "Übersicht": a card of the character, then a plan of the player's own screen. Every element of the move mode
-- stands where it is on screen with its name: inside when it fits, else beside it with a fine
-- line. A click opens the element's settings. Last: things that wait for the player.
local P = {}
ns.OverviewPage = P
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

-- TOP: where the plan starts under card, profile line and caption.
local MIN_W, MIN_H, PLAN_H, ROW_H, TOP, CARD_H, FACE = 20, 14, 326, 30, 142, 92, 58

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

-- Things with settings but no fixed place on screen: { label, page, area }. They stand in a row under
-- the plan while the switch is on; one whose page already has an element on the plan is left out.
P.OTHERS = {
    { "Weltkarte", "worldmap" }, { "Tooltip", "tooltips" },
    { "Charakter, Talente, Taschen", "windows", "blizzard" },
    { "Chat", "chat" }, { "Damage Meter", "meter" }, { "Cooldowns", "cooldowns" },
}

P.away = false  -- also draw what is not on screen now (until the next reload)

-- The character for the card: { name, level, class, spec, guild, realm, itemLevel, professions };
-- professions is a list of { name, rank } for the two main ones. A field is nil where
-- the game does not tell. Only shown, never saved.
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
    c.professions = {}
    if GetProfessions and GetProfessionInfo then
        -- The game answers a number for each learned profession; the first two are the main ones.
        local first, second = GetProfessions()
        for _, index in ipairs({ first or false, second or false }) do
            if number(index) then
                local name, _, rank = GetProfessionInfo(index)
                if text(name) then table.insert(c.professions, { name, ns.IsPlain(rank) and type(rank) == "number" and rank or nil }) end
            end
        end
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

-- One element on the plan. Its name stands inside, or in b.tag beside it with the line b.lead.
local function newPiece(plan, mark)
    local b = CreateFrame("Button", nil, plan)
    Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true, lit = true })
    b.pick = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true, base = 1 })
    b.pick:SetShown(false)
    b.text = Theme:Text(b, Theme.fs.micro, C.inkSoft, "labelBold")
    b.text:SetPoint("CENTER")
    b.tag = CreateFrame("Button", nil, plan)
    b.tag.text = Theme:Text(b.tag, Theme.fs.micro, C.inkSoft, "labelBold")
    b.tag.text:SetPoint("CENTER")
    b.lead = b.tag:CreateTexture(nil, "ARTWORK")
    b.lead:SetTexture(Theme.bar)
    for _, hit in ipairs({ b, b.tag }) do
        hit:SetScript("OnEnter", function() mark(b.rect) end)
        hit:SetScript("OnLeave", function() mark(nil) end)
        hit:SetScript("OnClick", function() P.Open(b.rect) end)
    end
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

    -- The card: round portrait with the level on it, name, class, guild; right the item level.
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
    -- Long names end before the professions.
    for _, fs in ipairs({ who, class, guild }) do
        fs:SetWidth(250)
        fs:SetJustifyH("LEFT")
        if fs.SetWordWrap then fs:SetWordWrap(false) end
    end
    -- The two main professions with their skill, left of the item level.
    local jobHead = caption(card, "Berufe")
    jobHead:SetPoint("TOPRIGHT", -170, -14)
    local jobs = {}
    for i = 1, 2 do
        local rank = Theme:Display(card, "headline", C.gold)
        rank:SetPoint("TOPRIGHT", -170, -14 - i * 20)
        local name = Theme:Text(card, nil, C.inkSoft, "label")
        name:SetPoint("RIGHT", rank, "LEFT", -8, 0)
        jobs[i] = { name = name, rank = rank }
    end
    local gearHead = caption(card, "Gegenstandsstufe")
    gearHead:SetPoint("TOPRIGHT", -22, -14)
    local gear = Theme:Display(card, "verdict", C.gold)
    gear:SetPoint("TOPRIGHT", -22, -30)
    local gearSub = Theme:Text(card, nil, C.dimmer, "hint")
    gearSub:SetPoint("TOPRIGHT", -22, -56)
    gearSub:SetText(L("angelegt"))
    -- One quiet line: profile, colour theme, modules.
    local theme = Theme:Text(f, nil, C.dimmer, "hint")
    theme:SetPoint("TOPLEFT", 0, -CARD_H - 10)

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

    -- A name that found no room anywhere shows up while the pointer is on its element.
    local tip = CreateFrame("Frame", nil, plan)
    Theme:Plate(tip, { radius = R.control, fill = C.pitch, ring = C.gold, keepRing = true })
    tip.text = Theme:Text(tip, Theme.fs.micro, C.gold, "labelBold")
    tip.text:SetPoint("CENTER")
    tip:Hide()

    -- The element under the pointer turns gold: on the plan with line and name, and on screen.
    local pieces, rows = {}, {}
    local function mark(r)
        tip:Hide()
        for _, b in ipairs(pieces) do
            local on = r ~= nil and b.rect == r
            b.pick:SetShown(on)
            local ink, hair = on and C.gold or C.inkSoft, on and C.gold or C.hairStrong
            b.tag.text:SetTextColor(ink[1], ink[2], ink[3])
            b.lead:SetVertexColor(hair[1], hair[2], hair[3], hair[4] or 1)
            if on and b:IsShown() and not b.where then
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
        glow:SetShown(r ~= nil and sw ~= nil and sh ~= nil)
        if glow:IsShown() then
            glow:ClearAllPoints()
            glow:SetPoint("TOPLEFT", UIParent, "TOPLEFT", r.x * sw, -r.y * sh)
            glow:SetSize(r.w * sw, r.h * sh)
        end
    end

    -- The row under the plan.
    local sideHead = caption(f, "Ohne festen Platz")
    local side = {}
    for i, e in ipairs(P.OTHERS) do
        local b = CreateFrame("Button", nil, f)
        Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true, lit = true })
        b.pick = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true, base = 1 })
        b.pick:SetShown(false)
        b.text = Theme:Text(b, nil, C.inkSoft, "labelBold")
        b.text:SetPoint("LEFT", 10, 0)
        b.text:SetText(L(e[1]))
        b:SetSize((b.text:GetStringWidth() or 60) + 34, 26)
        b.arrow = Theme:Text(b, nil, C.dimmer, "labelBold")
        b.arrow:SetPoint("RIGHT", -10, 0)
        b.arrow:SetText("›")
        b.key = e[2]
        b:SetScript("OnEnter", function(self) self.pick:SetShown(true) end)
        b:SetScript("OnLeave", function(self) self.pick:SetShown(false) end)
        b:SetScript("OnClick", function() Settings:Open(e[2], e[3]) end)
        side[i] = b
    end
    f.side = side  -- tests
    local noticeHead = caption(f, "Hinweise")
    local none = Theme:Text(f, nil, C.dimmer, "hint")
    none:SetText(L("Nichts offen."))

    f.pieces, f.rows, f.plan, f.glow, f.theme, f.tip = pieces, rows, plan, glow, theme, tip
    f.card = { jobs = jobs, face = face, level = level, who = who, class = class, guild = guild, gear = gear, badge = badge }  -- tests
    function f:Refresh()
        local c = P.Character()
        if SetPortraitTexture then SetPortraitTexture(face, "player") end
        level:SetText(c.level and tostring(c.level) or "")
        badge:SetShown(c.level ~= nil)
        who:SetText((c.name or ""):upper())
        class:SetText(both(c.spec, c.class))
        guild:SetText(both(c.guild, c.realm))
        jobHead:SetShown(#c.professions > 0)
        for i, row in ipairs(jobs) do
            local p = c.professions[i]
            row.name:SetText(p and p[1] or "")
            row.rank:SetText(p and p[2] and tostring(p[2]) or "")
        end
        gear:SetText(c.itemLevel and tostring(c.itemLevel) or "")
        gearHead:SetShown(c.itemLevel ~= nil)
        gearSub:SetShown(c.itemLevel ~= nil)

        local on, all, colour = 0, 0, ""
        for _, m in ipairs(ns.ModulesPage.MODULES) do
            all = all + 1
            if ns.ModulesPage.FeatureOn(m[1]) then on = on + 1 end
        end
        local surface = ns.Look.inUse and ns.Look.inUse.surface or "bronze"
        for _, e in ipairs(ns.Look.SURFACES) do if e[1] == surface then colour = L(e[2]) end end
        theme:SetText(L("Profil %s · Farbthema %s · %d von %d Modulen an"):format(ns.Config:ProfileName() or "", colour, on, all))
        away:Refresh()
        mark(nil)

        -- The plan fills the page; it is stretched, so it is not the exact shape of the screen.
        -- With the switch on the plan is lower, so the row under it fits without scrolling.
        local pw, ph = width, P.away and PLAN_H - 60 or PLAN_H
        plan:SetSize(pw, ph)
        plan:ClearAllPoints()
        plan:SetPoint("TOPLEFT", 0, -TOP)

        local rects = P.Rects()
        -- The row wraps when the page is too narrow for all of them.
        local onPlan, x, line, rowTop = {}, 0, 0, TOP + ph + 34
        for _, r in ipairs(rects) do if r.key then onPlan[r.key] = true end end
        for _, b in ipairs(side) do
            b:SetShown(P.away and not onPlan[b.key])
            if b:IsShown() then
                b:ClearAllPoints()
                if x > 0 and x + b:GetWidth() > width then x, line = 0, line + 1 end
                b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -rowTop - line * 30)
                x = x + b:GetWidth() + 6
            end
        end
        sideHead:ClearAllPoints()
        sideHead:SetPoint("TOPLEFT", 0, -rowTop + 18)
        sideHead:SetShown(P.away and x > 0)
        local used = 0
        for _, r in ipairs(rects) do
            if r.shown or P.away then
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
                b.tag:SetAlpha(r.shown and 1 or 0.45)
                b.tag:SetFrameLevel(plan:GetFrameLevel() + #rects + 1)
                b.text:SetText(L(r.label))
                b.tag.text:SetText(L(r.label))
                b:Show()
            end
        end
        for i = used + 1, #pieces do
            pieces[i]:Hide()
            pieces[i].tag:Hide()
        end
        -- Names from the top piece down: inside where the name fits and nothing covers it.
        local taken = {}
        local function free(list, x, y, w, h)
            for _, o in ipairs(list) do
                if x < o[1] + o[3] and o[1] < x + w and y < o[2] + o[4] and o[2] < y + (h or 12) then return false end
            end
            return true
        end
        for i = used, 1, -1 do
            local b = pieces[i]
            local x, y, w, h = b.box[1], b.box[2], b.box[3], b.box[4]
            local tw = b.text:GetStringWidth()
            if not tw or tw < 1 then tw = #b.text:GetText() * 6 end
            local tx, ty = x + (w - tw) / 2, y + h / 2 - 6
            b.tw = tw
            -- Stacked bars overlap by a pixel or two on the plan: only the middle of the name must be free.
            b.where = tw + 8 <= w and free(taken, tx, ty + 3, tw, 6) and "in" or nil
            b.text:SetShown(b.where == "in")
            b.tag:Hide()
            taken[#taken + 1] = b.box
            if b.where then taken[#taken + 1] = { tx, ty, tw, 12 } end
        end
        -- The others: beside the piece, where no piece and no other name is, with a line to it.
        -- Tried right, left, below, above, first near, then further away.
        for i = used, 1, -1 do
            local b = pieces[i]
            local x, y, w, h, tw = b.box[1], b.box[2], b.box[3], b.box[4], b.tw
            local cx, cy = x + w / 2, y + h / 2
            for _, gap in ipairs(b.where and {} or { 10, 26 }) do
                -- Each try: where the name goes, then where the line goes.
                for _, c in ipairs({
                    { x + w + gap, cy - 6, x + w, cy, gap - 3, true },
                    { x - gap - tw, cy - 6, x - gap + 3, cy, gap - 3, true },
                    { cx - tw / 2, y + h + gap - 4, cx, y + h, gap - 5, false },
                    { cx - tw / 2, y - gap - 8, cx, y - gap + 5, gap - 5, false },
                }) do
                    local nx, ny = c[1], c[2]
                    if not b.where and nx >= 2 and nx + tw <= pw - 2 and ny >= 2 and ny + 12 <= ph - 2
                        and free(taken, nx - 3, ny, tw + 6) then
                        b.where = "out"
                        taken[#taken + 1] = { nx - 3, ny, tw + 6, 12 }
                        b.tag:SetSize(tw + 4, 14)
                        b.tag:ClearAllPoints()
                        b.tag:SetPoint("TOPLEFT", plan, "TOPLEFT", nx - 2, -(ny - 1))
                        Theme:PixelLine(b.lead, c[6])
                        if c[6] then b.lead:SetWidth(c[5]) else b.lead:SetHeight(c[5]) end
                        b.lead:ClearAllPoints()
                        b.lead:SetPoint("TOPLEFT", plan, "TOPLEFT", c[3], -c[4])
                        b.tag:Show()
                    end
                end
            end
        end

        local rowsTop = rowTop + (sideHead:IsShown() and (line + 1) * 30 + 30 or 0)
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
    f:SetHeight(PLAN_H)
    return f
end
