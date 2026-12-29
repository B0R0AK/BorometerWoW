local _, ns = ...

-- Window style "Plakat" (look.windows = "poster"): the title stands on a dark banner that is cut at a
-- slant on the right and carries a thin gold edge there. Like the whole look it is chosen at login.
local Theme = ns.Theme
local C = Theme.color
local B = Theme.banner

function Theme:Poster() return self.look ~= nil and self.look.poster == true end

-- What a banner h high takes right of its title; 0 in the other style.
function Theme:BannerRoom(h) return self:Poster() and B.pad + h * B.lean + B.edge or 0 end

-- The head of a window, made by Theme:Band. It stays a band until Follow names its title.
local Head = {}
Head.__index = Head
Theme.Head = Head

-- A mask is a picture whose clear parts cut another texture; the solid edge of this one runs on (CLAMP).
local function mask(head, corner, on, point)
    local m = head.owner:CreateMaskTexture()
    m:SetTexture(B.cut:format(corner), "CLAMP", "CLAMP")
    m:SetSize(head.height, head.height)
    m:SetPoint(point, on, point, 0, 0)
    return m
end

local function build(head)
    local owner, anchor, h, m = head.owner, head.anchor, head.height, head.margin
    -- An empty texture: only the place of the banner.
    local flag = owner:CreateTexture(nil, "BACKGROUND")
    flag:SetHeight(h)
    head.flag = flag
    local cut = mask(head, "br", flag, "TOPRIGHT")
    local body, left, right, mid = head.parts[1], head.parts[2], head.parts[3], head.parts[4]
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", flag, "TOPLEFT", 0, -m)
    body:SetPoint("TOPRIGHT", flag, "TOPRIGHT", 0, -m)
    body:AddMaskTexture(cut)
    head.shown = { body, left, mid }
    if mid then
        right:Hide()
        mid:ClearAllPoints()
        mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
        mid:SetPoint("BOTTOMRIGHT", flag, "TOPRIGHT", 0, -m)
        mid:AddMaskTexture(cut)
    end
    local alpha = Theme.look.alpha or 1
    for _, t in ipairs(head.shown) do t:SetVertexColor(C.pitch[1], C.pitch[2], C.pitch[3], alpha) end
    -- The gold edge: a block just wider than the slant, cut on both sides.
    local edge = owner:CreateTexture(nil, "BACKGROUND", nil, -3)
    edge:SetTexture(Theme.bar)
    edge:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    edge:SetSize(h * B.lean + B.edge, h)
    edge:SetPoint("TOPRIGHT", flag, "TOPRIGHT", B.edge, 0)
    edge:AddMaskTexture(mask(head, "tl", edge, "TOPLEFT"))
    edge:AddMaskTexture(mask(head, "br", edge, "TOPRIGHT"))
    head.edge = edge
    head.shown[#head.shown + 1] = edge
    -- The hairline still runs across the whole window.
    head.line:ClearAllPoints()
    head.line:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, -h)
    head.line:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, -h)
end

-- The banner ends right of this title and follows its text; nil: no banner. The title must stand at
-- the left. Nothing is measured, so a text that Lua may not read works too.
function Head:Follow(title)
    if not Theme:Poster() or (self.flag and self.title == title) then return end
    if not self.flag then build(self) end
    self.title = title
    for _, t in ipairs(self.shown) do t:SetShown(title ~= nil) end
    if not title then return end
    self.flag:ClearAllPoints()
    self.flag:SetPoint("TOPLEFT", self.anchor, "TOPLEFT", 0, 0)
    self.flag:SetPoint("RIGHT", title, "RIGHT", B.pad + self.height * B.lean, 0)
end

-- The banner of one of BoroUI's own windows; nil in the other style. x: puts the title there, in the
-- middle of the banner.
function Theme:Banner(owner, anchor, height, title, x)
    if not self:Poster() then return nil end
    local head = self:Band(owner, anchor, height)
    local _, size = title:GetFont()
    title:SetFont(self.caps, size, self:Flags(""))
    title:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
    if x then
        title:ClearAllPoints()
        title:SetPoint("LEFT", anchor, "TOPLEFT", x, -height / 2)
    end
    head:Follow(title)
    return head
end
