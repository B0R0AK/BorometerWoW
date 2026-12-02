local _, ns = ...

-- The settings windows of plusmouse's addons Platynator, Coolinator and Chattynator.
-- Platynator is a nameplate addon. BoroUI does not touch its nameplates: plates are protected or
-- forbidden in combat and carry secret values, and Platynator's looks are its own. Only the
-- settings window gets BoroUI's picture.
-- Read from Platynator 506 and Chattynator 235 (structure only, nothing taken over):
--   * the window is <Addon>CustomiseDialog<theme>, a ButtonFrameTemplate on UIParent, built on its
--     first open (Chattynator also: ChattynatorCustomiseTabDialog<theme> for one tab's filters);
--   * the addons have a skin system inside, but its listeners are private; the public tables
--     offer Platynator.API.ImportString(text, name) (imports a design or a profile in Platynator's
--     own data format into the player's settings and switches to it) and
--     Platynator.API.SetUnitTextOverride. Neither is a way to skin a window.
-- BoroUI ships no nameplate design through ImportString: a design is data in Platynator's format
-- built from Platynator's own pieces, it would be written into the player's Platynator settings,
-- and nothing of Platynator's design data may be taken over (the owner's rule).
-- With the addon's theme "Blizzard" the window becomes a BoroUI window; under another theme the
-- name differs and BoroUI stays out.
-- Redesigned 02.12.2026 without hooks on the windows: BoroUI's card under them, the controls by
-- structure (Skins/Walk.lua), repainted one frame after mouse presses while the window is open
-- (later tabs are built on their first show). The one hook left is not on these windows: finding
-- a window that does not exist yet is Skin.Await's job (mouse release, key change, and the chat
-- edit box closing after a slash command such as /platy).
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
