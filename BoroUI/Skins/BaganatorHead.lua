local _, ns = ...

-- The head of Baganator's bags, bank and guild bank: BoroUI's name plate between Baganator's buttons.
-- No button is moved or hooked (a hook is own code that runs after someone else's).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local BG = {}
ns.BaganatorSkin = BG

local heads = setmetatable({}, { __mode = "k" })   -- window -> { views = {...}, all = {...}, right = button }
local titles = setmetatable({}, { __mode = "k" })  -- window -> Baganator's title text
local plates = setmetatable({}, { __mode = "k" })  -- window -> name plate { holder, name, label, tail, Update }
local probes = setmetatable({}, { __mode = "k" })  -- left button -> our frame

function BG.Usable(region)
    return isWidget(region) and not (type(region.IsForbidden) == "function" and region:IsForbidden())
end
local usable = BG.Usable

local function number(v) return type(v) == "number" and ns.IsPlain(v) and v or nil end
local function middle(b)
    local top, bottom = number(b:GetTop()), number(b:GetBottom())
    return top and bottom and (top + bottom) / 2
end

-- Baganator puts its buttons back in place with every press of Alt, Shift or Ctrl. The close button
-- moves to the height of the left buttons, and the buttons on the right hang on it.
function BG.Level(frame)
    local head, close = heads[frame], frame.CloseButton
    if not head or not usable(close) then return end
    local to
    for _, view in ipairs(head.views) do to = to or middle(view) end
    local from = middle(close)
    if not (to and from) or math.abs(to - from) < 0.5 then return end
    local point, rel, relPoint, x, y = close:GetPoint(1)
    if point and type(y) == "number" then close:SetPoint(point, rel, relPoint, x, y + to - from) end
end

local function update(frame)
    local plate = plates[frame]
    ns.Debug.Guard("Skin:Baganator:Head", plate and plate.Update or BG.Level, frame)
end
local waiting = {}
local function later(frame)
    if waiting[frame] then return end
    waiting[frame] = true
    C_Timer.After(0, function()
        waiting[frame] = nil
        update(frame)
    end)
end

-- A frame of our own from a left button to the close button: its size changes when one of them moves.
local function follow(frame, view)
    local close = frame.CloseButton
    if probes[view] or not usable(close) then return end
    local probe = CreateFrame("Frame", nil, frame)
    probe:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    probe:SetPoint("BOTTOMRIGHT", close, "BOTTOMRIGHT", 0, 0)
    -- At once, so the buttons are never drawn at Baganator's height; once more when all is laid out.
    probe:SetScript("OnSizeChanged", function()
        update(frame)
        later(frame)
    end)
    probes[view] = probe
end
function BG.Probe(view) return probes[view] end  -- tests

-- "Anna Bell's Bags" becomes the name and a small label ("BAGS"). A title without a name: nil.
ns.Config:Register("baganator", { firstName = false })
local NAME_MAX, NAME_MIN, GAP, HEAD = 13, 9, 8, 25
function BG.Split(text)
    if type(text) ~= "string" or not ns.IsPlain(text) then return end
    local name, label = text:match("^(.-)'s%s+(.+)$")
    if not name then
        -- Other languages: the player's own name, the rest is the label.
        local own = UnitName("player")
        local from, to = nil, nil
        if type(own) == "string" and ns.IsPlain(own) then from, to = text:find(own, 1, true) end
        if not from then return end
        name, label = own, (text:sub(1, from - 1) .. text:sub(to + 1)):match("^%s*(.-)%s*$")
    end
    if name == "" or label == "" then return end
    if ns.Config:Get("baganator").firstName then name = name:match("^(%S+)") or name end
    -- Capitals only for plain letters: string.upper does not know umlauts.
    if not label:find("[\128-\255]") then label = label:upper() end
    return name, label
end

-- The room for the name: the widest gap between two neighbours in the row of the close button.
local function widestGap(frame, head)
    local close, row = frame.CloseButton, {}
    local level = usable(close) and middle(close) or head.right and middle(head.right)
    local function add(b)
        local left, right, at = number(b:GetLeft()), number(b:GetRight()), middle(b)
        if b:IsShown() ~= false and level and at and math.abs(at - level) < 8 and left and right then
            row[#row + 1] = { b = b, left = left, right = right }
        end
    end
    for _, b in ipairs(head.all) do add(b) end
    if usable(close) then add(close) end
    table.sort(row, function(a, b) return a.left < b.left end)
    local from, to, wide = nil, nil, GAP
    for i = 1, #row - 1 do
        local gap = row[i + 1].left - row[i].right
        if gap > wide then from, to, wide = row[i].b, row[i + 1].b, gap end
    end
    return from, to
end

-- Nothing measured yet, or Baganator hides its buttons until Alt is down: from the last left button
-- that is shown (else the window's edge) to the close button, with room for a few buttons.
local function guess(frame, head)
    local last
    for _, view in ipairs(head.views) do if view:IsShown() ~= false then last = view end end
    local right, close = head.right, frame.CloseButton
    if usable(close) and not (right and right:IsShown() ~= false) then right = close end
    return last, right
end

local function text(holder, font, size, ink)
    local fs = holder:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font, size, "")
    fs:SetTextColor(C[ink][1], C[ink][2], C[ink][3], 1)
    fs:SetWordWrap(false)
    return fs
end

-- Built with the first button that arrives after the window.
local function build(frame)
    local title, head = titles[frame], heads[frame]
    if plates[frame] or not title or not head or not (head.right or head.views[1] and usable(frame.CloseButton)) then return end
    local poster = Theme:Poster()
    local face = poster and Theme.caps or Theme.display
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetHeight(24)  -- two lines inside the head
    local label, name = text(holder, Theme.bodyBold, 8, "dim"), text(holder, face, NAME_MAX, "inkHi")
    label:SetPoint(poster and "TOPLEFT" or "TOP", holder, poster and "TOPLEFT" or "TOP", 0, 0)
    name:SetJustifyH(poster and "LEFT" or "CENTER")
    local p = { holder = holder, name = name, label = label }
    plates[frame] = p
    local measure = name.GetUnboundedStringWidth or name.GetStringWidth
    -- Style "Plakat": the banner of the window ends right of the longer of the two lines.
    if poster then
        p.tail = CreateFrame("Frame", nil, holder)
        p.tail:SetPoint("LEFT", holder, "LEFT", 0, 0)
        p.tail:SetHeight(1)
    end
    local function banner(wide)
        local card = ns.CharacterSkin.Card(frame)
        if not card then return end
        if wide then p.tail:SetWidth(wide) end
        if wide or card.head.flag then card.head:Follow(wide and p.tail or nil) end
    end
    function p.Update()
        BG.Level(frame)
        local raw = title:GetText()
        local who, what = BG.Split(raw)
        -- "Warband Bank", or another player's bags in a language without "'s": the title as it is.
        if not who and type(raw) == "string" and ns.IsPlain(raw) and raw ~= "" then who, what = raw, "" end
        holder:SetShown(who ~= nil)
        title:SetAlpha(who and 0 or 1)
        if not who then
            if poster then banner(nil) end
            return
        end
        local last, edge = widestGap(frame, head)
        local pad = GAP
        if not last then
            last, edge = guess(frame, head)
            pad = GAP + 62
        end
        -- The middle of the head, whatever the height of the button beside it.
        local top, at = number(frame:GetTop()), middle(last or edge)
        local y = top and at and top - (poster and HEAD / 2 or 14) - at or -5
        holder:ClearAllPoints()
        if last then
            holder:SetPoint("LEFT", last, "RIGHT", GAP, y)
        else
            holder:SetPoint("LEFT", frame, "TOPLEFT", 14, -HEAD / 2)
        end
        holder:SetPoint("RIGHT", edge, "LEFT", -pad, y)
        label:SetText(what)
        name:SetText(who)
        name:ClearAllPoints()
        name:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, what == "" and 5 or 0)
        name:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, what == "" and 5 or 0)
        local from, to = number(last and last:GetRight() or frame:GetLeft()), number(edge:GetLeft())
        local room = from and to and to - pad - from - GAP
        -- The slanted end of the banner needs room too.
        if room and poster then room = math.max(1, room + GAP - Theme:BannerRoom(HEAD)) end
        local size, wide = NAME_MAX, nil
        name:SetFont(face, size, "")
        wide = number(measure(name))
        while room and wide and wide > room and size > NAME_MIN do
            size = size - 1
            name:SetFont(face, size, "")
            wide = number(measure(name))
        end
        if poster then
            wide = wide and math.max(wide, number(measure(label)) or 0)
            banner(wide and room and math.min(wide, room) or wide or room)
        end
    end
    -- Baganator writes its title again whenever it shows a character: a frame of our own on the title
    -- tells when the window opens or the title's size changes.
    local watch = CreateFrame("Frame", nil, frame)
    watch:SetPoint("TOPLEFT", title, "TOPLEFT", 0, 0)
    watch:SetPoint("BOTTOMRIGHT", title, "BOTTOMRIGHT", 0, 0)
    local function changed() later(frame) end
    watch:SetScript("OnShow", changed)
    watch:SetScript("OnSizeChanged", changed)
    p.Update()
end
function BG.NamePlate(frame) return plates[frame] end  -- tests

function BG.HeadWindow(frame, title)
    if isWidget(title) then titles[frame] = title end
    build(frame)
end

-- Baganator's left buttons by their tags; the last three belong to the guild bank.
local VIEW = { bank = true, guildBank = true, allCharacters = true, bagSlots = true,
    guildTabText = true, guildTabLogs = true, guildGoldLogs = true }
function BG.HeadButton(b, tags)
    local frame = type(b.GetParent) == "function" and b:GetParent()
    if not isWidget(frame) then return end
    local head = heads[frame] or { views = {}, all = {} }
    heads[frame] = head
    head.all[#head.all + 1] = b
    if tags.customise then head.right = b end
    for tag in pairs(tags) do
        if VIEW[tag] then
            head.views[#head.views + 1] = b
            follow(frame, b)
            break
        end
    end
    later(frame)
    build(frame)
end
