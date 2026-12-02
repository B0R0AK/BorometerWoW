local _, ns = ...

-- Private auras (wish 01.12.2026): auras the game keeps from addons entirely (in Retail mostly
-- boss mechanics). The game draws them itself into anchors an addon provides
-- (C_UnitAuras.AddPrivateAuraAnchor, also in the Forever client; Blizzard's raid frames use it).
-- BoroUI gives every frame a few such places, a designer element ("Private Auren") with place,
-- icon size and count; on by default for the player and the group, where they matter. Nothing is
-- read: the anchors stay empty until the game puts an aura there. Anchors are made and removed
-- out of combat; a frame whose unit changes (preview) gets new ones.
local OF = ns.OwnFramesModule

local DEFAULT_ON = { player = true, partyself = true, party1 = true, party2 = true, party3 = true, party4 = true }

local function entryOf(o)
    local els = type(o.elements) == "table" and o.elements or nil
    return els and els.private
end

-- Shown: its own entry decides; without one, the player and the group show them.
function OF.PrivateShown(key, o)
    local e = entryOf(o)
    if type(e) == "table" then return e.show ~= false end
    return DEFAULT_ON[key] or OF.IsGroupKey(key)
end

local function clear(h)
    for _, id in ipairs(h.ids) do
        pcall(C_UnitAuras.RemovePrivateAuraAnchor, id)
    end
    wipe(h.ids)
end

local function build(f, o)
    local h = f.privateAuras
    if not h then
        h = CreateFrame("Frame", nil, f)
        h:SetFrameLevel(f:GetFrameLevel() + 27)
        h.slots, h.ids = {}, {}
        f.privateAuras = h
    end
    local e = entryOf(o)
    local value = OF.AuraValue
    local size, max, per = value(e, "private", "size"), value(e, "private", "max"), value(e, "private", "perRow")
    local w, hh = f:GetWidth() or o.width, f:GetHeight() or o.health
    local x, y = OF.AuraDefault("private", w, hh)
    if type(e) == "table" and e.x then x, y = e.x, e.y end
    per = math.max(1, per)
    -- Anchors are only set again when something they are made of changed (performance work
    -- 02.12.2026: every Apply removed and added them on every frame). Out of combat, not hot.
    local sig = ("%s:%s:%s:%s:%s:%s:%s:%s"):format(tostring(f.unit), size, max, per, x, y, w, hh)
    if h.sig == sig and #h.ids > 0 then
        h:Show()
        return
    end
    h.sig = sig
    clear(h)
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
    h:SetSize(per * (size + 2), math.ceil(max / per) * (size + 2))
    h.unit = f.unit
    for i = 1, max do
        local s = h.slots[i]
        if not s then
            s = CreateFrame("Frame", nil, h)
            h.slots[i] = s
        end
        s:SetSize(size, size)
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", h, "TOPLEFT", ((i - 1) % per) * (size + 2), -math.floor((i - 1) / per) * (size + 2))
        s:Show()
        local ok, id = pcall(C_UnitAuras.AddPrivateAuraAnchor, {
            unitToken = f.unit, auraIndex = i, parent = s,
            showCooldownFrame = true, showCountdownNumbers = false,
            iconInfo = { iconWidth = size, iconHeight = size,
                iconAnchor = { point = "CENTER", relativeTo = s, relativePoint = "CENTER", offsetX = 0, offsetY = 0 } },
        })
        if ok and id then h.ids[#h.ids + 1] = id end
    end
    for i = max + 1, #h.slots do h.slots[i]:Hide() end
    h:Show()
end

-- From the frame layout (out of combat).
function OF.LayoutPrivate(f, o)
    if not (C_UnitAuras and C_UnitAuras.AddPrivateAuraAnchor) then return end
    if OF.PrivateShown(f.key, o) then
        ns.Debug.Guard("PrivateAuras", build, f, o)
    elseif f.privateAuras then
        clear(f.privateAuras)
        f.privateAuras.sig = nil
        f.privateAuras:Hide()
    end
end

-- Full update: a new unit on the frame (preview) needs new anchors, out of combat.
function OF.UpdatePrivate(f)
    local h = f.privateAuras
    if h and h:IsShown() and h.unit ~= f.unit and not InCombatLockdown() then
        ns.Debug.Guard("PrivateAuras", build, f, OF.FrameConfig(f.key))
    end
end

-- Element register (Elements.lua): anchors follow a new unit token in the full update.
OF.Elements:Register({ name = "private", order = 140, layoutOrder = 80, layout = OF.LayoutPrivate, update = OF.UpdatePrivate })
