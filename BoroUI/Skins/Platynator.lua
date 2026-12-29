local _, ns = ...

-- The settings windows of Platynator, Coolinator and Chattynator as BoroUI windows.
-- Nameplates and the addons' design data are never touched or taken over.
-- The window's name ends in the key of the addon's theme; no hooks on the windows.
local Skin = ns.Skin
local Theme = ns.Theme
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local PL = {}
ns.PlatynatorSkin = PL

-- skin key, addon, window names (without the theme's key), themes (else only "blizzard")
local SPECS = {
    { "Platynator", "Platynator", { "PlatynatorCustomiseDialog" } },
    { "Coolinator", "Coolinator", { "CoolinatorCustomiseDialog" } },
    -- Chattynator's chat skin is its own entry (Skins/Chattynator.lua); its windows have this one.
    { "ChattynatorDialog", "Chattynator", { "ChattynatorCustomiseDialog", "ChattynatorCustomiseTabDialog" },
        -- "Dark" (its default) and "Boxed" leave its windows in Blizzard's look.
        { "blizzard", "dark", "boxed" } },
}
local BLIZZARD = { "blizzard" }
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

-- Chattynator's small dialogs (search, rename, copy a line): text, input and buttons on a card.
local function dialog(f)
    CS.Strip(f)
    Skin.Hide(f.NineSlice)
    local card = CreateFrame("Frame", nil, f)
    card:SetAllPoints(f)
    card:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
    Theme:Plate(card, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = Theme.color.hairStrong, lit = true })
    Parts.Ink(f.text, "body", Theme.color.text)
    ns.SkinWalk.Walk(f, { label = "ChattynatorDialog" })
end
local DIALOGS = 6  -- as many kinds as Chattynator has

for _, spec in ipairs(SPECS) do
    local key, addon, names, themes = spec[1], spec[2], spec[3], spec[4] or BLIZZARD
    Skin:Register(key, addon, function()
        for _, name in ipairs(names) do
            for _, theme in ipairs(themes) do Skin.Await(name .. theme, function(f) adopt(f, key) end) end
        end
        if key == "ChattynatorDialog" then
            Skin.Await("ChattynatorCopyChatDialog", function(f) adopt(f, key) end)
            for i = 1, DIALOGS do Skin.Await("ChattynatorDialog" .. i, dialog) end
        end
    end)
end
