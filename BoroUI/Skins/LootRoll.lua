local _, ns = ...

-- The roll frames (GroupLootFrame1..4): BoroUI's card, symbol with quality ring, amber timer.
-- No hook, no script and no field on Blizzard's frames; rolling stays Blizzard's OnClick.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local RS = {}
ns.LootRollSkin = RS
RS.COUNT = 4

local frames = setmetatable({}, { __mode = "k" })  -- roll frame -> { card, slot, boxes }
local BUTTONS = { NeedButton = "need", GreedButton = "greed", TransmogButton = "transmog", PassButton = "pass" }
-- Side of a roll button, and its place in the row counted from the right.
local SIDE = 24
local ROW = { PassButton = 0, GreedButton = 1, NeedButton = 2 }
local INK = { NeedButton = "pos", GreedButton = "amber", TransmogButton = "info", PassButton = "neg" }

local function build(f)
    local p = {}
    Skin.Hide(f.Background)
    Skin.Hide(f.Border)
    p.card = CreateFrame("Frame", nil, f)
    p.card:SetAllPoints(f)
    Theme:Plate(p.card, { radius = R.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local icon = f.IconFrame
    if isWidget(icon) then
        Skin.Hide(icon.Border)
        if CS.IsTexture(icon.Icon) then ns.TexCoord(icon.Icon, 0.08, 0.92, 0.08, 0.92) end
        p.slot = Theme:Plate(icon, { fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
    end
    local timer = f.Timer
    if isWidget(timer) then
        if type(timer.SetStatusBarTexture) == "function" then timer:SetStatusBarTexture(Theme.bar) end
        if type(timer.SetStatusBarColor) == "function" then timer:SetStatusBarColor(C.amber[1], C.amber[2], C.amber[3]) end
        if type(timer.SetHeight) == "function" then timer:SetHeight(3) end
        local bg = timer.Background
        if CS.IsTexture(bg) and type(bg.SetColorTexture) == "function" then
            bg:SetColorTexture(C.well[1], C.well[2], C.well[3], C.well[4])
        end
    end
    p.boxes = {}
    local box = f.LootButtonContainer
    for key, sign in pairs(BUTTONS) do
        local b = isWidget(box) and box[key]
        if isWidget(b) then
            -- One even row at the right edge instead of Blizzard's overlapping stack. Transmog
            -- stands on Greed's place (Blizzard shows one of the two) and keeps its own anchor.
            b:SetSize(SIDE, SIDE)
            if ROW[key] then
                b:ClearAllPoints()
                b:SetPoint("RIGHT", f, "RIGHT", -10 - ROW[key] * (SIDE + 4), 2)
            end
            p.boxes[key] = Theme:Plate(b, { radius = R.control, fill = C.well, ring = C.hair })
            if Skin.SignStates(b, sign, 16) then
                -- Need in green, Greed in amber, Transmog in blue and Pass in red, so the choice reads at a glance.
                if INK[key] then Skin.Tint(b:GetNormalTexture(), C[INK[key]]) end
                -- Blizzard fades a locked button as a whole: no second darkening.
                Skin.Tint(b:GetDisabledTexture(), C.inkSoft)
                Skin.Veil(b:GetHighlightTexture(), 0)
            end
        end
    end
    return p
end

local function paint(f)
    if not isWidget(f) or not CS.Free(f) then return end
    local p = frames[f]
    if not p then
        p = build(f)
        frames[f] = p
    end
    -- Two levels under the roll frame: under Blizzard's timer.
    local l = type(f.GetFrameLevel) == "function" and f:GetFrameLevel()
    p.card:SetFrameLevel(math.max(0, (type(l) == "number" and l or 2) - 2))
    local name = f.Name
    if isWidget(name) and type(name.SetFont) == "function" then
        name:SetFont(Theme.bodyBold, Theme.fs.sm, Theme:Flags(""))
        name:SetTextColor(1, 1, 1, 1)  -- the quality colour is Blizzard's vertex colour
    end
    if p.slot then
        local r, g, b
        if isWidget(f.Border) and type(f.Border.GetVertexColor) == "function" then r, g, b = f.Border:GetVertexColor() end
        local stroke, owner = Skin.QualityAsStroke(), isWidget(f.IconFrame) and f.IconFrame
        if ns.IsPlain(r) and ns.IsPlain(g) and ns.IsPlain(b) and not (r > 0.95 and g > 0.95 and b > 0.95) then
            p.slot:SetRing(stroke and owner and C.hairStrong or { r, g, b, 1 })
            if owner then Skin.QualityStroke(owner, stroke and { r, g, b } or nil) end
        else
            p.slot:SetRing(C.hairStrong)
            if owner then Skin.QualityStroke(owner, nil) end
        end
    end
end
function RS.State(f) return frames[f] end  -- tests

local function each(fn)
    for i = 1, RS.COUNT do
        local f = rawget(_G, "GroupLootFrame" .. i)
        if isWidget(f) then fn(f) end
    end
end

function RS.Paint()
    each(function(f)
        if type(f.IsShown) ~= "function" or f:IsShown() then paint(f) end
    end)
end

RS.watch = PS.Watcher("LootRoll", function() RS.Paint() end, { "START_LOOT_ROLL", "CANCEL_LOOT_ROLL" })
function RS.IsOn() return RS.on == true end

-- The last roll frame hides: nothing listens any more.
local function hidden()
    local any = false
    each(function(f) if type(f.IsShown) == "function" and f:IsShown() then any = true end end)
    if not any then RS.watch.Close() end
end

Skin:Register("LootRoll", "Blizzard_UIPanels_Game", function()
    local found = false
    each(function(f)
        found = true
        CS.Probe(f, RS.watch.Open, hidden)
        if type(f.IsShown) == "function" and f:IsShown() then RS.watch.Open() end
    end)
    RS.on = found
end)
