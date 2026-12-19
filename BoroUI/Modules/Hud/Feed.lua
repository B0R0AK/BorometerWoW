local _, ns = ...
local L = ns.L

-- Feed: loot, money, experience and reputation as quiet lines in a window of its own, with
-- this session's gold and experience per hour under them. Off until switched on.
-- The game may hide a chat line's text from addons (secret value): the line is handed to
-- the message frame unchanged and never read.
local M = {}
ns.Feed = M
local Theme = ns.Theme
local C = Theme.color
local NB = "\194\160"

ns.Config:Register("feed", {
    enabled = false,
    width = 320, lines = 6, size = 12,
    loot = true, money = true, xp = true, rep = true, currency = true,
    ownOnly = true,     -- loot of other players stays out
    fade = true, hold = 20,   -- lines fade after `hold` seconds
    plate = false, alpha = 0.6,
    sums = true,        -- the session line under the feed
})

-- Chat event -> the switch it belongs to and the colour of its lines.
local KINDS = {
    CHAT_MSG_LOOT = { "loot", "text" },
    CHAT_MSG_MONEY = { "money", "gold" },
    CHAT_MSG_CURRENCY = { "currency", "text" },
    CHAT_MSG_COMBAT_XP_GAIN = { "xp", "lite" },
    CHAT_MSG_COMBAT_FACTION_CHANGE = { "rep", "inkSoft" },
}
M.KINDS = KINDS

local PAD, FOOT = 8, 18
local holder, plate, log, foot, rule
local session = { start = nil, money = nil }   -- never saved
local ticker

local function cfg() return ns.Config:Get("feed") end
local function num(v) return ns.IsPlain(v) and type(v) == "number" and v or nil end

-- "+3 g 12 s" for an amount of copper.
local function coins(copper)
    local sign = copper < 0 and "−" or "+"
    copper = math.abs(copper)
    local g, s = math.floor(copper / 10000), math.floor(copper / 100) % 100
    if g > 0 then return ("%s%d" .. NB .. "g %d" .. NB .. "s"):format(sign, g, s) end
    return ("%s%d" .. NB .. "s"):format(sign, s)
end

-- The session line: money won or lost since login and experience per hour.
local function sums()
    if not foot or not foot:IsShown() then return end
    local now = GetTime()
    local money = num(GetMoney())
    if money and not session.money then session.start, session.money = now, money end
    local parts = {}
    if money and session.money then parts[#parts + 1] = coins(money - session.money) end
    local D = ns.XPData
    local perHour = D and D.PerHour and D.PerHour(now)
    if perHour then parts[#parts + 1] = L("%s EP/Std"):format(Theme.Short(perHour)) end
    foot.value:SetText(table.concat(parts, "  ·  "))
end
M.Sums = sums

local function onMessage(_, event, text, _, _, _, _, _, _, _, _, _, _, guid)
    local kind = KINDS[event]
    local o = cfg()
    if not kind or not o[kind[1]] then return end
    -- Whose loot it is can be read only while the game does not hide it.
    if event == "CHAT_MSG_LOOT" and o.ownOnly and ns.IsPlain(guid) and guid ~= "" and guid ~= UnitGUID("player") then return end
    local c = C[kind[2]]
    log:AddMessage(text, c[1], c[2], c[3])
end
M.OnMessage = onMessage

local function build()
    holder = CreateFrame("Frame", "BoroUIFeed", UIParent)
    holder:SetFrameStrata("LOW")
    plate = Theme:Plate(holder, { radius = Theme.radius.control, fill = C.pitch, alpha = 0.6, ring = C.hair })
    log = CreateFrame("ScrollingMessageFrame", nil, holder)
    log:SetJustifyH("LEFT")
    log:SetInsertMode("BOTTOM")
    -- Only the wheel: clicks go through to the world.
    log:EnableMouseWheel(true)
    log:SetScript("OnMouseWheel", function(self, delta)
        if delta > 0 then self:ScrollUp() else self:ScrollDown() end
    end)
    foot = CreateFrame("Frame", nil, holder)
    foot:SetHeight(FOOT)
    foot:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", PAD, 2)
    foot:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -PAD, 2)
    foot.label = Theme:Text(foot, Theme.fs.micro, C.dim, "labelBold")
    foot.label:SetPoint("LEFT", foot, "LEFT", 0, 0)
    foot.label:SetText(L("Sitzung"):upper())
    foot.value = Theme:Text(foot, Theme.fs.sm, C.gold, "labelBold")
    foot.value:SetPoint("RIGHT", foot, "RIGHT", 0, 0)
    rule = holder:CreateTexture(nil, "ARTWORK")
    rule:SetTexture(Theme.bar)
    rule:SetVertexColor(C.hairStrong[1], C.hairStrong[2], C.hairStrong[3], C.hairStrong[4])
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", foot, "TOPLEFT", 0, 1)
    rule:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT", 0, 1)
    ns.Mover:Register(holder, "Feed", { "BOTTOMLEFT", "BOTTOMLEFT", 40, 300 }, "Feed")
    M.holder, M.log, M.foot = holder, log, foot
end

function M:Apply()
    local o = cfg()
    ns.Events:UnregisterAll(M)
    if ticker then
        ns.Scheduler:Cancel(ticker)
        ticker = nil
    end
    if not o.enabled then
        if holder then holder:Hide() end
        return
    end
    if not holder then build() end
    local line = o.size + 4
    local bottom = o.sums and (FOOT + 6) or PAD
    holder:SetSize(o.width, o.lines * line + PAD + bottom)
    plate:SetShown(o.plate)
    plate:SetFill(C.pitch, o.alpha)
    log:ClearAllPoints()
    log:SetPoint("TOPLEFT", holder, "TOPLEFT", PAD, -PAD)
    log:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -PAD, bottom)
    log:SetFont(Theme.body, o.size, "")
    Theme:ApplyShadow(log, 1, 0.9)
    log:SetSpacing(4)
    log:SetMaxLines(120)
    log:SetFading(o.fade)
    log:SetTimeVisible(o.hold)
    log:SetFadeDuration(2)
    foot:SetShown(o.sums)
    rule:SetShown(o.sums)
    holder:Show()
    for event in pairs(KINDS) do ns.Events:Register(event, M, onMessage) end
    if o.sums then
        ns.Events:Register("PLAYER_MONEY", M, sums)
        ns.Events:Register("PLAYER_XP_UPDATE", M, sums)
        ticker = ns.Scheduler:Every(30, sums, M)
        sums()
    end
end

ns.Events:Register("PLAYER_LOGIN", M, function() M:Apply() end)
