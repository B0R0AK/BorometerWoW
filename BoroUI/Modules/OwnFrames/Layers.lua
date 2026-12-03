local _, ns = ...

-- Layers of texts and symbols. They all live on one frame, where a text always draws over a
-- texture; a layer other than the standard one moves the element to a frame of its own level.
local OF = ns.OwnFramesModule

local Y = {}
OF.Layers = Y

Y.MIN, Y.MAX, Y.STANDARD = 1, 5, 2
-- Frame level above the unit frame: 1 under the texts (24), 3..5 over auras (26, 27).
Y.LEVEL = { 23, false, 28, 29, 30 }
Y.NAMES = { "Hinten", "Standard", "Vorne", "Vorne +1", "Vorne +2" }

local home = setmetatable({}, { __mode = "k" })  -- region -> the parent it was built on

local function holder(f, n)
    f.layers = f.layers or {}
    local h = f.layers[n]
    if not h then
        h = CreateFrame("Frame", nil, f)
        h:SetAllPoints(f)
        f.layers[n] = h
    end
    h:SetFrameLevel(f:GetFrameLevel() + Y.LEVEL[n])
    return h
end

-- The layer of an element entry (1..5).
function Y.Of(e)
    local n = type(e) == "table" and tonumber(e.layer) or Y.STANDARD
    if n < Y.MIN or n > Y.MAX then n = Y.STANDARD end
    return math.floor(n)
end

local function move(f, region, n)
    if not region then return end
    local was = home[region]
    if n == Y.STANDARD then
        -- Never moved: nothing to do.
        if was and region:GetParent() ~= was then region:SetParent(was) end
        return
    end
    if not was then home[region] = region:GetParent() end
    local h = holder(f, n)
    if region:GetParent() ~= h then region:SetParent(h) end
end

-- Out of combat only (called from the frame's layout).
function Y.Layout(f, o)
    local els = type(o.elements) == "table" and o.elements or nil
    local function at(key) return Y.Of(els and els[key]) end
    move(f, f.name, at("name"))
    move(f, f.hpText, at("health"))
    move(f, f.level, at("level"))
    move(f, f.powerText, at("power"))
    if f.texts then
        for key, fs in pairs(f.texts) do move(f, fs, at(key)) end
    end
    if f.icons then
        for key, t in pairs(f.icons) do
            local n = at(key)
            move(f, t, n)
            move(f, f.iconLetters and f.iconLetters[key], n)
        end
    end
end

OF.Elements:Register({ name = "layers", order = 180, layoutOrder = 110, layout = Y.Layout })
