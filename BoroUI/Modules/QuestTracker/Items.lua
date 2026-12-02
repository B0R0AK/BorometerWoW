local _, ns = ...

-- Quest item buttons of BoroUI's quest tracker: secure buttons (SecureActionButtonTemplate, type
-- "item") beside the quest's title. They are children of UIParent and anchored to it, not to the
-- tracker: a protected child or anchor would make the tracker itself protected, and showing or
-- resizing it in combat would be blocked. So they are placed absolutely, out of combat only.
--
-- Rules in combat (code review 02.12.2026), all without a protected call in combat:
--   * "Im Kampf: Ausblenden" hides the buttons before the lockdown (PLAYER_REGEN_DISABLED fires
--     before it, as UI.SecureGuard uses): alpha 0 alone left them clickable, an invisible button
--     took clicks. The layout after the fight shows them again.
--   * While a button shows in combat the tracker keeps its rows where they are (QuestTracker.lua,
--     frozen layout), so no button stands beside another quest.
--   * The buttons carry the tracker's scale; GetRight and GetTop of the tracker are in its own
--     scaled units, the anchor offsets of a button in the button's.
local I = {}
ns.QuestTrackerItems = I
local Theme = ns.Theme
local C = Theme.color

I.SIZE = 22
I.list = {}
local list = I.list

local function enter(self)
    if self.link then
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
    end
end
local function leave() GameTooltip:Hide() end

local function button(i)
    local b = list[i]
    if not b then
        b = CreateFrame("Button", "BorometerQuestItem" .. i, UIParent, "SecureActionButtonTemplate")
        b:SetFrameStrata("MEDIUM")
        b:SetSize(I.SIZE, I.SIZE)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("type", "item")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 1, -1)
        b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, ring = C.hairStrong, keepRing = true, inset = -1 })
        b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        b.cooldown:SetAllPoints(b.icon)
        b:SetScript("OnEnter", enter)
        b:SetScript("OnLeave", leave)
        b:Hide()
        list[i] = b
    end
    return b
end

-- The tracker's scale against UIParent (the mover scales the tracker).
function I.Scale(frame)
    local fs, us = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(fs) == "number" and type(us) == "number" and fs > 0 and us > 0 then return fs / us end
    return 1
end

-- The item's cooldown on the button's swipe. The cooldown frame is no protected frame, so this
-- also runs in combat (BAG_UPDATE_COOLDOWN). Values the client keeps secret go to the widget as
-- they are, without a comparison.
function I.Cooldown(b)
    if not b.logIndex or type(GetQuestLogSpecialItemCooldown) ~= "function" then return end
    local start, dur, enable = GetQuestLogSpecialItemCooldown(b.logIndex)
    if start == nil or dur == nil then return end
    if ns.IsPlain(start) and ns.IsPlain(dur) and ns.IsPlain(enable) then
        if enable ~= 0 and dur > 0 then
            b.cooldown:SetCooldown(start, dur)
        else
            b.cooldown:Clear()
        end
    else
        b.cooldown:SetCooldown(start, dur)
    end
end

function I.Cooldowns()
    for _, b in ipairs(list) do
        if b:IsShown() then I.Cooldown(b) end
    end
end

-- Places button n beside the title of quest q (out of combat only). x and y: the title line's
-- right edge and top inside the tracker, in the tracker's units.
function I.Place(n, frame, q, link, icon, x, y, alpha)
    local b = button(n)
    b.link, b.logIndex, b.questID = link, q.index, q.id
    b:SetAttribute("item", link)
    b.icon:SetTexture(icon)
    b:ClearAllPoints()
    local right, top = frame:GetRight(), frame:GetTop()
    if not (right and top) then
        b:Hide()
        return false
    end
    b:SetScale(I.Scale(frame))
    b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right + x, top + y)
    b:SetAlpha(alpha)
    b:Show()
    I.Cooldown(b)
    return true
end

-- Hides every button from index `from` on (out of combat only).
function I.HideFrom(from)
    for i = from, #list do
        list[i].questID = nil
        list[i]:Hide()
    end
end

function I.AnyShown()
    for _, b in ipairs(list) do
        if b:IsShown() then return true end
    end
    return false
end

function I.SetAlpha(a)
    for _, b in ipairs(list) do b:SetAlpha(a) end
end
