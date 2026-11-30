local _, ns = ...

-- Legacy system (Forever only: Blizzard_LegacySystem, LegacySystemFrame; wish 30.11.2026):
-- Progress Track (reward cards), Legacy Challenges (category list and challenge cards) and the
-- tree page. Read from Forever's UI code (Blizzard_LegacySystem*.xml/lua). The window is a
-- PortraitFrameTemplate with side tabs and goes through Skin.Window; the pages lose their
-- painted backgrounds. Cards and list buttons come from pools and ScrollBoxes, so they are
-- styled from post-hooks on the mixins (frames created later copy the hooked functions) and on
-- the reward page. Blizzard re-sets the card atlases on every refresh; alpha 0 survives SetAtlas.
-- Choice in gold (Glut rule): the selected category and the selected card get the gold ring.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color
local R = Theme.radius

local plates = setmetatable({}, { __mode = "k" })

local function card(f, radius)
    local p = plates[f]
    if not p then
        p = Theme:Plate(f, { radius = radius or R.control, fill = C.comb, ring = C.hairStrong, keepRing = true })
        plates[f] = p
    end
    return p
end

-- Progress bar (LegacyProgressBarTemplate): frame art off, a well with an amber fill.
local barsDone = setmetatable({}, { __mode = "k" })
local function bar(sb, background)
    if not Skin.IsWidget(sb) or barsDone[sb] then return end
    barsDone[sb] = true
    Skin.Once(sb)  -- the generic StatusBar skin of the window walk stays out
    Skin.Hide(sb.ProgressBarFrame)
    Skin.Hide(background)
    Theme:Plate(sb, { radius = R.control, fill = C.well, ring = C.hair, inset = -1 })
    if type(sb.SetStatusBarTexture) == "function" then
        sb:SetStatusBarTexture(Theme.bar)
        local t = sb:GetStatusBarTexture()
        if Skin.IsWidget(t) then t:SetVertexColor(C.amber[1], C.amber[2], C.amber[3], 1) end
    end
    if Skin.IsWidget(sb.Text) then Skin.Font(sb.Text, "value", C.lite) end
end

-- Reward cards of the progress track.
local function rewardCards(page)
    local track = page.LegacyRewardProgressFrame
    if not Skin.IsWidget(track) or type(track.GetElements) ~= "function" then return end
    for _, e in ipairs(track:GetElements() or {}) do
        Skin.Hide(e.RewardCardBG)
        card(e, R.surface)
    end
end

-- Challenge cards (LegacyChallengeTemplate).
local CARD_ART = { "Background", "BackgroundTop", "BackgroundMiddle", "BackgroundBottom", "TitleBar", "SelectedOverlay" }
local function challenge(self)
    for _, k in ipairs(CARD_ART) do Skin.Hide(self[k]) end
    local p = card(self, R.surface)
    local selected = type(self.IsSelected) == "function" and self.id and self:IsSelected()
    p:SetRing(selected and C.gold or C.hairStrong)
end

-- Category list buttons (LegacyChallengeCategoryTemplate, ListHeaderVisualTemplate).
local function category(self)
    local normal = self.GetNormalTexture and self:GetNormalTexture()
    Skin.Hide(normal)
    local hl = self.GetHighlightTexture and self:GetHighlightTexture()
    if Skin.IsWidget(hl) then
        hl:SetTexture(Theme.bar)
        hl:SetVertexColor(C.pickWash[1], C.pickWash[2], C.pickWash[3], C.pickWash[4])
    end
    local p = card(self)
    p:SetRing(self.selected and not self.collapsable and C.gold or C.hair)
end

local function titleInk(self)
    local text = self.ButtonText
    if not Skin.IsWidget(text) then return end
    local c = (self.selected and not self.collapsable) and C.lite or C.text
    text:SetTextColor(c[1], c[2], c[3])
end

local function hookMixin(mixin, method, fn)
    if type(mixin) == "table" and type(mixin[method]) == "function" then
        hooksecurefunc(mixin, method, function(self, ...) ns.Debug.Guard("Skin:Legacy", fn, self, ...) end)
    end
end

Skin:Register("Legacy", "Blizzard_LegacySystem", function()
    local f = LegacySystemFrame
    if not Skin.IsWidget(f) then return end
    -- Own progress bars before the generic window walk (review 30.11.2026).
    if Skin.IsWidget(f.RewardTrackPage) then
        bar(f.RewardTrackPage.LegacyRewardProgressBar, f.RewardTrackPage.ProgressBarBackground)
    end
    local sumEarly = Skin.IsWidget(f.ChallengesPage) and f.ChallengesPage.LegacyChallengePointSummary
    if Skin.IsWidget(sumEarly) then bar(sumEarly.PointsBar, sumEarly.ProgressBarBackground) end
    Skin.Window(f)

    local reward = f.RewardTrackPage
    if Skin.IsWidget(reward) then
        Skin.Hide(reward.Background)
        bar(reward.LegacyRewardProgressBar, reward.ProgressBarBackground)
        for _, method in ipairs({ "SetupRewardTrack", "Refresh" }) do
            if type(reward[method]) == "function" then
                hooksecurefunc(reward, method, function(self) ns.Debug.Guard("Skin:Legacy", rewardCards, self) end)
            end
        end
    end

    local challenges = f.ChallengesPage
    if Skin.IsWidget(challenges) then
        Skin.Hide(challenges.Background)
        local summary = challenges.LegacyChallengePointSummary
        if Skin.IsWidget(summary) then bar(summary.PointsBar, summary.ProgressBarBackground) end
        local divider = challenges.VerticalDivider
        if Skin.IsWidget(divider) then
            for _, r in ipairs({ divider:GetRegions() }) do Skin.Tint(r, C.hairStrong, true) end
        end
        Skin.Scan(challenges)
    end

    if Skin.IsWidget(f.TreePage) then Skin.Hide(f.TreePage.Background) end

    hookMixin(LegacyChallengeTemplateMixin, "RefreshStateArt", challenge)
    hookMixin(LegacyChallengeTemplateMixin, "UpdateBackgroundForHeight", challenge)
    hookMixin(LegacyChallengeCategoryMixin, "RefreshCardArt", category)
    hookMixin(LegacyChallengeCategoryMixin, "RefreshTitleColorState", titleInk)
    hookMixin(LegacyChallengeCategoryMixin, "SetSelected", function(self) category(self) titleInk(self) end)
end)
