local _, ns = ...

-- Blizzard's Cooldown Manager (the four cooldown viewers): icons, rims, countdown font, buff bars.
-- HARD LIMIT (secret values in combat, taint breaks them): no field, Mixin, hook or script on viewers and items;
-- no value is read from them; a viewer (layout frame) gets no child or region; items get BoroUI regions only.
-- New pool items are painted on signals, not hooks (end of file).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local CD = {}
ns.CooldownSkin = CD

CD.VIEWERS = {
    { key = "essential", frame = "EssentialCooldownViewer", label = "Wichtige Abklingzeiten", num = 20 },
    { key = "utility", frame = "UtilityCooldownViewer", label = "Nützliche Abklingzeiten", num = 13 },
    { key = "buffIcons", frame = "BuffIconCooldownViewer", label = "Verfolgte Buffs (Symbole)", num = 16 },
    { key = "buffBars", frame = "BuffBarCooldownViewer", label = "Verfolgte Buffs (Balken)", bars = true },
}
-- Fill colours of bars: Theme colours, nothing that follows a value.
CD.COLORS = { { "amber", "Bernstein" }, { "deep", "Bronze" }, { "info", "Blau" }, { "pos", "Grün" },
    { "neg", "Rot" }, { "dim", "Rauch" } }
function CD.Color(key, rgb)
    if key == "custom" and type(rgb) == "table" then return rgb end
    return C[key] or C.amber
end
-- Font of a text: BoroUI's two faces, or a key of the font pickers.
function CD.Face(key)
    if key == "display" then return Theme.display end
    if key == nil or key == "body" then return Theme.bodyBold end
    return ns.Look:FontPath(key)
end
local function edge(key) return key ~= "all" and key or nil end

ns.Config:Register("cooldowns", {
    shape = "square",       -- "square" (slight radius) | "round"
    border = true,          -- dark hairline and light rim around every icon
    show = { essential = true, utility = true, buffIcons = true, buffBars = true },
    numFont = "display", numEdge = "all", numSize = { essential = 20, utility = 13, buffIcons = 16 },
    stackFont = "body", stackEdge = "all", stackSize = 13,
    barTexture = "flat", barColor = "amber", barFont = "body", barSize = 12, barEdge = "all",
})
local function cfg() return ns.Config:Get("cooldowns") end

local SHAPES = Theme.minimapShape
local SWIPE = "Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"  -- Blizzard's own (CooldownViewer.xml)
local CROP = 0.07
local FONT_NAME = "BoroUICooldownNumber_"

local deco = setmetatable({}, { __mode = "k" })   -- item (or its icon frame) -> what BoroUI drew
local version = 1                                 -- settings stamp: an item is painted once per change
local fonts = {}                                  -- viewer key -> font object of the countdown number

-- The countdown number: a BoroUI font object per viewer, handed over by the Cooldown frame's setter; the text is never touched.
local function numberFont(v)
    local f = fonts[v.key]
    if not f then
        f = CreateFont(FONT_NAME .. v.key)
        fonts[v.key] = f
    end
    local o = cfg()
    Theme:ApplyOutline(f, CD.Face(o.numFont), o.numSize[v.key] or v.num, edge(o.numEdge), "OUTLINE", 0)
    f:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3], 1)
    return f
end

-- A filled shape behind the icon, `grow` pixels larger: seen as a line around it.
local function rim(host, tex, grow, sub)
    local t = host:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:SetPoint("TOPLEFT", tex, "TOPLEFT", -grow, grow)
    t:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", grow, -grow)
    return t
end

-- One icon: `host` carries the regions, `tex` is Blizzard's icon texture.
local function icon(host, tex, cooldown, stack, outOfRange, v)
    local d = deco[host]
    if d and d.v == version then return end
    local o = cfg()
    if not d then
        d = { art = {} }
        deco[host] = d
        -- Blizzard's frame art: every texture of the host that is neither icon nor state.
        for i = 1, host:GetNumRegions() do
            local r = select(i, host:GetRegions())
            if isWidget(r) and r ~= tex and r ~= outOfRange and r:IsObjectType("Texture")
                and not r:IsObjectType("MaskTexture") then
                d.art[#d.art + 1] = r
            end
        end
        if type(host.CreateMaskTexture) == "function" then
            d.mask = host:CreateMaskTexture()
            d.mask:SetAllPoints(tex)
            tex:AddMaskTexture(d.mask)
            -- The red out-of-range wash stays; it only takes the icon's shape.
            if isWidget(outOfRange) then outOfRange:AddMaskTexture(d.mask) end
        end
        d.light = rim(host, tex, 2, 1)
        d.dark = rim(host, tex, 1, 2)
        ns.TexCoord(tex, CROP, 1 - CROP, CROP, 1 - CROP)
    end
    d.v = version
    local round = o.shape == "round"
    local shape = round and SHAPES.round or SHAPES.rounded
    for _, r in ipairs(d.art) do r:SetAlpha(0) end
    if d.mask then d.mask:SetTexture(shape.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") end
    d.light:SetTexture(shape.fill)
    d.dark:SetTexture(shape.fill)
    d.light:SetVertexColor(C.ctlEdge[1], C.ctlEdge[2], C.ctlEdge[3], 0.55)
    d.dark:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], 1)
    d.light:SetShown(o.border)
    d.dark:SetShown(o.border)
    if isWidget(cooldown) then
        -- The swipe follows the shape; Blizzard only sets its colour.
        if type(cooldown.SetSwipeTexture) == "function" then cooldown:SetSwipeTexture(round and shape.mask or SWIPE) end
        if type(cooldown.SetUseCircularEdge) == "function" then cooldown:SetUseCircularEdge(round) end
        if v and not v.bars and type(cooldown.SetCountdownFont) == "function" and fonts[v.key] then
            cooldown:SetCountdownFont(FONT_NAME .. v.key)
        end
    end
    if isWidget(stack) and type(stack.SetFont) == "function" then
        Theme:ApplyOutline(stack, CD.Face(o.stackFont), o.stackSize, edge(o.stackEdge), "OUTLINE", 0)
    end
end

local function text(fs, ink)
    if not isWidget(fs) or type(fs.SetFont) ~= "function" then return end
    local o = cfg()
    Theme:ApplyOutline(fs, CD.Face(o.barFont), o.barSize, edge(o.barEdge), "", 1)
    fs:SetTextColor(ink[1], ink[2], ink[3], 1)
end

-- One buff bar: BoroUI's rail under Blizzard's StatusBar, texture, colour, the two texts.
local function bar(item, v)
    local b = item.Bar
    local d = deco[item]
    if d and d.v == version then return end
    local o = cfg()
    if not d then
        d = {}
        deco[item] = d
        Skin.Hide(b.BarBG)
        d.rail = Theme:Plate(b, { inset = -1, fill = C.pitch, alpha = 0.82, ring = C.hairStrong, keepRing = true, lit = true })
    end
    d.v = version
    b:SetStatusBarTexture(ns.Look:BarPath(o.barTexture))
    local c = CD.Color(o.barColor, o.barRGB)
    b:SetStatusBarColor(c[1], c[2], c[3], 1)
    text(b.Name, C.inkSoft)
    text(b.Duration, C.inkHi)
    local holder = item.Icon
    if isWidget(holder) and isWidget(holder.Icon) then icon(holder, holder.Icon, nil, holder.Applications, nil, v) end
end

CD.Icon, CD.Bar, CD.NumberFont = icon, bar, numberFont  -- also for the picture on the settings page

-- An item is known by the keys of its template; other children of a viewer are left alone.
local function item(v, f)
    if not isWidget(f) then return end
    -- Should a client protect the items, nothing is done in combat; the end of combat paints again.
    if InCombatLockdown() and type(f.IsProtected) == "function" and f:IsProtected() then return end
    if v.bars then
        if isWidget(f.Bar) and type(f.Bar.SetStatusBarTexture) == "function" then bar(f, v) end
    elseif isWidget(f.Icon) and isWidget(f.Cooldown) then
        local stack = (isWidget(f.ChargeCount) and f.ChargeCount.Current)
            or (isWidget(f.Applications) and f.Applications.Applications) or nil
        icon(f, f.Icon, f.Cooldown, stack, f.OutOfRange, v)
    end
end
local function items(v, ...)
    for i = 1, select("#", ...) do item(v, (select(i, ...))) end
end

function CD.Paint()
    local show = cfg().show
    for _, v in ipairs(CD.VIEWERS) do
        local viewer = rawget(_G, v.frame)
        if show[v.key] ~= false and isWidget(viewer) and type(viewer.GetChildren) == "function" then
            if not v.bars and not fonts[v.key] then numberFont(v) end
            items(v, viewer:GetChildren())
        end
    end
end

function CD.IsOn() return CD.on == true end
function CD.Deco(f) return deco[f] end   -- tests
function CD.Font(key) return fonts[key] end

-- A setting changed: font objects first, then every item once.
function CD.Apply()
    -- Blizzard's settings window shows the same symbols.
    if ns.CooldownSettingsSkin then ns.CooldownSettingsSkin.Refresh() end
    if not CD.on then return end
    version = version + 1
    for _, v in ipairs(CD.VIEWERS) do if fonts[v.key] then numberFont(v) end end
    ns.Debug.Guard("Skin:CooldownManager", CD.Paint)
end

-- Signals instead of hooks: each paints one frame later, at most once per frame; SPELL_UPDATE_COOLDOWN is the net, at most once a second.
local watch = ns.Perf.Tag({}, "Skins")
local pending, slow = false, false
local function paint() ns.Debug.Guard("Skin:CooldownManager", CD.Paint) end
local function now() pending = false paint() end
local function later()
    if pending then return end
    pending = true
    C_Timer.After(0, now)
end
local function slowNow() slow = false paint() end
local function throttled()
    if slow then return end
    slow = true
    C_Timer.After(1, slowNow)
end

local EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LEVEL_UP",
    "EDIT_MODE_LAYOUTS_UPDATED", "SPELLS_CHANGED" }
local CALLBACKS = { "CooldownViewerSettings.OnDataChanged", "CooldownViewerSettings.OnShow",
    "CooldownViewerSettings.OnHide", "EditMode.RefreshCooldownViewer" }

Skin:Register("CooldownManager", "Blizzard_CooldownViewer", function()
    if not isWidget(rawget(_G, "EssentialCooldownViewer")) then return end
    CD.on = true
    CD.Paint()
    later()
    for _, e in ipairs(EVENTS) do ns.Events:Register(e, watch, later) end
    ns.Events:Register("SPELL_UPDATE_COOLDOWN", watch, throttled)
    local reg = rawget(_G, "EventRegistry")
    if type(reg) == "table" and type(reg.RegisterCallback) == "function" then
        for _, name in ipairs(CALLBACKS) do reg:RegisterCallback(name, later, CD) end
        -- In Edit Mode a click may change a viewer's settings.
        reg:RegisterCallback("EditMode.Enter", function()
            ns.Events:Register("GLOBAL_MOUSE_UP", watch, later)
            later()
        end, CD)
        reg:RegisterCallback("EditMode.Exit", function()
            ns.Events:Unregister("GLOBAL_MOUSE_UP", watch)
            later()
        end, CD)
    end
end)
