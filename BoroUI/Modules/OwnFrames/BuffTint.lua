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
    return OF.EntryColor(t, "gold")
end

-- Paint the button's two layers for the frame's setting.
local function paint(h, b)
    local t, f = h.entry, h.frame
    -- Blizzard does not size the buttons (0x0 without this; see Bars.lua).
    b:SetSize(f:GetWidth() or 100, f:GetHeight() or 20)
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

-- Buff or debuff (wish 01.12.2026: "Buff-Färbung auch für Debuffs von mir"). As with the timer
-- bars, a debuff on a friendly frame is matched as "the player's own" (the game rejects the spell
-- filter there); on target, focus and boss the spell counts.
local function candidates(t, key) return OF.BuffCandidates(t, key) end
local function filterOf(t) return t.kind == "debuff" and "HARMFUL" or "HELPFUL" end

local function layoutOf(f)
    local w, h = f:GetWidth() or 100, f:GetHeight() or 20
    return { elementSpacing = 0, lineSpacing = 0, elementWidth = w, elementHeight = h }
end

local function holderOf(f, t)
    if f.buffTint then return f.buffTint end
    local h = CreateFrame("Frame", nil, f)
    h:SetAllPoints(f)
    h:SetFrameLevel(f:GetFrameLevel() + 2)  -- under the dispel colour and the shields (OwnFrames.lua)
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
    c:AddAuraGroup(GROUP, filterOf(t), {
        initializeFrame = function(b) ns.Debug.Guard("BuffTint", build, h, b) end,
        sortMethod = S and (S.Expiration or S.UnitFrameDebuff) or 0,
        candidateFilters = candidates(t, f.key),
        maxFrameCount = 1,
        layout = layoutOf(f),
    })
    f.buffTint = h
    return h
end

-- From the frame layout (out of combat).
function OF.LayoutTint(f)
    local t = cfgOf(f)
    -- What colours: a buff needs its spell. A debuff on the player, pet and group can only be "any
    -- debuff of mine" (the game refuses the spell filter there), so that needs its own switch
    -- (tested 01.12.2026: without a spell the frame coloured anyway, which surprised); on target,
    -- focus and boss the spell counts, or the same switch.
    local friendly = OF.FRIENDLY_FRAMES and OF.FRIENDLY_FRAMES[f.key]
    local want
    if t and t.enabled then
        if t.kind == "debuff" then
            want = t.anyOwn or (not friendly and type(t.spell) == "number")
        else
            want = type(t.spell) == "number"
        end
    end
    local h = f.buffTint
    if not want then
        if h then h:Hide() end
        return
    end
    h = holderOf(f, t)
    if not h then return end
    h.entry = t
    local c = h.container
    pcall(c.SetAuraGroupFilterString, c, GROUP, filterOf(t))
    pcall(c.SetAuraGroupCandidateFilters, c, GROUP, candidates(t, f.key))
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

-- /bm bars: state of the buff bars and buff colours (for testing in the game). Every value is
-- checked with issecretvalue before it is printed as a number.
local function show(v)
    if ns.IsSecret(v) then return "geheim" end
    if v == nil then return "nil" end
    if type(v) == "number" then return ("%.0f"):format(v) end
    return tostring(v)
end

function OF.ReportBuffs(arg)
    local P = ns.Debug.Print
    if arg == "all" or arg == "spell" or arg == "mine" or arg == "off" then
        OF.buffTestMode = arg ~= "off" and arg or nil
        P(("Testmodus: %s"):format(arg == "off" and "aus" or arg))
        if OF.Apply then OF:Apply() end
        return
    end
    local any = false
    for _, u in ipairs(OF.UNITS) do
        local f = OF.GetFrame(u.key)
        if f then
            local parts = {}
            for _, key in ipairs({ "buffbar", "buffbar2", "buffbar3" }) do
                if f.buffbars and f.buffbars[key] then parts[#parts + 1] = { "Zeitleiste " .. OF.BUFFBARS[key], f.buffbars[key] } end
            end
            parts[#parts + 1] = { "Färbung", f.buffTint }
            for _, part in ipairs(parts) do
                local h = part[2]
                if h then
                    any = true
                    local e = h.entry or {}
                    local ids = {}
                    for sid in pairs(OF.SpellSet(e)) do ids[#ids + 1] = tostring(sid) end
                    P(("%s %s: %s/%s, Einheit %s, %sx%s bei %s,%s, IDs %d (%s...)"):format(u.key, part[1],
                        h:IsShown() and "an" or "aus", h:IsVisible() and "sichtbar" or "unsichtbar", tostring(h.unit),
                        show(h:GetWidth()), show(h:GetHeight()), show(h:GetLeft()), show(h:GetTop()), #ids, ids[1] or ""))
                    local c = h.container
                    if c then
                        P(("   Container: %s/%s, %sx%s bei %s,%s, Ebene %s"):format(c:IsShown() and "an" or "aus",
                            c:IsVisible() and "sichtbar" or "unsichtbar", show(c:GetWidth()), show(c:GetHeight()),
                            show(c:GetLeft()), show(c:GetTop()), show(c:GetFrameLevel())))
                    end
                    for i, b in ipairs(h.buttons or {}) do
                        local shown = b:IsShown()
                        if ns.IsSecret(shown) or shown then
                            P(("   Knopf %d: %s, %sx%s bei %s,%s, Alpha %s"):format(i, show(shown),
                                show(b:GetWidth()), show(b:GetHeight()), show(b:GetLeft()), show(b:GetTop()), show(b:GetAlpha())))
                        end
                    end
                end
            end
        end
    end
    if not any then P("Keine Buff-Zeitleiste und keine Buff-Färbung eingerichtet.") end
    if OF.buffTestMode then P(("Testmodus aktiv: %s (/boro bars test off)"):format(OF.buffTestMode)) end
    -- Which of the IDs is on the player now (out of combat the player's own auras are plain).
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID and not InCombatLockdown() then
        local seen = {}
        for _, u in ipairs(OF.UNITS) do
            local f = OF.GetFrame(u.key)
            local list = { f and f.buffTint }
            for _, h in pairs(f and f.buffbars or {}) do list[#list + 1] = h end
            for _, h in ipairs(list) do
                if h and h.entry then
                    for sid in pairs(OF.SpellSet(h.entry)) do
                        if not seen[sid] then
                            seen[sid] = true
                            local a = C_UnitAuras.GetPlayerAuraBySpellID(sid)
                            if a then
                                P(("Auf dir liegt gerade: %s, von dir: %s, hilfreich: %s"):format(OF.SpellLabel(sid),
                                    show(a.isFromPlayerOrPlayerPet), show(a.isHelpful)))
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Element register (Elements.lua): the container follows a new unit on the token in the full update.
OF.Elements:Register({ name = "tint", order = 120, layoutOrder = 60, layout = OF.LayoutTint, update = OF.UpdateTint })

-- /boro perf (Core/Perf.lua): measured while the profiler runs, untouched otherwise.
ns.Perf:Site("Auren", "Buff-Färbung", function() return paint end, function(fn) paint = fn end)
