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
local heads = setmetatable({}, { __mode = "k" })  -- window -> { views = {...}, all = {...}, right = button }
local plates = setmetatable({}, { __mode = "k" })  -- window -> name plate { holder, name, label, Update }
local function middle(b)
    local top, bottom = b:GetTop(), b:GetBottom()
    if type(top) == "number" and type(bottom) == "number" and ns.IsPlain(top) and ns.IsPlain(bottom) then
        return (top + bottom) / 2
    end
end
local levelling = false
function BG.Level(frame)
    local head = heads[frame] or {}
    local views = type(frame.TopButtons) == "table" and frame.TopButtons or head.views
    local right = usable(frame.CustomiseButton) and frame.CustomiseButton or head.right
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

-- Baganator anchors all buttons of the head again whenever a modifier key (Alt, Shift, Ctrl) goes
-- down or up: level them once more after it.
local waiting = {}
local function relevel(frame)
    if levelling or waiting[frame] then return end
    waiting[frame] = true
    C_Timer.After(0, function()
        waiting[frame] = nil
        -- The name plate hangs between the buttons: it follows them (its update levels the rows itself).
        local plate = plates[frame]
        ns.Debug.Guard("Skin:Baganator:Level", plate and plate.Update or BG.Level, frame)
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
    -- At once, so the buttons are never drawn at Baganator's height; the timer catches what is
    -- not laid out yet.
    probe:SetScript("OnSizeChanged", function()
        if levelling then return end
        local plate = plates[frame]
        ns.Debug.Guard("Skin:Baganator:Level", plate and plate.Update or BG.Level, frame)
        relevel(frame)
    end)
    probes[view] = probe
end
function BG.Probe(view) return probes[view] end  -- tests

-- The name plate: Baganator's title ("Anna Bell's Bags") becomes two lines of BoroUI's own between
-- the buttons of the head, a small label ("BAGS") and below it the name alone. The name shrinks
-- until it fits; Baganator's own title only turns invisible. A title that cannot be split stays.
ns.Config:Register("baganator", { firstName = false })
local NAME_MAX, NAME_MIN, GAP = 13, 9, 8
function BG.Split(text)
    if type(text) ~= "string" or not ns.IsPlain(text) then return end
    local name, label = text:match("^(.-)'s%s+(.+)$")
    if not name then
        -- Other languages: the player's own name, the rest is the label.
        local own = UnitName("player")
        local from, to = nil, nil
        if type(own) == "string" and ns.IsPlain(own) then from, to = text:find(own, 1, true) end
        if not from then return end
        name, label = own, (text:sub(1, from - 1) .. text:sub(to + 1)):match("^%s*(.-)%s*$")
    end
    if name == "" or label == "" then return end
    if ns.Config:Get("baganator").firstName then name = name:match("^(%S+)") or name end
    -- Capitals only for plain letters: string.upper does not know umlauts.
    if not label:find("[\128-\255]") then label = label:upper() end
    return name, label
end

-- The room for the name: the widest gap between two neighbouring buttons of the head, whatever
-- Baganator calls them. Answers the button left of the gap and the one right of it.
local function within(frame, parent)
    for _ = 1, 4 do
        if parent == frame then return true end
        parent = isWidget(parent) and type(parent.GetParent) == "function" and parent:GetParent()
    end
end
local function widestGap(frame, right)
    local level, row, all = middle(right), {}, {}
    -- Every symbol button in the window, whichever frame inside it is the parent.
    for parent, head in pairs(heads) do
        if within(frame, parent) then
            for _, b in ipairs(head.all) do all[#all + 1] = b end
        end
    end
    for _, b in ipairs(all) do
        local left, edge, at = b:GetLeft(), b:GetRight(), middle(b)
        if level and at and math.abs(at - level) < 8 and type(left) == "number" and type(edge) == "number"
            and ns.IsPlain(left) and ns.IsPlain(edge) then
            row[#row + 1] = { b = b, left = left, right = edge }
        end
    end
    table.sort(row, function(a, b) return a.left < b.left end)
    local from, to, wide = nil, nil, 0
    for i = 1, #row - 1 do
        local gap = row[i + 1].left - row[i].right
        if gap > wide then from, to, wide = row[i].b, row[i + 1].b, gap end
    end
    return from, to
end

-- The button of the head that stands furthest left on the right side: the name ends before it.
local function rightEdge(head, last, right)
    local from, level, best, bestLeft = last:GetRight(), middle(right), nil, nil
    for _, b in ipairs(head.all or {}) do
        local left, at = b:GetLeft(), middle(b)
        if type(left) == "number" and ns.IsPlain(left) and type(from) == "number" and ns.IsPlain(from) and at and level
            and left > from and math.abs(at - level) < 8 and (not bestLeft or left < bestLeft) then
            best, bestLeft = b, left
        end
    end
    -- Nothing known yet: leave room for two more buttons beside the settings button.
    if best then return best, GAP end
    return right, GAP + 62
end

function BG.NamePlate(frame) return plates[frame] end  -- tests
local titles = setmetatable({}, { __mode = "k" })  -- window -> its title text
-- The buttons of a window's head: from the window's own fields, or the ones remembered by their tags
-- (their parent is the window or a frame inside it).
local function headOf(frame)
    if heads[frame] then return heads[frame] end
    for parent, head in pairs(heads) do
        local up = parent
        for _ = 1, 3 do
            up = isWidget(up) and type(up.GetParent) == "function" and up:GetParent()
            if up == frame then return head end
        end
    end
end
-- Runs when the window is reported and again with every symbol button: whichever comes last builds it.
local function namePlate(frame)
    local title, head = titles[frame], headOf(frame) or {}
    local views = type(frame.TopButtons) == "table" and frame.TopButtons or head.views
    local right = usable(frame.CustomiseButton) and frame.CustomiseButton or head.right
    if plates[frame] or not title or type(views) ~= "table" or not usable(views[1]) or not usable(right) then return end
    for _, view in ipairs(views) do
        if usable(view) then follow(frame, view, right) end
    end
    -- The view button that stands furthest right: the name starts after it.
    local function lastView()
        local best, bestRight = views[#views], nil
        for _, view in ipairs(views) do
            local edge = usable(view) and view:GetRight()
            if type(edge) == "number" and ns.IsPlain(edge) and (not bestRight or edge > bestRight) then
                best, bestRight = view, edge
            end
        end
        return best
    end
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetHeight(24)  -- two lines inside the head, which is about 30 high
    local label = holder:CreateFontString(nil, "OVERLAY")
    label:SetFont(Theme.bodyBold, 8, "")
    label:SetTextColor(C.dim[1], C.dim[2], C.dim[3], 1)
    label:SetPoint("TOP", holder, "TOP", 0, 0)
    local name = holder:CreateFontString(nil, "OVERLAY")
    name:SetFont(Theme.display, NAME_MAX, "")
    name:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 1)
    name:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0)
    name:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
    name:SetJustifyH("CENTER")
    name:SetWordWrap(false)
    local p = { holder = holder, name = name, label = label }
    plates[frame] = p
    local measure = name.GetUnboundedStringWidth or name.GetStringWidth
    local function update()
        BG.Level(frame)
        local who, what = BG.Split(title:GetText())
        holder:SetShown(who ~= nil)
        title:SetAlpha(who and 0 or 1)
        if not who then return end
        local last, edge = widestGap(frame, right)
        local pad = GAP
        -- Positions not known yet: the last view button and the settings button, as reported.
        if not last then
            last = lastView()
            edge, pad = rightEdge(head, last, right)
        end
        holder:ClearAllPoints()
        -- 2 up: the name's letters reach below its line and would touch the head's lower edge.
        holder:SetPoint("LEFT", last, "RIGHT", GAP, 2)
        holder:SetPoint("RIGHT", edge, "LEFT", -pad, 2)
        label:SetText(what)
        name:SetText(who)
        local from, to = last:GetRight(), edge:GetLeft()
        local room = type(from) == "number" and type(to) == "number" and ns.IsPlain(from) and ns.IsPlain(to)
            and to - pad - from - GAP
        local size = NAME_MAX
        name:SetFont(Theme.display, size, "")
        while room and size > NAME_MIN do
            local wide = measure(name)
            if type(wide) ~= "number" or not ns.IsPlain(wide) or wide <= room then break end
            size = size - 1
            name:SetFont(Theme.display, size, "")
        end
    end
    -- Baganator writes its title again whenever it shows a character: a frame of our own on the
    -- title tells when the window opens or the title's size changes. No hook on Baganator's.
    local watch = CreateFrame("Frame", nil, frame)
    watch:SetPoint("TOPLEFT", title, "TOPLEFT", 0, 0)
    watch:SetPoint("BOTTOMRIGHT", title, "BOTTOMRIGHT", 0, 0)
    local function later() C_Timer.After(0, function() ns.Debug.Guard("Skin:Baganator:Title", update) end) end
    watch:SetScript("OnShow", later)
    watch:SetScript("OnSizeChanged", later)
    p.Update = update
    update()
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
        if isWidget(title) then titles[frame] = title end
    end
    namePlate(frame)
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

-- Symbol buttons: every one the same raised box with a clear edge, the symbol in soft ink, a light
-- field under the pointer.
local VIEW = { bank = true, guild = true, guildBank = true, allCharacters = true }
local function iconButton(b, tags)
    if seen[b] or not CS.Free(b) then return end
    seen[b] = true
    for _, key in ipairs({ "Left", "Middle", "Right", "Center" }) do Skin.Hide(b[key]) end
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
        local t = type(b[get]) == "function" and b[get](b)
        if CS.IsTexture(t) then t:SetAlpha(0) end
    end
    extras[b] = Theme:Plate(b, { radius = R.control, grad = Theme.grad.lift3, ring = C.ctlEdge, keepRing = true, inset = 1 })
    local h = type(b.GetHighlightTexture) == "function" and b:GetHighlightTexture()
    if CS.IsTexture(h) then Parts.Wash(h, 2) end
    if CS.IsTexture(b.Icon) then Skin.Tint(b.Icon, C.inkSoft, true) end
    -- Remember the buttons of the head, for the height of the rows and the room of the name.
    local frame = type(b.GetParent) == "function" and b:GetParent()
    if not isWidget(frame) then return end
    local head = heads[frame] or { views = {}, all = {} }
    heads[frame] = head
    head.all[#head.all + 1] = b
    if tags.customise then head.right = b end
    for tag in pairs(tags) do
        if VIEW[tag] then head.views[#head.views + 1] = b break end
    end
    for _, view in ipairs(head.views) do follow(frame, view, head.right) end
    if head.right then relevel(frame) end
    -- The window is the parent or stands a few steps above it.
    local win = frame
    for _ = 1, 4 do
        if not isWidget(win) then break end
        if titles[win] then namePlate(win) break end
        win = type(win.GetParent) == "function" and win:GetParent()
    end
end

local function editBox(box)
    if not once(box) then return end
    Parts.EditBox(box)
    if CS.IsTexture(box.searchIcon) then Skin.Tint(box.searchIcon, C.dim, true) end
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
