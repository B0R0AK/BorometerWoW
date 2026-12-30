local _, ns = ...

-- Window style "Plakat" (look.windows = "poster"): a large title over a line with slanted ends, words in
-- capitals instead of boxes, a gold stroke under the chosen one. Like the whole look it is chosen at login.
local Theme = ns.Theme
local C = Theme.color
local B = Theme.banner

function Theme:Poster() return self.look ~= nil and self.look.poster == true end

-- The font role of a word on a button or tab: capitals in this style, else `role`.
function Theme:WordRole(role) return self:Poster() and "word" or role or "label" end

-- A line whose ends are cut like "/". The caller sets its place; its width may follow anchors.
-- A mask is a picture whose clear parts cut another texture; the solid edge of this one runs on (CLAMP).
local LEAN = 6  -- px from the lower to the upper corner of an end
function Theme:SlantLine(owner, height, color, layer, sublevel)
    local line = owner:CreateTexture(nil, layer or "BORDER", nil, sublevel or 0)
    line:SetTexture(self.bar)
    line:SetVertexColor(color[1], color[2], color[3], 1)
    line:SetHeight(height)
    for corner, point in pairs({ tl = "TOPLEFT", br = "TOPRIGHT" }) do
        local m = owner:CreateMaskTexture()
        m:SetTexture(B.cut:format(corner), "CLAMP", "CLAMP")
        m:SetSize(LEAN / B.lean, height)  -- the picture is stretched, so the end leans LEAN px
        m:SetPoint(point, line, point, 0, 0)
        line:AddMaskTexture(m)
    end
    return line
end

-- The gold stroke under the chosen word; `text`: the font string it follows. Hidden at first.
function Theme:SlantMark(owner, text, drop)
    local mark = self:SlantLine(owner, 3, C.gold, "OVERLAY")
    mark:SetPoint("TOPLEFT", text, "BOTTOMLEFT", -4, -(drop or 2))
    mark:SetPoint("TOPRIGHT", text, "BOTTOMRIGHT", 6, -(drop or 2))
    mark:Hide()
    return mark
end

-- The head of a window, made by Theme:Band: the line and, where a window has one, its number.
local Head = {}
Head.__index = Head
local EDGE = 8  -- px the line stays off the window's sides

function Theme:PosterHead(owner, anchor, height, lineOwner)
    local line = self:SlantLine(lineOwner or owner, 3, C.thumb)
    line:SetPoint("TOPLEFT", anchor, "TOPLEFT", EDGE, 2 - height)
    line:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -EDGE, 2 - height)
    return setmetatable({ parts = {}, line = line, owner = owner, anchor = anchor, height = height }, Head)
end

-- The number of a window, large and gold at the right of its head, with a small word before it. nil: none.
-- `right`: the room for the close button.
function Head:Number(text, label, right)
    if not text and not self.number then return end
    if not self.number then
        self.number = Theme:Display(self.owner, "headline", C.gold)
        -- Three quarters of the head: capitals fill their whole size and stood out over the top edge.
        self.number:SetFont(Theme.caps, math.min(Theme.fs.x2, math.floor(self.height * 0.75)), Theme:Flags(""))
        self.number:SetPoint("RIGHT", self.anchor, "TOPRIGHT", -(right or 40), -self.height / 2 + 1)
        self.word = Theme:Text(self.owner, Theme.fs.micro, C.dim, "word")
        self.word:SetPoint("RIGHT", self.number, "LEFT", -8, 0)
    end
    self.number:SetShown(text ~= nil)
    self.word:SetShown(text ~= nil)
    if not text then return end
    self.number:SetText(text)
    self.word:SetText(Theme.Upper(label or ""))
end

-- The head of one of BoroUI's own windows; nil in the other style. x: puts the title there, in the middle.
function Theme:OwnHead(owner, anchor, height, title, x)
    if not self:Poster() then return nil end
    title:SetFont(self.caps, height >= 40 and self.fs.x2 * 0.8 or self.fs.xl, self:Flags(""))
    title:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
    if x then
        title:ClearAllPoints()
        title:SetPoint("LEFT", anchor, "TOPLEFT", x, -height / 2 + 1)
    end
    return self:Band(owner, anchor, height)
end
