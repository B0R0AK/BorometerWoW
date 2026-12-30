local _, ns = ...
local L = ns.L

-- The rebuilt character tab of WoW Forever: Blizzard's equipment slots stay and stand at BoroUI's places,
-- with item level and durability beside each of them and the average item level over the figure.
-- The slots are protected (the game blocks addon changes to them in combat): they are moved once, out of
-- combat, and only by their anchors. Everything else here is BoroUI's own frame over them.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain  -- false for a "secret value" (data the game hides from addons in combat)
local SL = ns.CharacterSlots
local X = ns.CharacterExtras
local I = ns.CharacterInfo

local B = {}
ns.CharacterBuild = B

-- Blizzard chains each column to its first slot, so two anchors move all sixteen side slots.
local ROOTS = { Head = { "TOPLEFT", 14, -60 }, Hands = { "TOPRIGHT", -14, -60 } }
local STRIP_Y = -2  -- the strip reaches a few units up under the title band: middle of its visible part
local STROKE = 26  -- width of the durability stroke
local home = setmetatable({}, { __mode = "k" })  -- moved slot -> Blizzard's own anchor, read before the move

local function slot(name) return rawget(_G, "Character" .. name .. "Slot") end

local function place()
    local win = rawget(_G, "CharacterFrame")
    local left = isWidget(win) and win.LeftPaneHost
    if not isWidget(left) then return end
    local on = SL.Rebuilt()
    for name, p in pairs(ROOTS) do
        local b = slot(name)
        if isWidget(b) then
            local was = home[b]
            if on then
                home[b] = was or { b:GetPoint(1) }
                b:ClearAllPoints()
                b:SetPoint(p[1], left, p[1], p[2], p[3])
            elseif was then
                -- Without a known anchor the slot stays until the next /reload.
                if type(was[1]) == "string" then
                    b:ClearAllPoints()
                    b:SetPoint(unpack(was, 1, 5))
                end
                home[b] = nil
            end
        end
    end
    B.placed = on
end

-- Moves the slots to the layout that is switched on; in combat this waits for its end.
function B.Place() ns.Combat:Defer(place) end

local deck, average, deckOf  -- deckOf: the character tab the deck was built for
local marks = setmetatable({}, { __mode = "k" })  -- slot -> { level, track, fill }

local function build(doll, strip)
    local items = rawget(_G, "PaperDollItemsFrame")
    local parent = isWidget(items) and items or doll
    deck = CreateFrame("Frame", nil, parent)
    deck:SetAllPoints(parent)
    local level = type(parent.GetFrameLevel) == "function" and parent:GetFrameLevel()
    deck:SetFrameLevel((type(level) == "number" and level or 100) + 5)
    -- The average stands in the strip above the model, so it never covers the figure's head. Label and number
    -- share one line: stacked they are higher than the visible strip and reach into the title band.
    average = CreateFrame("Frame", nil, deck)
    average:SetHeight(20)
    average:SetPoint("CENTER", strip, "CENTER", 0, STRIP_Y)
    average.number = Theme:Text(average, 18, C.gold, "headline")
    average.number:SetPoint("RIGHT", average, "RIGHT", 0, 0)
    average.label = Theme:Text(average, Theme.fs.micro, C.dimmer, "hint")
    average.label:SetPoint("LEFT", average, "LEFT", 0, 0)
    average.label:SetText(Theme.Upper(L("Gegenstandsstufe")))
    average:EnableMouse(true)
    average:SetScript("OnEnter", X.LevelTip)
    average:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    B.deck, B.average = deck, average
end

-- Level and durability stroke beside a slot, on the side that faces the figure.
local function mark(b, right)
    local m = marks[b]
    if m then return m end
    local side, other, x = right and "RIGHT" or "LEFT", right and "LEFT" or "RIGHT", right and -7 or 7
    m = { level = Theme:Text(deck, 14, C.gold, "headline") }
    m.level:SetPoint("TOP" .. side, b, "TOP" .. other, x, -5)
    m.track = deck:CreateTexture(nil, "ARTWORK")
    m.track:SetTexture(Theme.bar)
    m.track:SetVertexColor(C.text[1], C.text[2], C.text[3], 0.1)
    m.track:SetSize(STROKE, 2)
    m.track:SetPoint("BOTTOM" .. side, b, "BOTTOM" .. other, x, 8)
    m.fill = deck:CreateTexture(nil, "ARTWORK", nil, 1)
    m.fill:SetTexture(Theme.bar)
    m.fill:SetHeight(2)
    m.fill:SetPoint("LEFT", m.track, "LEFT", 0, 0)
    marks[b] = m
    return m
end
function B.Mark(b) return marks[b] end  -- tests

local function paintMark(name, id, right, o)
    local b = slot(name)
    if not isWidget(b) then return end
    local m = mark(b, right)
    local level = o.itemLevel and SL.ItemLevel("player", id)
    level = IsPlain(level) and type(level) == "number" and level > 1 and math.floor(level) or nil
    m.level:SetText(level and tostring(level) or "")
    -- DurabilityOf gives nothing for a secret value: no stroke then.
    local share = o.durability ~= "off" and SL.DurabilityOf(id) or nil
    m.track:SetShown(share ~= nil)
    m.fill:SetShown(share ~= nil)
    m.share = share
    if not share then return end
    -- Quiet while the piece is fine, amber under the threshold of the page, red when it is about to break.
    local ink = C.dim
    if share < SL.ALARM then
        ink = C.neg
    elseif share < (tonumber(o.durabilityLow) or SL.LOW) then
        ink = C.amber
    end
    m.fill:SetVertexColor(ink[1], ink[2], ink[3], 1)
    m.fill:SetWidth(math.max(1, STROKE * share))
end

local function paintAverage(o)
    local _, _, exact = X.AverageItemLevel()
    local on = o.average and exact ~= nil and not Theme:Poster()  -- "Plakat": it stands in the window's head
    average:SetShown(on and true or false)
    if not on then return end
    -- One decimal, cut off like Blizzard's whole number.
    average.number:SetText(("%.1f"):format(math.floor(exact * 10) / 10))
    average:SetWidth((average.label:GetStringWidth() or 60) + 6 + (average.number:GetStringWidth() or 30))
end

function B.Paint(win, doll)
    local on = SL.Rebuilt()
    if B.placed ~= on then B.Place() end
    local strip = doll.TopBackgroundStripHost
    if on and deckOf ~= doll and isWidget(strip) then
        if deck then deck:Hide() end
        build(doll, strip)
        deckOf = doll
    end
    if deck then deck:SetShown(on) end
    if on and deck then
        local o = SL.Config()
        for name, id in pairs(I.LEFT) do paintMark(name, id, false, o) end
        for name, id in pairs(I.RIGHT) do paintMark(name, id, true, o) end
        paintAverage(o)
        -- "Level 60 Priest" left in the strip; Blizzard places it again, so every paint does this.
        for _, name in ipairs({ "CharacterLevelText", "PetCharacterLevelText" }) do
            local fs = rawget(_G, name)
            if isWidget(fs) and isWidget(strip) then
                fs:ClearAllPoints()
                fs:SetPoint("LEFT", strip, "LEFT", 14, STRIP_Y)
            end
        end
    end
    ns.CharacterStats.Paint()
end
