local _, ns = ...

-- ForeverWisp's guide window and browser: BoroUI's card under them and the title in Anton.
-- No hook, no field, no script on its frames; a 0.2 s task follows the title while shown.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local FW = {}
ns.ForeverWispSkin = FW

local TICK = 0.2
local TITLE_UP = 2  -- Anton reads smaller than a text face of the same size
local parts = setmetatable({}, { __mode = "k" })  -- window -> BoroUI's state of it

local function usable(r)
    return isWidget(r) and not (type(r.IsForbidden) == "function" and r:IsForbidden())
end
local function is(r, kind)
    return usable(r) and type(r.IsObjectType) == "function" and r:IsObjectType(kind)
end
local function isText(r)
    return is(r, "FontString") and type(r.GetFont) == "function" and type(r.GetText) == "function"
end
local function plainNumber(v) return ns.IsPlain(v) and type(v) == "number" and v > 0 end

-- The window's ground: .background, else the first region when it fills the frame.
function FW.Ground(win)
    if not usable(win) then return end
    if is(win.background, "Texture") then return win.background end
    if type(win.GetRegions) ~= "function" then return end
    local first = win:GetRegions()
    if not is(first, "Texture") or type(first.GetNumPoints) ~= "function" or first:GetNumPoints() < 2 then return end
    if type(first.GetDrawLayer) == "function" and first:GetDrawLayer() ~= "BACKGROUND" then return end
    return first
end

local function quiet(r)
    if usable(r) and type(r.GetAlpha) == "function" and r:GetAlpha() ~= 0 then r:SetAlpha(0) end
end

-- Band, trim and nine-slice of ForeverWisp's other themes (made on the first change to one).
local function chrome(win)
    quiet(win.themeHeader)
    quiet(win.themeChrome)
    local border = win.themeBorder
    -- A plain table of four line textures with its own methods, not a region.
    if type(border) == "table" and type(border.GetAlpha) ~= "function" then
        for i = 1, 4 do quiet(border[i]) end
    end
end

local function near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

-- BoroUI's title: the same string in Anton. Unreadable text or size leaves the original visible.
local function title(p)
    local t, n = p.title, p.mirror
    if not t then return end
    local value = t:GetText()
    local _, size = t:GetFont()
    if value == nil then value = "" end
    if not (ns.IsPlain(value) and type(value) == "string" and plainNumber(size)) then
        if p.mirrored then t:SetAlpha(1) n:Hide() p.mirrored = false end
        return
    end
    p.mirrored = true
    quiet(t)
    if size ~= p.size then
        p.size = size
        Theme:ApplyOutline(n, Theme.roles.section[1], size + TITLE_UP + (Theme:Poster() and 3 or 0), nil, "")
    end
    if value ~= p.value then
        p.value = value
        n:SetText(value)
    end
    local r, g, b = C.text[1], C.text[2], C.text[3]
    if type(t.GetTextColor) == "function" then
        local tr, tg, tb = t:GetTextColor()
        if ns.IsPlain(tr) and ns.IsPlain(tg) and ns.IsPlain(tb) and type(tr) == "number" then r, g, b = tr, tg, tb end
    end
    local ink = p.ink
    if not (ink and near(ink[1], r) and near(ink[2], g) and near(ink[3], b)) then
        p.ink = { r, g, b }
        n:SetTextColor(r, g, b)
    end
    n:SetShown(t:IsShown() and true or false)
end

function FW.Step(p)
    quiet(p.ground)
    chrome(p.win)
    title(p)
end

local function start(p)
    if p.task then return end
    p.task = ns.Scheduler:Every(TICK, FW.Step, p)
    FW.Step(p)
end
local function stop(p)
    if not p.task then return end
    ns.Scheduler:Cancel(p.task)
    p.task = nil
end

-- `name` is the window's name in BoroUI's window looks, `titleKey` the key of its title.
function FW.Skin(win, name, titleKey)
    if parts[win] or not usable(win) then return parts[win] end
    local ground = FW.Ground(win)
    if not ground or type(win.CreateTexture) ~= "function" then return end
    local p = { win = win, ground = ground }
    -- BoroUI's own child: shows and hides with the window and carries the title.
    local probe = ns.CharacterSkin.Probe(win, function() start(p) end, function() stop(p) end)
    if not probe then return end
    p.probe = probe
    ground:SetAlpha(0)
    p.plate = Theme:Plate(win, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })
    if Skin.RegisterWindow then Skin.RegisterWindow(name, win, p.plate) end
    local t = win[titleKey]
    if isText(t) then
        local n = probe:CreateFontString(nil, "OVERLAY")
        n:SetPoint("LEFT", t, "LEFT", 0, 0)
        n:SetPoint("RIGHT", t, "RIGHT", 0, 0)
        n:SetJustifyH("LEFT")
        n:SetWordWrap(false)
        p.title, p.mirror = t, n
    end
    parts[win] = p
    if type(win.IsVisible) ~= "function" or win:IsVisible() then start(p) end
    return p
end
function FW.Parts(win) return parts[win] end  -- tests

Skin:Register("ForeverWisp", "ForeverWisp", function()
    Skin.Await("ForeverWispFrame", function(f)
        if FW.Skin(f, "ForeverWisp", "context") then ns.ForeverWispTheme.Hint() end
    end)
    Skin.Await("ForeverWispBrowser", function(f) FW.Skin(f, "ForeverWisp Browser", "title") end)
end)
