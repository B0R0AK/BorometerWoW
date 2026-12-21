local _, ns = ...
local L = ns.L

-- Baganator: bags, bank, guild bank, side panels and settings, through its public skin interface.
-- Only on top of its theme "blizzard". Hookless; item buttons are protected: regions only, never script, anchor or size.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget
local Parts = ns.EditModeSkin.Parts
local CS = ns.CharacterSkin
local PS = ns.PanelSkin

local BG = {}
ns.BaganatorSkin = BG

local seen = setmetatable({}, { __mode = "k" })      -- region -> true (styled once)
local tabs = setmetatable({}, { __mode = "k" })      -- tab -> "tab" | "side"
local watchers = setmetatable({}, { __mode = "k" })  -- window -> watcher
local ART = { "Bg", "TopTileStreaks", "TitleBg", "BotLeftCorner", "BotRightCorner", "BottomBorder",
    "LeftBorder", "RightBorder", "TopRightCorner", "TopLeftCorner", "TopBorder" }
local WINDOW_NAME = { backpack = "Baganator" }  -- look per window (page "Fenster"): the bags
local extras = setmetatable({}, { __mode = "k" })    -- region -> BoroUI's own textures on it (tests)
BG.Extras = extras
local MARK_W = 28

local function once(obj)
    if seen[obj] then return false end
    seen[obj] = true
    return true
end

local function usable(region)
    return isWidget(region) and not (type(region.IsForbidden) == "function" and region:IsForbidden())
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

local function paintTabs()
    for tab, kind in pairs(tabs) do
        if kind == "side" then CS.SideTab(tab) else PS.Tab(tab) end
    end
    Parts.PaintInks()
end
BG.Paint = paintTabs

-- Baganator hangs the buttons on the right on the close button, the view buttons on the window's
-- edge; BoroUI moves the close button, so the two rows stand at different heights. The view
-- buttons follow the right ones. Not in combat (combat lockdown: frames that carry protected
-- buttons must not be moved then).
local heads = setmetatable({}, { __mode = "k" })  -- window -> { views = {...}, right = button }
local function middle(b)
    local top, bottom = b:GetTop(), b:GetBottom()
    if type(top) == "number" and type(bottom) == "number" and ns.IsPlain(top) and ns.IsPlain(bottom) then
        return (top + bottom) / 2
    end
end
local levelling = false
function BG.Level(frame)
    local head = heads[frame] or {}
    local views, right = frame.TopButtons or head.views, frame.CustomiseButton or head.right
    if type(views) ~= "table" or not usable(right) or InCombatLockdown() then return end
    levelling = true
    -- First the row on the right to the height of the close button, then the view buttons to that row.
    local close = frame.CloseButton
    local to, from = usable(close) and middle(close), middle(right)
    if to and from and math.abs(to - from) >= 0.5 then
        local point, rel, relPoint, x, y = right:GetPoint(1)
        if point and type(y) == "number" then right:SetPoint(point, rel, relPoint, x, y + to - from) end
    end
    -- Twice: a button that hangs on its neighbour settles in the second round.
    for _ = 1, 2 do
        for _, view in ipairs(views) do
            local to, from = middle(right), usable(view) and middle(view)
            local point, rel, relPoint, x, y = nil, nil, nil, nil, nil
            if to and from and math.abs(to - from) >= 0.5 then point, rel, relPoint, x, y = view:GetPoint(1) end
            if point and type(y) == "number" then view:SetPoint(point, rel, relPoint, x, y + to - from) end
        end
    end
    levelling = false
end

-- Baganator anchors the view buttons again when it lays the window out: level them once more after it.
local waiting = {}
local function relevel(frame)
    if levelling or waiting[frame] then return end
    waiting[frame] = true
    C_Timer.After(0, function()
        waiting[frame] = nil
        ns.Debug.Guard("Skin:Baganator:Level", BG.Level, frame)
    end)
end
-- No hook on Baganator's buttons: a frame of our own spans from the view button to the button on
-- the right, so its size changes whenever one of them moves.
local probes = setmetatable({}, { __mode = "k" })  -- view button -> our frame
local function follow(frame, view, right)
    if probes[view] or not usable(right) then return end
    local probe = CreateFrame("Frame", nil, frame)
    probe:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    probe:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 0)
    probe:SetScript("OnSizeChanged", function() relevel(frame) end)
    probes[view] = probe
end
function BG.Probe(view) return probes[view] end  -- tests

-- The title moves out from under the symbol buttons: left, beside the last of the view buttons,
-- and shrinks until it ends before the buttons on the right. Without those buttons it stays where
-- Baganator puts it.
local TITLE_MIN = 11
local function placeTitle(frame, title, name)
    local views, right = frame.TopButtons, frame.CustomiseButton
    local last = type(views) == "table" and views[#views]
    if not (usable(last) and usable(right) and type(title.ClearAllPoints) == "function") then return end
    -- One anchor on the left: the text starts there whatever its alignment is set to later.
    local function place()
        title:ClearAllPoints()
        title:SetPoint("LEFT", last, "RIGHT", 12, 0)
        if type(title.SetWordWrap) == "function" then title:SetWordWrap(false) end
    end
    for _, view in ipairs(views) do
        if usable(view) then follow(frame, view, right) end
    end
    place()
    -- A long title (a character's full name) takes a smaller size until it fits between the buttons.
    -- Checked each time the window opens, through a frame of our own: no hook on Baganator's.
    local file, _, flags = title:GetFont()
    -- The full width of the text; GetStringWidth can answer the width it was cut to.
    local measure = title.GetUnboundedStringWidth or title.GetStringWidth
    if type(file) ~= "string" or type(measure) ~= "function" then return end
    local function fit()
        BG.Level(frame)
        place()
        local from, to = last:GetRight(), right:GetLeft()
        if not (ns.IsPlain(from) and ns.IsPlain(to)) then return end
        -- Start from the size of the window's look; the result holds through later repaints.
        local room, size = to - 70 - from - 12 - 4, Skin.LookValue(name, "titleSize") or 17
        title:SetFont(file, size, flags)
        while size > TITLE_MIN do
            local wide = measure(title)
            if not ns.IsPlain(wide) or wide <= room then break end
            size = size - 1
            title:SetFont(file, size, flags)
        end
        Skin.titleCap[title] = size
    end
    local watch = CreateFrame("Frame", nil, frame)
    watch:SetScript("OnShow", function() C_Timer.After(0, fit) end)
    fit()
end

-- Option "first name only": "Anna Bell's Bags" becomes "Anna's Bags". Baganator writes the title
-- again whenever it shows a character, so BoroUI shortens it on show and when the title's width changes.
ns.Config:Register("baganator", { firstName = false })
function BG.Short(text)
    if type(text) ~= "string" or not ns.IsPlain(text) then return end
    local first, rest = text:match("^(%S+)%s+%S-('s%s.*)$")
    if first then return first .. rest end
    -- Other languages: cut the player's own name where it stands.
    local name = UnitName("player")
    if type(name) ~= "string" or not ns.IsPlain(name) then return end
    local given = name:match("^(%S+)%s")
    local from, to = text:find(name, 1, true)
    if given and from then return text:sub(1, from - 1) .. given .. text:sub(to + 1) end
end
local function shorten(title)
    if not ns.Config:Get("baganator").firstName then return end
    local short = BG.Short(title:GetText())
    if short then title:SetText(short) end
end
local function watchTitle(frame, title)
    local watch = CreateFrame("Frame", nil, frame)
    watch:SetPoint("TOPLEFT", title, "TOPLEFT", 0, 0)
    watch:SetPoint("BOTTOMRIGHT", title, "BOTTOMRIGHT", 0, 0)
    local function later() C_Timer.After(0, function() ns.Debug.Guard("Skin:Baganator:Title", shorten, title) end) end
    watch:SetScript("OnShow", later)
    watch:SetScript("OnSizeChanged", later)
    later()
end

-- One of Baganator's windows.
local function window(frame, tags)
    local first = once(frame)
    local title = isWidget(frame.TitleContainer) and frame.TitleContainer.TitleText or frame.TitleText
    if first then
        emptyArt(frame)
        CS.Once(title)
    end
    local name
    for tag in pairs(tags) do name = name or WINDOW_NAME[tag] end
    CS.Window(frame, name)
    if first then
        if isWidget(title) then
            placeTitle(frame, title, name)
            watchTitle(frame, title)
        end
    end
    if not watchers[frame] then
        local w = PS.Watcher("Baganator", paintTabs)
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

-- An item place: one quiet box; quality border and corner texts keep their colours.
-- The bag places above the window stand on one tray: a frame of our own behind the row, from the
-- first place to the last. The places themselves are not touched.
local trays = setmetatable({}, { __mode = "k" })  -- parent of the places -> tray
function BG.Tray(parent) return trays[parent] end  -- tests
local function bagPlace(button)
    local parent = type(button.GetParent) == "function" and button:GetParent()
    if not isWidget(parent) then return end
    local tray = trays[parent]
    if not tray then
        tray = CreateFrame("Frame", nil, parent)
        tray:SetFrameLevel(math.max(0, (parent:GetFrameLevel() or 1)))
        tray:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 4)
        Theme:Plate(tray, { radius = R.control, grad = Theme.grad.lift1, ring = C.hairStrong })
        trays[parent] = tray
    end
    tray:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 4, -2)
end

local function itemButton(button, tags)
    if not once(button) then return end
    Skin.Hide(button.SlotBackground)
    Skin.ItemSlot(button)
    -- Baganator marks the bag places with a tag; items in the bags come without one.
    for tag in pairs(tags or {}) do
        if tag:lower():find("bag", 1, true) then return bagPlace(button) end
    end
end

local function button(b)
    if seen[b] then return end
    seen[b] = true
    CS.Button(b)
end

-- The symbol buttons beside a search field get the field's box at the field's height, so the row
-- reads as one. Baganator reports field and buttons in any order: both sides try.
local rows = setmetatable({}, { __mode = "k" })  -- parent -> { box = search field, buttons = {...} }
local function rowOf(region)
    local parent = type(region.GetParent) == "function" and region:GetParent()
    if not isWidget(parent) then return end
    rows[parent] = rows[parent] or { buttons = {} }
    return rows[parent]
end
local function rowBoxes(row)
    local box = row.box
    if not box then return end
    local high = box:GetHeight()
    if type(high) ~= "number" or not ns.IsPlain(high) or high <= 0 then high = 26 end
    for _, b in ipairs(row.buttons) do
        -- Only buttons that stand on the field's height: others with the same parent stay bare.
        local at, top, bottom = middle(b), box:GetTop(), box:GetBottom()
        local beside = not (at and type(top) == "number" and type(bottom) == "number" and ns.IsPlain(top)
            and ns.IsPlain(bottom)) or (at <= top and at >= bottom)
        if beside and not extras[b] then
            local hold = CreateFrame("Frame", nil, b)
            hold:SetPoint("LEFT", b, "LEFT", 1, 0)
            hold:SetPoint("RIGHT", b, "RIGHT", -1, 0)
            hold:SetHeight(high + 4)  -- the field's box stands 2 out on each side
            extras[b] = Theme:Plate(b, { anchor = hold, radius = R.control, fill = C.wellDeep, ring = C.hairStrong,
                keepRing = true })
        end
    end
end

-- Symbol buttons: no box, like the close button; the symbol in soft ink, a light field under the pointer.
local VIEW = { bank = true, guildBank = true, allCharacters = true }
local function iconButton(b, tags)
    if seen[b] or not CS.Free(b) then return end
    seen[b] = true
    for _, key in ipairs({ "Left", "Middle", "Right", "Center" }) do Skin.Hide(b[key]) end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if CS.IsTexture(t) then t:SetAlpha(0) end
    end
    local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
    if CS.IsTexture(h) then Parts.Wash(h, 2) end
    if CS.IsTexture(b.Icon) then Skin.Tint(b.Icon, C.inkSoft, true) end
    -- Remember the buttons of the head by Baganator's tags, for windows that do not name them.
    local frame = type(b.GetParent) == "function" and b:GetParent()
    if not isWidget(frame) or type(tags) ~= "table" then return end
    local head = tags.customise or tags.sort
    for tag in pairs(tags) do head = head or VIEW[tag] end
    if not head then
        local row = rowOf(b)
        row.buttons[#row.buttons + 1] = b
        rowBoxes(row)
    end
    local head = heads[frame] or { views = {} }
    heads[frame] = head
    if tags.customise then head.right = b end
    for tag in pairs(tags) do
        if VIEW[tag] then head.views[#head.views + 1] = b break end
    end
    for _, view in ipairs(head.views) do follow(frame, view, head.right) end
    if head.right then relevel(frame) end
end

local function editBox(box, tags, kind)
    if not once(box) then return end
    Parts.EditBox(box)
    if CS.IsTexture(box.searchIcon) then Skin.Tint(box.searchIcon, C.dim, true) end
    local row = kind == "SearchBox" and rowOf(box)
    if row then
        row.box = box
        rowBoxes(row)
    end
end

local function tab(t)
    tabs[t] = "tab"
    PS.Tab(t)
end

local function sideTab(t)
    tabs[t] = "side"
    if once(t) then
        local h = type(t.GetHighlightTexture) == "function" and t:GetHighlightTexture()
        if CS.IsTexture(h) then Parts.Wash(h, 2) end
        if CS.IsTexture(t.Icon) then t.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    end
    CS.SideTab(t)
end

local function checkBox(cb)
    if not once(cb) then return end
    if type(cb.GetCheckedTexture) == "function" then Skin.CheckButton(cb) end
end

-- Group names of the category view: ash, small; the player's own colours stay.
local function categoryLabel(b)
    if type(b.SetNormalFontObject) ~= "function" then return end
    b:SetNormalFontObject(Theme:FontObject("hint", "dim"))
    if type(b.SetHighlightFontObject) == "function" then b:SetHighlightFontObject(Theme:FontObject("hint", "text")) end
end

-- A section head of the category view: heading face on a dark band as wide as the bag, with the
-- amber stroke every BoroUI head has.
local function sectionHeader(b)
    if type(b.SetNormalFontObject) == "function" then
        b:SetNormalFontObject(Theme:FontObject("headline", "text"))
        if type(b.SetHighlightFontObject) == "function" then
            b:SetHighlightFontObject(Theme:FontObject("headline", "lite"))
        end
    end
    if CS.IsTexture(b.arrow) then Skin.Tint(b.arrow, C.dim, true) end
    if extras[b] or type(b.CreateTexture) ~= "function" then return end
    local band, mark = b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "ARTWORK")
    band:SetColorTexture(C.pitch[1], C.pitch[2], C.pitch[3], 0.42)
    local wide = type(b.GetParent) == "function" and b:GetParent()
    wide = usable(wide) and wide or b
    band:SetPoint("TOP", b, "TOP", 0, 2)
    band:SetPoint("BOTTOM", b, "BOTTOM", 0, -3)
    band:SetPoint("LEFT", wide, "LEFT", 0, 0)
    band:SetPoint("RIGHT", wide, "RIGHT", 0, 0)
    mark:SetColorTexture(C.amber[1], C.amber[2], C.amber[3], 1)
    mark:SetSize(MARK_W, 2)
    mark:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, -3)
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
    Dropdown = function(dd) Parts.Dropdown(dd) end, DropDownWithPopout = function(dd) Parts.Dropdown(dd) end,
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
    ns.Debug.Guard(LABEL[kind], HANDLERS[kind], region, tags, kind)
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
        ns.Debug.Print(L("Baganator nutzt den Skin \"%s\". Für das BoroUI-Design in Baganator "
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
