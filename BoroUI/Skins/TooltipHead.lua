local _, ns = ...

-- The head line of a tooltip: a gold number at the right of the first line and a fine line under
-- it in the item's or unit's colour. Nothing secret (hidden from addons in combat) is compared.
local Theme = ns.Theme
local C = Theme.color
local plain = ns.IsPlain
local T = ns.TooltipSkin
local usable, cfg, plates, safe = T.Usable, T.Config, T._plates, T.Safe

local heads = setmetatable({}, { __mode = "k" })  -- tooltip -> its head line
T._heads = heads  -- tests

-- The head line: BoroUI's own regions, made once per tooltip. They hang on the tooltip only and
-- change nothing of its size: hung on Blizzard's first line, a recipe's tooltip flickered in the game.
-- Blizzard puts the first line 10 px under the tooltip's top.
local TEXT_TOP = 10
local probe  -- BoroUI's own hidden text: tells how high a line of the head font is
local function lineHeight(tooltip)
    local key = tooltip.textLeft1Font  -- Blizzard's name of the font of this tooltip's first line
    local font = rawget(_G, plain(key) and type(key) == "string" and key or "GameTooltipHeaderText")
    local o = cfg()
    local line = o.font and math.max(9, (tonumber(o.size) or 11) + (T.Poster() and T.POSTER_MORE or 2)) or 14
    if type(font) == "table" then
        probe = probe or CreateFrame("Frame"):CreateFontString()
        probe:SetFontObject(font)
        local h = probe:GetLineHeight()
        if plain(h) and type(h) == "number" and h > 0 then line = h end
    end
    return math.floor(line + 0.5)
end
T.LineHeight = lineHeight  -- tests

-- Height of the strip and place of the line: in the room between the first and the second line.
local function layout(h, tooltip, thick)
    local line = lineHeight(tooltip)
    local poster = T.Poster()
    h.line = line
    h.box:SetHeight(TEXT_TOP - 1 + line)
    h.tall = TEXT_TOP + line  -- from the tooltip's top to the end of the first line
    local drop = -math.floor((T.Gap() - thick) / 2)
    h.rule:ClearAllPoints()
    h.rule:SetPoint("TOPLEFT", h.box, "BOTTOMLEFT", 0, drop)
    h.rule:SetPoint("TOPRIGHT", h.box, "BOTTOMRIGHT", 0, drop)
    h.rule:SetHeight(thick)
    h.num:ClearAllPoints()
    if poster then
        local size, right = T.PosterNumber(tooltip, h)
        h.num:SetPoint("RIGHT", tooltip, "TOPRIGHT", -right, -h.tall / 2)
        Theme:ApplyOutline(h.num, Theme.display, size, "outlineshadow")
    else
        h.num:SetPoint("RIGHT", tooltip, "TOPRIGHT", -10, -(TEXT_TOP + math.floor(line / 2)))
        if h.poster then Theme:SetRole(h.num, "headline", C.gold, 14) end
    end
    h.poster = poster
end

local function head(tooltip)
    local h = heads[tooltip]
    if h then return h end
    h = {}
    -- `box` spans the first line and is never shown: line and health bar hang on it.
    h.box = tooltip:CreateTexture(nil, "BACKGROUND", nil, -4)
    h.box:Hide()
    h.box:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 1, -1)  -- one pixel inside the plate's ring
    h.box:SetPoint("TOPRIGHT", tooltip, "TOPRIGHT", -1, -1)
    h.rule = tooltip:CreateTexture(nil, "BACKGROUND", nil, -4)
    h.rule:SetTexture(Theme.bar)
    h.rule:Hide()
    h.num = Theme:Text(tooltip, 14, C.gold, "headline")  -- the one gold number
    h.num:Hide()
    layout(h, tooltip, 2)
    heads[tooltip] = h
    T.StyleBar(tooltip)  -- the health bar moves from the plate's foot onto the line
    return h
end
T.MakeHead = head

function T.HideNumber(h)
    h.num:Hide()
    if h.percent then h.percent:Hide() end
end

local RULE_ALPHA, UNIT_ALPHA = 0.7, 0.85  -- the coloured line is quiet, not a bar
-- Shows or hides the head line. r, g, b: the colour of the line (plain numbers), nil for the quiet
-- hairline. strong: a unit's line, 2 px; an item's quality and the quiet line are 1 px.
local function setHead(tooltip, shown, r, g, b, strong)
    local h = heads[tooltip]
    if not h then
        if not shown then return end
        h = head(tooltip)
    end
    h.shown = shown
    h.r, h.g, h.b, h.strong = r, g, b, strong
    local poster = T.Poster()
    h.rule:SetShown(shown and not poster)
    if poster then
        layout(h, tooltip, 2)
        T.PosterInk(tooltip, h)
        if not shown then T.HideNumber(h) end
        return
    end
    if not shown then return T.HideNumber(h) end
    layout(h, tooltip, strong and 2 or 1)
    if r then
        h.rule:SetVertexColor(r, g, b, strong and UNIT_ALPHA or RULE_ALPHA)
    else
        local quiet = C.hairStrong
        h.rule:SetVertexColor(quiet[1], quiet[2], quiet[3], quiet[4])
    end
end

-- A name that wraps is higher than one line: the line moves under it. Only read, one frame after
-- the build (the tooltip has its width by then); a secret or unknown height changes nothing.
local function fit(tooltip)
    local h = heads[tooltip]
    if not (h and h.shown) or not usable(tooltip) then return end
    local name = tooltip.TextLeft1
    if not usable(name) then return end
    local height = name:GetStringHeight()
    if plain(height) and type(height) == "number" and height > h.line * 1.5 then
        h.tall = TEXT_TOP + math.floor(height + 0.5)
        h.box:SetHeight(h.tall - 1)
    end
end
T.Fit = fit
local late, waiting = {}, false
local function fitAll()
    waiting = false
    for tooltip in pairs(late) do
        late[tooltip] = nil
        pcall(T.Poster() and T.PosterLook or fit, tooltip)
    end
end
local function fitLater(tooltip)
    late[tooltip] = true
    if waiting then return end
    waiting = true
    ns.Scheduler:After(0, fitAll)
end

-- Room for the number beside the name, through the tooltip's own minimum width (Blizzard's way;
-- it ends with the tooltip's lines). The width asked is the name's unwrapped one, so it is the
-- same on every build. Returns that width; nil when a width is secret or the name is too long.
local ROOM, WIDEST = 70, 340
local function reserve(tooltip, room)
    local name = tooltip.TextLeft1
    if not usable(name) or type(tooltip.GetMinimumWidth) ~= "function" then return end
    local text, least = name:GetUnboundedStringWidth(), tooltip:GetMinimumWidth()
    if not (plain(text) and plain(least)) or type(text) ~= "number" or type(least) ~= "number" then return end
    if text + room > WIDEST then return end
    if least < text + room then tooltip:SetMinimumWidth(text + room) end
    return text
end
-- The gold number at the right of the head line; nil or no room hides it.
local function setNumber(tooltip, text)
    local h = heads[tooltip]
    T.HideNumber(h)
    if not text or not reserve(tooltip, T.Poster() and T.PosterRoom(tooltip, h, text) or ROOM) then return end
    h.num:SetText(text)
    h.num:Show()
end
T.SetHead = setHead
-- BoroUI's line under the head once a head was built (the health bar lies on it), else nil.
function T.Rule(tooltip)
    local h = heads[tooltip]
    return h and h.rule
end
-- The head's invisible strip while the head line shows, else nil.
function T.Head(tooltip)
    local h = heads[tooltip]
    return h and h.shown and h.box or nil
end
-- The number's text while it shows, else nil.
function T.Number(tooltip)
    local h = heads[tooltip]
    return h and h.shown and h.num:IsShown() and h.num or nil
end
-- The text the health in per cent is written into: the number, in "Plakat" a small one beside it.
function T.Percent(tooltip)
    local num = T.Number(tooltip)
    return num and T.Poster() and T.PosterPercent(heads[tooltip], tooltip) or num
end
function T.WantsPercent()
    local info = ns.Config:Get("tipinfo")
    return info and info.healthText == true
end
-- Does the number tell the level? Then no line needs to repeat it.
function T.LevelShown(tooltip) return T.Number(tooltip) ~= nil and (T.Poster() or not T.WantsPercent()) end

-- Colour and number from Blizzard's tooltip data where they are plain; secret or missing: none.
local function itemInfo(data)
    local info = plain(data.hyperlink) and data.hyperlink or data.id
    if plain(info) then return info end
end
local function itemColor(info)
    local get = C_Item and C_Item.GetItemQualityByID
    if not get then return end
    local quality = get(info)
    if not plain(quality) or type(quality) ~= "number" or quality < 2 then return end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if c then return c.r, c.g, c.b end
end
-- The item level of something that can be worn, as text.
local function itemLevel(info)
    local instant, detail = C_Item and C_Item.GetItemInfoInstant, C_Item and C_Item.GetDetailedItemLevelInfo
    if not (instant and detail) then return end
    local _, _, _, slot = instant(info)
    if not plain(slot) or type(slot) ~= "string" or slot == "" or slot == "INVTYPE_NON_EQUIP_IGNORE" then return end
    local level = detail(info)
    if plain(level) and type(level) == "number" and level > 0 then return tostring(level) end
end

local function unitOf(data)
    local guid = data.guid
    if not plain(guid) or type(UnitTokenFromGUID) ~= "function" then return end
    local unit = UnitTokenFromGUID(guid)
    if plain(unit) and type(unit) == "string" then return unit end
end
local function unitColor(unit)
    local isPlayer = UnitIsPlayer(unit)
    if not plain(isPlayer) then return end
    if isPlayer then
        local class = UnitClassBase and UnitClassBase(unit)
        local c = plain(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then return c.r, c.g, c.b end
        return
    end
    if type(UnitSelectionColor) ~= "function" then return end
    local r, g, b = UnitSelectionColor(unit)
    if plain(r) and plain(g) and plain(b) then return r, g, b end
end
-- The unit's level as text ("??" for a skull); empty where the health in per cent takes its place.
local function unitNumber(unit)
    if T.WantsPercent() and not T.Poster() then return "" end
    if type(UnitLevel) ~= "function" then return end
    local level = UnitLevel(unit)
    if not plain(level) or type(level) ~= "number" then return end
    return level > 0 and tostring(level) or "??"
end

local function onData(tooltip, data)
    if not usable(tooltip) or not plates[tooltip] or type(data) ~= "table" then return end
    local o = cfg()
    pcall(T.Spacing, tooltip)  -- only sets again should the client have dropped the value
    if T.HasHead() then
        -- Data added under lines that are already there (a reward under a quest): not the head.
        local info = type(tooltip.GetProcessingTooltipInfo) == "function" and tooltip:GetProcessingTooltipInfo()
        local append = type(info) == "table" and info.append
        -- A comparison tooltip is filled the same way, but there the item is the head.
        if plain(append) and append and not usable(tooltip.CompareHeader) then return end
    end
    local kind, types = data.type, Enum and Enum.TooltipDataType
    local colored = o.edge ~= "off"
    local r, g, b, number, isUnit
    if types and plain(kind) then
        if kind == types.Item then
            local info = itemInfo(data)
            if info then
                if colored then r, g, b = itemColor(info) end
                number = itemLevel(info)
            end
        elseif kind == types.Unit then
            isUnit = true
            local unit = unitOf(data)
            if unit then
                if colored then r, g, b = unitColor(unit) end
                number = unitNumber(unit)
            end
        end
    end
    if not T.HasHead() then
        setHead(tooltip, false)
        return T.Edge(tooltip, r, g, b)
    end
    -- The head needs a body: a tooltip of one line stays a plain plate.
    local lines = data.lines
    T.Edge(tooltip)
    if type(lines) ~= "table" or lines[2] == nil then
        setHead(tooltip, false, r, g, b, isUnit)  -- "Plakat" keeps the colour: addons may still add lines
        return fitLater(tooltip)
    end
    setHead(tooltip, true, r, g, b, isUnit)
    setNumber(tooltip, number)
    if T.Poster() then T.PosterLook(tooltip) end
    fitLater(tooltip)
end
local function reset(tooltip)
    T.Edge(tooltip)
    setHead(tooltip, false)
end
function T.OnData(tooltip, data)
    -- A failure (a locked data table) falls back to the neutral plate.
    if not safe(onData, tooltip, data) then safe(reset, tooltip) end
end
-- Blizzard empties a tooltip: the head line goes, the next data bring it back.
local function clear(tooltip)
    if not usable(tooltip) then return end
    T.PosterUnline(tooltip)
    local h = heads[tooltip]
    if h and h.shown and T.Poster() then
        -- The edge waits for the new lines, else it would blink at every refill.
        T.PosterClear(tooltip, h)
        fitLater(tooltip)
    elseif h then
        setHead(tooltip, false)
    end
    if T.OnClear then T.OnClear(tooltip) end
end
function T.Clear(tooltip) return safe(clear, tooltip) end
