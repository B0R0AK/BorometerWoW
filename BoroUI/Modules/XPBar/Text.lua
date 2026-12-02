local _, ns = ...
local L = ns.L

-- Text kit of the experience bar (02.12.2026): a template with placeholders in braces, a few
-- ready templates and a free one. Placeholders work in German and English and ignore case
-- ({proStunde} = {prostunde} = {perhour}). Only plain numbers come here (XPBar.lua checks the
-- values first); a value that is not known (no pace yet) shows as a dash.
local X = {}
ns.XPText = X

local NBSP = "\194\160"
local function pct(v) return v and ("%.1f" .. NBSP .. "%%"):format(v) or "–" end

-- key -> function(values, fmt) returning the text of the placeholder.
local TOKENS = {}
local function token(names, fn) for _, n in ipairs(names) do TOKENS[n] = fn end end
token({ "aktuell", "cur", "current" }, function(v, f) return f(v.cur) end)
token({ "max" }, function(v, f) return f(v.max) end)
token({ "fehlend", "missing", "rest" }, function(v, f) return f(math.max(0, v.max - v.cur)) end)
token({ "prozent", "percent" }, function(v) return pct(v.max > 0 and v.cur / v.max * 100 or 0) end)
token({ "stufe", "level" }, function(v) return tostring(v.level) end)
token({ "quest", "quests" }, function(v, f) return f(v.quest) end)
token({ "questprozent", "questpercent" }, function(v) return pct(v.max > 0 and v.quest / v.max * 100 or 0) end)
token({ "alle", "all" }, function(v, f) return f(v.questAll) end)
token({ "erholt", "rested" }, function(v, f) return f(v.rested) end)
token({ "erholtprozent", "restedpercent" }, function(v) return pct(v.max > 0 and v.rested / v.max * 100 or 0) end)
token({ "sitzung", "session" }, function(v, f) return f(v.session) end)
token({ "prostunde", "perhour" }, function(v, f) return v.perHour and f(math.floor(v.perHour)) or "–" end)
token({ "zeit", "time" }, function(v) return v.eta or "–" end)
token({ "nachabgabe", "after" }, function(v, f) return X.After(v.after, f) end)
X.TOKENS = TOKENS

-- "Stufe 12, 78.0 %", "Stufe 13 (+550)" past the end of the level, "Stufe 13+" when it may be more.
function X.After(a, fmt)
    if not a then return "–" end
    local lvl = L("Stufe %d"):format(a.level)
    if a.pct then return lvl .. ", " .. pct(a.pct) end
    if a.more then return lvl .. "+" end
    return ("%s (+%s)"):format(lvl, (fmt or tostring)(a.over or 0))
end

-- Fills a template. Unknown placeholders stay as typed, so a typo is visible.
function X.Expand(template, values, fmt)
    fmt = fmt or tostring
    return (tostring(template or ""):gsub("{(%a+)}", function(k)
        local fn = TOKENS[k:lower()]
        if fn then return fn(values, fmt) end
    end))
end

-- Ready templates (German source, translated through L like every text). "parts" is the old
-- layout with the switches under "Teile"; "custom" is the free field.
X.PRESETS = {
    { "parts", "Teile wie gewählt" },
    { "numbers", "Zahlen und Prozent", "{aktuell} / {max}  ·  {prozent}" },
    { "missing", "Was fehlt", "Stufe {stufe}  ·  noch {fehlend}  ·  {prozent}" },
    { "quest", "Mit Quests", "{prozent}  ·  Quests {questprozent}  ·  nach Abgabe {nachabgabe}" },
    { "pace", "Tempo", "{prozent}  ·  {prostunde} pro Stunde  ·  Stufe in {zeit}" },
    { "custom", "Eigene Vorlage" },
}

function X.Template(o)
    local key = o.textPreset or "parts"
    if key == "custom" then return o.textCustom or "" end
    for _, p in ipairs(X.PRESETS) do
        if p[1] == key and p[3] then return L(p[3]) end
    end
end

function X.Choices()
    local out = {}
    for _, p in ipairs(X.PRESETS) do out[#out + 1] = { p[1], p[2] } end
    return out
end
