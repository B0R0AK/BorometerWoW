local _, ns = ...
local L = ns.L

-- Key help of the edit mode: a small pill in the screen corner, a click opens the list above it.
local Mover, Look = ns.Mover, ns.MoverLook
local max = math.max

-- What each key does.
local HINTS = {
    { "Ziehen", "Verschieben (Umschalt: ohne Einrasten)" },
    { "Klick", "Auswählen, Einstellungen daneben" },
    { "Pfeile", "1 Pixel (Umschalt: 10)" },
    { "Mausrad", "Durch übereinanderliegende Griffe blättern" },
    { "H", "Griff ausblenden (Umschalt: alle wieder zeigen)" },
    { "Esc", "Auswahl aufheben, dann beenden" },
}
local HINT_ROW, HINT_PAD, EDGE, PILL_H = 26, 14, 16, 24
local hints, pill
local function buildHints()
    local T, C = ns.Theme, ns.Theme.color
    hints = CreateFrame("Frame", nil, UIParent)
    hints:SetFrameStrata("DIALOG")
    hints:SetFrameLevel(5)  -- above the veil, below the handles
    T:Plate(hints, { radius = T.radius.popover, fill = C.pitch, alpha = 0.8, ring = C.hair })
    hints.caps, hints.lines = {}, {}
    local capW, lineW = 0, 0
    for i, row in ipairs(HINTS) do
        local y = -HINT_PAD - (i - 1) * HINT_ROW
        local cap = CreateFrame("Frame", nil, hints)
        T:Plate(cap, { radius = T.radius.control, fill = C.raise, ring = C.hairStrong, keepRing = true })
        cap.text = T:Text(cap, nil, C.text, "label")
        cap.text:SetPoint("CENTER")
        cap.text:SetText(L(row[1]))
        local w = max(22, (cap.text:GetStringWidth() or 40) + 14)
        cap:SetSize(w, 20)
        cap:SetPoint("TOPLEFT", HINT_PAD, y)
        local line = T:Text(hints, T.fs.base, C.dim, "label")
        line:SetText(L(row[2]))
        capW, lineW = max(capW, w), max(lineW, line:GetStringWidth() or 300)
        hints.caps[i], hints.lines[i] = cap, line
    end
    for i, line in ipairs(hints.lines) do
        line:SetPoint("LEFT", hints, "TOPLEFT", HINT_PAD + capW + 12, -HINT_PAD - (i - 1) * HINT_ROW - 10)
    end
    hints:SetSize(HINT_PAD * 2 + capW + 12 + lineW, HINT_PAD * 2 + #HINTS * HINT_ROW - 6)
    hints:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", EDGE, EDGE + PILL_H + 6)  -- above the pill
end

local function options() return ns.Config:Get("moverOptions") end
local update
-- The small button in the screen corner; a click opens or folds the list.
local function buildPill()
    local T, C = ns.Theme, ns.Theme.color
    pill = CreateFrame("Button", nil, UIParent)
    pill:SetFrameStrata("DIALOG")
    pill:SetFrameLevel(150)  -- above the handles: one that covers it would take the click
    local plate = T:Plate(pill, { radius = T.radius.control, fill = C.pitch, alpha = 0.8, ring = C.ctlEdge, keepRing = true })
    pill.text = T:Text(pill, nil, C.text, "label")
    pill.text:SetPoint("CENTER")
    pill.text:SetText("? " .. L("Tasten"))
    pill:SetSize((pill.text:GetStringWidth() or 50) + 20, PILL_H)
    pill:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", EDGE, EDGE)
    pill:SetScript("OnEnter", function() plate:SetRing(C.inkHi) end)
    pill:SetScript("OnLeave", function() plate:SetRing(C.ctlEdge) end)
    pill:SetScript("OnClick", function()
        options().keysOpen = not options().keysOpen
        update()
    end)
end

function update()
    local on = Mover:IsUnlocked() and not Mover:IsPaused() and not Mover.picking
    local open = on and options().keysOpen
    if on and not pill then buildPill() end
    if open and not hints then buildHints() end
    if pill then pill:SetShown(on) end
    if hints then hints:SetShown(open and true or false) end
end

Mover.Watch(update)

function Look.Hints() return hints end        -- tests
function Look.HintPill() return pill end      -- tests
