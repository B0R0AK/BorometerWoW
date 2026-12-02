local _, ns = ...

-- BoroUI's colours for ForeverWisp, through ForeverWisp's own theme system (wish 02.12.2026:
-- "das Guide-Fenster von ForeverWisp redesignen"). Read from the CurseForge package 1.22.1
-- (structure and formats only, nothing taken over):
--   * every surface and text of ForeverWisp is painted from one token table (Theme.lua) and
--     painted again on a theme change, on hover and on every render; rows are pooled. Following
--     that from outside needs hooks (the old skin hooked SetColorTexture of all textures);
--   * its "custom theme" is 22 colours as a short text (CustomThemes.lua:29-49):
--     "1:<name as hex bytes>:<base theme>:<22 colours RRGGBB>", at most 260 characters;
--   * the only way in that ForeverWisp offers is its appearance import (Appearance.lua:134-200,
--     Settings > Appearance & layout > Profiles): a text "FWAP3", one "key=value" line per
--     appearance setting ("_" = unset), every key exactly once, with a preview of each change
--     and an undo. Its namespace is private, there is no call and no event for it.
-- BoroUI never writes ForeverWisp's saved settings. It builds the import text on a click: the
-- player's current values (ForeverWispDB, read only) with the theme set to BoroUI's, so the
-- preview in ForeverWisp lists nothing but the theme. The player pastes and applies it there.
local Theme = ns.Theme
local C = Theme.color
local L = ns.L

local FT = {}
ns.ForeverWispTheme = FT

FT.NAME = "BoroUI"
-- The base decides art and type, not colours: "forever" is the flat one (no header band, no
-- frame trim, no faction art), so BoroUI's card stays whole.
FT.BASE = "forever"

-- ForeverWisp's 22 colour keys in the order of its code (CustomThemes.lua:4-9).
FT.KEYS = { "bg", "panel", "raised", "line", "header", "chrome", "hover", "selected",
    "text", "muted", "browserText", "mint", "lilac", "gold", "success", "ink",
    "primary", "primaryHover", "primaryText", "disabled", "tooltipTitle", "tooltipBody" }

-- ForeverWisp's colours are opaque: a wash or hairline of BoroUI becomes its mix over the ground.
local function over(ground, wash)
    local t = wash[4] or 1
    return { ground[1] + (wash[1] - ground[1]) * t, ground[2] + (wash[2] - ground[2]) * t,
        ground[3] + (wash[3] - ground[3]) * t }
end

-- What each key paints in ForeverWisp, and BoroUI's token for it. Gold stays off running text:
-- the accent (links, names, section heads, the progress line, the arrow) is the light active ink,
-- attention (blocked, log full) amber, done the quiet green; the primary button is the hot one.
function FT.Palette()
    return {
        bg = C.comb, panel = C.comb2, raised = C.raise,
        line = over(C.comb2, C.hairStrong), chrome = over(C.comb2, C.ctlEdge), header = C.pitch,
        hover = Theme.grad.lift3[1], selected = over(C.comb2, { C.gold[1], C.gold[2], C.gold[3], C.pickWash[4] }),
        text = C.text, muted = C.dim, browserText = C.text,
        mint = C.lite, lilac = C.inkSoft, gold = C.amber, success = C.pos, ink = C.inkOnGold,
        primary = C.amber, primaryHover = C.gold, primaryText = C.inkOnGold, disabled = C.dimmer,
        tooltipTitle = C.text, tooltipBody = C.inkSoft,
    }
end

local function hex(c)
    return ("%02X%02X%02X"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
        math.floor(c[3] * 255 + 0.5))
end

-- The custom theme as ForeverWisp's code.
function FT.Code()
    local palette = FT.Palette()
    local fields = { "1", (FT.NAME:gsub(".", function(ch) return ("%02X"):format(ch:byte()) end)), FT.BASE }
    for _, key in ipairs(FT.KEYS) do fields[#fields + 1] = hex(palette[key]) end
    return table.concat(fields, ":")
end

-- The appearance settings of an import text in ForeverWisp's order (Appearance.lua:13-52):
-- n number, b boolean, e a word. The four notice keys live in one table of its settings.
FT.FIELDS = {
    { "theme", "e" }, { "customTheme", "e" }, { "scale", "n" }, { "textSize", "n" }, { "panelWidth", "n" },
    { "backgroundOpacity", "n" }, { "compact", "b" }, { "contentDensity", "e" },
    { "hideCompletedObjectives", "b" }, { "areaChecklist", "b" }, { "supplementaryAdvice", "b" },
    { "rowSpacing", "n" }, { "browserUIScale", "n" }, { "colourTheme", "e" }, { "arrowScale", "n" },
    { "arrowTextSize", "n" }, { "arrowLabel", "b" }, { "arrowDistance", "b" }, { "arrowLabelWidth", "n" },
    { "arrowBackgroundOpacity", "n" }, { "markerScale", "n" }, { "pinScale", "n" }, { "pinOpacity", "n" },
    { "upcomingPins", "n" }, { "worldMapPins", "b" }, { "minimapPin", "b" }, { "objectivePins", "b" },
    { "questAreas", "b" }, { "questMobIcons", "b" }, { "skinningMobIcons", "b" }, { "minimapButton", "b" },
    { "motion", "b" }, { "levelCelebrations", "b" }, { "updateNotices", "b" },
    { "point", "e" }, { "relativePoint", "e" }, { "x", "n" }, { "y", "n" },
    { "browserPoint", "e" }, { "browserRelativePoint", "e" }, { "browserX", "n" }, { "browserY", "n" },
    { "navPoint", "e" }, { "navRelativePoint", "e" }, { "navX", "n" }, { "navY", "n" },
    { "noticePoint", "e", "point" }, { "noticeRelativePoint", "e", "relativePoint" },
    { "noticeX", "n", "x" }, { "noticeY", "n", "y" },
    { "browserScale", "n" },
}

local function plain(v) return not (ns.IsSecret and ns.IsSecret(v)) end
local function word(v, kind)
    if v == nil or not plain(v) then return "_" end
    if kind == "n" and type(v) == "number" and v == v then return tostring(v) end
    if kind == "b" and type(v) == "boolean" then return tostring(v) end
    if kind == "e" and type(v) == "string" and v ~= "" and v ~= "_" and not v:find("[%s%c]") then return v end
    return "_"
end

-- The import text: `db` is ForeverWisp's saved settings (only read). nil without them.
function FT.Export(db)
    if db == nil then db = rawget(_G, "ForeverWispDB") end
    if type(db) ~= "table" then return nil end
    local notice = type(db.navigationNoticePosition) == "table" and db.navigationNoticePosition or {}
    local lines = { "FWAP3" }
    for _, field in ipairs(FT.FIELDS) do
        local key, kind, inNotice = field[1], field[2], field[3]
        local value
        if key == "theme" then value = "custom"
        elseif key == "customTheme" then value = FT.Code()
        elseif inNotice then value = word(notice[inNotice], kind)
        else value = word(db[key], kind) end
        lines[#lines + 1] = key .. "=" .. value
    end
    return table.concat(lines, "\n")
end

-- ForeverWisp shows BoroUI's theme already.
function FT.IsActive(db)
    if db == nil then db = rawget(_G, "ForeverWispDB") end
    return type(db) == "table" and db.theme == "custom" and db.customTheme == FT.Code()
end

-- One chat line, once per profile: the skin gives the shape, the colours need the import.
ns.Config:Register("foreverwisp", { hinted = false })
function FT.Hint()
    local cfg = ns.Config:Get("foreverwisp")
    if not cfg or cfg.hinted or FT.IsActive() then return false end
    cfg.hinted = true
    ns.Debug.Print("ForeverWisp: Die Farben im BoroUI-Ton gibt es als Import-Text unter /boro, Fenster und Skins, Andere Addons.")
    return true
end

-- The block on the page "Fenster und Skins", area "Andere Addons". Nothing happens before the
-- click, and the click only fills BoroUI's own text field.
function FT.Options(s, f)
    local UI = ns.UI
    s.section("ForeverWisp", "Farben im BoroUI-Ton über ForeverWisps eigenes Thema")
    s.note("BoroUI stellt ForeverWisp nicht selbst um. Der Knopf erzeugt einen Import-Text aus deinen jetzigen "
        .. "ForeverWisp-Einstellungen und dem BoroUI-Farbthema. In ForeverWisp: Settings, Appearance & layout, "
        .. "Profiles; Text einfügen, „Preview import“, dann „Apply“. „Undo“ dort nimmt es zurück.")
    local out = UI.TextArea(f, s.inner, 70)
    local msg
    local function make()
        local text = FT.Export()
        if not text then
            out:SetText("")
            msg:SetText(L("ForeverWisp ist nicht geladen."))
            return
        end
        out:SetText(text)
        out.box:SetFocus()
        msg:SetText(L(FT.IsActive() and "ForeverWisp zeigt das BoroUI-Farbthema schon."
            or "Text erzeugt. Ins Feld klicken, Strg+C, dann in ForeverWisp einfügen."))
    end
    s.action("Import-Text für ForeverWisp erzeugen", 290, "Danach ins Feld klicken und Strg+C drücken", make)
    s.custom(out, 80)
    msg = s.note("")
    FT.optionsArea, FT.optionsMessage, FT.optionsMake = out, msg, make  -- tests
end
