local _, ns = ...
local L = ns.L

-- The small menu and the name field of a map note (Modules/WorldMap/Notes.lua). Both are frames of
-- BoroUI on UIParent, placed at the note's symbol; nothing of Blizzard's menus is used.
--   menu:   "Wegpunkt hierher" (Blizzard's map pin through Waypoint.lua), "Umbenennen", "Löschen"
--           (asks back: the first click turns the button into "Wirklich löschen?", the second
--           deletes). A click anywhere else, Escape or closing the map closes it.
--   prompt: one input line; Enter keeps the text, Escape leaves the note as it is.
local Theme = ns.Theme
local C = Theme.color

local U = {}
ns.MapNotesUI = U

local W, ROW = 170, 26
local menu, prompt

local function special(name)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, name) end
end

local function place(f, at)
    f:ClearAllPoints()
    if at then
        f:SetPoint("TOP", at, "BOTTOM", 0, -4)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function buildMenu()
    local f = CreateFrame("Frame", "BorometerNoteMenu", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetSize(W, ROW * 3 + 12)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:Hide()
    Theme:Plate(f, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local UI = ns.UI
    f.way = UI.Button(f, "Wegpunkt hierher", W - 12, function()
        local mapID, note = f.mapID, f.note
        f:Hide()
        if note and ns.Waypoint then ns.Waypoint.Go(mapID, note.x, note.y) end
    end)
    f.rename = UI.Button(f, "Umbenennen", W - 12, function()
        local at, note = f.at, f.note
        f:Hide()
        U.Prompt(at, note)
    end)
    f.delete = UI.Button(f, "Löschen", W - 12, function()
        if not f.sure then
            f.sure = true
            f.delete.label:SetText(L("Wirklich löschen?"))
            return
        end
        local mapID, note = f.mapID, f.note
        f:Hide()
        ns.MapNotes.Remove(mapID, note)
    end)
    for i, b in ipairs({ f.way, f.rename, f.delete }) do
        b:SetPoint("TOP", f, "TOP", 0, -6 - (i - 1) * ROW)
    end
    f:SetScript("OnHide", function(self) self.note, self.at, self.sure = nil, nil, nil end)
    special("BorometerNoteMenu")
    return f
end

-- The menu of a note at its symbol `at`. A second click on the same symbol closes it.
function U.Menu(at, mapID, note)
    menu = menu or buildMenu()
    if menu:IsShown() and menu.note == note then menu:Hide() return end
    if prompt then prompt:Hide() end
    menu:Hide()
    menu.at, menu.mapID, menu.note, menu.sure = at, mapID, note, nil
    menu.delete.label:SetText(L("Löschen"))
    place(menu, at)
    menu:Show()
    return menu
end

local function buildPrompt()
    local f = CreateFrame("Frame", "BorometerNotePrompt", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetSize(260, 58)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:Hide()
    Theme:Plate(f, { radius = Theme.radius.popover, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local hint = Theme:Text(f, nil, C.dim, "hint")
    hint:SetPoint("TOPLEFT", 10, -8)
    hint:SetText(L("Text der Notiz; Enter übernimmt, Esc lässt ihn"))
    local box = ns.UI.Input(f, 240, "Notiz")
    box:SetMaxLetters(ns.MapNotes.MAX_TEXT)
    box:SetPoint("BOTTOM", f, "BOTTOM", 0, 8)
    box:SetScript("OnEnterPressed", function(self)
        local note = f.note
        local text = self:GetText()
        f:Hide()
        if note then ns.MapNotes.Rename(note, text) end
    end)
    box:SetScript("OnEscapePressed", function() f:Hide() end)
    f.box = box
    f:SetScript("OnHide", function(self) self.note = nil end)
    special("BorometerNotePrompt")
    return f
end

-- The name field of a note, at its symbol (or mid screen).
function U.Prompt(at, note)
    if not note then return end
    prompt = prompt or buildPrompt()
    if menu then menu:Hide() end
    prompt:Hide()
    prompt.note = note
    prompt.box:SetText(note.text or "")
    place(prompt, at)
    prompt:Show()
    prompt.box:SetFocus()
    prompt.box:HighlightText()
    return prompt
end

function U.Close()
    if menu then menu:Hide() end
    if prompt then prompt:Hide() end
end

-- A mouse click somewhere (GLOBAL_MOUSE_DOWN while the map is open): the menu goes unless the
-- click was on it or on the symbol that opened it (its own click toggles the menu).
function U.ClickedElsewhere()
    if menu and menu:IsShown() and not menu:IsMouseOver() and not (menu.at and menu.at:IsMouseOver()) then
        menu:Hide()
    end
    if prompt and prompt:IsShown() and not prompt:IsMouseOver() then prompt:Hide() end
end

U.Frames = function() return menu, prompt end   -- tests
