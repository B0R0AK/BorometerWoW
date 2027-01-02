local ns = BoroUI_NS
local L = ns.L

-- The stage of the unit frame designer: the frame as it looks in the game. It is built and laid out
-- by the same functions as the real one (OF.BuildStage), but it is a plain frame, not a protected
-- one, and stands for no unit: every value on it is a sample.
local OF = ns.OwnFramesModule
local D, CL = OF.Designer, ns.CastLayout
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain
local G = D.Get
local S = { state = "full" }
D.Stage = S

local frames = {}  -- setting key -> its sample frame
local HP, POWER = 12300, 4200
-- State, label, filled part of the health bar.
S.STATES = { { "full", "Voll", 1 }, { "low", "Wenig Leben", 0.18 }, { "aggro", "Aggro", 0.7 }, { "cast", "Zaubert", 1 },
    { "dead", "Tot", 0 }, { "offline", "Offline", 1 } }
-- Only in the preview of the settings page: "sample", at rest (some health is missing, so the empty
-- lane shows too), and "fight", everything at once.
local HEALTH = { sample = 0.8, fight = 0.46 }
for _, st in ipairs(S.STATES) do HEALTH[st[1]] = st[3] end
-- Sample icons of the aura blocks.
local ICONS = {
    debuffs = { "Spell_Shadow_ShadowWordPain", "Spell_Fire_Immolation", "Spell_Nature_CorrosiveBreath", "Spell_Shadow_CurseOfSargeras" },
    buffs = { "Spell_Holy_WordFortitude", "Spell_Nature_Rejuvenation", "Spell_Holy_PowerWordShield", "Spell_Holy_Renew" },
    private = { "Spell_Shadow_DeathCoil", "Spell_Shadow_AntiShadow" },
}
local MAX_ICONS = 60

local function cfg() return ns.Config:Get("ownframes") end
local function short(v)
    v = math.floor(v + 0.5)
    return AbbreviateLargeNumbers and AbbreviateLargeNumbers(v) or tostring(v)
end
local function percent(p) return ("%d\194\160%%"):format(math.floor(p * 100 + 0.5)) end
local function fontString(parent, file, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(file, size, Theme:Flags("OUTLINE"))
    fs:SetTextColor(C.inkHi[1], C.inkHi[2], C.inkHi[3])
    return fs
end

-- The sample frame of the setting shown now, once it was drawn.
function S.Frame() return frames[D.Current()] end
-- Where the design puts a text of the frame ({ x, y }), nil while unknown.
local spots, spotsOf = {}, nil
function S.Spot(key) return spotsOf == D.Current() and spots[key] or nil end

-- The settings page (UnitPreview.lua) draws with the same functions, on its own frames. set:
-- frames, spots, name, state, castAt (where the picture shows a cast bar that stands free; the stage's
-- own: S.castAt). Afterwards the designer has its own window, frames and state back.
local loan
function S.Borrow(key, set, fn, ...)
    local f0, p0, of0, state0 = frames, spots, spotsOf, S.state
    frames, spots, spotsOf, S.state, loan = set.frames, set.spots, key, set.state or "sample", set
    D.With(key, fn, ...)
    frames, spots, spotsOf, S.state, loan = f0, p0, of0, state0, nil
end

-- States ----------------------------------------------------------------------------------------
local NEVER_OFFLINE = { player = true, pet = true, boss = true }
function S.CanBeOffline(key) return not NEVER_OFFLINE[key] end
-- What belongs to combat (debuffs, the cast) is faint in the settings page's calm scenes.
local function combatAlpha() return (not loan or S.state == "fight") and 1 or 0.35 end
-- Can this frame show that state?
function S.Knows(state)
    local key = D.Current()
    if state == "aggro" then
        local f = frames[key]
        return cfg().threat ~= false and ((f and f.threatSelf) or cfg().threatEnemy == true)
    elseif state == "cast" then
        return D.CastFree(key) or D.CastPlace(key, OF.Geometry(key)) ~= nil
    elseif state == "offline" then
        return S.CanBeOffline(key)
    end
    return true
end

-- Only the sample changes; nothing is stored. The same button again: back to full.
function S.Set(state)
    S.state = state ~= S.state and S.Knows(state) and state or "full"
    D.redraw()
end

-- Texts -----------------------------------------------------------------------------------------
-- slant: the design "Plakat" shows one large number, the percentage without its sign.
local function healthText(mode, hp, slant)
    if slant and mode ~= "value" then return ("%d"):format(math.floor(hp * 100 + 0.5)) end
    if mode == "percent" then return percent(hp) end
    if mode == "value" then return short(HP * hp) end
    if mode == "both" then return ("%s · %s"):format(short(HP * hp), percent(hp)) end
    return ""
end

local function nameText(key)
    if loan then return loan.name end
    local n = key == "player" and UnitName("player")
    return plain(n) and n or L("Name")
end
local function levelText()
    local n = UnitLevel("player")
    return plain(n) and tostring(n) or "60"
end

-- What a text of the frame says at full health (the designer measures its box with it).
function S.Text(key)
    local cur = D.Current()
    if key == "name" then return nameText(cur) end
    if key == "level" then return OF.StyleFor(cur).slant and OF.Slant.LevelLine("player", OF.Geometry(cur)) or levelText() end
    if key == "power" then return short(POWER) end
    return healthText(OF.FrameConfig(cur).text or cfg().text, 1, OF.StyleFor(cur).slant)
end

local function slotText(content, hp)
    if hp < 1 then
        if content == "hp_value" then return short(HP * hp) end
        if content == "hp_percent" then return percent(hp) end
        if content == "hp_missing" then return "-" .. short(HP * (1 - hp)) end
        if content == "hp_both" then return healthText("both", hp) end
    end
    return OF.TextSample(content)
end

-- Bars and colours --------------------------------------------------------------------------------
-- Colour mode "gradient": red, amber, green over the health.
local function ramp(p)
    local a, b, k = C.neg, C.amber, p * 2
    if p > 0.5 then a, b, k = C.amber, C.pos, p * 2 - 1 end
    return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
end

local function healthColor(key, hp)
    if S.state == "offline" then return Theme.seriesRest end
    local mode = OF.FrameColorMode(key)
    if mode == "gradient" then return ramp(hp) end
    -- A boss is hostile and has no class.
    if key == "boss" and mode ~= "fixed" then return C.neg end
    return OF._healthColor("player", key)
end

local function fill(bar, value, c)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(value)
    if c then bar:SetStatusBarColor(c[1], c[2], c[3]) end
end

local function paintThreat(f)
    local on, edge, c = S.state == "aggro" or S.state == "fight" and S.Knows("aggro"), f.threatEdge, f.threatColor
    if on then
        c[1], c[2], c[3] = 1, 0, 0
        if GetThreatStatusColor then c[1], c[2], c[3] = GetThreatStatusColor(3) end
        for _, p in ipairs(edge.plates) do p:SetRing(c) end
    end
    f.threatLast = on and 3 or nil
    -- Design "Rund": the portrait's ring takes the colour, else the square edge.
    local round = OF.RoundThreat(f, on and c or nil)
    edge:SetShown(on and not round)
    OF.SetPulse(edge, on and not round and cfg().threatPulse ~= false)
end

local function paintFrame(f)
    local o, hp = OF.FrameConfig(f.key), HEALTH[S.state]
    fill(f.health, hp, healthColor(f.key, hp))
    for _, b in ipairs({ f.absorb, f.overAbsorb, f.myHeal, f.otherHeal, f.healAbsorb }) do fill(b, 0) end
    f.name:SetText(nameText(f.key))
    f.level:SetText(f.slant and S.Text("level") or levelText())
    local status = S.state == "offline" and "Offline" or S.state == "dead" and cfg().statusText ~= false and "Tot"
    f.hpText:SetText(status and L(status) or healthText(f.textMode, hp, f.slant))
    OF.WordSize(f, status)
    if f.lowInk then
        local c = hp <= OF.Slant.LOW and C.neg or C.text
        f.hpText:SetTextColor(c[1], c[2], c[3])
    end
    for key, fs in pairs(f.texts) do
        local e = G.entry(key)
        if e and e.content then fs:SetText(slotText(e.content, hp)) end
    end
    if f.power then
        fill(f.power, S.state == "dead" and 0 or 0.8, OF.PowerBarColor("player", f.key))
        f.powerText:SetText(short(POWER))
    end
    if f.portrait:IsShown() and SetPortraitTexture then SetPortraitTexture(f.portrait, "player") end
    OF.UpdateIcons(f)
    paintThreat(f)
    f:SetAlpha(S.state == "offline" and OF.FAR_ALPHA or 1)
end

-- Added bars ----------------------------------------------------------------------------------------
local MANA = Theme.power.MANA
local function paintBar(f, key)
    local b, e = f.sampleBars[key], G.entry(key)
    if not (e and G.shown(key)) then
        if b then b:Hide() end
        return
    end
    if not b then
        b = CreateFrame("StatusBar", nil, f)
        b.lane = b:CreateTexture(nil, "BACKGROUND")
        b.lane:SetAllPoints()
        b.lane:SetColorTexture(C.comb[1], C.comb[2], C.comb[3], 1)
        b.groove = ns.Look.Groove(b)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.icon:SetTexture("Interface\\Icons\\" .. ICONS.buffs[3])
        b.name, b.time = fontString(b, Theme.bodyBold, 10), fontString(b, Theme.display, 10)
        b.time:SetText("8")
        f.sampleBars[key] = b
    end
    local x, y = G.place(key)
    local w, h = G.barSize(key)
    local timer = OF.BUFFBARS[key] ~= nil
    local iconW = timer and e.icon ~= false and h + 1 or 0
    b:SetStatusBarTexture(timer and Theme.bar or ns.Look:BarFile(f, cfg().barTexture, h))
    b.groove:SetShown(not timer)
    b:SetFrameLevel(f:GetFrameLevel() + 3)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", f, "TOPLEFT", x + iconW, y)
    b:SetSize(math.max(1, w - iconW), h)
    fill(b, 0.65, timer and OF.EntryColor(e, "frost") or e.ptype == "class" and C.gold or MANA)
    b.icon:SetShown(iconW > 0)
    b.icon:ClearAllPoints()
    b.icon:SetPoint("TOPRIGHT", b, "TOPLEFT", -1, 0)
    b.icon:SetSize(h, h)
    local size = math.max(8, math.min(14, h - 2))
    b.name:SetFont(Theme.bodyBold, size, Theme:Flags("OUTLINE"))
    b.time:SetFont(Theme.display, size, Theme:Flags("OUTLINE"))
    b.name:SetShown(timer and e.name ~= false)
    b.time:SetShown(timer and e.time ~= false)
    b.name:SetPoint("LEFT", 4, 0)
    b.name:SetText(e.spell and (OF.SpellLabel(e.spell):gsub(" %(%d+%)$", "")) or L(G.label(key)))
    b.time:ClearAllPoints()
    b.time:SetPoint(b.name:IsShown() and "RIGHT" or "CENTER", b.name:IsShown() and -4 or 0, 0)
    b:Show()
end

-- Aura blocks: icons in their real size and order ---------------------------------------------------
local function tile(f, i)
    local t = f.tiles[i]
    if t then return t end
    t = CreateFrame("Frame", nil, f)
    t:SetFrameLevel(f:GetFrameLevel() + 26)
    t.plate = Theme:Plate(t, { fill = C.pitch, ring = C.hairStrong, inset = -1 })
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetPoint("TOPLEFT", 1, -1)
    t.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    t.count, t.time = fontString(t, Theme.display, 10), fontString(t, Theme.body, 9)
    t.count:SetPoint("BOTTOMRIGHT", -1, 1)
    t.time:SetPoint("CENTER")
    t.count:SetText("3")
    f.tiles[i] = t
    return t
end
-- Size and shape of an icon; Blizzard's own rows and private auras stay square.
local function shape(t, size, own)
    local SI, slant = ns.SlantIcon, own and cfg().auraShape == "slant" or false
    t:SetSize(size, size)
    SI.Apply(t, t, size, slant, C.ridge, true)
    t.count:SetPoint("BOTTOMRIGHT", -1 + (slant and SI.Shift("BOTTOMRIGHT", size) or 0), 1)
    return slant and Theme.display or Theme.body  -- the face of the time
end

-- The row of Blizzard's auras under target and focus: x, y, width, icon size. Nil when it is off or
-- when a block of the designer takes over.
local ROW, ROW_GAP = 6, 3
function S.BlizzardAuras(key, g)
    local o = cfg().auras
    if not (key == "target" or key == "focus") or not o[key] then return nil end
    for _, el in ipairs(OF.AURA_ELEMENTS) do
        if G.entry(el.key) and G.shown(el.key) then return nil end
    end
    -- Under the cast bar when that hangs under the frame.
    local x, cy, _, ch = D.CastPlace(key, g)
    local y = x and CL.Place(key).side == "below" and cy - ch or -g.h
    local size = o.size or 21
    return 0, y - 3, ROW * (size + ROW_GAP) - ROW_GAP, size
end
local function paintBlizzardAuras(f, g, n)
    local x, y, _, size = S.BlizzardAuras(f.key, g)
    if not x then return n end
    for i = 0, ROW - 1 do
        n = n + 1
        local t, art = tile(f, n), i < 3 and ICONS.buffs or ICONS.debuffs
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f, "TOPLEFT", x + i * (size + ROW_GAP), y)
        shape(t, size)
        t.icon:SetTexture("Interface\\Icons\\" .. art[i % 3 + 1])
        t.count:Hide()
        t.time:Hide()
        t:SetAlpha(i < 3 and 1 or combatAlpha())
        t:Show()
    end
    return n
end

-- Draws one block; n icons are used so far. Returns the new count.
local function paintAuras(f, key, n)
    if not (G.present(key) and G.shown(key)) then return n end
    local e = G.entry(key)
    local size, per = OF.AuraValue(e, key, "size"), math.max(1, OF.AuraValue(e, key, "perRow"))
    local gap = key == "private" and 2 or OF.AuraValue(e, key, "spacing") or 2
    local x, y = G.place(key)
    local wide, _, high = OF.AuraBlock(e, key)
    local left, up = e and e.grow == "left", e and e.growY == "up"
    local step, art = size + gap, ICONS[key]
    for i = 0, math.min(OF.AuraValue(e, key, "max"), MAX_ICONS) - 1 do
        n = n + 1
        local t, col, row = tile(f, n), i % per, math.floor(i / per)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f, "TOPLEFT", x + (left and wide - size - col * step or col * step),
            y + (up and size - high + row * step or -row * step))
        local face = shape(t, size, key ~= "private")
        t.icon:SetTexture("Interface\\Icons\\" .. art[i % #art + 1])
        t.count:SetFont(Theme.display, math.max(8, math.floor(size * 0.5)), Theme:Flags("OUTLINE"))
        t.count:SetShown(i == 0 and key ~= "private" and not (e and e.count == false))
        t.time:SetFont(face, math.max(7, math.floor(size * 0.42)), Theme:Flags("OUTLINE"))
        t.time:SetText(tostring(6 + i * 3))
        t.time:SetShown(key ~= "private" and OF.AuraValue(e, key, "time") and true or false)
        t:SetAlpha(key == "buffs" and 1 or combatAlpha())
        t:Show()
    end
    return n
end

-- The cast bar at its place, filled only in the state "Zaubert" ---------------------------------------
local function paintCast(f, g)
    local key = CL.Norm(f.key)
    local x, y, w, h = D.CastPlace(f.key, g)
    local at = S.castAt
    if loan then at = loan.castAt end
    if at then x, y, w, h = unpack(at) end
    local on = x ~= nil and (S.state == "cast" or loan ~= nil)
    if f.sampleCast then f.sampleCast:SetShown(on) end
    -- "Plakat" in the frame: the spell stands where the name stands.
    f.name:SetAlpha(on and f.slant and CL.Place(key).mode ~= "free" and CL.Place(key).side == "veil" and 0 or 1)
    f.level:SetAlpha(f.slant and f.slantAt.stack and f.name:GetAlpha() or 1)
    if not on then return end
    local c = f.sampleCast
    if not c then
        c = CL.BuildParts(CreateFrame("Frame", nil, f))
        f.sampleCast = c
    end
    local lay = CL.Layout(key)
    local p = CL.Place(key)
    local veil = p.mode ~= "free" and p.side == "veil"
    -- "Lichtkante": the cast runs over the health bar itself.
    if veil then x, y, w, h = g.barX, g.barY, g.barW, g.health end
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
    c:SetSize(w, h)
    if veil then
        -- Room for the part under the portrait ring and for the round end.
        local ring, tip = g.under or 0, g.round and math.floor(h * 0.3) or 0
        CL.ApplyVeil(c, lay, w, h, g.mirror and tip or ring, g.mirror and ring or tip, CL.Mirror(key))
    else
        CL.Apply(c, lay, w, key == "player", CL.Mirror(key))
    end
    c.icon:SetTexture("Interface\\Icons\\Spell_Frost_FrostBolt02")
    c.name:SetText(L("Zaubername"))
    c.time:SetText("1.4")
    fill(c.bar, 0.6)
    local col = CL.Color("cast")
    c.bar:GetStatusBarTexture():SetVertexColor(col[1], col[2], col[3], veil and CL.VEIL_ALPHA or 1)
    c.spark:SetShown(c.spark.on)
    c:SetAlpha(combatAlpha())
end

-- Measures where the design puts the texts. A text aligned to the right or the middle fills only a
-- part of its field: the place is that of the letters.
local function measure(f)
    wipe(spots)
    spotsOf = f.key
    local g = OF.Geometry(f.key)
    for key, fs in pairs(OF.TextElements(f)) do
        fs:SetText(S.Text(key))
        local fl, ft, l, r, t = f:GetLeft(), f:GetTop(), fs:GetLeft(), fs:GetRight(), fs:GetTop()
        local w, h = fs:GetStringWidth(), fs:GetStringHeight()
        if fs:IsShown() and fl and ft and l and r and t and w and h then
            local side = fs:GetJustifyH()
            if side == "RIGHT" then l = r - w elseif side == "CENTER" then l = (l + r - w) / 2 end
            local y = t - ft
            -- Design "Rund": the name stands 3 above the health bar.
            if key == "name" and g.round then y = g.barY + 3 + h end
            spots[key] = { math.floor(l - fl + 0.5), math.floor(y + 0.5), w, h }
        end
    end
end

-- Drawing ---------------------------------------------------------------------------------------------
-- Lays the frame of the current setting out, so its texts can be measured.
function S.Layout(preview)
    local key = D.Current()
    if not S.Knows(S.state) then S.state = "full" end
    for k, f in pairs(frames) do f:SetShown(k == key) end
    local f = frames[key]
    if not f then
        f = OF.BuildStage(key, preview)
        f:SetPoint("TOPLEFT", preview, "TOPLEFT", 0, 0)
        f.sampleBars, f.tiles = {}, {}
        frames[key] = f
    end
    OF.LayoutStage(f)
    measure(f)
end

function S.Draw(g, scale)
    local f = S.Frame()
    if math.abs(f:GetScale() - scale) > 0.001 then
        f:SetScale(scale)
        OF.LayoutStage(f)  -- the round pictures are picked by their size on the screen
    end
    paintFrame(f)
    for _, b in ipairs(OF.BAR_ELEMENTS) do ns.Debug.Guard("Designer", paintBar, f, b.key) end
    local n = 0
    for _, key in ipairs({ "debuffs", "buffs", "private" }) do n = paintAuras(f, key, n) end
    n = paintBlizzardAuras(f, g, n)
    for i = n + 1, #f.tiles do f.tiles[i]:Hide() end
    ns.Debug.Guard("Designer", paintCast, f, g)
end
