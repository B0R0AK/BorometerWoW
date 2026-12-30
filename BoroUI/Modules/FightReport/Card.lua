local _, ns = ...
local L = ns.L

-- The card of one fight. Opened by hand it stays until it is closed or a fight begins; opened by itself
-- it fades (an animation of the game, no OnUpdate) and waits while the mouse is over it.
local M = ns.FightReport
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

local Card = { WIDTH = 400, HEAD = 36 }
M.Card = Card

local W, HEAD, PAD, ROWS, ROW = Card.WIDTH, Card.HEAD, 14, 4, 23
local HERO, VALUES, SPELLS, FOOT = HEAD + 40, HEAD + 92, HEAD + 138, 34  -- from the top edge; FOOT: its height
local card, fade

-- Small capitals; the font has only capitals, so any language works.
function M.Caps(parent, size, color)
    local fs = Theme:Text(parent, nil, color or C.dim, "label")
    fs:SetFont(Theme.caps, size or Theme.fs.micro, Theme:Flags(""))
    return fs
end
-- A number in gold without an outline.
function M.Number(parent, size)
    local fs = Theme:Display(parent, "headline", C.gold)
    fs:SetFont(Theme.display, size, Theme:Flags(""))
    return fs
end
function M.Line(parent, y)
    local t = parent:CreateTexture(nil, "BORDER")
    t:SetTexture(Theme.bar)
    t:SetVertexColor(unpack(C.hairStrong))
    Theme:PixelLine(t, true)
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -y)
    t:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -PAD, -y)
    return t
end

local function spellName(id)
    local ok, name = pcall(C_Spell.GetSpellName, id)
    return ok and ns.IsPlain(name) and name or L("Unbekannter Zauber")
end

local function spellRow(i)
    local b = CreateFrame("StatusBar", nil, card)
    b:SetSize(W - 2 * PAD, ROW - 4)
    b:SetPoint("TOPLEFT", PAD, -(SPELLS + 14 + (i - 1) * ROW))
    b:SetStatusBarTexture(Theme.bar)
    b:SetStatusBarColor(C.deep[1], C.deep[2], C.deep[3], 0.6)  -- quiet bronze: gold is for numbers
    Theme:Plate(b, { fill = C.pitch, ring = false })
    b.name = Theme:Text(b, nil, C.text, "labelBold")
    b.name:SetPoint("LEFT", 7, 0)
    b.name:SetPoint("RIGHT", b, "RIGHT", -120, 0)
    b.name:SetJustifyH("LEFT")
    b.amount = M.Number(b, Theme.fs.md)
    b.amount:SetPoint("RIGHT", -62, 0)
    b.change = Theme:Text(b, nil, C.dim, "hint")
    b.change:SetPoint("RIGHT", -7, 0)
    return b
end

local function build()
    -- Named, so Escape closes it (UISpecialFrames needs a global name).
    card = CreateFrame("Button", "BoroUIFightCard", UIParent)
    card:Hide()
    card:SetClampedToScreen(true)
    Theme:Plate(card, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true, keepRing = true,
        window = true })
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BoroUIFightCard") end

    card.title = M.Caps(card, Theme.fs.lg, C.text)
    card.title:SetPoint("LEFT", card, "TOPLEFT", PAD, -HEAD / 2)
    card.title:SetJustifyH("LEFT")
    if not Theme:OwnHead(card, card, HEAD, card.title, PAD) then M.Line(card, HEAD) end
    card.close = ns.UI.Glyph(card, "×", function() card:Hide() end)
    card.close:SetPoint("RIGHT", card, "TOPRIGHT", -5, -HEAD / 2)
    card.meta = Theme:Text(card, nil, C.dim, "label")
    card.meta:SetPoint("RIGHT", card.close, "LEFT", -2, 0)

    card.big = M.Number(card, 54)
    card.big:SetPoint("LEFT", card, "TOPLEFT", PAD, -HERO)
    card.kind = M.Caps(card, Theme.fs.sm, C.inkSoft)
    card.kind:SetPoint("LEFT", card.big, "RIGHT", 24, 18)
    card.rank = Theme:Text(card, Theme.fs.base, C.text, "label")
    card.rank:SetPoint("LEFT", card.big, "RIGHT", 24, 0)
    card.change = Theme:Text(card, nil, C.dim, "hint")
    card.change:SetPoint("LEFT", card.big, "RIGHT", 24, -17)

    card.values = {}
    for i, v in ipairs({ { "done", "Schaden" }, { "heal", "Heilung" }, { "taken", "Erlitten" },
        { "kicks", "Unterbrochen" }, { "deaths", "Tode" } }) do
        local x, fs = PAD + (i - 1) * 76, M.Number(card, Theme.fs.xl)
        fs:SetPoint("LEFT", card, "TOPLEFT", x, -VALUES)
        local word = M.Caps(card)
        word:SetPoint("LEFT", card, "TOPLEFT", x, -VALUES - 18)
        word:SetText(L(v[2]))
        card.values[v[1]] = fs
    end

    card.spellLine = M.Line(card, SPELLS - 12)
    card.spellHead = M.Caps(card)
    card.spellHead:SetPoint("LEFT", card, "TOPLEFT", PAD, -SPELLS)
    card.spellHead:SetText(L("Deine Zauber"))
    card.spellHint = Theme:Text(card, nil, C.dimmer, "hint")
    card.spellHint:SetPoint("RIGHT", card, "TOPRIGHT", -PAD, -SPELLS)
    card.rows = {}
    for i = 1, ROWS do card.rows[i] = spellRow(i) end

    local line = M.Line(card, 0)
    line:ClearAllPoints()
    line:SetPoint("BOTTOMLEFT", PAD, FOOT)
    line:SetPoint("BOTTOMRIGHT", -PAD, FOOT)
    card.more = Theme:Text(card, nil, C.text, "labelBold")
    card.more:SetPoint("RIGHT", card, "BOTTOMRIGHT", -PAD, FOOT / 2)
    card.more:SetText(L("Verlauf ›"))
    card.avoid = Theme:Text(card, nil, C.inkSoft, "label")
    card.avoid:SetPoint("LEFT", card, "BOTTOMLEFT", PAD, FOOT / 2)
    card.avoid:SetPoint("RIGHT", card.more, "LEFT", -10, 0)
    card.avoid:SetJustifyH("LEFT")

    fade = card:CreateAnimationGroup()
    card.fade = fade
    fade.out = fade:CreateAnimation("Alpha")
    fade.out:SetFromAlpha(1)
    fade.out:SetToAlpha(0)
    fade.out:SetDuration(0.6)
    fade:SetScript("OnFinished", function() card:Hide() end)

    local function enter()
        fade:Stop()
        card.more:SetTextColor(unpack(C.inkHi))
    end
    local function leave()
        if card:IsMouseOver() then return end  -- only went to the close button or back
        card.more:SetTextColor(unpack(C.text))
        if card.auto then fade:Play() end
    end
    for _, f in ipairs({ card, card.close }) do
        f:HookScript("OnEnter", enter)
        f:HookScript("OnLeave", leave)
    end
    card:SetScript("OnHide", function() fade:Stop() end)
    card:SetScript("OnClick", function() M.History.Open(card.report.key) end)
end

local function fill(report)
    local f, than = report.fight, M.Store.Compare(report)
    card.report = report
    card.title:SetWidth(0)  -- 0: as wide as its text
    card.title:SetText(report.name)
    if (card.title:GetStringWidth() or 0) > 230 then card.title:SetWidth(230) end
    local people = f.players and (f.players == 1 and L("1 Spieler") or L("%d Spieler"):format(f.players))
    card.meta:SetText(M.Clock(f.len) .. (people and " · " .. people or ""))
    card.big:SetText(M.Short(f.ps))
    card.kind:SetText(report.heal and L("Heilung pro Sekunde") or L("Schaden pro Sekunde"))
    card.rank:SetText(f.rank and L("Platz %d von %d · %d\194\160%% der Gruppe"):format(f.rank, f.players, math.floor(f.share * 100 + 0.5)) or "")
    card.change:SetText(than and L("%s zum letzten Kampf hier · Bestwert %s"):format(M.Change(f.ps, than.before.ps), M.Short(than.best.ps)) or "")
    for key, fs in pairs(card.values) do fs:SetText(M.Short(f[key])) end

    local n, compared = math.min(ROWS, #f.spells), false
    for i, row in ipairs(card.rows) do
        local s = f.spells[i]
        row:SetShown(s ~= nil)
        if s then
            row:SetMinMaxValues(0, f.spells[1][2])
            row:SetValue(s[2])
            row.name:SetText(spellName(s[1]))
            row.amount:SetText(M.Short(s[2]))
            -- Per second: a longer fight alone is no change.
            local change = M.Change(s[2] / f.len, than and than.spells[s[1]])
            row.change:SetText(change or "")
            compared = compared or change ~= nil
        end
    end
    card.spellHead:SetShown(n > 0)
    card.spellLine:SetShown(n > 0)
    card.spellHint:SetText(compared and (than.fights == 1 and L("zum letzten Kampf")
        or L("zum Schnitt der letzten %d"):format(than.fights)) or "")
    card.avoid:SetText(f.avoid and L("Vermeidbarer Schaden: %s durch „%s“"):format(M.Short(f.avoid[2]), spellName(f.avoid[1])) or "")
    card:SetSize(W, (n > 0 and SPELLS + 14 + n * ROW + 4 or SPELLS - 12) + FOOT)
end

-- Beside the history when that is open, else at the player's place.
function Card.Place()
    if not (card and card:IsShown()) then return end
    local win = M.History.Frame()
    card:ClearAllPoints()
    if win then
        card:SetPoint("TOPRIGHT", win, "TOPLEFT", -8, 0)
    else
        card:SetPoint("TOP", M.holder, "TOP", 0, 0)
    end
end

-- auto: it opened by itself and fades again.
function Card.Show(report, auto)
    if not card then build() end
    fade:Stop()
    card.auto = auto or false
    -- By hand it lies above BoroUI's settings window, by itself below other windows.
    card:SetFrameStrata(auto and "MEDIUM" or "FULLSCREEN_DIALOG")
    fill(report)
    card:Show()
    Card.Place()
    if auto then
        fade.out:SetStartDelay(M.cfg().showTime)
        if not card:IsMouseOver() then fade:Play() end
    end
end

-- True when a card was open.
function Card.Hide()
    if not (card and card:IsShown()) then return false end
    card:Hide()
    return true
end
