local _, ns = ...

-- The spellbook: the tab SpellBookFrame of PlayerSpellsFrame (Blizzard_PlayerSpells/SpellBook,
-- for WoW Forever with Camelot/SpellBook: icon tabs per skill line, two pages of entries from a
-- pool). The parchment goes, the pages lie on BoroUI's surface: category tabs as quiet tabs (gold
-- only on the chosen one), section heads in Anton over a hairline, every spell in a dark box with
-- its name in light ink and the rank in smoke, search, settings arrow and page arrows quiet.
-- Blizzard's states stay Blizzard's: a spell not learned yet (grey symbol, faded text, "available
-- at level"), trainable, level lock, glyph, auto cast, the action bar glow, flyout arrow, the
-- round symbol of a passive.
-- The entries cast with C_SpellBook.CastSpellBookItem from Blizzard's own click handler, so the
-- path of a click must stay clean: no hook, no callback registered in Blizzard's registry, no
-- script and no field on Blizzard's frames, none of their Lua methods called (see
-- Skins/Panels.lua; before 02.12.2026 this skin hooked SetAtlas on every entry, registered a
-- callback on the paged view and ran the generic walk over the book). Entries are found as the
-- children of the two page frames. They are repainted on the book's show, a frame after clicks
-- and spell events, and - turning pages with the mouse wheel has neither - when the number of
-- entry frames changes (a look every 0.2 s while the book is open; frames seen once keep their
-- look, Blizzard reuses them).
-- The page frames and the text holder of an entry are layout frames: they get no child and no
-- region. Left as they are: the search preview list, the rotation helper box, the help button's
-- place.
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

local entries = setmetatable({}, { __mode = "k" })  -- entry -> { box = plate, placed = bool } | "head"
local books = setmetatable({}, { __mode = "k" })    -- book -> plate
local BOOK_ART = { "TopBar", "BookBGHalved", "BookBGLeft", "BookBGRight", "BookCornerFlipbook", "Bookmark" }

-- One spell (SpellBookItemTemplate). Blizzard sets the alpha of the backplate (0.25 at rest, 1
-- under the pointer) and of the texts (faded while not learned) on every update: those stay its
-- own, the backplate becomes the shimmer they drive. Colours and fonts are never set by Blizzard
-- after the frame is built, so once is enough.
local function spell(f)
    local e = entries[f]
    if not e then
        e = {}
        entries[f] = e
        AP.Glow(f.Backplate, C.pickWash, true)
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
    CS.Glyph(b.SettingsDropdown)
    for _, view in ipairs(views(b)) do
        for _, f in ipairs(Parts.Children(view)) do entry(f) end
    end
    local paging = usable(b.PagedSpellsFrame) and b.PagedSpellsFrame.PagingControls
    if usable(paging) then
        Skin.Font(paging.PageText, "label", C.inkSoft)
        CS.Glyph(paging.PrevPageButton)
        CS.Glyph(paging.NextPageButton)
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
