local _, ns = ...

-- Settings page "Chat": areas Aussehen, Teile, Eingabe, Verhalten.
local P = {}
ns.ChatPage = P

P.AREAS = { { "look", "Aussehen" }, { "parts", "Teile" }, { "input", "Eingabe" }, { "behavior", "Verhalten" } }
P.area = "look"

-- Mover ids to areas.
function P.AreaOf(id)
    if id == "Holder_chat" then return "look" end
end

local function cfgGet(key) return function() return ns.Config:Get("chatskin")[key] end end
local function cfgSet(key) return function(v) ns.Config:Get("chatskin")[key] = v end end
local pct = ns.Theme.Pct

-- The chat skin's switch.
local function skinOn() return ns.Config:Get("skins").enabled.Chat ~= false end

local SHOW = { { "always", "Immer" }, { "hover", "Maus darüber" }, { "never", "Nie" } }
-- Blizzard's CVars: flipped out of combat.
local function cvar(name) return function() return GetCVar(name) end end
local function setCvar(name)
    return function(v) ns.Combat:Defer(SetCVar, name, v) end
end
local function stamp(key, fallback) return rawget(_G, key) or fallback end

function P.Build()
    local UI = ns.UI
    local Head = ns.PageHead
    local Skin = ns.Skin
    local K = ns.DesignKit
    local s, f
    local function chat()
        if Skin.ApplyChat then Skin.ApplyChat() end
        -- Chattynator's windows follow this page.
        if ns.ChattynatorSkin then ns.ChattynatorSkin.Refresh() end
        -- ChatSpotlight's cards take the opacity.
        if ns.ChatSpotlightSkin then ns.ChatSpotlightSkin.Refresh() end
        if s then s.refresh() end
    end
    s, f = Head.Sheet({
        page = "chat", areas = P.AREAS,
        get = function() return P.area end, set = function(k) P.area = k end,
        switch = { label = "Chat im BoroUI-Look", get = skinOn,
            set = function(v) ns.Config:Get("skins").enabled.Chat = v and true or false end,
            hint = "Blizzards Chatfenster, Reiter und Eingabe in BoroUIs Aussehen. Ein- und Ausschalten wirkt nach /reload." },
        tiles = {
            ns.BlizzardPage.MoveTile("Chat verschieben", "Den Chat an seinen Platz ziehen; die Größe bleibt Blizzards Griff unten rechts",
                "Holder_chat", "chat", "Geht nur, wenn BoroUI den Chat platziert (Seite „Verschieben“)"),
        },
    })

    -- Aussehen.
    s.area("look", "Aussehen")
    s.section("Hintergrund", "Was hinter den Nachrichten liegt")
    s.row("Hintergrund", UI.Choice(f, { { "card", "BoroUI-Karte" }, { "head", "Nur Kopf" }, { "fade", "Verlauf" },
        { "none", "Ohne" } }, cfgGet("surface"), cfgSet("surface"), chat))
    s.note("„Verlauf“: dunkel unter den unteren Zeilen, nach oben auslaufend, ohne Kasten. „Nur Kopf“: nur die "
        .. "Reiterzeile hat eine Platte. „Ohne“: der Text steht frei über der Welt, die Kontur hält ihn lesbar.")
    -- ChatSpotlight's cards take the opacity without a surface too.
    s.needs(function()
        return ns.Config:Get("chatskin").surface ~= "none" or C_AddOns.IsAddOnLoaded("ChatSpotlight")
    end)
    s.row("Deckkraft", UI.Stepper(f, cfgGet("alpha"), cfgSet("alpha"), 0, 1, 0.05, pct, chat))
    s.needs(nil)
    s.row("Hintergrund zeigen", UI.Choice(f, { { "always", "Immer" }, { "hover", "Maus darüber" } },
        cfgGet("surfaceShow"), cfgSet("surfaceShow"), chat))
    s.check("Kopfband mit den Reitern", cfgGet("head"), cfgSet("head"), chat)
    s.note("Das Kopfband gilt für die BoroUI-Karte: die Reiterzeile als dunkleres Band oben in der Karte.")
    s.section("Schrift", "Schriftart, Kontur und Größe der Nachrichten, und wann sie verblassen")
    s.check("BoroUI-Schrift (Ausschalten wirkt nach /reload)", cfgGet("font"), cfgSet("font"), chat)
    s.needs(function() return ns.Config:Get("chatskin").font ~= false end)
    local function textGet(field)
        local v = ns.Config:Get("chatskin")[field == "font" and "face" or "edge"]
        return v ~= "all" and v or nil
    end
    local function textSet(field, v) ns.Config:Get("chatskin")[field == "font" and "face" or "edge"] = v or "all" end
    s.row("Schrift", K.FontPicker(f, 220, textGet, textSet, chat))
    s.row("Kontur", K.OutlinePicker(f, 220, textGet, textSet, chat))
    s.row("Größe", UI.Stepper(f, cfgGet("size"), cfgSet("size"), 0, 24, 1, function(v)
        return v == 0 and ns.L("Wie im Reiter-Menü") or ("%d pt"):format(v)
    end, chat))
    s.note("„Wie alle“ nimmt BoroUIs Textschrift und die Kontur aus „Schrift und Farben“. Über heller Welt hilft eine "
        .. "Kontur oder ein dicker Schatten. Größe „Wie im Reiter-Menü“: Blizzards Größe je Fenster (Rechtsklick "
        .. "auf den Reiter → Schriftgröße).")
    s.needs(nil)
    s.row("Text verblasst nach", UI.Choice(f, { { "blizz", "2 min (Blizzard)" }, { "30", "30 s" }, { "60", "1 min" },
        { "300", "5 min" }, { "never", "Nie" } }, cfgGet("fadeText"), cfgSet("fadeText"), chat))
    ns.BlizzardPage.Chat(s, f)

    -- Teile.
    s.area("parts", "Teile")
    local function part(key) return function() return ns.Config:Get("chatskin").parts[key] end end
    local function setPart(key) return function(v) ns.Config:Get("chatskin").parts[key] = v end end
    local function row(label, key) s.row(label, UI.Choice(f, SHOW, part(key), setPart(key), chat)) end
    s.section("Reiter und Knöpfe", "„Maus darüber“ blendet weich ein, wenn der Zeiger auf dem Chat ruht, und wieder aus, wenn er geht")
    row("Reiter", "tabs")
    row("Soziales (Schnellbeitritt)", "social")
    row("Sprachchat und Kanäle", "channel")
    row("Text-zu-Sprache", "tts")
    row("Chat-Menü", "menu")
    row("Minimieren (abgerissene Fenster)", "minimize")
    s.note("„Nie“ blendet den Teil aus und nimmt ihm die Mausfläche; Blizzards Funktion bleibt: Fenster wechseln und "
        .. "einstellen nur mit sichtbaren Reitern (Rechtsklick auf einen Reiter). Soziales: Taste O. Kanäle: Rechtsklick "
        .. "auf einen Reiter → Einstellungen → Kanäle. Text-zu-Sprache: /tts und Blizzards Einstellungen "
        .. "(Barrierefreiheit). Chat-Menü: Chatarten über ihre Kürzel (/s, /p, /g …), Emotes über ihre Befehle; die "
        .. "Sprache wählt nur das Menü.")
    s.note("Teile mit „Maus darüber“ folgen Blizzards eigener Erkennung: sie kommen, wenn der Zeiger kurz auf dem Chat "
        .. "ruht oder man tippt, und gehen eine Sekunde, nachdem er ihn verlassen hat.")
    s.section("Scrollen", "Leiste rechts neben den Nachrichten")
    row("Scroll-Pfeile", "arrows")
    row("„Zum Ende“-Knopf", "bottom")
    row("Scroll-Daumen", "thumb")
    row("Größen-Griff (abgerissene Fenster)", "resize")
    s.note("Bei „Maus darüber“ zeigt sich „Zum Ende“ auch, solange der Chat hochgescrollt ist. Ohne Pfeile und Daumen "
        .. "scrollt das Mausrad weiter.")

    -- Eingabe.
    s.area("input", "Eingabe")
    s.section("Eingabezeile", "Die Zeile, in die man tippt")
    s.row("Stil", UI.Choice(f, { { "plate", "Platte" }, { "line", "Nur Linie" }, { "none", "Ohne" } },
        cfgGet("input"), cfgSet("input"), chat))
    s.row("Platz", UI.Choice(f, { { "below", "Unter dem Chat" }, { "above", "Über dem Chat" } },
        cfgGet("inputPos"), cfgSet("inputPos"), chat))
    s.check("Kanal vor dem Text zeigen (z. B. „Sagen:“)", cfgGet("inputHeader"), cfgSet("inputHeader"), chat)
    s.note("Ohne Kanal bleibt sein Platz frei: Blizzard rückt den Text weiter ein. Mit dem Fokus wird Rand oder Linie gold.")

    -- Verhalten.
    s.area("behavior", "Verhalten")
    -- Copying from the chat.
    s.section("Aus dem Chat kopieren", "Die letzten Zeilen als markierbarer Text in einem eigenen Fenster")
    row("Kopieren-Knopf am Chat", "copy")
    s.row("Zeilen im Kopierfenster", UI.Stepper(f, cfgGet("copyLines"), cfgSet("copyLines"), 50, 1000, 50,
        function(v) return ("%d"):format(v) end, chat))
    P.openCopy = s.action("Kopierfenster öffnen", 200, "Auch mit /boro copy; Strg+A markiert alles, Strg+C kopiert",
        function() if ns.ChatCopy then ns.ChatCopy.Open() end end)
    s.note("Der Knopf sitzt oben rechts im Chatfenster und gehört zum Chat-Skin; /boro copy geht immer. Zeilen, die das "
        .. "Spiel im Kampf oder in Instanzen schützt, stehen als „[geschützte Zeile]“ da; nach Ende der Sperre holt "
        .. "„Aktualisieren“ ihren Text nach, ohne Kanal und Zeitstempel. BoroUI liest den Chat nur, es ändert und "
        .. "filtert keine Nachricht.")
    s.section("Blizzards Chat", "Einstellungen des Spiels; BoroUI schaltet sie nur um, außerhalb des Kampfes")
    s.row("Eingabe zeigen", UI.Choice(f, { { "im", "Nur beim Tippen" }, { "classic", "Immer (klassisch)" } },
        cvar("chatStyle"), setCvar("chatStyle"), chat))
    s.row("Zeitstempel", UI.Choice(f, { { "none", "Keine" },
        { stamp("TIMESTAMP_FORMAT_HHMM_24HR", "%H:%M "), "15:27" },
        { stamp("TIMESTAMP_FORMAT_HHMMSS_24HR", "%H:%M:%S "), "15:27:32" },
        { stamp("TIMESTAMP_FORMAT_HHMM_AMPM", "%I:%M %p "), "03:27 PM" } },
        cvar("showTimestamps"), setCvar("showTimestamps"), chat))
    s.row("Namen in Klassenfarbe", UI.Choice(f, { { "2", "Je Kanal (Blizzard)" }, { "0", "Immer" }, { "1", "Nie" } },
        cvar("chatClassColorOverride"), setCvar("chatClassColorOverride"), chat))
    s.row("Flüstern", UI.Choice(f, { { "inline", "Im Chat" }, { "popout", "Eigener Reiter" },
        { "popout_and_inline", "Beides" } }, cvar("whisperMode"), setCvar("whisperMode"), chat))
    s.check("Mausrad scrollt den Chat (wirkt nach /reload)", function() return GetCVar("chatMouseScroll") == "1" end,
        function(v) ns.Combat:Defer(SetCVar, "chatMouseScroll", v and "1" or "0") end, chat)
    s.note("Kurze Kanalnamen und eigene Farben je Nachricht bietet BoroUI nicht an: dafür müsste es Nachrichten "
        .. "umschreiben, und die können in 12.x geheim sein. Mit Chattynator bleibt der Chat dessen eigener; "
        .. "Fläche, Deckkraft und Stil der Eingabe von dieser Seite gelten auch für seine Fenster. "
        .. "„Chat verschieben“ gilt nur, solange BoroUI den Chat platziert (Seite „Verschieben“).")

    return Head.Finish(s, f, P.area)
end
