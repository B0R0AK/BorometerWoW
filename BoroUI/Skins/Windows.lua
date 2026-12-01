local _, ns = ...

-- Every other Blizzard window, through the generic Skin.Window. Owner addons and templates are
-- taken from the Forever client (1.60.1); a window that does not exist on this client is skipped.
-- Each entry is one skin switch (BorometerDB skins.enabled[name]).
local Skin = ns.Skin

local UIPANELS = "Blizzard_UIPanels_Game"

-- { frame name, owner addon, options for Skin.Window }
local WINDOWS = {
    { "FriendsFrame", "Blizzard_FriendsFrame" },
    -- Forever shows friends in SocialUIFrame (Blizzard_SocialUI, tabs on the right side).
    { "SocialUIFrame", "Blizzard_SocialUI", { hide = { "TopFade", "BottomFade" } } },
    { "PVEFrame", "Blizzard_GroupFinder" },
    { "LFGParentFrame", "Blizzard_GroupFinder_VanillaStyle" },
    { "MerchantFrame", UIPANELS },
    { "MailFrame", "Blizzard_MailFrame" },
    { "OpenMailFrame", "Blizzard_MailFrame" },
    { "GossipFrame", UIPANELS },
    { "QuestFrame", UIPANELS },
    { "QuestLogPopupDetailFrame", UIPANELS },
    { "TradeFrame", UIPANELS },
    { "BankFrame", UIPANELS, { hide = { "Background" } } },
    { "DressUpFrame", UIPANELS },
    { "ItemTextFrame", UIPANELS },
    { "TabardFrame", UIPANELS },
    { "GuildRegistrarFrame", UIPANELS },
    { "PetitionFrame", UIPANELS },
    { "TaxiFrame", UIPANELS, { keep = { "InsetBg" } } },  -- InsetBg is the flight map itself
    { "LootFrame", UIPANELS, { titleRole = "labelBold" } },
    { "AddonList", "Blizzard_AddOnList" },
    { "ChatConfigFrame", "Blizzard_ChatFrame" },
    { "ChannelFrame", "Blizzard_Channels" },  -- "Chat Channels", from the chat's channel button
    { "HelpFrame", "Blizzard_HelpFrame" },
    { "SettingsPanel", "Blizzard_Settings_Shared" },
    { "CommunitiesFrame", "Blizzard_Communities" },
    { "CollectionsJournal", "Blizzard_Collections" },
    { "EncounterJournal", "Blizzard_EncounterJournal" },
    { "AchievementFrame", "Blizzard_AchievementUI" },
    { "ProfessionsBookFrame", "Blizzard_ProfessionsBook" },
    { "ProfessionsFrame", "Blizzard_Professions" },
    { "MacroFrame", "Blizzard_MacroUI" },
    { "AuctionHouseFrame", "Blizzard_AuctionHouseUI" },
    { "ClassTrainerFrame", "Blizzard_TrainerUI" },
    { "TimeManagerFrame", "Blizzard_TimeManager" },
    { "CalendarFrame", "Blizzard_Calendar" },
    { "InspectFrame", "Blizzard_InspectUI" },
    { "GuildBankFrame", "Blizzard_GuildBankUI" },
    { "ItemSocketingFrame", "Blizzard_ItemSocketingUI" },
    { "RaidParentFrame", "Blizzard_RaidFrame" },
}

local QUEST_WINDOWS = { GossipFrame = true, QuestFrame = true, QuestLogPopupDetailFrame = true, ItemTextFrame = true }

for _, entry in ipairs(WINDOWS) do
    local name, addon, opts = entry[1], entry[2], entry[3]
    Skin:Register(name, addon, function()
        local frame = _G[name]
        if not Skin.IsWidget(frame) then return end
        Skin.Window(frame, opts)
        -- Quest, gossip and book windows: with the dark quest text their background atlases go
        -- (Skins/Look.lua); Blizzard sets them on show, so they are looked for on every show.
        if QUEST_WINDOWS[name] and Skin.HideQuestBackgrounds then
            Skin.HideQuestBackgrounds(frame)
            frame:HookScript("OnShow", function(self) Skin.HideQuestBackgrounds(self) end)
        end
    end)
end

-- World map: the border frame (PortraitFrameTemplateMinimizable) lies over the map at HIGH strata,
-- so it only gets ring and head line, no fill. Its Bg was the window's background, so the card goes
-- on WorldMapFrame itself: regions on the frame draw under its children (map canvas, quest log,
-- navigation bar). Tested 30.11.2026: without it title, nav bar and quest log floated over the world.
Skin:Register("WorldMap", "Blizzard_WorldMap", function()
    local map = WorldMapFrame
    if not Skin.IsWidget(map) then return end
    Skin.MapPlate = ns.Theme:Plate(map, { radius = ns.Theme.radius.surface, grad = ns.Theme.grad.lift1, ring = false, lit = true })
    local border = map.BorderFrame
    if Skin.IsWidget(border) then
        -- Title in the text face: addons write coordinates into it ("Cursor: … | Player: …";
        -- wish 01.12.2026), which in Anton at 17 pt read as a shout.
        Skin.Window(border, { fillAlpha = 0, scan = false, titleRole = "labelBold" })
        local maxmin = border.MaxMinButtonFrame
        if Skin.IsWidget(maxmin) then
            Skin.SizeButton(maxmin.MaximizeButton, "max")
            Skin.SizeButton(maxmin.MinimizeButton, "min")
        end
    end
    if Skin.IsWidget(map.NavBar) then Skin.NavBar(map.NavBar) end
    -- Quest details beside the map carry the quest background too (QuestMapFrame.DetailsFrame).
    if Skin.HideQuestBackgrounds and Skin.IsWidget(QuestMapFrame) then
        Skin.HideQuestBackgrounds(QuestMapFrame)
        QuestMapFrame:HookScript("OnShow", function(self) Skin.HideQuestBackgrounds(self) end)
        if Skin.IsWidget(QuestMapFrame.DetailsFrame) then
            QuestMapFrame.DetailsFrame:HookScript("OnShow", function(self) Skin.HideQuestBackgrounds(self) end)
        end
    end
    -- The quest log beside the map: its buttons (Back, Abandon, Share, Track), scroll bar and
    -- search box. Only this frame is walked, never the map canvas with its pins.
    if Skin.IsWidget(QuestMapFrame) then Skin.Scan(QuestMapFrame) end
end)

-- Game menu (MainMenuFrameTemplate): DialogBorder and the metal header plate. Its buttons
-- (BigRedThreeSliceButtonTemplate: Left/Center/Right) come from a pool that InitButtons refills on
-- every OnShow, so they are styled from a post-hook; pooled buttons are styled once (Skin.Once).
Skin:Register("GameMenuFrame", "Blizzard_GameMenu", function()
    local menu = GameMenuFrame
    if not Skin.IsWidget(menu) then return end
    Skin.Window(menu, { noTitle = true, scan = false })
    local header = menu.Header
    if Skin.IsWidget(header) then
        Skin.Hide(header.LeftBG)
        Skin.Hide(header.RightBG)
        Skin.Hide(header.CenterBG)
        Skin.Font(header.Text, "section", ns.Theme.color.text)
    end
    local function styleButtons(self)
        for _, button in ipairs(type(self.buttons) == "table" and self.buttons or {}) do Skin.Button(button) end
    end
    if type(menu.InitButtons) == "function" then hooksecurefunc(menu, "InitButtons", styleButtons) end
    styleButtons(menu)
end)

-- Dialogs: StaticPopup1..4 share StaticPopupBaseTemplate (BG, Top, Bottom art).
Skin:Register("StaticPopups", "Blizzard_StaticPopup_Game", function()
    for i = 1, 4 do
        local popup = _G["StaticPopup" .. i]
        if Skin.IsWidget(popup) then
            Skin.Window(popup, { noTitle = true, hide = { "BG", "Top", "Bottom" } })
            -- Its buttons (StaticPopupButtonTemplate: red dialog-box textures, no Left/Middle/Right,
            -- so the walk did not know them; wish 30.11.2026) become Borometer buttons.
            local box = popup.ButtonContainer
            for _, b in ipairs(Skin.IsWidget(box) and type(box.Buttons) == "table" and box.Buttons or {}) do
                if Skin.IsWidget(b) then Skin.Button(b) end
            end
            if Skin.IsWidget(popup.ExtraButton) then Skin.Button(popup.ExtraButton) end
            for j = 1, 4 do
                local b = _G["StaticPopup" .. i .. "Button" .. j]
                if Skin.IsWidget(b) then Skin.Button(b) end
            end
        end
    end
end)
