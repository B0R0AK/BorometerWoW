local _, ns = ...

-- ChatSpotlight: its message cards as BoroUI cards, the sender in BoroUI's face, its options window by structure.
-- Hookless: no field, hook or script; the addon's art is emptied instead of watched.
-- Chat events only say "look now": no message, sender or channel is read or compared (can be secret).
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

-- The addon's own art: emptied and at alpha 0.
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
    -- Again in every pass: a reused card gets its background back from the addon.
    if rim then empty(rim.NineSlice) end
    empty(f.Center)
    local a = opacity()
    if c.alpha ~= a then
        c.alpha = a
        c.plate:SetFill(C.comb, a)
    end
    -- The head of a card: the sender in BoroUI's semibold face; size and colour stay.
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

-- Every card there is. Nothing happens without the display.
function SP.Paint()
    local display = rawget(_G, "ChatSpotlightDisplay")
    if not usable(display) or type(display.GetChildren) ~= "function" then return end
    -- Reused list; a known card that lies hidden in the addon's pool is left out.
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

-- The options window: BoroUI's card, controls by structure, repainted after mouse presses while open.
function SP.Window(win)
    if not usable(win) then return end
    ns.PlatynatorSkin.Adopt(win, "ChatSpotlight")
end

-- One pass per frame however many messages arrive, and one more a little later.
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
