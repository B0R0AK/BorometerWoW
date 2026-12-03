local _, ns = ...

-- ForeverDungeonJournal: quiets the art under its pages and maps its inks.
-- Idempotent, runs on every paint. Hookless: its tables are read, never written.
local Skin = ns.Skin
local C = ns.Theme.color
local CS = ns.CharacterSkin

local P = {}
ns.ForeverJournalPaper = P

local WALL = { "homeParchment", "contentParchment", "headerParchment", "leftParchment", "rightParchment",
    "questLeftParchment", "questRightParchment", "questParchment", "dungeonBackgroundArt", "atmosphere", "mistTop" }
local PIECES = { "Center", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "TopLeftCorner", "TopRightCorner",
    "BottomLeftCorner", "BottomRightCorner" }
local STATES = { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }
local scratch = {}

local function texture(r)
    return CS.IsTexture(r) and not (type(r.IsForbidden) == "function" and r:IsForbidden())
end
local function piece(f, r)
    for _, key in ipairs(PIECES) do
        if f[key] == r then return true end
    end
    return false
end
local function plain(a, b, c) return ns.IsPlain(a) and ns.IsPlain(b) and ns.IsPlain(c) end

-- Hides a frame's background art. Returns true when it carried any.
function P.Quiet(f, mine)
    if type(f.GetRegions) ~= "function" then return false end
    local count = Skin.Collect(scratch, f:GetRegions())
    local paper = false
    for i = 1, count do
        local r = scratch[i]
        if texture(r) and not mine[r] and type(r.GetDrawLayer) == "function" and not piece(f, r) then
            local layer, sub = r:GetDrawLayer()
            if layer == "BACKGROUND" then
                local w, h = r:GetSize()
                if (type(sub) == "number" and sub < 0) or (plain(w, h, 0) and w >= 64 and h >= 64) then
                    r:SetAlpha(0)
                    paper = true
                end
            end
        end
    end
    if not paper then return false end
    for i = 1, count do
        local r = scratch[i]
        if texture(r) and not mine[r] and type(r.GetDrawLayer) == "function" and r:GetDrawLayer() == "OVERLAY" then
            local w, h = r:GetSize()
            if plain(w, h, 0) then
                local thin, long = math.min(w, h), math.max(w, h)
                if thin > 2.5 and thin <= 4 and long > 40 then r:SetAlpha(0) end
            end
        end
    end
    return true
end

-- The same by the names of 1.8.3, for art this client reports no layer or size for.
function P.Named(win)
    for _, key in ipairs(WALL) do
        local t = win[key]
        if texture(t) then t:SetAlpha(0) end
    end
    local edges = win.questInsetEdges
    if type(edges) == "table" and type(edges.IsObjectType) ~= "function" then
        for i = 1, 8 do
            if texture(edges[i]) then edges[i]:SetAlpha(0) end
        end
    end
end

local function ink(r, c) r:SetTextColor(c[1], c[2], c[3], 1) end
local function warm(r, g, b) return r >= 0.9 and g >= 0.7 and g <= 0.95 and b <= 0.5 end

-- The ink for one of the addon's texts: gold stays on numbers, state colours stay.
function P.Ink(r, text, tile, onButton)
    local cr, cg, cb = r:GetTextColor()
    if not plain(cr, cg, cb) then return end
    if type(text) == "string" and r:GetFont() then
        local hex, inner = text:match("^|c%x%x(%x%x%x%x%x%x)([^|]*)|r$")
        if hex and inner ~= "" and warm(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
            tonumber(hex:sub(5, 6), 16) / 255) then
            r:SetText(inner)
            return ink(r, C.text)
        end
    end
    local digits = type(text) == "string" and text:find("%d") ~= nil
    local top = math.max(cr, cg, cb)
    if (tile and digits) or (digits and text:find("^[%d%.,%s]+XP%s*$")) then
        ink(r, C.gold)
    elseif top < 0.2 then
        ink(r, C.text)
    elseif top < 0.45 then
        ink(r, C.dim)
    elseif (warm(cr, cg, cb) and not digits) or (not onButton and math.min(cr, cg, cb) >= 0.99) then
        ink(r, C.text)
    end
end

-- A classic scroll bar's arrow buttons: art invisible, the buttons keep working.
function P.Arrow(b)
    if not CS.Free(b) or (type(b.IsForbidden) == "function" and b:IsForbidden()) then return end
    for _, get in ipairs(STATES) do
        local t = type(b[get]) == "function" and b[get](b)
        if texture(t) then t:SetAlpha(0) end
    end
end

-- A fill that only says "can be shared" (green) is no choice: such a button stays quiet.
function P.Green(r, g, b)
    return g > r * 2 and g > b * 2
end
