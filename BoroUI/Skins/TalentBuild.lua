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
-- One tone per tree, bright to quiet: the card's line, the overview's split line and its list share them.
TB.TONES = { C.lite, C.amber, C.dim }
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

-- BoroUI's own frame in the talent tab, right above it: under the nodes and every button.
local function own(t)
    local f = CreateFrame("Frame", nil, t)
    local level = t:GetFrameLevel()
    f:SetFrameLevel((type(level) == "number" and level or 100) + 1)
    return f
end

-- Places a card. Its sides hang on Blizzard's dividers, so it follows the place Blizzard gives each tree.
local function hang(c, t, top)
    local back, left, right = t.ClassBackground, c.left, c.right
    c:ClearAllPoints()
    c:SetPoint("TOP", back, "TOP", 0, -top)
    c:SetPoint("BOTTOM", back, "BOTTOM", 0, PAD)
    if left then c:SetPoint("LEFT", left, "CENTER", GAP / 2, 0) else c:SetPoint("LEFT", back, "LEFT", PAD, 0) end
    if right then c:SetPoint("RIGHT", right, "CENTER", -GAP / 2, 0) else c:SetPoint("RIGHT", back, "RIGHT", -PAD, 0) end
end

local function card(t, i, left, right)
    local c = own(t)
    c.left, c.right = left, right
    hang(c, t, TOP)
    c.plate = Theme:Plate(c, { radius = R.popover, fill = C.well, ring = C.hair })
    c.title = Theme:Display(c, "section", C.text)
    c.title:SetPoint("TOPLEFT", c, "TOPLEFT", 14, -12)
    c.spent = Theme:Display(c, "section", C.gold)
    c.spent:SetPoint("TOPRIGHT", c, "TOPRIGHT", -14, -12)
    c.title:SetPoint("RIGHT", c.spent, "LEFT", -8, 0)
    c.title:SetJustifyH("LEFT")
    -- The progress line: this tree's share of all points, in the tree's tone. A StatusBar, so the game draws the width.
    c.bar = CreateFrame("StatusBar", nil, c)
    c.bar:SetHeight(Skin.TRACE)
    c.bar:SetPoint("TOPLEFT", c, "TOPLEFT", 14, -(HEAD - 4))
    c.bar:SetPoint("TOPRIGHT", c, "TOPRIGHT", -14, -(HEAD - 4))
    c.bar:SetStatusBarTexture(Theme.bar)
    local tone = TB.TONES[i]
    c.bar:SetStatusBarColor(tone[1], tone[2], tone[3])
    c.track = Skin.Trace(c.bar)
    c.track:SetAllPoints(c.bar)
    return c
end

local function build(t)
    local b = { top = TOP, cards = {
        card(t, 1, nil, t.DividerVerticalLeft),
        card(t, 2, t.DividerVerticalLeft, t.DividerVerticalRight),
        card(t, 3, t.DividerVerticalRight, nil),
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
    toggle.plate = Theme:Plate(toggle, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true, control = true })
    toggle.label = Theme:Text(toggle, nil, C.text, Theme:WordRole())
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

-- The strip over the cards. Blizzard's "Active" label and "Activate" button stay where Blizzard put them
-- (re-anchoring them is not proven safe); BoroUI draws a small badge behind the label and a hairline to
-- both sides. Without the dual spec Blizzard shows neither, and the cards take the strip's room.
local function strip(t, b, on)
    local spec = t.ActiveSpec
    local shown = on and isWidget(spec) and spec:IsShown() and true or false
    local top = (shown or not on) and TOP or PAD
    if b.top ~= top then
        b.top = top
        for _, c in ipairs(b.cards) do hang(c, t, top) end
    end
    if not shown and not b.strip then return end
    local s = b.strip
    if not s then
        s = own(t)
        s:SetPoint("TOP", spec, "TOP", 0, 0)
        s:SetPoint("BOTTOM", spec, "BOTTOM", 0, 0)
        s:SetPoint("LEFT", t.ClassBackground, "LEFT", PAD, 0)
        s:SetPoint("RIGHT", t.ClassBackground, "RIGHT", -PAD, 0)
        s.lines = {}
        for i = 1, 2 do
            local line = Theme:PixelLine(s:CreateTexture(nil, "ARTWORK"), true)
            line:SetTexture(Theme.bar)
            line:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4] or 1)
            s.lines[i] = line
        end
        s.lines[1]:SetPoint("LEFT", s, "LEFT", 14, 0)
        s.lines[1]:SetPoint("RIGHT", spec, "LEFT", -12, 0)
        s.lines[2]:SetPoint("LEFT", spec, "RIGHT", 12, 0)
        s.lines[2]:SetPoint("RIGHT", s, "RIGHT", -14, 0)
        b.strip = s
        local label = spec.ActiveLabel
        if isWidget(label) then
            s.badge = own(t)
            s.badge:SetPoint("TOPLEFT", label, "TOPLEFT", -12, 4)
            s.badge:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", 12, -4)
            Theme:Plate(s.badge, { radius = R.popover, fill = C.well, ring = C.hair })
        end
    end
    s:SetShown(shown)
    -- The badge only while Blizzard shows the label; the other spec has the button there.
    if s.badge then s.badge:SetShown(shown and spec.ActiveLabel:IsShown() and true or false) end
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
    strip(t, b, on)
    t.ClassBackground:SetAlpha(on and QUIET or ns.TalentsSkin.CLASS_ALPHA)
    local m = on and D.Summary(t) or nil
    -- Blizzard's tree heads go only when the cards can name the trees themselves.
    for _, h in ipairs(type(t.treeHeaders) == "table" and t.treeHeaders or {}) do fade(h, m ~= nil) end
    paintCards(b, m)
    -- Free points: not for another player's talents (Blizzard puts its search box in that corner then).
    local own = type(t.IsInspecting) ~= "function" or not t:IsInspecting()
    local free = m and own and m.free or nil
    -- "Plakat": the number stands in the window's head, as long as the talents are the open page.
    local card = ns.CharacterSkin.Card(win)
    local head = card and card.head.Number and card.head
    if head then head:Number(free and t:IsVisible() and tostring(free) or nil, L("Freie Punkte")) end
    b.foot.label:SetShown(free ~= nil and not head)
    b.foot.number:SetShown(free ~= nil and not head)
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
