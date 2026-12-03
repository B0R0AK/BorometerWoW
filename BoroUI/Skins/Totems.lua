local _, ns = ...

-- Totems in BoroUI's look (wish 02.12.2026: "Totembar auch"). Two of Blizzard's displays:
--   the totem bar   MultiCastActionBarFrame (Blizzard_ActionBar/Shared, loaded for WoW Forever,
--                   Wrath and Cataclysm; Edit Mode's system "Totem Bar"): twelve secure action
--                   buttons on three pages, four slot buttons under them (shown where no totem is
--                   chosen), the buttons that call and recall all totems, and a flyout.
--   placed totems   TotemFrame (Blizzard_UnitFrame/Mainline, also in Forever): buttons from a pool
--                   under the player frame, one per standing totem, with time left and swipe.
-- Both are touchy: the bar's buttons are protected, and a right click on a placed totem ends in
-- DestroyTotem, which must not run tainted. So, like the action bars (Skins/ActionButton.lua): no
-- field in Blizzard's tables, no hooksecurefunc, no HookScript, no SetScript, none of Blizzard's
-- Lua methods called. Only widget calls on the buttons' own regions and BoroUI's textures.
-- The totem bar's buttons become BoroUI's action button tiles (edge, cropped symbol, washes,
-- texts from the action bar settings); the coloured frame art of the four elements goes, the
-- element's rune in an empty slot stays. Out of combat only (ns.Combat:Defer).
-- A placed totem becomes a square tile: the round frame and mask go, the symbol is cropped, the
-- swipe covers the square, the time left stands in Anton. Blizzard keeps colouring the time
-- (yellow, white for the last seconds) and filling symbol and swipe. TotemFrame is a layout frame
-- (HorizontalLayoutFrame): it gets no child, the tile lies in each button.
-- Blizzard's updates are followed by the events that cause them, one frame later. Size, place and
-- the flyout stay Blizzard's.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local TS = {}
ns.TotemSkin = TS

local CROP = 0.08
local seen = setmetatable({}, { __mode = "k" })   -- slot button or placed totem -> its BoroUI parts
local scratch = {}

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

-- The totem bar ----------------------------------------------------------------------------------
local function actionButton(b)
    if not usable(b) then return end
    ns.ActionButtonSkin.Style(b)
    Skin.ActionText(b)
    Skin.Hide(b.overlayTex)
end

local function spellButton(b)
    if not usable(b) then return end
    ns.ActionButtonSkin.Style(b)
    Skin.ActionText(b)
    -- The frame art of these two is a texture named <button>Highlight (MultiCastSpellButton).
    local name = type(b.GetName) == "function" and b:GetName()
    if type(name) == "string" then Skin.Hide(rawget(_G, name .. "Highlight")) end
end

-- A slot without a totem: Blizzard's rune of the element on BoroUI's well.
local function slotButton(b)
    if not usable(b) then return end
    Skin.Hide(b.overlayTex)
    if seen[b] then return end
    local p = { plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, keepRing = true }) }
    if type(b.SetHighlightTexture) == "function" then
        b:SetHighlightTexture(Theme.bar)
        local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
        if usable(h) then
            h:SetVertexColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 1)
            h:SetAlpha(0.14)
            h:SetBlendMode("ADD")
            h:ClearAllPoints()
            h:SetAllPoints(b)
            p.highlight = h
        end
    end
    seen[b] = p
end

local queued = false
local function bar()
    queued = false
    if not usable(rawget(_G, "MultiCastActionBarFrame")) then return end
    for i = 1, 12 do ns.Debug.Guard("Skin:Totems", actionButton, rawget(_G, "MultiCastActionButton" .. i)) end
    for i = 1, 4 do ns.Debug.Guard("Skin:Totems", slotButton, rawget(_G, "MultiCastSlotButton" .. i)) end
    ns.Debug.Guard("Skin:Totems", spellButton, rawget(_G, "MultiCastSummonSpellButton"))
    ns.Debug.Guard("Skin:Totems", spellButton, rawget(_G, "MultiCastRecallSpellButton"))
    ns.ActionButtonSkin.Slots()
end
-- In combat the pass waits once, however many events arrive.
function TS.Bar()
    if queued then return end
    queued = true
    ns.Combat:Defer(bar)
end

-- Placed totems ----------------------------------------------------------------------------------
local function tile(b)
    if seen[b] or not usable(b) then return end
    local icon = b.Icon
    local tex = usable(icon) and icon.Texture
    if not usable(tex) or type(tex.SetTexCoord) ~= "function" then return end
    Skin.Hide(b.Border)
    if usable(icon.TextureMask) and type(tex.RemoveMaskTexture) == "function" then tex:RemoveMaskTexture(icon.TextureMask) end
    tex:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
    local cd = icon.Cooldown
    if usable(cd) and type(cd.SetSwipeTexture) == "function" then cd:SetSwipeTexture(Theme.bar) end
    -- BoroUI's own frame in the button, under the symbol (which shares the button's level).
    local back = CreateFrame("Frame", nil, b)
    back:SetPoint("TOPLEFT", icon, "TOPLEFT", -2, 2)
    back:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
    back:SetFrameLevel(math.max(0, b:GetFrameLevel() - 1))
    local p = { back = back }
    p.plate = Theme:Plate(back, { grad = Theme.grad.lift2, ring = C.hairStrong, keepRing = true, lit = true })
    local time = b.Duration
    if usable(time) and type(time.SetFont) == "function" then
        time:SetFont(Theme.display, Theme.fs.micro, "OUTLINE")
        p.time = time
    end
    seen[b] = p
end

local function placed()
    local f = rawget(_G, "TotemFrame")
    if not usable(f) or type(f.GetChildren) ~= "function" then return end
    local n = Skin.Collect(scratch, f:GetChildren())
    for i = 1, n do
        local b = scratch[i]
        if isWidget(b) and not seen[b] and usable(b) and usable(b.Icon) then
            -- The buttons are plain; should one be protected after all, it waits for the end of combat.
            if type(b.IsProtected) == "function" and b:IsProtected() and InCombatLockdown() then
                ns.Combat:Defer(ns.Debug.Guard, "Skin:Totems", tile, b)
            else
                ns.Debug.Guard("Skin:Totems", tile, b)
            end
        end
    end
end
TS.Placed = placed
function TS.PartsOf(b) return seen[b] end  -- tests

-- One pass per frame, after Blizzard's own handler of the same event.
local pending = false
local function pass()
    pending = false
    if not TS.on then return end
    placed()
    if TS.bar then TS.Bar() end
end
local function later()
    if pending then return end
    pending = true
    C_Timer.After(0, pass)
end

-- A totem was placed or ran out: only the placed totems change, the bar's buttons stay as they are
-- (performance review 03.12.2026: the whole bar was styled again on every totem).
local pendingPlaced = false
local function passPlaced()
    pendingPlaced = false
    if TS.on then placed() end
end
local function laterPlaced()
    if pendingPlaced or pending then return end
    pendingPlaced = true
    C_Timer.After(0, passPlaced)
end

local owner = ns.Perf.Tag({}, "Skins")
local EVENTS = { "PLAYER_ENTERING_WORLD", "UPDATE_MULTI_CAST_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM", "PLAYER_TALENT_UPDATE" }

Skin:Register("Totems", nil, function()
    if TS.on then return end
    TS.bar = usable(rawget(_G, "MultiCastActionBarFrame"))
    if not TS.bar and not usable(rawget(_G, "TotemFrame")) then return end
    TS.on = true
    placed()
    if TS.bar then bar() end
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, owner, later) end
    ns.Events:Register("PLAYER_TOTEM_UPDATE", owner, laterPlaced)
end)
