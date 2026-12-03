local _, ns = ...

-- The profession window of WoW Forever: card, side tabs and the overview page.
-- No hook, no script and no field on Blizzard's frames; spell buttons are protected.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local PP = ns.ProfessionParts
local usable = ns.AuctionParts.Usable

local PF = {}
ns.ProfessionsSkin = PF
local LABEL = "ProfessionsFrame"

local panels = setmetatable({}, { __mode = "k" })  -- profession panel -> plate
local PANELS = { "PrimaryProfession1", "PrimaryProfession2", "SecondaryProfession1", "SecondaryProfession2",
    "SecondaryProfession3" }
local HEAD = 42  -- the rule under a panel's head: the name ends at 37, the bars and buttons start at 42 and 47

-- One profession of the overview: card art goes, a quiet well and a head in ash.
local function panel(f)
    if not usable(f) then return end
    if not panels[f] then
        Skin.Hide(f.Background)  -- Blizzard sets its atlas again on every update; alpha stays
        panels[f] = Theme:Plate(f, { radius = R.nest, fill = C.well, ring = C.hair, inset = 4, keepRing = true })
        PP.Rule(f, HEAD)
    end
    Parts.Ink(f.ProfessionName, "hint", C.dimmer)
    Parts.Ink(f.missingHeader, "hint", C.dimmer)
    Parts.Ink(f.missingText, "label", C.inkSoft)
    Parts.Ink(f.specialization, "hint", C.dim)
    Parts.Ink(f.Rank, "hint", C.dim)
    PP.RankBar(f.StatusBar)
    PP.Unlearn(f.UnlearnButton)
    for _, b in ipairs(type(f.spellButtons) == "table" and f.spellButtons or {}) do PP.SpellButton(b) end
end
function PF.PanelOf(f) return panels[f] end  -- tests

local function book(page)
    if not usable(page) then return end
    local content = page.ProfessionsContentFrame
    if not usable(content) then return end
    for _, key in ipairs(PANELS) do panel(content[key]) end
end

-- The symbol tabs on the right edge as a rail; the choice is read from Blizzard's own art.
local function sideTabs(win)
    CS.SideTab(win.ProfessionsOverviewTab)
    for _, tab in ipairs(type(win.rightProfessionTabs) == "table" and win.rightProfessionTabs or {}) do
        CS.SideTab(tab)
    end
end

function PF.Paint()
    local win = rawget(_G, LABEL)
    if not usable(win) then return end
    local o = CS.Window(win, LABEL)
    sideTabs(win)
    book(win.BookPage)
    for _, paint in ipairs(PF.painters) do paint(win, o) end
    Parts.PaintInks()
end
PF.painters = {}  -- further parts in the window (the crafting page)

-- Blizzard fills the pages on these; a trade skill opens some time after the click on its tab.
local EVENTS = { "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_NAME_UPDATE", "TRADE_SKILL_CLOSE",
    "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "BAG_UPDATE_DELAYED" }
PF.watch = PS.Watcher(LABEL, function() PF.Paint() end, EVENTS)
function PF.IsOn() return PF.on == true end

Skin:Register(LABEL, "Blizzard_Professions", function()
    local win = rawget(_G, LABEL)
    if not usable(win) then return end
    if not usable(win.BookPage) then
        Skin.Window(win)  -- Retail's window
        return
    end
    PF.on = true
    PF.Paint()
    PF.watch.Attach(win)
    -- The two pages change without a click too (a trade skill opened from the action bar).
    CS.Probe(win.BookPage, PF.watch.Later)
    CS.Probe(win.CraftingPage, PF.watch.Later)
end)
