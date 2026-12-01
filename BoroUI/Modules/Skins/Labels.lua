local _, ns = ...

-- Display names and groups for the skin switches. A skin missing here still shows, under
-- "Weitere" with its internal name, so a new skin never disappears from the panel.
ns.SkinLabels = {
    groups = { "Charakter", "Fenster", "Händler & Post", "Sammlung & Inhalte", "Gruppe & Gilde",
        "System", "Addons", "Weitere" },
    skins = {
        CharacterFrame = { "Charakterfenster", "Charakter" },
        Statistics = { "Statistik", "Charakter" },
        Loot = { "Beute-Zeilen", "Fenster" },
        Chat = { "Chat (Blizzard)", "System" },
        Talents = { "Talente & Zauberbuch", "Charakter" },
        InspectFrame = { "Inspizieren", "Charakter" },
        DressUpFrame = { "Anprobe", "Charakter" },
        Bags = { "Taschen", "Charakter" },
        BankFrame = { "Bank", "Charakter" },

        GossipFrame = { "Gespräche (Gossip)", "Fenster" },
        QuestFrame = { "Quests", "Fenster" },
        QuestLogPopupDetailFrame = { "Quest-Details", "Fenster" },
        ItemTextFrame = { "Bücher & Briefe", "Fenster" },
        WorldMap = { "Weltkarte", "Fenster" },
        TaxiFrame = { "Flugmeister", "Fenster" },
        LootFrame = { "Beute", "Fenster" },
        StaticPopups = { "Dialoge", "Fenster" },
        Tooltips = { "Tooltips", "Fenster" },
        ObjectiveTracker = { "Quest-Tracker", "Fenster" },
        MicroMenu = { "Mikromenü", "System" },
        BagBar = { "Taschenleiste", "Charakter" },
        ActionBars = { "Aktionsleisten", "Charakter" },
        Auras = { "Buffs und Debuffs", "Charakter" },

        MerchantFrame = { "Händler", "Händler & Post" },
        MailFrame = { "Briefkasten", "Händler & Post" },
        OpenMailFrame = { "Brief lesen", "Händler & Post" },
        TradeFrame = { "Handel", "Händler & Post" },
        AuctionHouseFrame = { "Auktionshaus", "Händler & Post" },
        ClassTrainerFrame = { "Lehrer", "Händler & Post" },
        TabardFrame = { "Wappenrock", "Händler & Post" },
        ItemSocketingFrame = { "Sockel", "Händler & Post" },

        CollectionsJournal = { "Sammlungen", "Sammlung & Inhalte" },
        EncounterJournal = { "Abenteuerführer", "Sammlung & Inhalte" },
        AchievementFrame = { "Erfolge", "Sammlung & Inhalte" },
        ProfessionsFrame = { "Berufe", "Sammlung & Inhalte" },
        ProfessionsBookFrame = { "Berufsbuch", "Sammlung & Inhalte" },
        CalendarFrame = { "Kalender", "Sammlung & Inhalte" },

        FriendsFrame = { "Freunde (alt)", "Gruppe & Gilde" },
        SocialUIFrame = { "Freunde", "Gruppe & Gilde" },
        PVEFrame = { "Gruppensuche", "Gruppe & Gilde" },
        LFGParentFrame = { "Gruppensuche (Forever)", "Gruppe & Gilde" },
        RaidParentFrame = { "Schlachtzug", "Gruppe & Gilde" },
        CommunitiesFrame = { "Gilde & Communities", "Gruppe & Gilde" },
        GuildBankFrame = { "Gildenbank", "Gruppe & Gilde" },
        GuildRegistrarFrame = { "Gildenregistrierung", "Gruppe & Gilde" },
        PetitionFrame = { "Satzung", "Gruppe & Gilde" },

        GameMenuFrame = { "Spielmenü", "System" },
        HelpTips = { "Hilfeblasen", "System" },
        CalendarDetails = { "Kalender: Tage und Köpfe", "System" },
        MirrorTimer = { "Atem- und Erschöpfungsbalken", "System" },
        Durability = { "Haltbarkeit der Ausrüstung", "System" },
        CommunitiesDetails = { "Gilde & Communities: Liste, Reiter, Mitglied", "System" },
        Legacy = { "Vermächtnis (Legacy)", "System" },
        LootHistory = { "Würfe (Loot Rolls)", "Gruppe & Gilde" },
        MailDetails = { "Post: Briefe und Anhänge", "Händler & Post" },
        SettingsPanel = { "Einstellungen", "System" },
        SettingsDetails = { "Einstellungen: Liste, Reiter, Regler", "System" },
        AddonList = { "Addon-Liste", "System" },
        ChatConfigFrame = { "Chat-Einstellungen", "System" },
        HelpFrame = { "Hilfe", "System" },
        MacroFrame = { "Makros", "System" },
        TimeManagerFrame = { "Uhr & Stoppuhr", "System" },

        DamageMeter = { "Blizzard Damage Meter", "Addons" },
        Baganator = { "Baganator", "Addons" },
        ForeverDungeonJournal = { "Forever Dungeon Journal", "Addons" },
        Questie = { "Questie", "Addons" },
        ForeverWisp = { "ForeverWisp", "Addons" },
        LeatrixMaps = { "Leatrix Maps", "Addons" },
        BugSack = { "BugSack", "Addons" },
        Chattynator = { "Chattynator", "Addons" },
        Details = { "Details! (BoroUI-Skin)", "Addons" },
        DetailsOptions = { "Details!: Einstellungen", "Addons" },
        Zygor = { "Zygor Guides", "Addons" },
        Platynator = { "Platynator", "Addons" },
        Coolinator = { "Coolinator", "Addons" },
        ChattynatorDialog = { "Chattynator: Einstellungen", "Addons" },
        ChatSpotlight = { "ChatSpotlight", "Addons" },
    },
}

function ns.SkinLabels:Get(name)
    local entry = self.skins[name]
    if entry then return entry[1], entry[2] end
    return name, "Weitere"
end
