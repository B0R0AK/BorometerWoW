local _, ns = ...
local L = ns.L

-- Shared building blocks of the three designers (unit frames: OwnFrames/Designer.lua, cast bars:
-- OwnFrames/CastDesigner.lua + CastInspector.lua, meter rows: DamageMeterSkin/RowDesign.lua).
-- Only what all of them do the same way; each designer keeps its own model and layout.
local K = {}
ns.DesignKit = K

-- Two-click question on a button (code review 02.12.2026: "Alle Elemente zurücksetzen" asks
-- first). Arm turns the label into the question; the next click within `seconds` runs the action,
-- leaving the button or waiting calls it off. Click returns true when it ran an armed action.
function K.Confirm(btn, label, seconds)
    local c = { token = 0 }
    function c.Disarm()
        c.token = c.token + 1
        btn.armed, c.action = false, nil
        btn.label:SetText(L(label))
    end
    function c.Arm(question, action)
        c.Disarm()
        btn.armed, c.action = true, action
        btn.label:SetText(question)
        local token = c.token
        C_Timer.After(seconds or 4, function() if c.token == token and btn.armed then c.Disarm() end end)
    end
    function c.Click()
        if not btn.armed then return false end
        local action = c.action
        c.Disarm()
        if action then action() end
        return true
    end
    btn:HookScript("OnLeave", function() if btn.armed then c.Disarm() end end)
    return c
end
