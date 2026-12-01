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

-- Surfaces drawn as NineSlice pieces (keys Center, TopEdge …), not as a backdrop: the brown inner
-- panel was one (homePanel.Center, tested 30.11.2026); tinted on every walk.
local EDGES = { "TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "TopLeftCorner", "TopRightCorner",
    "BottomLeftCorner", "BottomRightCorner" }

local function pieces(f)
    if not Skin.IsWidget(f.Center) or type(f.Center.SetVertexColor) ~= "function" then return end
    Skin.Tint(f.Center, { C.comb[1], C.comb[2], C.comb[3], 0.92 }, true)
    for _, k in ipairs(EDGES) do
        if Skin.IsWidget(f[k]) then Skin.Tint(f[k], C.hairStrong, true) end
    end
end

local function surface(f)
    pieces(f)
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
        if r:IsObjectType("Texture") or r:IsObjectType("Line") then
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

-- The title: the font string that reads "Journal" (the addon's title in every language seen),
-- else the largest one, in the window and its non-button children down to three levels (the
-- first version looked one level deep and missed it, 30.11.2026).
local function findTitle(f)
    local best, size, named = nil, 0, nil
    local function look(frame, depth)
        for _, r in ipairs({ frame:GetRegions() }) do
            if r:IsObjectType("FontString") then
                local text = r:GetText()
                if not named and type(text) == "string" and text:find("Journal") then named = r end
                local _, s = r:GetFont()
                if s and s > size then best, size = r, s end
            end
        end
        if depth >= 3 then return end
        for _, child in ipairs({ frame:GetChildren() }) do
            local name = child:GetName()
            if not child:IsObjectType("Button") and not child:IsObjectType("EditBox") and not (name and SKIP[name]) then
                look(child, depth + 1)
            end
        end
    end
    look(f, 1)
    return named or best
end

local function inner(f)
    pieces(f)
    lines(f)
    walk(f, 1)
end

local function skin(f)
    local title = findTitle(f)
    Skin.Window(f, { noTitle = true, title = title })
    -- "/boro skin add" may have given the window the generic skin first; the title ink then still
    -- has to be set here.
    Skin.TitleFont(title)
    inner(f)
    -- Panels are built when the window opens first; each show walks them again (cheap, once per open).
    f:HookScript("OnShow", function(self)
        ns.Debug.Guard("Skin:ForeverDungeonJournal", inner, self)
        Skin.TitleFont(findTitle(self))
    end)
end

-- The addon builds its window when it is opened first, not when it loads (tested 30.11.2026: the
-- skin found no window and never ran). No poll (review 30.11.2026: an endless poll kept the
-- scheduler's OnUpdate running): the window is looked for after mouse clicks (the minimap button,
-- a menu entry) and after key bindings fire, both cheap global lookups; the events go once it is
-- found.
local owner = {}
local function look()
    local f = ForeverDungeonJournalFrame
    if not Skin.IsWidget(f) then return end
    ns.Events:UnregisterAll(owner)
    ns.Debug.Guard("Skin:ForeverDungeonJournal", skin, f)
end

Skin:Register("ForeverDungeonJournal", "ForeverDungeonJournal", function()
    if Skin.IsWidget(ForeverDungeonJournalFrame) then return skin(ForeverDungeonJournalFrame) end
    for _, e in ipairs({ "GLOBAL_MOUSE_UP", "MODIFIER_STATE_CHANGED", "PLAYER_STARTED_MOVING" }) do
        ns.Events:Register(e, owner, function() C_Timer.After(0, look) end)
    end
    if hooksecurefunc and type(ChatEdit_SendText) == "function" then
        hooksecurefunc("ChatEdit_SendText", function() C_Timer.After(0, look) end)  -- slash commands
    end
end)
