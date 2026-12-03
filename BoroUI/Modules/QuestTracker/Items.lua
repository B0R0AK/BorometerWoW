local _, ns = ...

-- Secure quest item buttons, children of UIParent (a protected child would protect the tracker).
-- Placed and hidden out of combat only.
local I = {}
ns.QuestTrackerItems = I
local Theme = ns.Theme
local C = Theme.color

I.SIZE = 30
I.GAP = 6     -- between the tracker's edge and the button
I.LIFT = 30   -- levels above the tracker frame; its rows sit a few levels in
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
        Theme:Plate(b, { radius = Theme.radius.control, fill = C.pitch, ring = C.amber, keepRing = true, inset = -1,
            shadow = "soft" })
        -- Under the pointer: the gold wash, like every button.
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetTexture(Theme.bar)
        hl:SetAllPoints(b.icon)
        local w = C.pickWash
        hl:SetVertexColor(w[1], w[2], w[3], w[4] or 0.18)
        hl:SetBlendMode("ADD")
        b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        b.cooldown:SetAllPoints(b.icon)
        b:SetScript("OnEnter", enter)
        b:SetScript("OnLeave", leave)
        b:Hide()
        list[i] = b
    end
    return b
end

-- The tracker's scale against UIParent.
function I.Scale(frame)
    local fs, us = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(fs) == "number" and type(us) == "number" and fs > 0 and us > 0 then return fs / us end
    return 1
end

-- Item cooldown on the swipe; runs in combat too. Secret values go to the widget unchanged.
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

-- Places button n outside the tracker, level with the title of quest q (out of combat only); y in
-- the tracker's units. Left of the tracker, or right of it where the screen's edge leaves no room.
function I.Place(n, frame, q, link, icon, _, y, alpha)
    local b = button(n)
    b.link, b.logIndex, b.questID = link, q.index, q.id
    -- "item:<id>" is the form the secure template knows for sure; a whole link would be read as a name.
    local id = type(link) == "string" and link:match("item:(%d+)")
    b:SetAttribute("item", id and ("item:" .. id) or link)
    -- Above the tracker's rows: a row is a button too and would take the click.
    b:SetFrameStrata(frame:GetFrameStrata() or "MEDIUM")
    b:SetFrameLevel((frame:GetFrameLevel() or 1) + I.LIFT)
    b.icon:SetTexture(icon)
    b:ClearAllPoints()
    local left, right, top = frame:GetLeft(), frame:GetRight(), frame:GetTop()
    if right and not left then left = right - (frame:GetWidth() or 0) end
    if not (left and right and top) then
        b:Hide()
        return false
    end
    b:SetScale(I.Scale(frame))
    if left - I.GAP - I.SIZE >= 0 then
        b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", left - I.GAP, top + y)
        b.side = "left"
    else
        b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right + I.GAP, top + y)
        b.side = "right"
    end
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
