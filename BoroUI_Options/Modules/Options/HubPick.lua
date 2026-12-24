local ns = BoroUI_NS
local L = ns.L

-- Hub, second part: the switch "places per layout" and choosing an element in the game.
local Hub = ns.Hub
local Theme = ns.Theme
local C = Theme.color

-- Switch "places per Edit Mode layout".
local layoutChecks = {}
local function layoutCheck(parent)
    local c
    c = ns.UI.Check(parent, 150, "Plätze je Layout",
        function() return ns.MoverLayouts.Mode() == "layout" end,
        function(v) ns.MoverLayouts:SetMode(v and "layout" or "profile") end,
        function() for _, other in ipairs(layoutChecks) do other:Refresh() end end)
    c:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L("Plätze je Layout"))
        Theme:TipLine(GameTooltip, L("BoroUI merkt die Plätze für jedes Layout von Blizzards Edit Mode einzeln und wechselt sie mit dem Layout."), true)
        Theme:TipLine(GameTooltip, L("Beim Umschalten geht nichts verloren."), true)
        GameTooltip:Show()
    end)
    c:HookScript("OnLeave", function() GameTooltip:Hide() end)
    layoutChecks[#layoutChecks + 1] = c
    c:Refresh()
    return c
end
Hub.LayoutCheck = layoutCheck

-- "Im Spiel anklicken …": the handles show, a click on one opens the element's settings.
local pickBar
local reopen  -- the settings window was open before
local function buildPickBar()
    pickBar = CreateFrame("Frame", "BorometerPickBar", UIParent)
    pickBar:SetFrameStrata("FULLSCREEN")  -- above the handles
    pickBar:SetPoint("TOP", 0, -12)
    pickBar:EnableMouse(true)
    Theme:Plate(pickBar, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    local text = Theme:Text(pickBar, nil, C.text, "label")
    text:SetPoint("LEFT", 14, 0)
    text:SetText(L("Klick auf ein Element öffnet seine Einstellungen · Esc bricht ab"))
    pickBar.cancel = ns.UI.Button(pickBar, "Abbrechen", 90, function() Hub:EndPick() end)
    pickBar.cancel:SetPoint("RIGHT", -10, 0)
    pickBar:SetSize(14 + (text:GetStringWidth() or 400) + 16 + 90 + 10, 40)
end

function Hub:Pick()
    if InCombatLockdown() then
        ns.Debug.Print("Im Kampf nicht möglich.")
        return
    end
    reopen = ns.Settings:IsShown()
    if reopen then BorometerSettings:Hide() end
    if ns.Mover:IsUnlocked() then ns.Mover:SetUnlocked(false) end
    ns.Mover.picking = true
    ns.Mover:SetUnlocked(true)
end

-- id: the element clicked; nil: cancelled, the settings come back as they were.
function Hub:EndPick(id)
    ns.Mover:SetUnlocked(false)
    if id then
        local key = ns.QuickSettings.PageOf(id)
        ns.Settings:Open(key or "move", key and ns.Settings.AreaOf(key, id))
    elseif reopen then
        ns.Settings:Open()
    end
end

-- Tooltip of a handle: "Einheitenfenster › Ziel".
function Hub.PickTitle(entry)
    local p = ns.Settings.PageEntry(ns.QuickSettings.PageOf(entry.id) or "move")
    return L(p[2]) .. " › " .. L(entry.label)
end

hooksecurefunc(ns.Mover, "SetUnlocked", function()
    local picking = ns.Mover.picking
    if picking and not pickBar then buildPickBar() end
    if pickBar then pickBar:SetShown(picking and true or false) end
end)
