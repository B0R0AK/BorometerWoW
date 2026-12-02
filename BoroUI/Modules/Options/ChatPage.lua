local _, ns = ...

-- The page "Chat" (key "chat"; redesign 02.12.2026 like the pages of "Boroframes", wish: "dass
-- jeder Button klar ist, was er macht"): Blizzard's chat in BoroUI's look (Skins/Chat.lua). A small
-- page: the head with the chat skin's switch and the move tile, two cards. No areas.
local P = {}
ns.ChatPage = P

local function cfgGet(key) return function() return ns.Config:Get("chatskin")[key] end end
local function cfgSet(key) return function(v) ns.Config:Get("chatskin")[key] = v end end
local function pct(v) return ("%d\194\160%%"):format(math.floor(v * 100 + 0.5)) end

-- The chat skin's switch is its entry on the page "Skins" (Core/Skin.lua, skins.enabled.Chat).
local function skinOn() return ns.Config:Get("skins").enabled.Chat ~= false end

function P.Build()
    local Head = ns.PageHead
    local Skin = ns.Skin
    local function chat() if Skin.ApplyChat then Skin.ApplyChat() end end
    local s, f = Head.Sheet({
        page = "chat",
        switch = { label = "Chat im BoroUI-Look", get = skinOn,
            set = function(v) ns.Config:Get("skins").enabled.Chat = v and true or false end,
            hint = "Blizzards Chatfenster, Reiter und Eingabe in BoroUIs Karte. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            { "move", "Chat verschieben", "Den Chat an seinen Platz ziehen; die Größe bleibt Blizzards Griff unten rechts",
                function() if ns.Hub then ns.Hub:ToggleMovers() end end },
        },
    })

    s.section("Chatfenster", "Karte und Kopfband aller Chatfenster")
    s.row("Deckkraft", ns.UI.Stepper(f, cfgGet("alpha"), cfgSet("alpha"), 0, 1, 0.05, pct, chat))
    s.check("Kopfband mit den Reitern", cfgGet("head"), cfgSet("head"), chat)
    s.section("Schrift")
    s.check("BoroUI-Schrift (Ausschalten wirkt nach dem Neuladen)", cfgGet("font"), cfgSet("font"), chat)
    s.note("Schriftgröße: Blizzards Menü am Reiter des Chats. Mit Chattynator bleibt der Chat dessen eigener; "
        .. "„Chat verschieben“ gilt nur, solange „Blizzard-Rahmen → Chat“ an ist.")
    return Head.Finish(s, f, nil)
end
