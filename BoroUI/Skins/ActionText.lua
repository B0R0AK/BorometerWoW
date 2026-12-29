local _, ns = ...

-- Texts on an action button: key binding, count, macro name, cooldown numbers (face, size, outline, place, switch).
-- Counts, charges and cooldowns can be secret and are never read. Hookless; hidden means alpha 0.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local AT = {}
ns.ActionTextSkin = AT

-- The places on offer; a stored one of OFFSET that is not in this list still works.
AT.PLACES = { { "TOPLEFT", "Oben links" }, { "TOPRIGHT", "Oben rechts" }, { "CENTER", "Mitte" },
    { "BOTTOMRIGHT", "Unten rechts" } }
local OFFSET = { TOPRIGHT = { -2, -3 }, TOPLEFT = { 2, -3 }, TOP = { 0, -3 }, CENTER = { 0, 0 },
    BOTTOMRIGHT = { -2, 2 }, BOTTOMLEFT = { 2, 2 }, BOTTOM = { 0, 2 } }
-- A slanted button lacks its corners at the top left and bottom right: texts there move in, in half leans.
local SLANT = { TOPLEFT = 1, TOP = 1, BOTTOM = -1, BOTTOMRIGHT = -1 }
AT.LEANS = SLANT
local JUSTIFY = { TOPRIGHT = "RIGHT", BOTTOMRIGHT = "RIGHT", TOPLEFT = "LEFT", BOTTOMLEFT = "LEFT" }

-- Short names of keys (raw binding keys of GetBindingKey).
local MODS = { ALT = "A", CTRL = "C", SHIFT = "S", META = "M" }
local KEYS = {
    MOUSEWHEELUP = "MU", MOUSEWHEELDOWN = "MD", SPACE = "Sp", BACKSPACE = "BS", DELETE = "Del", INSERT = "Ins",
    HOME = "Hm", END = "End", PAGEUP = "PU", PAGEDOWN = "PD", ESCAPE = "Esc", TAB = "Tab", CAPSLOCK = "Cap",
    ENTER = "Ent", UP = "Up", DOWN = "Dn", LEFT = "Lt", RIGHT = "Rt", NUMLOCK = "NL", PRINTSCREEN = "Prt",
    NUMPADPLUS = "N+", NUMPADMINUS = "N-", NUMPADMULTIPLY = "N*", NUMPADDIVIDE = "N/", NUMPADDECIMAL = "N.",
}

-- "CTRL-1" -> "C1", "SHIFT-BUTTON4" -> "SM4"; nil for what is not a plain key.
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

-- Face, size, outline, ink, place and switch of one text.
-- lean: half of how far the button's sides lean (0: square).
local function dress(fs, rel, fallback, o, key, ink, lean)
    if not isText(fs) then return end
    local edge = o[key .. "Edge"]
    Theme:ApplyOutline(fs, face(o[key .. "Font"], fallback), o[key .. "Size"], edge ~= "all" and edge or nil, "OUTLINE", 1)
    if ink then fs:SetTextColor(ink[1], ink[2], ink[3]) end
    local place = OFFSET[o[key .. "Pos"]] and o[key .. "Pos"] or "CENTER"
    fs:ClearAllPoints()
    fs:SetPoint(place, rel, place, OFFSET[place][1] + lean * (SLANT[place] or 0), OFFSET[place][2])
    if type(fs.SetJustifyH) == "function" then fs:SetJustifyH(JUSTIFY[place] or "CENTER") end
    return true
end

-- The binding of a button as the client knows it (Blizzard's fields are only read).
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

-- Blizzard's own short form, for when BoroUI's short keys are off.
local function blizzardText(key)
    if type(GetBindingText) ~= "function" then return nil end
    return GetBindingText(key, 1)
end

local shortened = setmetatable({}, { __mode = "k" })  -- font string -> true (carries BoroUI's text)

local function keyText(b, fs, o)
    -- Only where Blizzard shows a binding: empty text and the range dot are left alone.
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

-- All texts of one button. Callers keep it out of combat (ns.Combat:Defer).
function AT.Apply(b)
    if not isWidget(b) then return end
    local o = cfg()
    -- A bar can switch a text off for its own buttons.
    local AB = ns.ActionBarsModule
    local bar = AB and AB.BarOf(b) or nil
    local w = b:GetWidth()
    if type(w) ~= "number" then w = 0 end
    local AS = ns.ActionButtonSkin
    local lean = AS.Out(b)
    local overlay = b.TextOverlayContainer
    local key, count, name = b.HotKey, b.Count, b.Name
    if isWidget(overlay) then
        key = isWidget(overlay.HotKey) and overlay.HotKey or key
        count = isWidget(overlay.Count) and overlay.Count or count
    end
    if dress(key, b, Theme.bodyBold, o, "hotkey", C.inkHi, lean) then
        -- Room for the whole binding.
        if w > 0 then key:SetSize(w, 0) end
        key:SetAlpha((o.showHotkey ~= false and not (bar and bar.hotkey == false)) and 1 or 0)
        keyText(b, key, o)
    end
    if dress(count, b, Theme.display, o, "count", C.lite, lean) then
        count:SetAlpha((o.showCount ~= false and not (bar and bar.counts == false)) and 1 or 0)
    end
    if dress(name, b, Theme.body, o, "name", C.inkSoft, lean) then
        -- One line as wide as the button.
        if w > 0 then name:SetSize(w - lean, 0) end
        if type(name.SetWordWrap) == "function" then name:SetWordWrap(false) end
        name:SetAlpha((o.showMacroName ~= false and not (bar and bar.macro == false)) and 1 or 0)
    end
    -- Cooldown numbers: the engine's font string; BoroUI's switch only hides by alpha.
    local cd = isWidget(b.cooldown) and b.cooldown or b.Cooldown
    if isWidget(cd) and type(cd.GetCountdownFontString) == "function" then
        local fs = cd:GetCountdownFontString()
        if dress(fs, lean > 0 and b or cd, Theme.display, o, "cd", C.inkHi, lean) then
            fs:SetAlpha(o.showCooldown ~= false and 1 or 0)
        end
    end
end
Skin.ActionText = AT.Apply

-- The settings changed, or Blizzard set the key bindings again.
function Skin.ApplyActionText()
    -- Protected buttons: regions are touched out of combat only.
    ns.Combat:Defer(function()
        local AS = ns.ActionButtonSkin
        for _, b in ipairs(AS and AS.Buttons() or {}) do
            if AS.Usable(b) then ns.Debug.Guard("Skin:ActionText", AT.Apply, b) end
        end
    end)
end
