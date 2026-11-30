local _, ns = ...

-- Questie (also built for WoW Forever, Questie_Forever.toc; wish 30.11.2026). Read from Questie
-- 12.16 (Modules/Tracker/TrackerBaseFrame.lua, TrackerFadeTicker.lua): the tracker is
-- Questie_BaseFrame, a BackdropTemplate frame Questie colours from its own setting and fades
-- (alpha) on mouse over. Borometer keeps Questie's alpha (background on/off, fading) and swaps only
-- the colour for Borometer's comb, the border for a hairline. Lines and fonts stay Questie's own
-- settings. The tracker is built some seconds after login; a short poll waits for it.
-- Not covered: Journey and the options window (AceGUI, shared by many addons) - see RECHERCHE.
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

local function skinTracker()
    local base = Questie_BaseFrame
    if not skinBackdrop(base) then return false end
    local sizer = base.sizer
    if Skin.IsWidget(sizer) then
        for _, r in ipairs({ sizer:GetRegions() }) do Skin.Tint(r, C.dim, true) end
    end
    skinBackdrop(Questie_AutoComplete_Frame)
    return true
end

Skin:Register("Questie", "Questie", function()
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
