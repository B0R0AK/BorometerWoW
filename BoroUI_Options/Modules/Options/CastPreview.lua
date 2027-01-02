local ns = BoroUI_NS
local L = ns.L

-- The picture on the page "Zauberleisten" under "Für alle": one bar per colour, drawn by the functions of
-- the real one (CastLayout.lua) with an invented spell. A single bar has the stage (CastDesigner.lua).
local V = {}
ns.CastPreview = V
local GAP, WIDE = 14, 190

local function paint(c, state, name)
    local CL = ns.CastLayout
    CL.Apply(c, CL.Layout("player"), WIDE, true, CL.Mirror("player"))
    c:SetWidth(WIDE)
    c.icon:SetTexture("Interface\\Icons\\Spell_Frost_FrostBolt02")
    c.name:SetText(L(name))
    c.time:SetText("1.4")
    c.bar:SetMinMaxValues(0, 1)
    c.bar:SetValue(state == "done" and 1 or 0.6)
    local col = CL.Color(state)
    c.bar:GetStatusBarTexture():SetVertexColor(col[1], col[2], col[3], 1)
    c.spark:SetShown(c.spark.on)
    c.shield:SetAlpha(state == "locked" and c.shield.on and 1 or 0)
    ns.CastBarModule.DrawTicks(c, state == "channel" and CL.Config().ticks ~= false and 3 or 0)
    c.flash:Hide()
end

function V.Build(head, page)
    local CL = ns.CastLayout
    -- Two columns, one bar per state.
    local function draw(v)
        local h = CL.Height(CL.Layout("player"))
        for i, st in ipairs(CL.STATES) do
            local c = v.bars[i]
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", v.stage, "TOPLEFT", (i - 1) % 2 * (WIDE + GAP), -math.floor((i - 1) / 2) * (h + GAP))
            paint(c, st[1], st[2])
            ns.HeadPreview.Over(v.parts[st[1]], c)
        end
        return WIDE * 2 + GAP, h * 3 + GAP * 2
    end
    local v = ns.HeadPreview.New(head, page, draw)
    v.bars = {}
    for i, st in ipairs(CL.STATES) do
        v.bars[i] = CreateFrame("Frame", nil, v.stage)
        CL.BuildParts(v.bars[i])
        v.Part(st[1], "Farben", st[2], { st[2] })
    end
    return v
end
