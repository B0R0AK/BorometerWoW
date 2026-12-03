local _, ns = ...

-- ChatSpotlight (third-party; wish 01.12.2026, redesigned 02.12.2026 in the picture of BoroUI's
-- chat, Skins/ChatCard.lua and Skins/Chattynator.lua). Its source is not public (searched
-- 02.12.2026: no repository, not in the UI package tools/fetch-refs.sh reads); what is known comes
-- from the user's frame stacks:
--   ChatSpotlightDisplay            the holder of the message cards
--   its unnamed children            one card per message: a Center texture (the background, whose
--                                   alpha ChatSpotlight sets itself), a frame `rim` with a
--                                   NineSlice border, a flair and the sender's name
--   ChatSpotlightSettingsBlizzard   the options window, a ButtonFrameTemplate with an Inset, built
--                                   on its first open
-- Nothing else is assumed. A card becomes a BoroUI card: ChatSpotlight's background and border are
-- emptied, a comb plate with a hairline and the light edge lies under the message, with the
-- opacity of the chat page (`chatskin.alpha`). The sender's name, if the card has a font string
-- `name`, takes BoroUI's semibold face in its own size and colour (the colour says which channel).
-- Text, channel colours, flair and the timer stay ChatSpotlight's. The options window goes through
-- the walk by structure (Skins/Walk.lua), like Platynator's.
-- Hookless since 02.12.2026 (before: hooksecurefunc on SetAlpha of the background and the border):
-- no field in ChatSpotlight's tables, no hooksecurefunc, no HookScript, no SetScript. Art the
-- addon shows again by alpha is emptied (SetTexture(nil)) instead of watched. Cards are made when
-- messages come in, so the display is looked over one frame and a quarter second after chat
-- events and mouse releases ("Send test" in the options). The events only say "look now": no
-- message, sender or channel is read or compared (they can be secret in 12.x).
local Skin = ns.Skin
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius
local isWidget = Skin.IsWidget

local SP = {}
ns.ChatSpotlightSkin = SP

local cards = setmetatable({}, { __mode = "k" })  -- card -> { plate, alpha, named }

local function usable(f)
    return isWidget(f) and not (type(f.IsForbidden) == "function" and f:IsForbidden())
end
local function isTexture(r)
    return usable(r) and type(r.IsObjectType) == "function" and r:IsObjectType("Texture")
end
local function isText(r)
    return usable(r) and type(r.SetFont) == "function" and type(r.GetFont) == "function"
end

local regionScratch, childScratch = {}, {}   -- reused lists (Skin.Collect), no table per pass

-- ChatSpotlight's own art: emptied and at alpha 0, so an alpha the addon sets again shows nothing.
local function empty(art)
    if not usable(art) or type(art.SetAlpha) ~= "function" then return end
    if isTexture(art) then
        art:SetTexture(nil)
    elseif type(art.GetRegions) == "function" then
        local n = Skin.Collect(regionScratch, art:GetRegions())
        for i = 1, n do
            local r = regionScratch[i]
            if isTexture(r) then r:SetTexture(nil) end
        end
    end
    art:SetAlpha(0)
end

local function opacity()
    local a = ns.Config:Get("chatskin").alpha
    return ns.IsPlain(a) and type(a) == "number" and a or 0.82
end

local function card(f)
    if not usable(f) then return end
    local rim = usable(f.rim) and f.rim or nil
    if not (rim or isWidget(f.Center)) then return end  -- not a message card
    local c = cards[f]
    if not c then
        c = {}
        c.plate = Theme:Plate(f, { radius = R.popover, fill = C.comb, ring = C.hairStrong, lit = true })
        cards[f] = c
    end
    -- Again in every pass: a card that is used again gets its background back from ChatSpotlight.
    if rim then empty(rim.NineSlice) end
    empty(f.Center)
    local a = opacity()
    if c.alpha ~= a then
        c.alpha = a
        c.plate:SetFill(C.comb, a)
    end
    -- The head of a card: the sender in BoroUI's semibold face. Size, flags and colour stay.
    local name = f.name
    if isText(name) and not c.named then
        local _, size, flags = name:GetFont()
        if ns.IsPlain(size) and type(size) == "number" and size > 0 then
            c.named = true
            name:SetFont(Theme.bodyBold, size, type(flags) == "string" and flags or "")
        end
    end
end
function SP.Card(f) return cards[f] end  -- tests

-- Every card there is. Nothing happens without the display (the addon is missing or has not built it).
function SP.Paint()
    local display = rawget(_G, "ChatSpotlightDisplay")
    if not usable(display) or type(display.GetChildren) ~= "function" then return end
    -- Every chat message and every mouse click runs this twice for the whole session (performance
    -- review 03.12.2026): the list is reused, and a card BoroUI knows already that lies hidden in
    -- the addon's pool is left out. Used again it is shown, and the pass after that message paints it.
    local n = Skin.Collect(childScratch, display:GetChildren())
    for i = 1, n do
        local child = childScratch[i]
        if not (cards[child] and type(child.IsShown) == "function" and not child:IsShown()) then
            ns.Debug.Guard("Skin:ChatSpotlight:card", card, child)
        end
    end
end
function SP.IsOn() return SP.on == true end
-- The chat page changed the opacity.
function SP.Refresh()
    if SP.on then SP.Paint() end
end

-- The options window: BoroUI's card under it, its controls by structure, painted again one frame
-- after mouse presses while it is open (Skins/Platynator.lua does the same for its windows).
function SP.Window(win)
    if not usable(win) then return end
    ns.PlatynatorSkin.Adopt(win, "ChatSpotlight")
end

-- One pass per frame however many messages arrive (no closure or timer per message), and one more
-- a little later for cards the addon builds with a delay.
local soon, late = false, false
local function passSoon() soon = false SP.Paint() end
local function passLate() late = false SP.Paint() end
local function later()
    if not soon then
        soon = true
        C_Timer.After(0, passSoon)
    end
    if not late then
        late = true
        C_Timer.After(0.25, passLate)
    end
end

local CHAT_EVENTS = { "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_SAY", "CHAT_MSG_YELL",
    "CHAT_MSG_EMOTE", "CHAT_MSG_CHANNEL" }

local owner = ns.Perf.Tag({}, "Skins")
Skin:Register("ChatSpotlight", "ChatSpotlight", function()
    SP.on = true
    SP.Paint()
    -- The handlers take no arguments: what a message says never reaches this file.
    local function look() later() end
    for _, e in ipairs(CHAT_EVENTS) do ns.Events:Register(e, owner, look) end
    -- "Send test" in the options builds cards without a chat event.
    ns.Events:Register("GLOBAL_MOUSE_UP", owner, look)
    Skin.Await("ChatSpotlightSettingsBlizzard", SP.Window)
end)
