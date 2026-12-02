local _, ns = ...

-- Talent window of WoW Forever: the PlayerSpellsFrame shell (also hosts specialization and
-- spellbook) and the talent tab in its Camelot form (Blizzard_PlayerSpells/Camelot/ClassTalents:
-- several trees with a head each, points from one pool, the dual spec switch as a TabSystem).
-- Restyled: the window (card, title band, close), the head and foot of the talent tab (search,
-- loadout dropdown, Reset, Undo, Apply as the one hot button), the heads of the trees, the bottom
-- tabs and the dual spec switch. Not restyled: talent nodes, arrows, gates and the points display
-- (they carry state: spent, locked, glow; the points display is a layout frame).
-- Applying talents and switching the spec run through Blizzard's own buttons; the talent tab
-- gets, like the character window, no hook, no script and no field (see Skins/Panels.lua), and
-- no anchor of it is changed: its layout hangs on Background, BackgroundBorder and
-- ClassBackground, which only turn invisible or quiet.
--   * Blizzard sets the spec art again on every spec change (UpdateSpecBackground: SetAtlas);
--     alpha survives that, so ClassBackground is dimmed once. The two overlay copies of it are
--     animation layers (additive, alpha 0 at rest) and stay Blizzard's (before 02.12.2026 they
--     were lit to 0.3 too).
--   * The dual spec tabs carry inline art at the end of their text (a check mark on the active
--     spec, a lock on a locked one; ClassTalentsFrameTabMixin:GetTabText) and are sized for
--     Blizzard's font. They keep its face and size, only the ink is BoroUI's (before 02.12.2026
--     they were treated like ordinary tabs: another face, the text grown or cut).
-- Kept with their hooks, unchanged: the specialization tab's pool of Activate buttons and the
-- spellbook (paged view, entry backplates Blizzard re-sets on every update); see below.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local TL = {}
ns.TalentsSkin = TL
TL.DUAL_SPEC_FONT = "GameFontNormal"
-- Blizzard sets the text of these tabs 4 px under the middle (ClassTalentsFrameTabMixin:
-- GetTextYOffset): the plate goes down with it, and the spec that is not chosen gets a quiet box.
TL.DUAL_SPEC_SHAPE = { top = 8, bottom = 0, side = 1, rest = true }

local done = setmetatable({}, { __mode = "k" })
local TALENT_ART = { "Background", "BackgroundBorder", "DividerHorizontalLeft",
    "DividerHorizontalRight", "DividerVerticalLeft", "DividerVerticalRight" }

-- The head of one tree (ClassTalentTreeHeaderTemplate, from a pool): name in Anton, the points
-- spent in gold (a number), ring, box and divider in smoke.
local function treeHead(h)
    if not isWidget(h) or done[h] then return end
    done[h] = true
    Skin.Font(h.Name, "section", C.text)
    Skin.Font(h.Text, "labelBold", C.gold)
    Skin.Tint(h.MainRing, C.dim, true)
    Skin.Tint(h.TextBackground, C.dim, true)
    if CS.IsTexture(h.Divider) then
        Skin.Tint(h.Divider, C.dim, true)
        h.Divider:SetAlpha(0.5)
    end
end

local function quietBox(b)
    if not CS.Free(b) or done[b] then return end
    done[b] = true
    Theme:Plate(b, { radius = Theme.radius.control, fill = C.well, ring = C.hair, inset = -2 })
end

local function talents(t)
    if not isWidget(t) then return end
    if not done[t] then
        done[t] = true
        for _, key in ipairs(TALENT_ART) do Skin.Hide(t[key]) end
        if CS.IsTexture(t.ClassBackground) then t.ClassBackground:SetAlpha(0.3) end
        Theme:Plate(t, { fill = C.pitch, ring = C.hair })
        local apply = t.ApplyButton
        if CS.Free(apply) then Parts.Button(apply, true) end  -- the one hot button of the talent bar
        local options = t.SearchOptionsDropdown
        if isWidget(options) then Skin.Tint(options.Arrow, C.dim, true) end
    end
    CS.Button(t.InspectCopyButton)
    quietBox(t.ResetButton)
    quietBox(t.UndoButton)
    Parts.EditBox(t.SearchBox)
    if isWidget(t.LoadSystem) then Parts.Dropdown(t.LoadSystem.Dropdown) end
    local spec = t.ActiveSpec
    if isWidget(spec) then
        Parts.Ink(spec.ActiveLabel, "labelBold", C.lite)
        CS.Button(spec.ActivateButton)
    end
    if isWidget(t.TabSystem) then PS.Tabs(t.TabSystem.tabs, TL.DUAL_SPEC_FONT, TL.DUAL_SPEC_SHAPE) end
    if type(t.treeHeaders) == "table" then
        for _, h in ipairs(t.treeHeaders) do treeHead(h) end
    end
end

function TL.Paint()
    local frame = rawget(_G, "PlayerSpellsFrame")
    if not isWidget(frame) then return end
    CS.Window(frame, "Talents")
    local size = frame.MaximizeMinimizeButton
    if isWidget(size) then
        CS.Glyph(size.MaximizeButton)
        CS.Glyph(size.MinimizeButton)
    end
    if isWidget(frame.TabSystem) then PS.Tabs(frame.TabSystem.tabs) end
    talents(frame.TalentsFrame)
    Parts.PaintInks()
end

local EVENTS = { "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED",
    "PLAYER_TALENT_UPDATE", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "SELECTED_LOADOUT_CHANGED" }
TL.watch = PS.Watcher("Talents", function() TL.Paint() end, EVENTS)
function TL.IsOn() return TL.on == true end

-- Activate buttons of the specialization tab live in a pool that refills on every layout.
local function styleSpecButtons(spec)
    if not Skin.IsWidget(spec.SpecContentFramePool) then return end
    for content in spec.SpecContentFramePool:EnumerateActive() do
        Skin.Button(content.ActivateButton)
    end
end

local function styleSpec(spec)
    if not Skin.IsWidget(spec) then return end
    Skin.Hide(spec.Background)
    if type(spec.UpdateSpecContents) == "function" then
        hooksecurefunc(spec, "UpdateSpecContents", styleSpecButtons)
    end
    styleSpecButtons(spec)
end

-- Spellbook (wish 30.11.2026, screenshot: still parchment): the book art goes, the page is the
-- Borometer card; entries get light text on dark, headers Anton with a hairline. Entries live in
-- a paged view and are created and reused on page changes; the view reports every update
-- (PagedContentFrameBaseMixin.Event.OnUpdate), each visible frame is styled then, once.
local BOOK_ART = { "TopBar", "BookBGHalved", "BookBGLeft", "BookBGRight", "BookCornerFlipbook", "Bookmark" }

-- Blizzard sets the entry's backplate alpha on every update (tested 30.11.2026: the smudged
-- streaks stayed), so its texture is emptied instead, also after a new atlas.
local function emptyTexture(tex)
    if not Skin.IsWidget(tex) then return end
    tex:SetTexture(nil)
    if type(tex.SetAtlas) == "function" then
        local busy = false
        hooksecurefunc(tex, "SetAtlas", function(self)
            if busy then return end
            busy = true
            self:SetTexture(nil)
            busy = false
        end)
    end
end

local function styleSpellItem(item)
    if not Skin.Once(item) then return end
    emptyTexture(item.Backplate)
    local text = item.TextContainer
    if Skin.IsWidget(text) then
        if Skin.IsWidget(text.Name) then Skin.Font(text.Name, "body", C.text) end
        if Skin.IsWidget(text.SubName) then Skin.Font(text.SubName, "hint", C.dim) end
        if Skin.IsWidget(text.RequiredLevel) then Skin.Font(text.RequiredLevel, "hint", C.lite) end
    end
    local button = item.Button
    if Skin.IsWidget(button) then Skin.Hide(button.BorderShadow) end
end

local function styleSpellHeader(header)
    if not Skin.Once(header) then return end
    Skin.Hide(header.Border)
    emptyTexture(header.Backplate)
    if Skin.IsWidget(header.Text) then
        Skin.Font(header.Text, "section", C.text)
        Theme:Hairline(header, header.Text, "bottom", C.hairStrong)
    end
end

local function styleSpellFrames(paged)
    if not Skin.IsWidget(paged) or type(paged.ForEachFrame) ~= "function" then return end
    paged:ForEachFrame(function(frame)
        if not Skin.IsWidget(frame) then return end
        if Skin.IsWidget(frame.TextContainer) and Skin.IsWidget(frame.Button) then
            styleSpellItem(frame)
        elseif Skin.IsWidget(frame.Text) then
            styleSpellHeader(frame)
        end
    end)
end

local function styleSpellBook(book)
    if not Skin.IsWidget(book) then return end
    for _, key in ipairs(BOOK_ART) do Skin.Hide(book[key]) end
    Theme:Plate(book, { fill = C.pitch, alpha = 0.6, ring = C.hair })
    if Skin.IsWidget(book.CategoryTabSystem) then Skin.TabSystem(book.CategoryTabSystem) end
    if Skin.IsWidget(book.SearchBox) then Skin.EditBox(book.SearchBox) end
    if Skin.IsWidget(book.SettingsDropdown) and Skin.Dropdown then Skin.Dropdown(book.SettingsDropdown) end
    local paged = book.PagedSpellsFrame
    if Skin.IsWidget(paged) then
        local paging = paged.PagingControls
        if Skin.IsWidget(paging) then
            if Skin.IsWidget(paging.PageText) then Skin.Font(paging.PageText, "label", C.inkSoft) end
            for _, key in ipairs({ "PrevPageButton", "NextPageButton" }) do
                local b = paging[key]
                if Skin.IsWidget(b) then
                    for _, tex in ipairs({ b:GetNormalTexture(), b:GetPushedTexture(), b:GetDisabledTexture() }) do
                        Skin.Tint(tex, C.dim, true)
                    end
                end
            end
        end
        local event = PagedContentFrameBaseMixin and PagedContentFrameBaseMixin.Event
            and PagedContentFrameBaseMixin.Event.OnUpdate
        if event and type(paged.RegisterCallback) == "function" then
            paged:RegisterCallback(event, function() styleSpellFrames(paged) end, book)
        end
        book:HookScript("OnShow", function() styleSpellFrames(paged) end)
        styleSpellFrames(paged)
    end
end

ns.Skin:Register("Talents", "Blizzard_PlayerSpells", function()
    local frame = rawget(_G, "PlayerSpellsFrame")
    if not isWidget(frame) then return end
    TL.on = true
    TL.Paint()
    TL.watch.Attach(frame)
    -- The tab changes inside the open window: the talent tab reports its own show.
    CS.Probe(frame.TalentsFrame, TL.watch.Later)
    -- Specialization and spellbook as before: the generic walk for their controls (with its
    -- hooks), then their own parts. The talent tab is left out of the walk.
    if isWidget(frame.SpecFrame) then Skin.Scan(frame.SpecFrame) end
    if isWidget(frame.SpellBookFrame) then Skin.Scan(frame.SpellBookFrame) end
    styleSpec(frame.SpecFrame)
    styleSpellBook(frame.SpellBookFrame)
end)
