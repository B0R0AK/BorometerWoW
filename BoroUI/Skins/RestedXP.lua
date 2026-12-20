local _, ns = ...

-- A BoroUI theme for RestedXP's guides, through its global RXPGuides_Themes.
-- Colours, a font and texture paths only; none of RestedXP's frames is touched.
local Theme = ns.Theme
local C = Theme.color

local function rgba(c, a) return { c[1], c[2], c[3], a or 1 } end

-- Art from RestedXP's own dark set (the default set left a blue banner).
local RXP_TEXTURES = "Interface/AddOns/RXPGuides/Textures/DarkMode/"

local mine = {
    name = "BoroUI",
    displayName = "BoroUI",
    author = "BoroUI",
    applicable = true,
    -- Window ground: comb2 (the warm content surface of BoroUI's cards); the bars below: comb.
    background = rgba(C.comb2, 0.95),
    bottomFrameBG = rgba(C.comb, 1),
    -- Lines between parts and around the window: BoroUI's warm ridge, not a bright edge.
    bottomFrameHighlight = rgba(C.ridge, 1),
    borderColor = rgba(C.ridge, 1),
    -- The active step's tick and the map pins: amber (selection carries gold, Glut rule).
    mapPins = rgba(C.amber, 1),
    tooltip = Theme:Code(C.gold),
    textColor = { C.text[1], C.text[2], C.text[3] },
    font = Theme.bodyBold,
    texturePath = RXP_TEXTURES,
    headerTexture = "rxp-banner",
    bgTextures = { edge = "Interface/BUTTONS/WHITE8X8", bottom = "Interface/BUTTONS/WHITE8X8" },
    edges = { edge = RXP_TEXTURES .. "rxp-borders", guideName = RXP_TEXTURES .. "rxp-borders" },
}
_G.RXPGuides_Themes = _G.RXPGuides_Themes or {}
table.insert(_G.RXPGuides_Themes, mine)

-- The look "card" for the guide window, on while RestedXP's theme "BoroUI" is picked.
-- RestedXP keeps its layout; BoroUI hides its grounds and edges and lays its own plates under
-- them. A hook here is a function that runs after one of RestedXP's own.
local RX = { theme = mine }
ns.RestedXPSkin = RX
local Skin = ns.Skin
local isWidget = Skin.IsWidget
local parts = setmetatable({}, { __mode = "k" })  -- RestedXP frame -> BoroUI's parts on it
local own = {}                                    -- every part, to hide them all at once
local on = false
function RX.Parts(f) return parts[f] end  -- tests

local function keep(part)
    own[#own + 1] = part
    return part
end

-- RestedXP's own ground and edge of a frame, invisible (it sets them again with each theme pass).
local function clear(f)
    if type(f.SetBackdropColor) ~= "function" then return end
    f:SetBackdropColor(0, 0, 0, 0)
    f:SetBackdropBorderColor(0, 0, 0, 0)
end

local function plate(f, opts)
    if not isWidget(f) then return end
    clear(f)
    local p = parts[f]
    if not p then
        p = { plate = keep(Theme:Plate(f, opts)) }
        parts[f] = p
    end
    return p
end

local function alpha(region, a)
    if isWidget(region) and type(region.SetAlpha) == "function" then region:SetAlpha(a) end
end

-- Done and needed, summed over every "3/8" in a text; nil without one.
function RX.Progress(text)
    if type(text) ~= "string" or not ns.IsPlain(text) then return end
    local done, need = 0, 0
    for a, b in text:gmatch("(%d+)/(%d+)") do
        done, need = done + tonumber(a), need + tonumber(b)
    end
    if need > 0 then return math.min(done, need), need end
end

local function bar(parent, height)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetHeight(height)
    b:SetStatusBarTexture(Theme.bar)
    b:SetStatusBarColor(C.amber[1], C.amber[2], C.amber[3], 1)
    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(b)
    back:SetColorTexture(C.pitch[1], C.pitch[2], C.pitch[3], 0.8)
    return keep(b)
end

-- Header, list and footer.
local function window(F)
    plate(F.BottomFrame, { grad = Theme.grad.lift1, ring = C.hairStrong, keepRing = true })
    local head, foot = F.GuideName, F.Footer
    if plate(head, { grad = Theme.grad.lift2, ring = C.hairStrong, keepRing = true }) then
        -- No banner, no logo: the guide's name stands left on the plate.
        alpha(head.bg, 0)
        alpha(head.icon, 0)
        alpha(head.classIcon, 0)
        if isWidget(head.text) then
            head.text:ClearAllPoints()
            head.text:SetPoint("LEFT", head, "LEFT", 12, 0)
            head.text:SetPoint("RIGHT", head, "RIGHT", -8, 0)
            head.text:SetJustifyH("LEFT")
            head.text:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
        end
    end
    local p = plate(foot, { grad = Theme.grad.bar, ring = C.hairStrong, keepRing = true })
    if p then
        alpha(foot.bg, 0)
        if not p.bar then
            -- How far the guide is: a thin bar along the foot and "34 / 212" at the right.
            p.bar = bar(foot, 2)
            p.bar:SetPoint("BOTTOMLEFT", foot, "BOTTOMLEFT", 5, 5)
            p.bar:SetPoint("BOTTOMRIGHT", foot, "BOTTOMRIGHT", -3, 5)
            p.count = keep(foot:CreateFontString(nil, "OVERLAY"))
            p.count:SetPoint("RIGHT", foot, "RIGHT", -20, 1)
            Skin.Font(p.count, 10, C.gold)
        end
    end
end

local function guideProgress(F)
    local p = parts[F.Footer]
    local rxp = rawget(_G, "RXP")
    if not (p and p.bar and type(rxp) == "table") then return end
    local guide = rxp.currentGuide
    local total = type(guide) == "table" and type(guide.steps) == "table" and #guide.steps or 0
    local step = type(rxp.GetGuideProgress) == "function" and rxp.GetGuideProgress() or 0
    local known = type(step) == "number" and total > 0
    p.bar:SetShown(known)
    p.count:SetShown(known)
    if not known then return end
    p.bar:SetMinMaxValues(0, total)
    p.bar:SetValue(step)
    p.count:SetText(("%d / %d"):format(step, total))
end

-- The cards of the current steps: lifted plate, gold strip, and a bar under each counted task.
local function steps(F)
    local pool = isWidget(F.CurrentStepFrame) and F.CurrentStepFrame.framePool
    if type(pool) ~= "table" then return end
    for _, card in ipairs(pool) do
        local p = plate(card, { grad = Theme.grad.lift2, ring = C.hairStrong, keepRing = true })
        if p and not p.strip then
            p.strip = keep(card:CreateTexture(nil, "BORDER"))
            p.strip:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
            p.strip:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
            p.strip:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
            p.strip:SetWidth(2)
        end
        local number = card.number
        if plate(number, { fill = C.pitch, ring = C.hairStrong, keepRing = true }) and isWidget(number.text) then
            number.text:SetTextColor(C.lite[1], C.lite[2], C.lite[3])
        end
        for _, line in ipairs(type(card.elements) == "table" and card.elements or {}) do
            local text = isWidget(line.text) and line.text:GetText()
            local done, need = RX.Progress(text)
            local b = parts[line]
            if done and done < need and line:IsShown() then
                if not b then
                    b = bar(line, 2)
                    b:SetPoint("BOTTOMLEFT", line.text, "BOTTOMLEFT", 0, -1)
                    b:SetPoint("RIGHT", card, "RIGHT", -8, 0)
                    parts[line] = b
                end
                b:SetMinMaxValues(0, need)
                b:SetValue(done)
                b:Show()
            elseif b then
                b:Hide()
            end
        end
    end
end

-- Theme changed away from "BoroUI": BoroUI's parts go, RestedXP's art comes back.
local function off(F)
    for _, part in ipairs(own) do part:SetShown(false) end
    local head = F.GuideName
    if isWidget(head) then
        alpha(head.bg, 1)
        alpha(head.icon, 1)
        alpha(head.classIcon, 1)
        if isWidget(head.text) then
            head.text:ClearAllPoints()
            head.text:SetPoint("LEFT", head, "LEFT", 29, 0)
            head.text:SetPoint("RIGHT", head, "RIGHT", 0, 0)
            head.text:SetJustifyH("CENTER")
        end
    end
    if isWidget(F.Footer) then alpha(F.Footer.bg, 1) end
    -- The step titles take the ink of the theme that is picked now.
    local rxp = rawget(_G, "RXP")
    local ink = type(rxp) == "table" and type(rxp.activeTheme) == "table" and rxp.activeTheme.textColor
    local pool = isWidget(F.CurrentStepFrame) and F.CurrentStepFrame.framePool
    if type(ink) ~= "table" or type(pool) ~= "table" then return end
    for _, card in ipairs(pool) do
        if isWidget(card.number) and isWidget(card.number.text) then card.number.text:SetTextColor(ink[1], ink[2], ink[3]) end
    end
end

-- One pass after RestedXP drew something. Its newer window (a beta option) is left alone.
function RX.Pass()
    local rxp, F = rawget(_G, "RXP"), rawget(_G, "RXPFrame")
    if type(rxp) ~= "table" or not isWidget(F) then return end
    local v2 = type(rxp.v2) == "table" and type(rxp.v2.IsEnabled) == "function" and rxp.v2:IsEnabled()
    local want = rxp.activeTheme == mine and not v2
    if not want then
        if on then
            on = false
            off(F)
        end
        return
    end
    if not on then
        on = true
        for _, part in ipairs(own) do part:SetShown(true) end
    end
    window(F)
    steps(F)
    guideProgress(F)
end

local function pass() ns.Debug.Guard("Skin:RestedXP", RX.Pass) end

function RX.Start()
    local rxp, F = rawget(_G, "RXP"), rawget(_G, "RXPFrame")
    if type(rxp) ~= "table" or not isWidget(F) or RX.started then return end
    RX.started = true
    local function hook(owner, name)
        if type(owner) == "table" and type(owner[name]) == "function" then hooksecurefunc(owner, name, pass) end
    end
    hook(rxp, "SetupGuideWindow")
    hook(rxp, "UpdateGuideFontSize")
    hook(F, "UpdateSubTheme")
    hook(F.CurrentStepFrame, "UpdateText")
    pass()
end

Skin:Register("RestedXP", "RXPGuides", RX.Start)
