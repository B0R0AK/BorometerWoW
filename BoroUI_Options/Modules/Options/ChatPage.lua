local ns = BoroUI_NS

-- Settings page "Chat", a flat page: background, tabs and buttons, input line, font, behaviour.
local P = {}
ns.ChatPage = P

-- Mover ids to areas.
function P.AreaOf(id)
    if id == "Holder_chat" then return "look" end
end

local function cfg() return ns.Config:Get("chatskin") end
local function cfgGet(key) return function() return cfg()[key] end end
local function cfgSet(key) return function(v) cfg()[key] = v end end
local pct = ns.Theme.Pct

local SHOW = { { "always", "Immer" }, { "hover", "Maus darüber" }, { "never", "Nie" } }
-- Blizzard's CVars (settings of the game): flipped out of combat.
local function cvar(name) return function() return GetCVar(name) end end
local function setCvar(name)
    return function(v) ns.Combat:Defer(SetCVar, name, v) end
end
local function stamp(key, fallback) return rawget(_G, key) or fallback end

local function chat()
    if ns.Skin.ApplyChat then ns.Skin.ApplyChat() end
    -- Chattynator's windows follow this page.
    if ns.ChattynatorSkin then ns.ChattynatorSkin.Refresh() end
    -- ChatSpotlight's cards take the opacity.
    if ns.ChatSpotlightSkin then ns.ChatSpotlightSkin.Refresh() end
end

local function look(s, f)
    local UI = ns.UI
    s.area("look", "Aussehen")
    s.section("Hintergrund", "Was hinter den Nachrichten liegt")
    s.row("Hintergrund", UI.Choice(f, { { "card", "BoroUI-Karte" }, { "head", "Nur Kopf" }, { "fade", "Verlauf" },
        { "none", "Ohne" } }, cfgGet("surface"), cfgSet("surface"), chat))
    s.note("„Verlauf“: dunkel unter den unteren Zeilen, nach oben auslaufend, ohne Kasten. „Nur Kopf“: nur die "
        .. "Reiterzeile hat eine Platte. „Ohne“: der Text steht frei über der Welt, die Kontur hält ihn lesbar.")
    -- ChatSpotlight's cards take the opacity without a surface too.
    s.needs(function() return cfg().surface ~= "none" or C_AddOns.IsAddOnLoaded("ChatSpotlight") end, "Hintergrund")
    s.row("Deckkraft", UI.Stepper(f, cfgGet("alpha"), cfgSet("alpha"), 0, 1, 0.05, pct, chat))
    s.needs(nil)
    s.check("Kopfband mit den Reitern", cfgGet("head"), cfgSet("head"), chat)
    s.note("Das Kopfband gilt für die BoroUI-Karte: die Reiterzeile als dunkleres Band oben in der Karte.")
    if C_AddOns.IsAddOnLoaded("Chattynator") then
        s.row("Reiter und Knöpfe von Chattynator", UI.Choice(f, { { "plate", "Mit Platte" }, { "poster", "Plakat" } },
            cfgGet("tabStyle"), cfgSet("tabStyle"), chat))
        s.note("„Plakat“: ohne Platten, Reiternamen in Großbuchstaben, der gewählte Reiter auf einer schräg "
            .. "geschnittenen Fahne mit Goldkante.")
    end
    s.more(true)
    s.row("Hintergrund zeigen", UI.Choice(f, { { "always", "Immer" }, { "hover", "Maus darüber" } },
        cfgGet("surfaceShow"), cfgSet("surfaceShow"), chat))
end

local function parts(s, f)
    local UI = ns.UI
    -- One choice for one or several parts: it shows a step only when all of them agree.
    local function row(label, keys, set)
        s.row(label, UI.Choice(f, SHOW, function()
            local list = cfg().parts
            for _, k in ipairs(keys) do if list[k] ~= list[keys[1]] then return nil end end
            return list[keys[1]]
        end, function(v)
            local list = cfg().parts
            for _, k in ipairs(keys) do list[k] = v end
            if set then set(list, v) end
        end, chat))
    end
    s.area("parts", "Teile")
    s.section("Reiter und Knöpfe", "„Maus darüber“ blendet weich ein, wenn der Zeiger auf dem Chat ruht, und wieder aus, wenn er geht")
    if C_AddOns.IsAddOnLoaded("Chattynator") then
        s.note("Chattynator ist geladen: Diese Schalter gelten für Blizzards Chat. Wann Reiter und Knöpfe von Chattynator zu "
            .. "sehen sind und wo seine Eingabezeile steht, stellst du in dessen Einstellungen ein (Zahnrad am Chat).")
    end
    row("Reiter", { "tabs" })
    s.note("„Nie“ blendet einen Teil ganz aus. Fenster wechseln und einstellen geht nur mit sichtbaren Reitern (Rechtsklick auf einen Reiter).")
    row("Chat-Knöpfe", { "social", "channel", "tts", "menu", "minimize", "resize" })
    s.note("Soziales, Sprachchat und Kanäle, Text-zu-Sprache, Chat-Menü, dazu Minimieren und Größen-Griff abgerissener "
        .. "Fenster. Ohne sie: Taste O, Rechtsklick auf einen Reiter → Einstellungen → Kanäle, /tts, /s, /p, /g …; die "
        .. "Sprache wählt nur das Menü.")
    -- The arrows come only with "Immer": BoroUI's default is thumb and "Zum Ende" without them.
    row("Scroll-Leiste", { "thumb", "bottom" }, function(list, v) list.arrows = v == "always" and v or "never" end)
    s.note("Daumen und „Zum Ende“, bei „Immer“ auch die Pfeile. Bei „Maus darüber“ zeigt sich „Zum Ende“ auch, solange der "
        .. "Chat hochgescrollt ist. Das Mausrad scrollt immer.")
    -- Copying from the chat.
    row("Kopieren-Knopf", { "copy" })
    s.also("Kopieren-Knopf am Chat")
    s.also("Aus dem Chat kopieren")
    s.note("Oben rechts am Chatfenster: die letzten Zeilen als markierbarer Text. BoroUI liest den Chat nur. Was das Spiel im "
        .. "Kampf oder in Instanzen schützt, steht als „[geschützte Zeile]“ da; danach holt „Aktualisieren“ den Text nach.")
    P.openCopy = s.action("Kopierfenster öffnen", 200, "Auch mit /boro copy; Strg+A markiert alles, Strg+C kopiert",
        function() if ns.ChatCopy then ns.ChatCopy.Open() end end)

    s.area("input", "Eingabe")
    s.section("Eingabezeile", "Die Zeile, in die man tippt")
    s.row("Stil", UI.Choice(f, { { "plate", "Platte" }, { "line", "Nur Linie" }, { "none", "Ohne" } },
        cfgGet("input"), cfgSet("input"), chat))
    s.note("Mit dem Fokus wird Rand oder Linie gold.")
    s.row("Platz", UI.Choice(f, { { "below", "Unter dem Chat" }, { "above", "Über dem Chat" } },
        cfgGet("inputPos"), cfgSet("inputPos"), chat))
    s.row("Eingabe zeigen", UI.Choice(f, { { "im", "Nur beim Tippen" }, { "classic", "Immer (klassisch)" } },
        cvar("chatStyle"), setCvar("chatStyle"), chat))
    s.note("Einstellung des Spiels")
end

local function font(s, f)
    local UI = ns.UI
    s.area("look", "Aussehen")
    s.section("Schrift")
    s.check("BoroUI-Schrift", cfgGet("font"), cfgSet("font"), chat)
    s.reload()
    s.needs(function() return cfg().font ~= false end, "BoroUI-Schrift")
    s.row("Schriftgröße", UI.Stepper(f, cfgGet("size"), cfgSet("size"), 0, 24, 1, function(v)
        return v == 0 and ns.L("Wie im Reiter-Menü") or ("%d pt"):format(v)
    end, chat))
    s.note("Schriftart und Kontur kommen aus „Aussehen für alles“. Größe „Wie im Reiter-Menü“: Blizzards Größe je Fenster "
        .. "(Rechtsklick auf den Reiter → Schriftgröße).")
    s.needs(nil)
    s.row("Text verblasst nach", UI.Choice(f, { { "30", "30 s" }, { "blizz", "2 min" }, { "never", "Nie" } },
        cfgGet("fadeText"), cfgSet("fadeText"), chat))
end

local function behaviour(s, f)
    local UI = ns.UI
    s.area("behavior", "Verhalten")
    s.section("Verhalten", "Einstellungen des Spiels; BoroUI schaltet sie nur um, außerhalb des Kampfes")
    s.row("Zeitstempel", UI.Choice(f, { { "none", "Keine" },
        { stamp("TIMESTAMP_FORMAT_HHMM_24HR", "%H:%M "), "15:27" },
        { stamp("TIMESTAMP_FORMAT_HHMMSS_24HR", "%H:%M:%S "), "15:27:32" },
        { stamp("TIMESTAMP_FORMAT_HHMM_AMPM", "%I:%M %p "), "03:27 PM" } },
        cvar("showTimestamps"), setCvar("showTimestamps"), chat))
    s.also("Blizzards Chat")
    s.row("Namen in Klassenfarbe", UI.Choice(f, { { "2", "Je Kanal (Blizzard)" }, { "0", "Immer" }, { "1", "Nie" } },
        cvar("chatClassColorOverride"), setCvar("chatClassColorOverride"), chat))
    s.row("Flüstern", UI.Choice(f, { { "inline", "Im Chat" }, { "popout", "Eigener Reiter" },
        { "popout_and_inline", "Beides" } }, cvar("whisperMode"), setCvar("whisperMode"), chat))
    s.more(true)
    s.check("Mausrad scrollt den Chat", function() return GetCVar("chatMouseScroll") == "1" end,
        function(v) ns.Combat:Defer(SetCVar, "chatMouseScroll", v and "1" or "0") end, chat)
    s.reload()
    ns.BlizzardPage.Chat(s, f)
end

-- BoroUI moves the chat only while it places it; otherwise the button leads to that switch.
local function move()
    if ns.BlizzardPage.HolderOn("chat") then ns.BlizzardPage.MoveOne("Holder_chat") else ns.Settings:Open("general", "Blizzards Teile") end
end

function P.Build()
    local s, f = ns.FlatSheet.Sheet({ parent = ns.Settings.Body() })
    look(s, f)
    parts(s, f)
    font(s, f)
    behaviour(s, f)
    ns.FlatHead.Attach(s, f, {
        title = "Chat",
        preview = ns.ChatPreview.Build,
        switch = { label = "Chat mit BoroUI-Skin", reload = true,
            get = function() return ns.Config:Get("skins").enabled.Chat ~= false end,
            set = function(v) ns.Config:Get("skins").enabled.Chat = v and true or false end, onChange = ns.Settings.RefreshNav,
            hint = "Blizzards Chatfenster, Reiter und Eingabe mit BoroUI-Skin. Ein- und Ausschalten wirkt nach /reload." },
        buttons = { { "move", "Verschieben", 84, move,
            "Den Chat an seinen Platz ziehen; die Größe bleibt Blizzards Griff unten rechts. Platziert BoroUI den Chat nicht, "
            .. "führt der Knopf zu diesem Schalter." } },
    })
    return s.finish()
end
