local ns = BoroUI_NS

-- Turns a stepper (UI.Stepper) into a slider: track, filled part, knob, the number at the right.
-- Limits, step and storing stay the stepper's; the engine moves the knob.
local Slider = {}
ns.OptionSlider = Slider
local Theme = ns.Theme
local C = Theme.color

Slider.STEPS = 1000  -- more steps than this cannot be picked by dragging: the number field stays
Slider.WAIT = 0.05   -- seconds between two changes while dragging

local function stroke(parent, layer, color)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(Theme.bar)
    t:SetHeight(4)
    t:SetVertexColor(color[1], color[2], color[3], 1)
    t:SetPoint("LEFT", 0, 0)
    return t
end

-- control.late: the value is stored on release (a scale would move the slider under the mouse).
function Slider.Attach(control)
    local min, max, step = control.min, control.max, control.step
    if not (max > min and (max - min) / step <= Slider.STEPS) then return nil end
    control.minus:Hide()
    control.plus:Hide()
    local number = control.input or control.value
    -- As wide as the longest text it may show.
    local wide = 40
    if control.value then
        for _, v in ipairs({ min, max }) do
            number:SetText(control.fmt(v))
            wide = math.max(wide, math.min(84, (number:GetStringWidth() or 0) + 6))
        end
        number:SetJustifyH("RIGHT")
        number:SetWordWrap(false)
    else wide = 58 end
    number:SetWidth(wide)
    number:ClearAllPoints()
    number:SetPoint("RIGHT", 0, 0)
    control.numberW = wide

    local bar = CreateFrame("Slider", nil, control)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", -wide - 6, 0)
    bar:SetOrientation("HORIZONTAL")
    bar:SetMinMaxValues(min, max)
    bar:SetValueStep(step)
    bar:SetObeyStepOnDrag(true)
    stroke(bar, "BACKGROUND", C.ridge):SetPoint("RIGHT", 0, 0)
    local knob = bar:CreateTexture(nil, "OVERLAY")
    knob:SetTexture(Theme.shape.round.fill)
    knob:SetSize(12, 12)
    bar:SetThumbTexture(knob)
    local fill = stroke(bar, "ARTWORK", C.amber)
    fill:SetPoint("RIGHT", knob, "CENTER", 0, 0)
    local function paint()
        local c = control.disabled and C.dimmer or bar.hover and C.inkHi or C.text
        knob:SetVertexColor(c[1], c[2], c[3], 1)
    end
    bar:SetScript("OnEnter", function() bar.hover = true paint() end)
    bar:SetScript("OnLeave", function() bar.hover = nil paint() end)

    local want, drag, waiting  -- the value to store, the drag as one step to undo, a change is on its way
    local function store()
        waiting = nil
        if want == nil then return end
        local v = want
        want = nil
        control.Commit(v, nil, drag)
    end
    bar:SetScript("OnValueChanged", function(_, v, byMouse)
        if not byMouse or control.disabled or IsMouseButtonDown("RightButton") then return end
        want, drag = v, drag or {}
        number:SetText(control.fmt(v))
        if control.late or waiting then return end
        waiting = true
        C_Timer.After(Slider.WAIT, store)
    end)
    local function done()
        store()
        drag = nil
    end
    bar:SetScript("OnMouseUp", done)
    bar:SetScript("OnHide", done)

    local refresh, enable = control.Refresh, control.SetEnabled
    function control:Refresh()
        refresh(self)
        bar:SetValue(self.get())
    end
    function control:SetEnabled(on)
        enable(self, on)
        bar:EnableMouse(on ~= false)
        paint()
    end
    paint()
    control.slider, control.fill = bar, fill
    return bar
end
