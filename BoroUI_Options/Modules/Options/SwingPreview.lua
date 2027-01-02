local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Swingtimer": plain bars in Blizzard's size, painted by the function of the
-- skin (Skins/SwingTimer.lua).
local V = {}
ns.SwingPreview = V
local GAP = 6
local SWINGS = { main = { 0.62, "1.4" }, off = { 0.35, "0.9" }, ranged = { 0.8, "2.3" } }

local function label(parent)
    return parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
end
local function swing(v, b)
    local f = CreateFrame("Frame", nil, v.stage)
    local sb = CreateFrame("StatusBar", nil, f)
    sb:SetPoint("TOPLEFT", 5, -4)
    sb:SetPoint("BOTTOMRIGHT", -5, 4)
    sb:SetMinMaxValues(0, 1)
    sb:SetValue(SWINGS[b.key][1])
    sb.TypeLabel, sb.TimeLabel = label(sb), label(sb)
    sb.TypeLabel:SetPoint("LEFT", 10, 0)
    sb.TypeLabel:SetText(L(b.label))
    sb.TimeLabel:SetPoint("RIGHT", -10, 0)
    sb.TimeLabel:SetText(SWINGS[b.key][2])
    f.StatusBar = sb
    return f
end

-- The picked bar, or all of them under "Für alle".
local function draw(v)
    local w, y, first = 1, 0, nil
    for _, b in ipairs(ns.SwingSkin.BARS) do
        local f, size = v.bars[b.key], ns.SwingLayout[b.key]
        local on = v.page.area == "general" or v.page.area == b.key
        f:SetShown(on)
        if on then
            local bw, bh = tonumber(size.Value("width")) or 213, tonumber(size.Value("height")) or 15
            f:SetSize(bw, bh)
            f:SetPoint("TOPLEFT", 0, -y)
            f.StatusBar.TypeLabel:SetShown(size.Value("showTitle") ~= false)
            f.StatusBar.TimeLabel:SetShown(size.Value("showTime") ~= false)
            ns.SwingSkin.Dress(f, b)
            w, y, first = math.max(w, bw), y + bh + GAP, first or f
        end
    end
    local o, parts, Over, sb = ns.Config:Get("swing"), v.parts, ns.HeadPreview.Over, first.StatusBar
    parts.place:SetAllPoints(v.stage)
    Over(parts.look, sb)
    Over(parts.label, o.showLabel and sb.TypeLabel or nil)
    Over(parts.time, o.showTime and sb.TimeLabel or nil)
    local reason = not ns.Skin:IsEnabled("SwingTimer")
        and "Der BoroUI-Skin für Blizzards Swingtimer ist aus. Der Schalter steht oben neben dem Titel." or nil
    return w, y - GAP, nil, reason
end

function V.Build(head, page)
    local v = ns.HeadPreview.New(head, page, draw, 120)
    v.page, v.bars = page, {}
    for _, b in ipairs(ns.SwingSkin.BARS) do v.bars[b.key] = swing(v, b) end
    v.Part("place", "Größe und Platz")
    v.Part("look", "Aussehen")
    v.Part("label", "Texte", "Beschriftung", { "Beschriftung zeigen" })
    v.Part("time", "Texte", "Zeit", { "Zeit zeigen" })
    return v
end
