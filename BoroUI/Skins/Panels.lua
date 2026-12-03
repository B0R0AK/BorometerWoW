local _, ns = ...

-- Shared pieces of the hookless window skins for merchant, trainer, loot, loot rolls, gossip and
-- talents (Skins/Merchant.lua, Trainer.lua, Loot.lua, LootRoll.lua, Gossip.lua, Talents.lua).
-- The rules are those of the character window (Skins/Character.lua): nothing is written into the
-- Lua tables of Blizzard's frames (no field, no Mixin, no hooksecurefunc, no SetScript, no
-- HookScript), Blizzard's regions only get widget calls for the look, protected frames are left
-- alone in combat. Buying, training, looting, rolling, the choice in a conversation and applying
-- talents stay Blizzard's scripts; none is replaced.
--   Watcher   a window's signals instead of hooks: BoroUI's own child frame tells when Blizzard
--             shows and hides the window; while it is open the window's events and every mouse
--             press and release paint once, one frame later. Closed, nothing listens.
--   Tab       PanelTabButtonTemplate and TabSystemButtonTemplate without a hook: the choice is
--             read from Blizzard's own "active" art, the inks are the button's font objects.
--   Rows      rows of a ScrollBox: those that exist now, and through the ScrollBox's own callback
--             registry (ScrollUtil.AddInitializedFrameCallback) those that come while scrolling.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin

local PS = {}
ns.PanelSkin = PS

local seen = setmetatable({}, { __mode = "k" })    -- anything styled once
local tabs = setmetatable({}, { __mode = "k" })    -- tab -> { on = plate }
local boxes = setmetatable({}, { __mode = "k" })   -- ScrollBox -> true (callback registered)
local MOUSE = { "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP" }

function PS.Once(obj)
    if not isWidget(obj) or seen[obj] then return false end
    seen[obj] = true
    return true
end

function PS.Watcher(label, paint, events)
    local w = { open = false }
    local owner, pending = ns.Perf.Tag({}, "Skins"), false
    local function run() ns.Debug.Guard("Skin:" .. label, paint) end
    local function now()
        pending = false
        if w.open then run() end
    end
    function w.Later()
        if pending or not w.open then return end
        pending = true
        C_Timer.After(0, now)
    end
    function w.Open()
        local was = w.open
        w.open = true
        run()
        w.Later()  -- once more after Blizzard's own OnShow work
        if was then return end
        for _, e in ipairs(MOUSE) do ns.Events:Register(e, owner, w.Later) end
        for _, e in ipairs(events or {}) do ns.Events:Register(e, owner, w.Later) end
    end
    function w.Close()
        w.open = false
        ns.Events:UnregisterAll(owner)
    end
    -- A setting changed: paint now if the window is up.
    function w.Refresh()
        if w.open then run() end
    end
    -- The skin can run late (it waits for the end of combat): the window may be open already.
    function w.Attach(win)
        if not isWidget(win) then return end
        CS.Probe(win, w.Open, w.Close)
        if type(win.IsShown) == "function" and win:IsShown() then w.Open() end
    end
    return w
end

-- Font objects with the face and size of one of Blizzard's (so a text keeps its width) in one of
-- BoroUI's inks. For tabs whose text carries inline art at its end (the dual spec tabs: a check
-- mark or a lock), which a wider face would cut off.
local copies = {}
local function fontCopy(base, ink)
    local key = base .. ":" .. ink
    if copies[key] then return copies[key] end
    local f = CreateFont("BoroUIFontCopy_" .. base .. "_" .. ink)
    local src = rawget(_G, base)
    if isWidget(src) and type(f.CopyFontObject) == "function" then f:CopyFontObject(src) end
    local c = C[ink]
    f:SetTextColor(c[1], c[2], c[3], 1)
    copies[key] = f
    return f
end
PS.FontCopy = fontCopy

local TAB_ART = { "Left", "Right", "Middle", "LeftActive", "RightActive", "MiddleActive", "LeftHighlight",
    "RightHighlight", "LeftDisabled", "RightDisabled", "MiddleDisabled" }

-- One tab. `metrics`: name of the Blizzard font object whose face and size the text keeps.
-- The font objects are set on every paint: Blizzard's SetTabSelected puts its own back.
-- `shape` (optional): { top, bottom, side } px taken off the tab's box for the plate, and
-- rest = true for a quiet plate under the tabs that are not chosen. For tabs whose text Blizzard
-- sets off the middle (the dual spec switch: 4 px down, a tab hanging on the border below it):
-- the plate sits around the text, and every tab reads as a box (tested 02.12.2026: the chosen
-- plate stood above its text, the other tab was loose text beside it).
function PS.Tab(tab, metrics, shape)
    if not isWidget(tab) or not CS.Free(tab) then return end
    local t = tabs[tab]
    if not t then
        for _, key in ipairs(TAB_ART) do Skin.Hide(tab[key]) end
        if CS.IsTexture(tab.MiddleHighlight) then Parts.Wash(tab.MiddleHighlight, 3) end
        local anchor
        if shape then
            anchor = CreateFrame("Frame", nil, tab)
            anchor:SetPoint("TOPLEFT", tab, "TOPLEFT", shape.side or 0, -(shape.top or 0))
            anchor:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -(shape.side or 0), shape.bottom or 0)
        end
        t = {}
        if shape and shape.rest then
            t.off = Theme:Plate(tab, { radius = R.nest, grad = Theme.grad.lift1, ring = C.hair, inset = 2,
                anchor = anchor })
        end
        t.on = Theme:Plate(tab, { radius = R.nest, grad = Theme.grad.surfOn, ring = C.ctlEdge, inset = 2,
            anchor = anchor })
        tabs[tab] = t
    end
    local active = tab.LeftActive
    local chosen
    if isWidget(active) and type(active.IsShown) == "function" then
        chosen = active:IsShown() and true or false
    else
        chosen = type(tab.IsEnabled) == "function" and tab:IsEnabled() == false
    end
    t.on:SetShown(chosen)
    if t.off then t.off:SetShown(not chosen) end
    t.chosen = chosen
    t.locked = not chosen and type(tab.IsEnabled) == "function" and tab:IsEnabled() == false
    if type(tab.SetNormalFontObject) ~= "function" then return end
    local function font(role, ink)
        if metrics then return fontCopy(metrics, ink) end
        return Theme:FontObject(role, ink)
    end
    if chosen then
        local f = font("labelBold", "lite")
        tab:SetNormalFontObject(f)
        tab:SetHighlightFontObject(f)
        tab:SetDisabledFontObject(f)
    else
        tab:SetNormalFontObject(font("label", "dim"))
        tab:SetHighlightFontObject(font("label", "text"))
        tab:SetDisabledFontObject(font("label", "dimmer"))
    end
end
function PS.TabState(tab) return tabs[tab] end  -- tests

function PS.Tabs(list, metrics, shape)
    if type(list) ~= "table" then return end
    for _, tab in ipairs(list) do PS.Tab(tab, metrics, shape) end
end

-- A square symbol button (repair, sell junk; reset and undo in the talent window): Blizzard's slot
-- art goes, its symbol stays on a dark box; the pointer shows as the button's own highlight.
function PS.IconButton(b)
    if not CS.Free(b) or not PS.Once(b) then return end
    local keep = {}
    if CS.IsTexture(b.Icon) then keep[b.Icon] = true end
    local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
    if CS.IsTexture(h) then keep[h] = true end
    CS.Strip(b, keep)
    local pushed = type(b.GetPushedTexture) == "function" and b:GetPushedTexture()
    if CS.IsTexture(pushed) then pushed:SetAlpha(0) end
    if CS.IsTexture(h) then Parts.Wash(h, 0) end
    Theme:Plate(b, { radius = R.control, fill = C.pitch, ring = C.hairStrong, inset = -1, keepRing = true })
end

-- The rows of a ScrollBox: `each(row)` for those that exist and for every row Blizzard fills later.
-- The guarded call per box is made once and kept (it was a new closure with a new label string
-- on every paint; performance review 03.12.2026).
local rowFns = setmetatable({}, { __mode = "k" })  -- ScrollBox -> { each, fn }
function PS.Rows(box, each, label)
    if not isWidget(box) then return end
    local e = rowFns[box]
    if not e or e.each ~= each then
        local name = "Skin:" .. label
        e = { each = each, fn = function(row) ns.Debug.Guard(name, each, row) end }
        rowFns[box] = e
    end
    local guarded = e.fn
    if type(box.GetView) == "function" and box:GetView() and type(box.ForEachFrame) == "function" then
        box:ForEachFrame(guarded)
    end
    if boxes[box] or not (ScrollUtil and ScrollUtil.AddInitializedFrameCallback) then return end
    boxes[box] = true
    -- Through the kept entry: a later call with another `each` for this box is followed.
    ScrollUtil.AddInitializedFrameCallback(box, function(_, row) rowFns[box].fn(row) end, PS, false)
end

-- Frame art around a money line or an inset: every texture of the frame and of its NineSlice.
function PS.Quiet(f)
    if not isWidget(f) or not PS.Once(f) then return end
    CS.Strip(f)
    Skin.Hide(f.NineSlice)
    Skin.Hide(f.Bg)
end

-- A head in ash with a hairline under it (DESIGN.md, Kopfzeile eines Bereichs).
function PS.Head(owner, fs)
    if not isWidget(fs) then return end
    Skin.Font(fs, "hint", C.dimmer)
    if isWidget(owner) and PS.Once(fs) then Theme:Hairline(owner, owner, "bottom", C.hairStrong) end
end

-- The amount of a money frame in gold (a number). Blizzard switches the font object of the three
-- coin buttons between white and red (SetMoneyFrameColor: red = more than the player has); only
-- the white one is replaced, by a copy with the same face and size, so widths stay.
local COINS = { "GoldButton", "SilverButton", "CopperButton" }
function PS.GoldNumber(frame)
    if not isWidget(frame) or (type(frame.IsForbidden) == "function" and frame:IsForbidden()) then return end
    for _, key in ipairs(COINS) do
        local b = frame[key]
        local font = isWidget(b) and type(b.GetNormalFontObject) == "function" and b:GetNormalFontObject()
        local name = isWidget(font) and type(font.GetName) == "function" and font:GetName()
        if type(name) == "string" and not name:find("^BoroUIFontCopy_") and type(font.GetTextColor) == "function" then
            local r, g, bl = font:GetTextColor()
            if r and not (issecretvalue and issecretvalue(r)) and r > 0.95 and g > 0.95 and bl > 0.95 then
                b:SetNormalFontObject(fontCopy(name, "gold"))
            end
        end
    end
end
