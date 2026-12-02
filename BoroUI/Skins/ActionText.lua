local _, ns = ...

-- The texts on an action button (redesign 02.12.2026): key binding, count or charges, macro name
-- and the cooldown numbers. All four are Blizzard's own font strings; BoroUI gives them a face
-- from the theme, a size, an outline (Look.OUTLINE_LIST), a place and a switch. What they say stays
-- Blizzard's: counts, charges and cooldowns can be secret and are never read here.
-- Hookless (see Skins/ActionButton.lua). Blizzard anchors and shows the key binding again in
-- UpdateHotkeys (on UPDATE_BINDINGS); BoroUI follows one frame after the same event instead of
-- hooking the method. Hidden means alpha 0, so Blizzard's own Show and Hide stay in charge.
-- Short key bindings ("c-1" becomes "C1"): Blizzard's text is replaced through HotKey:SetText.
-- The short form is made from the binding the client reports (GetBindingKey), and only where
-- Blizzard shows a binding: without one the font string carries RANGE_INDICATOR, which Blizzard
-- compares in ActionButton_UpdateRangeIndicator and which BoroUI leaves alone. The red tint out
-- of range is a vertex colour on the same font string and stays.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local AT = {}
ns.ActionTextSkin = AT

AT.PLACES = { { "TOPRIGHT", "Oben rechts" }, { "TOPLEFT", "Oben links" }, { "TOP", "Oben Mitte" },
    { "CENTER", "Mitte" }, { "BOTTOMRIGHT", "Unten rechts" }, { "BOTTOMLEFT", "Unten links" },
    { "BOTTOM", "Unten Mitte" } }
local OFFSET = { TOPRIGHT = { -2, -3 }, TOPLEFT = { 2, -3 }, TOP = { 0, -3 }, CENTER = { 0, 0 },
    BOTTOMRIGHT = { -2, 2 }, BOTTOMLEFT = { 2, 2 }, BOTTOM = { 0, 2 } }
local JUSTIFY = { TOPRIGHT = "RIGHT", BOTTOMRIGHT = "RIGHT", TOPLEFT = "LEFT", BOTTOMLEFT = "LEFT" }

-- Short names of keys (the raw binding key of GetBindingKey, e.g. "CTRL-SHIFT-MOUSEWHEELUP").
local MODS = { ALT = "A", CTRL = "C", SHIFT = "S", META = "M" }
local KEYS = {
    MOUSEWHEELUP = "MU", MOUSEWHEELDOWN = "MD", SPACE = "Sp", BACKSPACE = "BS", DELETE = "Del", INSERT = "Ins",
    HOME = "Hm", END = "End", PAGEUP = "PU", PAGEDOWN = "PD", ESCAPE = "Esc", TAB = "Tab", CAPSLOCK = "Cap",
    ENTER = "Ent", UP = "Up", DOWN = "Dn", LEFT = "Lt", RIGHT = "Rt", NUMLOCK = "NL", PRINTSCREEN = "Prt",
    NUMPADPLUS = "N+", NUMPADMINUS = "N-", NUMPADMULTIPLY = "N*", NUMPADDIVIDE = "N/", NUMPADDECIMAL = "N.",
}

-- "CTRL-1" -> "C1", "SHIFT-BUTTON4" -> "SM4", "ALT-NUMPAD7" -> "AN7". nil for what is not a plain
-- key (no binding, a gamepad button: Blizzard shows those as symbols).
function AT.Short(key)
    if type(key) ~= "string" or key == "" or key:find("^PAD") or key:find("%-PAD") then return nil end
    local mods = ""
    while true do
        local mod, rest = key:match("^(%u+)%-(.+)$")
        if not (mod and MODS[mod]) then break end
        mods = mods .. MODS[mod]
        key = rest
    end
    local short = KEYS[key]
    if not short then
        local n = key:match("^BUTTON(%d+)$")
        if n then short = "M" .. n end
    end
    if not short then
        local n = key:match("^NUMPAD(%d)$")
        if n then short = "N" .. n end
    end
    return mods .. (short or key)
end

local function cfg() return ns.Config:Get("actionbars") end

local function face(key, fallback)
    if key == "display" then return Theme.display end
    if key == "body" then return Theme.body end
    if key == nil or key == "all" then return fallback end
    return ns.Look and ns.Look:FontPath(key) or fallback
end

local function isText(fs)
    return isWidget(fs) and type(fs.SetFont) == "function" and type(fs.SetTextColor) == "function"
        and not (type(fs.IsForbidden) == "function" and fs:IsForbidden())
end

-- Face, size, outline, ink, place and switch of one text. `rel` is what the place refers to.
local function dress(fs, rel, fallback, o, key, ink)
    if not isText(fs) then return end
    local edge = o[key .. "Edge"]
    Theme:ApplyOutline(fs, face(o[key .. "Font"], fallback), o[key .. "Size"], edge ~= "all" and edge or nil, "OUTLINE", 1)
    if ink then fs:SetTextColor(ink[1], ink[2], ink[3]) end
    local place = OFFSET[o[key .. "Pos"]] and o[key .. "Pos"] or "CENTER"
    fs:ClearAllPoints()
    fs:SetPoint(place, rel, place, OFFSET[place][1], OFFSET[place][2])
    if type(fs.SetJustifyH) == "function" then fs:SetJustifyH(JUSTIFY[place] or "CENTER") end
    return true
end

-- The binding of a button as the client knows it. Blizzard stores the command it looked up in
-- bindingAction (UpdateHotkeys) or commandName (ActionBar_OnLoad); both are only read here. Pet
-- buttons use BONUSACTIONBUTTON<id> (PetActionButtonMixin:SetHotkeys).
local function bindingOf(b)
    if type(GetBindingKey) ~= "function" then return nil end
    local name = type(b.GetName) == "function" and b:GetName()
    local command = b.bindingAction
    if type(command) ~= "string" and type(name) == "string" and name:find("^PetActionButton") then
        command = "BONUSACTIONBUTTON" .. (b:GetID() or 0)
    end
    if type(command) ~= "string" then command = b.commandName end
    local key = type(command) == "string" and GetBindingKey(command) or nil
    if not key and type(name) == "string" then key = GetBindingKey("CLICK " .. name .. ":LeftButton") end
    return key
end

-- Blizzard's own short form, to put back when BoroUI's short keys are switched off.
local function blizzardText(key)
    if type(GetBindingText) ~= "function" then return nil end
    return GetBindingText(key, 1)
end

local shortened = setmetatable({}, { __mode = "k" })  -- font string -> true (carries BoroUI's text)

local function keyText(b, fs, o)
    -- Only where Blizzard shows a binding: an empty text (stance buttons in Forever) and the range
    -- dot of a button without a binding are left alone.
    local shown = fs:GetText()
    if not ns.IsPlain(shown) or type(shown) ~= "string" or shown == "" or shown == RANGE_INDICATOR then return end
    local key = bindingOf(b)
    if not key then return end
    if o.shortKeys ~= false then
        local short = AT.Short(key)
        if short then
            fs:SetText(short)
            shortened[fs] = true
        end
    elseif shortened[fs] then
        shortened[fs] = nil
        local text = blizzardText(key)
        if type(text) == "string" and text ~= "" then fs:SetText(text) end
    end
end

-- All texts of one button. Regions only; callers keep it out of combat (ns.Combat:Defer).
function AT.Apply(b)
    if not isWidget(b) then return end
    local o = cfg()
    local overlay = b.TextOverlayContainer
    local key, count, name = b.HotKey, b.Count, b.Name
    if isWidget(overlay) then
        key = isWidget(overlay.HotKey) and overlay.HotKey or key
        count = isWidget(overlay.Count) and overlay.Count or count
    end
    if dress(key, b, Theme.bodyBold, o, "hotkey", C.inkHi) then
        -- Room for the whole binding: Blizzard gives the text the button's width less eight.
        local w = b:GetWidth()
        if type(w) == "number" and w > 0 then key:SetSize(w, 0) end
        key:SetAlpha(o.showHotkey ~= false and 1 or 0)
        keyText(b, key, o)
    end
    if dress(count, b, Theme.display, o, "count", C.lite) then
        count:SetAlpha(o.showCount ~= false and 1 or 0)
    end
    if dress(name, b, Theme.body, o, "name", C.inkSoft) then
        -- One line as wide as the button (Blizzard's box is 36 x 10, too low for a larger size).
        local w = b:GetWidth()
        if type(w) == "number" and w > 0 then name:SetSize(w, 0) end
        if type(name.SetWordWrap) == "function" then name:SetWordWrap(false) end
        name:SetAlpha(o.showMacroName ~= false and 1 or 0)
    end
    -- Cooldown numbers: the engine's own font string of the cooldown frame. Whether there are
    -- numbers at all is Blizzard's setting (CVar countdownForCooldowns); BoroUI's switch only
    -- hides them by alpha.
    local cd = isWidget(b.cooldown) and b.cooldown or b.Cooldown
    if isWidget(cd) and type(cd.GetCountdownFontString) == "function" then
        local fs = cd:GetCountdownFontString()
        if dress(fs, cd, Theme.display, o, "cd", C.inkHi) then
            fs:SetAlpha(o.showCooldown ~= false and 1 or 0)
        end
    end
end
Skin.ActionText = AT.Apply

-- The settings changed, or Blizzard set the key bindings again.
function Skin.ApplyActionText()
    -- The buttons are protected: their regions are touched out of combat only (rule 3).
    ns.Combat:Defer(function()
        local AS = ns.ActionButtonSkin
        for _, b in ipairs(AS and AS.Buttons() or {}) do
            if AS.Usable(b) then ns.Debug.Guard("Skin:ActionText", AT.Apply, b) end
        end
    end)
end
