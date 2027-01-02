local ns = BoroUI_NS
local L = ns.L

-- The pictures in the head of the pages "Abklingzeiten" and "Swingtimer": Blizzard's symbols and bars as plain frames
-- with invented spells, painted by the functions of the skins (Skins/CooldownManager.lua, SwingTimer.lua).
local V = {}
ns.CooldownPreview = V
local Theme = ns.Theme
local ICON = "Interface\\Icons\\"
local GAP, SPACE = 6, 18
local BAR_W, BAR_H, BAR_GAP = 220, 30, 6  -- Blizzard's sizes (CooldownViewer.xml)
-- Viewer: size of its symbols, then one symbol each: icon, seconds, stack.
local ICONS = {
    essential = { 50, { "Spell_Fire_Fireball02", "8" }, { "Spell_Frost_FrostBolt02", nil, "2" }, { "Ability_Warrior_Charge", "24" } },
    utility = { 30, { "Spell_Nature_HealingTouch", "45" }, { "Ability_Warrior_OffensiveStance" }, { "Spell_Frost_FrostBolt02", "12" },
        { "Spell_Fire_Fireball02" } },
    buffIcons = { 40, { "Spell_Nature_HealingTouch", "9", "3" }, { "Ability_Warrior_OffensiveStance", "31" } },
}
local BARS = { { "Spell_Fire_Fireball02", "Glut", "7", 0.7, "4" }, { "Spell_Nature_HealingTouch", "Ruhiger Atem", "18", 0.4 } }

local function label(parent)
    return parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
end
local function holder(parent, size, file)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.Icon = f:CreateTexture(nil, "ARTWORK", nil, 0)
    f.Icon:SetAllPoints()
    f.Icon:SetTexture(ICON .. file)
    return f
end
-- The skin paints a symbol once per change; here every drawing counts.
local function again(f)
    local d = ns.CooldownSkin.Deco(f)
    if d then d.v = nil end
end

local function iconRow(v, view)
    local spec = ICONS[view.key]
    local size = spec[1]
    local row = CreateFrame("Frame", nil, v.stage)
    row:SetSize((#spec - 1) * (size + GAP) - GAP, size)
    for i = 2, #spec do
        local b = holder(row, size, spec[i][1])
        b:SetPoint("LEFT", (i - 2) * (size + GAP), 0)
        -- The swipe stands still: its dark half.
        b.swipe = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.swipe:SetVertexColor(0, 0, 0, 0.6)
        b.swipe:SetPoint("TOPRIGHT")
        b.swipe:SetPoint("BOTTOMLEFT", b, "BOTTOM")
        b.swipe:SetTexCoord(0.5, 1, 0, 1)
        b.swipe:SetShown(spec[i][2] ~= nil)
        b.number, b.stack = label(b), label(b)
        b.number:SetPoint("CENTER")
        b.number:SetText(spec[i][2] or "")
        b.stack:SetPoint("BOTTOMRIGHT", -2, 2)
        b.stack:SetText(spec[i][3] or "")
        row[i - 1] = b
    end
    return row
end

local function barRow(v)
    local row = CreateFrame("Frame", nil, v.stage)
    row:SetSize(BAR_W, #BARS * (BAR_H + BAR_GAP) - BAR_GAP)
    for i, spec in ipairs(BARS) do
        local f = CreateFrame("Frame", nil, row)
        f:SetSize(BAR_W, BAR_H)
        f:SetPoint("TOP", 0, -(i - 1) * (BAR_H + BAR_GAP))
        f.Icon = holder(f, BAR_H, spec[1])
        f.Icon:SetPoint("LEFT")
        f.Icon.Applications = label(f.Icon)
        f.Icon.Applications:SetPoint("BOTTOMRIGHT", -2, 2)
        f.Icon.Applications:SetText(spec[5] or "")
        local b = CreateFrame("StatusBar", nil, f)
        b:SetHeight(19)
        b:SetPoint("LEFT", f.Icon, "RIGHT", 2, 0)
        b:SetPoint("RIGHT")
        b:SetMinMaxValues(0, 1)
        b:SetValue(spec[4])
        b.Name, b.Duration = label(b), label(b)
        b.Name:SetPoint("LEFT", 5, 0)
        b.Name:SetText(L(spec[2]))
        b.Duration:SetPoint("RIGHT", -8, 0)
        b.Duration:SetText(spec[3])
        f.Bar = b
        row[i] = f
    end
    return row
end

local function draw(v)
    local CD, o = ns.CooldownSkin, ns.Config:Get("cooldowns")
    local shape = o.shape == "round" and "round" or "rounded"
    for _, view in ipairs(CD.VIEWERS) do
        local row = v.rows[view.key]
        -- Without the skin the game shows Blizzard's look: pale.
        row:SetAlpha(o.show[view.key] ~= false and 1 or ns.HeadPreview.PALE)
        for _, b in ipairs(row) do
            again(b)
            if view.bars then
                again(b.Icon)
                CD.Bar(b, view)
            else
                CD.Icon(b, b.Icon, nil, b.stack, nil, view)
                b.number:SetFontObject(CD.NumberFont(view))
                b.swipe:SetTexture(Theme.minimapShape[shape].fill)
                b.swipe:SetAlpha(1)  -- the skin hides every texture of the frame it does not know
            end
        end
    end
    local r, parts, Over = v.rows, v.parts, ns.HeadPreview.Over
    for key, row in pairs(r) do Over(parts[key], row) end
    Over(parts.shape, r.essential[2])
    Over(parts.number, r.essential[1].number)
    Over(parts.stack, r.essential[2].stack)
    Over(parts.fill, r.buffBars[1].Bar)
    Over(parts.text, r.buffBars[1].Bar.Name)
    local reason = not ns.Skin:IsEnabled("CooldownManager")
        and "Der BoroUI-Skin für Blizzards Cooldown Manager ist aus. Der Schalter steht oben neben dem Titel." or nil
    local left = math.max(r.essential:GetWidth(), r.utility:GetWidth())
    return left + SPACE + BAR_W, r.essential:GetHeight() + SPACE + r.utility:GetHeight(), nil, reason
end

function V.Build(head, page)
    local v = ns.HeadPreview.New(head, page, draw)
    v.rows = {}
    for _, view in ipairs(ns.CooldownSkin.VIEWERS) do
        v.rows[view.key] = view.bars and barRow(v) or iconRow(v, view)
        v.Part(view.key, "Anzeigen", view.label, { view.label })
    end
    v.rows.essential:SetPoint("TOPLEFT")
    v.rows.utility:SetPoint("BOTTOMLEFT")
    v.rows.buffIcons:SetPoint("TOPRIGHT")
    v.rows.buffBars:SetPoint("BOTTOMRIGHT")
    v.Part("shape", "Symbole", "Form", { "Form" })
    v.Part("fill", "Buff-Balken")
    v.Part("number", "Texte", "Abklingzahl", { "Größe der Abklingzahlen" })
    v.Part("stack", "Texte", "Stapelzahl", { "Größe der Stapelzahl" })
    v.Part("text", "Texte", "Schrift der Balken", { "Schriftgröße der Balken" })
    return v
end
