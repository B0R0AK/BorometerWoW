local _, ns = ...
local L = ns.L

-- BoroUI's panel in Blizzard's Edit Mode (02.12.2026; before, a bar at the top of the screen).
-- It hangs directly under Blizzard's window "HUD Edit Mode": a frame of BoroUI, anchored with its
-- two top corners to the bottom corners of EditModeManagerFrame. So it has the window's width,
-- moves with it and goes down when "Expand options" makes the window taller - all through the
-- anchors, without polling. Blizzard's frame is only an anchor target and is asked IsShown;
-- nothing is written into it, no script, no hook. Without the window (a client without it) the
-- panel stands at the top of the screen as the old bar did.
-- Content: the switch "Plätze je Layout" (it belongs to the layout menu right above), the groups
-- of handles (Core/MoverGroups.lua), one button to BoroUI's settings and "Plätze zurücksetzen"
-- with a second click (DesignKit.Confirm).
local D = {}
ns.EditDock = D
local Theme = ns.Theme
local C = Theme.color

local GAP, WIDTH, PAD, HEIGHT = 2, 510, 16, 226
local COLS, ROW = 3, 22
local dock

local function line(y)
    local t = dock:CreateTexture(nil, "BORDER")
    t:SetTexture(Theme.bar)
    t:SetVertexColor(C.hair[1], C.hair[2], C.hair[3], C.hair[4])
    t:SetPoint("TOPLEFT", dock, "TOPLEFT", PAD, y)
    t:SetPoint("TOPRIGHT", dock, "TOPRIGHT", -PAD, y)
    Theme:PixelLine(t, true)
end

local function build()
    local UI, G = ns.UI, ns.MoverGroups
    dock = CreateFrame("Frame", nil, UIParent)
    dock:SetFrameStrata("DIALOG")
    dock:EnableMouse(true)  -- a click on the panel is no click into the world (Mover.IsVoid)
    Theme:Plate(dock, { radius = Theme.radius.surface, grad = Theme.grad.lift1, ring = C.hairStrong, lit = true })

    -- Row 1: word mark, places per layout, what a handle does.
    local word = Theme:Display(dock, "wordmark", C.dim)
    word:SetPoint("TOPLEFT", PAD, -15)
    word:SetText("BOROUI")
    local perLayout = ns.Hub.LayoutCheck(dock)
    perLayout:SetPoint("TOPLEFT", PAD + 74, -9)
    local hint = Theme:Text(dock, nil, C.dim, "hint")
    hint:SetPoint("LEFT", perLayout, "RIGHT", 4, 0)
    hint:SetPoint("RIGHT", dock, "RIGHT", -PAD, 0)
    hint:SetJustifyH("RIGHT")
    hint:SetText(L("Ziehen verschiebt, Klick öffnet die Einstellungen"))
    line(-38)

    -- Rows 2 to 5: which groups of handles show.
    local head = UI.FieldHead(dock, "Griffe zeigen")
    head:SetPoint("TOPLEFT", PAD, -48)
    local checks = {}
    local function refresh() for _, c in ipairs(checks) do c:Refresh() end end
    local none = UI.Button(dock, "Keine", 64, function() G.SetAll(false) refresh() end)
    none:SetPoint("TOPRIGHT", -PAD, -44)
    local all = UI.Button(dock, "Alle", 64, function() G.SetAll(true) refresh() end)
    all:SetPoint("RIGHT", none, "LEFT", -6, 0)
    local colW = math.floor((WIDTH - 2 * PAD) / COLS)
    for i, g in ipairs(G.LIST) do
        local c = UI.Check(dock, colW - 6, g.label,
            function() return G.IsShown(g.key) end,
            function(v) G.SetShown(g.key, v) end, refresh)
        c:SetPoint("TOPLEFT", PAD + ((i - 1) % COLS) * colW, -76 - math.floor((i - 1) / COLS) * ROW)
        checks[i] = c
        dock["group_" .. g.key] = c
    end
    line(-148)

    -- Row 6: the rest of BoroUI is one click away; resetting asks once more.
    local open = UI.Button(dock, "BoroUI-Einstellungen öffnen", 220, function() ns.Settings:Open() end)
    open:SetPoint("TOPLEFT", PAD, -158)
    local reset
    reset = UI.Button(dock, "Plätze zurücksetzen", 210, function()
        if reset.confirm.Click() then return end
        reset.confirm.Arm(L("Wirklich zurücksetzen?"), function() ns.Mover:ResetAll() end)
    end)
    reset:SetPoint("TOPRIGHT", -PAD, -158)
    reset.confirm = ns.DesignKit.Confirm(reset, "Plätze zurücksetzen")

    -- Row 7 (wish 02.12.2026): the damage meter keeps Blizzard's box and dialog in Edit Mode (its
    -- place and size are Blizzard's); its look and Blizzard's twelve values are on BoroUI's page.
    local meter = UI.Button(dock, "Damage-Meter-Einstellungen öffnen", 250, function() ns.Settings:Open("meter") end)
    meter:SetPoint("TOPLEFT", PAD, -190)
    local meterHint = Theme:Text(dock, nil, C.dim, "hint")
    meterHint:SetPoint("LEFT", meter, "RIGHT", 10, 0)
    meterHint:SetPoint("RIGHT", dock, "RIGHT", -PAD, 0)
    meterHint:SetJustifyH("LEFT")
    meterHint:SetText(L("Aussehen, Zeilen und Blizzards Werte"))
    dock.meter = meter

    dock.perLayout, dock.all, dock.none, dock.open, dock.reset = perLayout, all, none, open, reset
    dock.Refresh = function()
        perLayout:Refresh()
        refresh()
    end
    dock:Hide()
end

-- Shown with EditMode.Enter (Hub.lua). Blizzard fires it from the window's OnShow, so the window
-- is shown when this runs.
function D:Show()
    if not dock then build() end
    local m = rawget(_G, "EditModeManagerFrame")
    dock:ClearAllPoints()
    dock:SetSize(WIDTH, HEIGHT)
    if ns.Skin.IsWidget(m) and type(m.IsShown) == "function" and m:IsShown() then
        dock:SetPoint("TOPLEFT", m, "BOTTOMLEFT", 0, -GAP)
        dock:SetPoint("TOPRIGHT", m, "BOTTOMRIGHT", 0, -GAP)
        dock.docked = true
    else
        dock:SetPoint("TOP", UIParent, "TOP", 0, -12)
        dock.docked = false
    end
    dock.Refresh()
    dock:Show()
end

-- Loose again after Edit Mode: no anchor to Blizzard's window stays behind.
function D:Hide()
    if not dock then return end
    dock:Hide()
    dock:ClearAllPoints()
    dock.docked = false
end

function D.Frame() return dock end  -- tests
