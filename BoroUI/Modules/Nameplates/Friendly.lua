local _, ns = ...

-- The name of a friendly or neutral unit that shows no bar on its nameplate (the small frame over a
-- unit): its font, size, colour, text edge and height, and a small second line with a player's guild.
local M = ns.Nameplates
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain

M.FRIEND_FONTS = { { "body", "Text" }, { "caps", "Großbuchstaben" }, { "display", "Anzeige" } }
M.FRIEND_COLORS = { { "class", "Klassenfarbe" }, { "reaction", "Reaktionsfarbe" }, { "white", "Weiß" } }
local FILE = { body = Theme.bodyBold, caps = Theme.caps, display = Theme.display }

-- Font and place of the name that stands alone, in the middle over the unit.
function M.FriendLook(f, d)
    local o = M.Config()
    local look, p = o.friendly, d.parts.name
    M.Font(f.name, FILE[look.font] or Theme.bodyBold, look.size, C.text, look.edge)
    local free = p.point ~= nil  -- its x and y count from a corner of the bar, which is not there
    f.name:SetPoint("BOTTOM", f, "BOTTOM", free and 0 or p.x or 0, (free and 0 or p.y or 0) + (look.y or 0))
    f.name:SetWidth(math.max(d.width, o.maxWidth) * 1.2)
    f.name:SetJustifyH("CENTER")
    M.Font(f.sub, Theme.body, math.max(7, look.size - 3), C.inkSoft, look.edge)
    f.sub:ClearAllPoints()
    f.sub:SetPoint("TOP", f.name, "BOTTOM", 0, -1)
end

-- The colour of that name. tone: the unit's reaction colour; class: a player's class colour or nil.
function M.FriendInk(tone, class)
    local want = M.Config().friendly.color
    if want == "white" then return C.inkHi end
    return want == "class" and class or tone
end

-- The second line under the name; nil hides it. Only ever a text Lua may read.
function M.PaintSub(f, text)
    local on = text ~= nil and f.nameOnly and M.Design().parts.name.show
    f.sub:SetShown(on and true or false)
    if on then f.sub:SetFormattedText("<%s>", text) end
end

-- A player's guild, if the setting asks for it and the game tells it in plain text.
function M.Guild(unit)
    if not M.Config().friendly.guild or not GetGuildInfo then return nil end
    local guild = GetGuildInfo(unit)
    if plain(guild) and type(guild) == "string" and guild ~= "" then return guild end
end

-- What an NPC is ("Tailoring Supplies", "Innkeeper"): the line under its name in the tooltip (the
-- info box at the mouse). Not in instances (dungeons, raids) and not while the game hides who the
-- unit is; the line with the level is no title.
function M.NpcTitle(unit)
    local api = rawget(_G, "C_TooltipInfo")
    if not M.Config().friendly.title or not (api and api.GetUnit) then return nil end
    local inside = IsInInstance()
    if not plain(inside) or inside == true then return nil end
    local hides = C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret
    if hides then
        local hidden = hides(unit)
        if not (plain(hidden) and hidden == false) then return nil end
    end
    local ok, data = pcall(api.GetUnit, unit)
    local lines = ok and plain(data) and type(data) == "table" and data.lines
    local line = plain(lines) and type(lines) == "table" and lines[2]
    local text = plain(line) and type(line) == "table" and line.leftText
    if not (plain(text) and type(text) == "string") or text == "" then return nil end
    local level = rawget(_G, "LEVEL") or "Level"
    if text:sub(1, #level) == level or text:find("^%d") then return nil end
    return text
end
