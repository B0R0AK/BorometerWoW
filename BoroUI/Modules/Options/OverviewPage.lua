local _, ns = ...
local L = ns.L

-- Settings page "Übersicht": a plan of the player's own screen. Every element of the move mode
-- stands where it is on screen; a click opens its settings. Below: things that wait for the player.
local P = {}
ns.OverviewPage = P
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

-- TOP: where the plan starts under status line and caption.
local MIN_W, MIN_H, MAX_H, ROW_H, TOP = 20, 14, 380, 30, 78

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

-- Every element as shares of the screen: { id, label, x, y, w, h, shown }, x and y from the top left.
-- Hidden ones come first, then the biggest, so shown and small ones lie on top.
function P.Rects()
    local out = {}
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
        out[#out + 1] = { id = id, label = entry.label, x = left * k / sw, y = 1 - (bottom + h) * k / sh,
            w = w * k / sw, h = h * k / sh, shown = onScreen(id, f) }
    end)
    table.sort(out, function(a, b)
        if a.shown ~= b.shown then return b.shown end
        local aa, ab = a.w * a.h, b.w * b.h
        if aa ~= ab then return aa > ab end
        return a.id < b.id
    end)
    return out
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

-- One element on the plan.
local function newPiece(plan, hover)
    local b = CreateFrame("Button", nil, plan)
    Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true, lit = true })
    b.pick = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true, base = 1 })
    b.pick:SetShown(false)
    b.text = Theme:Text(b, Theme.fs.micro, C.inkSoft, "labelBold")
    b.text:SetPoint("CENTER")
    b:SetScript("OnEnter", function(self)
        self.pick:SetShown(self.key ~= nil)
        hover(self.label)
    end)
    b:SetScript("OnLeave", function(self)
        self.pick:SetShown(false)
        hover(nil)
    end)
    b:SetScript("OnClick", function(self)
        if self.key then ns.Settings:Open(self.key, ns.Settings.AreaOf(self.key, self.id)) end
    end)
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
    local tip = Theme:Text(f, nil, C.dimmer, "hint")
    tip:SetPoint("TOPRIGHT", 0, -TOP + 19)
    local plan = CreateFrame("Frame", nil, f)
    Theme:Plate(plan, { radius = R.nest, fill = C.pitch, ring = C.hairStrong, keepRing = true })
    local function hover(label)
        local ink = label and C.lite or C.dimmer
        tip:SetText(L(label or "Ein Klick auf ein Teil öffnet seine Einstellungen"))
        tip:SetTextColor(ink[1], ink[2], ink[3])
    end
    local noticeHead = caption(f, "Hinweise")
    local none = Theme:Text(f, nil, C.dimmer, "hint")
    none:SetText(L("Nichts offen."))

    local pieces, rows = {}, {}
    f.pieces, f.rows, f.plan = pieces, rows, plan  -- tests
    function f:Refresh()
        name:SetText(ns.Config:ProfileName() or "")
        local surface = ns.Look.inUse and ns.Look.inUse.surface
        for _, e in ipairs(ns.Look.SURFACES) do
            if e[1] == (surface or "bronze") then theme:SetText(L("Profil · Farbthema %s"):format(L(e[2]))) end
        end
        local on, all = 0, 0
        for _, m in ipairs(ns.ModulesPage.MODULES) do
            all = all + 1
            if ns.ModulesPage.FeatureOn(m[1]) then on = on + 1 end
        end
        modCount:SetText(tostring(on))
        modText:SetText(L("von %d Modulen an"):format(all))
        hover(nil)

        -- The plan keeps the shape of the screen.
        local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
        local ratio = sw and sh and sw > 0 and sh / sw or 9 / 16
        local pw, ph = width, math.floor(width * ratio)
        if ph > MAX_H then pw, ph = math.floor(MAX_H / ratio), MAX_H end
        plan:SetSize(pw, ph)
        plan:ClearAllPoints()
        plan:SetPoint("TOPLEFT", math.floor((width - pw) / 2), -TOP)
        local rowsTop = TOP + ph + 34
        noticeHead:ClearAllPoints()
        noticeHead:SetPoint("TOPLEFT", 0, -rowsTop + 18)
        none:ClearAllPoints()
        none:SetPoint("TOPLEFT", 0, -rowsTop - 4)

        local rects = P.Rects()
        for i, r in ipairs(rects) do
            local b = pieces[i] or newPiece(plan, hover)
            pieces[i] = b
            -- Kept inside the plan and big enough to hit.
            local w, h = math.max(MIN_W, r.w * pw), math.max(MIN_H, r.h * ph)
            local x = math.max(0, math.min(pw - w, r.x * pw))
            local y = math.max(0, math.min(ph - h, r.y * ph))
            b:SetSize(w, h)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", plan, "TOPLEFT", x, -y)
            b:SetFrameLevel(plan:GetFrameLevel() + i)
            b.id, b.label, b.key = r.id, r.label, ns.Mover.PageOf(r.id)
            -- An element that is not on screen now is faint.
            b:SetAlpha(r.shown and 1 or 0.45)
            b.text:SetText(L(r.label))
            b.box = { x, y, w, h }
            b:Show()
        end
        -- Names from the top piece down: a name shows only if it fits its piece and nothing covers it.
        local taken = {}
        for i = #rects, 1, -1 do
            local b = pieces[i]
            local x, y, w, h = b.box[1], b.box[2], b.box[3], b.box[4]
            local tw = b.text:GetStringWidth()
            if not tw or tw < 1 then tw = #b.text:GetText() * 6 end
            local tx, ty = x + (w - tw) / 2, y + h / 2 - 6
            local free = tw + 6 <= w
            for _, o in ipairs(taken) do
                if free and tx < o[1] + o[3] and o[1] < tx + tw and ty < o[2] + o[4] and o[2] < ty + 12 then free = false end
            end
            b.text:SetShown(free)
            taken[#taken + 1] = b.box
            if free then taken[#taken + 1] = { tx, ty, tw, 12 } end
        end
        for i = #rects + 1, #pieces do pieces[i]:Hide() end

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
