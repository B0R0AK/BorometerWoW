local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Erfahrungsbalken": a bar of its own, built and painted by the functions of
-- the real one (Modules/XPBar), with invented values.
local V = {}
ns.XPPreview = V
local C = ns.Theme.color
local TALL = 220  -- a vertical bar is drawn no longer than this: at full length it would shrink to a thread
-- What the texts need (Text.lua).
local VALUES = { cur = 6240, max = 10000, level = 42, rested = 2400, quest = 900, questAll = 1700, session = 3150,
    perHour = 18500, eta = ns.XPData.Duration(732), after = { level = 42, pct = 71.4 } }
local SCENES = { { "rest", "Ruhe" }, { "hover", "Maus darüber" } }

local function values(W, mode)
    local M, v = ns.XPBar, VALUES
    for _, b in ipairs({ W.bar, W.rested, W.quest, W.questAll }) do b:SetMinMaxValues(0, v.max) end
    W.bar:SetValue(v.cur)
    M.Percent(v.cur, v.max, W)
    if mode == "rep" or mode == "honor" then M.ShowExtras(W, 0, v.max, 0, 0, 0)
    else M.ShowExtras(W, v.cur, v.max, v.rested, v.quest, v.questAll) end
    if mode == "rep" then M.ReputationTexts(W, L("Eisenwacht"), _G.FACTION_STANDING_LABEL6 or "", v.cur, v.max)
    elseif mode == "honor" then M.HonorTexts(W, 12, v.cur, v.max)
    else M.ShowTexts(W, v) end
end

-- Shows the texts as the settings say. Returns the room above and below the bar they need.
local function texts(W, o, hover)
    local M = ns.XPBar
    local on, line = o.text == "always" or o.text == "hover" and hover, M.IsLine()
    local inside = not line and M.Inside()
    for _, t in ipairs({ W.left, W.mid, W.right }) do t:SetShown(on and inside) end
    local side = o.textPos == "below" and "below" or "above"
    if line then
        on = o.text ~= "off"
        W.pct:SetShown(on)
        W.line:SetShown(on and hover)
        M.PlaceLineText(W, side)
    else
        W.line:SetShown(on and not inside)
        W.line:ClearAllPoints()
        if side == "below" then W.line:SetPoint("TOP", W.holder, "BOTTOM", 0, -4) else W.line:SetPoint("BOTTOM", W.holder, "TOP", 0, 4) end
    end
    if not on or inside then return 0, 0 end
    local room = math.max(12, W.line:GetStringHeight() or 0, line and W.pct:GetStringHeight() or 0) + 4
    return side == "above" and room or 0, side == "below" and room or 0
end

-- A part over the stretch of the bar between two values.
local function stretch(W, b, from, to, on)
    b:SetShown(on and to > from)
    if not b:IsShown() then return end
    local M, k = ns.XPBar, W.length / VALUES.max
    b:ClearAllPoints()
    if M.Vertical() then
        b:SetPoint("BOTTOM", W.holder, "BOTTOM", 0, from * k)
        b:SetSize(M.Thick(), (to - from) * k)
    else
        b:SetPoint("LEFT", W.holder, "LEFT", from * k, 0)
        b:SetSize((to - from) * k, M.Thick())
    end
end

local function draw(v, scene)
    local M, W, o = ns.XPBar, v.bar, ns.Config:Get("xpbar")
    local tall = M.Vertical()
    W.length = tall and math.min(TALL, o.width) or o.width
    M.Dress(W)
    values(W, o.mode)
    local up, down = texts(W, o, scene == "hover")
    local thick = M.Thick()
    local second = o.secondBar ~= "none"
    W.second:SetShown(second)
    W.second:SetMinMaxValues(0, 1)
    W.second:SetValue(0.45)
    local ink = o.secondBar == "honor" and C.neg or C.pos  -- as in Modes.lua
    W.second:SetStatusBarColor(ink[1], ink[2], ink[3], 1)
    local more = second and math.max(2, o.secondHeight or 5) + 3 or 0
    W.holder:ClearAllPoints()
    W.holder:SetPoint("TOPLEFT", 0, -up)
    -- The parts to click.
    local parts, x = v.parts, VALUES
    local Over = ns.HeadPreview.Over
    local xp = o.mode ~= "rep" and o.mode ~= "honor"
    local quest = xp and o.questBar and x.cur + (o.questAll and x.questAll or x.quest) or x.cur
    local rested = math.max(quest, xp and o.restedBar and x.cur + x.rested or 0)
    stretch(W, parts.fill, 0, x.cur, true)
    stretch(W, parts.quest, x.cur, quest, true)
    stretch(W, parts.rested, quest, rested, true)
    stretch(W, parts.ground, rested, x.max, not M.IsLine())
    local text = W.line:IsShown() and W.line or M.IsLine() and W.pct:IsShown() and W.pct or W.mid:IsShown() and W.mid or nil
    Over(parts.text, text)
    Over(parts.second, second and W.second or nil)
    local reason = not ns.Config:IsModuleEnabled("XPBar") and "BoroUIs Erfahrungsbalken ist aus. Der Schalter steht oben neben dem Titel." or nil
    if tall then
        -- The text stands centred over the thin bar: the room counts on both sides.
        local w = math.max(thick + more * 2, up + down > 0 and W.line:GetStringWidth() or 0)
        W.holder:SetPoint("TOPLEFT", (w - thick) / 2, -up)
        return w, W.length + up + down, nil, reason
    end
    return W.length, thick + up + math.max(down, more), nil, reason
end

function V.Build(head, page)
    local v = ns.HeadPreview.New(head, page, draw, nil, SCENES)
    -- The scenes differ only where a text waits for the mouse.
    function v.offers() return ns.Config:Get("xpbar").text == "hover" or ns.XPBar.IsLine() and ns.Config:Get("xpbar").text ~= "off" end
    v.bar = {}
    ns.XPBar.BuildParts(CreateFrame("Frame", nil, v.stage), v.bar)
    v.Part("bar", "Größe und Platz"):SetAllPoints(v.stage)
    v.Part("fill", "Aussehen", "Füllung", { "Design", "Dicke der Linie", "Farbe", "Textur" })
    v.Part("ground", "Aussehen", "Hintergrund und Rand", { "Hintergrund und Rand" })
    v.Part("text", "Texte")
    v.Part("quest", "Inhalt", "Quest-Erfahrung", { "Quest-Erfahrung" })
    v.Part("rested", "Inhalt", "Erholte Erfahrung", { "Erholte Erfahrung zeigen" })
    v.Part("second", "Inhalt", "Zweiter Balken", { "Zweiter Balken" })
    return v
end
