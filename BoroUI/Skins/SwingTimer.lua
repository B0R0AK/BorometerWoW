local _, ns = ...

-- Blizzard's swing timer (WoW Forever only): BoroUI's rail and an optional own label.
-- HARD LIMIT: no field, Mixin, hook or script; no value read from the bar or the time.
-- Blizzard sets the alpha of its art on every swing: the texture is taken away instead.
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

-- f: Blizzard's frame, or the one of the picture on the settings page.
local function paintBar(f, b)
    if not isWidget(f) then return end
    local sb = f.StatusBar
    if not isWidget(sb) then return end
    -- Should a client protect the frames, nothing is done in combat; its end paints again.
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
    -- The own label: BoroUI's font string where Blizzard's stands; follows "Show Bar Title".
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
    for _, b in ipairs(SW.BARS) do paintBar(rawget(_G, b.frame), b) end
end
SW.Dress = paintBar
function SW.IsOn() return SW.on == true end
function SW.Deco(f) return deco[f] end   -- tests

-- A setting changed (options page).
function SW.Apply()
    if SW.on then ns.Debug.Guard("Skin:SwingTimer", SW.Paint) end
end

-- Signals instead of hooks: the own label follows after a layout and after clicks in Edit Mode.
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
