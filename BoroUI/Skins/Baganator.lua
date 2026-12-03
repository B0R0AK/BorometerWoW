local _, ns = ...
local L = ns.L

-- Baganator (third-party bag addon, also built for Forever: its TOC lists 16001): bags, bank and
-- guild bank in the single and the category view, its side panels and its settings.
-- The way in is Baganator's public skin interface, read from Baganator 855 (API/Main.lua,
-- Skins/Initialize.lua) and from the author's example skin (TheMouseNest/Baganator-Example-Skin):
--   Baganator.API.Skins.RegisterListener(fn)   fn({ regionType, region, tags }) for every region
--                                              Baganator creates, after its own theme has run
--   Baganator.API.Skins.GetAllFrames()         the regions created before BoroUI listened
--   Baganator.API.Skins.GetCurrentSkin()       key of Baganator's active theme
-- Baganator's list of themes is filled by an internal function (addonTable.Skins.RegisterSkin);
-- the public interface has no way to add an entry "BoroUI". So BoroUI draws on top of Baganator's
-- theme "blizzard" and stays out under any other (two looks would fight).
-- Redesigned 02.12.2026 in the way of the hookless window skins (Skins/Panels.lua): no
-- hooksecurefunc, no HookScript, no SetScript and no field on Baganator's frames. The item buttons
-- are Blizzard's protected container buttons: they only get regions and region calls, never a
-- script, an anchor or a size; clicks and drags stay untouched.
--   * Baganator's theme sets the alpha of the window art again on every settings change. Instead of
--     a hook on SetAlpha the art is emptied (SetTexture(nil)); an empty texture stays invisible.
--   * Tabs change their choice on a click; while one of Baganator's windows is open they are
--     painted one frame after every mouse press and release (PanelSkin.Watcher), closed nothing
--     listens.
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

-- One of Baganator's windows (bags, bank, guild bank, currencies, character list, settings).
-- The title stays where Baganator puts it: at the left edge it lay under the symbol buttons
-- (tested 01.12.2026, "Bags" read "gs").
local function window(frame, tags)
    if once(frame) then
        emptyArt(frame)
        local title = isWidget(frame.TitleContainer) and frame.TitleContainer.TitleText or frame.TitleText
        CS.Once(title)
    end
    local name
    for tag in pairs(tags) do name = name or WINDOW_NAME[tag] end
    CS.Window(frame, name)
    if not watchers[frame] then
        local w = PS.Watcher("Baganator", paintTabs)
        watchers[frame] = w
        w.Attach(frame)
    end
end

-- A dialog (rename, confirm, money): Baganator's own dark fill and the dialog border go.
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

-- An item place: one quiet box for filled and empty places alike. Blizzard's quality border
-- (IconBorder) and Baganator's corner texts keep their colours.
local function itemButton(button)
    if not once(button) then return end
    Skin.Hide(button.SlotBackground)
    Skin.ItemSlot(button)
end

local function button(b)
    if seen[b] then return end
    seen[b] = true
    CS.Button(b)
end

-- The symbol buttons of the head (sort, bank, settings …): a quiet button, the symbol in soft ink.
local function iconButton(b)
    if seen[b] then return end
    button(b)
    local icon = b.Icon
    if CS.IsTexture(icon) then Skin.Tint(icon, C.inkSoft, true) end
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

-- The names over the groups of the category view: ash, small. Baganator colours a name itself
-- where the player chose a colour (colour codes in the text); that stays.
local function categoryLabel(b)
    if type(b.SetNormalFontObject) ~= "function" then return end
    b:SetNormalFontObject(Theme:FontObject("hint", "dim"))
    if type(b.SetHighlightFontObject) == "function" then b:SetHighlightFontObject(Theme:FontObject("hint", "text")) end
end

-- A section head of the category view: BoroUI's head type, the arrow in smoke.
local function sectionHeader(b)
    if type(b.SetNormalFontObject) == "function" then
        b:SetNormalFontObject(Theme:FontObject("labelBold", "inkSoft"))
        if type(b.SetHighlightFontObject) == "function" then
            b:SetHighlightFontObject(Theme:FontObject("labelBold", "lite"))
        end
    end
    if CS.IsTexture(b.arrow) then Skin.Tint(b.arrow, C.dim, true) end
end

local function divider(tex)
    local h = C.hairStrong
    tex:SetTexture(Theme.bar)
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetVertexColor(h[1], h[2], h[3], h[4] or 1)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", 0, -1)
    tex:SetPoint("TOPRIGHT", 0, -1)
    tex:SetHeight(1)
end

-- Corner texts (item level, counts …): BoroUI's number face in the size Baganator chose; the
-- colour (item quality) is Baganator's and is not touched.
local function cornerWidget(region)
    if type(region.GetFont) ~= "function" or type(region.SetFont) ~= "function" then return end
    local _, size, flags = region:GetFont()
    if ns.IsPlain(size) and type(size) == "number" and size > 0 then
        region:SetFont(Theme.bodyBold, size, type(flags) == "string" and flags or "OUTLINE")
    end
end

local function inset(f)
    if not once(f) then return end
    Skin.Hide(f.NineSlice)
    Skin.Hide(f.Bg)
    Theme:Plate(f, { radius = R.nest, fill = C.well, ring = C.hair })
end

local HANDLERS = {
    ButtonFrame = window, Dialog = dialog, ItemButton = itemButton, Button = button, IconButton = iconButton,
    SearchBox = editBox, EditBox = editBox, TabButton = tab, TopTabButton = tab, SideTabButton = sideTab,
    TrimScrollBar = function(bar) Parts.ScrollBar(bar) end, InsetFrame = inset,
    CategoryLabel = categoryLabel, CategorySectionHeader = sectionHeader, Divider = divider,
    Dropdown = function(dd) Parts.Dropdown(dd) end, DropDownWithPopout = function(dd) Parts.Dropdown(dd) end,
    CheckBox = checkBox, Slider = function(s) if once(s) then Skin.Slider(s) end end,
    CornerWidget = cornerWidget,
}
-- Regions only (textures, font objects): safe at any time. Everything else touches frames (cards,
-- anchors, close buttons) and waits for the end of combat.
local REGION_ONLY = { ItemButton = true, CornerWidget = true, Divider = true, CategoryLabel = true,
    CategorySectionHeader = true }

-- The inks: Baganator reports every item button and corner widget on its own, hundreds when a bag
-- opens for the first time, and Parts.PaintInks sets every registered text. The kinds that come in
-- hundreds (REGION_ONLY) register no ink themselves, so for them the inks are painted once per
-- frame; the few others (windows, dialogs, fields) at once as before, so no text shows a frame in
-- Blizzard's face (performance review 03.12.2026).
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
