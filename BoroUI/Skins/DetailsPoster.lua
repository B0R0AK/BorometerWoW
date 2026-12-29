local _, ns = ...

-- Details skin "BoroUI Plakat": large golden numbers, names in capitals (a font whose small letters
-- are capitals), no box. Only data for Details' skin interface, laid over the look of Details.lua.
local D, Theme = ns.DetailsSkin, ns.Theme
local C = Theme.color
D.POSTER_LOOK = 1

local function rgba(c, a) return { c[1], c[2], c[3], a or c[4] or 1 } end

function D.PosterLook(p)
    -- The head: no plate, a small title in capitals.
    p.titlebar_texture_color = rgba(C.pitch, 0)
    local head = p.attribute_text or {}
    p.attribute_text = head
    head.text_face, head.text_size, head.text_color, head.shadow = D.FONT_CAPS, 12, rgba(C.dim), true
    p.fullborder_shown, p.rowareaborder_shown = false, false

    local row = p.row_info or {}
    p.row_info = row
    row.height, row.space = 24, { between = 2, left = 0, right = 0 }
    row.no_icon = true
    -- Class colours under a dark veil: names and numbers stay readable. The veil also lies on the empty
    -- lane, so the lane itself is thinner; together they cover about two thirds.
    row.texture_class_colors, row.texture_background_class_color = true, false
    row.overlay_color = rgba(C.pitch, 0.42)
    row.fixed_texture_background_color = rgba(C.pitch, 0.42)
    -- Text 1 is the name, 2 to 4 the numbers; in Details' simple format all numbers stand in 4.
    for i, text in ipairs(row.texts or {}) do
        local name = i == 1
        text.font = { face = name and Theme.caps or Theme.display, size = name and 13 or 18,
            outline = name and "OUTLINE" or "THICKOUTLINE" }
        text.color = { byClass = false, fixed = rgba(name and C.text or C.gold) }
        text.shadow = { color = { 0, 0, 0, 0.9 }, offset = { 1, -1 } }
        if name then text.anchor.x = 8 end  -- clear of a slanted end
    end
end

-- The player's own row in gold: Details' own setting "Use Different Color for You". It counts for every
-- window of the Details profile in use, so only the player's click changes it. Details has no function
-- for it: its options write the same two fields.
local function own() return Details and type(Details.class_colors) == "table" and Details.class_colors.SELF end
function D.SelfGold()
    local c = own()
    if not c or Details.use_self_color ~= true then return false end
    for i = 1, 3 do if math.abs(c[i] - C.gold[i]) > 0.002 then return false end end
    return true
end
function D.SetSelfGold(on)
    local c = own()
    if not c then return ns.Debug.Print(ns.L("Details ist nicht geladen.")) end
    local o = ns.Config:Get("detailsskin")
    if on then
        o.selfBefore = o.selfBefore or { c[1], c[2], c[3], on = Details.use_self_color == true }
        c[1], c[2], c[3] = C.gold[1], C.gold[2], C.gold[3]
        Details.use_self_color = true
    else
        local b = o.selfBefore
        o.selfBefore = nil
        if b then c[1], c[2], c[3] = b[1], b[2], b[3] end
        Details.use_self_color = b and b.on or false
    end
    if type(Details.RefreshMainWindow) == "function" then pcall(Details.RefreshMainWindow, Details, -1, true) end
end
