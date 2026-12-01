local _, ns = ...

-- Platynator (wish 01.12.2026). Its source is not public; names from the user's frame stack: the
-- options window is PlatynatorCustomiseDialog<skin> (here "blizzard", a ButtonFrameTemplate with
-- NineSlice and Bg), built on first open, with top tabs, buttons, sliders and dropdowns. With
-- Platynator's own "Blizzard" look it becomes a Borometer window; Skin.Window walks its controls.
-- Platynator's other looks are its own choice and stay untouched. The nameplates themselves are
-- Platynator's design and stay.
local Skin = ns.Skin

Skin:Register("Platynator", "Platynator", function()
    Skin.Await("PlatynatorCustomiseDialogblizzard", function(f)
        Skin.Window(f, {})
        -- Panels of later tabs are built on their first show.
        f:HookScript("OnShow", function(self) ns.Debug.Guard("Skin:Platynator", Skin.Scan, self) end)
    end)
end)
