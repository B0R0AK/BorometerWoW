local _, ns = ...

-- The plan on the page "Aktionsleisten": every bar as a box at its place on a small screen.
-- A click picks the bar whose settings stand below.
local PL = {}
ns.ActionBarsPlan = PL
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

-- Short names on the boxes.
PL.NAMES = { "1", "2", "3", "4", "5", "6", "7", "8", "H", "B" }
local MAX_H = 300

-- Place of bar i as parts of the screen (x, y from the top left, w, h); nil without a place.
function PL.Rect(i)
    local AB = ns.ActionBarsModule
    local sw, sh, us = UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale()
    -- BoroUI's holder when it arranges the bar, else Blizzard's bar.
    local f = AB.holders[i]
    if not (f and f:IsShown()) then f = rawget(_G, AB.BARS[i].frame) end
    if not (ns.Skin.IsWidget(f) and sw and sh and us and sw > 0 and sh > 0 and us > 0) then return nil end
    local left, bottom, w, h, fs = f:GetLeft(), f:GetBottom(), f:GetWidth(), f:GetHeight(), f:GetEffectiveScale()
    -- A frame without a place answers nil; a secret value (hidden from addons in combat) cannot be used.
    for _, v in ipairs({ left or false, bottom or false, w or false, h or false, fs or false }) do
        if v == false or not ns.IsPlain(v) then return nil end
    end
    if w <= 0 or h <= 0 then return nil end
    local k = fs / us
    return left * k / sw, 1 - (bottom + h) * k / sh, w * k / sw, h * k / sh
end

function PL.Build(parent, width, get, set, onChange)
    local AB = ns.ActionBarsModule
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local ratio = (sw and sh and sw > 0) and sh / sw or 0.5
    local plan = CreateFrame("Frame", nil, parent)
    local w = width
    local h = math.floor(w * ratio + 0.5)
    if h > MAX_H then h, w = MAX_H, math.floor(MAX_H / ratio + 0.5) end
    plan:SetSize(w, h)
    Theme:Plate(plan, { radius = R.nest, fill = C.pitch, ring = C.hairStrong, keepRing = true })
    plan.pieces = {}
    for i = 1, #AB.BARS do
        local b = CreateFrame("Button", nil, plan)
        Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true })
        b.pick = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true, base = 1 })
        b.text = Theme:Text(b, Theme.fs.micro, C.inkSoft, "labelBold")
        b.text:SetText(PL.NAMES[i])
        -- A thin box is easier to hit with some room around it.
        b:SetHitRectInsets(-2, -2, -2, -2)
        b.bar = i
        b:SetScript("OnClick", function()
            set(i)
            if onChange then onChange() end
        end)
        plan.pieces[i] = b
    end
    function plan:Refresh()
        for i, b in ipairs(self.pieces) do
            local x, y, pw, ph = PL.Rect(i)
            b:SetShown(x ~= nil)
            if x then
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", self, "TOPLEFT", x * w, -y * h)
                local bw, bh = math.max(4, pw * w), math.max(4, ph * h)
                b:SetSize(bw, bh)
                -- The name stands in the box when it fits, else left of a flat bar or above a narrow one.
                b.text:ClearAllPoints()
                if bw >= 14 and bh >= 14 then
                    b.text:SetPoint("CENTER")
                elseif bw >= bh then
                    -- Stacked bars: the names take turns left and right, so they do not run together.
                    if i % 2 == 1 then
                        b.text:SetPoint("RIGHT", b, "LEFT", -4, 0)
                    else
                        b.text:SetPoint("LEFT", b, "RIGHT", 4, 0)
                    end
                else
                    b.text:SetPoint("BOTTOM", b, "TOP", 0, 3)
                end
                local picked = get() == i
                b.pick:SetShown(picked)
                -- A bar Blizzard does not show right now stands back.
                b:SetAlpha((AB.BarShown(i) or picked) and 1 or 0.4)
                Theme:SetRole(b.text, "labelBold", picked and C.gold or C.inkSoft)
            end
        end
    end
    plan:Refresh()
    return plan
end
