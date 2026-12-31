local _, ns = ...
local L = ns.L

-- The card under the group pill: group actions and world markers.
-- It holds secure buttons, so it is "protected": the game blocks addon changes to it in combat.
-- Built out of combat; shown and hidden by secure code only (see RaidControl.lua).
local Theme = ns.Theme
local C, R = Theme.color, Theme.radius

local Card = {}
ns.RaidCard = Card

local W, PAD, GAP = 260, 14, 6
local ACTION_H, MARK = 26, 22
-- Raid icon (1 star .. 8 skull) -> world marker number, after Blizzard's WORLD_RAID_MARKER_ORDER.
local MARKER = { 5, 6, 3, 2, 7, 1, 4, 8 }
local card, pill

-- A value the game may hide ("secret value") is only used when it is plain.
local function plain(v)
    if ns.IsPlain(v) then return v end
end
-- Blizzard's own text where the client has one.
local function global(name, fallback)
    local s = rawget(_G, name)
    return type(s) == "string" and s or fallback
end

local function convert()
    if IsInRaid() then C_PartyInfo.ConvertToParty() else C_PartyInfo.ConvertToRaid() end
end

local function action(text, x, y, width, fn)
    local b = ns.UI.Button(card, text, width)
    b:SetHeight(ACTION_H)
    b:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
    b:SetScript("OnClick", fn)
    return b
end

local function tip(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tip)
    GameTooltip:Show()
end
local function tipOff() GameTooltip:Hide() end

-- A world marker button. Placing a marker is protected, so the click runs Blizzard's secure action.
-- id nil: the button that removes all markers.
local function marker(x, y, icon, id)
    local b = CreateFrame("Button", nil, card, "SecureActionButtonTemplate")
    b:SetSize(MARK, MARK)
    b:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
    -- The secure action runs on the press or the release, by the player's setting; both arrive.
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "worldmarker")
    if id then
        b:SetAttribute("marker", id)
        b:SetAttribute("action1", "set")    -- left click: place or move
        b:SetAttribute("action2", "clear")  -- right click: remove
    else
        b:SetAttribute("action", "clear")
    end
    b.plate = Theme:Plate(b, { radius = R.control, fill = C.pitch, ring = C.hairStrong, keepRing = true })
    if id then
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
        SetRaidTargetIconTexture(b.icon, icon)
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -4)
        b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 4)
        b.tip = global("WORLD_MARKER" .. id)
    else
        b.icon = Theme:Text(b, nil, C.dim, "labelBold")
        b.icon:SetPoint("CENTER", 0, 0)
        b.icon:SetText("\195\151")  -- a cross
        b.tip = global("REMOVE_WORLD_MARKERS", L("Alle Weltmarkierungen entfernen"))
    end
    b:SetHighlightTexture(Theme.bar)
    local h, w = b:GetHighlightTexture(), C.pickWash
    if h then h:SetVertexColor(w[1], w[2], w[3], w[4]) end
    b:SetScript("OnEnter", tip)
    b:SetScript("OnLeave", tipOff)
    return b
end

-- A click next to the card closes it. Out of combat only: in combat addon code may not hide it.
local function outside()
    if InCombatLockdown() or card:IsMouseOver() or pill:IsMouseOver() then return end
    card:Hide()
end

-- Title, count and which actions the player may use. Plain buttons: fine in combat too.
function Card.Refresh(raid, n, cap)
    if not card then return end
    card.title:SetText(Theme.Upper(raid and L("Raid") or L("Gruppe")))
    card.count:SetFormattedText("%d/%d", n, cap)
    local lead = plain(UnitIsGroupLeader("player")) == true
    local helper = lead or plain(UnitIsGroupAssistant("player")) == true
    local runs = helper and plain(IsInGroup()) == true   -- as Blizzard: leader or assistant, in a group
    local a = card.actions
    a.ready:SetEnabled(runs)
    a.countdown:SetEnabled(runs)
    a.poll:SetEnabled(runs and not plain(HasLFGRestrictions()) and not plain(UnitInBattleground("player")))
    a.convert:SetEnabled(lead)
    a.convert.label:SetText(raid and global("CONVERT_TO_PARTY", L("In Gruppe umwandeln"))
        or global("CONVERT_TO_RAID", L("In Raid umwandeln")))
    -- In a raid only leader and assistants may place markers: the others see them dimmed.
    local may = (not raid or helper) and 1 or 0.35
    for _, b in ipairs(card.markers) do b.icon:SetAlpha(may) end
    card.clear.icon:SetAlpha(may)
    -- Window style "Plakat": the markers stand free under a slanted line, without boxes.
    local poster = Theme:Poster()
    for _, b in ipairs(card.markers) do b.plate:SetShown(not poster) end
    card.clear.plate:SetShown(not poster)
    card.rule:SetShown(poster)
    Theme:SetRole(card.head, Theme:WordRole("hint"), C.dim)
end

-- Builds the card under the pill. onToggle runs after it opened or closed.
function Card.Build(button, onToggle)
    if card then return card end
    pill = button
    card = CreateFrame("Frame", "BorometerRaidControlCard", button, "SecureHandlerShowHideTemplate")
    card:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -6)
    card:SetFrameStrata("DIALOG")
    card:SetClampedToScreen(true)
    card:EnableMouse(true)
    card:Hide()
    Theme:Plate(card, { radius = R.popover, grad = Theme.grad.surfTip, ring = C.hairStrong, lit = true, window = true })
    -- Escape closes the card, also in combat: while it shows, the key clicks the pill (secure code).
    card:SetAttribute("_onshow", ('self:SetBindingClick(true, "ESCAPE", %q)'):format(button:GetName()))
    card:SetAttribute("_onhide", "self:ClearBindings()")
    card:HookScript("OnShow", function()
        ns.Events:Register("GLOBAL_MOUSE_DOWN", Card, outside)
        onToggle()
    end)
    card:HookScript("OnHide", function()
        ns.Events:Unregister("GLOBAL_MOUSE_DOWN", Card)
        onToggle()
    end)

    local y = PAD
    card.title = Theme:Text(card, nil, C.dim, "labelBold")
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y - 2)
    local large = Theme:OwnHead(card, card, PAD + 20, card.title, PAD)
    card.count = Theme:Display(card, "headline", C.gold)   -- a number: gold
    card.count:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
    if large then
        card.count:SetFont(Theme.caps, Theme.fs.xl, Theme:Flags(""))
        card.count:ClearAllPoints()
        card.count:SetPoint("RIGHT", card, "TOPRIGHT", -PAD, -(PAD + 20) / 2 + 1)
    end
    y = y + 16 + 10

    -- Two by two. Called from a real click; only the ready check is the hot (gold) button.
    local bw = (W - 2 * PAD - GAP) / 2
    local x2 = PAD + bw + GAP
    local a = {}
    a.ready = action(global("READY_CHECK", L("Bereitschaftscheck")), PAD, y, bw, function() C_PartyInfo.DoReadyCheck() end)
    a.ready:SetHot(true)
    a.poll = action(global("ROLE_POLL", L("Rollenabfrage")), x2, y, bw, function()
        -- The game answers false when it does not start the poll; say so instead of staying silent.
        if InitiateRolePoll() == false then ns.Debug.Print(L("Das Spiel hat die Rollenabfrage nicht gestartet.")) end
    end)
    y = y + ACTION_H + GAP
    a.countdown = action(L("Countdown"), PAD, y, bw, function() C_PartyInfo.DoCountdown(10) end)
    a.convert = action(global("CONVERT_TO_RAID", L("In Raid umwandeln")), x2, y, bw, convert)
    card.actions = a
    y = y + ACTION_H + 14

    card.rule = Theme:SlantLine(card, 1, C.hairStrong)
    card.rule:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y + 7)
    card.rule:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y + 7)
    local head = Theme:Text(card, nil, C.dim, "hint")
    card.head = head
    head:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -y)
    head:SetText(Theme.Upper(L("Weltmarkierungen")))
    y = y + 10 + 6
    card.markers = {}
    for i = 1, 8 do card.markers[i] = marker(PAD + (i - 1) * (MARK + 4), y, i, MARKER[i]) end
    card.clear = marker(PAD + 8 * (MARK + 4), y)
    y = y + MARK + 14

    -- Blizzard's filters act on its own raid frames only; BoroUI's frames have their own settings.
    card.frames = action(L("Gruppenfenster einstellen"), PAD, y, W - 2 * PAD, function()
        ns.WithOptions(function() ns.Settings.OpenPage("groupframes", "party") end)
    end)
    card.frames:SetHeight(24)
    card:SetSize(W, y + 24 + PAD)
    return card
end
