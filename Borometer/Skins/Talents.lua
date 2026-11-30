local _, ns = ...

-- Talent window: the PlayerSpellsFrame shell (also hosts specialization and spellbook) and the
-- talent tab. Keys follow Blizzard_PlayerSpells/Camelot (Forever 1.60.1); every lookup is guarded.
-- Talent node buttons and the spec art stay Blizzard's: they carry state (spent, locked, glow)
-- that a flat restyle would hide.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

local TALENT_ART = { "Background", "BackgroundBorder", "DividerHorizontalLeft",
    "DividerHorizontalRight", "DividerVerticalLeft", "DividerVerticalRight" }

local function styleTalents(talents)
    if not Skin.IsWidget(talents) then return end
    for _, key in ipairs(TALENT_ART) do Skin.Hide(talents[key]) end
    -- Spec art behind the tree, dimmed so nodes read clearly on warm black.
    for _, tex in ipairs(type(talents.specBackgrounds) == "table" and talents.specBackgrounds or {}) do tex:SetAlpha(0.3) end
    Theme:Plate(talents, { fill = C.pitch, ring = C.hair })
    Skin.Button(talents.ApplyButton, true)  -- the one hot button of the talent bar
    Skin.Button(talents.InspectCopyButton)
    if Skin.IsWidget(talents.TabSystem) then Skin.TabSystem(talents.TabSystem) end
    if Skin.IsWidget(talents.SearchBox) then Skin.EditBox(talents.SearchBox) end
end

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
    local frame = PlayerSpellsFrame
    if not frame then return end
    -- The talent bar first: its Apply button is the one hot button, and the generic walk of
    -- Skin.Panel would make it a plain one (Skin.Once; review 30.11.2026).
    styleTalents(frame.TalentsFrame)
    Skin.Panel(frame)
    if Skin.IsWidget(frame.TabSystem) then Skin.TabSystem(frame.TabSystem) end
    styleSpec(frame.SpecFrame)
    styleSpellBook(frame.SpellBookFrame)
end)
