local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Blizzard-Einheitenfenster": player, target and target of target as plain
-- frames in Blizzard's size with invented units, dressed by the function of the real ones (UnitFrames.lua).
local V = {}
ns.UnitFramesPreview = V
local Theme = ns.Theme
local W, H = 232, 74
-- Key, name, level, share of life, sample unit; flip: the portrait stands at the right.
local FRAMES = {
    { "player", "Lunaria", 42, 0.8, { class = "DRUID", reaction = 5 } },
    { "target", "Nebelwolf", 43, 0.55, { reaction = 2 }, flip = true },
    { "tot", "Borok", nil, 0.9, { class = "MAGE", reaction = 5 }, small = true },
}

local function text(owner, role)
    return Theme:Text(owner, nil, Theme.color.text, role)
end
local function bar(f, w, h, x, y, share)
    local b = CreateFrame("StatusBar", nil, f)
    b:SetStatusBarTexture(Theme.bar)
    b:SetSize(w, h)
    b:SetPoint("TOPLEFT", x, y)
    b:SetMinMaxValues(0, 1)
    b:SetValue(share)
    return b
end

-- The parts in the form UnitFrames.lua takes them.
local function build(v, spec)
    local f = CreateFrame("Frame", nil, v.stage)
    local small, flip = spec.small, spec.flip
    f:SetSize(small and 128 or W, small and 46 or H)
    local p = { frame = f, main = CreateFrame("Frame", nil, f), sample = spec[5], texts = {} }
    p.main:SetAllPoints()
    p.main:SetFrameLevel(f:GetFrameLevel() + 2)
    local size = small and 38 or 60
    p.portrait = f:CreateTexture(nil, "ARTWORK")
    p.portrait:SetSize(size, size)
    p.portrait:SetPoint(flip and "RIGHT" or "LEFT", flip and -7 or 7, 0)
    p.portrait:SetTexture("Interface\\Icons\\" .. (flip and "Ability_Mount_BlackDireWolf" or "Achievement_Character_Dwarf_Male"))
    local mask = f:CreateMaskTexture()
    mask:SetTexture(Theme.minimapShape.round.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(p.portrait)
    p.portrait:AddMaskTexture(mask)
    local w, x = small and 70 or 124, small and 52 or flip and 24 or 84
    p.health = bar(p.main, w, small and 10 or 20, x, small and -20 or -26, spec[4])
    p.healthBox = p.health
    p.mana = bar(p.main, w, small and 7 or 10, x, small and -31 or -47, 0.7)
    p.name = text(p.main, "labelBold")
    p.name:SetPoint("BOTTOMLEFT", p.health, "TOPLEFT", 1, 3)
    p.name:SetText(L(spec[2]))
    if spec[3] then
        p.level = text(p.main, "headline")
        p.level:SetPoint("BOTTOMRIGHT", p.health, "TOPRIGHT", -2, 3)
        p.level:SetText(spec[3])
        for _, at in ipairs({ "LEFT", "CENTER", "RIGHT" }) do
            local fs = text(p.health, "labelBold")
            fs:SetPoint(at, at == "LEFT" and 2 or at == "RIGHT" and -2 or 0, 0)
            p.texts[at] = fs
        end
    end
    return p
end

-- The life as Blizzard's setting "Statustext" writes it.
local function numbers(p, share)
    local mode, t = ns.Config:Get("unitframes").text, p.texts
    if not t.LEFT then return end
    if mode == "blizzard" then
        mode = GetCVar("statusText") == "1" and ({ NUMERIC = "numeric", PERCENT = "percent", BOTH = "both" })[GetCVar("statusTextDisplay")] or "none"
    end
    local life, percent = tostring(math.floor(4200 * share)), ("%d%%"):format(share * 100)
    t.LEFT:SetText(mode == "both" and percent or "")
    t.RIGHT:SetText(mode == "both" and life or "")
    t.CENTER:SetText(mode == "numeric" and life .. " / 4200" or mode == "percent" and percent or "")
    return mode ~= "none"
end

local function draw(v)
    local o, parts, Over = ns.Config:Get("unitframes"), v.parts, ns.HeadPreview.Over
    local written
    for i, spec in ipairs(FRAMES) do
        ns.UnitFrames.Dress(spec[1], v.frames[i])
        for _, fs in pairs(v.frames[i].texts) do fs:SetShown(o[spec[1]].text) end  -- in the game Blizzard shows them again
        written = numbers(v.frames[i], spec[4]) or written
    end
    local player, target = v.frames[1], v.frames[2]
    for i, spec in ipairs(FRAMES) do Over(parts[spec[1]], v.frames[i].frame) end
    Over(parts.look, player.health)
    Over(parts.npc, target.health)
    Over(parts.power, player.mana)
    Over(parts.name, o.player.name and player.name or nil)
    Over(parts.text, written and o.player.text and player.texts.CENTER:GetText() ~= "" and player.texts.CENTER
        or written and o.player.text and player.texts.RIGHT or nil)
    local reason
    if ns.UnitFrameOptions.OwnOn() then reason = "BoroUIs eigene Einheitenfenster sind an; diese hier erscheinen nicht."
    elseif not ns.Config:IsModuleEnabled("UnitFrames") then
        reason = "BoroUIs Skin für Blizzards Einheitenfenster ist aus. Der Schalter steht oben neben dem Titel."
    end
    local note = not o.style and "„BoroUI-Rahmen“ ist aus: Im Spiel steht Blizzards Rahmen um die Balken." or nil
    return W * 2 + 24, H + 46, nil, reason, note
end

function V.Build(head, page)
    local v = ns.HeadPreview.New(head, page, draw, 190)
    v.frames = {}
    for i, spec in ipairs(FRAMES) do v.frames[i] = build(v, spec) end
    v.frames[1].frame:SetPoint("TOPLEFT")
    v.frames[2].frame:SetPoint("TOPRIGHT")
    v.frames[3].frame:SetPoint("BOTTOMRIGHT")
    -- Their switches stand in one table: the section is enough.
    v.Part("player", "Fenster", "Spieler")
    v.Part("target", "Fenster", "Ziel")
    v.Part("tot", "Fenster", "Ziel des Ziels")
    v.Part("look", "Balken und Rand", "Balken", { "Textur", "Rand" })
    v.Part("npc", "Balken und Rand", "Gegner und NPCs", { "Gegner und NPCs" })
    v.Part("power", "Balken und Rand", "Kraft", { "Kraft" })
    v.Part("name", "Texte", "Name", { "Farbe der Namen" })
    v.Part("text", "Texte", "Lebenstext", { "Lebenstext", "Schriftgröße" })
    return v
end
