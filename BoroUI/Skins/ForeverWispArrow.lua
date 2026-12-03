local _, ns = ...

-- ForeverWisp's navigation arrow: the distance in Anton, the lines in BoroUI's face.
-- No hook, no field, no script on its frame; a 0.1 s task follows the texts while shown.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local FA = {}
ns.ForeverWispArrowSkin = FA

local TICK = 0.1
local parts = setmetatable({}, { __mode = "k" })  -- navigation frame -> BoroUI's state of it

local function usable(r)
    return isWidget(r) and not (type(r.IsForbidden) == "function" and r:IsForbidden())
end
local function isText(r)
    return usable(r) and type(r.IsObjectType) == "function" and r:IsObjectType("FontString")
        and type(r.SetFont) == "function" and type(r.GetFont) == "function"
end
local function plainNumber(v) return ns.IsPlain(v) and type(v) == "number" and v > 0 end

-- Finds the texts by their anchors: distance, destination, step.
function FA.Find(nav)
    if not usable(nav) or type(nav.GetRegions) ~= "function" then return end
    local anchor = {}
    for _, r in ipairs({ nav:GetRegions() }) do
        if isText(r) and type(r.GetPoint) == "function" then
            local point, rel, relPoint = r:GetPoint(1)
            anchor[r] = { point, rel, relPoint }
        end
    end
    local distance, label, quest
    for fs, a in pairs(anchor) do
        local up = a[2] and anchor[a[2]]
        if a[1] == "TOP" and a[3] == "BOTTOM" and up and up[1] == "TOP" and up[2] == nav and up[3] == "TOP" then
            distance, label = a[2], fs
        end
    end
    if not label then return end
    for fs, a in pairs(anchor) do
        if a[2] == label and a[1] == "TOP" and a[3] == "BOTTOM" then quest = fs end
    end
    return distance, label, quest
end

local function near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

-- BoroUI's face in ForeverWisp's size with the given ink; only what differs is set.
local function text(fs, ink)
    if not fs then return end
    local file, size = fs:GetFont()
    if file ~= Theme.body and plainNumber(size) then
        Theme:ApplyOutline(fs, Theme.body, size, nil, "", 2)
    end
    local r, g, b = fs:GetTextColor()
    if not (ns.IsPlain(r) and near(r, ink[1]) and near(g, ink[2]) and near(b, ink[3])) then
        fs:SetTextColor(ink[1], ink[2], ink[3])
    end
end

-- BoroUI's distance: the same string in Anton. Unreadable text or size leaves the original visible.
local function distance(p)
    local d, n = p.distance, p.number
    local value = d:GetText()
    local _, size = d:GetFont()
    if value == nil then value = "" end
    if not (ns.IsPlain(value) and type(value) == "string" and plainNumber(size)) then
        if p.mirror then d:SetAlpha(1) n:Hide() p.mirror = false end
        return
    end
    if not p.mirror then d:SetAlpha(0) p.mirror = true end
    if size ~= p.size then
        p.size = size
        Theme:ApplyOutline(n, Theme.display, size, nil, "OUTLINE", 1)
    end
    if value ~= p.value then
        p.value = value
        n:SetText(value)
        local ink = value:find("%d") and C.gold or C.text
        n:SetTextColor(ink[1], ink[2], ink[3])
    end
    n:SetShown(d:IsShown() and true or false)
end

function FA.Step(p)
    distance(p)
    text(p.label, C.text)
    text(p.quest, C.inkSoft)
end

local function start(p)
    if p.task then return end
    p.task = ns.Scheduler:Every(TICK, FA.Step, p)
    FA.Step(p)
end
local function stop(p)
    if not p.task then return end
    ns.Scheduler:Cancel(p.task)
    p.task = nil
end

function FA.Skin(nav)
    if parts[nav] or not usable(nav) then return parts[nav] end
    local dist, label, quest = FA.Find(nav)
    if not dist then return end
    local p = { distance = dist, label = label, quest = quest }
    -- BoroUI's own child: shows and hides with the arrow and carries the distance text.
    local probe = ns.CharacterSkin.Probe(nav, function() start(p) end, function() stop(p) end)
    if not probe then return end
    p.probe = probe
    local n = probe:CreateFontString(nil, "OVERLAY")
    n:SetPoint("CENTER", dist, "CENTER", 0, 0)
    n:SetJustifyH("CENTER")
    n:SetWordWrap(false)
    p.number = n
    parts[nav] = p
    if type(nav.IsVisible) ~= "function" or nav:IsVisible() then start(p) end
    return p
end
function FA.Parts(nav) return parts[nav] end  -- tests

Skin:Register("ForeverWispArrow", "ForeverWisp", function()
    Skin.Await("ForeverWispNavigation", FA.Skin)
end)
