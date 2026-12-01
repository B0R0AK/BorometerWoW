local _, ns = ...

-- The frame takes a colour while a chosen buff is on the unit, designer step 5
-- (docs/vorhaben/2026-12-01-einheitenfenster-designer.md; wish 01.12.2026: "Einfärben des Fensters
-- durch einen spezifischen Buff von mir, jedoch ist Dispell höher. Dispellfarbe > Spez Buff Farbe >
-- Klassenfarbe"). As with the buff timer bar (Bars.lua) a Blizzard AuraContainer of the frame's
-- unit holds exactly that spell (includeSpellIDs, by default only the player's own); its single
-- button exists only while the buff does, and carries the colour:
--   fill  a texture over the health fill (anchored to the bar's fill texture): the health bar
--         shows the buff colour instead of the class colour
--   wash  a faint layer over the whole frame
-- Order by frame levels: health bar (class colour) < buff colour (+3) < texts (+4) < dispel colour
-- (DispelGlow, +5). Borometer reads no aura data. Built and changed out of combat.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color

OF.TINT_MODES = { { "fill", "Lebensbalken" }, { "wash", "Schleier" } }

local GROUP = "bufftint"

local function cfgOf(f)
    local o = OF.FrameConfig(f.key)
    return type(o.bufftint) == "table" and o.bufftint or nil
end

local function colorOf(t)
    return (OF.FIXED and OF.FIXED[t.color or "gold"]) or C.gold
end

-- Paint the button's two layers for the frame's setting.
local function paint(h, b)
    local t, f = h.entry, h.frame
    local col = colorOf(t)
    local fill, wash = b.bmFill, b.bmWash
    fill:ClearAllPoints()
    local ok = pcall(function()
        fill:SetPoint("TOPLEFT", f.health, "TOPLEFT", 0, 0)
        fill:SetPoint("BOTTOMRIGHT", f.health:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
    end)
    local mode = t.mode or "fill"
    if mode == "fill" and ok then
        fill:SetColorTexture(col[1], col[2], col[3], 1)
        fill:Show()
        wash:Hide()
    else
        fill:Hide()
        wash:SetColorTexture(col[1], col[2], col[3], t.alpha or 0.3)
        wash:Show()
    end
end

local function build(h, b)
    if b.bmFill then return end
    b:EnableMouse(false)
    b.bmFill = b:CreateTexture(nil, "ARTWORK")
    b.bmWash = b:CreateTexture(nil, "ARTWORK")
    b.bmWash:SetAllPoints(b)
    h.buttons[#h.buttons + 1] = b
    paint(h, b)
end

local function candidates(t)
    local c = { includeSpellIDs = { [t.spell] = true } }
    if t.mine ~= false then c.isFromPlayerOrPlayerPet = true end
    return c
end

local function layoutOf(f)
    local w, h = f:GetWidth() or 100, f:GetHeight() or 20
    return { elementSpacing = 0, lineSpacing = 0, elementWidth = w, elementHeight = h }
end

local function holderOf(f, t)
    if f.buffTint then return f.buffTint end
    local h = CreateFrame("Frame", nil, f)
    h:SetAllPoints(f)
    h:SetFrameLevel(f:GetFrameLevel() + 3)
    h.buttons, h.entry, h.frame = {}, t, f
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, h, "CustomAuraContainerTemplate")
    if not ok or not c then return nil end
    h.container = c
    c:SetUnit(f.unit)
    h.unit = f.unit
    if c.SetFlowLayoutAnchorPoint then c:SetFlowLayoutAnchorPoint("TOPLEFT") end
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
    local S = AuraContainerSortMethod
    c:AddAuraGroup(GROUP, "HELPFUL", {
        initializeFrame = function(b) ns.Debug.Guard("BuffTint", build, h, b) end,
        sortMethod = S and (S.Expiration or S.UnitFrameDebuff) or 0,
        candidateFilters = candidates(t),
        maxFrameCount = 1,
        layout = layoutOf(f),
    })
    f.buffTint = h
    return h
end

-- From the frame layout (out of combat).
function OF.LayoutTint(f)
    local t = cfgOf(f)
    local want = t and t.enabled and type(t.spell) == "number"
    local h = f.buffTint
    if not want then
        if h then h:Hide() end
        return
    end
    h = holderOf(f, t)
    if not h then return end
    h.entry = t
    local c = h.container
    pcall(c.SetAuraGroupCandidateFilters, c, GROUP, candidates(t))
    pcall(c.SetAuraGroupLayout, c, GROUP, layoutOf(f))
    for _, b in ipairs(h.buttons) do ns.Debug.Guard("BuffTint", paint, h, b) end
    h:Show()
end

-- Full update of the frame (new unit on the token: target, focus; preview).
function OF.UpdateTint(f)
    local h = f.buffTint
    if not (h and h:IsShown()) then return end
    local c = h.container
    if h.unit ~= f.unit and not InCombatLockdown() then
        c:SetUnit(f.unit)
        h.unit = f.unit
    end
    pcall(c.UpdateAllAuras, c)
end
