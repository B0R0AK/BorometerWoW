local _, ns = ...

-- Alternative power bar (boss and quest bars): a slim bar under the frame while the unit has
-- one. Switched on per frame in the designer. Values may be secret values (numbers Lua may not
-- read or compare in combat): they go unchanged into the bar.
local OF = ns.OwnFramesModule
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain
local ALT = Enum and Enum.PowerType and Enum.PowerType.Alternate or 10

OF.BAR_ELEMENTS[#OF.BAR_ELEMENTS + 1] = { key = "altpower", label = "Alternative Kraft" }

local function build(f)
    local b = CreateFrame("StatusBar", nil, f)
    b:SetFrameLevel(f:GetFrameLevel() + 3)
    b:SetStatusBarTexture(Theme.bar)
    b:SetStatusBarColor(C.amber[1], C.amber[2], C.amber[3])
    local lane = b:CreateTexture(nil, "BACKGROUND")
    lane:SetAllPoints(b)
    lane:SetColorTexture(C.comb[1], C.comb[2], C.comb[3], 1)
    Theme:Plate(b, { radius = 0, fill = C.pitch, alpha = 0, ring = C.hairStrong, inset = -1 })
    b:Hide()
    f.altpower = b
end

local function layout(f, o, g)
    local b = f.altpower
    local e = type(o.elements) == "table" and o.elements.altpower
    b.wanted = type(e) == "table" and e.show and true or false
    if not b.wanted then b:Hide() return end
    local x, y, w, h = OF.BarDefault("altpower", g.w, g.h)
    if e.x then x, y = e.x, e.y end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
    b:SetSize(e.w or w, e.h or h)
    local tex = ns.Look and ns.Look.BarPath and ns.Look:BarPath(ns.Config:Get("ownframes").barTexture) or Theme.bar
    b:SetStatusBarTexture(tex)
end

-- Shown while the unit has a bar; Blizzard hides some bars from everyone but their owner.
local function update(f)
    local b = f.altpower
    if not b.wanted then return end
    local u = f.unit
    local info = GetUnitPowerBarInfo and GetUnitPowerBarInfo(u)
    local show = info and true or false
    if show and u ~= "player" then
        local hide = plain(info) and info.hideFromOthers
        if not plain(hide) or hide then show = false end
    end
    if show then
        b:SetMinMaxValues(plain(info) and info.minPower or 0, UnitPowerMax(u, ALT))
        b:SetValue(UnitPower(u, ALT))
    end
    b:SetShown(show)
end

-- Power events: only the value, and only while the bar shows.
local function value(f)
    local b = f.altpower
    if b:IsShown() then b:SetValue(UnitPower(f.unit, ALT)) end
end

OF.Elements:Register({ name = "altpower", live = true, order = 115, buildOrder = 45, layoutOrder = 55, build = build,
    layout = layout, update = update, wanted = function(f) return f.altpower.wanted end,
    events = { UNIT_POWER_BAR_SHOW = update, UNIT_POWER_BAR_HIDE = update, UNIT_MAXPOWER = update,
        UNIT_POWER_UPDATE = value } })
