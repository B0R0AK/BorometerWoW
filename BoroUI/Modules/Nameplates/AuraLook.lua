local _, ns = ...

-- The look of the aura icons on BoroUI's nameplates (the small frames over units). The buttons are
-- Blizzard's. While aura data is hidden from addons ("secret values", mostly in a fight) the game
-- lets addon code touch a button only inside the call that builds it. Every later change of the look
-- waits until the data is open again. An error in one button costs that button's look, nothing else.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color

M.AURA_TIMES = { { "fine", "Fein" }, { "game", "Wie das Spiel" } }

-- A frame of BoroUI's that holds a container or lies on an aura button. The game lets frames hang on
-- these only when they run no layout scripts of addons (scripts like OnSizeChanged); this template of
-- Blizzard's promises that. A client without the template gets a plain frame.
local SAFE = "DisableUntrustedLayoutScriptsTemplate"
function M.AuraChild(kind, parent, template)
    local ok, f = pcall(CreateFrame, kind, nil, parent, template and (template .. ", " .. SAFE) or SAFE)
    if ok and f then return f end
    return CreateFrame(kind, nil, parent, template)
end

-- May addon code touch aura buttons right now: not in a fight, and aura data is not secret.
function M.AurasOpen()
    if InCombatLockdown() then return false end
    local api = rawget(_G, "C_Secrets")
    local ask = api and api.ShouldAurasBeSecret
    if type(ask) ~= "function" then return true end
    local secret = ask()
    return ns.IsPlain(secret) and not secret
end

-- The time left, finer than the game writes it: tenths under 3 s, whole seconds under a minute
-- (no "s"), then minutes and hours. The game formats the secret number itself after these rules.
local fine  -- nil: not asked yet; false: this client has no such formatter
function M.AuraTimeFormatter()
    if fine == nil then
        fine = false
        local make = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
        local ok, f
        if make then ok, f = pcall(make) end
        if ok and f and pcall(f.SetBreakpoints, f, {
            { threshold = 0, step = 0.1, format = "%.1f" },
            { threshold = 3, step = 1, format = "%.0f" },
            { threshold = 60, format = "%.0fm", components = { { div = 60 } } },
            { threshold = 3600, format = "%.0fh", components = { { div = 3600 } } },
        }) then fine = f end
    end
    return fine or nil
end
function M._AuraTimeReset() fine = nil end  -- tests

local looks = setmetatable({}, { __mode = "k" })  -- button -> BoroUI's parts on it
local done = setmetatable({}, { __mode = "k" })   -- button -> the settings it was last styled for
function M.AuraLook(b) return looks[b] end

-- A rim in the colour of the aura's kind (magic, curse, ...), coloured and shown by the game. On
-- buffs only where the player can steal or dispel them.
local kinds  -- BoroUI's colour per kind, made once
local function rim(b, p, s, size, slant, helpful)
    if type(b.AddDispelTypeTexture) ~= "function" then return end
    -- A debuff shows its kind exactly as at the unit frames, by the same setting (Auras/DispelLook.lua):
    -- BoroUI's edge, Blizzard's border, the kind's symbol at the corner.
    if not helpful then
        p.edges = p.edges or ns.DispelLook.Edges(p.top, b)
        ns.DispelLook.Apply(b, p.top, p.edges, s.rim and true or false, slant and size or nil)
        return
    end
    if p.rim then
        pcall(b.RemoveDispelTypeTexture, b, p.rim)
        p.rim:Hide()
    end
    local S = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
    if not (s.rim and S) then return end
    p.rim = p.rim or b:CreateTexture(nil, "BACKGROUND", nil, -6)
    p.rim:SetTexture(slant and ns.ActionButtonSkin.Picture(b, "slant", size) or Theme.bar)
    if slant then ns.SlantIcon.Cover(p.rim, b, size, 2) else M.Around(p.rim, b, 2) end
    kinds = kinds or Theme:DispelColorMap(1)
    local o = { style = S.PreserveAsset, customDispelColorMap = kinds }
    if helpful then
        local F = Enum.CustomAuraButtonDispelTypeStealableFilter
        o.showWhenHelpful, o.showWhenHarmful, o.stealableFilter = true, false, F and F.Stealable
    end
    pcall(b.AddDispelTypeTexture, b, p.rim, o)
end

-- The look of one icon, after the settings of its group (h.p).
local function style(b, h)
    -- The game can hand out a forbidden button (one an addon may not touch): it keeps the game's look.
    if type(b.IsForbidden) == "function" and b:IsForbidden() then return end
    local s, size, slant = h.p, h.p.size, h.slant
    b:SetSize(size, M.AuraHigh(size, slant))
    local p = looks[b]
    if not p then
        p = { plate = Theme:Plate(b, { fill = C.pitch, ring = C.hairStrong, inset = -1 }) }
        p.icon = b:CreateTexture(nil, "ARTWORK")
        p.icon:SetPoint("TOPLEFT", 1, -1)
        p.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        b:SetIcon(p.icon)
        p.top = M.AuraChild("Frame", b)  -- the texts lie over the sweep
        p.top:SetAllPoints(b)
        p.time = p.top:CreateFontString(nil, "OVERLAY")
        p.time:SetPoint("BOTTOM", b, "BOTTOM", 0, -3)  -- on the lower edge of the icon
        p.time:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
        p.time:SetFont(Theme.display, 8, Theme:Flags("OUTLINE"))  -- a font first: the game writes into it at once
        p.count = p.top:CreateFontString(nil, "OVERLAY")
        p.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
        p.count:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
        p.count:SetFont(Theme.display, 8, Theme:Flags("OUTLINE"))
        b:EnableMouse(false)  -- clicks and the pointer go through to the plate
        looks[b] = p
    end
    local auto = math.max(8, math.floor(size * 0.5))
    p.time:SetFont(Theme.display, (s.timeSize or 0) > 0 and s.timeSize or auto, Theme:Flags("OUTLINE"))
    p.count:SetFont(Theme.display, math.max(7, auto), Theme:Flags("OUTLINE"))
    -- Time left and stacks: the game writes them into the texts BoroUI hands over, or into none.
    if s.time ~= false then
        local fmt = s.timeFormat ~= "game" and M.AuraTimeFormatter()
        if not (fmt and pcall(b.SetDurationText, b, p.time, { textFormatter = fmt })) then b:SetDurationText(p.time) end
    else
        b:ClearDurationText()
    end
    p.time:SetShown(s.time ~= false)
    if s.count ~= false then b:SetApplicationCount(p.count) else b:ClearApplicationCount() end
    p.count:SetShown(s.count ~= false)
    -- The sweep: a dark wedge over the icon that the game turns with the time left.
    if s.swipe and not p.cooldown then
        p.cooldown = M.AuraChild("Cooldown", b, "CooldownFrameTemplate")
        p.cooldown:SetAllPoints(p.icon)
        p.cooldown:SetDrawEdge(false)
        p.cooldown:SetHideCountdownNumbers(true)
        p.cooldown:SetReverse(true)
        p.cooldown:SetSwipeColor(0, 0, 0, 0.6)
        p.top:SetFrameLevel(p.cooldown:GetFrameLevel() + 2)
    end
    if p.cooldown then
        if s.swipe then b:SetDurationCooldown(p.cooldown) else b:ClearDurationCooldown() end
        p.cooldown:SetShown(s.swipe and true or false)
    end
    -- The slanted symbol has the dark inner edge of the unit frames' auras (AuraElements.lua).
    ns.SlantIcon.Apply(b, p, size, slant, C.ridge, true)
    if not slant then ns.TexCoord(p.icon, 0.08, 0.92, 0.2, 0.8) end
    rim(b, p, s, size, slant, h.helpful)
end
M._AuraStyle = style  -- tests

-- The game built a button: the one moment its look may always be set, also in a fight. If that
-- fails, the button is tried once more when aura data is open.
function M.AuraInit(h, b)
    h.buttons[#h.buttons + 1] = b
    if ns.Debug.Guard("Nameplates", style, b, h) then done[b] = h.stamp else h.dirty = true end
end

local late = setmetatable({}, { __mode = "k" })  -- holders whose buttons wait for open aura data
local W = ns.Perf.Tag({}, "Nameplates")          -- listens only while a holder waits
local function catchUp()
    if not M.AurasOpen() then return end
    ns.Events:UnregisterAll(W)
    for h in pairs(late) do
        late[h] = nil
        M.AuraRestyle(h)
    end
end

-- Brings the buttons of a group in step with its settings, now or as soon as the game allows it.
function M.AuraRestyle(h)
    if not h.dirty then return end
    if not M.AurasOpen() then
        if not next(late) then
            ns.Events:Register("PLAYER_REGEN_ENABLED", W, catchUp)
            -- Sent when one of the game's limits for addons starts or ends (fight, boss, dungeon run).
            pcall(ns.Events.Register, ns.Events, "ADDON_RESTRICTION_STATE_CHANGED", W, catchUp)
        end
        late[h] = true
        return
    end
    h.dirty = false
    for _, b in ipairs(h.buttons) do
        if done[b] ~= h.stamp then
            done[b] = h.stamp
            ns.Debug.Guard("Nameplates", style, b, h)
        end
    end
end
function M.AurasWaiting() return next(late) ~= nil end  -- tests
function M._AuraLateReset()  -- tests
    wipe(late)
    ns.Events:UnregisterAll(W)
end
