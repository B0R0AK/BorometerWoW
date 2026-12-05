local _, ns = ...

-- The group finder eye and its hover box: a round tile with BoroUI's own eye sign, gold on "found".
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
    -- The gold wash of the alert: a second fill over the tile, breathing through the engine.
    s.wash = Theme:Plate(eye, { anchor = button, inset = INSET, radius = R.surface, round = true,
        fill = C.pickWash, ring = false, base = 3 })
    s.wash:SetShown(false)
    s.pulse = s.wash.fill:CreateAnimationGroup()
    s.pulse:SetLooping("BOUNCE")
    local a = s.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(0.35)
    a:SetToAlpha(1)
    a:SetDuration(0.8)
    if isWidget(eye.texture) then eye.texture:SetVertexColor(0, 0, 0, 0) end
    for _, key in ipairs(ART) do mute(eye[key]) end
    s.sign = eye:CreateTexture(nil, "OVERLAY")
    s.sign:SetTexture(SIGN)
    s.sign:SetSize(SIGN_SIZE, SIGN_SIZE)
    s.sign:SetPoint("CENTER", button, "CENTER", 0, 0)
    -- While searching the sign breathes slowly; the engine runs it, no code per frame.
    s.breath = s.sign:CreateAnimationGroup()
    s.breath:SetLooping("BOUNCE")
    local b = s.breath:CreateAnimation("Alpha")
    b:SetFromAlpha(1)
    b:SetToAlpha(0.4)
    b:SetDuration(1.4)
    if b.SetSmoothing then b:SetSmoothing("IN_OUT") end
    looks[button] = s
    return s
end

-- Alert and pointer, from Blizzard's own regions. Writes only on a change.
local function paint(button)
    if not usable(button) or not usable(button.Eye) then return end
    local s = looks[button] or build(button)
    local eye = button.Eye
    local hot = isShown(button.Highlight)
    for i = 1, #FOUND do hot = hot or isShown(eye[FOUND[i]]) end
    local over = type(button.IsMouseOver) == "function" and button:IsMouseOver() == true
    if hot ~= s.hot then
        s.hot = hot
        s.wash:SetShown(hot)
        if hot then s.pulse:Play() else s.pulse:Stop() end
    end
    local searching = false
    if not hot then
        for i = 1, #SEARCH do searching = searching or isShown(eye[SEARCH[i]]) end
    end
    if searching ~= s.searching then
        s.searching = searching
        if searching then s.breath:Play() else s.breath:Stop() end
    end
    if over ~= s.over then
        s.over = over
        s.plate:SetFill(over and Theme.grad.lift2 or Theme.grad.lift1)
    end
    -- The sign: gold when a group is found, light under the mouse, soft otherwise.
    local ink = hot and C.gold or (over and C.text or C.inkSoft)
    if ink ~= s.ink then
        s.ink = ink
        s.sign:SetVertexColor(ink[1], ink[2], ink[3], 1)
    end
    local ring = hot and C.gold or (over and C.amber or C.hairStrong)
    if ring ~= s.ring then
        s.ring = ring
        s.plate:SetRing(ring)
    end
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
