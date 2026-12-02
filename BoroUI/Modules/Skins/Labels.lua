local _, ns = ...

-- Display names, groups and one sentence (what the skin covers) for the skin switches on the page
-- "Fenster und Skins". A skin missing here still shows, under "Weitere" with its internal name, so
-- a new skin never disappears from the page. `page`: the skin is switched on a page of its own
-- (the chat's look, Blizzard's Edit Mode); the list then leads there instead of a second switch.
ns.SkinLabels = {
    groups = { "Charakter", "Fenster", "Händler & Post", "Sammlung & Inhalte", "Gruppe & Gilde",
        "System", "Addons", "Weitere" },
    skins = {
        CharacterFrame = { "Charakterfenster", "Charakter", "Ausrüstung, Werte, Ruf und Währungen" },
        Statistics = { "Statistik", "Charakter", "Reiter „Statistik“ im Charakterfenster" },
        Loot = { "Beute-Zeilen", "Fenster", "Die Zeilen im Beutefenster" },
        Chat = { "Chat (Blizzard)", "System", "Ein und aus auf der Seite „Chat“", page = "chat" },
        ChatCombatLog = { "Kampflog-Filterleiste", "System", "Filterreiter über dem Kampflog" },
        ChannelFrame = { "Chat-Kanäle", "System", "Liste der Chat- und Sprachkanäle" },
        ZoneMap = { "Zonenkarte", "Fenster", "Kleine Zonenkarte (Umschalt+M)" },
        Talents = { "Talente", "Charakter", "Das Talentfenster: Karte, Talente und Spezialisierung" },
        SpellBook = { "Zauberbuch", "Charakter", "Das Zauberbuch im Talentfenster" },
        InspectFrame = { "Inspizieren", "Charakter", "Ausrüstung anderer Spieler ansehen" },
        DressUpFrame = { "Anprobe", "Charakter", "Gegenstände anprobieren (Strg+Klick)" },
        Bags = { "Taschen", "Charakter", "Rucksack und Taschen" },
        BankFrame = { "Bank", "Charakter", "Blizzards Bankfenster: Plätze, Taschenplätze, Seitenreiter, Kaufen" },

        GossipFrame = { "Gespräche (Gossip)", "Fenster", "Gespräche mit NPCs" },
        QuestFrame = { "Quests", "Fenster", "Quests annehmen und abgeben" },
        QuestLogPopupDetailFrame = { "Quest-Details", "Fenster", "Eine Quest aus dem Questlog" },
        ItemTextFrame = { "Bücher & Briefe", "Fenster", "Bücher, Briefe und Tafeln lesen" },
        WorldMap = { "Weltkarte", "Fenster", "Fenster, Navigation, Knöpfe und Questlog der Weltkarte (M)" },
        CooldownSettings = { "Cooldown-Einstellungen", "Fenster",
            "Blizzards Fenster „Cooldown Settings“: Zauber dem Cooldown Manager zuordnen" },
        TaxiFrame = { "Flugmeister", "Fenster", "Flugkarte beim Flugmeister" },
        LootFrame = { "Beute", "Fenster", "Das Beutefenster: Karte, Titel, Schließen" },
        StaticPopups = { "Dialoge", "Fenster", "Rückfragen wie „Wirklich löschen?“" },
        Tooltips = { "Tooltips", "Fenster", "Alle Tooltips; Einstellungen auf der Seite „Tooltips“" },
        ObjectiveTracker = { "Quest-Tracker", "Fenster", "Blizzards Tracker (Seite „Quest-Tracker“)" },
        MicroMenu = { "Mikromenü", "System", "Kleine Menüknöpfe unten rechts" },
        BagBar = { "Taschenleiste", "Charakter", "Taschenplätze unten rechts" },
        ActionBars = { "Aktionsleisten", "Charakter", "Knöpfe der Aktionsleisten" },
        Auras = { "Buffs und Debuffs", "Charakter", "Blizzards Buff-Symbole oben rechts" },

        MerchantFrame = { "Händler", "Händler & Post", "Kaufen und Verkaufen" },
        MailFrame = { "Briefkasten", "Händler & Post", "Posteingang und Post senden: Zeilen, Felder, Anhänge" },
        OpenMailFrame = { "Brief lesen", "Händler & Post", "Ein geöffneter Brief mit Anhängen und Rechnung" },
        TradeFrame = { "Handel", "Händler & Post", "Handel mit einem Spieler" },
        AuctionHouseFrame = { "Auktionshaus", "Händler & Post", "Kaufen, Verkaufen, Gebote" },
        ClassTrainerFrame = { "Lehrer", "Händler & Post", "Fähigkeiten beim Lehrer lernen" },
        TabardFrame = { "Wappenrock", "Händler & Post", "Wappenrock gestalten" },
        ItemSocketingFrame = { "Sockel", "Händler & Post", "Edelsteine einsetzen" },

        CollectionsJournal = { "Sammlungen", "Sammlung & Inhalte", "Reittiere, Haustiere, Spielzeug, Vorlagen" },
        EncounterJournal = { "Abenteuerführer", "Sammlung & Inhalte", "Dungeons, Bosse und Beute" },
        AchievementFrame = { "Erfolge", "Sammlung & Inhalte", "Erfolge und ihre Kategorien" },
        ProfessionsFrame = { "Berufe", "Sammlung & Inhalte", "Das Berufefenster: Übersicht der Berufe und Seitenreiter" },
        ProfessionsCrafting = { "Berufe: Herstellen", "Sammlung & Inhalte", "Rezeptliste, Rezept und Herstellen im Berufefenster (braucht den Skin Berufe)" },
        ProfessionsBookFrame = { "Berufsbuch (Retail)", "Sammlung & Inhalte", "Übersicht der erlernten Berufe" },
        CalendarFrame = { "Kalender", "Sammlung & Inhalte", "Das Kalenderfenster" },

        FriendsFrame = { "Freunde (alt)", "Gruppe & Gilde", "Freundesliste älterer Clients" },
        SocialUIFrame = { "Freunde", "Gruppe & Gilde", "Freundesliste und Wer-Liste" },
        PVEFrame = { "Gruppensuche", "Gruppe & Gilde", "Dungeonbrowser und vorgefertigte Gruppen" },
        LFGParentFrame = { "Gruppensuche (Forever)", "Gruppe & Gilde", "Gruppensuche in WoW Forever" },
        RaidParentFrame = { "Schlachtzug", "Gruppe & Gilde", "Das Schlachtzugsfenster" },
        CommunitiesFrame = { "Gilde & Communities", "Gruppe & Gilde", "Gilde, Communities und ihr Chat" },
        GuildBankFrame = { "Gildenbank", "Gruppe & Gilde", "Fächer und Protokoll der Gildenbank" },
        GuildRegistrarFrame = { "Gildenregistrierung", "Gruppe & Gilde", "Eine Gilde beim NPC gründen" },
        PetitionFrame = { "Satzung", "Gruppe & Gilde", "Eine Gildensatzung unterschreiben" },

        GameMenuFrame = { "Spielmenü", "System", "Das Menü auf Esc" },
        HelpTips = { "Hilfeblasen", "System", "Gelbe Hinweisblasen des Spiels" },
        CalendarDetails = { "Kalender: Tage und Köpfe", "System", "Tage, Wochentage und Termine im Kalender" },
        MirrorTimer = { "Atem- und Erschöpfungsbalken", "System", "Balken beim Tauchen und bei Erschöpfung" },
        CooldownManager = { "Cooldown Manager", "System", "Blizzards Abklingzeiten-Anzeige (Seite „Abklingzeiten“)" },
        SwingTimer = { "Swingtimer", "System", "Blizzards Schlagbalken in WoW Forever (Seite „Abklingzeiten“)" },
        Durability = { "Haltbarkeit der Ausrüstung", "System", "Die Figur bei beschädigter Ausrüstung" },
        EditMode = { "Edit Mode", "System", "Ein und aus auf der Seite „Werkzeuge“", page = "tools" },
        CommunitiesDetails = { "Gilde & Communities: Liste, Reiter, Mitglied", "System",
            "Liste, Reiter und Mitglied im Gildenfenster" },
        Legacy = { "Vermächtnis (Legacy)", "System", "Das Vermächtnis-System in WoW Forever" },
        LootHistory = { "Würfe (Loot Rolls)", "Gruppe & Gilde", "Liste der Würfe um Beute" },
        LootRoll = { "Würfelrahmen", "Gruppe & Gilde", "Bedarf, Gier oder Passen: die Rahmen beim Würfeln um Beute" },
        SettingsPanel = { "Einstellungen", "System", "Blizzards Einstellungsfenster" },
        SettingsDetails = { "Einstellungen: Liste, Reiter, Regler", "System", "Liste, Reiter und Regler darin" },
        AddonList = { "Addon-Liste", "System", "Die Liste der Addons" },
        ChatConfigFrame = { "Chat-Einstellungen", "System", "Rechtsklick auf einen Chat-Reiter → Einstellungen" },
        HelpFrame = { "Hilfe", "System", "Hilfe und Kundendienst" },
        MacroFrame = { "Makros", "System", "Makros anlegen (/macro)" },
        TimeManagerFrame = { "Uhr & Stoppuhr", "System", "Uhr, Wecker und Stoppuhr" },

        DamageMeter = { "Blizzard Damage Meter", "Addons", "Blizzards Meter (Seite „Damage Meter“)" },
        Baganator = { "Baganator", "Addons", "Die Taschen von Baganator" },
        Auctionator = { "Auctionator", "Addons", "Die Reiter von Auctionator im Auktionshaus" },
        ForeverDungeonJournal = { "Forever Dungeon Journal", "Addons", "Das Dungeonjournal für WoW Forever" },
        Questie = { "Questie", "Addons", "Fenster und Tracker von Questie" },
        ForeverWisp = { "ForeverWisp", "Addons", "Das Fenster des Wegführers" },
        LeatrixMaps = { "Leatrix Maps", "Addons", "Die Zusätze von Leatrix auf der Karte" },
        BugSack = { "BugSack", "Addons", "Die Fehlerliste" },
        Chattynator = { "Chattynator", "Addons", "Die Chatfenster von Chattynator" },
        Details = { "Details! (BoroUI-Skin)", "Addons", "Fenster von Details! im BoroUI-Design" },
        DetailsOptions = { "Details!: Einstellungen", "Addons", "Das Einstellungsfenster von Details!" },
        Zygor = { "Zygor Guides", "Addons", "Das Leitfaden-Fenster von Zygor" },
        Platynator = { "Platynator", "Addons", "Das Einstellungsfenster von Platynator" },
        Coolinator = { "Coolinator", "Addons", "Das Einstellungsfenster von Coolinator" },
        ChattynatorDialog = { "Chattynator: Einstellungen", "Addons", "Das Einstellungsfenster von Chattynator" },
        ChatSpotlight = { "ChatSpotlight", "Addons", "Fenster und Karten von ChatSpotlight" },
    },
}

-- Label, group, sentence and the page that switches it (or nil) of a skin.
function ns.SkinLabels:Get(name)
    local entry = self.skins[name]
    if entry then return entry[1], entry[2], entry[3], entry.page end
    return name, "Weitere", "Ohne Beschreibung", nil
end
