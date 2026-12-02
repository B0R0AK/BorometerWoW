local _, ns = ...

-- Blizzard's swing timer of WoW Forever (Blizzard_SwingTimer, game type "camelot" only; wish
-- 02.12.2026: "Swingtimer skinnen ... konfigurierbar machen in breite länge texturen und text.
-- Bestenfalls eigenen Text einfügen"). Retail has no such addon: this skin never runs there.
-- Read from the source (Blizzard_SwingTimer.xml / .lua, EditModeSystemTemplates.lua):
--   * SwingTimerMainHandFrame, SwingTimerOffHandFrame, SwingTimerRangedFrame: Background and
--     Border (atlases, set in XML only), StatusBar with Pip, TypeLabelShadow, TypeLabel, TimeLabel.
--   * The bar texture and the label text are set ONCE in OnLoad (InitializeBarPresentation: the
--     label is a global string, SWING_TIMER_MAIN_HAND and so on), never again.
--   * On every swing and range change ApplyRangePresentation sets the ALPHA of Background, Border
--     and StatusBar (1, or 0.4 out of range) and the TEXT COLOUR of both labels (white, red out of
--     range). So Blizzard's art cannot be hidden by alpha here: its texture is taken away. The
--     alpha of the labels and of TypeLabelShadow is never set by Blizzard: hiding by alpha stays.
--     The label colour is left to Blizzard (it is the range state).
--   * Edit Mode sets width, height, scale and opacity on the frame and Show/Hide on the labels.
-- The time (TimeLabel) is written by Blizzard's OnUpdate every frame. BoroUI never reads it and
-- has no text of its own with the time: a placeholder would need an OnUpdate per frame.
--
-- HARD LIMIT: nothing is written into the Lua tables of these frames (no field, no Mixin, no
-- hooksecurefunc, no HookScript, no SetScript), no value is read from the bar or the time. Only
-- widget calls for the look and regions of BoroUI on the StatusBar (a plain frame): the rail and
-- the own label, kept in a weak table. Place and size stay Blizzard's (Edit Mode).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local SW = {}
ns.SwingSkin = SW

SW.BARS = {
    { key = "main", frame = "SwingTimerMainHandFrame", label = "Haupthand" },
    { key = "off", frame = "SwingTimerOffHandFrame", label = "Nebenhand" },
    { key = "ranged", frame = "SwingTimerRangedFrame", label = "Distanz" },
}

ns.Config:Register("swing", {
    texture = "flat",
    colors = { main = "amber", off = "deep", ranged = "info" },   -- a key of CooldownSkin.COLORS or "custom"
    rgb = {},                                                      -- free colour per bar
    font = "body", size = 12, edge = "all",
    showLabel = true, showTime = true,
    labels = { main = "", off = "", ranged = "" },                 -- own label; empty: Blizzard's text
    blizzWrite = false,                                            -- Skins/SwingLayout.lua
})
local function cfg() return ns.Config:Get("swing") end

local deco = setmetatable({}, { __mode = "k" })   -- Blizzard's frame -> { rail, own label }

function SW.Available() return isWidget(rawget(_G, "SwingTimerMainHandFrame")) end

local function font(fs)
    local o = cfg()
    Theme:ApplyOutline(fs, ns.CooldownSkin.Face(o.font), o.size, o.edge ~= "all" and o.edge or nil, "", 1)
end

local function paintBar(b)
    local f = rawget(_G, b.frame)
    if not isWidget(f) then return end
    local sb = f.StatusBar
    if not isWidget(sb) then return end
    -- Plain frames in the source. Should a client protect them, nothing is done in combat; the end
    -- of combat paints again.
    if InCombatLockdown() and type(f.IsProtected) == "function" and f:IsProtected() then return end
    local o = cfg()
    local d = deco[f]
    if not d then
        d = {}
        deco[f] = d
        -- Blizzard sets the alpha of both on every swing: the texture goes, not the alpha.
        for _, art in ipairs({ f.Background, f.Border }) do
            if isWidget(art) then art:SetTexture(nil) end
        end
        Skin.Hide(sb.TypeLabelShadow)
        -- The rail is a region of the StatusBar: it dims with it when the target is out of range.
        d.rail = Theme:Plate(sb, { inset = -1, fill = C.pitch, alpha = 0.82, ring = C.hairStrong, keepRing = true, lit = true })
    end
    sb:SetStatusBarTexture(ns.Look:BarPath(o.texture))
    local c = ns.CooldownSkin.Color(o.colors[b.key], o.rgb[b.key])
    sb:SetStatusBarColor(c[1], c[2], c[3], 1)

    local label, time = sb.TypeLabel, sb.TimeLabel
    local own = o.labels[b.key]
    local custom = o.showLabel and type(own) == "string" and own ~= ""
    if isWidget(label) then
        font(label)
        label:SetAlpha((o.showLabel and not custom) and 1 or 0)
    end
    if isWidget(time) then
        font(time)
        time:SetAlpha(o.showTime and 1 or 0)
    end
    -- The own label: a font string of BoroUI where Blizzard's stands (LEFT of the bar, 10 px in).
    -- Blizzard's text is not changed. It follows Blizzard's "Show Bar Title" (the label's own
    -- shown state, read at every paint).
    if custom and not d.own then
        d.own = sb:CreateFontString(nil, "OVERLAY")
        d.own:SetPoint("LEFT", sb, "LEFT", 10, 0)
        d.own:SetJustifyH("LEFT")
        d.own:SetWordWrap(false)
    end
    if d.own then
        if custom then
            font(d.own)
            d.own:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
            d.own:SetText(own)
        end
        d.own:SetShown(custom and not (isWidget(label) and label:IsShown() == false))
    end
end

function SW.Paint()
    for _, b in ipairs(SW.BARS) do paintBar(b) end
end
function SW.IsOn() return SW.on == true end
function SW.Deco(f) return deco[f] end   -- tests

-- A setting changed (options page).
function SW.Apply()
    if SW.on then ns.Debug.Guard("Skin:SwingTimer", SW.Paint) end
end

-- Signals instead of hooks. What the skin sets stays (see above); only the own label has to
-- follow "Show Bar Title": after Blizzard applied a layout, and after a click while Edit Mode is open.
local watch = ns.Perf.Tag({}, "Skins")
local pending = false
local function now() pending = false SW.Apply() end
local function later()
    if pending then return end
    pending = true
    C_Timer.After(0, now)
end

Skin:Register("SwingTimer", "Blizzard_SwingTimer", function()
    if not SW.Available() then return end
    SW.on = true
    SW.Paint()
    ns.Events:Register("EDIT_MODE_LAYOUTS_UPDATED", watch, later)
    ns.Events:Register("PLAYER_ENTERING_WORLD", watch, later)
    ns.Events:Register("PLAYER_REGEN_ENABLED", watch, later)
    local reg = rawget(_G, "EventRegistry")
    if type(reg) == "table" and type(reg.RegisterCallback) == "function" then
        reg:RegisterCallback("EditMode.Enter", function()
            ns.Events:Register("GLOBAL_MOUSE_UP", watch, later)
            later()
        end, SW)
        reg:RegisterCallback("EditMode.Exit", function()
            ns.Events:Unregister("GLOBAL_MOUSE_UP", watch)
            later()
        end, SW)
    end
end)
