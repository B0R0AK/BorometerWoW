local _, ns = ...

-- Options windows of plusmouse's addons (Platynator, Coolinator, Chattynator; wish 01.12.2026).
-- Their source is not public; names from the user's frame stacks: the options window is
-- <Addon>CustomiseDialog<skin> (here "blizzard", a ButtonFrameTemplate with NineSlice and Bg),
-- built at login or on first open, with top tabs, buttons, sliders and dropdowns. With the
-- addon's own "Blizzard" look it becomes a Borometer window; Skin.Window walks its controls.
-- The addons' other looks are their own choice and stay untouched; so do nameplates, cooldown
-- displays and chat.
local Skin = ns.Skin

local ADDONS = { "Platynator", "Coolinator", "Chattynator" }

for _, addon in ipairs(ADDONS) do
    -- Chattynator's chat skin is its own entry (Skins/Chattynator.lua); its dialog has this one.
    local key = addon == "Chattynator" and "ChattynatorDialog" or addon
    Skin:Register(key, addon, function()
        Skin.Await(addon .. "CustomiseDialogblizzard", function(f)
            Skin.Window(f, {})
            -- Panels of later tabs are built on their first show.
            f:HookScript("OnShow", function(self) ns.Debug.Guard("Skin:" .. addon, Skin.Scan, self) end)
        end)
    end)
end
