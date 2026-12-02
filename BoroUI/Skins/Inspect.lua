local _, ns = ...
local L = ns.L

-- The inspect window (Blizzard_InspectUI; Forever: Camelot/Blizzard_InspectUI.xml with the side
-- tabs character, PvP, guild and Camelot/InspectPaperDollFrame.xml) in the character window's
-- look, with quality ring and item level on every slot and Blizzard's average in the head.
-- Hard limit as in Skins/Character.lua. BoroUI never asks the server for an inspect itself
-- (no NotifyInspect: the server answers a few requests only, a second asker breaks Blizzard's
-- own window); it waits for INSPECT_READY of the unit Blizzard's window asked for. Items the
-- client has not loaded yet come with GET_ITEM_INFO_RECEIVED; the slots are read again then.
-- Retail's inspect window keeps the generic window skin; ring and level work there too.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget
local IsPlain = ns.IsPlain
local CS = ns.CharacterSkin
local SL = ns.CharacterSlots

local I = {}
ns.InspectSkin = I

local watch = ns.Perf.Tag({}, "Skins")
local head
local MODEL_ART = { "BorderTopLeft", "BorderTopRight", "BorderBottomLeft", "BorderBottomRight", "BorderLeft",
    "BorderRight", "BorderTop", "BorderBottom", "BorderBottom2" }

local function unit()
    local win = rawget(_G, "InspectFrame")
    local u = isWidget(win) and win.unit
    return IsPlain(u) and type(u) == "string" and u or nil
end

-- The unit whose gear may be read: only after the server's answer for it has arrived.
function SL.InspectUnit()
    return I.ready and unit() or nil
end

function I.Average()
    local u = SL.InspectUnit()
    if not u or not SL.Config().inspect then return nil end
    local get = C_PaperDollInfo and C_PaperDollInfo.GetInspectItemLevel
    local v = type(get) == "function" and get(u)
    if not IsPlain(v) or type(v) ~= "number" or v <= 0 then return nil end
    return math.floor(v)
end

local function paintHead(doll)
    if not head then
        if not isWidget(doll) then return end
        head = CreateFrame("Frame", nil, doll)
        head:SetSize(90, 24)
        head:SetPoint("TOPRIGHT", doll, "TOPRIGHT", -14, -30)
        head.level = Theme:Text(head, Theme.fs.lg, C.gold, "section")
        head.level:SetPoint("RIGHT", head, "RIGHT", 0, 0)
        head.label = Theme:Text(head, nil, C.dimmer, "hint")
        head.label:SetPoint("RIGHT", head.level, "LEFT", -5, -1)
        head.label:SetText(L("GS"))
        I.head = head
    end
    local avg = I.Average()
    head.level:SetText(avg and tostring(avg) or "")
    head.label:SetShown(avg and true or false)
end

local function slots()
    for _, name in ipairs(SL.NAMES) do
        local b = rawget(_G, "Inspect" .. name .. "Slot")
        if CS.Free(b) and CS.Once(b) then SL.Adopt(b, "inspect") end
    end
    SL.Hook("InspectPaperDollItemSlotButton_Update")
end

local function model()
    local m = rawget(_G, "InspectModelFrame")
    if not isWidget(m) then return end
    CS.Model(m)
    for _, key in ipairs(MODEL_ART) do Skin.Hide(rawget(_G, "InspectModelFrame" .. key)) end
    Skin.Hide(rawget(_G, "InspectModelFrameBackgroundOverlay"))
end

function I.Paint()
    local win = rawget(_G, "InspectFrame")
    if not isWidget(win) then return end
    if I.forever then
        CS.Window(win, "InspectFrame")
        CS.Rail(win.ModeTabs)
        model()
        Skin.Font(rawget(_G, "InspectLevelText"), "label", C.inkSoft)
        local doll = rawget(_G, "InspectPaperDollFrame")
        if isWidget(doll) then CS.Button(doll.ViewButton) end
        CS.PvP(rawget(_G, "InspectPVPFrame"))
        local guild = rawget(_G, "InspectGuildFrame")
        if isWidget(guild) then
            Skin.Font(guild.guildName, "section", C.text)
            Skin.Font(guild.guildLevel, "label", C.inkSoft)
            Skin.Font(guild.guildNumMembers, "label", C.inkSoft)
        end
    end
    slots()
    SL.Refresh("inspect")
    paintHead(rawget(_G, "InspectPaperDollFrame"))
end

local pending = false
local function paint() ns.Debug.Guard("Skin:InspectFrame", I.Paint) end
local function now()
    pending = false
    if I.open then paint() end
end
local function later()
    if pending or not I.open then return end
    pending = true
    C_Timer.After(0, now)
end

-- The answer for the unit Blizzard's window asked for. GUIDs of players are plain; should one
-- ever be secret it is not compared, the shown window then counts as the one answered.
local function ready(_, _, guid)
    local u = unit()
    if not u then return end
    local own = type(UnitGUID) == "function" and UnitGUID(u)
    if IsPlain(own) and IsPlain(guid) and own ~= guid then return end
    I.ready = true
    if I.open then paint() end
end

local function open()
    local was = I.open
    I.open = true
    paint()
    later()
    if was then return end
    for _, e in ipairs({ "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP", "GET_ITEM_INFO_RECEIVED" }) do
        ns.Events:Register(e, watch, later)
    end
end
local function close()
    I.open, I.ready = false, false
    ns.Events:UnregisterAll(watch)
end
I.Open, I.Close = open, close

Skin:Register("InspectFrame", "Blizzard_InspectUI", function()
    local win = rawget(_G, "InspectFrame")
    if not isWidget(win) then return end
    I.on = true
    I.forever = isWidget(win.ModeTabs)
    if not I.forever then Skin.Window(win) end
    I.ready = false
    I.Paint()
    ns.Events:Register("INSPECT_READY", I, ready)
    -- Blizzard shows the window when the answer arrives and hides it when the unit changes.
    CS.Probe(win, open, close)
    for _, name in ipairs({ "InspectPaperDollFrame", "InspectPVPFrame", "InspectGuildFrame" }) do
        CS.Probe(rawget(_G, name), later)
    end
    if type(win.IsShown) == "function" and win:IsShown() then open() end
end)
