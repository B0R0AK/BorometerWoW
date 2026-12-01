local _, ns = ...

-- Micro menu (Blizzard_MicroMenu, Forever 1.60.1: MicroMenu inside MicroMenuContainer, an Edit
-- Mode system). Revised 30.11.2026 (wish: micro menu in Borometer with a better skin):
--   * MicroMenuContainer sits in a Borometer frame (Modules/Holders: key "micromenu"), moved with
--     "Rahmen verschieben" and scaled on the page "Blizzard-Rahmen";
--   * style "buttons": each button a forged plate (lift-2, light edge, cool ring);
--     style "icons": no plates, the icons quiet (smoke) and in full colour under the pointer;
--   * the open window's button (SetPushed) gets a gold bar under it: the active choice;
--   * optionally the whole menu shows only while the pointer is over it.
-- The icon (NormalTexture) and the notification dot stay Blizzard's.
local Skin = ns.Skin
local Theme = ns.Theme
local C = Theme.color

ns.Config:Register("micromenu", { style = "buttons", fade = false })
local function cfg() return ns.Config:Get("micromenu") end

local buttons = {}
local well, poll

local function iconInk(b, hot)
    local n = b:GetNormalTexture()
    if not Skin.IsWidget(n) then return end
    if cfg().style == "icons" and not hot then
        n:SetDesaturated(true)
        n:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1)
    else
        n:SetDesaturated(false)
        n:SetVertexColor(1, 1, 1, 1)
    end
end

local function paint(b)
    local d = b.bm
    local icons = cfg().style == "icons"
    d.plate:SetShown(not icons)
    iconInk(b, false)
end

local function styleButton(button)
    if not Skin.Once(button) then return end
    Skin.Hide(button.Background)
    Skin.Hide(button.PushedBackground)
    Skin.Hide(button:GetHighlightTexture())
    local d = {}
    button.bm = d
    d.plate = Theme:Plate(button, { radius = Theme.radius.control, grad = Theme.grad.lift2,
        ring = C.ctlEdge, lit = true, inset = 1 })
    -- Active: a gold bar under the button (the open window).
    d.mark = button:CreateTexture(nil, "OVERLAY")
    d.mark:SetTexture(Theme.bar)
    d.mark:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
    d.mark:SetHeight(2)
    d.mark:SetPoint("BOTTOMLEFT", 4, 1)
    d.mark:SetPoint("BOTTOMRIGHT", -4, 1)
    d.mark:Hide()
    button:HookScript("OnEnter", function(self)
        self.bm.plate:SetFill(Theme.grad.lift3)
        self.bm.plate:SetRing(C.ctlEdgeHi)
        iconInk(self, true)
    end)
    button:HookScript("OnLeave", function(self)
        self.bm.plate:SetFill(Theme.grad.lift2)
        self.bm.plate:SetRing(C.ctlEdge)
        iconInk(self, false)
    end)
    if type(button.SetPushed) == "function" then
        hooksecurefunc(button, "SetPushed", function(self)
            self.bm.mark:Show()
            Skin.Hide(self:GetHighlightTexture())  -- Blizzard sets its glow again here
        end)
    end
    if type(button.SetNormal) == "function" then
        hooksecurefunc(button, "SetNormal", function(self)
            self.bm.mark:Hide()
            iconInk(self, false)
            Skin.Hide(self:GetHighlightTexture())
        end)
    end
    buttons[#buttons + 1] = button
    paint(button)
end

-- Fading until the pointer is over the menu: alpha on the container's holder (ours) or the menu.
local function fadeStep()
    local box = _G.BorometerHolder_micromenu or MicroMenuContainer
    if not Skin.IsWidget(box) then return end
    -- The frame's own IsMouseOver: the global MouseIsOver is gone in 12.x (tested 01.12.2026).
    box:SetAlpha(box:IsMouseOver(6, -6, -6, 6) and 1 or 0)
end

function Skin.ApplyMicroMenu()
    for _, b in ipairs(buttons) do paint(b) end
    if well then well:SetShown(cfg().style ~= "icons") end
    if cfg().fade and not poll then
        poll = ns.Scheduler:Every(0.2, fadeStep, Skin)
    elseif not cfg().fade and poll then
        ns.Scheduler:Cancel(poll)
        poll = nil
        local box = _G.BorometerHolder_micromenu or MicroMenuContainer
        if Skin.IsWidget(box) then box:SetAlpha(1) end
    end
end

Skin:Register("MicroMenu", "Blizzard_MicroMenu", function()
    local menu = MicroMenu
    if not Skin.IsWidget(menu) then return end
    -- The action-bar frame art around the buttons becomes a well.
    Skin.Hide(menu.BorderArt)
    Skin.Hide(menu.BackgroundArt)
    well = Theme:Plate(menu, { radius = Theme.radius.nest, fill = C.well, ring = C.hair, inset = -4 })
    for i = 1, select("#", menu:GetChildren()) do
        local child = select(i, menu:GetChildren())
        if Skin.IsWidget(child) and Skin.IsWidget(child.Background) and Skin.IsWidget(child.PushedBackground) then
            styleButton(child)
        end
    end
    Skin.ApplyMicroMenu()
end)
