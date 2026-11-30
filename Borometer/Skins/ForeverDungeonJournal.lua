local _, ns = ...

-- ForeverDungeonJournal (third-party journal for WoW Forever; wish 30.11.2026). Its code is not
-- at hand; the frame names come from /fstack in the game (30.11.2026): the window
-- ForeverDungeonJournalFrame and an inner homePanel draw BackdropTemplate surfaces (.Center),
-- the dungeon cards live in ForeverDungeonJournalHomeScroll and keep their own art. The window
-- gets the generic skin; inner backdrops are recoloured to Borometer surfaces (a post-hook holds the
-- colour when the addon sets it again), thin lines become hairlines, the title Borometer ink.
-- Cards, icons and the gold ring of the chosen tab (a choice: gold is allowed there) stay.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local SKIP = { ForeverDungeonJournalHomeScroll = true }
local MAX_DEPTH = 3
local busy = false

local function recolor(f)
    if busy then return end
    busy = true
    if type(f.SetBackdropColor) == "function" then f:SetBackdropColor(C.comb[1], C.comb[2], C.comb[3], 0.92) end
    if type(f.SetBackdropBorderColor) == "function" then
        local h = C.hairStrong
        f:SetBackdropBorderColor(h[1], h[2], h[3], h[4] or 1)
    end
    busy = false
end

local function surface(f)
    if type(f.SetBackdropColor) ~= "function" then return end
    if Skin.Once(f) then
        hooksecurefunc(f, "SetBackdropColor", recolor)
        if type(f.SetBackdropBorderColor) == "function" then hooksecurefunc(f, "SetBackdropBorderColor", recolor) end
    end
    recolor(f)
end

-- Thin textures (dividers, about 1-3 px) become hairlines; the gold line under the head was one.
local function lines(f)
    for _, r in ipairs({ f:GetRegions() }) do
        if r:IsObjectType("Texture") then
            local w, h = r:GetSize()
            if (h and h > 0 and h <= 3 and (w or 0) > 40) or (w and w > 0 and w <= 3 and (h or 0) > 40) then
                Skin.Tint(r, C.hairStrong, true)
            end
        end
    end
end

local function walk(f, depth)
    if depth > MAX_DEPTH then return end
    for _, child in ipairs({ f:GetChildren() }) do
        local name = child:GetName()
        if not (name and SKIP[name]) and not child:IsObjectType("Button") then
            local w = child:GetWidth() or 0
            if w >= 200 then surface(child) end
            lines(child)
            walk(child, depth + 1)
        end
    end
end

-- The title: the largest font string in the window's own regions or its head children.
local function findTitle(f)
    local best, size = nil, 0
    local function look(frame)
        for _, r in ipairs({ frame:GetRegions() }) do
            if r:IsObjectType("FontString") then
                local _, s = r:GetFont()
                if s and s > size then best, size = r, s end
            end
        end
    end
    look(f)
    for _, child in ipairs({ f:GetChildren() }) do
        if not child:IsObjectType("Button") then look(child) end
    end
    return best
end

local function inner(f)
    lines(f)
    walk(f, 1)
end

Skin:Register("ForeverDungeonJournal", "ForeverDungeonJournal", function()
    local f = ForeverDungeonJournalFrame
    if not Skin.IsWidget(f) then return end
    Skin.Window(f, { noTitle = true, title = findTitle(f) })
    inner(f)
    -- Panels are built when the window opens first; each show walks them again (cheap, once per open).
    f:HookScript("OnShow", function(self) ns.Debug.Guard("Skin:ForeverDungeonJournal", inner, self) end)
end)
