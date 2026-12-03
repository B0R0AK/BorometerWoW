local _, ns = ...

-- The settings windows of Platynator, Coolinator and Chattynator as BoroUI windows.
-- Nameplates and the addons' design data are never touched or taken over.
-- Only with the addon's theme "Blizzard"; no hooks on the windows.
local Skin = ns.Skin
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local PL = {}
ns.PlatynatorSkin = PL

-- skin key, addon, window names (without the theme's key)
local SPECS = {
    { "Platynator", "Platynator", { "PlatynatorCustomiseDialog" } },
    { "Coolinator", "Coolinator", { "CoolinatorCustomiseDialog" } },
    -- Chattynator's chat skin is its own entry (Skins/Chattynator.lua); its windows have this one.
    { "ChattynatorDialog", "Chattynator", { "ChattynatorCustomiseDialog", "ChattynatorCustomiseTabDialog" } },
}
local THEME = "blizzard"
local watchers = setmetatable({}, { __mode = "k" })  -- window -> watcher

local function adopt(win, label)
    if watchers[win] then return end
    local ctx = { label = label }
    local function paint()
        CS.Window(win, label)
        ns.SkinWalk.Walk(win, ctx)
        Parts.PaintInks()
    end
    local w = PS.Watcher(label, paint)
    watchers[win] = w
    paint()
    w.Attach(win)
end
function PL.Watcher(win) return watchers[win] end  -- tests
-- Other skins of windows built the same way (Skins/ChatSpotlight.lua).
PL.Adopt = adopt

for _, spec in ipairs(SPECS) do
    local key, addon, names = spec[1], spec[2], spec[3]
    Skin:Register(key, addon, function()
        for _, name in ipairs(names) do
            Skin.Await(name .. THEME, function(f) adopt(f, key) end)
        end
    end)
end
