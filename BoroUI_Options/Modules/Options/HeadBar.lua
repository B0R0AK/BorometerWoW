local ns = BoroUI_NS
local L = ns.L

-- The settings window's top bar (search, "Einfach / Alles / Geändert", undo, picking in the game, edit mode,
-- the narrow strip) and its foot.
local Settings, UI, Theme = ns.Settings, ns.UI, ns.Theme
local C = Theme.color
local wide = {}          -- parts the small window leaves out
local level, small       -- the switch "Einfach / Alles / Geändert", the button for the strip

local function tooltip(b, title, text)
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L(title))
        Theme:TipLine(GameTooltip, L(type(text) == "function" and text() or text), true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Turns a UI.Button into a small one with a sign in place of its word.
local function signOn(b, key)
    b:SetWidth(28)
    b.label:SetText("")
    local sign = ns.Signs.New(b.face, key)
    sign:SetPoint("CENTER", 0, 0)
    local function paint() sign:SetInk(b.hover and not b.disabled and C.inkHi or C.text) end
    b:HookScript("OnEnter", paint)
    b:HookScript("OnLeave", paint)
    paint()
    return sign
end

-- Returns the button "Neu laden", which Settings.lua lights up while a change waits for it.
function Settings.BuildBar(frame, over, buildSearch, footH, barH)
    local Win = ns.SettingsWindow
    local side = CreateFrame("Frame", nil, frame)
    side:SetAllPoints(frame)
    side:SetFrameLevel(frame:GetFrameLevel() + 3)
    local top = -(barH - 24) / 2
    local word = Theme:Display(side, "wordmark", C.dim)
    word:SetPoint("LEFT", frame, "TOPLEFT", 16, -barH / 2)
    word:SetText("BoroUI")

    -- From the right.
    local close = UI.Glyph(over, "×", function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, top)
    small = UI.Button(over, "", 28, function() Win.SetSmall(not Win.IsSmall()) end)
    small:SetPoint("RIGHT", close, "LEFT", -4, 0)
    tooltip(small, "Größe des Fensters", function()
        return Win.IsSmall() and "Wieder das ganze Fenster zeigen" or "Als schmalen Streifen an den Rand legen: ein Abschnitt, daneben siehst du das Spiel"
    end)
    small.strip, small.whole = signOn(small, "strip"), signOn(small, "whole")
    -- BoroUI's own edit mode; Blizzard's is reached from its bar ("…").
    local edit = UI.Button(over, "Bearbeiten", 84, function() if ns.Hub then ns.Hub:ToggleMovers() end end)
    edit:SetPoint("RIGHT", small, "LEFT", -6, 0)
    local pick = UI.Button(over, "Im Spiel anklicken …", 28, function() ns.Hub:Pick() end)
    pick:SetPoint("RIGHT", edit, "LEFT", -6, 0)
    signOn(pick, "pick")
    tooltip(pick, "Im Spiel anklicken …", "Menü schließen und ein Fenster, eine Leiste oder die Karte anklicken; die Einstellungen öffnen sich an der passenden Stelle")
    local undo, redo = ns.MenuUndo.Build(frame, over)
    signOn(undo, "undo")
    signOn(redo, "redo")
    redo:SetPoint("RIGHT", pick, "LEFT", -6, 0)

    -- "Einfach" shows the everyday settings of a page, "Alles" every one, "Geändert" those that differ.
    level = UI.Choice(over, { { false, "Einfach" }, { true, "Alles" }, { "changed", "Geändert" } }, Win.View, Win.SetView)
    level:SetPoint("RIGHT", undo, "LEFT", -10, 0)
    level:EnableMouse(true)
    tooltip(level, "Einfach oder alles", function()
        return level.disabled and "Diese Seite zeigt immer alles." or "Einfach: was man im Alltag braucht. Alles: jede Einstellung. Die Suche findet immer alles."
    end)
    for _, b in ipairs(level.items) do
        if b.value == "changed" then tooltip(b, "Nur Geändertes", "Zeigt auf jeder Seite nur, was du gegenüber der Vorgabe geändert hast.")
        else tooltip(b, "Einfach oder alles", "Einfach: was man im Alltag braucht. Alles: jede Einstellung. Die Suche findet immer alles.") end
    end
    -- The search takes the room that is left.
    local search = buildSearch(side)
    search:SetPoint("TOPLEFT", frame, "TOPLEFT", 84, top)
    search:SetPoint("RIGHT", level, "LEFT", -10, 0)

    local help = Theme:Text(side, nil, C.dimmer, "hint")
    help:SetPoint("LEFT", frame, "BOTTOMLEFT", 16, footH / 2 + 1)
    help:SetText(L("/boro help · /rl"))
    local build = Theme:Text(side, nil, C.dimmer, "hint")
    build:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -30, footH / 2 + 1)
    build:SetText(L("Build %s"):format(ns.build or "?"))
    local reload = UI.Button(over, "Neu laden", 88, ReloadUI)
    reload:SetHeight(20)
    reload:SetPoint("RIGHT", build, "LEFT", -12, 0)

    wide = { edit, pick, redo, level, search, help, build }
    Settings.undo = undo
    Settings.pick, Settings.edit, Settings.reload, Settings.level, Settings.small = pick, edit, reload, level, small  -- tests
    return reload
end

-- gated: a card stands in for the page (its module is off); there is nothing to choose then.
function Settings.PaintBar(isSmall, gated)
    for _, part in ipairs(wide) do part:SetShown(not isSmall) end
    Settings.bar:SetShown(not isSmall)
    small.strip:SetShown(not isSmall)
    small.whole:SetShown(isSmall)
    -- In the strip the undo stands beside the button.
    Settings.undo:ClearAllPoints()
    if isSmall then Settings.undo:SetPoint("RIGHT", small, "LEFT", -6, 0)
    else Settings.undo:SetPoint("RIGHT", ns.MenuUndo.buttons[2], "LEFT", -4, 0) end
    level:SetEnabled(not gated)
    level:Refresh()
end

-- Ctrl+F (Undo.lua listens to the keys of the open window): the search.
function Settings.FocusSearch()
    if ns.SettingsWindow.IsSmall() then ns.SettingsWindow.SetSmall(false) end
    Settings.searchBox:SetFocus()
    Settings.searchBox:HighlightText()
    return true
end
