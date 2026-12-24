local ns = BoroUI_NS

-- The bar picker on the page "Aktionsleisten": one tile per bar in a row.
-- A click picks the bar whose settings stand below.
local PL = {}
ns.ActionBarsPlan = PL
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

local GAP, HEIGHT = 6, 30

-- names: one text per bar; get and set read and write the picked bar.
function PL.Build(parent, width, names, get, set, onChange)
    local AB = ns.ActionBarsModule
    local plan = CreateFrame("Frame", nil, parent)
    plan:SetSize(width, HEIGHT)
    -- The stance and pet bar carry a word, so their tiles are twice as wide.
    local count = #AB.BARS
    local unit = math.floor((width - (count - 1) * GAP) / (count + 2))
    plan.pieces = {}
    local x = 0
    for i = 1, count do
        local b = CreateFrame("Button", nil, plan)
        local w = (AB.BARS[i].stance or AB.BARS[i].pet) and unit * 2 or unit
        b:SetSize(w, HEIGHT)
        b:SetPoint("TOPLEFT", plan, "TOPLEFT", x, 0)
        x = x + w + GAP
        Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true })
        b.pick = Theme:Plate(b, { radius = R.control, fill = C.tint, ring = C.gold, keepRing = true, base = 1 })
        b.text = Theme:Text(b, Theme.fs.sm, C.inkSoft, "labelBold")
        b.text:SetPoint("CENTER")
        b.text:SetText(ns.L(names[i]))
        b:SetScript("OnClick", function()
            set(i)
            if onChange then onChange() end
        end)
        plan.pieces[i] = b
    end
    function plan:Refresh()
        for i, b in ipairs(self.pieces) do
            local picked = get() == i
            b.pick:SetShown(picked)
            -- A bar Blizzard does not show right now stands back.
            b:SetAlpha((AB.BarShown(i) or picked) and 1 or 0.4)
            Theme:SetRole(b.text, "labelBold", picked and C.gold or C.inkSoft)
        end
    end
    plan:Refresh()
    return plan
end
