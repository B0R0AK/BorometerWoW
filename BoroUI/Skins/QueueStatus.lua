local _, ns = ...

-- The group finder eye and its hover box: a round tile with BoroUI's own eye sign.
-- Waiting: dim eye. Searching: an arc runs around the tile. Found: the whole tile is gold.
-- Hookless: no field, hook or script; the button is never anchored, sized, shown or hidden.
-- The state is read from Blizzard's regions on the scheduler, only while visible.
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local QS = {}
ns.QueueStatusSkin = QS

local looks = setmetatable({}, { __mode = "k" })    -- Blizzard's button -> BoroUI's look
local boxes = setmetatable({}, { __mode = "k" })    -- hover box -> plate
local entries = setmetatable({}, { __mode = "k" })  -- entry of the hover box -> true
local TICK = 0.2
local INSET = 3

-- Blizzard's eye pictures (a grey stone eye and its animations) all go; BoroUI draws one smooth sign.
local ART = { "EyeInitial", "EyeSearchingLoop", "EyeMouseOver", "EyePokeInitial", "EyePokeLoop", "EyePokeEnd",
    "EyeFoundInitial", "EyeFoundLoop" }
local FOUND = { "EyeFoundInitial", "EyeFoundLoop" }
-- Blizzard shows one of these while the search runs.
local SEARCH = { "EyeInitial", "EyeSearchingLoop", "EyeMouseOver", "EyePokeInitial", "EyePokeLoop", "EyePokeEnd" }
local SIGN, SIGN_SIZE = "Interface\\AddOns\\BoroUI\\Media\\sign-eye.tga", 24
-- One pixel wider than the tile: the picture has an empty edge (tools/gen-map-icons.py).
local ARC, ARC_SIZE, ARC_SECONDS = "Interface\\AddOns\\BoroUI\\Media\\search-arc.tga", 40, 2.4
local EVENTS = { "LFG_PROPOSAL_SHOW", "LFG_PROPOSAL_FAILED", "LFG_PROPOSAL_SUCCEEDED", "LFG_UPDATE",
    "LFG_LIST_APPLICANT_UPDATED", "LFG_LIST_ACTIVE_ENTRY_UPDATE", "UPDATE_BATTLEFIELD_STATUS" }
local BOX_EVENTS = { "LFG_UPDATE", "LFG_QUEUE_STATUS_UPDATE", "LFG_ROLE_CHECK_UPDATE", "LFG_PROPOSAL_UPDATE",
    "LFG_LIST_ACTIVE_ENTRY_UPDATE", "LFG_LIST_APPLICANT_UPDATED", "UPDATE_BATTLEFIELD_STATUS", "GROUP_ROSTER_UPDATE" }

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end

local function isShown(r)
    return isWidget(r) and type(r.IsShown) == "function" and r:IsShown() == true
end

local scratch = {}
-- Vertex alpha 0 keeps a picture invisible whatever Blizzard's animation does with its alpha.
local function mute(frame)
    if not usable(frame) or type(frame.GetRegions) ~= "function" then return end
    local n = Skin.Collect(scratch, frame:GetRegions())
    for i = 1, n do
        local r = scratch[i]
        if isWidget(r) and type(r.SetVertexColor) == "function" then r:SetVertexColor(0, 0, 0, 0) end
    end
end

local function build(button)
    local eye = button.Eye
    local s = {}
    s.plate = Theme:Plate(eye, { anchor = button, inset = INSET, radius = R.surface, round = true,
        grad = Theme.grad.lift1, ring = C.hairStrong, keepRing = true })
    -- Found: a lighter gold comes and goes over the gold tile; the engine runs it.
    s.wash = Theme:Plate(eye, { anchor = button, inset = INSET, radius = R.surface, round = true,
        fill = C.lite, alpha = 0.6, ring = false, base = 3 })
    s.wash:SetShown(false)
    s.pulse = s.wash.fill:CreateAnimationGroup()
    s.pulse:SetLooping("BOUNCE")
    local a = s.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(0)
    a:SetToAlpha(1)
    a:SetDuration(0.8)
    if isWidget(eye.texture) then eye.texture:SetVertexColor(0, 0, 0, 0) end
    for _, key in ipairs(ART) do mute(eye[key]) end
    s.sign = eye:CreateTexture(nil, "OVERLAY")
    s.sign:SetTexture(SIGN)
    s.sign:SetSize(SIGN_SIZE, SIGN_SIZE)
    s.sign:SetPoint("CENTER", button, "CENTER", 0, 0)
    -- Searching: the arc turns clockwise; the engine runs it, no code per frame.
    s.arc = eye:CreateTexture(nil, "OVERLAY")
    s.arc:SetTexture(ARC)
    s.arc:SetSize(ARC_SIZE, ARC_SIZE)
    s.arc:SetPoint("CENTER", button, "CENTER", 0, 0)
    s.arc:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1)
    s.arc:Hide()
    s.spin = s.arc:CreateAnimationGroup()
    s.spin:SetLooping("REPEAT")
    local turn = s.spin:CreateAnimation("Rotation")
    turn:SetDegrees(-360)
    turn:SetDuration(ARC_SECONDS)
    looks[button] = s
    return s
end

local function anyShown(eye, keys)
    for i = 1, #keys do if isShown(eye[keys[i]]) then return true end end
    return false
end

-- Arc and pulse run only in their own state; nil (the button is hidden) stops both.
local function setState(s, state)
    if state == s.state then return end
    s.state = state
    local search, found = state == "search", state == "found"
    s.arc:SetShown(search)
    if search then s.spin:Play() else s.spin:Stop() end
    s.wash:SetShown(found)
    if found then s.pulse:Play() else s.pulse:Stop() end
end

-- State and pointer, from Blizzard's own regions. Writes only on a change.
local function paint(button)
    if not usable(button) or not usable(button.Eye) then return end
    local s = looks[button] or build(button)
    local eye = button.Eye
    -- Blizzard's Highlight: somebody applied to the own group.
    local state = "wait"
    if isShown(button.Highlight) or anyShown(eye, FOUND) then
        state = "found"
    elseif anyShown(eye, SEARCH) then
        state = "search"
    end
    local over = type(button.IsMouseOver) == "function" and button:IsMouseOver() == true
    if state == s.state and over == s.over then return end
    s.over = over
    setState(s, state)
    local fill, ring, ink = Theme.grad.lift1, C.hairStrong, C.dim
    if state == "search" then ink = C.text end
    if over then fill, ring, ink = Theme.grad.lift2, C.gold, C.text end
    if state == "found" then fill, ring, ink = C.gold, C.gold, C.pitch end
    s.plate:SetFill(fill)
    s.plate:SetRing(ring)
    s.sign:SetVertexColor(ink[1], ink[2], ink[3], 1)
end

local function theButton() return rawget(_G, "QueueStatusButton") end

function QS.Paint() ns.Debug.Guard("Skin:QueueStatus", paint, theButton()) end
function QS.LookOf(button) return looks[button] end  -- tests

-- Runs only while the button is visible.
local owner = ns.Perf.Tag({}, "Skins")
local pending = false
local function now()
    pending = false
    if QS.task then QS.Paint() end
end
local function later()
    if pending or not QS.task then return end
    pending = true
    C_Timer.After(0, now)
end
local function sync()
    local b = theButton()
    local visible = usable(b) and type(b.IsVisible) == "function" and b:IsVisible() == true
    if visible and not QS.task then
        QS.task = ns.Scheduler:Every(TICK, QS.Paint, owner)
        for _, e in ipairs(EVENTS) do ns.Events:Register(e, owner, later) end
    elseif not visible and QS.task then
        ns.Scheduler:Cancel(QS.task)
        QS.task = nil
        ns.Events:UnregisterAll(owner)
        if looks[b] then setState(looks[b], nil) end
    end
    if visible then
        QS.Paint()
        later()  -- once more after Blizzard's own OnShow (the first animation starts there)
    end
end

-- The hover box ------------------------------------------------------------------------------------
local function fontOf(fs, base, ink)
    if isWidget(fs) and type(fs.SetFontObject) == "function" then fs:SetFontObject(ns.PanelSkin.FontCopy(base, ink)) end
end

local ROLES = { "HealersFound", "TanksFound", "DamagersFound" }
local function entry(e)
    if not usable(e) or entries[e] or not isWidget(e.Title) or not isWidget(e.Status) then return end
    entries[e] = true
    fontOf(e.Title, "GameFontHighlightLarge", "text")
    fontOf(e.Status, "GameFontNormal", "dim")
    fontOf(e.SubTitle, "GameFontNormal", "inkSoft")
    fontOf(e.TimeInQueue, "GameFontNormal", "inkSoft")
    fontOf(e.AverageWait, "GameFontNormal", "inkSoft")
    fontOf(e.ExtraText, "GameFontDisableSmall", "dimmer")
    for _, key in ipairs(ROLES) do
        local role = e[key]
        if isWidget(role) then fontOf(role.Count, "GameFontHighlight", "gold") end
    end
    local line = e.EntrySeparator
    if isWidget(line) and type(line.SetColorTexture) == "function" then
        local c = C.hairStrong
        line:SetColorTexture(c[1], c[2], c[3], c[4])
    end
    -- The gold ring around the assigned spec; the round icon stays.
    if isWidget(e.AssignedSpec) then Skin.Hide(e.AssignedSpec.Border) end
end

local kids = {}
local function paintBox()
    local f = rawget(_G, "QueueStatusFrame")
    if not usable(f) then return end
    if not boxes[f] then
        -- Once is enough: Blizzard colours the NineSlice on load and never sets its alpha.
        Skin.Hide(f.NineSlice)
        boxes[f] = Theme:Plate(f, { radius = R.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, lit = true,
            keepRing = true })
    end
    -- The opacity of the tooltips (page "Tooltips"), read on every opening.
    local o = ns.Config:Get("tooltips")
    boxes[f]:SetFill(Theme.grad.surfTip, o and o.alpha)
    if type(f.GetChildren) ~= "function" then return end
    local n = Skin.Collect(kids, f:GetChildren())
    for i = 1, n do entry(kids[i]) end
end
function QS.BoxPlate(f) return boxes[f] end  -- tests
function QS.EntryDone(e) return entries[e] == true end

Skin:Register("QueueStatus", "Blizzard_QueueStatusFrame", function()
    if QS.on then return end
    local button = theButton()
    if not usable(button) or not usable(button.Eye) then return end
    QS.on = true
    build(button)
    -- BoroUI's own child in the button reports its show and hide.
    ns.CharacterSkin.Probe(button, sync, sync)
    sync()
    local box = rawget(_G, "QueueStatusFrame")
    if usable(box) then
        QS.box = ns.PanelSkin.Watcher("QueueStatus", paintBox, BOX_EVENTS)
        QS.box.Attach(box)
    end
end)
