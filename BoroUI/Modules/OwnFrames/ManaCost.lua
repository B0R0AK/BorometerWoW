local _, ns = ...

-- Mana cost preview, like Blizzard's player frame: while the player casts, the end of the power
-- fill lights up as far as the spell will cost. The cost goes unchanged into a bar that fills
-- backwards from the end of the power fill, so a secret value (a number Lua may not read in
-- combat) needs no arithmetic.
local OF = ns.OwnFramesModule
local C = ns.Theme.color
local plain = ns.IsPlain

local function cfg() return ns.Config:Get("ownframes") end

local function build(f)
    if f.key ~= "player" or not f.power then return end
    local b = CreateFrame("StatusBar", nil, f.power)
    b:SetStatusBarTexture(ns.Theme.bar)
    b:SetStatusBarColor(C.lite[1], C.lite[2], C.lite[3], 0.45)
    b:SetReverseFill(true)
    b:SetPoint("TOPRIGHT", f.power:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    b:SetFrameLevel(f.power:GetFrameLevel() + 1)
    b:Hide()
    f.manaCost = b
end

-- As large as the power bar; fixed numbers, the bar's own size is never read back.
local function layout(f, o, g)
    if f.manaCost then f.manaCost:SetSize(g.powerW, math.max(1, g.power)) end
end

-- Cost of a spell in the power the main bar shows, or nil.
local function costOf(spellID)
    if not (plain(spellID) and spellID and C_Spell and C_Spell.GetSpellPowerCost) then return nil end
    local list = C_Spell.GetSpellPowerCost(spellID)
    local pt = UnitPowerType("player")
    if not (plain(list) and type(list) == "table" and plain(pt)) then return nil end
    for _, c in ipairs(list) do
        if plain(c) and plain(c.type) and c.type == pt then return c.cost end
    end
end

-- Start, stop, fail, success, interrupt: shown while a cast with a cost runs (an instant spell
-- during a cast leaves the preview of the running cast).
local function refresh(f)
    local b = f.manaCost
    if not b then return end
    local cost = f.unit == "player" and f.showsPower and cfg().manaCost ~= false
        and costOf((select(9, UnitCastingInfo("player"))))
    if not cost then b:Hide() return end
    b:SetMinMaxValues(0, UnitPowerMax("player"))
    b:SetValue(cost)
    b:Show()
end

OF.Elements:Register({ name = "manaCost", order = 65, buildOrder = 46, layoutOrder = 56, build = build,
    layout = layout, update = refresh,
    wanted = function(f) return f.manaCost ~= nil and cfg().manaCost ~= false end,
    events = { UNIT_SPELLCAST_START = refresh, UNIT_SPELLCAST_STOP = refresh, UNIT_SPELLCAST_FAILED = refresh,
        UNIT_SPELLCAST_SUCCEEDED = refresh, UNIT_SPELLCAST_INTERRUPTED = refresh } })
