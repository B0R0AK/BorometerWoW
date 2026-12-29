local _, ns = ...
local L = ns.L

-- Baganator: bags, bank, guild bank, side panels and settings, through its public skin interface.
-- Only on top of its theme "blizzard": themes of other addons have no public way in (state: version 879).
-- Hookless (a hook is own code that runs after someone else's); item buttons are protected (the game
-- blocks addon changes to them in combat): only their pictures and texts, never script, anchor or size.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local BG = ns.BaganatorSkin  -- made in Skins/BaganatorHead.lua
local usable = BG.Usable

local seen = setmetatable({}, { __mode = "k" })      -- region -> true (styled once)
local tabs = setmetatable({}, { __mode = "k" })      -- tab -> "tab" | "side"
local watchers = setmetatable({}, { __mode = "k" })  -- window -> watcher
local ART = { "Bg", "TopTileStreaks", "TitleBg", "BotLeftCorner", "BotRightCorner", "BottomBorder",
    "LeftBorder", "RightBorder", "TopRightCorner", "TopLeftCorner", "TopBorder" }
local WINDOW_NAME = { backpack = "Baganator" }  -- look per window (page "Fenster"): the bags
local extras = setmetatable({}, { __mode = "k" })    -- region -> BoroUI's own textures on it (tests)
BG.Extras = extras

local function once(obj)
    if seen[obj] then return false end
    seen[obj] = true
    return true
end

local function empty(tex)
    if not CS.IsTexture(tex) then return end
    tex:SetTexture(nil)
    tex:SetAlpha(0)
end

local function emptyArt(frame)
    for _, key in ipairs(ART) do empty(frame[key]) end
    local nine = frame.NineSlice
    if usable(nine) and type(nine.GetRegions) == "function" then
        for _, r in ipairs({ nine:GetRegions() }) do empty(r) end
    end
end

-- Parts Baganator does not report: the money (gold, a number) and the warband bank's checkbox.
local checkBox
local MONEY_IN = { "CurrencyWidget", "Character", "Warband" }
local function unreported(frame)
    for _, key in ipairs(MONEY_IN) do
        local part = frame[key]
        if usable(part) then
            if usable(part.Money) then part.Money:SetTextColor(C.gold[1], C.gold[2], C.gold[3], 1) end
            if not InCombatLockdown() and usable(part.IncludeReagentsCheckbox) then checkBox(part.IncludeReagentsCheckbox) end
            unreported(part)
        end
    end
end

-- Style "Plakat": no plates; a gold line under the chosen tab, names in the capitals face.
local function posterTab(t, frame)
    local mark = extras[frame]
    if not mark then
        mark = frame:CreateTexture(nil, "OVERLAY")
        mark:SetTexture(Theme.bar)
        mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
        mark:SetHeight(2)
        mark:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 6, 3)
        mark:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 3)
        extras[frame] = mark
    end
    t.pill:SetShown(false)
    mark:SetShown(t.chosen)
    if type(frame.SetNormalFontObject) ~= "function" then return end
    frame:SetNormalFontObject(Skin.CapsFont(12, t.chosen and "text" or "dim"))
    frame:SetHighlightFontObject(Skin.CapsFont(12, "text"))
    frame:SetDisabledFontObject(Skin.CapsFont(12, t.chosen and "text" or "dimmer"))
end

local function paintTab(tab)
    if tabs[tab] == "side" then
        CS.SideTab(tab)
        local t = CS.TabState(tab)
        -- The gold mark at the edge stays; it is the line of an upright tab.
        if t and Theme:Poster() then
            t.base:SetShown(false)
            t.on:SetShown(false)
        end
        return
    end
    PS.Tab(tab)
    local t = PS.TabState(tab)
    if t and Theme:Poster() then posterTab(t, tab) end
end

local function paint()
    for tab in pairs(tabs) do paintTab(tab) end
    for frame in pairs(watchers) do unreported(frame) end
    Parts.PaintInks()
end
BG.Paint = paint

-- One of Baganator's windows. Bags, bank and guild bank have buttons in the head, so the name plate
-- shows their title; the others get it at the left like every window of BoroUI.
local HEAD_TAGS = { backpack = true, bank = true, guild = true }
local function window(frame, tags)
    local title = isWidget(frame.TitleContainer) and frame.TitleContainer.TitleText or frame.TitleText
    local name, head
    for tag in pairs(tags) do
        name, head = name or WINDOW_NAME[tag], head or HEAD_TAGS[tag]
    end
    if once(frame) then
        emptyArt(frame)
        Skin.InkGold(frame)
        if head then CS.Once(title) end
        -- The lists of the currency panel and of the characters: heads in Blizzard's gold turn quiet.
        PS.Rows(usable(frame.ScrollBox) and frame.ScrollBox or frame.scrollBox, Skin.InkGold, "Baganator")
    end
    CS.Window(frame, name)
    if head then BG.HeadWindow(frame, title) end
    unreported(frame)
    if not watchers[frame] then
        local w = PS.Watcher("Baganator", paint)
        watchers[frame] = w
        w.Attach(frame)
    end
end

-- A dialog: Baganator's dark fill and border go.
local function dialog(frame)
    if not once(frame) then return end
    CS.Strip(frame)
    emptyArt(frame)
    Skin.Hide(frame.NineSlice)
    local card = CreateFrame("Frame", nil, frame)
    card:SetAllPoints(frame)
    card:SetFrameLevel(math.max(0, (frame:GetFrameLevel() or 1) - 1))
    Theme:Plate(card, { radius = R.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    Parts.Ink(frame.text, "body", C.text)
end

-- The bag places above the window stand on one tray: a frame of our own behind the row, from the
-- first place to the last. The places themselves are not touched. Baganator only hides the places when
-- they are switched off, so the tray asks them.
local trays = setmetatable({}, { __mode = "k" })  -- parent of the places -> tray
function BG.Tray(parent) return trays[parent] end  -- tests
local function bagPlace(place)
    local parent = type(place.GetParent) == "function" and place:GetParent()
    if not isWidget(parent) then return end
    local tray = trays[parent]
    if not tray then
        tray = CreateFrame("Frame", nil, parent)
        tray:SetFrameLevel(math.max(0, (parent:GetFrameLevel() or 1)))
        tray:SetPoint("TOPLEFT", place, "TOPLEFT", -4, 4)
        Theme:Plate(tray, { radius = R.control, grad = Theme.grad.lift1, ring = C.hairStrong })
        local places, asked = {}, false
        tray.places = places
        local function ask()
            asked = false
            local any = false
            for _, p in ipairs(places) do any = any or p:IsShown() ~= false end
            tray:SetShown(any)
        end
        function tray.Later()
            if asked then return end
            asked = true
            C_Timer.After(0, ask)
        end
        trays[parent] = tray
    end
    tray:SetPoint("BOTTOMRIGHT", place, "BOTTOMRIGHT", 4, -2)
    tray.places[#tray.places + 1] = place
    CS.Probe(place, tray.Later, tray.Later)
    tray.Later()
end

-- An item place: one quiet box; quality border and corner texts keep their colours. Style "Plakat":
-- no box, only a faint dark field.
local function itemButton(place, tags)
    if not once(place) then return end
    Skin.Hide(place.SlotBackground)
    if Theme:Poster() then
        Skin.SlotArt(place, place)
        local field = place:CreateTexture(nil, "BACKGROUND")
        field:SetAllPoints(place)
        field:SetColorTexture(C.pitch[1], C.pitch[2], C.pitch[3], 0.45)
        extras[place] = field
        return
    end
    Skin.ItemSlot(place)
    -- Baganator marks the bag places with a tag; items in the bags come without one.
    if tags and tags.containerBag then ns.Combat:Defer(bagPlace, place) end
end

local function button(b)
    if seen[b] then return end
    seen[b] = true
    CS.Button(b)
end

-- Symbol buttons: every one the same raised box with a clear edge, the symbol in soft ink, a light
-- field under the pointer. Style "Plakat": the symbol alone.
local function iconButton(b, tags)
    if seen[b] or not CS.Free(b) then return end
    seen[b] = true
    for _, key in ipairs({ "Left", "Middle", "Right", "Center" }) do Skin.Hide(b[key]) end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if CS.IsTexture(t) then t:SetAlpha(0) end
    end
    if not Theme:Poster() then
        extras[b] = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift3, ring = C.ctlEdge, keepRing = true, inset = 1 })
    end
    local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
    if CS.IsTexture(h) then Parts.Wash(h, 2) end
    -- The button "group by category" is drawn from two pictures.
    for _, key in ipairs({ "Icon", "Icon2" }) do
        if CS.IsTexture(b[key]) then Skin.Tint(b[key], C.inkSoft, true) end
    end
    BG.HeadButton(b, tags)
end

local function editBox(box)
    if not once(box) then return end
    Parts.EditBox(box)
    if CS.IsTexture(box.searchIcon) then Skin.Tint(box.searchIcon, C.dim, true) end
end

local function tab(t)
    tabs[t] = "tab"
    paintTab(t)
end

local function sideTab(t)
    tabs[t] = "side"
    if once(t) then
        local h = type(t.GetHighlightTexture) == "function" and t:GetHighlightTexture()
        if CS.IsTexture(h) then Parts.Wash(h, 2) end
        if CS.IsTexture(t.Icon) then ns.TexCoord(t.Icon, 0.08, 0.92, 0.08, 0.92) end
    end
    paintTab(t)
end

function checkBox(cb)
    if not CS.Free(cb) or not once(cb) then return end
    if type(cb.GetCheckedTexture) == "function" then Skin.CheckButton(cb) end
end

-- The face of a head in the category view. Style "Plakat": capitals by the font, the text is not changed.
local function headFont(role, size, ink)
    return Theme:Poster() and Skin.CapsFont(size, ink) or Theme:FontObject(role, ink)
end

-- Group names of the category view: ash, small; the player's own colours stay.
local function categoryLabel(b)
    if type(b.SetNormalFontObject) ~= "function" then return end
    b:SetNormalFontObject(headFont("hint", 11, "dim"))
    if type(b.SetHighlightFontObject) == "function" then b:SetHighlightFontObject(headFont("hint", 11, "text")) end
end

-- A section head of the category view: heading face on a dark band as wide as the bag, over the
-- hairline every BoroUI head has. Style "Plakat": the hairline alone.
local function sectionHeader(b)
    if type(b.SetNormalFontObject) == "function" then
        b:SetNormalFontObject(headFont("headline", 15, "text"))
        if type(b.SetHighlightFontObject) == "function" then
            b:SetHighlightFontObject(headFont("headline", 15, "lite"))
        end
    end
    if CS.IsTexture(b.arrow) then Skin.Tint(b.arrow, C.dim, true) end
    if extras[b] or type(b.CreateTexture) ~= "function" then return end
    local band, mark = b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "ARTWORK")
    band:SetColorTexture(C.pitch[1], C.pitch[2], C.pitch[3], Theme:Poster() and 0 or 0.42)
    local wide = type(b.GetParent) == "function" and b:GetParent()
    wide = usable(wide) and wide or b
    band:SetPoint("TOP", b, "TOP", 0, 2)
    band:SetPoint("BOTTOM", b, "BOTTOM", 0, -3)
    band:SetPoint("LEFT", wide, "LEFT", 0, 0)
    band:SetPoint("RIGHT", wide, "RIGHT", 0, 0)
    local c = C.hairStrong
    mark:SetColorTexture(c[1], c[2], c[3], c[4])
    mark:SetPoint("TOPLEFT", band, "BOTTOMLEFT", 0, 0)
    mark:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT", 0, 0)
    Theme:PixelLine(mark, true)
    extras[b] = { band = band, mark = mark }
end

-- The bands of the section heads part the sections; Baganator's line between them goes.
local function divider(tex)
    tex:SetTexture(nil)
    tex:SetAlpha(0)
end

-- Corner texts: BoroUI's number face in Baganator's size, with a shadow instead of a contour;
-- the colour is not touched.
local function cornerWidget(region)
    if type(region.GetFont) ~= "function" or type(region.SetFont) ~= "function" then return end
    local _, size = region:GetFont()
    if ns.IsPlain(size) and type(size) == "number" and size > 0 then
        region:SetFont(Theme.display, size, "")
        Theme:ApplyShadow(region, 2)
    end
end

local function inset(f)
    if not once(f) then return end
    Skin.Hide(f.NineSlice)
    Skin.Hide(f.Bg)
    Theme:Plate(f, { radius = R.nest, fill = C.well, ring = C.hair })
end

-- Baganator reports the MinimalSliderWithSteppers frame: the slider itself is its child, with the
-- arrow buttons Back and Forward beside it.
local function slider(s)
    if not once(s) then return end
    if usable(s.Slider) then
        Skin.Slider(s.Slider)
        Skin.Steppers(s.Back, s.Forward)
    else
        Skin.Slider(s)
    end
end

local HANDLERS = {
    ButtonFrame = window, Dialog = dialog, ItemButton = itemButton, Button = button, IconButton = iconButton,
    SearchBox = editBox, EditBox = editBox, TabButton = tab, TopTabButton = tab, SideTabButton = sideTab,
    TrimScrollBar = function(bar) Parts.ScrollBar(bar) end, InsetFrame = inset,
    CategoryLabel = categoryLabel, CategorySectionHeader = sectionHeader, Divider = divider,
    Dropdown = function(dd) Parts.Dropdown(dd) end,
    CheckBox = checkBox, Slider = slider,
    CornerWidget = cornerWidget,
}
-- Regions only: safe at any time. Everything else waits for the end of combat.
local REGION_ONLY = { ItemButton = true, CornerWidget = true, Divider = true, CategoryLabel = true,
    CategorySectionHeader = true }

-- Kinds that come in hundreds (REGION_ONLY) get their inks painted once per frame; the others at once.
local LABEL = {}
for kind in pairs(HANDLERS) do LABEL[kind] = "Skin:Baganator:" .. kind end
local inksPending = false
local function inksNow()
    inksPending = false
    ns.Debug.Guard("Skin:Baganator", Parts.PaintInks)
end
local function apply(kind, region, tags)
    ns.Debug.Guard(LABEL[kind], HANDLERS[kind], region, tags)
    if not REGION_ONLY[kind] then return Parts.PaintInks() end
    if inksPending then return end
    inksPending = true
    C_Timer.After(0, inksNow)
end

local function onRegion(details)
    if type(details) ~= "table" then return end
    local kind, region = details.regionType, details.region
    if type(kind) ~= "string" or not HANDLERS[kind] or not usable(region) then return end
    local tags = {}
    if type(details.tags) == "table" then
        for _, tag in ipairs(details.tags) do
            if type(tag) == "string" then tags[tag] = true end
        end
    end
    if REGION_ONLY[kind] then apply(kind, region, tags) else ns.Combat:Defer(apply, kind, region, tags) end
end
BG.OnRegion = onRegion  -- tests
function BG.IsOn() return BG.on == true end

Skin:Register("Baganator", "Baganator", function()
    local bag = rawget(_G, "Baganator")
    local api = type(bag) == "table" and type(bag.API) == "table" and bag.API.Skins
    if type(api) ~= "table" or type(api.RegisterListener) ~= "function" then
        ns.Debug.Print("Baganator: Skin-Schnittstelle fehlt (Version zu alt?), Skin übersprungen.")
        return
    end
    local current = type(api.GetCurrentSkin) == "function" and api.GetCurrentSkin()
    if current and current ~= "blizzard" then
        ns.Debug.Print(L("Baganator nutzt den Skin \"%s\". Für den BoroUI-Skin in Baganator "
            .. "unter Theme \"Blizzard\" wählen und neu laden."):format(tostring(current)))
        return
    end
    BG.on = true
    if type(api.GetAllFrames) == "function" then
        local all = api.GetAllFrames()
        if type(all) == "table" then
            for _, details in ipairs(all) do onRegion(details) end
        end
    end
    api.RegisterListener(onRegion)
end)
