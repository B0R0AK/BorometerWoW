local _, ns = ...

-- Questie (also built for WoW Forever, Questie_Forever.toc; wish 30.11.2026). Read from Questie
-- 12.16 (Modules/Tracker/TrackerBaseFrame.lua, TrackerFadeTicker.lua): the tracker is
-- Questie_BaseFrame, a BackdropTemplate frame Questie colours from its own setting and fades
-- (alpha) on mouse over. Borometer keeps Questie's alpha (background on/off, fading) and swaps only
-- the colour for Borometer's comb, the border for a hairline. Lines and fonts stay Questie's own
-- settings. The tracker is built some seconds after login; a short poll waits for it.
-- The options window has its own skin and switch (Skins/QuestieOptions.lua). Not covered: Journey
-- (AceGUI, shared by many addons) - see RECHERCHE.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local busy = false

local function fill(self, _, _, _, a)
    if busy then return end
    busy = true
    self:SetBackdropColor(C.comb[1], C.comb[2], C.comb[3], a or 1)
    busy = false
end

local function edge(self, _, _, _, a)
    if busy then return end
    busy = true
    local h = C.hairStrong
    self:SetBackdropBorderColor(h[1], h[2], h[3], (a or 1) * (h[4] or 1))
    busy = false
end

local function skinBackdrop(f)
    if not Skin.IsWidget(f) or type(f.SetBackdropColor) ~= "function" or not Skin.Once(f) then return false end
    hooksecurefunc(f, "SetBackdropColor", fill)
    hooksecurefunc(f, "SetBackdropBorderColor", edge)
    if type(f.GetBackdropColor) == "function" then
        local _, _, _, a = f:GetBackdropColor()
        fill(f, nil, nil, nil, a)
    end
    if type(f.GetBackdropBorderColor) == "function" then
        local _, _, _, a = f:GetBackdropBorderColor()
        edge(f, nil, nil, nil, a)
    end
    return true
end

-- Expand buttons in front of the quests (linePool.expandQuest1..250, Questie's
-- Modules/Tracker/LinePool/ExpandQuestButton.lua): Blizzard's red minus and plus become quiet
-- glyphs (desaturated, dim); Questie's own ADD highlight still brightens them under the pointer.
-- Tint and desaturation survive Questie's SetTexture on every mode change. The focus buttons
-- keep their art: it tells the focus state.
local POOL = 250
local function quietButtons()
    for i = 1, POOL do
        local b = _G["linePool.expandQuest" .. i]
        if not Skin.IsWidget(b) then break end
        if Skin.IsWidget(b.texture) then Skin.Tint(b.texture, C.dim, true) end
    end
end

-- Borometer's typefaces in LibSharedMedia, so they can be picked in Questie's tracker settings
-- (and in every other addon that uses the shared list). Borometer does not write Questie's settings.
local function shareFonts()
    local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not lsm then return end
    lsm:Register("font", "BoroUI Text", Theme.body)
    lsm:Register("font", "BoroUI Text halbfett", Theme.bodyBold)
    lsm:Register("font", "BoroUI Anton", Theme.display)
    lsm:Register("statusbar", "BoroUI flach", Theme.bar)
end
Skin.ShareFonts = shareFonts

local function skinTracker()
    local base = Questie_BaseFrame
    if not skinBackdrop(base) then return false end
    quietButtons()
    local sizer = base.sizer
    if Skin.IsWidget(sizer) then
        for _, r in ipairs({ sizer:GetRegions() }) do Skin.Tint(r, C.dim, true) end
    end
    skinBackdrop(Questie_AutoComplete_Frame)
    return true
end

Skin:Register("Questie", "Questie", function()
    shareFonts()
    if skinTracker() then return end
    local tries = 0
    local handle
    handle = ns.Scheduler:Every(1, function()
        tries = tries + 1
        ns.Debug.Guard("Skin:Questie", skinTracker)
        if Skin.IsWidget(Questie_BaseFrame) or tries >= 60 then
            ns.Scheduler:Cancel(handle)
        end
    end, Skin)
end)
