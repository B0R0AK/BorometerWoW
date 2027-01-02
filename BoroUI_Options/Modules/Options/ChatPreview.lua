local ns = BoroUI_NS
local L = ns.L

-- The picture in the head of the page "Chat": a small chat window with invented lines. Surface, input and font come
-- from the functions of the real one (Skins/ChatCard.lua); tabs, buttons and scroll parts are drawn after it.
local V = {}
ns.ChatPreview = V
local Theme = ns.Theme
local C = Theme.color
local HIGH = 194
local W, LINES, LINE_GAP = 430, 4, 4
local SIZE = 14         -- Blizzard's size of a window while the page names none
local COLUMN, BUTTON, INPUT = 32, 24, 32
local SCENES = { { "rest", "Ruhe" }, { "hover", "Maus darüber" }, { "typing", "Beim Tippen" } }
-- The time of the lines, 15:27:32, by the codes of the game's formats.
local CLOCK = { H = "15", I = "03", M = "27", S = "32", p = "PM" }

local function cfg() return ns.Config:Get("chatskin") end
local function paint(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end
local function line(owner, layer)
    local t = owner:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(Theme.bar)
    return t
end
local function code(c) return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end

local function stamp()
    local fmt = GetCVar("showTimestamps")
    if not fmt or fmt == "none" then return "" end
    return (fmt:gsub("%%(%a)", CLOCK))
end

-- Who speaks, the class, the ink of the channel, before and after the name.
local function speech()
    local epic = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[4]
    epic = epic and { epic.r, epic.g, epic.b } or Theme.series[8]
    return {
        { "Lunaria", "DRUID", C.pos, "[" .. L("Gilde") .. "] ", ": " .. L("Heute Abend Raid?") },
        { "Borok", "MAGE", C.info, "[" .. L("Gruppe") .. "] ", ": " .. L("Ich bin dabei.") },
        { "Tannenhall", "HUNTER", Theme.series[8], "", " " .. L("flüstert: Hast du kurz Zeit?") },
        { nil, nil, C.inkSoft, L("Du erhältst Beute:") .. " " .. code(epic) .. "[" .. L("Haube der Eisenwacht") .. "]|r", "" },
    }
end

-- How much of a part shows: all, a hint of it (it waits for the mouse), or nothing.
local function show(f, mode, awake)
    f:SetShown(mode ~= "never")
    f:SetAlpha((mode == "always" or awake) and 1 or 0.4)
end

local function buildParts(v)
    local cf = v.chat
    v.k, v.edit = ns.ChatCard.Surface(cf), CreateFrame("Frame", nil, cf)
    -- The real card lies at the very back of the screen; here it lies on the picture.
    v.k.card:SetFrameStrata(v.stage:GetFrameStrata())
    v.k.card:SetFrameLevel(v.stage:GetFrameLevel())
    cf:SetFrameLevel(v.stage:GetFrameLevel() + 3)
    v.edit:SetHeight(INPUT)
    v.input = ns.ChatCard.Input(v.edit)
    local head = Theme:Text(v.edit, nil, C.lite, "labelBold")
    head:SetPoint("LEFT", 13, 0)
    v.input.heads[1] = head
    head:SetText(L("Sagen:"))
    v.typed = Theme:Text(v.edit, nil, C.text, "label")
    v.typed:SetPoint("LEFT", head, "RIGHT", 6, 0)
    -- Tabs.
    v.tabs, v.tab = CreateFrame("Frame", nil, cf), {}
    v.tabs:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", 2, 4)
    for i, name in ipairs({ "Allgemein", "Kampflog", "Handel" }) do
        local t = Theme:Text(v.tabs, nil, i == 1 and C.lite or C.dim, "labelBold")
        t:SetText(L(name))
        if i == 1 then t:SetPoint("LEFT", 6, 0) else t:SetPoint("LEFT", v.tab[i - 1], "RIGHT", 22, 0) end
        v.tab[i] = t
    end
    local mark = line(v.tabs, "OVERLAY")
    paint(mark, C.gold)
    mark:SetHeight(2)
    mark:SetPoint("TOPLEFT", v.tab[1], "BOTTOMLEFT", 0, -2)
    mark:SetPoint("TOPRIGHT", v.tab[1], "BOTTOMRIGHT", 0, -2)
    -- The button column: people, and the menu sign.
    v.column = CreateFrame("Frame", nil, cf)
    v.column:SetPoint("TOPRIGHT", cf, "TOPLEFT", -6, 0)
    v.column:SetSize(BUTTON, BUTTON * 2 + 6)
    for i = 1, 2 do
        local b = CreateFrame("Frame", nil, v.column)
        b:SetSize(BUTTON, BUTTON)
        b:SetPoint("TOP", 0, -(i - 1) * (BUTTON + 6))
        Theme:Plate(b, { radius = Theme.radius.control, grad = Theme.grad.lift2, ring = C.ctlEdge, keepRing = true })
        if i == 1 then
            local t = b:CreateTexture(nil, "OVERLAY")
            t:SetTexture(ns.MicroMenu.Sign("GuildMicroButton"))
            t:SetSize(18, 18)
            t:SetPoint("CENTER")
            paint(t, C.text)
        else
            for n = -1, 1 do
                local t = line(b, "OVERLAY")
                paint(t, C.text)
                t:SetSize(12, 2)
                t:SetPoint("CENTER", 0, n * 4)
            end
        end
    end
    -- Scroll thumb and the way to the end.
    v.scroll = CreateFrame("Frame", nil, cf)
    v.scroll:SetPoint("TOPRIGHT", 4, -24)
    v.scroll:SetPoint("BOTTOMRIGHT", 4, 2)
    v.scroll:SetWidth(12)
    v.thumb = line(v.scroll)
    paint(v.thumb, C.dim, 0.8)
    v.thumb:SetSize(3, 26)
    v.thumb:SetPoint("BOTTOM", 0, 12)
    v.toEnd = Theme:Text(v.scroll, nil, C.text, "labelBold")
    v.toEnd:SetPoint("BOTTOM")
    v.toEnd:SetText("v")
    -- The copy button (Skins/ChatCopy.lua).
    v.copy = CreateFrame("Frame", nil, cf)
    v.copy:SetSize(18, 18)
    v.copy:SetPoint("TOPRIGHT", -2, -2)
    Theme:Plate(v.copy, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.82, ring = C.hair, keepRing = true })
    for i, c in ipairs({ C.dimmer, C.dim }) do
        local t = line(v.copy, i == 1 and "ARTWORK" or "OVERLAY")
        t:SetSize(7, 8)
        t:SetPoint("CENTER", i == 1 and 1.5 or -1.5, i == 1 and 1.5 or -1.5)
        paint(t, c)
    end
    -- The messages: time, channel, name and words apart, so each can be clicked.
    v.lines = {}
    for i = 1, LINES do
        local r = {}
        for n, key in ipairs({ "stamp", "before", "name", "after" }) do
            r[key] = cf:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            if n > 1 then r[key]:SetPoint("LEFT", r[n - 1], "RIGHT") end
            r[n] = r[key]
        end
        v.lines[i] = r
    end
end

local function draw(v, scene)
    local o, K, P = cfg(), ns.ChatCard, ns.ChatParts
    local awake = scene ~= "rest"
    local cf, k = v.chat, v.k
    local size = (tonumber(o.size) or 0) > 0 and o.font ~= false and o.size or SIZE
    local high = LINES * (size + LINE_GAP) + 4
    -- The column takes room only while one of its parts can show.
    local social = P.Mode("social")
    local side = social ~= "never" and COLUMN + 2 or 0
    local left, right, bottom = 6 + side, 10, 6
    k.band, k.splitOn = K.Band(), side > 0
    k.top = k.band and K.HEAD + 4 or 4
    local above = math.max(k.top, P.Mode("tabs") ~= "never" and K.HEAD + 4 or 0)
    local input = INPUT + 4
    local top = above + (o.inputPos == "above" and input or 0)
    cf:SetSize(W, high)
    cf:SetPoint("TOPLEFT", left, -top)
    k.card:ClearAllPoints()
    k.card:SetPoint("TOPLEFT", cf, "TOPLEFT", -left, k.top)
    k.card:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", right, -bottom)
    K.SetTop(k)
    k.split:ClearAllPoints()
    k.split:SetPoint("TOP", k.card, "TOP", 0, -(k.band and k.top - 2 or 0) - 2)
    k.split:SetPoint("BOTTOM", k.card, "BOTTOM", 0, 4)
    k.split:SetPoint("LEFT", cf, "LEFT", -4, 0)
    K.PaintSurface(k)
    local surface = (P.Mode("surface") == "always" or awake) and 1 or 0.4
    k.skin:SetAlpha(surface)
    k.veil:SetAlpha(surface)
    -- The input.
    v.edit:ClearAllPoints()
    if o.inputPos == "above" then
        v.edit:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", -left, above + 4)
        v.edit:SetPoint("BOTTOMRIGHT", cf, "TOPRIGHT", right, above + 4)
    else
        v.edit:SetPoint("TOPLEFT", k.card, "BOTTOMLEFT", 0, -4)
        v.edit:SetPoint("TOPRIGHT", k.card, "BOTTOMRIGHT", 0, -4)
    end
    v.input.focus = scene == "typing"
    K.PaintInput(v.input)
    v.typed:SetText(scene == "typing" and L("Bin gleich da") .. "|" or "")
    show(v.edit, GetCVar("chatStyle") == "classic" and "always" or "hover", scene == "typing")
    -- The parts around the messages.
    local wide = 12
    for i, t in ipairs(v.tab) do wide = wide + math.max(20, t:GetStringWidth() or 0) + (i > 1 and 22 or 0) end
    v.tabs:SetSize(wide, 20)
    show(v.tabs, P.Mode("tabs"), awake)
    show(v.column, social, awake)
    show(v.scroll, P.Mode("thumb"), awake)
    show(v.copy, P.Mode("copy"), awake)
    -- The messages.
    local time, own = stamp(), GetCVar("chatClassColorOverride") ~= "1"
    for i, m in ipairs(speech()) do
        local r, ink = v.lines[i], m[3]
        local c = own and m[2] and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m[2]]
        for _, fs in ipairs(r) do
            if o.font ~= false then K.Font(fs, SIZE) else fs:SetFontObject("ChatFontNormal") end
            fs:SetTextColor(ink[1], ink[2], ink[3])
        end
        if c then r.name:SetTextColor(c.r, c.g, c.b) end
        r.stamp:SetText(time)
        r.before:SetText(m[4])
        r.name:SetText(m[1] and "[" .. m[1] .. "]" or "")
        r.after:SetText(m[5])
        r.stamp:ClearAllPoints()
        r.stamp:SetPoint("TOPLEFT", 0, -(i - 1) * (size + LINE_GAP) - 2)
    end
    -- The parts to click.
    local Over, parts, lines = ns.HeadPreview.Over, v.parts, v.lines
    Over(parts.ground, k.card)
    Over(parts.band, o.surface == "card" and k.band and k.head or nil)
    Over(parts.tabs, v.tabs:IsShown() and v.tabs or nil)
    Over(parts.buttons, v.column:IsShown() and v.column or nil)
    Over(parts.scroll, v.scroll:IsShown() and v.scroll or nil)
    Over(parts.copy, v.copy:IsShown() and v.copy or nil)
    Over(parts.text, lines[1].before, lines[4].before)
    Over(parts.stamp, time ~= "" and lines[1].stamp or nil, lines[4].stamp)
    Over(parts.name, lines[1].name)
    Over(parts.whisper, lines[3].after)
    Over(parts.input, v.edit)
    local reason = not ns.Skin:IsEnabled("Chat") and "BoroUIs Chat-Skin ist aus. Der Schalter steht oben neben dem Titel." or nil
    local note = C_AddOns.IsAddOnLoaded("Chattynator") and "Chattynator zeichnet den Chat selbst; das Bild zeigt Blizzards Chat." or nil
    return left + W + right, above + high + bottom + input, nil, reason, note
end

function V.Build(head, page)
    local v = ns.HeadPreview.New(head, page, draw, HIGH, SCENES)
    v.chat = CreateFrame("Frame", nil, v.stage)
    buildParts(v)
    v.Part("ground", "Hintergrund")
    v.Part("band", "Hintergrund", "Kopfband", { "Kopfband mit den Reitern" })
    v.Part("tabs", "Reiter und Knöpfe", "Reiter", { "Reiter" })
    v.Part("buttons", "Reiter und Knöpfe", "Chat-Knöpfe", { "Chat-Knöpfe" })
    v.Part("scroll", "Reiter und Knöpfe", "Scroll-Leiste", { "Scroll-Leiste" })
    v.Part("copy", "Reiter und Knöpfe", "Kopieren-Knopf", { "Kopieren-Knopf" })
    v.Part("text", "Schrift")
    v.Part("stamp", "Verhalten", "Zeitstempel", { "Zeitstempel" })
    v.Part("name", "Verhalten", "Name", { "Namen in Klassenfarbe" })
    v.Part("whisper", "Verhalten", "Flüstern", { "Flüstern" })
    v.Part("input", "Eingabezeile")
    return v
end
