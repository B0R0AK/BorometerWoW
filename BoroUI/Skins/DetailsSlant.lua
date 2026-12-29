local _, ns = ...

-- Trial, off by default: the bars of the Details skin "BoroUI Plakat" are cut at a slant. Details' skins
-- know no bar shape, so masks of ours (pictures whose alpha cuts another texture) lie on its rows.
-- No hook, no field in Details' tables: Details' own events say when a row is new or an option changed.
local D = ns.DetailsSkin
local S = {}
ns.DetailsSlant = S
local EVENTS = { "DETAILS_INSTANCE_NEWROW", "DETAILS_INSTANCE_OPEN", "DETAILS_OPTIONS_MODIFIED", "DETAILS_PROFILE_APPLYED" }

local function on() return ns.Config:Get("detailsskin").slant == true end
-- row -> its masks (Slant.Kit), its window, and the height they are cut for (nil: not cut)
local rows = setmetatable({}, { __mode = "k" })
S._rows = rows

local function paint(row, w)
    local c, Slant = rows[row], ns.OwnFramesModule.Slant
    if not on() or D.DesignOf(w) ~= "poster" then
        if c and c.h then
            c.h = nil
            Slant.Undo(c.kit)
        end
        return
    end
    -- lane, fill and veil are Details' own textures; the fill is the picture of its status bar.
    local bar, lane, fill, veil = row.statusbar, row.background, row.textura, row.overlayTexture
    if not (bar and lane and fill and veil) then return end  -- another version of Details
    local h = type(w.row_info) == "table" and w.row_info.height or 24
    if not c then
        c = { kit = Slant.Kit(row), w = w }
        rows[row] = c
    end
    if c.h == h then return end
    c.h = h
    -- The masks hang on the bar, never on the fill's moving end: that end stays straight.
    local ends = { Slant.Ends(c.kit, "bar", bar, h) }
    Slant.Cut(c.kit, { [lane] = { Slant.Ends(c.kit, "lane", row, h) }, [fill] = ends, [veil] = ends })
end
local function safe(row, w) ns.Debug.Guard("Skin:DetailsSlant", paint, row, w) end

function S.Refresh()
    for row, c in pairs(rows) do safe(row, c.w) end
    if not on() then return end
    for _, w in ipairs(D.Windows()) do
        local ok, list
        if type(w.GetAllLines) == "function" then ok, list = pcall(w.GetAllLines, w) end
        for _, row in ipairs(ok and type(list) == "table" and list or {}) do safe(row, w) end
    end
end

local function heard(event, w, row)
    if event == "DETAILS_INSTANCE_NEWROW" and w and row then safe(row, w) else S.Refresh() end
end

-- Follows the switch: listens to Details only while it is on; off takes every mask away.
local listener, listening
function S.Apply()
    if Details and on() ~= (listening or false) and (listener or type(Details.CreateEventListener) == "function") then
        listener, listening = listener or Details:CreateEventListener(), on()
        for _, e in ipairs(EVENTS) do
            if listening then listener:RegisterEvent(e, heard) else listener:UnregisterEvent(e) end
        end
    end
    S.Refresh()
end
