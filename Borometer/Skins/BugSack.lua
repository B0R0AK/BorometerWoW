local _, ns = ...

-- BugSack (wish 01.12.2026). Read from BugSack's public source (github.com/funkydude/BugSack,
-- sack.lua): on Retail and Forever ("isModern") the window BugSackFrame is a PortraitFrameTemplate
-- with the HeldBagLayout border and a bag portrait, buttons BugSackNext/Prev/Send/WipeButton
-- (SharedButtonTemplate, red three-slice), tabs BugSackTabAll/Session/Last/Options
-- (PanelTabButtonTemplate), the error text in BugSackScrollText inside a ScrollFrameTemplate,
-- and the options page (check buttons, dropdowns) in a frame over the text. The window is built on
-- the first open (a local show() in OpenSack and OpenConfig), so the skin follows those two.
-- Skin.Window covers frame, border, close button, tabs, buttons, scroll bar and the options; this
-- adds the well behind the text and the session label in Borometer type.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local function sessionLabel(window)
    local title = window.TitleContainer
    if not isWidget(title) then return end
    for i = 1, title:GetNumChildren() do
        local child = select(i, title:GetChildren())
        if isWidget(child) and child:IsObjectType("Button") then
            Skin.ButtonFonts(child, "labelBold", C.text, C.inkHi, C.dim)
        end
    end
end

local done = false
local function skin()
    local window = BugSackFrame
    if not isWidget(window) then return false end
    if done then return true end
    done = true
    Skin.Window(window, {})
    local text = BugSackScrollText
    local scroll = isWidget(text) and text:GetParent()
    if isWidget(scroll) then
        Theme:Plate(window, { anchor = scroll, inset = -4, fill = C.well, ring = C.hair, base = 3 })
    end
    sessionLabel(window)
    return true
end

Skin:Register("BugSack", "BugSack", function()
    if skin() then return end
    local addon = BugSack
    if type(addon) ~= "table" then return end
    for _, method in ipairs({ "OpenSack", "OpenConfig" }) do
        if type(addon[method]) == "function" then
            hooksecurefunc(addon, method, function() ns.Debug.Guard("Skin:BugSack", skin) end)
        end
    end
end)
