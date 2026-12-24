local _, ns = ...
local L = ns.L

-- The rebuilt talent tab of WoW Forever: one dark card behind each of the three trees, with name, points
-- and a progress line, and the free points in the foot. Blizzard's nodes, buttons and tabs stay where
-- they are and keep their scripts: learning talents must run without "taint" (the mark the game puts
-- on everything addon code touches, which can block an action). BoroUI only draws behind and beside them.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain  -- false for a "secret value" (data the game hides from addons in combat)
local CS = ns.CharacterSkin
local D = ns.TalentData

local TB = {}
ns.TalentBuild = TB

-- rebuilt: the layout of this file; off gives the plain skin (Skins/Talents.lua). overview: the list beside it.
ns.Config:Register("talents", { rebuilt = true, overview = false })
local function cfg() return ns.Config:Get("talents") end
TB.Config = cfg

local QUIET = 0.12    -- the class picture behind the cards
local PAD, GAP = 6, 6
local TOP = 48        -- the strip over the cards: Blizzard's "Active" label and its button stand there
local HEAD = 44       -- name, points and line of a card

local built = setmetatable({}, { __mode = "k" })   -- talent tab -> { cards, foot, toggle }
local hidden = setmetatable({}, { __mode = "k" })  -- Blizzard's parts made invisible by this file

-- Forever's talent tab has two upright dividers between its three trees; Retail's has none.
local function forever(t)
    return CS.IsTexture(t.DividerVerticalLeft) and CS.IsTexture(t.DividerVerticalRight)
        and CS.IsTexture(t.ClassBackground) and CS.IsTexture(t.Background)
end

function TB.On(t)
    return cfg().rebuilt ~= false and ns.TalentsSkin.on == true and isWidget(t) and forever(t)
end

local function fade(f, on)
    if not isWidget(f) or (hidden[f] or false) == on then return end
    hidden[f] = on or nil
    f:SetAlpha(on and 0 or 1)
end

-- One card. Its sides hang on Blizzard's dividers, so it follows the place Blizzard gives each tree.
local function card(t, left, right)
    local c = CreateFrame("Frame", nil, t)
    local level = t:GetFrameLevel()
    c:SetFrameLevel((type(level) == "number" and level or 100) + 1)  -- under the nodes and every button
    local back = t.ClassBackground
    c:SetPoint("TOP", back, "TOP", 0, -TOP)
    c:SetPoint("BOTTOM", back, "BOTTOM", 0, PAD)
    if left then c:SetPoint("LEFT", left, "CENTER", GAP / 2, 0) else c:SetPoint("LEFT", back, "LEFT", PAD, 0) end
    if right then c:SetPoint("RIGHT", right, "CENTER", -GAP / 2, 0) else c:SetPoint("RIGHT", back, "RIGHT", -PAD, 0) end
    c.plate = Theme:Plate(c, { radius = R.popover, fill = C.well, ring = C.hair })
    c.title = Theme:Display(c, "section", C.text)
    c.title:SetPoint("TOPLEFT", c, "TOPLEFT", 14, -12)
    c.spent = Theme:Display(c, "section", C.gold)
    c.spent:SetPoint("TOPRIGHT", c, "TOPRIGHT", -14, -12)
    c.title:SetPoint("RIGHT", c.spent, "LEFT", -8, 0)
    c.title:SetJustifyH("LEFT")
    -- The progress line: this tree's share of all points. A StatusBar, so the game draws the width.
    c.bar = CreateFrame("StatusBar", nil, c)
    c.bar:SetHeight(2)
    c.bar:SetPoint("TOPLEFT", c, "TOPLEFT", 14, -(HEAD - 4))
    c.bar:SetPoint("TOPRIGHT", c, "TOPRIGHT", -14, -(HEAD - 4))
    c.bar:SetStatusBarTexture(Theme.bar)
    c.bar:SetStatusBarColor(C.amber[1], C.amber[2], C.amber[3])
    c.track = c.bar:CreateTexture(nil, "BACKGROUND")
    c.track:SetTexture(Theme.bar)
    c.track:SetVertexColor(C.text[1], C.text[2], C.text[3], 0.1)
    c.track:SetAllPoints(c.bar)
    return c
end

local function build(t)
    local b = { cards = {
        card(t, nil, t.DividerVerticalLeft),
        card(t, t.DividerVerticalLeft, t.DividerVerticalRight),
        card(t, t.DividerVerticalRight, nil),
    } }
    -- The foot has no mouse and no plate: Blizzard's Apply, Reset and Undo stand in the same strip.
    local foot = CreateFrame("Frame", nil, t)
    foot:SetPoint("BOTTOMLEFT", t.Background, "BOTTOMLEFT", PAD, 4)
    foot:SetPoint("BOTTOMRIGHT", t.Background, "BOTTOMRIGHT", -PAD, 4)
    foot:SetHeight(30)
    foot.label = Theme:Text(foot, Theme.fs.micro, C.dimmer, "labelBold")
    foot.label:SetPoint("LEFT", foot, "LEFT", 14, 0)
    foot.label:SetText(Theme.Upper(L("Freie Punkte")))
    foot.number = Theme:Display(foot, "headline", C.gold)
    foot.number:SetPoint("LEFT", foot.label, "RIGHT", 10, 0)
    b.foot = foot
    local toggle = CreateFrame("Button", nil, foot)
    toggle:SetSize(96, 22)
    toggle:SetPoint("RIGHT", foot, "RIGHT", -8, 0)
    toggle.plate = Theme:Plate(toggle, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true })
    toggle.label = Theme:Text(toggle, nil, C.text, "label")
    toggle.label:SetPoint("CENTER", toggle, "CENTER", 0, 0)
    toggle.label:SetText(L("Übersicht"))
    toggle:SetScript("OnClick", TB.Toggle)
    b.toggle = toggle
    built[t] = b
    return b
end
function TB.Parts(t) return built[t] end  -- tests

-- Opens or closes the overview beside the window; the choice is kept.
function TB.Toggle()
    local o = cfg()
    o.overview = not o.overview
    ns.TalentsSkin.watch.Refresh()
end

local function paintCards(b, m)
    local all = m and (m.spent + (m.free or 0)) or 0
    for i, c in ipairs(b.cards) do
        local tr = m and m.trees[i]
        c.title:SetShown(tr ~= nil)
        c.spent:SetShown(tr ~= nil)
        c.bar:SetShown(tr ~= nil)
        if tr then
            local name = tr.name
            c.title:SetText(IsPlain(name) and type(name) == "string" and Theme.Upper(name) or name)
            c.spent:SetText(tostring(tr.spent))
            c.bar:SetMinMaxValues(0, math.max(1, all))
            c.bar:SetValue(tr.spent)
        end
    end
end

function TB.Paint(win, t)
    if not isWidget(t) then return end
    local b = built[t]
    local on = TB.On(t)
    if not on and not b then return end
    b = b or build(t)
    for _, c in ipairs(b.cards) do c:SetShown(on) end
    b.foot:SetShown(on)
    t.ClassBackground:SetAlpha(on and QUIET or ns.TalentsSkin.CLASS_ALPHA)
    local m = on and D.Summary(t) or nil
    -- Blizzard's tree heads go only when the cards can name the trees themselves.
    for _, h in ipairs(type(t.treeHeaders) == "table" and t.treeHeaders or {}) do fade(h, m ~= nil) end
    paintCards(b, m)
    -- Free points: not for another player's talents (Blizzard puts its search box in that corner then).
    local own = type(t.IsInspecting) ~= "function" or not t:IsInspecting()
    local free = m and own and m.free or nil
    b.foot.label:SetShown(free ~= nil)
    b.foot.number:SetShown(free ~= nil)
    if free then b.foot.number:SetText(tostring(free)) end
    -- Blizzard's own points display goes only while the foot shows the number.
    fade(t.ClassCurrencyDisplay, free ~= nil)
    -- Gold marks the open overview.
    local open = on and cfg().overview == true
    local ink = open and C.gold or C.text
    b.toggle.label:SetTextColor(ink[1], ink[2], ink[3], 1)
    b.toggle.plate:SetRing(open and C.gold or C.ctlEdge)
    ns.TalentOverview.Paint(win, t, open and m or nil)
end
