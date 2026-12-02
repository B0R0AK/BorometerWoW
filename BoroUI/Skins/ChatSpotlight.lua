local _, ns = ...

-- ChatSpotlight (wish 01.12.2026). Its source is not found publicly; names from the user's frame
-- stacks: the options window ChatSpotlightSettingsBlizzard (ButtonFrameTemplate with an Inset,
-- built on first open) and the message cards, unnamed children of ChatSpotlightDisplay, each with
-- a Center texture (its background), a rim frame with a NineSlice border, flair and name.
-- Cards become Borometer cards: the rim's border and the background give way to a comb plate with
-- a hairline. Text, channel colours, font and the timer stay ChatSpotlight's. Cards are made when
-- messages come in, so the display is looked over after chat events (a child count, cheap).
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local isWidget = Skin.IsWidget

local busy = false
local function stayHidden(region, alpha)
    if busy or alpha == 0 then return end
    busy = true
    region:SetAlpha(0)
    busy = false
end
local hidden = setmetatable({}, { __mode = "k" })
local function hide(region)
    if not isWidget(region) or hidden[region] then return end
    hidden[region] = true
    region:SetAlpha(0)
    hooksecurefunc(region, "SetAlpha", stayHidden)
end

local cards = setmetatable({}, { __mode = "k" })
local function card(f)
    if not isWidget(f) or cards[f] then return end
    if not (isWidget(f.rim) or isWidget(f.Center)) then return end
    cards[f] = true
    if isWidget(f.rim) then hide(f.rim.NineSlice) end
    hide(f.Center)
    Theme:Plate(f, { radius = Theme.radius.control, fill = C.comb, alpha = 0.85, ring = C.hairStrong })
end

local seen = 0
local function cardsOf(display)
    local n = display:GetNumChildren()
    if n == seen then return end
    seen = n
    for i = 1, n do
        local child = select(i, display:GetChildren())
        ns.Debug.Guard("Skin:ChatSpotlight:card", card, child)
    end
end

local CHAT_EVENTS = { "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_SAY", "CHAT_MSG_YELL",
    "CHAT_MSG_EMOTE", "CHAT_MSG_CHANNEL" }

local owner = ns.Perf.Tag({}, "Skins")
Skin:Register("ChatSpotlight", "ChatSpotlight", function()
    local function watch(display)
        cardsOf(display)
        -- The card is built in ChatSpotlight's own handler of the same event; look one frame later.
        -- One pass per frame however many messages arrive (no closure or timer per message).
        local pending = false
        local function pass() pending = false cardsOf(display) end
        local function later()
            if pending then return end
            pending = true
            C_Timer.After(0, pass)
        end
        for _, e in ipairs(CHAT_EVENTS) do ns.Events:Register(e, owner, later) end
        -- "Send test" in the options builds cards without a chat event.
        ns.Events:Register("GLOBAL_MOUSE_UP", owner, later)
    end
    Skin.Await("ChatSpotlightDisplay", watch)
    Skin.Await("ChatSpotlightSettingsBlizzard", function(f)
        Skin.Window(f, {})
    end)
end)
