local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Tooltips": an invented player, item and NPC. A drawing
-- after the same settings as the real tooltips (Skins/Tooltips.lua, TooltipHead.lua, Modules/Tooltips);
-- those need Blizzard's tooltip, which stays untouched.
local V = {}
ns.TooltipPreview = V
local Theme = ns.Theme
local C = Theme.color
local PAD, GAP, WIDE = 10, 16, 21  -- room inside, between the two, width in font sizes
local DOT = " \194\183 "
local SCENES = { { "both", "Beide" }, { "unit", "Spieler" }, { "item", "Gegenstand" }, { "npc", "NPC" } }

-- A line: part, left text, its ink, right text, its ink, and what is special about it:
-- { rule: a hairline above, bar: a red strip behind, big: the left text as a large number,
--   small: points under the text size (capitals in "Plakat"), own: small in every design, on both sides,
--   right: the part of the right text }.
local function unitLines(o)
    local mage = Theme.series[1]
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS.MAGE
    if c then mage = { c.r, c.g, c.b } end
    local name = o.title and L("Erzmagier Borok") or "Borok"
    if o.realm ~= "hide" then name = name .. (o.realm == "short" and " (*)" or "-Nebelforst") end
    local out = { { "name", name, o.classColor and mage or C.text } }
    local function add(...) out[#out + 1] = { ... } end
    add("guild", "<Eisenwacht>", o.guildOwn and C.info or C.text, o.guildRank and L("Veteran") or nil, C.dim)
    local kind, faction = L("Zwerg Magier"), L("Allianz")
    if o.playerLine then
        add("kind", kind .. (o.faction ~= "hide" and DOT .. faction or ""), C.dim)
    else
        add("kind", kind, C.text)
        if o.faction ~= "hide" then add("kind", faction, o.faction == "dim" and C.dimmer or C.text) end
    end
    local first = #out + 1
    if o.target then add("target", L("Ziel"), C.dim, L("DICH"), C.neg) end
    if o.targetedBy then add("target", L("Im Ziel von"), C.dim, "Lunaria, Tannenhall", C.text) end
    if o.mount then add("mount", L("Reittier"), C.dim, L("Schwarzer Widder"), C.text) end
    return out, first, mage
end
local function npcLines(o, ids)
    local out = { { "name", "Borok", C.pos }, { "guild", "<" .. L("Rüstmeister") .. ">", C.text } }
    local level, kind = L("Stufe %d"):format(72), L("Humanoid")
    -- "Plakat" has the level as its number: the line keeps the kind alone.
    if o.kindLine then out[3] = { "kind", ns.TooltipSkin.Poster() and kind or level .. DOT .. kind, C.dim }
    else out[3], out[4] = { "kind", level, C.text }, { "kind", kind, C.text } end
    local first = #out + 1
    if o.target then out[#out + 1] = { "target", L("Ziel"), C.dim, L("DICH"), C.neg } end
    if ids then out[#out + 1] = { "ids", "ID", C.dim, "31146", C.text } end
    return out, first, C.pos
end
-- An invented weapon the invented mage cannot use, and two lines as another addon would add them.
local function itemLines(o, ids)
    local epic = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[4]
    epic = epic and { epic.r, epic.g, epic.b } or Theme.series[8]
    local quiet = o.quietLines and C.dim or C.text
    local mace = L("Streitkolben")
    local out = { { "item", L("Streitkolben der Eisenwacht"), epic }, { "quiet", L("Waffenhand"), quiet, mace, C.neg } }
    local function add(...) out[#out + 1] = { ... } end
    if o.cannotUse then add("warn", L("Nicht anlegbar: %s nicht erlernt"):format(mace), C.neg, nil, nil, { bar = true }) end
    if o.dpsLine then add("dps", "86.4", C.gold, L("Schaden pro Sekunde"), C.dim, { big = true, small = 1, own = true }) end
    add("item", "112 - 208 " .. L("Schaden"), C.text, L("Angriffstempo") .. " 2.60", C.text)
    add("item", "+412 " .. L("Intelligenz"), C.text)
    if o.questItem then add("quest", L("Benötigt für"), C.dim, L("Alte Rüstung") .. " (3/8)", C.text, { small = 1 }) end
    -- Calm: both under the heading in one colour. Otherwise as such lines come: yellow and blue.
    local calm = o.quietOthers
    if calm then add("others", L("Andere Addons"), C.dimmer, nil, nil, { rule = true, small = 2, own = true }) end
    add(calm and "item" or "others", L("Händlerpreis"), calm and C.dim or Theme.difficulty.fair, "12 g 40 s", calm and C.inkSoft or C.text,
        { rule = not calm })
    add("item", L("Sammlung"), calm and C.dim or C.info, "3 / 8", calm and C.inkSoft or C.info)
    local id, owned = ids and L("Gegenstand-ID") .. " 212065", o.itemCount and L("Im Besitz") .. " 1 (" .. L("Bank") .. " 2)"
    if id then add("ids", id, C.dimmer, owned or nil, C.dimmer, { rule = true, small = 1, own = true, right = "count" })
    elseif owned then add("count", owned, C.dimmer, nil, nil, { rule = true, small = 1, own = true }) end
    return out, nil, epic
end

-- The parts of the design "Plakat", made when it is chosen first: the real surface and edge (TooltipPoster.lua).
local function posterParts(t)
    if not t.poster then
        t.poster = ns.TooltipSkin.PosterParts(t)
        t.kit = ns.OwnFramesModule.Slant.Kit(t)
        t.kit.slope = ns.TooltipSkin.STRIP_SLOPE
    end
    return t.poster
end

local function card(v)
    local t = CreateFrame("Frame", nil, v.stage)
    t.plate = Theme:Plate(t, { radius = Theme.radius.nest, grad = Theme.grad.surfTip, ring = C.hairStrong, lit = true, keepRing = true })
    t.lines = {}
    t.num = Theme:Text(t, 14, C.gold, "headline")
    t.percent = Theme:Text(t, 11, C.inkSoft, "headline")
    t.percent:SetPoint("RIGHT", t.num, "LEFT", -6, 0)
    local function strip()
        local s = t:CreateTexture(nil, "ARTWORK")
        s:SetTexture(Theme.bar)
        return s
    end
    t.rule, t.foot, t.track, t.health = strip(), strip(), strip(), strip()
    t.feet, t.warn = { t.foot, strip(), strip() }, t:CreateTexture(nil, "BORDER")
    t.warn:SetTexture(Theme.bar)
    return t
end

local PERCENT = "64\194\160%"
-- Paints one tooltip; number: the gold one; health: it has a health bar. Returns its size.
local function paint(t, lines, first, ink, number, health)
    local o, info = ns.Config:Get("tooltips"), ns.Config:Get("tipinfo")
    local size = o.font and (tonumber(o.size) or 11) or 12
    local w, gap, y = size * WIDE, ns.TooltipSkin.Gap(), PAD
    local edge = o.outline ~= "all" and o.outline or nil
    local poster, tall = o.design == "poster", 0
    local band, more = o.band or poster, poster and ns.TooltipSkin.POSTER_MORE or 2
    -- small: capitals, this much smaller than the text (a kind or a value in "Plakat"); big: a large number.
    local function text(fs, head, c, s, small, big, own)
        small = o.font and (poster or own) and small
        local face = head and (poster and Theme.caps or Theme.bodyBold) or small and poster and Theme.caps or Theme.body
        if big then face = Theme.display end
        Theme:ApplyOutline(fs, face, math.max(9, size + (big and 6 or head and more or -(small or 0))), edge, "", 1)
        fs:SetTextColor(c[1], c[2], c[3])
        fs:SetText(s)
    end
    t.rule:SetShown(o.band and not poster)
    for _, foot in ipairs(t.feet) do foot:Hide() end
    t.warn:Hide()
    t.at = {}
    local feet = 0
    for i, line in ipairs(lines) do
        local opt = line[6] or {}
        local r = t.lines[i]
        if not r then
            r = CreateFrame("Frame", nil, t)
            r.left, r.right = Theme:Text(r, nil, C.text, "label"), Theme:Text(r, nil, C.text, "label")
            r.left:SetPoint("LEFT")
            r.right:SetPoint("RIGHT")
            t.lines[i] = r
        end
        local h = math.floor((size + (opt.big and o.font and 6 or i == 1 and more or 0)) * 1.2 + 0.5)
        r:SetPoint("TOPLEFT", PAD, -y)
        r:SetSize(w - PAD * 2, h)
        local kind = line[1] == "kind" and #lines[i] == 3 and info[health == "npc" and "kindLine" or "playerLine"]
        kind = kind or line[1] == "quiet" and info.quietLines
        local small = kind and 2 or opt.small or first and i >= first and 1
        text(r.left, i == 1, line[3], line[2], (kind or opt.own) and small, opt.big and o.font, opt.own)
        text(r.right, false, line[5] or C.text, line[4] or "", small, nil, opt.own)
        r:Show()
        t.at[line[1]] = t.at[line[1]] or (opt.right and r.left or r)
        if opt.right then t.at[opt.right] = r.right end
        local x = poster and PAD or 1
        if (i == first or opt.rule) and info.foot then
            feet = feet + 1
            local foot = t.feet[feet]
            foot:ClearAllPoints()
            foot:SetPoint("TOPLEFT", x, -y + 1)
            foot:SetSize(w - x * 2, 1)
            foot:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4])
            foot:Show()
        end
        if opt.bar then
            t.warn:ClearAllPoints()
            t.warn:SetPoint("TOPLEFT", x, -y + 1)
            t.warn:SetSize(w - x * 2, h + 2)
            t.warn:SetVertexColor(C.neg[1], C.neg[2], C.neg[3], 0.16)
            t.warn:Show()
        end
        y = y + h + gap
        if i == 1 then
            tall = PAD + h
            t.rule:ClearAllPoints()
            t.rule:SetPoint("TOPLEFT", 1, -y + math.floor(gap / 2) + 1)
            t.rule:SetSize(w - 2, health and 2 or 1)
        end
    end
    for i = #lines + 1, #t.lines do t.lines[i]:Hide() end
    y = y - gap + PAD
    t:SetSize(w, y)
    local coloured = o.edge ~= "off"
    t.rule:SetVertexColor(ink[1], ink[2], ink[3], coloured and 0.85 or 0.2)
    t.plate:SetFill(Theme.grad.surfTip, o.alpha)
    -- Without the head line the ring carries the colour.
    if band or not coloured then t.plate:SetRing(C.hairStrong) else t.plate:SetRing(ink, 0.85) end
    Theme:SetRole(t.num, "headline", C.gold, poster and math.floor(tall * 0.8) or 14)
    if poster then Theme:ApplyOutline(t.num, Theme.display, math.floor(tall * 0.8), "outlineshadow") end
    t.num:SetPoint("RIGHT", t, "TOPRIGHT", -PAD, poster and -tall / 2 or -PAD - math.floor((size + 2) * 0.6))
    local percent = health and info.healthText
    t.num:SetText(band and (percent and not poster and PERCENT or number) or "")
    t.percent:SetText(percent and poster and PERCENT or "")
    t.plate:SetShown(not poster)
    if poster or t.poster then
        local s, TS = posterParts(t), ns.TooltipSkin
        s.back:SetShown(poster)
        s.edge:SetShown(poster)
        TS.PosterFill(s, o.alpha)
        if coloured then TS.PosterEdge(s, ink[1], ink[2], ink[3]) else TS.PosterEdge(s) end
    end
    -- The health: on the head line, at the foot or under the tooltip.
    local on = health and o.bar ~= "off"
    t.track:SetShown(on)
    t.health:SetShown(on)
    if on then
        local below = o.bar == "below"
        local x = below and 4 or poster and PAD or o.band and 1 or 9
        local high = below and 4 or poster and ns.TooltipSkin.STRIP or 2
        t.track:ClearAllPoints()
        if below then t.track:SetPoint("TOPLEFT", t, "BOTTOMLEFT", x, -3)
        elseif poster then t.track:SetPoint("TOPLEFT", PAD, ns.TooltipSkin.StripUp(gap) - tall)
        elseif o.band then t.track:SetPoint("TOPLEFT", t.rule, "TOPLEFT")
        else t.track:SetPoint("BOTTOMLEFT", x, 4) end
        t.track:SetSize(w - x * 2, high)
        t.track:SetVertexColor(C.wellDeep[1], C.wellDeep[2], C.wellDeep[3], 1)
        t.health:ClearAllPoints()
        t.health:SetPoint("TOPLEFT", t.track, "TOPLEFT")
        t.health:SetPoint("BOTTOMLEFT", t.track, "BOTTOMLEFT")
        t.health:SetWidth((w - x * 2) * 0.64)
        local life = poster and coloured and ink or C.pos
        t.health:SetVertexColor(life[1], life[2], life[3], 1)
        if t.kit then
            local Slant, plan = ns.OwnFramesModule.Slant, {}
            if poster then
                local ends = { Slant.Ends(t.kit, "track", t.track, high) }
                plan[t.track], plan[t.health] = ends, ends
            end
            Slant.Cut(t.kit, plan)
        end
    end
    return w, y
end

function V.Build(head, page)
    local function draw(v, scene)
        local o, info, parts = ns.Config:Get("tooltips"), ns.Config:Get("tipinfo"), v.parts
        local Over = ns.HeadPreview.Over
        local ids = ns.Config:Get("spellids").tooltips
        local unitOn, itemOn = scene ~= "item", scene == "both" or scene == "item"
        v.unit:SetShown(unitOn)
        v.item:SetShown(itemOn)
        local w, h, x = 0, 0, 0
        if unitOn then
            local lines, first, ink
            if scene == "npc" then lines, first, ink = npcLines(info, ids) else lines, first, ink = unitLines(info) end
            w, h = paint(v.unit, lines, first, ink, scene == "npc" and "72" or "80", scene == "npc" and "npc" or "player")
            v.unit:SetPoint("TOPLEFT")
            x = itemOn and w + GAP or 0
        end
        if itemOn then
            local lines, first, ink = itemLines(info, ids)
            local wide, high = paint(v.item, lines, first, ink, "684")
            v.item:SetPoint("TOPLEFT", x, 0)
            w, h = x + wide, math.max(h, high)
        end
        local unit, item = unitOn and v.unit or nil, itemOn and v.item or nil
        for _, key in ipairs({ "name", "guild", "kind", "target", "mount" }) do Over(parts[key], unit and unit.at[key]) end
        for _, key in ipairs({ "quiet", "count", "quest", "warn", "dps", "others" }) do Over(parts[key], item and item.at[key]) end
        Over(parts.ids, item and item.at.ids or unit and unit.at.ids or nil)
        Over(parts.ground, unit or item)
        Over(parts.place, item or unit)
        Over(parts.number, unit and (o.band or o.design == "poster") and unit.num or nil)
        Over(parts.health, unit and unit.track:IsShown() and unit.track or nil)
        Over(parts.font, (item or unit).lines[3])
        return w, h + (o.bar == "below" and unitOn and 8 or 0), o.scale,
            not ns.ModulesPage.FeatureOn("Tooltips") and "BoroUIs Tooltips sind aus. Der Schalter steht oben neben dem Titel." or nil
    end
    local v = ns.HeadPreview.New(head, page, draw, nil, SCENES)
    v.unit, v.item = card(v), card(v)
    v.Part("ground", "Aussehen", nil, { "Deckkraft", "Zeilenabstand", "Zeilen anderer Addons absetzen" })
    v.Part("place", "Größe und Platz")
    v.Part("name", "Einheiten", "Name", { "Spielernamen in Klassenfarbe", "Titel im Namen zeigen", "Realm im Namen" })
    v.Part("guild", "Einheiten", "Gilde", { "Gildenrang zeigen", "Eigene Gilde hervorheben" })
    v.Part("kind", "Einheiten", "Volk und Klasse", { "Volk und Klasse in einer Zeile", "Fraktions- und PvP-Zeile" })
    v.Part("target", "Einheiten", "Ziel", { "Ziel der Einheit zeigen", "Im Ziel der Gruppe zeigen" })
    v.Part("mount", "Einheiten", "Reittier", { "Reittier zeigen" })
    v.Part("quiet", "Gegenstände", nil, { "Nebenzeilen leiser" })
    v.Part("count", "Gegenstände", "Im Besitz", { "Anzahl im Besitz" })
    v.Part("quest", "Gegenstände", "Quest", { "Passende Quest zeigen" })
    v.Part("warn", "Gegenstände", "Nicht anlegbar", { "Nicht anlegbar zeigen" })
    v.Part("dps", "Gegenstände", "Schaden pro Sekunde", { "Schaden pro Sekunde groß" })
    v.Part("others", "Gegenstände", "Andere Addons", { "Zeilen anderer Addons beruhigen" })
    v.Part("ids", "Auren und IDs", nil, { "IDs zeigen" })
    v.Part("font", "Schrift")
    v.Part("number", "Aussehen", "Zahl im Kopf", { "Kopfzeile mit Linie", "Leben in Prozent" })
    v.Part("health", "Aussehen", "Lebensbalken", { "Lebensbalken" })
    return v
end
