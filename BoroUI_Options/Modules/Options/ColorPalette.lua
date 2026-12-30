local ns = BoroUI_NS
local L = ns.L
local UI, Theme, U = ns.UI, ns.Theme, ns.MenuUndo
local C = Theme.color

-- Ready colours under Blizzard's colour picker. The mouse over one shows it in the game, a click takes it.

-- Trying a colour -------------------------------------------------------------------------
-- The parts of BoroUI read their colours from the settings, so the tried colour stands there for as long
-- as the mouse is on it. The old values are kept and put back into the same tables.
-- "Vorher zeigen" (HeadPreview.lua) shows older settings the same way.
local tried  -- { values = { { table, key, stored value } }, changes, before = copy of the settings, redraw }

-- The table a changed value stands in, and its key there.
local function placeOf(path)
    local t = ns.Config:Get(path[1])
    for i = 2, #path - 1 do t = t[path[i]] end
    return t, path[#path]
end

-- change(): what a click would do. redraw(): brings the control up to date.
local function try(change, redraw)
    UI.EndPreview()
    -- In combat the game locks protected frames (combat lockdown): nothing is tried then.
    if InCombatLockdown() then return end
    local before = U.Snapshot()
    UI.previewing = true  -- the designers keep no undo step (DesignKit.lua)
    tried = { values = {}, before = before, redraw = redraw }
    ns.Debug.Guard("ColorPreview", change)
    tried.changes = U.ChangesSince(before)
    for _, c in ipairs(tried.changes) do
        local t, key = placeOf(c.path)
        table.insert(tried.values, { t, key, c.old })
    end
end

-- What differs from the copy `old`. The modules' switches stay as they are now: many start or stop
-- only with a /reload, so a short look must not touch them.
function UI.OldChanges(old)
    old.modules = ns.Copy(ns.Config:Get("modules"))
    return U.ChangesSince(old)
end

-- Shows the settings of the copy `old` in the game until UI.EndPreview. redraw(): the caller's follow-up.
function UI.ShowOld(old, redraw)
    UI.EndPreview()
    if InCombatLockdown() then return end
    local changes = UI.OldChanges(old)
    UI.previewing = true
    tried = { values = {}, changes = changes, before = U.Snapshot(), redraw = redraw }
    for _, c in ipairs(changes) do
        local t, key = placeOf(c.path)
        table.insert(tried.values, { t, key, t[key] })  -- a table itself, no copy: parts of BoroUI may hold it
        t[key] = c.old
    end
    U.Settle(changes, old)
    ns.Debug.Guard("ColorPreview", redraw)
end

function UI.EndPreview()
    local was = tried
    if not was then return end
    tried, UI.previewing = nil, nil
    for _, v in ipairs(was.values) do v[1][v[2]] = v[3] end
    -- Redrawn only after combat: what changed until then stays.
    local want = not InCombatLockdown() and was.before or nil
    ns.Combat:Defer(function()
        UI.previewing = true
        U.Settle(was.changes, want)
        ns.Debug.Guard("ColorPreview", was.redraw)
        UI.previewing = nil
    end)
end
ns.Events:Register("PLAYER_REGEN_DISABLED", UI, UI.EndPreview)  -- still before the lockdown
ns.Events:Register("PLAYER_LOGOUT", UI, UI.EndPreview)          -- before the game saves the settings

-- The palette -------------------------------------------------------------------------------
local INKS = { "text", "inkSoft", "dim", "lite", "gold", "amber", "deep", "pos", "info", "power", "overshield", "neg", "danger" }
local SIZE, GAP, COLS = 20, 4, 13
local box

local function colors()
    local out, classes = {}, {}
    for i, key in ipairs(INKS) do out[i] = { C[key][1], C[key][2], C[key][3] } end
    for class in pairs(RAID_CLASS_COLORS or {}) do classes[#classes + 1] = class end
    table.sort(classes)
    for _, class in ipairs(classes) do
        local c = RAID_CLASS_COLORS[class]
        out[#out + 1] = { c.r, c.g, c.b, name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class }
    end
    return out
end

local function build()
    box = CreateFrame("Frame", nil, UIParent)
    box:EnableMouse(true)
    box:SetClampedToScreen(true)
    Theme:Plate(box, { radius = Theme.radius.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, window = true })
    local hint = Theme:Text(box, nil, C.dim, "hint")
    hint:SetPoint("TOPLEFT", 11, -9)
    hint:SetText(L("Maus darüber: Vorschau im Spiel. Klick: übernehmen."))
    box.tiles = {}
    local list = colors()
    for i, c in ipairs(list) do
        local b = CreateFrame("Button", nil, box)
        b:SetSize(SIZE, SIZE)
        -- The class colours start a line of their own.
        b:SetPoint("TOPLEFT", 11 + (i - 1) % COLS * (SIZE + GAP), -30 - math.floor((i - 1) / COLS) * (SIZE + GAP))
        local plate = Theme:Plate(b, { radius = Theme.radius.control, fill = c, ring = C.ctlEdge, keepRing = true })
        b.color = c
        b:SetScript("OnEnter", function()
            plate:SetRing(C.inkHi)
            if c.name then
                GameTooltip:SetOwner(b, "ANCHOR_TOP")
                GameTooltip:SetText(c.name)
                GameTooltip:Show()
            end
            try(function() box.show({ c[1], c[2], c[3] }) end, box.redraw)
        end)
        b:SetScript("OnLeave", function()
            plate:SetRing(C.ctlEdge)
            GameTooltip:Hide()
            UI.EndPreview()
        end)
        b:SetScript("OnClick", function()
            box.take(c[1], c[2], c[3])
            -- The picker follows, else its button "Okay" would bring its own colour back.
            local wheel = box.picker.Content and box.picker.Content.ColorPicker
            if wheel then wheel:SetColorRGB(c[1], c[2], c[3]) end
        end)
        box.tiles[i] = b
    end
    box:SetSize(COLS * (SIZE + GAP) - GAP + 22, 30 + math.ceil(#list / COLS) * (SIZE + GAP) + 7)
    box:SetScript("OnHide", function(self)
        UI.EndPreview()
        self:Hide()  -- the picker may open next for another addon
    end)
    UI.paletteBox = box  -- tests
end

-- picker: Blizzard's, already open. show(rgb): what a click changes; redraw(): the control's follow-up;
-- take(r, g, b): stores it. As a child of the picker a click on it does not close the picker.
function UI.OpenPalette(picker, show, redraw, take)
    if not box then build() end
    box.picker, box.show, box.redraw, box.take = picker, show, redraw, take
    box:SetParent(picker)
    box:ClearAllPoints()
    box:SetPoint("TOP", picker, "BOTTOM", 0, -4)
    box:Show()
end
