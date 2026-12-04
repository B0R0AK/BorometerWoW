local _, ns = ...

-- The spellbook tab of PlayerSpellsFrame on BoroUI's surface; Blizzard's states stay.
-- Entries cast from Blizzard's click handler: no hook, callback, script or field, no method called.
-- Page frames and an entry's text holder are layout frames: no child, no region.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin
local AP = ns.AuctionParts
local usable = AP.Usable

local SB = {}
ns.SpellBookSkin = SB
local LABEL = "SpellBook"
local LIFT = { C.text[1], C.text[2], C.text[3], 0.035 }
SB.LIFT = LIFT

local entries = setmetatable({}, { __mode = "k" })  -- entry -> { box = plate, placed = bool } | "head"
local books = setmetatable({}, { __mode = "k" })    -- book -> plate
local BOOK_ART = { "TopBar", "BookBGHalved", "BookBGLeft", "BookBGRight", "BookCornerFlipbook", "Bookmark" }

-- One spell: Blizzard's alphas stay its own, the backplate becomes a light lift; styled once.
local function spell(f)
    local e = entries[f]
    if not e then
        e = {}
        entries[f] = e
        -- A faint light lift, no gold: Blizzard shows it at a quarter at rest and fully under the mouse.
        AP.Glow(f.Backplate, LIFT, true)
        local text = f.TextContainer
        Skin.Font(text.Name, "body", C.text)
        Skin.Font(text.SubName, "hint", C.dim)
        Skin.Font(text.RequiredLevel, "hint", C.inkSoft)
        local b = f.Button
        Skin.Hide(b.BorderShadow)
        Skin.Hide(b.Border)  -- Blizzard sets its atlas again on every update; alpha stays
        if CS.IsTexture(b.Icon) then
            e.box = Theme:Plate(b, { anchor = b.Icon, fill = C.pitch, ring = C.hairStrong, inset = -2, keepRing = true })
        end
    end
    -- The shimmer spans the entry. Nothing is anchored in combat; the next paint does it.
    if not e.placed and CS.IsTexture(f.Backplate) and not InCombatLockdown() then
        e.placed = true
        f.Backplate:ClearAllPoints()
        f.Backplate:SetPoint("TOPLEFT", f, "TOPLEFT", -6, 0)
        f.Backplate:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    end
end

-- A section head (SpellBookHeaderTemplate).
local function head(f)
    if entries[f] then return end
    entries[f] = "head"
    Skin.Hide(f.Border)
    Skin.Hide(f.Backplate)
    Skin.Font(f.Text, "section", C.dim)
    Theme:Hairline(f, f.Text, "bottom", C.hairStrong)
end

local function entry(f)
    if not usable(f) then return end
    if usable(f.TextContainer) and usable(f.Button) then
        spell(f)
    elseif isWidget(f.Text) and f.Backplate ~= nil then
        head(f)
    end
end
function SB.EntryOf(f) return entries[f] end  -- tests

local function views(book)
    local paged = book.PagedSpellsFrame
    return usable(paged) and type(paged.ViewFrames) == "table" and paged.ViewFrames or {}
end

-- How many entry frames the pages hold (no table: this runs five times a second).
local function count(book)
    local n = 0
    for _, view in ipairs(views(book)) do
        if usable(view) and type(view.GetNumChildren) == "function" then n = n + (view:GetNumChildren() or 0) end
    end
    return n
end

local function book()
    local win = rawget(_G, "PlayerSpellsFrame")
    local b = usable(win) and win.SpellBookFrame
    return usable(b) and b or nil
end

function SB.Paint()
    local b = book()
    if not b then return end
    if not books[b] then
        for _, key in ipairs(BOOK_ART) do Skin.Hide(b[key]) end
        books[b] = Theme:Plate(b, { fill = C.pitch, alpha = 0.6, ring = C.hair })
        local help = b.HelpPlateButton
        if usable(help) then
            Skin.Tint(help.I, C.inkSoft, true)
            Skin.Tint(help.Ring, C.dim, true)
        end
    end
    if usable(b.CategoryTabSystem) then PS.Tabs(b.CategoryTabSystem.tabs) end
    if usable(b.SearchBox) then Parts.EditBox(b.SearchBox) end
    Skin.SignDropdown(b.SettingsDropdown, 22)
    for _, view in ipairs(views(b)) do
        for _, f in ipairs(Parts.Children(view)) do entry(f) end
    end
    local paging = usable(b.PagedSpellsFrame) and b.PagedSpellsFrame.PagingControls
    if usable(paging) then
        Skin.Font(paging.PageText, "label", C.inkSoft)
        Skin.SignButton(paging.PrevPageButton, "left", 24)
        Skin.SignButton(paging.NextPageButton, "right", 24)
    end
    SB.seen = count(b)
    Parts.PaintInks()
end
function SB.BookOf(b) return books[b] end  -- tests

local EVENTS = { "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_SPECIALIZATION_CHANGED", "USE_GLYPH",
    "ACTIVATE_GLYPH", "CANCEL_GLYPH_CAST" }
SB.watch = PS.Watcher(LABEL, function() SB.Paint() end, EVENTS)
function SB.IsOn() return SB.on == true end

-- Pages turned with the mouse wheel bring frames no click and no event announces.
local owner = ns.Perf.Tag({}, "Skins")
local function look()
    local b = book()
    if b and count(b) ~= SB.seen then SB.watch.Refresh() end
end
local function open()
    SB.watch.Open()
    if not SB.task then SB.task = ns.Scheduler:Every(0.2, look, owner) end
end
local function close()
    SB.watch.Close()
    if SB.task then ns.Scheduler:Cancel(SB.task) end
    SB.task = nil
end
SB.Look = look  -- tests

Skin:Register(LABEL, "Blizzard_PlayerSpells", function()
    local b = book()
    if not b or SB.on then return end
    SB.on = true
    CS.Probe(b, open, close)
    if type(b.IsVisible) == "function" and b:IsVisible() then open() else SB.Paint() end
end)
