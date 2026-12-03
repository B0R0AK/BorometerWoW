local _, ns = ...

-- ForeverDungeonJournal (a third-party dungeon journal for WoW Forever). Read from its public
-- source, version 1.8.3 (structure only, nothing taken over): the window ForeverDungeonJournalFrame
-- is built on its first open; panels, buttons, rows, menus and the dungeon cards are frames with
-- BackdropTemplate; the addon shows a choice by setting the backdrop's colours (a bright border,
-- a lighter fill) and paints every surface in the colours of a per-dungeon theme; mode tabs and
-- route buttons are UIPanelButtons whose chosen one is disabled; lists are plain scroll frames.
-- It has no skin interface.
-- So the window is walked by structure, and the versions the player runs may name things
-- differently (the walk knows no names beyond the window and a few optional keys):
--   * a backdrop is made invisible through the alpha of its pieces (Blizzard's backdrop code
--     sets textures and vertex colours, never the alpha, so this holds without a hook) and a
--     BoroUI plate lies on the same frame;
--   * the choice is read from the addon's own backdrop colours on every paint;
--   * cards (buttons with `.art`) keep their picture and get a dark frame with a hairline and
--     the light edge; the addon's blue "edit" border stays readable as the ring's colour.
-- Hookless: no field, no hooksecurefunc, no HookScript, no SetScript on the addon's frames;
-- forbidden frames are passed over. Painted when the window shows and one frame after mouse
-- presses over it (pages and rows are built on demand), once more 0.4 s later and after the
-- quest and item events the addon refreshes on (it sets its inks and art again then); closed,
-- nothing listens. The art under the pages and the inks: Skins/ForeverDungeonJournalPaper.lua.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local P = ns.ForeverJournalPaper

local FJ = {}
ns.ForeverJournalSkin = FJ

local WINDOW = "ForeverDungeonJournalFrame"
local MAX_DEPTH = 12
local PIECES = { "Center", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "TopLeftCorner", "TopRightCorner",
    "BottomLeftCorner", "BottomRightCorner" }
local TAB_KEYS = { "bossesTab", "questsTab", "mapTab", "dungeonRouteButton" }  -- chosen = disabled (1.8.3)
local LATIN = { "frizqt", "arialn", "morpheus", "skurri" }
local state = setmetatable({}, { __mode = "k" })   -- frame -> { plate, on, ... }
local seen = setmetatable({}, { __mode = "k" })
local mine = setmetatable({}, { __mode = "k" })    -- BoroUI's own frames and textures in the window
local cards = setmetatable({}, { __mode = "k" })   -- window -> { frame, plate, entry }
local EVENTS = { "QUEST_LOG_UPDATE", "GET_ITEM_INFO_RECEIVED" }
local owner = ns.Perf.Tag({}, "Skins")
local force, settling, last = 0, false, false

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function is(f, kind) return type(f.IsObjectType) == "function" and f:IsObjectType(kind) end
local function once(obj)
    if not isWidget(obj) or seen[obj] then return false end
    seen[obj] = true
    return true
end
local function own(plate)
    for _, t in ipairs(plate.ring or {}) do mine[t] = true end
    for _, key in ipairs({ "lit", "fill", "shadow" }) do
        if plate[key] then mine[plate[key]] = true end
    end
    return plate
end
-- Regions and children into reused lists (Skin.Collect), no table per frame of the walk
-- (performance review 03.12.2026). One list of regions is enough: texts() and lines() each fill
-- and finish it before anything else asks; the children need one list per depth of the walk.
local EMPTY = {}
local regionList = {}
local childLists = {}
local function regionsOf(f)
    local m = f.GetRegions
    if type(m) ~= "function" then return EMPTY end
    Skin.Collect(regionList, m(f))
    return regionList
end
local function childrenOf(f, depth)
    local m = f.GetChildren
    if type(m) ~= "function" then return EMPTY end
    local t = childLists[depth]
    if not t then
        t = {}
        childLists[depth] = t
    end
    Skin.Collect(t, m(f))
    return t
end

-- Is this font file one of Blizzard's Latin faces? Asked for every text on every paint; the
-- answer per file name is kept (a handful of names), so no lower-cased copy per text.
local latinFile = {}
local function isLatinFace(file)
    local known = latinFile[file]
    if known == nil then
        known = false
        local lower = file:lower()
        if not lower:find("cyr", 1, true) then
            for _, key in ipairs(LATIN) do
                if lower:find(key, 1, true) then known = true; break end
            end
        end
        latinFile[file] = known
    end
    return known
end

local function hasBackdrop(f)
    return isWidget(f.Center) and type(f.GetBackdropColor) == "function"
end
local function quiet(f)
    for _, key in ipairs(PIECES) do
        local piece = f[key]
        if isWidget(piece) and type(piece.SetAlpha) == "function" then piece:SetAlpha(0) end
    end
end
local function plain(a, b, c) return ns.IsPlain(a) and ns.IsPlain(b) and ns.IsPlain(c) end
local function warm(r, g, b) return r >= 0.9 and g >= 0.7 and g <= 0.9 and b <= 0.4 end

-- The addon's own state of a backdrop frame: `on` when its border is bright or its fill is lifted
-- (1.8.3: rest borders stay under 0.9, chosen ones are the title colour; rest fills under 0.2,
-- chosen ones from 0.23). `ring`: the colour to show, gold for the addon's golds, else its own.
local function chosen(f, win)
    if f == win.questShareButton then return false end
    local r, g, b = f:GetBackdropBorderColor()
    if plain(r, g, b) and math.max(r, g, b) >= 0.9 then
        return true, (warm(r, g, b) or (r >= 0.85 and g >= 0.7)) and C.gold or { r, g, b, 1 }
    end
    local fr, fg, fb = f:GetBackdropColor()
    if plain(fr, fg, fb) and math.max(fr, fg, fb) >= 0.21 and not P.Green(fr, fg, fb) then return true, C.gold end
    return false
end

-- Texts: BoroUI's faces at the addon's sizes, only over Blizzard's Latin faces (the addon sets
-- other faces for other scripts). The inks: P.Ink.
local function texts(f, tile, button)
    for _, r in ipairs(regionsOf(f)) do
        if usable(r) and is(r, "FontString") and not mine[r] then
            local text = type(r.GetText) == "function" and r:GetText() or nil
            if issecretvalue and issecretvalue(text) then text = nil end
            local latinText = type(text) ~= "string" or not text:find("[\208-\255]")
            local file, size = r:GetFont()
            if type(file) == "string" and ns.IsPlain(file) and ns.IsPlain(size) and latinText and isLatinFace(file) then
                local face = (size >= 18 and Theme.display) or (size >= 14 and Theme.bodyBold) or Theme.body
                r:SetFont(face, size, Theme:Flags(""))
            end
            P.Ink(r, text, tile, button)
        end
    end
end

-- Thin horizontal textures (the gold lines of the head) become hairlines.
local function lines(f)
    for _, r in ipairs(regionsOf(f)) do
        if usable(r) and CS.IsTexture(r) and not mine[r] and not seen[r] then
            local w, h = r:GetSize()
            if plain(w, h, 0) and h > 0 and h <= 2.5 and w > 40 then
                seen[r] = true
                Skin.Tint(r, C.hairStrong, true)
            end
        end
    end
end

local function wash(b, tex, inset)
    local h = tex or (type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()) or nil
    if not isWidget(h) and type(b.SetHighlightTexture) == "function" then
        b:SetHighlightTexture(Theme.bar)
        h = b:GetHighlightTexture()
    end
    if CS.IsTexture(h) then Parts.Wash(h, inset) end
end

-- A button with a backdrop: one plate whose fill and ring follow the addon's choice.
local function backdropButton(f, win)
    local s = state[f]
    if not s then
        s = { plate = own(Theme:Plate(f, { radius = R.control, grad = Theme.grad.lift2, ring = C.ctlEdge, lit = true })) }
        state[f] = s
        wash(f, nil, 1)
    end
    quiet(f)
    local on, ring = chosen(f, win)
    if on ~= s.on or ring ~= s.ring then
        s.on, s.ring = on, ring
        s.plate:SetFill(on and Theme.grad.surfOn or Theme.grad.lift2)
        s.plate:SetRing(on and ring or C.ctlEdge)
    end
end
function FJ.State(f) return state[f] end  -- tests

-- A dungeon card: the picture stays; a dark frame with hairline and light edge around it.
local function tile(f)
    local s = state[f]
    if not s then
        s = { tile = true, plate = own(Theme:Plate(f, { fill = C.pitch, ring = C.hairStrong, lit = true, keepRing = true })) }
        state[f] = s
        if CS.IsTexture(f.highlight) then Parts.Wash(f.highlight, 4) end
    end
    quiet(f)
    local r, g, b = f:GetBackdropBorderColor()
    local ring = C.hairStrong
    -- A bright border that is not one of the addon's golds carries a state (blue: edit mode).
    if plain(r, g, b) and math.max(r, g, b) >= 0.9 and not (r >= 0.85 and g >= 0.7) then ring = { r, g, b, 1 } end
    if ring ~= C.hairStrong or s.ring ~= C.hairStrong then
        s.ring = ring
        s.plate:SetRing(ring)
    end
end

-- A panel, an inset or a menu: the addon's own opacity tells a menu (opaque) from a well; a
-- frame that carried paper (the quest detail, opaque in the addon) is a well.
local function panel(f, paper)
    if not state[f] then
        local _, _, _, a = f:GetBackdropColor()
        local opaque = not paper and ns.IsPlain(a) and a >= 0.97
        local opts = opaque and { radius = R.popover, grad = Theme.grad.surfTip, alpha = 1, ring = C.hairStrong, keepRing = true }
            or { radius = R.nest, fill = C.well, ring = C.hair }
        state[f] = { panel = true, opaque = opaque, paper = paper, plate = own(Theme:Plate(f, opts)) }
    end
    quiet(f)
end

-- UIPanelButtonTemplate. The mode tabs among them are chosen while the addon has them disabled.
local function templateButton(f, tab)
    CS.Button(f)
    if not tab or not CS.Free(f) then return end
    local s = state[f]
    if not s then
        s = { tab = true, plate = own(Theme:Plate(f, { radius = R.control, grad = Theme.grad.surfOn, ring = C.gold,
            keepRing = true, base = 1 })) }
        state[f] = s
        if type(f.SetDisabledFontObject) == "function" then f:SetDisabledFontObject(Theme:FontObject("labelBold", "lite")) end
    end
    s.on = type(f.IsEnabled) == "function" and f:IsEnabled() == false
    s.plate:SetShown(s.on)
end

-- A classic scroll bar (UIPanelScrollBarTemplate): a narrow well, a bronze thumb, no arrow art.
local function slider(f)
    if isWidget(f.Track) then return Parts.ScrollBar(f) end
    if not once(f) then return end
    local thumb = f.ThumbTexture or (type(f.GetThumbTexture) == "function" and f:GetThumbTexture()) or nil
    CS.Strip(f, CS.IsTexture(thumb) and { [thumb] = true } or nil)
    own(Theme:Plate(f, { fill = C.well, ring = false, inset = 5 }))
    if CS.IsTexture(thumb) then
        thumb:SetTexture(Theme.bar)
        thumb:SetVertexColor(C.thumb[1], C.thumb[2], C.thumb[3], 1)
        thumb:SetWidth(6)
    end
    P.Arrow(f.ScrollUpButton)
    P.Arrow(f.ScrollDownButton)
end

local function atlasOf(b)
    local t = type(b.GetNormalTexture) == "function" and b:GetNormalTexture()
    local a = CS.IsTexture(t) and type(t.GetAtlas) == "function" and t:GetAtlas() or nil
    return type(a) == "string" and a:lower() or ""
end

-- A button without a backdrop, directly in the window: the close button, the size grip, arrows.
local function plainButton(f, win)
    if not CS.Free(f) or seen[f] then return end
    if atlasOf(f):find("redbutton", 1, true) then
        seen[f] = true
        Parts.Close(f)
        return
    end
    local w, h = f:GetSize()
    local label = type(f.GetText) == "function" and f:GetText() or nil
    if f:GetParent() == win and plain(w, h, 0) and w <= 32 and h <= 32 and (label == nil or label == "")
        and CS.IsTexture(type(f.GetNormalTexture) == "function" and f:GetNormalTexture()) then
        seen[f] = true
        CS.Glyph(f)
        return
    end
    -- Rows and menu entries: Blizzard's blue highlight art becomes BoroUI's wash.
    local hl = type(f.GetHighlightTexture) == "function" and f:GetHighlightTexture()
    if CS.IsTexture(hl) then
        seen[f] = true
        Parts.Wash(hl, 0)
    end
end

local function isTab(f, win)
    for _, key in ipairs(TAB_KEYS) do
        if win[key] == f then return true end
    end
    return false
end

local function walk(f, win, depth, inTile)
    if not usable(f) or mine[f] or depth > MAX_DEPTH then return end
    if is(f, "EditBox") then
        if hasBackdrop(f) then quiet(f) end
        Parts.EditBox(f)
        return
    end
    if is(f, "CheckButton") then
        if once(f) and type(f.GetCheckedTexture) == "function" then Skin.CheckButton(f) end
        return
    end
    if is(f, "Slider") then return slider(f) end
    local tileHere = false
    if is(f, "Button") then
        if isWidget(f.Left) and isWidget(f.Right) then
            templateButton(f, isTab(f, win))
            texts(f, false, true)
            return
        elseif CS.IsTexture(f.art) and hasBackdrop(f) then
            tile(f)
            tileHere = true
        elseif hasBackdrop(f) then
            backdropButton(f, win)
        else
            plainButton(f, win)
        end
        texts(f, inTile or tileHere, true)
    else
        local paper = P.Quiet(f, mine)
        if hasBackdrop(f) and f ~= win then panel(f, paper) end
        texts(f, inTile, false)
        lines(f)
    end
    for _, child in ipairs(childrenOf(f, depth)) do walk(child, win, depth + 1, inTile or tileHere) end
end

-- The window: the addon's rock backdrop invisible, BoroUI's card one level under it.
local function card(win)
    local o = cards[win]
    if not o then
        local f = CreateFrame("Frame", nil, win)
        f:SetAllPoints(win)
        mine[f] = true
        local plate = own(Theme:Plate(f, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true }))
        o = { frame = f, plate = plate }
        if Skin.RegisterWindow then o.entry = Skin.RegisterWindow("ForeverDungeonJournal", win, plate, nil, false) end
        cards[win] = o
    end
    quiet(win)
    local l = type(win.GetFrameLevel) == "function" and win:GetFrameLevel()
    o.frame:SetFrameLevel(math.max(0, (type(l) == "number" and l or 1) - 1))
    local title = win.mainTitle
    if isWidget(title) and type(title.SetFont) == "function" then
        mine[title] = true  -- the walk leaves the title's face and ink to the window look
        if o.entry then
            o.entry.title = title
            Skin.TitleFont(title, o.entry)
        else
            Skin.Font(title, "section", C.text)
        end
    end
    return o
end
function FJ.Card(win) return cards[win] end  -- tests

-- The addon refreshes a quest's page again when its data arrives: one more paint 0.4 s later.
local function settle()
    settling = false
    if not FJ.watch.open then return end
    force, last = math.max(force, 1), true
    FJ.watch.Refresh()
    last = false
end
local function later()
    if settling or not FJ.watch.open then return end
    settling = true
    C_Timer.After(0.4, settle)
end

function FJ.Paint(win)
    win = win or rawget(_G, WINDOW)
    if not usable(win) then return end
    -- Clicks elsewhere on the screen change nothing in the journal: no walk for them.
    if force > 0 then
        force = force - 1
    elseif not (type(win.IsMouseOver) == "function" and win:IsMouseOver()) then
        return
    end
    card(win)
    P.Named(win)
    walk(win, win, 0, false)
    Parts.PaintInks()
    if not last then later() end
end

FJ.watch = PS.Watcher("ForeverDungeonJournal", function() FJ.Paint() end)
function FJ.IsOn() return FJ.on == true end
local function open()
    force = 2
    FJ.watch.Open()
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, owner, later) end
end
local function close()
    FJ.watch.Close()
    ns.Events:UnregisterAll(owner)
end

local function adopt(win)
    if FJ.on or not usable(win) then return end
    FJ.on = true
    -- BoroUI's own child tells when the addon shows and hides its window; the show paints twice
    -- (now and a frame later), whatever the pointer is over.
    local probe = CS.Probe(win, open, close)
    if probe then mine[probe] = true end
    if type(win.IsShown) == "function" and win:IsShown() then open() end
end

-- Without the addon the skin never runs. The window is built on its first open (minimap button,
-- key binding, /fdj): Skin.Await looks for the global after clicks, key changes and slash commands.
Skin:Register("ForeverDungeonJournal", "ForeverDungeonJournal", function()
    Skin.Await(WINDOW, adopt)
end)
